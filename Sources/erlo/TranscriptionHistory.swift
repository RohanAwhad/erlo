import Foundation
import os

struct TranscriptionHistoryEntry: Codable, Equatable, Sendable, Identifiable {
    let id: UUID
    let recordedAt: Date
    let text: String

    enum CodingKeys: String, CodingKey {
        case id
        case recordedAt = "recorded_at"
        case text
    }

    init(id: UUID = UUID(), recordedAt: Date, text: String) {
        self.id = id
        self.recordedAt = recordedAt
        self.text = text
    }
}

enum HistoryStoreFailure: Error, Equatable, Sendable {
    case unreadableExistingFile
    case writeFailed
}

enum HistoryStoreCondition: Equatable, Sendable {
    case readable
    case unreadable
}

/// Load result. `fileURL` is always the configured store URL so the UI can name the
/// real (run-owned in tests) path without touching the store, including `.unreadable`.
struct TranscriptionHistorySnapshot: Equatable, Sendable {
    let entries: [TranscriptionHistoryEntry]
    let cap: Int
    let condition: HistoryStoreCondition
    let fileURL: URL
}

/// The typed history half of a terminal dictation save, carried by the dictation seam
/// (M2) and folded into the projection by the reducer.
enum HistoryRecordOutcome: Equatable, Sendable {
    case saved(TranscriptionHistoryEntry)
    case failed(HistoryStoreFailure)
}

enum HistoryDraftResult: Equatable, Sendable {
    case saved(TranscriptionHistoryEntry)
    case retired
    case failed(HistoryStoreFailure)
}

/// Transient, reducer-owned history view state. Persisted state lives only in the
/// version-1 document owned by `TranscriptionHistoryStore`.
struct HistoryProjection: Equatable, Sendable {
    var entries: [TranscriptionHistoryEntry] = []
    var cap: Int = TranscriptionHistoryStore.defaultCap
    var condition: HistoryStoreCondition = .readable
    var fileURL: URL = TranscriptionHistoryStore.defaultFileURL
    var statusText: String?
    /// Completion time of the latest successful Clear, or `nil` when this launch has
    /// not cleared. A saved dictation terminal is folded only when its save was
    /// initiated after this instant, so a terminal delivered after `.historyCleared`
    /// cannot resurrect an entry the store already cleared, while a save started
    /// after the Clear still appears. The store stays authoritative: a save whose
    /// timing is ambiguous (initiated before the Clear completed but committed
    /// after) is not projected and reappears on the next `historyLoaded`.
    var lastSuccessfulClearAt: Date?

    mutating func apply(_ snapshot: TranscriptionHistorySnapshot) {
        entries = snapshot.entries
        cap = snapshot.cap
        condition = snapshot.condition
        fileURL = snapshot.fileURL
        statusText = nil
    }

    mutating func record(_ outcome: HistoryRecordOutcome) {
        switch outcome {
        case let .saved(entry):
            guard isSavedAfterLastClear(entry) else { return }
            upsert(entry)
        case let .failed(failure):
            if failure == .unreadableExistingFile { condition = .unreadable }
            statusText = HistoryStatusText.saveFailed(failure)
        }
    }

    mutating func applyDraftChange(_ change: HistoryDraftChange) {
        switch change {
        case let .upserted(entry):
            guard isSavedAfterLastClear(entry) else { return }
            upsert(entry)
        case let .removed(id):
            entries.removeAll { $0.id == id }
        }
    }

    mutating func completeClear(_ result: Result<Void, HistoryStoreFailure>, completedAt: Date) {
        switch result {
        case .success:
            // A save initiated after the Clear completion is necessarily committed
            // after `clearAll` on the serialized store actor, so keep it; everything
            // at or before the completion belongs to the cleared document.
            entries.removeAll { $0.recordedAt <= completedAt }
            condition = .readable
            statusText = HistoryStatusText.cleared
            lastSuccessfulClearAt = completedAt
        case let .failure(failure):
            if failure == .unreadableExistingFile { condition = .unreadable }
            statusText = HistoryStatusText.clearFailed(failure)
        }
    }

    mutating func completeCopy(succeeded: Bool) {
        statusText = succeeded ? HistoryStatusText.copySucceeded : HistoryStatusText.copyFailed
    }

    private func isSavedAfterLastClear(_ entry: TranscriptionHistoryEntry) -> Bool {
        guard let lastSuccessfulClearAt else { return true }
        return entry.recordedAt > lastSuccessfulClearAt
    }

    private mutating func insertNewestFirst(_ entry: TranscriptionHistoryEntry) {
        guard !entries.contains(where: { $0.id == entry.id }) else { return }
        entries.insert(entry, at: 0)
        if entries.count > cap { entries.removeLast(entries.count - cap) }
    }

    private mutating func upsert(_ entry: TranscriptionHistoryEntry) {
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            guard entries[index].text != entry.text else { return }
            entries[index] = TranscriptionHistoryEntry(
                id: entries[index].id,
                recordedAt: entries[index].recordedAt,
                text: entry.text
            )
            return
        }
        insertNewestFirst(entry)
    }
}

enum HistoryStatusText {
    static let cleared: String = "History cleared"
    static let copySucceeded: String = "Copied to clipboard"
    static let copyFailed: String = "Couldn't copy — clipboard write failed"

    static func clearFailed(_ failure: HistoryStoreFailure) -> String {
        switch failure {
        case .unreadableExistingFile: return "Couldn't clear history — the history file is unreadable; move it aside to recover"
        case .writeFailed: return "Couldn't clear history — the history file could not be written"
        }
    }

    static func saveFailed(_ failure: HistoryStoreFailure) -> String {
        switch failure {
        case .unreadableExistingFile: return "Couldn't save to history — the history file is unreadable"
        case .writeFailed: return "Couldn't save to history — the history file could not be written"
        }
    }
}

/// Single writer for the version-1 history document. It never writes transcript text to
/// the log, and an unreadable existing file is never overwritten or deleted.
actor TranscriptionHistoryStore {
    static let defaultCap: Int = 1000
    private static let schemaVersion: Int = 1

    static var defaultFileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(
                "Library/Application Support/\(LegacyIdentity.supportDirectoryName)/transcription-history.json")
    }

    static func url(alongside configURL: URL) -> URL {
        configURL.deletingLastPathComponent().appendingPathComponent("transcription-history.json")
    }

    private struct Document: Codable {
        let version: Int
        let entries: [TranscriptionHistoryEntry]
    }

    private struct NormalizedHistory {
        let entries: [TranscriptionHistoryEntry]
        let dropped: Int
        let duplicates: Int
    }

    private enum ReadOutcome {
        case readable(NormalizedHistory)
        case unreadable(reason: String)
    }

    private enum PathKind {
        case absent
        case file
        case unreadable(reason: String)
    }

    private let fileURL: URL
    private let cap: Int
    private var cachedEntries: [TranscriptionHistoryEntry]?
    private var cachedCondition: HistoryStoreCondition?
    private nonisolated let clearEpochMirror = OSAllocatedUnfairLock<UInt64>(initialState: 0)
    private var retiredIDs: Set<UUID> = []
    private var livenessCheckHook: (@Sendable () -> Void)?

    func setLivenessCheckHook(_ hook: (@Sendable () -> Void)?) {
        livenessCheckHook = hook
    }
    /// Entries produced by a final append/replace. A late preview write or removal
    /// may never overwrite, delete or duplicate one of these.
    private var finalizedEntryIDs: Set<UUID> = []

    init(fileURL: URL, cap: Int = TranscriptionHistoryStore.defaultCap) {
        self.fileURL = fileURL
        self.cap = cap
    }

    func load() -> TranscriptionHistorySnapshot {
        switch readFromDisk() {
        case let .readable(history):
            cachedEntries = history.entries
            cachedCondition = .readable
            ErloLogger.log("history_load condition=readable count=\(history.entries.count) cap=\(cap) dropped=\(history.dropped) duplicates=\(history.duplicates)")
            return snapshot(entries: history.entries, condition: .readable)
        case let .unreadable(reason):
            cachedEntries = []
            cachedCondition = .unreadable
            ErloLogger.log("history_load condition=unreadable count=0 cap=\(cap) dropped=0 duplicates=0 reason=\(reason)")
            return snapshot(entries: [], condition: .unreadable)
        }
    }

    func currentClearEpoch() -> UInt64 {
        clearEpochMirror.withLock { $0 }
    }

    /// Synchronous epoch snapshot so a recording session can capture the epoch at
    /// recording start without a suspension window in which a Clear could slip in.
    nonisolated var clearEpochSnapshot: UInt64 {
        clearEpochMirror.withLock { $0 }
    }

    func append(text: String, recordedAt: Date) -> Result<TranscriptionHistoryEntry, HistoryStoreFailure> {
        append(text: text, recordedAt: recordedAt, replacingDraftID: nil)
    }

    func append(
        text: String,
        recordedAt: Date,
        replacingDraftID: UUID?,
        sessionLiveness: HistorySessionLiveness? = nil
    ) -> Result<TranscriptionHistoryEntry, HistoryStoreFailure> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Defensive only: the M2 seam offers only non-empty trimmed transcripts and a
        // finite clock, so neither rejection is reachable in production. The failure
        // enum is spec-fixed, so keep `.writeFailed` for the store contract but log the
        // real reason instead of implying a filesystem write failed. Nothing is written.
        guard !trimmed.isEmpty else {
            ErloLogger.log("history_append_rejected reason=empty_text")
            return .failure(.writeFailed)
        }
        guard recordedAt.timeIntervalSinceReferenceDate.isFinite else {
            ErloLogger.log("history_append_rejected reason=non_finite_timestamp")
            return .failure(.writeFailed)
        }
        if let sessionLiveness {
            return sessionLiveness.withLock { isLive in
                guard isLive else {
                    ErloLogger.log("history_save_suppressed reason=session_retired")
                    return .failure(.writeFailed)
                }
                livenessCheckHook?()
                return appendLive(text: trimmed, recordedAt: recordedAt, replacingDraftID: replacingDraftID)
            }
        }
        return appendLive(text: trimmed, recordedAt: recordedAt, replacingDraftID: replacingDraftID)
    }

    private func appendLive(
        text trimmed: String,
        recordedAt: Date,
        replacingDraftID: UUID?
    ) -> Result<TranscriptionHistoryEntry, HistoryStoreFailure> {
        let current = loadForMutation()
        guard current.condition == .readable else { return .failure(.unreadableExistingFile) }
        var updated = current.entries
        if let replacingDraftID,
           let index = updated.firstIndex(where: { $0.id == replacingDraftID }) {
            let replaced = TranscriptionHistoryEntry(
                id: updated[index].id,
                recordedAt: updated[index].recordedAt,
                text: trimmed
            )
            updated[index] = replaced
            guard write(updated) else {
                ErloLogger.log("history_saved_failed reason=write_failed total=\(current.entries.count)")
                return .failure(.writeFailed)
            }
            cachedEntries = updated
            cachedCondition = .readable
            finalizedEntryIDs.insert(replaced.id)
            ErloLogger.log("history_replaced id=\(replaced.id) chars=\(replaced.text.count) total=\(updated.count)")
            return .success(replaced)
        }
        let entry = TranscriptionHistoryEntry(recordedAt: recordedAt, text: trimmed)
        updated.insert(entry, at: 0)
        var droppedID: UUID?
        while updated.count > cap, !updated.isEmpty {
            droppedID = updated.remove(at: Self.oldestIndex(in: updated)).id
        }
        guard write(updated) else {
            ErloLogger.log("history_saved_failed reason=write_failed total=\(current.entries.count)")
            return .failure(.writeFailed)
        }
        cachedEntries = updated
        cachedCondition = .readable
        finalizedEntryIDs.insert(entry.id)
        ErloLogger.log("history_saved id=\(entry.id) chars=\(entry.text.count) total=\(updated.count)\(droppedID.map { " dropped_id=\($0.uuidString)" } ?? "")")
        return .success(entry)
    }

    func upsertPreviewDraft(
        id: UUID,
        text: String,
        recordedAt: Date,
        sessionClearEpoch: UInt64
    ) -> HistoryDraftResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, recordedAt.timeIntervalSinceReferenceDate.isFinite else {
            ErloLogger.log("history_draft_rejected reason=invalid_text_or_timestamp")
            return .failed(.writeFailed)
        }
        guard sessionClearEpoch == currentClearEpoch(), !retiredIDs.contains(id),
              !finalizedEntryIDs.contains(id) else {
            ErloLogger.log("history_draft_retired id=\(id)")
            return .retired
        }
        let current = loadForMutation()
        guard current.condition == .readable else { return .failed(.unreadableExistingFile) }
        var updated = current.entries
        let entry: TranscriptionHistoryEntry
        if let index = updated.firstIndex(where: { $0.id == id }) {
            entry = TranscriptionHistoryEntry(id: id, recordedAt: updated[index].recordedAt, text: trimmed)
            updated[index] = entry
        } else {
            entry = TranscriptionHistoryEntry(id: id, recordedAt: recordedAt, text: trimmed)
            updated.insert(entry, at: 0)
            while updated.count > cap, !updated.isEmpty {
                updated.remove(at: Self.oldestIndex(in: updated))
            }
        }
        guard write(updated) else {
            ErloLogger.log("history_draft_failed id=\(id) reason=write_failed total=\(current.entries.count)")
            return .failed(.writeFailed)
        }
        cachedEntries = updated
        cachedCondition = .readable
        ErloLogger.log("history_draft_saved id=\(id) chars=\(entry.text.count) total=\(updated.count)")
        return .saved(entry)
    }

    func removePreviewDraft(id: UUID) -> Result<Void, HistoryStoreFailure> {
        guard !finalizedEntryIDs.contains(id) else {
            ErloLogger.log("history_draft_remove_skipped_final id=\(id)")
            return .success(())
        }
        retiredIDs.insert(id)
        let current = loadForMutation()
        guard current.condition == .readable else { return .failure(.unreadableExistingFile) }
        guard current.entries.contains(where: { $0.id == id }) else { return .success(()) }
        let updated = current.entries.filter { $0.id != id }
        guard write(updated) else {
            ErloLogger.log("history_draft_remove_failed id=\(id) reason=write_failed")
            return .failure(.writeFailed)
        }
        cachedEntries = updated
        cachedCondition = .readable
        ErloLogger.log("history_draft_removed id=\(id) total=\(updated.count)")
        return .success(())
    }

    func clearAll() -> Result<Void, HistoryStoreFailure> {
        let current = loadForMutation()
        guard current.condition == .readable else { return .failure(.unreadableExistingFile) }
        guard write([]) else {
            ErloLogger.log("history_clear_failed reason=write_failed total=\(current.entries.count)")
            return .failure(.writeFailed)
        }
        retiredIDs.formUnion(current.entries.map(\.id))
        clearEpochMirror.withLock { $0 &+= 1 }
        cachedEntries = []
        cachedCondition = .readable
        ErloLogger.log("history_cleared removed=\(current.entries.count)")
        return .success(())
    }

    private func loadForMutation() -> TranscriptionHistorySnapshot {
        if let entries = cachedEntries, let condition = cachedCondition {
            return snapshot(entries: entries, condition: condition)
        }
        return load()
    }

    private func snapshot(entries: [TranscriptionHistoryEntry], condition: HistoryStoreCondition) -> TranscriptionHistorySnapshot {
        TranscriptionHistorySnapshot(entries: entries, cap: cap, condition: condition, fileURL: fileURL)
    }

    private func readFromDisk() -> ReadOutcome {
        switch classifyStorePath() {
        case .absent:
            return .readable(NormalizedHistory(entries: [], dropped: 0, duplicates: 0))
        case let .unreadable(reason):
            return .unreadable(reason: reason)
        case .file:
            break
        }

        let read: Result<Data, Error> = Result { try Data(contentsOf: fileURL) }
        let data: Data
        switch read {
        case let .success(contents):
            data = contents
        case let .failure(error):
            // The file can vanish between the stat and the read; only a missing-file
            // error means it is genuinely absent. Every other read failure is
            // indeterminate and must fail closed.
            guard Self.isMissingFileError(error) else {
                return .unreadable(reason: "read_failed")
            }
            return .readable(NormalizedHistory(entries: [], dropped: 0, duplicates: 0))
        }
        guard let document = try? JSONDecoder().decode(Document.self, from: data) else {
            return .unreadable(reason: "decode_failed")
        }
        // Default JSONDecoder date strategy: the same reference-date number the default
        // JSONEncoder writes, so sub-second order survives a round trip.
        guard document.version == Self.schemaVersion else {
            return .unreadable(reason: "unknown_version")
        }
        var seen: Set<UUID> = []
        var kept: [TranscriptionHistoryEntry] = []
        var dropped: Int = 0
        var duplicates: Int = 0
        for entry in document.entries {
            guard entry.recordedAt.timeIntervalSinceReferenceDate.isFinite,
                  !entry.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                dropped += 1
                continue
            }
            guard seen.insert(entry.id).inserted else {
                duplicates += 1
                continue
            }
            kept.append(entry)
        }
        let ordered = kept.enumerated().sorted { lhs, rhs in
            lhs.element.recordedAt == rhs.element.recordedAt
                ? lhs.offset < rhs.offset
                : lhs.element.recordedAt > rhs.element.recordedAt
        }.map { $0.element }
        let capped = Array(ordered.prefix(max(0, cap)))
        return .readable(NormalizedHistory(entries: capped, dropped: dropped + ordered.count - capped.count,
                                          duplicates: duplicates))
    }

    /// Absence is decided by `stat(2)`, never by `fileExists`, because Foundation reports a
    /// permission-denied parent as "not found" (the M1-001 overwrite defect). Only ENOENT
    /// is a genuinely absent store; every other stat failure is indeterminate and fails
    /// closed as an unreadable existing file.
    private func classifyStorePath() -> PathKind {
        var info = stat()
        let status = fileURL.path.withCString { stat($0, &info) }
        guard status == 0 else {
            let code = errno
            return code == ENOENT ? .absent : .unreadable(reason: Self.statFailureReason(code))
        }
        guard (info.st_mode & S_IFMT) == S_IFREG else {
            return .unreadable(reason: "not_a_file")
        }
        return .file
    }

    private static func statFailureReason(_ code: Int32) -> String {
        switch code {
        case EACCES, EPERM: return "permission_denied"
        case EISDIR: return "is_directory"
        default: return "stat_failed"
        }
    }

    private static func isMissingFileError(_ error: Error) -> Bool {
        let error = error as NSError
        switch (error.domain, error.code) {
        case (NSCocoaErrorDomain, NSFileNoSuchFileError),
             (NSCocoaErrorDomain, NSFileReadNoSuchFileError),
             (NSPOSIXErrorDomain, Int(ENOENT)):
            return true
        default:
            return false
        }
    }

    private func write(_ entries: [TranscriptionHistoryEntry]) -> Bool {
        let document = Document(version: Self.schemaVersion, entries: entries)
        guard (try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                       withIntermediateDirectories: true)) != nil,
              let encoded = try? JSONEncoder().encode(document) else { return false }
        return (try? encoded.write(to: fileURL, options: .atomic)) != nil
    }

    /// Drops the entry with the oldest recorded time; equal timestamps drop the later
    /// list position so the newly appended entry survives a tie.
    private static func oldestIndex(in entries: [TranscriptionHistoryEntry]) -> Int {
        var index: Int = entries.count - 1
        for candidate in stride(from: entries.count - 2, through: 0, by: -1)
            where entries[candidate].recordedAt < entries[index].recordedAt {
            index = candidate
        }
        return index
    }
}

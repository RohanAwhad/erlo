import Foundation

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

    /// Idempotent: an outcome whose entry id is already projected is ignored.
    mutating func record(_ outcome: HistoryRecordOutcome) {
        switch outcome {
        case let .saved(entry):
            guard isSavedAfterLastClear(entry) else { return }
            insertNewestFirst(entry)
        case let .failed(failure):
            if failure == .unreadableExistingFile { condition = .unreadable }
            statusText = HistoryStatusText.saveFailed(failure)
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
            .appendingPathComponent("Library/Application Support/Echo/transcription-history.json")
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

    init(fileURL: URL, cap: Int = TranscriptionHistoryStore.defaultCap) {
        self.fileURL = fileURL
        self.cap = cap
    }

    func load() -> TranscriptionHistorySnapshot {
        switch readFromDisk() {
        case let .readable(history):
            cachedEntries = history.entries
            cachedCondition = .readable
            EchoLogger.log("history_load condition=readable count=\(history.entries.count) cap=\(cap) dropped=\(history.dropped) duplicates=\(history.duplicates)")
            return snapshot(entries: history.entries, condition: .readable)
        case let .unreadable(reason):
            cachedEntries = []
            cachedCondition = .unreadable
            EchoLogger.log("history_load condition=unreadable count=0 cap=\(cap) dropped=0 duplicates=0 reason=\(reason)")
            return snapshot(entries: [], condition: .unreadable)
        }
    }

    func append(text: String, recordedAt: Date) -> Result<TranscriptionHistoryEntry, HistoryStoreFailure> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Defensive only: the M2 seam offers only non-empty trimmed transcripts and a
        // finite clock, so neither rejection is reachable in production. The failure
        // enum is spec-fixed, so keep `.writeFailed` for the store contract but log the
        // real reason instead of implying a filesystem write failed. Nothing is written.
        guard !trimmed.isEmpty else {
            EchoLogger.log("history_append_rejected reason=empty_text")
            return .failure(.writeFailed)
        }
        guard recordedAt.timeIntervalSinceReferenceDate.isFinite else {
            EchoLogger.log("history_append_rejected reason=non_finite_timestamp")
            return .failure(.writeFailed)
        }
        let current = loadForMutation()
        guard current.condition == .readable else { return .failure(.unreadableExistingFile) }
        let entry = TranscriptionHistoryEntry(recordedAt: recordedAt, text: trimmed)
        var updated = current.entries
        updated.insert(entry, at: 0)
        var droppedID: UUID?
        while updated.count > cap, !updated.isEmpty {
            droppedID = updated.remove(at: Self.oldestIndex(in: updated)).id
        }
        guard write(updated) else {
            EchoLogger.log("history_saved_failed reason=write_failed total=\(current.entries.count)")
            return .failure(.writeFailed)
        }
        cachedEntries = updated
        cachedCondition = .readable
        EchoLogger.log("history_saved id=\(entry.id) chars=\(entry.text.count) total=\(updated.count)\(droppedID.map { " dropped_id=\($0.uuidString)" } ?? "")")
        return .success(entry)
    }

    func clearAll() -> Result<Void, HistoryStoreFailure> {
        let current = loadForMutation()
        guard current.condition == .readable else { return .failure(.unreadableExistingFile) }
        guard write([]) else {
            EchoLogger.log("history_clear_failed reason=write_failed total=\(current.entries.count)")
            return .failure(.writeFailed)
        }
        cachedEntries = []
        cachedCondition = .readable
        EchoLogger.log("history_cleared removed=\(current.entries.count)")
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

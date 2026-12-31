import Foundation
import XCTest

@testable import Erlo

final class TranscriptionHistoryStoreTests: OfflineTestCase {
    private struct SeedDocument: Encodable {
        let version: Int
        let entries: [TranscriptionHistoryEntry]
    }

    private func makeStore(cap: Int = TranscriptionHistoryStore.defaultCap,
                           name: String = "transcription-history.json") throws -> (store: TranscriptionHistoryStore, fileURL: URL) {
        let directory = try TestPaths.makeDirectory()
        let fileURL = directory.appendingPathComponent(name)
        return (TranscriptionHistoryStore(fileURL: fileURL, cap: cap), fileURL)
    }

    private func entry(_ text: String, at seconds: TimeInterval, id: UUID = UUID()) -> TranscriptionHistoryEntry {
        TranscriptionHistoryEntry(id: id, recordedAt: Date(timeIntervalSince1970: seconds), text: text)
    }

    private func writeDocument(_ entries: [TranscriptionHistoryEntry], version: Int = 1, to fileURL: URL) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(SeedDocument(version: version, entries: entries))
        try data.write(to: fileURL)
    }

    private func decodeDocument(at fileURL: URL) throws -> (version: Int, entries: [[String: Any]]) {
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: fileURL)) as? [String: Any] ?? [:]
        return (object["version"] as? Int ?? -1, object["entries"] as? [[String: Any]] ?? [])
    }

    private func logText() throws -> String {
        try String(contentsOf: TestPaths.logURL, encoding: .utf8)
    }

    func testAppendPersistsVersionedDocumentWithFullText() async throws {
        let (store, fileURL) = try makeStore()
        let first = await store.append(text: "  first transcript \n", recordedAt: Date(timeIntervalSince1970: 10))
        let second = await store.append(text: "second transcript", recordedAt: Date(timeIntervalSince1970: 20))
        guard case let .success(savedFirst) = first, case let .success(savedSecond) = second else {
            return XCTFail("both appends must succeed")
        }
        XCTAssertEqual(savedFirst.text, "first transcript", "the store persists the trimmed transcript")
        XCTAssertEqual(savedSecond.text, "second transcript")

        let document = try decodeDocument(at: fileURL)
        XCTAssertEqual(document.version, 1)
        XCTAssertEqual(document.entries.count, 2)
        XCTAssertEqual(Set(document.entries[0].keys), ["id", "recorded_at", "text"])
        XCTAssertEqual(document.entries[0]["text"] as? String, "second transcript")
        XCTAssertEqual(document.entries[1]["text"] as? String, "first transcript")
        XCTAssertEqual(document.entries[0]["id"] as? String, savedSecond.id.uuidString)
        XCTAssertNotNil(document.entries[0]["recorded_at"] as? NSNumber, "recorded_at is a JSON number with sub-second order")

        let snapshot = await store.load()
        XCTAssertEqual(snapshot.condition, .readable)
        XCTAssertEqual(snapshot.cap, TranscriptionHistoryStore.defaultCap)
        XCTAssertEqual(snapshot.fileURL, fileURL)
        XCTAssertEqual(snapshot.entries.map(\.text), ["second transcript", "first transcript"])
    }

    func testAppendKeepsNewestFirstAndCapsAtConfiguredLimit() async throws {
        let (store, fileURL) = try makeStore(cap: 3)
        for index in 0 ..< 4 {
            let result = await store.append(text: "entry-\(index)", recordedAt: Date(timeIntervalSince1970: Double(index)))
            guard case .success = result else { return XCTFail("append \(index) must succeed") }
        }
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.entries.map(\.text), ["entry-3", "entry-2", "entry-1"], "FIFO drops only the oldest")
        XCTAssertEqual(snapshot.cap, 3)
        let reloaded = await TranscriptionHistoryStore(fileURL: fileURL, cap: 3).load()
        XCTAssertEqual(reloaded.entries, snapshot.entries)
    }

    func testSeededFullHistoryDropsOnlyOldestEntryAtProductionCap() async throws {
        let (store, fileURL) = try makeStore()
        let seeded: [TranscriptionHistoryEntry] = (0 ..< 1000).map { index in
            entry("seed-\(index)-\(String(repeating: "k", count: 60))", at: Double(index))
        }
        try writeDocument(seeded.reversed(), to: fileURL)
        let loaded = await store.load()
        XCTAssertEqual(loaded.entries.count, 1000)
        XCTAssertEqual(loaded.entries.first?.text, seeded[999].text)

        let appended = await store.append(text: "newest transcript", recordedAt: Date(timeIntervalSince1970: 5000))
        guard case .success = appended else { return XCTFail("append at the cap must succeed") }
        let capped = await store.load()
        XCTAssertEqual(capped.entries.count, 1000)
        XCTAssertEqual(capped.entries.first?.text, "newest transcript")
        XCTAssertFalse(capped.entries.contains { $0.text.hasPrefix("seed-0-") }, "the oldest entry is dropped exactly once")
        XCTAssertTrue(capped.entries.contains { $0.text.hasPrefix("seed-999-") }, "kept entries retain their full text")
        XCTAssertEqual(capped.entries.last?.text, seeded[1].text)

        let reloaded = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded.entries, capped.entries, "relaunch reloads the same order")
    }

    func testLoadSortsByRecordedTimeAndPreservesDocumentOrderForTies() async throws {
        let (store, fileURL) = try makeStore()
        try writeDocument([
            entry("older", at: 1),
            entry("tie-a", at: 5),
            entry("newest", at: 9),
            entry("tie-b", at: 5),
        ], to: fileURL)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.entries.map(\.text), ["newest", "tie-a", "tie-b", "older"],
                       "a hand-edited order is re-sorted and ties keep document order")

        let tied = await store.append(text: "append-tie", recordedAt: Date(timeIntervalSince1970: 9))
        guard case .success = tied else { return XCTFail("equal-timestamp append must succeed") }
        let appended = await store.load()
        XCTAssertEqual(appended.entries.map(\.text), ["append-tie", "newest", "tie-a", "tie-b", "older"],
                       "the newly appended entry is first and the rest keep their determined order")
    }

    func testLongMultilineUnicodeTextRoundTripsByteIdentical() async throws {
        let (store, fileURL) = try makeStore()
        // Boundary whitespace is trimmed by contract; interior bytes must survive exactly.
        let text = (0 ..< 40).map { "line-\($0) — \u{1F3A4}\tnaïve 漢字 — end" }.joined(separator: "\n")
        let result = await store.append(text: text, recordedAt: Date(timeIntervalSince1970: 12.5))
        guard case let .success(saved) = result else { return XCTFail("append must succeed") }
        XCTAssertEqual(saved.text, text)
        let reloaded = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded.entries.count, 1)
        let restored = try XCTUnwrap(reloaded.entries.first)
        XCTAssertEqual(restored, saved)
        XCTAssertEqual(Data(restored.text.utf8), Data(text.utf8), "no truncation or normalization")
        let document = try decodeDocument(at: fileURL)
        XCTAssertEqual(document.entries.first?["text"] as? String, text)
    }

    func testAbsentStoreLoadsEmptyWithoutCreatingAFile() async throws {
        let directory = try TestPaths.makeDirectory()
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let snapshot = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(snapshot.condition, .readable)
        XCTAssertTrue(snapshot.entries.isEmpty)
        XCTAssertEqual(snapshot.cap, TranscriptionHistoryStore.defaultCap)
        XCTAssertEqual(snapshot.fileURL, fileURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
    }

    func testCorruptAndUnknownVersionStoresAreUnreadableAndNeverOverwritten() async throws {
        let directory = try TestPaths.makeDirectory()
        let corruptURL = directory.appendingPathComponent("corrupt.json")
        let corruptBytes = Data("{not json".utf8)
        try corruptBytes.write(to: corruptURL)
        let corruptStore = TranscriptionHistoryStore(fileURL: corruptURL)
        let corruptSnapshot = await corruptStore.load()
        XCTAssertEqual(corruptSnapshot.condition, .unreadable)
        XCTAssertTrue(corruptSnapshot.entries.isEmpty)
        XCTAssertEqual(corruptSnapshot.fileURL, corruptURL)
        let corruptAppend = await corruptStore.append(text: "must not persist", recordedAt: Date())
        XCTAssertEqual(corruptAppend, .failure(.unreadableExistingFile))
        if case let .failure(failure) = await corruptStore.clearAll() {
            XCTAssertEqual(failure, .unreadableExistingFile)
        } else {
            XCTFail("clear on an unreadable store must fail closed")
        }
        XCTAssertEqual(try Data(contentsOf: corruptURL), corruptBytes, "an unreadable file is never rewritten")

        let unknownURL = directory.appendingPathComponent("unknown-version.json")
        let unknownBytes = Data(#"{"version":2,"entries":[]}"#.utf8)
        try unknownBytes.write(to: unknownURL)
        let unknownStore = TranscriptionHistoryStore(fileURL: unknownURL)
        let unknownSnapshot = await unknownStore.load()
        XCTAssertEqual(unknownSnapshot.condition, .unreadable)
        XCTAssertEqual(unknownSnapshot.fileURL, unknownURL)
        let unknownAppend = await unknownStore.append(text: "nope", recordedAt: Date())
        XCTAssertEqual(unknownAppend, .failure(.unreadableExistingFile))
        if case let .failure(failure) = await unknownStore.clearAll() {
            XCTAssertEqual(failure, .unreadableExistingFile)
        } else {
            XCTFail("clear on an unknown-version store must fail closed")
        }
        XCTAssertEqual(try Data(contentsOf: unknownURL), unknownBytes,
                       "clear on an unknown-version file must not write")
    }

    func testNonFileStorePathIsUnreadableAndNeverReplaced() async throws {
        let directory = try TestPaths.makeDirectory()
        let storeURL = directory.appendingPathComponent("store-as-directory")
        try FileManager.default.createDirectory(at: storeURL, withIntermediateDirectories: true)
        let store = TranscriptionHistoryStore(fileURL: storeURL)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.condition, .unreadable)
        XCTAssertEqual(snapshot.fileURL, storeURL)
        let append = await store.append(text: "nope", recordedAt: Date())
        XCTAssertEqual(append, .failure(.unreadableExistingFile))
        if case let .failure(failure) = await store.clearAll() {
            XCTAssertEqual(failure, .unreadableExistingFile)
        } else {
            XCTFail("clear on a non-file path must fail closed")
        }
        var isDirectory: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: storeURL.path, isDirectory: &isDirectory))
        XCTAssertTrue(isDirectory.boolValue)
    }

    func testAppendAndClearFailClosedWhenDirectoryIsNotWritable() async throws {
        let directory = try TestPaths.makeDirectory()
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let store = TranscriptionHistoryStore(fileURL: fileURL)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path) }
        let first = await store.append(text: "first", recordedAt: Date(timeIntervalSince1970: 1))
        guard case .success = first else { return XCTFail("initial append must succeed") }
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path)
        let second = await store.append(text: "second", recordedAt: Date(timeIntervalSince1970: 2))
        XCTAssertEqual(second, .failure(.writeFailed))
        if case let .failure(failure) = await store.clearAll() {
            XCTAssertEqual(failure, .writeFailed)
        } else {
            XCTFail("clear must surface the write failure")
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        let third = await store.append(text: "third", recordedAt: Date(timeIntervalSince1970: 3))
        guard case .success = third else { return XCTFail("append after restoring permissions must succeed") }
        let reloaded = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded.entries.map(\.text), ["third", "first"],
                       "a failed append/clear never mutates in-memory or on-disk entries")
    }

    func testFilePermissionDenialIsUnreadableAndFailsClosed() async throws {
        let directory = try TestPaths.makeDirectory()
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: fileURL.path)
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        }
        try writeDocument([entry("older", at: 1), entry("newer", at: 2)], to: fileURL)
        let originalBytes = try Data(contentsOf: fileURL)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: fileURL.path)
        XCTAssertFalse(FileManager.default.isReadableFile(atPath: fileURL.path),
                       "this regression requires a filesystem that enforces POSIX permissions")

        let store = TranscriptionHistoryStore(fileURL: fileURL)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.condition, .unreadable, "a mode-000 file is unreadable, not absent")
        XCTAssertTrue(snapshot.entries.isEmpty)
        XCTAssertEqual(snapshot.fileURL, fileURL)

        let append = await store.append(text: "must not overwrite", recordedAt: Date(timeIntervalSince1970: 3))
        XCTAssertEqual(append, .failure(.unreadableExistingFile))
        if case let .failure(failure) = await store.clearAll() {
            XCTAssertEqual(failure, .unreadableExistingFile)
        } else {
            XCTFail("clear on a permission-denied store must fail closed")
        }

        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: fileURL.path)
        XCTAssertEqual(try Data(contentsOf: fileURL), originalBytes, "the denied file is never rewritten")
        let stillCached = await store.append(text: "still indeterminate", recordedAt: Date(timeIntervalSince1970: 3))
        XCTAssertEqual(stillCached, .failure(.unreadableExistingFile),
                       "a cached unreadable state is never upgraded to readable without a fresh load")
        XCTAssertEqual(try Data(contentsOf: fileURL), originalBytes)

        let reloaded = await store.load()
        XCTAssertEqual(reloaded.condition, .readable)
        XCTAssertEqual(reloaded.entries.map(\.text), ["newer", "older"])
        let appended = await store.append(text: "after restore", recordedAt: Date(timeIntervalSince1970: 4))
        guard case .success = appended else { return XCTFail("append after a successful reload must succeed") }
        let fresh = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(fresh.entries.map(\.text), ["after restore", "newer", "older"],
                       "restoring access preserves the original entries")

        let log = try logText()
        XCTAssertTrue(log.contains("history_load condition=unreadable"), "the failure is logged as unreadable")
        XCTAssertTrue(log.contains("reason=read_failed"))
    }

    func testParentDirectoryPermissionDenialIsUnreadableAndFailsClosed() async throws {
        let directory = try TestPaths.makeDirectory()
        let storeDirectory = directory.appendingPathComponent("history", isDirectory: true)
        try FileManager.default.createDirectory(at: storeDirectory, withIntermediateDirectories: true)
        let fileURL = storeDirectory.appendingPathComponent("transcription-history.json")
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: storeDirectory.path)
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: fileURL.path)
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
        }
        try writeDocument([entry("older", at: 1), entry("newer", at: 2)], to: fileURL)
        let originalBytes = try Data(contentsOf: fileURL)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: storeDirectory.path)
        XCTAssertFalse(FileManager.default.isReadableFile(atPath: fileURL.path),
                       "this regression requires a filesystem that enforces POSIX permissions")

        let store = TranscriptionHistoryStore(fileURL: fileURL)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.condition, .unreadable, "a permission-denied parent is unreadable, not absent")
        XCTAssertTrue(snapshot.entries.isEmpty)
        XCTAssertEqual(snapshot.fileURL, fileURL)

        let append = await store.append(text: "replacement", recordedAt: Date(timeIntervalSince1970: 99))
        XCTAssertEqual(append, .failure(.unreadableExistingFile))
        if case let .failure(failure) = await store.clearAll() {
            XCTAssertEqual(failure, .unreadableExistingFile)
        } else {
            XCTFail("clear on a permission-denied parent must fail closed")
        }

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: storeDirectory.path)
        XCTAssertEqual(try Data(contentsOf: fileURL), originalBytes,
                       "neither load nor the refused mutations rewrote the original document")
        let stillCached = await store.append(text: "replacement", recordedAt: Date(timeIntervalSince1970: 99))
        XCTAssertEqual(stillCached, .failure(.unreadableExistingFile),
                       "the reviewer probe's restore-then-append path must fail closed")
        XCTAssertEqual(try Data(contentsOf: fileURL), originalBytes)

        let reloaded = await store.load()
        XCTAssertEqual(reloaded.condition, .readable)
        XCTAssertEqual(reloaded.entries.map(\.text), ["newer", "older"])
        let appended = await store.append(text: "after restore", recordedAt: Date(timeIntervalSince1970: 4))
        guard case .success = appended else { return XCTFail("append after a successful reload must succeed") }
        let fresh = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(fresh.entries.map(\.text), ["after restore", "newer", "older"],
                       "restoring access preserves the original entries")

        let log = try logText()
        XCTAssertTrue(log.contains("history_load condition=unreadable"))
        XCTAssertTrue(log.contains("reason=permission_denied"))
    }

    func testDefensiveAppendGuardRejectsEmptyTextAndNonFiniteDateWithoutWriting() async throws {
        let (store, fileURL) = try makeStore()

        let empty = await store.append(text: "", recordedAt: Date(timeIntervalSince1970: 1))
        XCTAssertEqual(empty, .failure(.writeFailed))
        let whitespace = await store.append(text: " \n\t ", recordedAt: Date(timeIntervalSince1970: 1))
        XCTAssertEqual(whitespace, .failure(.writeFailed))
        let nonFinite = await store.append(text: "valid text", recordedAt: Date(timeIntervalSinceReferenceDate: .infinity))
        XCTAssertEqual(nonFinite, .failure(.writeFailed))

        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path), "a rejected defensive guard writes no file")
        let log = try logText()
        XCTAssertTrue(log.contains("history_append_rejected reason=empty_text"),
                      "empty/whitespace rejection is logged as a guard, not a write failure")
        XCTAssertTrue(log.contains("history_append_rejected reason=non_finite_timestamp"))
    }

    func testClearAllWritesEmptyDocumentAndIsIdempotent() async throws {
        let directory = try TestPaths.makeDirectory()
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let store = TranscriptionHistoryStore(fileURL: fileURL)
        switch await store.clearAll() {
        case .success: break
        case let .failure(failure): return XCTFail("clear on an absent store must succeed: \(failure)")
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path), "clear creates the empty document when absent")
        XCTAssertEqual(try decodeDocument(at: fileURL).version, 1)
        XCTAssertTrue(try decodeDocument(at: fileURL).entries.isEmpty)

        let appended = await store.append(text: "only entry", recordedAt: Date(timeIntervalSince1970: 5))
        guard case .success = appended else { return XCTFail("append must succeed") }
        switch await store.clearAll() {
        case .success: break
        case let .failure(failure): return XCTFail("clear must succeed: \(failure)")
        }
        XCTAssertTrue(try decodeDocument(at: fileURL).entries.isEmpty)
        switch await store.clearAll() {
        case .success: break
        case let .failure(failure): return XCTFail("a repeated clear is an idempotent success: \(failure)")
        }
        XCTAssertEqual(try decodeDocument(at: fileURL).version, 1)
        XCTAssertTrue(try decodeDocument(at: fileURL).entries.isEmpty)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.condition, .readable)
        XCTAssertTrue(snapshot.entries.isEmpty)
    }

    func testLoadDropsWhitespaceOnlyAndDuplicateIdEntries() async throws {
        let (store, fileURL) = try makeStore()
        let duplicateID = UUID()
        try writeDocument([
            TranscriptionHistoryEntry(id: duplicateID, recordedAt: Date(timeIntervalSince1970: 3), text: "keep"),
            TranscriptionHistoryEntry(id: duplicateID, recordedAt: Date(timeIntervalSince1970: 2), text: "duplicate"),
            TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1), text: "  \n\t "),
            TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 0), text: "other"),
        ], to: fileURL)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.entries.map(\.text), ["keep", "other"], "the first duplicate id wins and blank text is rejected")
        let log = try logText()
        XCTAssertTrue(log.contains("history_load condition=readable count=2 cap=1000 dropped=1 duplicates=1"))
    }

    func testSnapshotFileURLAndStoreURLDerivations() async throws {
        let directory = try TestPaths.makeDirectory()
        let fileURL = directory.appendingPathComponent("custom-history.json")
        let readable = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(readable.fileURL, fileURL)
        XCTAssertEqual(readable.condition, .readable)

        let configURL = directory.appendingPathComponent("config.json")
        XCTAssertEqual(TranscriptionHistoryStore.url(alongside: configURL).deletingLastPathComponent(), directory)
        XCTAssertEqual(TranscriptionHistoryStore.url(alongside: configURL).lastPathComponent, "transcription-history.json")
        XCTAssertEqual(TranscriptionHistoryStore.defaultFileURL.lastPathComponent, "transcription-history.json")
        XCTAssertEqual(TranscriptionHistoryStore.defaultFileURL.deletingLastPathComponent().lastPathComponent, "Erlo")

        try Data("corrupt".utf8).write(to: fileURL)
        let unreadable = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(unreadable.condition, .unreadable)
        XCTAssertEqual(unreadable.fileURL, fileURL, "the run-owned path is named on the unreadable path too")
    }

    func testHistoryLogsExcludeTranscriptText() async throws {
        let (store, fileURL) = try makeStore(cap: 2)
        let keptSecret = "kept-transcript-\(UUID().uuidString)"
        let droppedSecret = "dropped-transcript-\(UUID().uuidString)"
        _ = await store.append(text: keptSecret, recordedAt: Date(timeIntervalSince1970: 1))
        let dropped = await store.append(text: droppedSecret, recordedAt: Date(timeIntervalSince1970: 0))
        _ = await store.append(text: "newest transcript", recordedAt: Date(timeIntervalSince1970: 2))
        _ = await TranscriptionHistoryStore(fileURL: fileURL, cap: 2).load()
        guard case let .success(droppedEntry) = dropped else { return XCTFail("append must succeed") }
        let log = try logText()
        XCTAssertTrue(log.contains("history_saved"))
        XCTAssertTrue(log.contains("dropped_id=\(droppedEntry.id.uuidString)"), "the dropped entry is logged by id")
        XCTAssertFalse(log.contains(keptSecret), "transcript text is never logged")
        XCTAssertFalse(log.contains(droppedSecret), "dropped transcript text is never logged")
        XCTAssertFalse(log.contains("newest transcript"), "transcript text is never logged")
    }

    func testLoadDoesNotRewriteExistingFile() async throws {
        let (store, fileURL) = try makeStore()
        try writeDocument([entry("one", at: 1), entry("two", at: 2)], to: fileURL)
        let before = try Data(contentsOf: fileURL)
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.entries.count, 2)
        XCTAssertEqual(try Data(contentsOf: fileURL), before, "loading is read-only")
    }
}

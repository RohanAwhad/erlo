import Foundation
import XCTest

@testable import Erlo

final class LiveTranscriptionHistoryTests: OfflineTestCase {
    func testFirstPreviewCreatesDraftAndLaterPreviewsUpdateInPlace() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        let earlier = Date(timeIntervalSince1970: 50)
        _ = await harness.historyStore.append(text: "earlier entry", recordedAt: earlier)
        harness.transcribeQueue = [.success("first draft"), .success("second draft")]
        let controller = harness.makeController()

        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let firstEntries = await harness.historyStore.load().entries
        XCTAssertEqual(firstEntries.count, 2, "the first preview adds exactly one newest entry")
        let draft = try XCTUnwrap(firstEntries.first)
        XCTAssertEqual(draft.text, "first draft")
        XCTAssertEqual(draft.recordedAt, Date(timeIntervalSince1970: 100))
        XCTAssertEqual(firstEntries.last?.text, "earlier entry", "existing entries keep their order")

        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        let secondEntries = await harness.historyStore.load().entries
        XCTAssertEqual(secondEntries.count, 2, "later previews update the same entry, not append")
        XCTAssertEqual(secondEntries.first?.id, draft.id)
        XCTAssertEqual(secondEntries.first?.recordedAt, draft.recordedAt)
        XCTAssertEqual(secondEntries.first?.text, "second draft")
        XCTAssertEqual(secondEntries.last?.text, "earlier entry")
        XCTAssertEqual(harness.upserts.map(\.id), [draft.id, draft.id])
        XCTAssertEqual(Set(harness.upserts.map(\.epoch)).count, 1)

        let loadedSnapshot = await harness.historyStore.load()
        var state = AppState()
        _ = AppReducer.reduce(state: &state, event: .historyLoaded(loadedSnapshot))
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(controller.controllerGeneration))
        for update in harness.updates {
            _ = AppReducer.reduce(state: &state, event: .dictationUpdated(update))
        }
        XCTAssertEqual(state.history.entries, secondEntries, "the projection mirrors the store draft")
        XCTAssertNil(state.history.statusText, "a preview never sets status text")

        harness.monotonic = 2
        await controller.cancelRecording()
        await controller.shutdown()
    }

    func testDraftKeepsIdRecordedAtAndPositionAndRespectsCap() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("transcription-history.json")
        struct SeedEntry: Codable {
            let id: UUID
            let recorded_at: Date
            let text: String
        }
        struct SeedDocument: Codable {
            let version: Int
            let entries: [SeedEntry]
        }
        let seeded = (1 ... 1000).map { index in
            SeedEntry(
                id: UUID(),
                recorded_at: Date(timeIntervalSince1970: Double(index)),
                text: "seeded-\(index)"
            )
        }
        let encoded = try JSONEncoder().encode(SeedDocument(version: 1, entries: seeded))
        try encoded.write(to: storeURL)
        let store = TranscriptionHistoryStore(fileURL: storeURL, cap: 1000)
        let epoch = await store.currentClearEpoch()
        let draftID = UUID()
        let draftDate = Date(timeIntervalSince1970: 5000)

        let first = await store.upsertPreviewDraft(
            id: draftID, text: "new draft", recordedAt: draftDate, sessionClearEpoch: epoch
        )
        guard case let .saved(firstEntry) = first else { return XCTFail("first draft upsert must save") }
        XCTAssertEqual(firstEntry.id, draftID)
        let firstEntries = await store.load().entries
        XCTAssertEqual(firstEntries.count, 1000, "a new draft inserts under the existing cap")
        XCTAssertEqual(firstEntries.first?.id, draftID, "the new draft is newest and first")
        XCTAssertEqual(firstEntries.first?.recordedAt, draftDate)
        XCTAssertFalse(firstEntries.contains { $0.recordedAt == Date(timeIntervalSince1970: 1) },
                       "the oldest entry is dropped by the existing FIFO rule")
        XCTAssertTrue(firstEntries.contains { $0.recordedAt == Date(timeIntervalSince1970: 2) })

        let second = await store.upsertPreviewDraft(
            id: draftID, text: "updated draft", recordedAt: Date(timeIntervalSince1970: 9999),
            sessionClearEpoch: epoch
        )
        guard case let .saved(secondEntry) = second else { return XCTFail("draft update must save") }
        XCTAssertEqual(secondEntry.id, draftID)
        XCTAssertEqual(secondEntry.recordedAt, draftDate, "recordedAt stays the first-preview date")
        let secondEntries = await store.load().entries
        XCTAssertEqual(secondEntries.count, 1000, "an in-place update does not re-cap")
        XCTAssertEqual(secondEntries.first?.id, draftID)
        XCTAssertEqual(secondEntries.first?.text, "updated draft")
        XCTAssertEqual(secondEntries.first?.recordedAt, draftDate)
        XCTAssertEqual(secondEntries[1].recordedAt, Date(timeIntervalSince1970: 1000),
                       "the rest of the order is unchanged")

        let final = await store.append(text: "final transcript", recordedAt: Date(timeIntervalSince1970: 6000),
                                       replacingDraftID: draftID)
        guard case let .success(finalEntry) = final else { return XCTFail("final replacement must save") }
        XCTAssertEqual(finalEntry.id, draftID)
        XCTAssertEqual(finalEntry.recordedAt, draftDate)
        let finalEntries = await store.load().entries
        XCTAssertEqual(finalEntries.count, 1000, "replacement does not append or reorder")
        XCTAssertEqual(finalEntries.first?.id, draftID)
        XCTAssertEqual(finalEntries.first?.text, "final transcript")
        XCTAssertEqual(finalEntries.first?.recordedAt, draftDate)
        XCTAssertEqual(finalEntries[1].recordedAt, Date(timeIntervalSince1970: 1000))
        let reloaded = await TranscriptionHistoryStore(fileURL: storeURL, cap: 1000).load()
        XCTAssertEqual(reloaded.entries, finalEntries)
    }

    func testCancelShortHoldAndShutdownWhileRecordingLeaveNoEntry() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            _ = await harness.historyStore.append(text: "before", recordedAt: Date(timeIntervalSince1970: 10))
            harness.transcribeQueue = [.success("draft text")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            let drafted = await harness.historyStore.load().entries
            XCTAssertEqual(drafted.count, 2)
            let draftID = try XCTUnwrap(drafted.first?.id)
            harness.monotonic = 2
            await controller.cancelRecording()
            let entries = await harness.historyStore.load().entries
            XCTAssertEqual(entries.map(\.text), ["before"], "cancel leaves no entry for the session")
            XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
            XCTAssertEqual(harness.updates.last?.historyDraft, .removed(draftID))
            XCTAssertNil(harness.updates.last?.preview)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 0.05
            await controller.handleKeyUp()
            XCTAssertEqual(harness.updates.last?.outcome, .shortHold)
            XCTAssertTrue(harness.transcribedURLs.isEmpty)
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
            await controller.shutdown()
        }
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 1
            harness.byteCount = 0
            await controller.handleKeyUp()
            XCTAssertEqual(harness.updates.last?.outcome, .missingAudio)
            XCTAssertTrue(harness.transcribedURLs.isEmpty)
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.startResult = false
            let controller = harness.makeController()
            await controller.handleKeyDown()
            XCTAssertEqual(harness.updates.last?.outcome, .failedToStart)
            XCTAssertTrue(harness.transcribedURLs.isEmpty)
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            _ = await harness.historyStore.append(text: "before", recordedAt: Date(timeIntervalSince1970: 10))
            harness.transcribeQueue = [.success("draft text")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            let drafted = await harness.historyStore.load().entries
            XCTAssertEqual(drafted.count, 2)
            await controller.shutdown()
            let entries = await harness.historyStore.load().entries
            XCTAssertEqual(entries.map(\.text), ["before"])
            XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
            XCTAssertTrue(harness.removedFiles.contains(harness.audioURL))
        }
    }

    func testSuccessfulClearDuringRecordingRetiresDraftAndFinalStillSaves() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [
            .success("draft one"), .success("draft two"), .success("draft three"), .success("final text"),
        ]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let draftID = try XCTUnwrap(harness.upserts.first?.id)
        XCTAssertEqual(harness.upserts.first?.epoch, 0)

        let clearTime = Date(timeIntervalSince1970: 300)
        let clearResult = await harness.historyStore.clearAll()
        guard case .success = clearResult else { return XCTFail("clear must succeed") }
        let cleared = await harness.historyStore.load().entries
        XCTAssertTrue(cleared.isEmpty)

        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        XCTAssertNil(harness.previewUpdates.last?.historyDraft, "a retired upsert contributes no draft change")
        let afterRetired = await harness.historyStore.load().entries
        XCTAssertTrue(afterRetired.isEmpty, "the cleared session draft cannot be recreated")
        XCTAssertEqual(harness.upserts.count, 2)

        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 3 } }, "revision 3")
        XCTAssertEqual(harness.upserts.count, 2, "after .retired, preview history stays suppressed")
        let afterSuppressed = await harness.historyStore.load().entries
        XCTAssertTrue(afterSuppressed.isEmpty)
        XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "draft three", "HUD previews continue")

        harness.monotonic = 2
        harness.date = Date(timeIntervalSince1970: 500)
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        let finalEntries = await harness.historyStore.load().entries
        XCTAssertEqual(finalEntries.count, 1, "a successful final after Clear appends a fresh entry")
        let finalEntry = try XCTUnwrap(finalEntries.first)
        XCTAssertNotEqual(finalEntry.id, draftID)
        XCTAssertEqual(finalEntry.text, "final text")
        XCTAssertEqual(finalEntry.recordedAt, Date(timeIntervalSince1970: 500))
        XCTAssertGreaterThan(finalEntry.recordedAt, clearTime)
        XCTAssertEqual(harness.upserts.map(\.epoch), [0, 0], "the session carries the epoch captured at start")
        XCTAssertEqual(harness.finalCalls.last?.draftID, draftID, "the final still tries the draft id")

        var projection = HistoryProjection()
        projection.completeClear(.success(()), completedAt: clearTime)
        projection.record(.saved(finalEntry))
        XCTAssertEqual(projection.entries.map(\.text), ["final text"],
                       "the existing clear guard accepts the post-Clear final")
        await controller.shutdown()
    }

    func testFailedClearDoesNotRetireDraft() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("draft one"), .success("draft two"), .success("final text")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let draftEntries = await harness.historyStore.load().entries
        let draftEntry = try XCTUnwrap(draftEntries.first)
        let epochBefore = await harness.historyStore.currentClearEpoch()

        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: harness.directory.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: harness.directory.path)
        }
        let clearResult = await harness.historyStore.clearAll()
        if case let .failure(failure) = clearResult {
            XCTAssertEqual(failure, .writeFailed)
        } else {
            XCTFail("a non-writable store directory must make Clear fail")
        }
        let epochAfter = await harness.historyStore.currentClearEpoch()
        XCTAssertEqual(epochAfter, epochBefore, "a failed Clear does not advance the epoch")
        let afterFailedClear = await harness.historyStore.load().entries
        XCTAssertEqual(afterFailedClear, [draftEntry], "a failed Clear leaves the draft and its text")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: harness.directory.path)

        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        let afterNextPreview = await harness.historyStore.load().entries
        XCTAssertEqual(afterNextPreview.count, 1)
        XCTAssertEqual(afterNextPreview.first?.id, draftEntry.id)
        XCTAssertEqual(afterNextPreview.first?.text, "draft two",
                       "a later preview upsert still updates the un-retired draft")
        XCTAssertEqual(Set(harness.upserts.map(\.epoch)), [epochBefore])

        harness.monotonic = 2
        harness.date = Date(timeIntervalSince1970: 500)
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        let finalEntries = await harness.historyStore.load().entries
        XCTAssertEqual(finalEntries.map(\.text), ["final text"])
        XCTAssertEqual(finalEntries.first?.id, draftEntry.id)
        await controller.shutdown()
    }

    func testPreviewHistoryFailureNeverOverwritesUnreadableStoreAndDisplayContinues() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            let storeURL = harness.directory.appendingPathComponent("transcription-history.json")
            try FileManager.default.createDirectory(at: storeURL, withIntermediateDirectories: true)
            harness.transcribeQueue = [.success("visible preview"), .success("final text")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "visible preview",
                           "a preview draft persistence failure never hides the preview")
            XCTAssertNil(harness.previewUpdates.last?.historyDraft)
            let snapshot = await harness.historyStore.load()
            XCTAssertEqual(snapshot.condition, .unreadable)
            var isDirectory: ObjCBool = false
            XCTAssertTrue(FileManager.default.fileExists(atPath: storeURL.path, isDirectory: &isDirectory))
            XCTAssertTrue(isDirectory.boolValue, "the unreadable store path is untouched")
            let log = try String(contentsOf: ErloLogger.logFileURL, encoding: .utf8)
            XCTAssertTrue(log.contains("preview_draft_failed"), "the typed preview draft failure is logged")
            XCTAssertTrue(log.contains("unreadableExistingFile"))

            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
            XCTAssertEqual(harness.outputTexts, ["final text"], "insertion is still attempted after a failed save")
            guard case let .output(insertion, history)? = harness.updates.last?.outcome else {
                return XCTFail("expected an output outcome")
            }
            XCTAssertEqual(insertion, .inserted)
            XCTAssertEqual(history, .failed(.unreadableExistingFile))
            let stillUnreadable = await harness.historyStore.load()
            XCTAssertEqual(stillUnreadable.condition, .unreadable)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.failUpsert = .writeFailed
            harness.transcribeQueue = [.success("first"), .success("second")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
            XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "second")
            let failedUpsertEntries = await harness.historyStore.load().entries
            XCTAssertTrue(failedUpsertEntries.isEmpty)
            let log = try String(contentsOf: ErloLogger.logFileURL, encoding: .utf8)
            XCTAssertTrue(log.contains("preview_draft_failed"))
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
            await controller.shutdown()
        }
    }

    func testProjectionFoldsDraftChangesOnlyForAcceptedUpdates() async throws {
        let generation = UUID(), session = UUID(), draftID = UUID()
        let date = Date(timeIntervalSince1970: 100)
        let draft = TranscriptionHistoryEntry(id: draftID, recordedAt: date, text: "draft")
        var state = AppState()
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(generation))

        let first = DictationUpdate(
            controllerGeneration: generation, sessionID: session, sequence: 1, phase: .recording,
            elapsedSeconds: 0, normalizedLevel: 0.5, engineLabel: "fixture", outcome: nil,
            preview: LiveTranscriptPreview(text: "draft", revision: 1),
            historyDraft: .upserted(draft)
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(first))
        XCTAssertEqual(state.dictation.preview, LiveTranscriptPreview(text: "draft", revision: 1))
        XCTAssertEqual(state.history.entries, [draft])

        let staleSequence = DictationUpdate(
            controllerGeneration: generation, sessionID: session, sequence: 1, phase: .recording,
            elapsedSeconds: 5, normalizedLevel: 0.1, engineLabel: "fixture", outcome: nil,
            preview: LiveTranscriptPreview(text: "stale sequence", revision: 2),
            historyDraft: .upserted(TranscriptionHistoryEntry(id: UUID(), recordedAt: date, text: "stale"))
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(staleSequence))
        XCTAssertEqual(state.dictation.latest, first)
        XCTAssertEqual(state.dictation.preview?.text, "draft")
        XCTAssertEqual(state.history.entries, [draft])

        let staleGeneration = DictationUpdate(
            controllerGeneration: UUID(), sessionID: session, sequence: 99, phase: .recording,
            elapsedSeconds: 5, normalizedLevel: 0.1, engineLabel: "fixture", outcome: nil,
            preview: LiveTranscriptPreview(text: "stale generation", revision: 3),
            historyDraft: .upserted(TranscriptionHistoryEntry(id: UUID(), recordedAt: date, text: "stale"))
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(staleGeneration))
        XCTAssertEqual(state.dictation.latest, first)
        XCTAssertEqual(state.dictation.preview?.text, "draft")
        XCTAssertEqual(state.history.entries, [draft])

        let updated = TranscriptionHistoryEntry(id: draftID, recordedAt: date, text: "draft updated")
        let second = DictationUpdate(
            controllerGeneration: generation, sessionID: session, sequence: 2, phase: .recording,
            elapsedSeconds: 1, normalizedLevel: 0.5, engineLabel: "fixture", outcome: nil,
            preview: LiveTranscriptPreview(text: "draft updated", revision: 2),
            historyDraft: .upserted(updated)
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(second))
        XCTAssertEqual(state.dictation.preview, LiveTranscriptPreview(text: "draft updated", revision: 2))
        XCTAssertEqual(state.history.entries, [updated])
        XCTAssertEqual(state.history.entries.first?.recordedAt, date)

        let transcribing = DictationUpdate(
            controllerGeneration: generation, sessionID: session, sequence: 3, phase: .transcribing,
            elapsedSeconds: 2, normalizedLevel: nil, engineLabel: "fixture", outcome: nil
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(transcribing))
        XCTAssertEqual(state.dictation.preview?.text, "draft updated", "transcribing preserves the preview")
        XCTAssertNotNil(state.dictation.hudPresentation)
        XCTAssertEqual(state.history.entries, [updated])

        let removed = DictationUpdate(
            controllerGeneration: generation, sessionID: session, sequence: 4, phase: .idle,
            elapsedSeconds: 2, normalizedLevel: nil, engineLabel: "fixture", outcome: .cancelled,
            historyDraft: .removed(draftID)
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(removed))
        XCTAssertTrue(state.history.entries.isEmpty, "an accepted remove change clears the draft")
        XCTAssertNil(state.dictation.preview)
        XCTAssertNil(state.dictation.hudPresentation)

        let staleRemove = DictationUpdate(
            controllerGeneration: generation, sessionID: session, sequence: 4, phase: .idle,
            elapsedSeconds: 2, normalizedLevel: nil, engineLabel: "fixture", outcome: .cancelled,
            historyDraft: .upserted(draft)
        )
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(staleRemove))
        XCTAssertTrue(state.history.entries.isEmpty, "a rejected update cannot fold a draft change")
    }

    func testPersistedHistorySchemaRemainsVersionOneWithoutDraftMarkers() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let store = TranscriptionHistoryStore(fileURL: fileURL)
        let epoch = await store.currentClearEpoch()
        let id = UUID()
        let date = Date(timeIntervalSince1970: 123)
        let saved = await store.upsertPreviewDraft(
            id: id, text: "ordinary transcript text", recordedAt: date, sessionClearEpoch: epoch
        )
        guard case let .saved(savedEntry) = saved else { return XCTFail("draft upsert must save") }

        let data = try Data(contentsOf: fileURL)
        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(document.keys), ["version", "entries"],
                       "no document field is added for drafts")
        XCTAssertEqual(document["version"] as? Int, 1)
        let entries = try XCTUnwrap(document["entries"] as? [[String: Any]])
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(Set(entries[0].keys), ["id", "recorded_at", "text"],
                           "a draft entry has exactly the three existing entry keys")
        let raw = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(raw.contains("draft"))
        XCTAssertFalse(raw.contains("preview"))

        let reloaded = await TranscriptionHistoryStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded.entries, [savedEntry], "a draft reloads as an ordinary entry")
        XCTAssertEqual(reloaded.entries.first?.text, "ordinary transcript text")
        XCTAssertEqual(reloaded.entries.first?.id, id)
        XCTAssertEqual(reloaded.entries.first?.recordedAt, date)
    }

    func testFinalRecordWithSameIdReplacesTextIdempotently() async throws {
        var projection = HistoryProjection()
        let id = UUID()
        let date = Date(timeIntervalSince1970: 100)
        let draft = TranscriptionHistoryEntry(id: id, recordedAt: date, text: "draft text")
        projection.record(.saved(draft))
        XCTAssertEqual(projection.entries, [draft])

        let final = TranscriptionHistoryEntry(id: id, recordedAt: date, text: "final text")
        projection.record(.saved(final))
        XCTAssertEqual(projection.entries.count, 1, "the same id replaces text, not appends")
        XCTAssertEqual(projection.entries.first?.text, "final text")
        XCTAssertEqual(projection.entries.first?.id, id)
        XCTAssertEqual(projection.entries.first?.recordedAt, date, "position and date are unchanged")

        let beforeRepeat = projection.entries
        projection.record(.saved(final))
        XCTAssertEqual(projection.entries, beforeRepeat, "repeating the same save is a no-op")

        let newer = TranscriptionHistoryEntry(
            recordedAt: date.addingTimeInterval(10), text: "newer entry"
        )
        projection.record(.saved(newer))
        XCTAssertEqual(projection.entries.map(\.text), ["newer entry", "final text"],
                       "a new id still inserts newest-first")

        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptionHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        let epoch = await store.currentClearEpoch()
        guard case .saved = await store.upsertPreviewDraft(
            id: id, text: "draft text", recordedAt: date, sessionClearEpoch: epoch
        ) else { return XCTFail("draft seed must save") }
        let replaced = await store.append(text: "final text", recordedAt: date.addingTimeInterval(50),
                                          replacingDraftID: id)
        guard case let .success(replacedEntry) = replaced else { return XCTFail("replace must save") }
        XCTAssertEqual(replacedEntry.id, id)
        XCTAssertEqual(replacedEntry.recordedAt, date)
        XCTAssertEqual(replacedEntry.text, "final text")
        let repeated = await store.append(text: "final text", recordedAt: date.addingTimeInterval(60),
                                          replacingDraftID: id)
        guard case let .success(repeatedEntry) = repeated else { return XCTFail("repeat must save") }
        XCTAssertEqual(repeatedEntry, replacedEntry)
        let stored = await store.load().entries
        XCTAssertEqual(stored, [replacedEntry])
    }

    func testFinalAfterClearedDraftAppendsFreshEntryAfterClear() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("history.json")
        let store = TranscriptionHistoryStore(fileURL: fileURL)
        let epoch = await store.currentClearEpoch()
        let draftID = UUID()
        let draft = await store.upsertPreviewDraft(
            id: draftID, text: "pre-clear draft", recordedAt: Date(timeIntervalSince1970: 100),
            sessionClearEpoch: epoch
        )
        guard case let .saved(draftEntry) = draft else { return XCTFail("draft seed must save") }
        let clearTime = Date(timeIntervalSince1970: 200)
        switch await store.clearAll() {
        case .success: break
        case let .failure(failure): return XCTFail("clear must succeed: \(failure)")
        }
        let finalDate = Date(timeIntervalSince1970: 201)
        let final = await store.append(text: "post-clear final", recordedAt: finalDate, replacingDraftID: draftID)
        guard case let .success(finalEntry) = final else { return XCTFail("final append must succeed") }
        XCTAssertNotEqual(finalEntry.id, draftID, "the cleared draft id is not reused")
        XCTAssertEqual(finalEntry.recordedAt, finalDate)
        XCTAssertGreaterThan(finalEntry.recordedAt, clearTime)
        let stored = await store.load().entries
        XCTAssertEqual(stored, [finalEntry], "the post-clear final is the only entry")

        var projection = HistoryProjection()
        projection.applyDraftChange(.upserted(draftEntry))
        XCTAssertEqual(projection.entries, [draftEntry])
        projection.completeClear(.success(()), completedAt: clearTime)
        XCTAssertTrue(projection.entries.isEmpty)
        projection.record(.saved(draftEntry))
        XCTAssertTrue(projection.entries.isEmpty, "a pre-clear terminal cannot resurrect the draft")
        projection.record(.saved(finalEntry))
        XCTAssertEqual(projection.entries, [finalEntry], "the existing clear guard accepts the fresh final")
    }

    func testClearBeforeFirstPreviewAndDuringFirstUpsertSuppressesTheSessionDraft() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.success("first preview"), .success("second preview"), .success("final text")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            switch await harness.historyStore.clearAll() {
            case .success: break
            case let .failure(failure): return XCTFail("clear must succeed: \(failure)")
            }
            let epochAfterClear = await harness.historyStore.currentClearEpoch()
            XCTAssertEqual(epochAfterClear, 1)

            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            let firstUpsert = try XCTUnwrap(harness.upserts.first)
            XCTAssertEqual(firstUpsert.epoch, 0, "the session captured the pre-Clear epoch at recording start")
            XCTAssertEqual(harness.upserts.count, 1)
            XCTAssertNil(harness.previewUpdates.last?.historyDraft)
            let afterFirst = await harness.historyStore.load().entries
            XCTAssertTrue(afterFirst.isEmpty, "a retired first preview inserts no draft")
            XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "first preview")

            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
            XCTAssertEqual(harness.upserts.count, 1, "later previews stop attempting preview upserts")
            let afterSecond = await harness.historyStore.load().entries
            XCTAssertTrue(afterSecond.isEmpty)

            harness.monotonic = 2
            harness.date = Date(timeIntervalSince1970: 500)
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
            let finalEntries = await harness.historyStore.load().entries
            XCTAssertEqual(finalEntries.count, 1)
            let finalEntry = try XCTUnwrap(finalEntries.first)
            XCTAssertNotEqual(finalEntry.id, firstUpsert.id)
            XCTAssertEqual(finalEntry.text, "final text")
            XCTAssertEqual(finalEntry.recordedAt, Date(timeIntervalSince1970: 500))

            var state = AppState()
            _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(controller.controllerGeneration))
            _ = AppReducer.reduce(state: &state, event: .historyCleared(
                .success(()), completedAt: Date(timeIntervalSince1970: 400)
            ))
            for update in harness.updates {
                _ = AppReducer.reduce(state: &state, event: .dictationUpdated(update))
            }
            XCTAssertEqual(state.history.entries.map(\.text), ["final text"],
                           "a later successful final still appears after Clear")

            harness.writeAudio(Data("fresh session".utf8))
            harness.transcribeQueue = [.success("fresh draft"), .success("fresh final")]
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.upserts.count == 2 }, "fresh preview upsert")
            XCTAssertEqual(harness.upserts.last?.epoch, epochAfterClear)
            let freshEntries = await harness.historyStore.load().entries
            XCTAssertEqual(freshEntries.map(\.text), ["fresh draft", "final text"])
            let freshDraftID = try XCTUnwrap(freshEntries.first?.id)
            harness.monotonic = 3
            harness.date = Date(timeIntervalSince1970: 600)
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after fresh final")
            let freshFinal = await harness.historyStore.load().entries
            XCTAssertEqual(freshFinal.map(\.text), ["fresh final", "final text"])
            XCTAssertEqual(freshFinal.first?.id, freshDraftID)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.success("first preview"), .success("second preview"), .success("final text")]
            let gate = harness.armUpsertGate()
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            var wrote = false
            for _ in 0 ..< 400 {
                if await harness.historyStore.load().entries.map(\.text) == ["first preview"] {
                    wrote = true
                    break
                }
                try? await Task.sleep(for: .milliseconds(5))
            }
            XCTAssertTrue(wrote, "the first upsert wrote before Clear")
            XCTAssertTrue(harness.previewUpdates.isEmpty, "the preview awaits its draft upsert")

            switch await harness.historyStore.clearAll() {
            case .success: break
            case let .failure(failure): return XCTFail("clear must succeed: \(failure)")
            }
            let clearedEntries = await harness.historyStore.load().entries
            XCTAssertTrue(clearedEntries.isEmpty)
            gate.open()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            XCTAssertNil(harness.previewUpdates.last?.historyDraft, "the in-flight upsert cannot re-project a Clear")
            let afterRace = await harness.historyStore.load().entries
            XCTAssertTrue(afterRace.isEmpty)
            let firstID = try XCTUnwrap(harness.upserts.first?.id)
            let lateReplay = await harness.historyStore.upsertPreviewDraft(
                id: firstID, text: "late replay", recordedAt: Date(timeIntervalSince1970: 999),
                sessionClearEpoch: 0
            )
            XCTAssertEqual(lateReplay, .retired)

            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
            XCTAssertEqual(harness.upserts.count, 1, "later previews are HUD-only after the Clear race")
            let afterLaterPreview = await harness.historyStore.load().entries
            XCTAssertTrue(afterLaterPreview.isEmpty)

            harness.monotonic = 2
            harness.date = Date(timeIntervalSince1970: 500)
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
            let finalEntries = await harness.historyStore.load().entries
            XCTAssertEqual(finalEntries.map(\.text), ["final text"])
            XCTAssertNotEqual(finalEntries.first?.id, firstID)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.success("draft one"), .success("draft two"), .success("final text")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            let before = await harness.historyStore.load().entries
            let draftEntry = try XCTUnwrap(before.first)
            let epochBefore = await harness.historyStore.currentClearEpoch()
            try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: harness.directory.path)
            defer {
                try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: harness.directory.path)
            }
            let clearResult = await harness.historyStore.clearAll()
            if case .failure = clearResult {} else { XCTFail("a non-writable store must make Clear fail") }
            let epochAfter = await harness.historyStore.currentClearEpoch()
            XCTAssertEqual(epochAfter, epochBefore)
            let afterFailed = await harness.historyStore.load().entries
            XCTAssertEqual(afterFailed, [draftEntry])
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: harness.directory.path)

            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
            let afterNext = await harness.historyStore.load().entries
            XCTAssertEqual(afterNext.first?.id, draftEntry.id)
            XCTAssertEqual(afterNext.first?.text, "draft two")
            await controller.shutdown()
        }
    }

    func testLatePreviewCompensationAfterNewSessionDoesNotDeletePreviousFinal() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("first preview")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "rev1")
        let draftID = try XCTUnwrap(harness.upserts.first?.id)

        harness.transcribeQueue = [.success("second preview")]
        let gate = harness.armUpsertGate()
        harness.yieldTick()
        await liveWaitUntil({ harness.upserts.count == 2 }, "second upsert")
        var wrote = false
        for _ in 0 ..< 400 {
            if await harness.historyStore.load().entries.map(\.text) == ["second preview"] {
                wrote = true
                break
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertTrue(wrote, "the second preview upsert wrote before returning")

        harness.transcribeQueue = [.success("FINAL ONE")]
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle")
        let afterFinal = await harness.historyStore.load().entries
        XCTAssertEqual(afterFinal.map(\.text), ["FINAL ONE"], "precondition: the final replaced the draft")
        XCTAssertEqual(afterFinal.first?.id, draftID)

        harness.transcribeQueue = []
        await controller.handleKeyDown()
        gate.open()
        try? await Task.sleep(for: .milliseconds(120))
        let afterCompensation = await harness.historyStore.load().entries
        XCTAssertEqual(afterCompensation.map(\.text), ["FINAL ONE"],
                       "a late preview from the old session must not delete the completed final entry")
        XCTAssertEqual(afterCompensation.count, 1)
        XCTAssertTrue(harness.removals.isEmpty, "compensation must not remove a finalized entry id")
        await controller.shutdown()
    }

    func testLateSecondPreviewUpsertAfterClearAndFinalDoesNotDuplicateFinal() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("first preview"), .success("second preview")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "rev1")
        let afterFirst = await harness.historyStore.load().entries
        XCTAssertEqual(afterFirst.map(\.text), ["first preview"])

        let gate = harness.armUpsertGate()
        harness.yieldTick()
        await liveWaitUntil({ harness.upserts.count == 2 }, "second upsert")
        var wroteSecond = false
        for _ in 0 ..< 400 {
            if await harness.historyStore.load().entries.map(\.text) == ["second preview"] {
                wroteSecond = true
                break
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertTrue(wroteSecond, "the second upsert wrote before Clear")
        XCTAssertFalse(harness.previewUpdates.contains { $0.preview?.revision == 2 },
                       "the second preview is still awaiting its upsert result")

        guard case .success = await harness.historyStore.clearAll() else {
            return XCTFail("clear must succeed")
        }
        let afterClear = await harness.historyStore.load().entries
        XCTAssertTrue(afterClear.isEmpty)

        harness.transcribeQueue = [.success("final text")]
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle")
        let afterFinal = await harness.historyStore.load().entries
        XCTAssertEqual(afterFinal.map(\.text), ["final text"], "one fresh post-Clear final entry")
        XCTAssertEqual(afterFinal.count, 1)
        let finalCallsAfterFinal = harness.finalCalls.count

        gate.open()
        try? await Task.sleep(for: .milliseconds(120))
        let finalEntries = await harness.historyStore.load().entries
        XCTAssertEqual(finalEntries.count, 1, "R-008/R-013: one entry per session, final remains")
        XCTAssertEqual(finalEntries.map(\.text), ["final text"])
        XCTAssertEqual(harness.finalCalls.count, finalCallsAfterFinal,
                       "late compensation must not finalize again or append a duplicate")
        await controller.shutdown()
    }

    func testClearBetweenRecordingStartAndEpochCaptureStillRetiresSession() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        let gate = harness.armEpochGate()
        harness.transcribeQueue = [.success("first preview")]
        let controller = harness.makeController()
        let down = Task { await controller.handleKeyDown() }
        await liveWaitUntil({ harness.updates.contains { $0.phase == .recording } }, "recording published")
        guard case .success = await harness.historyStore.clearAll() else { return XCTFail("clear must succeed") }
        gate.open()
        await down.value
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "rev1")
        let upsert = try XCTUnwrap(harness.upserts.first)
        let entries = await harness.historyStore.load().entries
        XCTAssertEqual(upsert.epoch, 0, "the session carries the epoch captured synchronously at recording start")
        XCTAssertTrue(entries.isEmpty, "a Clear after recording start suppresses this session's preview draft")
        await controller.shutdown()
    }


    func testShutdownWaitsForInFlightFirstPreviewCompensation() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("draft text")]
        let gate = harness.armUpsertGate()
        let controller = harness.makeController()

        await controller.handleKeyDown()
        harness.yieldTick()
        await harness.waitForTranscriptions(1)
        var wroteDraft = false
        for _ in 0 ..< 400 {
            if await harness.historyStore.load().entries.map(\.text) == ["draft text"] {
                wroteDraft = true
                break
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertTrue(wroteDraft, "the delayed upsert wrote before shutdown")
        XCTAssertTrue(harness.previewUpdates.isEmpty)

        let shutdown = Task { await controller.shutdown() }
        await liveWaitUntil({ harness.removedFiles.contains(harness.audioURL) }, "shutdown entered")
        XCTAssertFalse(harness.updates.contains { $0.outcome == .cancelled },
                       "shutdown does not publish cancelled before the compensation completes")
        gate.open()
        await shutdown.value
        XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
        let entries = await harness.historyStore.load().entries
        XCTAssertTrue(entries.isEmpty, "shutdown awaited the in-flight first-preview compensation")
        XCTAssertTrue(harness.removals.contains(try XCTUnwrap(harness.upserts.first?.id)))
    }

    func testFailedDraftRemovalKeepsEntryAndDoesNotPublishRemoved() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("preview text")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let before = await harness.historyStore.load().entries
        XCTAssertEqual(before.map(\.text), ["preview text"])

        harness.failRemove = .writeFailed
        harness.monotonic = 2
        await controller.cancelRecording()
        let last = try XCTUnwrap(harness.updates.last)
        XCTAssertEqual(last.outcome, .cancelled)
        XCTAssertNil(last.historyDraft, "a failed removal must not publish .removed")
        let entries = await harness.historyStore.load().entries
        XCTAssertEqual(entries, before, "the still-persisted draft remains in the projection")
        harness.failRemove = nil
        await controller.shutdown()
    }

    func testProjectionUpsertKeepsEntryIdentityAndRecordedAt() {
        let draft = TranscriptionHistoryEntry(
            recordedAt: Date(timeIntervalSince1970: 100), text: "draft"
        )
        let replacement = TranscriptionHistoryEntry(
            id: draft.id, recordedAt: Date(timeIntervalSince1970: 500), text: "final"
        )
        var projection = HistoryProjection()
        projection.applyDraftChange(.upserted(draft))
        projection.record(.saved(replacement))
        XCTAssertEqual(projection.entries.count, 1)
        XCTAssertEqual(projection.entries.first?.text, "final")
        XCTAssertEqual(projection.entries.first?.recordedAt, draft.recordedAt)
        XCTAssertEqual(projection.entries.first?.id, draft.id)
    }

    func testFinalWriteHoldsLivenessLockAcrossCheckAndWrite() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = TranscriptionHistoryStore(fileURL: directory.appendingPathComponent("history.json"))
        let draftID = UUID()
        let drafted = await store.upsertPreviewDraft(
            id: draftID, text: "preview text",
            recordedAt: Date(timeIntervalSince1970: 100), sessionClearEpoch: 0
        )
        guard case .saved = drafted else { return XCTFail("draft must save") }

        let liveness = HistorySessionLiveness()
        await store.setLivenessCheckHook {
            Thread.detachNewThread { liveness.revoke() }
            Thread.sleep(forTimeInterval: 0.05)
        }
        let result = await store.append(
            text: "final text",
            recordedAt: Date(timeIntervalSince1970: 200),
            replacingDraftID: draftID,
            sessionLiveness: liveness
        )
        await store.setLivenessCheckHook(nil)
        guard case let .success(entry) = result else { return XCTFail("the in-flight write keeps the lock") }
        XCTAssertEqual(entry.id, draftID)
        for _ in 0 ..< 400 {
            if !liveness.isLive { break }
            try? await Task.sleep(for: .milliseconds(2))
        }
        XCTAssertFalse(liveness.isLive, "revoke completes only after the serialized write")
        let entries = await store.load().entries
        XCTAssertEqual(entries.map(\.text), ["final text"])

        let late = await store.append(
            text: "late final",
            recordedAt: Date(timeIntervalSince1970: 300),
            replacingDraftID: draftID,
            sessionLiveness: liveness
        )
        XCTAssertEqual(late, .failure(.writeFailed))
        let afterLate = await store.load().entries
        XCTAssertEqual(afterLate.map(\.text), ["final text"])
    }

    func testPendingAcceptanceFromEarlierSessionIsDrainedBeforeShutdownReturns() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("first preview")]
        let firstGate = harness.armUpsertGate()
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await harness.waitForTranscriptions(1)
        for _ in 0 ..< 400 {
            let entries = await harness.historyStore.load().entries
            if entries.map(\.text) == ["first preview"] { break }
            try? await Task.sleep(for: .milliseconds(5))
        }
        let draftedEntries = await harness.historyStore.load().entries
        XCTAssertEqual(draftedEntries.map(\.text), ["first preview"])
        XCTAssertTrue(harness.previewUpdates.isEmpty)
        let firstDraftID = try XCTUnwrap(harness.upserts.first?.id)

        harness.transcribeQueue = [.success("first final")]
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after first final")

        harness.writeAudio(Data("second session audio".utf8))
        harness.transcribeQueue = [.success("second preview")]
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.upserts.count == 2 }, "second-session preview upsert")
        XCTAssertEqual(harness.upserts.last?.text, "second preview")

        let removeGate = harness.armRemoveGate()
        firstGate.open()
        await liveWaitUntil({ harness.removals.contains(firstDraftID) }, "first-session compensation removal")
        let shutdown = Task { await controller.shutdown() }
        try? await Task.sleep(for: .milliseconds(30))
        removeGate.open()
        await shutdown.value
        let entries = await harness.historyStore.load().entries
        XCTAssertFalse(entries.contains(where: { $0.id == firstDraftID }),
                       "shutdown drained the earlier session's pending acceptance compensation")
        XCTAssertEqual(entries.map(\.text), ["first final"],
                       "the cancelled second-session draft is also removed before shutdown returns")
    }
}

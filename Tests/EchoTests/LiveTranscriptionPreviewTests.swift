import AVFoundation
import Foundation
import XCTest

@testable import Echo

final class LiveTranscriptionPreviewTests: OfflineTestCase {
    func testPreviewCadenceStartsAtThreeSecondsAndDoesNotOverlap() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.useTickSleep = true
        harness.transcribeSuspends = true
        let controller = harness.makeController()

        await controller.handleKeyDown()
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "first tick sleep")
        XCTAssertEqual(harness.tickSleep.intervalsRecorded, [3.0])
        XCTAssertTrue(harness.transcribedURLs.isEmpty, "no preview before the first 3 s tick")

        harness.tickSleep.releaseNext()
        await harness.waitForPendingTranscriptions()
        XCTAssertEqual(harness.transcribedURLs.count, 1)
        XCTAssertEqual(harness.tickSleep.pendingCount, 0, "no next tick while a preview is in flight")
        XCTAssertEqual(harness.tickSleep.intervalsRecorded, [3.0])

        harness.completeTranscription(with: .success("first preview"))
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "sleep after first attempt")
        XCTAssertEqual(harness.tickSleep.intervalsRecorded, [3.0, 3.0],
                       "next tick is 3 s after the attempt returned")
        XCTAssertEqual(harness.transcribedURLs.count, 1)

        harness.tickSleep.releaseNext()
        await harness.waitForPendingTranscriptions()
        XCTAssertEqual(harness.transcribedURLs.count, 2)
        XCTAssertEqual(harness.tickSleep.pendingCount, 0, "still at most one preview request in flight")
        harness.completeTranscription(with: .success("second preview"))
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "sleep after second attempt")
        XCTAssertEqual(harness.tickSleep.intervalsRecorded, [3.0, 3.0, 3.0])

        let snapshotsBeforeRelease = harness.snapshotURLs.count
        harness.monotonic = 2
        let release = Task { await controller.handleKeyUp() }
        await harness.waitForTranscriptions(3)
        XCTAssertEqual(harness.transcribedURLs.last, harness.audioURL, "the final call owns the release")
        harness.tickSleep.releaseNext()
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(harness.snapshotURLs.count, snapshotsBeforeRelease, "no preview starts after release")
        XCTAssertEqual(harness.tickSleep.intervalsRecorded.count, 3, "no further tick is scheduled after release")

        harness.completeTranscription(with: .success("final text"))
        await release.value
        XCTAssertEqual(harness.outputTexts, ["final text"])
        await controller.shutdown()
    }

    func testWholeBufferSnapshotAtTickIsSelfContainedAndRemovedAfterAttempt() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.writeAudio(Data("AAAA".utf8))
        harness.transcribeSuspends = true
        let controller = harness.makeController()

        await controller.handleKeyDown()
        harness.yieldTick()
        await harness.waitForPendingTranscriptions(1)
        XCTAssertEqual(harness.snapshotURLs.count, 1)
        let firstSnapshot = harness.snapshotURLs[0]
        XCTAssertNotEqual(firstSnapshot, harness.audioURL, "previews use a snapshot, not the live recording")
        XCTAssertEqual(try Data(contentsOf: firstSnapshot), Data("AAAA".utf8), "snapshot is the whole buffer so far")

        harness.writeAudio(Data("AAAABBBB".utf8))
        XCTAssertEqual(try Data(contentsOf: firstSnapshot), Data("AAAA".utf8),
                       "changing the recording while the attempt is in flight does not change its snapshot")
        harness.completeTranscription(with: .success("first preview"))
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        XCTAssertFalse(FileManager.default.fileExists(atPath: firstSnapshot.path),
                       "snapshot is removed once its consumer returns")

        harness.yieldTick()
        await harness.waitForPendingTranscriptions(1)
        XCTAssertEqual(harness.snapshotURLs.count, 2)
        let secondSnapshot = harness.snapshotURLs[1]
        XCTAssertNotEqual(firstSnapshot, secondSnapshot, "each tick gets a unique snapshot URL")
        XCTAssertEqual(try Data(contentsOf: secondSnapshot), Data("AAAABBBB".utf8),
                       "the second snapshot is the larger whole recording")
        harness.writeAudio(Data("AAAABBBBCCCC".utf8))
        XCTAssertEqual(try Data(contentsOf: secondSnapshot), Data("AAAABBBB".utf8))
        harness.completeTranscription(with: .success("second preview"))
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        XCTAssertFalse(FileManager.default.fileExists(atPath: secondSnapshot.path))

        harness.monotonic = 2
        let release = Task { await controller.handleKeyUp() }
        await harness.waitForTranscriptions(3)
        XCTAssertEqual(harness.transcribedURLs.last, harness.audioURL,
                       "the final call gets the finalized whole recording")
        XCTAssertEqual(harness.transcribedURLs.prefix(2).map(\.lastPathComponent),
                       [firstSnapshot.lastPathComponent, secondSnapshot.lastPathComponent])
        harness.completeTranscription(with: .success("final text"))
        await release.value
        XCTAssertTrue(harness.removedFiles.contains(harness.audioURL))
        await controller.shutdown()
    }

    func testAcceptedPreviewPublishesRevisionAndNeverInserts() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success(" first preview "), .success(" second preview "), .success(" final text ")]
        let controller = harness.makeController()

        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let first = try XCTUnwrap(harness.previewUpdates.first { $0.preview?.revision == 1 })
        XCTAssertEqual(first.preview, LiveTranscriptPreview(text: "first preview", revision: 1))
        XCTAssertEqual(first.phase, .recording)
        XCTAssertNil(first.outcome)
        XCTAssertTrue(harness.outputTexts.isEmpty, "a preview never reaches insertion")

        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        let second = try XCTUnwrap(harness.previewUpdates.last)
        XCTAssertEqual(second.preview, LiveTranscriptPreview(text: "second preview", revision: 2))
        XCTAssertTrue(harness.outputTexts.isEmpty)
        XCTAssertTrue(harness.updates.allSatisfy { $0.outcome == nil }, "no final outcome exists yet")
        XCTAssertEqual(harness.transcribedURLs.count, 2)

        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        XCTAssertEqual(harness.outputTexts, ["final text"], "only the final transcript is inserted")
        XCTAssertNil(harness.updates.last?.preview)

        harness.writeAudio(Data("second-session".utf8))
        harness.transcribeQueue = [.success("fresh session preview")]
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({
            harness.updates.contains { $0.phase == .recording && $0.preview?.revision == 1
                && $0.preview?.text == "fresh session preview" }
        }, "revision restarts at 1 in a new session")
        XCTAssertEqual(harness.updates.last?.preview?.revision, 1)
        await controller.shutdown()
    }

    func testDisabledLiveTranscriptionMakesOnlyTheFinalCall() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("final only")]
        let controller = harness.makeController(liveTranscriptionEnabled: false)

        await controller.handleKeyDown()
        harness.yieldTick()
        try? await Task.sleep(for: .milliseconds(20))
        XCTAssertTrue(harness.transcribedURLs.isEmpty, "no preview request before release")
        XCTAssertTrue(harness.snapshotURLs.isEmpty, "no snapshot is made when live transcription is off")

        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        XCTAssertEqual(harness.transcribedURLs, [harness.audioURL], "only the final recording is sent")
        XCTAssertTrue(harness.snapshotURLs.isEmpty)
        XCTAssertTrue(harness.previewUpdates.isEmpty)
        XCTAssertEqual(harness.outputTexts, ["final only"])
        let entries = await harness.historyStore.load().entries
        XCTAssertEqual(entries.map(\.text), ["final only"])
        await controller.shutdown()
    }

    func testPreviewFailuresAndEmptyResultsAreIgnoredAndNextTickIsTheRetry() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.useTickSleep = true
        harness.attemptTimeout = 0.05
        harness.transcribeQueue = [
            .failure(.api(statusCode: 500, reason: "synthetic failure")),
            .success("   "),
            .success("recovered"),
            .success("after timeout"),
            .success("store failure preview"),
            .success("final text"),
        ]
        let controller = harness.makeController()

        await controller.handleKeyDown()

        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 })
        harness.tickSleep.releaseNext()
        await harness.waitForTranscriptions(1)
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "next tick after failed preview")
        XCTAssertTrue(harness.previewUpdates.isEmpty)
        let entriesAfterFailure = await harness.historyStore.load().entries
        XCTAssertTrue(entriesAfterFailure.isEmpty)

        harness.tickSleep.releaseNext()
        await harness.waitForTranscriptions(2)
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "next tick after empty preview")
        XCTAssertTrue(harness.previewUpdates.isEmpty)
        XCTAssertEqual(harness.transcribedURLs.count, 2, "a failed preview is not retried immediately")

        harness.tickSleep.releaseNext()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "recovered")
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 })

        harness.transcribeSuspends = true
        harness.tickSleep.releaseNext()
        await harness.waitForPendingTranscriptions(1)
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "next tick after timeout")
        XCTAssertEqual(harness.previewUpdates.last?.preview?.revision, 1, "timeout changed nothing")
        harness.completeTranscription(with: .success("late preview result"))
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(harness.previewUpdates.last?.preview?.revision, 1, "the timed-out result is dropped")
        XCTAssertEqual(harness.enumeratedPreviewTexts(), ["recovered"])

        harness.transcribeSuspends = false
        harness.tickSleep.releaseNext()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "after timeout")
        await liveWaitUntil({ harness.tickSleep.pendingCount == 1 })

        let beforeFailure = await harness.historyStore.load().entries
        harness.failUpsert = .writeFailed
        harness.tickSleep.releaseNext()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 3 } }, "revision 3")
        XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "store failure preview")
        XCTAssertNil(harness.previewUpdates.last?.historyDraft, "a failed draft write publishes no draft change")
        let entriesAfterFailedUpsert = await harness.historyStore.load().entries
        XCTAssertEqual(entriesAfterFailedUpsert, beforeFailure)
        XCTAssertTrue(harness.updates.allSatisfy { $0.outcome == nil })

        harness.failUpsert = nil
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        XCTAssertEqual(harness.outputTexts, ["final text"])
        await controller.shutdown()
    }

    func testPreviewLoopStopsAtReleaseCancelShutdownAndLateResultsAreDropped() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeSuspends = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await harness.waitForPendingTranscriptions(1)

            harness.monotonic = 2
            let release = Task { await controller.handleKeyUp() }
            await harness.waitForPendingTranscriptions(2)
            harness.completeTranscription(at: 0, with: .success("late preview after release"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertTrue(harness.previewUpdates.isEmpty, "a preview finishing after release is dropped")
            XCTAssertTrue(harness.upserts.isEmpty)
            let entriesBeforeFinal = await harness.historyStore.load().entries
            XCTAssertTrue(entriesBeforeFinal.isEmpty)
            harness.completeTranscription(at: 0, with: .success("final text"))
            await release.value
            XCTAssertEqual(harness.outputTexts, ["final text"])
            let finalEntries = await harness.historyStore.load().entries
            XCTAssertEqual(finalEntries.map(\.text), ["final text"])

            let snapshotsBefore = harness.snapshotURLs.count
            harness.yieldTick()
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertEqual(harness.snapshotURLs.count, snapshotsBefore, "no tick starts after release")
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeSuspends = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await harness.waitForPendingTranscriptions(1)
            harness.monotonic = 2
            await controller.cancelRecording()
            XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
            let snapshotsAfterCancel = harness.snapshotURLs.count
            harness.yieldTick()
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertEqual(harness.snapshotURLs.count, snapshotsAfterCancel, "no tick starts after cancel")
            let entriesAfterCancel = await harness.historyStore.load().entries
            XCTAssertTrue(entriesAfterCancel.isEmpty)

            harness.writeAudio(Data("new session audio".utf8))
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.pendingTranscriptionCount >= 2 }, "old and new preview consumers")
            harness.completeTranscription(at: 0, with: .success("stale old session preview"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertTrue(harness.previewUpdates.isEmpty, "the old session result cannot change the new session")
            harness.completeTranscription(at: 0, with: .success("new session preview"))
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "new preview")
            XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "new session preview")
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeSuspends = true
            harness.transcribeCancelsOnTaskCancellation = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await harness.waitForPendingTranscriptions(1)
            let cancelledSnapshot = try XCTUnwrap(harness.snapshotURLs.last)
            await controller.shutdown()
            XCTAssertTrue(harness.removedFiles.contains(cancelledSnapshot),
                          "shutdown awaited the synchronously cancelled preview's snapshot cleanup")
            harness.completeTranscription(with: .success("late preview after shutdown"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertTrue(harness.previewUpdates.isEmpty)
            XCTAssertTrue(harness.upserts.isEmpty)
            let entriesAfterShutdown = await harness.historyStore.load().entries
            XCTAssertTrue(entriesAfterShutdown.isEmpty)
        }
    }

    func testPreviewHistoryWriteRacingCancelCannotLeaveEntry() async throws {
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
        XCTAssertTrue(wroteDraft, "the delayed upsert wrote before cancel")
        XCTAssertTrue(harness.previewUpdates.isEmpty, "the preview is not published before its draft await returns")

        harness.monotonic = 2
        let cancel = Task { await controller.cancelRecording() }
        await liveWaitUntil({ harness.removedFiles.contains(harness.audioURL) }, "cancel entered")
        XCTAssertNotEqual(harness.updates.last?.outcome, .cancelled,
                          "cancel does not publish before the in-flight draft compensation completes")
        gate.open()
        await cancel.value
        XCTAssertEqual(harness.updates.last?.outcome, .cancelled)

        var compensated = false
        for _ in 0 ..< 400 {
            if await harness.historyStore.load().entries.isEmpty {
                compensated = true
                break
            }
            try? await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertTrue(compensated, "the in-flight draft write is removed/retired after cancel")
        XCTAssertTrue(harness.previewUpdates.isEmpty, "a cancelled preview never publishes")

        let upsert = try XCTUnwrap(harness.upserts.first)
        let replay = await harness.historyStore.upsertPreviewDraft(
            id: upsert.id, text: "replay", recordedAt: Date(timeIntervalSince1970: 999),
            sessionClearEpoch: upsert.epoch
        )
        XCTAssertEqual(replay, .retired, "a later replay of the retired id cannot recreate an entry")
        let entriesAfterReplay = await harness.historyStore.load().entries
        XCTAssertTrue(entriesAfterReplay.isEmpty)
        XCTAssertTrue(harness.removals.contains(upsert.id))
    }

    func testFinalSuccessWithPreviewReplacesDraftAndInsertsOnlyFinalText() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("first preview"), .success("second preview"), .success("final answer")]
        let controller = harness.makeController()

        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")

        let draftEntries = await harness.historyStore.load().entries
        XCTAssertEqual(draftEntries.map(\.text), ["second preview"])
        let draft = try XCTUnwrap(draftEntries.first)
        XCTAssertEqual(harness.upserts.map(\.id), [draft.id, draft.id], "one stable draft id per session")
        XCTAssertEqual(harness.upserts.map(\.recordedAt), [draft.recordedAt, draft.recordedAt])
        XCTAssertEqual(Set(harness.upserts.map(\.epoch)).count, 1)

        harness.monotonic = 2
        harness.date = Date(timeIntervalSince1970: 500)
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")

        let entries = await harness.historyStore.load().entries
        XCTAssertEqual(entries.count, 1, "the draft is replaced, not appended in addition")
        XCTAssertEqual(entries.first?.id, draft.id)
        XCTAssertEqual(entries.first?.recordedAt, draft.recordedAt, "draft identity and recordedAt survive the final")
        XCTAssertEqual(entries.first?.text, "final answer")
        XCTAssertEqual(harness.outputTexts, ["final answer"], "only the final transcript is inserted once")
        XCTAssertFalse(harness.outputTexts.contains("first preview"))
        XCTAssertFalse(harness.outputTexts.contains("second preview"))
        XCTAssertEqual(harness.finalCalls.count, 1)
        XCTAssertEqual(harness.finalCalls.first?.draftID, draft.id)
        XCTAssertEqual(harness.updates.last?.outcome?.savedEntry?.id, draft.id)
        await controller.shutdown()
    }

    func testFinalFailureOrEmptyKeepsPreviewEntryAndNeverInserts() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [
                .success("preview entry"),
                .failure(.api(statusCode: 500, reason: "synthetic failure")),
                .failure(.transportUnavailable),
            ]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after retried failure")
            XCTAssertEqual(harness.transcribedURLs.count, 3, "preview + exactly two final attempts")
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertTrue((0.8 ... 1.2).contains(harness.retryDelays[0]))
            XCTAssertEqual(harness.outputTexts, [])
            let failedEntries = await harness.historyStore.load().entries
            XCTAssertEqual(failedEntries.map(\.text), ["preview entry"])
            XCTAssertEqual(harness.updates.last?.outcome, .transcriptionFailed("network request failed"))
            XCTAssertNil(harness.updates.last?.preview)
            XCTAssertNil(harness.projection(for: controller).hudPresentation, "HUD hides at idle")
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.success("preview entry"), .success(" \n\t ")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after empty final")
            XCTAssertEqual(harness.transcribedURLs.count, 2, "preview + one final attempt, no retry")
            XCTAssertTrue(harness.retryDelays.isEmpty)
            XCTAssertEqual(harness.outputTexts, [])
            XCTAssertEqual(harness.updates.last?.outcome, .emptyTranscript)
            let emptyEntries = await harness.historyStore.load().entries
            XCTAssertEqual(emptyEntries.map(\.text), ["preview entry"])
            XCTAssertNil(harness.projection(for: controller).hudPresentation)
            await controller.shutdown()
        }
    }

    func testPreviewRequestsUseOnlyTheConfiguredTranscribeSeam() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [
            .success("preview one"),
            .success("preview two"),
            .failure(.transportUnavailable),
            .success("final via seam"),
        ]
        harness.retryFraction = 0.5
        let controller = harness.makeController()

        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 2 } }, "revision 2")
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after retried final")
        XCTAssertEqual(harness.outputTexts, ["final via seam"])

        let snapshots = harness.snapshotURLs
        XCTAssertEqual(snapshots.count, 2)
        let urls = harness.transcribedURLs
        XCTAssertEqual(urls.count, 4)
        XCTAssertEqual(Array(urls.prefix(2)), snapshots, "both previews use the snapshot URLs from the one seam")
        XCTAssertEqual(Array(urls.suffix(2)), [harness.audioURL, harness.audioURL],
                       "both final attempts reuse the finalized whole-file URL")
        XCTAssertFalse(snapshots.contains(harness.audioURL))
        XCTAssertEqual(Set(snapshots).count, 2)
        XCTAssertEqual(harness.finalCalls.count, 1)
        let seamEntries = await harness.historyStore.load().entries
        XCTAssertEqual(seamEntries.map(\.text), ["final via seam"])
        await controller.shutdown()
    }

    func testNoRollingWindowReconcilerOrSecondTranscribeSeamIsBuilt() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.useTickSleep = true
        harness.transcribeSuspends = true
        let tickCount = 12
        let controller = harness.makeController()

        await controller.handleKeyDown()
        var audioBytes = Data()
        for tick in 1 ... tickCount {
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "tick \(tick) sleep")
            audioBytes.append(Data(repeating: UInt8(tick), count: 1000))
            harness.writeAudio(audioBytes)
            harness.tickSleep.releaseNext()
            await harness.waitForPendingTranscriptions(1)
            let snapshot = try XCTUnwrap(harness.snapshotURLs.last)
            XCTAssertEqual(harness.transcribedURLs.last, snapshot)
            XCTAssertEqual(try Data(contentsOf: snapshot), audioBytes,
                           "tick \(tick) sends the whole buffer as it exists at that tick")
            harness.completeTranscription(with: .success("provider-\(tick)"))
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == UInt64(tick) } },
                                "revision \(tick)")
            XCTAssertEqual(harness.previewUpdates.last?.preview?.text, "provider-\(tick)",
                           "preview text is exactly that tick's provider return, never a merge")
        }
        XCTAssertEqual(harness.tickSleep.pendingCount, 1, "the next 3 s tick is waiting after tick 12")
        XCTAssertEqual(Array(harness.tickSleep.intervalsRecorded.prefix(tickCount)),
                       Array(repeating: 3.0, count: tickCount), "the 12 ticks span 36 s at 3 s each")
        XCTAssertEqual(harness.snapshotURLs.count, tickCount)

        harness.transcribeSuspends = false
        harness.transcribeQueue = [.success("final-answer")]
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        let rolledEntries = await harness.historyStore.load().entries
        XCTAssertEqual(rolledEntries.map(\.text), ["final-answer"])
        XCTAssertNil(harness.updates.last?.preview)

        let source = try String(
            contentsOf: TestPaths.worktreeRoot.appendingPathComponent("Sources/superwhisper/DictationController.swift"),
            encoding: .utf8
        )
        let lowercased = source.lowercased()
        for forbidden in ["rolling", "window", "reconcil", "overlap", "stitch", "merge", "30.0"] {
            XCTAssertFalse(lowercased.contains(forbidden),
                           "the preview/controller path must not build deferred scope: \(forbidden)")
        }
        for endpoint in ["urlsession", "/v1/audio", "generatecontent", "http"] {
            XCTAssertFalse(lowercased.contains(endpoint),
                           "the controller must not add another provider endpoint: \(endpoint)")
        }
        XCTAssertEqual(source.components(separatedBy: "dependencies.transcribe").count - 1, 1,
                       "exactly one transcribe call site exists")
        XCTAssertEqual(
            source.components(separatedBy: "let transcribe: @Sendable (URL) async -> Result<String, TranscriptionError>")
                .count - 1,
            1,
            "exactly one transcribe closure seam exists"
        )
        await controller.shutdown()
    }

    func testFinalCommittedDuringStalePreviewCompensationRemainsAuthoritative() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("accepted preview")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "rev1")
        let accepted = await harness.historyStore.load().entries
        XCTAssertEqual(accepted.map(\.text), ["accepted preview"])

        harness.transcribeQueue = [.success("stale late preview")]
        let firstGate = harness.armPreUpsertGate()
        harness.yieldTick()
        await liveWaitUntil({ harness.upserts.count == 2 }, "second upsert attempted")
        let blocked = await harness.historyStore.load().entries
        XCTAssertEqual(blocked.map(\.text), ["accepted preview"],
                       "the second preview upsert is gated before its store write")

        harness.transcribeSuspends = true
        harness.monotonic = 2
        let release = Task { await controller.handleKeyUp() }
        await harness.waitForPendingTranscriptions(1)
        let compensationGate = harness.armPreUpsertGate()

        firstGate.open()
        await liveWaitUntil({ harness.upserts.count == 3 }, "compensation upsert attempted")
        let afterStale = await harness.historyStore.load().entries
        XCTAssertEqual(afterStale.map(\.text), ["stale late preview"], "the stale upsert wrote before the final")

        harness.completeTranscription(with: .success("FINAL ANSWER"))
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")
        XCTAssertEqual(harness.outputTexts, ["FINAL ANSWER"])
        let afterFinal = await harness.historyStore.load().entries
        XCTAssertEqual(afterFinal.map(\.text), ["FINAL ANSWER"])

        compensationGate.open()
        try? await Task.sleep(for: .milliseconds(120))
        await release.value
        let finalEntries = await harness.historyStore.load().entries
        XCTAssertEqual(finalEntries.map(\.text), ["FINAL ANSWER"],
                       "R-013: a late preview write cannot overwrite the final transcript")
        XCTAssertEqual(finalEntries.count, 1)
        XCTAssertEqual(harness.finalCalls.count, 1, "compensation must not finalize again")
        XCTAssertEqual(harness.outputTexts, ["FINAL ANSWER"])
        await controller.shutdown()
    }


    func testWholeBufferSnapshotIsDecodableByAVAudioFileAndKeepsWholeBuffer() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pcmURL = directory.appendingPathComponent("active.pcm")
        let inputFormat = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000,
                                                      channels: 2, interleaved: false))
        let targetFormat = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                                       channels: 1, interleaved: false))
        let converter = try XCTUnwrap(AudioTapConverter(from: inputFormat, to: targetFormat))
        let firstInput = try makeTapBuffer(format: inputFormat, frames: 4_800, frequency: 0.08)
        let first = try XCTUnwrap(converter.convert(firstInput))
        XCTAssertEqual(first.format.sampleRate, 16_000)
        XCTAssertEqual(first.format.channelCount, 1)
        XCTAssertTrue((1_590 ... 1_601).contains(Int(first.frameLength)),
                      "48 kHz stereo is converted to 16 kHz mono without losing the tap")
        try appendTapBuffer(first, to: pcmURL)

        let snapshot1 = try XCTUnwrap(DictationDependencies.snapshotWholeFile(pcmURL))
        defer { try? FileManager.default.removeItem(at: snapshot1) }
        XCTAssertNotEqual(snapshot1, pcmURL)
        XCTAssertEqual(snapshot1.pathExtension, "wav")
        let firstRead = try AVAudioFile(forReading: snapshot1)
        XCTAssertEqual(firstRead.processingFormat.sampleRate, 16_000)
        XCTAssertEqual(firstRead.processingFormat.channelCount, 1)
        XCTAssertEqual(firstRead.length, AVAudioFramePosition(first.frameLength),
                       "the snapshot contains exactly the whole buffer captured so far")
        let firstSummary = AudioRecorder.captureSummary(snapshot1)
        XCTAssertTrue(firstSummary.hasPrefix("decoded_frames=\(first.frameLength) "), firstSummary)
        XCTAssertFalse(firstSummary.hasSuffix("peak=0.0"), firstSummary)

        let secondInput = try makeTapBuffer(format: inputFormat, frames: 4_800, frequency: 0.11)
        let second = try XCTUnwrap(converter.convert(secondInput))
        try appendTapBuffer(second, to: pcmURL)
        let snapshot2 = try XCTUnwrap(DictationDependencies.snapshotWholeFile(pcmURL))
        defer { try? FileManager.default.removeItem(at: snapshot2) }
        XCTAssertNotEqual(snapshot1, snapshot2)
        XCTAssertEqual(snapshot2.pathExtension, "wav")
        XCTAssertEqual(try AVAudioFile(forReading: snapshot2).length,
                       AVAudioFramePosition(first.frameLength + second.frameLength),
                       "a later tick snapshots the larger whole buffer")
        XCTAssertEqual(try AVAudioFile(forReading: snapshot1).length,
                       AVAudioFramePosition(first.frameLength),
                       "an earlier snapshot is self-contained and never changes")
        XCTAssertEqual(try Data(contentsOf: pcmURL).count % MemoryLayout<Float>.size, 0)
    }

    func testFinalM4AKeepsSixteenKilohertzMonoAACFormat() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let floatCount = 8_000
        let format = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                                 channels: 1, interleaved: false))
        let source = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(floatCount)))
        source.frameLength = AVAudioFrameCount(floatCount)
        let samples = try XCTUnwrap(source.floatChannelData?[0])
        for index in 0 ..< floatCount {
            samples[index] = sin(Float(index) * 0.05) * 0.4
        }
        let data = Data(bytes: samples, count: floatCount * MemoryLayout<Float>.size)
        let m4a = directory.appendingPathComponent("final.m4a")
        XCTAssertTrue(AudioRecorder.writeM4A(pcmFloatData: data, to: m4a))
        let file = try AVAudioFile(forReading: m4a)
        XCTAssertEqual(file.processingFormat.sampleRate, 16_000)
        XCTAssertEqual(file.processingFormat.channelCount, 1)
        XCTAssertEqual(file.fileFormat.streamDescription.pointee.mFormatID, kAudioFormatMPEG4AAC)
        XCTAssertEqual(file.length, AVAudioFramePosition(floatCount))
        let summary = AudioRecorder.captureSummary(m4a)
        XCTAssertTrue(summary.hasPrefix("decoded_frames=\(floatCount) "), summary)
        XCTAssertEqual(m4a.pathExtension, "m4a")
    }

}

private extension DictationOutcome {
    var savedEntry: TranscriptionHistoryEntry? {
        guard case let .output(_, .saved(entry)) = self else { return nil }
        return entry
    }
}

private extension LiveHarness {
    func enumeratedPreviewTexts() -> [String] {
        var seen: [UInt64: String] = [:]
        for update in previewUpdates {
            if let preview = update.preview { seen[preview.revision] = preview.text }
        }
        return seen.keys.sorted().compactMap { seen[$0] }
    }
}


private func makeTapBuffer(
    format: AVAudioFormat,
    frames: AVAudioFrameCount,
    frequency: Float
) throws -> AVAudioPCMBuffer {
    let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
    buffer.frameLength = frames
    let channels = try XCTUnwrap(buffer.floatChannelData)
    for channel in 0 ..< Int(format.channelCount) {
        for index in 0 ..< Int(frames) {
            channels[channel][index] = sin(Float(index) * frequency) * 0.25
        }
    }
    return buffer
}

private func appendTapBuffer(_ buffer: AVAudioPCMBuffer, to url: URL) throws {
    let frames = Int(buffer.frameLength)
    let samples = try XCTUnwrap(buffer.floatChannelData?[0])
    let data = Data(bytes: samples, count: frames * MemoryLayout<Float>.size)
    if FileManager.default.fileExists(atPath: url.path) {
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    } else {
        try data.write(to: url)
    }
}

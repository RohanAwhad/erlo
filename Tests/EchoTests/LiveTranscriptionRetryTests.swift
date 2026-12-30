import Foundation
import XCTest

@testable import Echo

final class LiveTranscriptionRetryTests: OfflineTestCase {
    func testTransientClassificationMatrixAndExactlyOneRetry() async throws {
        let transient: [TranscriptionError] = [
            .transportUnavailable,
            .api(statusCode: 408, reason: "timeout"),
            .api(statusCode: 429, reason: "rate"),
            .api(statusCode: 500, reason: "server"),
            .api(statusCode: 503, reason: "unavailable"),
            .api(statusCode: 599, reason: "server"),
        ]
        for error in transient {
            XCTAssertTrue(TranscriptionError.isTransient(error), "\(error) must be transient")
        }
        let nonTransient: [TranscriptionError] = [
            .api(statusCode: 400, reason: "bad"),
            .api(statusCode: 401, reason: "auth"),
            .api(statusCode: 403, reason: "auth"),
            .api(statusCode: 404, reason: "missing"),
            .api(statusCode: 422, reason: "invalid"),
            .audioUnreadable,
            .malformedResponse,
        ]
        for error in nonTransient {
            XCTAssertFalse(TranscriptionError.isTransient(error), "\(error) must not be transient")
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.failure(.api(statusCode: 503, reason: "synthetic")), .success("retried text")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after retry success")
            XCTAssertEqual(harness.transcribedURLs.count, 2, "one failure + one retry, no third attempt")
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertEqual(harness.outputTexts, ["retried text"])
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.failure(.transportUnavailable), .failure(.api(statusCode: 500, reason: "boom"))]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after retried failure")
            XCTAssertEqual(harness.transcribedURLs.count, 2)
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertEqual(harness.outputTexts, [])
            XCTAssertEqual(harness.updates.last?.outcome, .transcriptionFailed("boom"))
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.success("first attempt works")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after first success")
            XCTAssertEqual(harness.transcribedURLs.count, 1)
            XCTAssertTrue(harness.retryDelays.isEmpty)
            XCTAssertEqual(harness.outputTexts, ["first attempt works"])
            await controller.shutdown()
        }
    }

    func testNonTransientFailuresAndEmptyTranscriptAreNotRetried() async throws {
        let failures: [TranscriptionError] = [
            .api(statusCode: 400, reason: "bad"),
            .api(statusCode: 401, reason: "unauthorized"),
            .api(statusCode: 403, reason: "forbidden"),
            .api(statusCode: 404, reason: "missing"),
            .api(statusCode: 422, reason: "invalid"),
            .audioUnreadable,
            .malformedResponse,
        ]
        for error in failures {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.failure(error)]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after non-transient failure")
            XCTAssertEqual(harness.transcribedURLs.count, 1, "\(error) must not retry")
            XCTAssertTrue(harness.retryDelays.isEmpty, "\(error) must not enter the retry gap")
            XCTAssertEqual(harness.updates.last?.outcome, .transcriptionFailed(error.shortReason))
            XCTAssertTrue(harness.outputTexts.isEmpty)
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
            await controller.shutdown()
        }

        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success(" \n\t ")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after empty success")
        XCTAssertEqual(harness.transcribedURLs.count, 1, "an empty transcript is never retried")
        XCTAssertTrue(harness.retryDelays.isEmpty)
        XCTAssertEqual(harness.updates.last?.outcome, .emptyTranscript)
        XCTAssertTrue(harness.outputTexts.isEmpty)
        await controller.shutdown()
    }

    func testRetryGapJitterIsWithinClosedRange() async throws {
        for (fraction, expected) in [(0.0, 0.8), (1.0, 1.2), (0.25, 0.9)] {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.retryFraction = fraction
            harness.transcribeQueue = [.failure(.transportUnavailable), .success("ok")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after jittered retry")
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertEqual(try XCTUnwrap(harness.retryDelays.first), expected, accuracy: 0.0001,
                           "delay = 0.8 + 0.4 * fraction")
            XCTAssertEqual(harness.transcribedURLs.count, 2)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.retryFraction = 1
            let controller = harness.makeController()
            harness.transcribeQueue = [.success("first success")]
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle")
            XCTAssertTrue(harness.retryDelays.isEmpty)
            await controller.shutdown()
        }
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.failure(.api(statusCode: 401, reason: "unauthorized"))]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle")
            XCTAssertTrue(harness.retryDelays.isEmpty)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.transcribeQueue = [.failure(.transportUnavailable)]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await harness.waitForTranscriptions(1)
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertEqual(harness.transcribedURLs.count, 1)
            XCTAssertTrue(harness.retryDelays.isEmpty, "only the final attempt loop uses jitter/sleep")
            XCTAssertTrue(harness.previewUpdates.isEmpty)
            await controller.shutdown()
        }
    }

    func testCancelAndShutdownDuringRetryGapStopImmediately() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.retrySleepSuspends = true
            harness.transcribeQueue = [.failure(.transportUnavailable)]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            let release = Task { await controller.handleKeyUp() }
            await harness.waitForPendingRetrySleep(1)
            XCTAssertEqual(harness.transcribedURLs.count, 1)
            release.cancel()
            await liveWaitUntil({ harness.retrySleepCancelled }, "sleep task receives cancellation")
            await release.value
            XCTAssertEqual(harness.transcribedURLs.count, 1, "cancellation prevents attempt 2")
            XCTAssertTrue(harness.outputTexts.isEmpty)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.retrySleepSuspends = true
            harness.retryFraction = 0
            harness.transcribeQueue = [.failure(.transportUnavailable)]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            let release = Task { await controller.handleKeyUp() }
            await harness.waitForPendingRetrySleep(1)
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertEqual(try XCTUnwrap(harness.retryDelays.first), 0.8, accuracy: 0.0001)
            await controller.shutdown()
            await liveWaitUntil({ harness.retrySleepCancelled }, "shutdown cancels the sleep task")
            await release.value
            XCTAssertEqual(harness.transcribedURLs.count, 1, "shutdown prevents attempt 2")
            XCTAssertTrue(harness.outputTexts.isEmpty)
            XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
            XCTAssertEqual(harness.updates.last?.phase, .idle)
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
        }
    }

    func testPerAttemptTimeoutIsFifteenSecondsAndCountsAsTransient() async throws {
        XCTAssertEqual(DictationDependencies.defaultAttemptTimeout, 15.0)
        XCTAssertLessThan(DictationDependencies.defaultAttemptTimeout, 60)
        let defaults = DictationDependencies(
            startRecording: { true },
            stopRecording: { nil },
            transcribe: { _ in .success("") },
            outputText: { _ in .inserted },
            recordTranscript: { _, _ in .failure(.writeFailed) },
            now: { Date(timeIntervalSince1970: 0) },
            byteCount: { _ in 0 },
            removeFile: { _ in }
        )
        XCTAssertEqual(defaults.attemptTimeout, 15.0, "every attempt defaults to the 15 s cap")

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.attemptTimeout = 0.05
            harness.transcribeSuspends = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            let release = Task { await controller.handleKeyUp() }
            await harness.waitForTranscriptions(2)
            await liveWaitUntil({ harness.retryDelays.count == 1 }, "retry gap after timeout")
            XCTAssertEqual(harness.retryDelays, [0.8])
            XCTAssertEqual(harness.pendingTranscriptionCount, 2, "the retry starts without waiting on the timed-out consumer")

            harness.completeTranscription(at: 1, with: .success("retry after timeout"))
            await release.value
            XCTAssertEqual(harness.outputTexts, ["retry after timeout"])
            XCTAssertEqual(harness.transcribedURLs.count, 2)
            harness.completeTranscription(at: 0, with: .success("late timeout result"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertEqual(harness.outputTexts, ["retry after timeout"], "a late timed-out result cannot be accepted")
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.attemptTimeout = 0.05
            harness.transcribeSuspends = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            XCTAssertEqual(harness.transcribedURLs.count, 2)
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertTrue(harness.outputTexts.isEmpty)
            XCTAssertEqual(harness.updates.last?.outcome, .transcriptionFailed("timed out"))
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
            harness.completeAllPending(with: .success("too late"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertTrue(harness.outputTexts.isEmpty)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.useTickSleep = true
            harness.attemptTimeout = 0.05
            harness.transcribeSuspends = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 })
            harness.tickSleep.releaseNext()
            await harness.waitForPendingTranscriptions(1)
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "next tick after preview timeout")
            XCTAssertEqual(harness.transcribedURLs.count, 1, "a timed-out preview is not retried")
            XCTAssertTrue(harness.previewUpdates.isEmpty)
            XCTAssertTrue(harness.retryDelays.isEmpty)
            harness.completeTranscription(with: .success("late preview"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertTrue(harness.previewUpdates.isEmpty)
            await controller.shutdown()
        }
    }

    func testShutdownDuringTranscribingSuppressesResultAndKeepsLastPreview() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("preview text")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let draftEntries = await harness.historyStore.load().entries
        XCTAssertEqual(draftEntries.map(\.text), ["preview text"])

        harness.transcribeSuspends = true
        harness.monotonic = 2
        let release = Task { await controller.handleKeyUp() }
        await harness.waitForPendingTranscriptions(1)
        let transcribingUpdates = harness.updates
        XCTAssertEqual(transcribingUpdates.last?.phase, .transcribing)
        XCTAssertEqual(transcribingUpdates.last?.preview?.text, "preview text")

        await controller.shutdown()
        let afterShutdown = harness.updates
        XCTAssertEqual(afterShutdown.last?.outcome, .cancelled)
        XCTAssertEqual(afterShutdown.last?.phase, .idle)
        XCTAssertNil(afterShutdown.last?.preview)
        XCTAssertFalse(harness.removedFiles.contains(harness.audioURL),
                       "the audio file is still owned by the in-flight consumer")
        let entries = await harness.historyStore.load().entries
        XCTAssertEqual(entries.map(\.text), ["preview text"], "the last accepted preview entry remains")

        harness.completeTranscription(with: .success("must never be inserted"))
        await release.value
        XCTAssertEqual(harness.transcribedURLs.count, 2, "no attempt starts after shutdown")
        XCTAssertTrue(harness.outputTexts.isEmpty, "shutdown suppresses insertion")
        let afterConsumer = harness.updates
        XCTAssertEqual(afterConsumer, afterShutdown, "no later record/terminal update is published")
        await liveWaitUntil({ harness.removedFiles.contains(harness.audioURL) },
                            "audio cleanup happens once the in-flight consumer returns")
        let afterEntries = await harness.historyStore.load().entries
        XCTAssertEqual(afterEntries.map(\.text), ["preview text"])
    }

    func testAudioCleanupWaitsForTimedOutConsumerReturn() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.useTickSleep = true
            harness.attemptTimeout = 0.05
            harness.transcribeSuspends = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 })
            harness.tickSleep.releaseNext()
            await harness.waitForPendingTranscriptions(1)
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "preview timeout processed")
            let snapshot = try XCTUnwrap(harness.snapshotURLs.first)
            XCTAssertTrue(FileManager.default.fileExists(atPath: snapshot.path),
                          "the snapshot is not removed before its consumer returns")
            harness.completeTranscription(with: .success("late"))
            await liveWaitUntil({ !FileManager.default.fileExists(atPath: snapshot.path) },
                                "snapshot removed after the consumer returns")
            XCTAssertTrue(harness.removedFiles.contains(snapshot))
            XCTAssertTrue(harness.previewUpdates.isEmpty)
            await controller.shutdown()
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.attemptTimeout = 0.05
            harness.transcribeQueue = [.success("preview")]
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.yieldTick()
            await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")

            harness.transcribeSuspends = true
            harness.monotonic = 2
            let release = Task { await controller.handleKeyUp() }
            await liveWaitUntil({ harness.transcribedURLs.count == 3 }, "attempt 1 timed out and attempt 2 started")
            XCTAssertEqual(harness.retryDelays.count, 1)
            XCTAssertEqual(harness.pendingTranscriptionCount, 2,
                           "attempt 2 starts while the timed-out consumer is still outstanding")
            XCTAssertFalse(harness.removedFiles.contains(harness.audioURL),
                           "the finalized audio is not removed while a consumer still owns it")

            harness.completeTranscription(at: 0, with: .success("late attempt one"))
            try? await Task.sleep(for: .milliseconds(30))
            XCTAssertTrue(harness.outputTexts.isEmpty, "a timed-out first attempt cannot commit")
            XCTAssertFalse(harness.removedFiles.contains(harness.audioURL),
                           "attempt 2 still owns the audio after attempt 1's consumer returns")

            harness.completeTranscription(at: 0, with: .success("final after retry"))
            await release.value
            XCTAssertEqual(harness.outputTexts, ["final after retry"])
            XCTAssertEqual(harness.removedFiles.filter { $0 == harness.audioURL }.count, 1,
                           "the final audio is removed exactly once after its consumer returns")
            let entries = await harness.historyStore.load().entries
            XCTAssertEqual(entries.map(\.text), ["final after retry"])
            await controller.shutdown()
        }
    }

    func testTimedOutAttemptIsCancelledAndShutdownWaitsForItsCleanup() async throws {
        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.useTickSleep = true
            harness.attemptTimeout = 0.05
            harness.transcribeSuspends = true
            harness.transcribeCancelsOnTaskCancellation = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "first tick sleep")
            harness.tickSleep.releaseNext()
            await harness.waitForPendingTranscriptions(1)
            await liveWaitUntil({ harness.cancelledTranscriptionURLs.count == 1 }, "preview consumer cancelled")
            let snapshot = try XCTUnwrap(harness.snapshotURLs.first)
            await liveWaitUntil({ harness.removedFiles.contains(snapshot) },
                                "the cancelled preview snapshot is removed after its consumer returns")
            XCTAssertTrue(harness.previewUpdates.isEmpty)
            await liveWaitUntil({ harness.tickSleep.pendingCount == 1 }, "next tick after preview timeout")
            await controller.shutdown()
            let entries = await harness.historyStore.load().entries
            XCTAssertTrue(entries.isEmpty)
        }

        do {
            let harness = try LiveHarness()
            defer { harness.cleanup() }
            harness.attemptTimeout = 0.05
            harness.transcribeSuspends = true
            harness.transcribeCancelsOnTaskCancellation = true
            let controller = harness.makeController()
            await controller.handleKeyDown()
            harness.monotonic = 2
            await controller.handleKeyUp()
            await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after two timeouts")
            XCTAssertEqual(harness.cancelledTranscriptionURLs.count, 2,
                           "each timed-out attempt cancels its consumer before the retry or terminal outcome")
            XCTAssertEqual(harness.finalCalls.count, 0)
            XCTAssertEqual(harness.outputTexts, [])

            await controller.shutdown()
            XCTAssertTrue(harness.removedFiles.contains(harness.audioURL),
                          "shutdown awaited the timed-out consumer's audio cleanup before returning")
        }
    }

    func testShutdownDuringFinalHistoryAppendCannotReplaceKeptPreview() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.transcribeQueue = [.success("preview text")]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        let draftEntries = await harness.historyStore.load().entries
        XCTAssertEqual(draftEntries.map(\.text), ["preview text"])

        harness.transcribeQueue = [.success("final text")]
        let gate = harness.armFinalGate()
        harness.monotonic = 2
        let release = Task { await controller.handleKeyUp() }
        await liveWaitUntil({ harness.finalCalls.count == 1 }, "final history append suspended")
        await controller.shutdown()
        gate.open()
        await release.value

        let entries = await harness.historyStore.load().entries
        XCTAssertEqual(entries.map(\.text), ["preview text"],
                       "a retired final append cannot replace the kept preview on disk")
        XCTAssertEqual(entries.first?.id, draftEntries.first?.id)
        XCTAssertTrue(harness.outputTexts.isEmpty)
        XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
    }

    func testShutdownDuringTranscribingCancelsAndAwaitsConsumerCleanup() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        harness.attemptTimeout = 5
        harness.transcribeSuspends = true
        harness.transcribeCancelsOnTaskCancellation = true
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.monotonic = 2
        let release = Task { await controller.handleKeyUp() }
        await harness.waitForPendingTranscriptions(1)

        await controller.shutdown()
        XCTAssertEqual(harness.cancelledTranscriptionURLs, [harness.audioURL])
        XCTAssertTrue(harness.removedFiles.contains(harness.audioURL),
                      "shutdown cancelled the in-flight final attempt and awaited its audio cleanup")
        XCTAssertTrue(harness.outputTexts.isEmpty)
        XCTAssertEqual(harness.finalCalls.count, 0)
        XCTAssertEqual(harness.updates.last?.outcome, .cancelled)
        await release.value
    }
}

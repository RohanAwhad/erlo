import Foundation
import os
import XCTest

@testable import Echo

final class DictationFeedbackTests: OfflineTestCase {
    func testSuccessfulSessionPublishesTypedOrderedImmutableSnapshots() async {
        let runtime = FeedbackRuntime()
        let generation = UUID()
        let controller = runtime.controller(generation: generation, engineLabel: "Gemini · model-A")

        await controller.handleKeyUp()
        XCTAssertTrue(runtime.snapshot().updates.isEmpty)
        await controller.handleKeyDown()
        let recording = runtime.snapshot().updates[0]
        XCTAssertEqual(recording.phase, .recording)
        XCTAssertEqual(recording.elapsedSeconds, 0)
        XCTAssertNil(recording.outcome)
        XCTAssertEqual(recording.engineLabel, "Gemini · model-A")
        XCTAssertEqual(recording.controllerGeneration, generation)

        await runtime.tick(time: 10.5, power: -30)
        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(1))

        let result = runtime.snapshot()
        XCTAssertEqual(result.updates.map(\.phase), [.recording, .recording, .transcribing, .idle])
        XCTAssertEqual(result.updates.map(\.sequence), [1, 2, 3, 4])
        XCTAssertEqual(Set(result.updates.map(\.sessionID)).count, 1)
        XCTAssertTrue(result.updates.allSatisfy { $0.controllerGeneration == generation })
        XCTAssertTrue(result.updates.allSatisfy { $0.engineLabel == "Gemini · model-A" })
        XCTAssertEqual(result.updates[1].normalizedLevel, 0.5)
        XCTAssertEqual(result.updates[2].elapsedSeconds, 0.5)
        XCTAssertNil(result.updates[2].normalizedLevel)
        XCTAssertEqual(result.updates.last?.outcome, .output(insertion: .inserted, history: .saved(
            TranscriptionHistoryEntry(id: result.recordEntryID, recordedAt: Date(timeIntervalSince1970: 10.5),
                                      text: "hello world"))))
        XCTAssertEqual(result.outputTexts, ["hello world"])
        XCTAssertEqual(result.recordedTexts, ["hello world"], "the trimmed transcript is saved before output")
        XCTAssertEqual(result.recordedDates, [Date(timeIntervalSince1970: 10.5)])
        XCTAssertEqual(result.ledger.filter { $0 == "record" || $0 == "output" }, ["record", "output"])
        XCTAssertEqual(result.removedFiles, [result.audioURL])
        XCTAssertEqual(result.stopCount, 1)
        XCTAssertEqual(result.ledger.filter { $0 == "stop" || $0 == "transcribe" }, ["stop", "transcribe"])
        XCTAssertEqual(recording.elapsedSeconds, 0, "older value snapshots must not change")
    }

    func testFailedStartNeverPublishesRecordingOrCreatesSampler() async {
        let runtime = FeedbackRuntime()
        runtime.configure { $0.startResult = false }
        let controller = runtime.controller()

        await controller.handleKeyDown()
        await controller.handleKeyUp()
        await controller.shutdown()

        let result = runtime.snapshot()
        XCTAssertEqual(result.updates.first?.phase, .idle)
        XCTAssertEqual(result.updates.first?.outcome, .failedToStart)
        XCTAssertFalse(result.updates.contains { $0.phase == .recording })
        XCTAssertEqual(result.streams.count, 0)
        XCTAssertEqual(result.powerReadCount, 0)
        XCTAssertEqual(result.stopCount, 0)
        XCTAssertTrue(result.transcribedFiles.isEmpty)
        XCTAssertTrue(result.removedFiles.isEmpty)
        XCTAssertTrue(result.recordedTexts.isEmpty)
        XCTAssertTrue(result.statuses.contains("Status: failed to start microphone recording"))
    }

    func testShortHoldAndMissingAudioRetireFeedbackWithoutTranscribing() async {
        for missing in [false, true] {
            let runtime = FeedbackRuntime()
            runtime.configure { $0.hasAudio = !missing }
            let controller = runtime.controller()
            await controller.handleKeyDown()
            runtime.configure { $0.time = missing ? 10.5 : 10.05 }
            await controller.handleKeyUp()
            await runtime.wait(for: .terminations(1))

            let result = runtime.snapshot()
            XCTAssertEqual(result.updates.map(\.phase), [.recording, .idle])
            XCTAssertEqual(result.updates.last?.outcome, missing ? .missingAudio : .shortHold)
            XCTAssertTrue(result.transcribedFiles.isEmpty)
            XCTAssertTrue(result.outputTexts.isEmpty)
            XCTAssertTrue(result.recordedTexts.isEmpty)
            XCTAssertEqual(result.removedFiles, missing ? [] : [result.audioURL])
            XCTAssertEqual(result.stopCount, 1)
            XCTAssertEqual(result.powerReadCount, 0)
        }
    }

    func testTerminalEmptyFailureAndClipboardOutcomesSurviveIdle() async {
        struct Case {
            let transcript: Result<String, TranscriptionError>
            let output: TextPaster.OutputResult
            let expectedOutcome: DictationOutcome?
            let savedText: String?
        }
        let cases: [Case] = [
            Case(transcript: .success(" \n "), output: .inserted,
                 expectedOutcome: .emptyTranscript, savedText: nil),
            Case(transcript: .failure(.api(statusCode: 429, reason: "insufficient_quota")), output: .inserted,
                 expectedOutcome: .transcriptionFailed("insufficient_quota"), savedText: nil),
            Case(transcript: .success(" clipboard "), output: .inserted,
                 expectedOutcome: nil, savedText: "clipboard"),
            Case(transcript: .success(" copy failed "), output: .notInserted(.typingFailed),
                 expectedOutcome: nil, savedText: "copy failed"),
        ]
        for item in cases {
            let runtime = FeedbackRuntime()
            runtime.configure {
                $0.transcribeResult = item.transcript
                $0.outputResult = item.output
            }
            let entryID = runtime.snapshot().recordEntryID
            let controller = runtime.controller()
            await controller.handleKeyDown()
            runtime.configure { $0.time = 10.5 }
            await controller.handleKeyUp()
            await runtime.wait(for: .terminations(1))

            let expected = item.expectedOutcome ?? .output(insertion: item.output, history: .saved(
                TranscriptionHistoryEntry(id: entryID, recordedAt: Date(timeIntervalSince1970: 10.5),
                                          text: item.savedText ?? "")))
            let result = runtime.snapshot()
            XCTAssertEqual(result.updates.last?.phase, .idle)
            XCTAssertEqual(result.updates.last?.outcome, expected)
            await controller.shutdown()
            XCTAssertEqual(runtime.snapshot().updates, result.updates, "idle retirement preserves the terminal outcome")
            XCTAssertEqual(result.removedFiles, [result.audioURL])
            XCTAssertEqual(result.transcribedFiles, [result.audioURL])
            if case .output = expected {
                XCTAssertEqual(result.outputTexts.count, 1)
                XCTAssertEqual(result.recordedTexts, [item.savedText ?? ""])
            } else {
                XCTAssertTrue(result.outputTexts.isEmpty)
                XCTAssertTrue(result.recordedTexts.isEmpty)
            }
        }
    }

    func testRepeatedDownAndDuplicateReleaseCannotReplaceSuspendedTranscribing() async {
        let runtime = FeedbackRuntime()
        runtime.configure { $0.transcribeResult = nil }
        let controller = runtime.controller(engineLabel: "OpenAI · pinned-model")
        await controller.handleKeyDown()
        await controller.handleKeyDown()
        runtime.configure { $0.time = 10.5 }
        let release = Task { await controller.handleKeyUp() }
        await runtime.wait(for: .transcriptions(1))
        await runtime.wait(for: .terminations(1))
        let before = runtime.snapshot()

        await controller.handleKeyUp()
        await controller.handleKeyDown()
        let busy = await controller.isBusy()
        XCTAssertTrue(busy)
        XCTAssertEqual(runtime.snapshot().updates, before.updates)
        XCTAssertEqual(runtime.snapshot().statuses.last, "Status: busy - waiting for previous transcription")
        XCTAssertEqual(runtime.snapshot().startCount, 1)
        XCTAssertEqual(runtime.snapshot().stopCount, 1)
        XCTAssertEqual(runtime.snapshot().streams.count, 1)

        runtime.completeTranscription(.success(" pinned result "))
        await release.value
        let result = runtime.snapshot()
        XCTAssertEqual(result.outputTexts, ["pinned result"])
        XCTAssertTrue(result.updates.allSatisfy { $0.engineLabel == "OpenAI · pinned-model" })
        XCTAssertEqual(result.updates.last?.phase, .idle)
        XCTAssertEqual(result.startCount, 1, "busy down must never replay after completion")
    }

    func testCancelLongRecordingStopsSamplerAndCleansExactlyOnceWithoutTranscribing() async {
        let runtime = FeedbackRuntime()
        let generation = UUID()
        let controller = runtime.controller(generation: generation)
        await controller.handleKeyDown()
        await runtime.tick(time: 45, power: -15)
        runtime.configure { $0.time = 70 }

        await controller.cancelRecording()
        await runtime.wait(for: .terminations(1))
        let cancelled = runtime.snapshot()
        await controller.cancelRecording()
        runtime.yieldTick(stream: 0)
        let busy = await controller.isBusy()

        let result = runtime.snapshot()
        XCTAssertFalse(busy)
        XCTAssertEqual(result.updates, cancelled.updates)
        XCTAssertEqual(result.statuses, cancelled.statuses)
        XCTAssertEqual(result.updates.map(\.phase), [.recording, .recording, .idle])
        XCTAssertEqual(result.updates.map(\.sequence), [1, 2, 3])
        XCTAssertEqual(result.updates.first?.sessionID, result.updates.last?.sessionID)
        XCTAssertEqual(result.updates.last?.controllerGeneration, generation)
        XCTAssertEqual(result.updates.last?.elapsedSeconds, 60)
        XCTAssertNil(result.updates.last?.normalizedLevel)
        XCTAssertEqual(result.updates.last?.outcome, .cancelled)
        XCTAssertEqual(result.statuses.last, "Status: ready - hold right option")
        XCTAssertEqual(result.startCount, 1)
        XCTAssertEqual(result.stopCount, 1)
        XCTAssertEqual(result.terminationCount, 1)
        XCTAssertEqual(result.powerReadCount, 1)
        XCTAssertEqual(result.removedFiles, [result.audioURL])
        XCTAssertTrue(result.transcribedFiles.isEmpty)
        XCTAssertTrue(result.recordedTexts.isEmpty)
        XCTAssertTrue(result.outputTexts.isEmpty)
    }

    func testCancelledRecordingIgnoresLaterKeyUpAndAllowsNextCleanSession() async {
        let runtime = FeedbackRuntime()
        let controller = runtime.controller()
        await controller.handleKeyDown()
        runtime.configure { $0.time = 10.5 }
        await controller.cancelRecording()
        await runtime.wait(for: .terminations(1))
        let cancelled = runtime.snapshot()

        await controller.handleKeyUp()
        await controller.handleKeyUp()
        XCTAssertEqual(runtime.snapshot().updates, cancelled.updates)
        XCTAssertEqual(runtime.snapshot().stopCount, 1)
        XCTAssertTrue(runtime.snapshot().transcribedFiles.isEmpty)

        runtime.configure { $0.time = 20 }
        await controller.handleKeyDown()
        let next = runtime.snapshot().updates.last
        XCTAssertNotEqual(next?.sessionID, cancelled.updates.last?.sessionID)
        XCTAssertEqual(next?.controllerGeneration, cancelled.updates.last?.controllerGeneration)
        XCTAssertEqual(next?.sequence, 3)
        XCTAssertEqual(next?.elapsedSeconds, 0)
        XCTAssertNil(next?.outcome)
        runtime.yieldTick(stream: 0)
        await runtime.tick(time: 20.5, power: -30)
        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(2))

        let result = runtime.snapshot()
        XCTAssertEqual(result.updates.map(\.phase), [.recording, .idle, .recording, .recording, .transcribing, .idle])
        XCTAssertEqual(result.updates.last?.elapsedSeconds, 0.5)
        XCTAssertEqual(result.updates.last?.outcome, .output(insertion: .inserted, history: .saved(
            TranscriptionHistoryEntry(id: result.recordEntryID, recordedAt: Date(timeIntervalSince1970: 20.5),
                                      text: "hello world"))))
        XCTAssertEqual(result.startCount, 2)
        XCTAssertEqual(result.stopCount, 2)
        XCTAssertEqual(result.powerReadCount, 1, "cancelled session ticks never enter the new recorder")
        XCTAssertEqual(result.streams.count, 2)
        XCTAssertEqual(result.terminationCount, 2)
        XCTAssertEqual(result.removedFiles, [result.audioURL, result.audioURL])
        XCTAssertEqual(result.transcribedFiles, [result.audioURL])
        XCTAssertEqual(result.recordedTexts, ["hello world"])
        XCTAssertEqual(result.outputTexts, ["hello world"])
    }

    func testCancelRecordingCleansUpFromCancelledTask() async {
        for hasAudio in [true, false] {
            let runtime = FeedbackRuntime()
            runtime.configure { $0.hasAudio = hasAudio }
            let controller = runtime.controller()
            await controller.handleKeyDown()
            runtime.configure { $0.time = 10.5 }
            let cancellation = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                XCTAssertTrue(Task.isCancelled)
                await controller.cancelRecording()
            }
            await cancellation.value
            await runtime.wait(for: .terminations(1))
            let busy = await controller.isBusy()

            let result = runtime.snapshot()
            XCTAssertFalse(busy)
            XCTAssertEqual(result.updates.map(\.phase), [.recording, .idle])
            XCTAssertEqual(result.updates.last?.elapsedSeconds, 0.5)
            XCTAssertEqual(result.updates.last?.outcome, .cancelled)
            XCTAssertEqual(result.statuses.last, "Status: ready - hold right option")
            XCTAssertEqual(result.stopCount, 1)
            XCTAssertEqual(result.removedFiles, hasAudio ? [result.audioURL] : [])
            XCTAssertTrue(result.transcribedFiles.isEmpty)
            XCTAssertTrue(result.recordedTexts.isEmpty)
            XCTAssertTrue(result.outputTexts.isEmpty)
        }
    }

    func testCancelRecordingWhileIdlePreservesStatusAndTerminalOutcome() async {
        for completedSession in [false, true] {
            let runtime = FeedbackRuntime()
            let controller = runtime.controller()
            if completedSession {
                await controller.handleKeyDown()
                runtime.configure { $0.time = 10.5 }
                await controller.handleKeyUp()
                await runtime.wait(for: .terminations(1))
            }
            let before = runtime.snapshot()

            await controller.cancelRecording()
            await controller.cancelRecording()
            let busy = await controller.isBusy()

            let result = runtime.snapshot()
            XCTAssertFalse(busy)
            XCTAssertEqual(result.updates, before.updates)
            XCTAssertEqual(result.statuses, before.statuses)
            XCTAssertEqual(result.ledger, before.ledger)
            XCTAssertEqual(result.removedFiles, before.removedFiles)
            XCTAssertEqual(result.streams.count, before.streams.count)
            XCTAssertEqual(result.terminationCount, before.terminationCount)
        }
    }

    func testCancelRecordingWhileTranscribingPreservesInflightResult() async {
        let runtime = FeedbackRuntime()
        runtime.configure { $0.transcribeResult = nil }
        let controller = runtime.controller()
        await controller.handleKeyDown()
        runtime.configure { $0.time = 10.5 }
        let release = Task { await controller.handleKeyUp() }
        await runtime.wait(for: .transcriptions(1))
        await runtime.wait(for: .terminations(1))
        let before = runtime.snapshot()

        await controller.cancelRecording()
        await controller.cancelRecording()
        let busy = await controller.isBusy()
        let unchanged = runtime.snapshot()
        XCTAssertTrue(busy)
        XCTAssertEqual(unchanged.updates, before.updates)
        XCTAssertEqual(unchanged.statuses, before.statuses)
        XCTAssertEqual(unchanged.ledger, before.ledger)
        XCTAssertTrue(unchanged.removedFiles.isEmpty, "the in-flight transcriber still owns its audio")

        runtime.completeTranscription(.success(" prior result "))
        await release.value
        let result = runtime.snapshot()
        XCTAssertEqual(result.updates.map(\.phase), [.recording, .transcribing, .idle])
        XCTAssertEqual(result.updates.last?.outcome, .output(insertion: .inserted, history: .saved(
            TranscriptionHistoryEntry(id: result.recordEntryID, recordedAt: Date(timeIntervalSince1970: 10.5),
                                      text: "prior result"))))
        XCTAssertEqual(result.stopCount, 1)
        XCTAssertEqual(result.removedFiles, [result.audioURL])
        XCTAssertEqual(result.transcribedFiles, [result.audioURL])
        XCTAssertEqual(result.recordedTexts, ["prior result"])
        XCTAssertEqual(result.outputTexts, ["prior result"])
    }

    func testShutdownSuppressesInflightSuccessAndFailureButCleansFileAfterConsumerReturns() async {
        let completions: [Result<String, TranscriptionError>] = [
            .success("must never output"), .failure(.api(statusCode: 500, reason: "late failure")),
        ]
        for completion in completions {
            let runtime = FeedbackRuntime()
            runtime.configure { $0.transcribeResult = nil }
            let controller = runtime.controller()
            await controller.handleKeyDown()
            runtime.configure { $0.time = 10.5 }
            let release = Task { await controller.handleKeyUp() }
            await runtime.wait(for: .transcriptions(1))
            await controller.shutdown()
            await runtime.wait(for: .terminations(1))
            let shutdown = runtime.snapshot()
            XCTAssertEqual(shutdown.updates.last?.outcome, .cancelled)
            XCTAssertEqual(shutdown.updates.last?.phase, .idle)
            XCTAssertTrue(shutdown.removedFiles.isEmpty, "transcriber still owns the file")

            await controller.shutdown()
            await controller.handleKeyDown()
            await controller.handleKeyUp()
            runtime.completeTranscription(completion)
            await release.value
            for _ in 0 ..< 400 {
                if !runtime.snapshot().removedFiles.isEmpty { break }
                try? await Task.sleep(for: .milliseconds(5))
            }

            let result = runtime.snapshot()
            XCTAssertTrue(result.outputTexts.isEmpty)
            XCTAssertTrue(result.recordedTexts.isEmpty, "a transcript returning after shutdown never records history")
            XCTAssertEqual(result.updates, shutdown.updates)
            XCTAssertEqual(result.statuses, shutdown.statuses)
            XCTAssertEqual(result.removedFiles, [result.audioURL])
            XCTAssertEqual(result.stopCount, 1)
            XCTAssertEqual(result.startCount, 1)
        }
    }

    func testShutdownDuringRecordingStopsSamplerRecorderAndCleansExactlyOnce() async {
        let runtime = FeedbackRuntime()
        let controller = runtime.controller()
        await controller.handleKeyDown()
        await runtime.tick(time: 10.25, power: -15)
        await controller.shutdown()
        await runtime.wait(for: .terminations(1))
        await controller.shutdown()
        await controller.handleKeyUp()
        await controller.handleKeyDown()

        let result = runtime.snapshot()
        XCTAssertEqual(result.updates.last?.outcome, .cancelled)
        XCTAssertEqual(result.removedFiles, [result.audioURL])
        XCTAssertEqual(result.stopCount, 1)
        XCTAssertEqual(result.powerReadCount, 1)
        XCTAssertTrue(result.transcribedFiles.isEmpty)
        XCTAssertTrue(result.outputTexts.isEmpty)
        XCTAssertTrue(result.recordedTexts.isEmpty)
    }

    func testActualTwoSessionUpdatesSurviveEveryDeliveryPermutationIncludingDelayedTerminal() async {
        let runtime = FeedbackRuntime()
        let generation = UUID()
        let controller = runtime.controller(generation: generation, engineLabel: "OpenAI · pinned")
        runtime.configure { $0.transcribeResult = .success(" first result ") }
        await controller.handleKeyDown()
        runtime.configure { $0.time = 10.5 }
        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(1))
        runtime.configure {
            $0.time = 20
            $0.transcribeResult = .success(" second result ")
            $0.outputResult = .notInserted(.typingFailed)
        }
        await controller.handleKeyDown()
        runtime.configure { $0.time = 20.5 }
        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(2))
        await controller.shutdown()

        let result = runtime.snapshot()
        let updates = result.updates
        XCTAssertEqual(updates.map(\.phase), [.recording, .transcribing, .idle, .recording, .transcribing, .idle])
        XCTAssertEqual(updates.map(\.sequence), [1, 2, 3, 4, 5, 6])
        XCTAssertNotEqual(updates[0].sessionID, updates[3].sessionID)
        XCTAssertEqual(result.outputTexts, ["first result", "second result"])
        XCTAssertEqual(result.removedFiles, [result.audioURL, result.audioURL])
        XCTAssertEqual(result.ledger, ["start", "stop", "transcribe", "record", "output",
                                       "start", "stop", "transcribe", "record", "output"])
        let firstEntry = TranscriptionHistoryEntry(id: result.recordEntryID,
            recordedAt: Date(timeIntervalSince1970: 10.5), text: "first result")
        let secondEntry = TranscriptionHistoryEntry(id: result.recordEntryID,
            recordedAt: Date(timeIntervalSince1970: 20.5), text: "second result")
        let newestOutcome = DictationOutcome.output(insertion: .notInserted(.typingFailed),
                                                    history: .saved(secondEntry))
        XCTAssertEqual(updates[2].outcome, .output(insertion: .inserted, history: .saved(firstEntry)))
        XCTAssertEqual(updates[5].outcome, newestOutcome)

        func permutations(_ remaining: [Int]) -> [[Int]] {
            if remaining.isEmpty { return [[]] }
            return remaining.flatMap { value in
                permutations(remaining.filter { $0 != value }).map { [value] + $0 }
            }
        }
        let deliveries = permutations(Array(updates.indices))
        XCTAssertEqual(deliveries.count, 720)
        XCTAssertTrue(deliveries.contains([0, 1, 3, 4, 5, 2]), "reviewer's delayed-A-idle reproduction")
        for delivery in deliveries {
            var projection = DictationProjection()
            projection.replaceController(generation)
            var highest = 0
            for index in delivery {
                highest = max(highest, index)
                projection.accept(updates[index])
                XCTAssertEqual(projection.latest, updates[highest], "delivery=\(delivery), index=\(index)")
            }
            XCTAssertEqual(projection.latest, updates[5])
            XCTAssertEqual(projection.outcome, newestOutcome)
            XCTAssertNil(projection.recording)
            XCTAssertFalse(projection.isBusy)
            projection.replaceController(UUID())
            for update in updates.reversed() { projection.accept(update) }
            XCTAssertNil(projection.latest, "retired controller must never resurrect")
            XCTAssertEqual(projection.outcome, newestOutcome)
        }
    }

    func testNewSessionHasNewUUIDAndIncreasingSequenceWithResetElapsed() async {
        let runtime = FeedbackRuntime()
        let controller = runtime.controller()
        await controller.handleKeyDown()
        runtime.configure { $0.time = 10.05 }
        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(1))
        let first = runtime.snapshot().updates

        runtime.configure { $0.time = 20 }
        await controller.handleKeyDown()
        let second = runtime.snapshot().updates.last
        XCTAssertNotEqual(first.first?.sessionID, second?.sessionID)
        XCTAssertEqual(second?.sequence, 3)
        XCTAssertEqual(second?.elapsedSeconds, 0)
        await controller.shutdown()
        await runtime.wait(for: .terminations(2))
    }
}

// Synchronous dependency closures share only this locked state; no microphone/files/output/OS queries.
final class FeedbackRuntime: Sendable {
    enum Condition: Sendable {
        case updates(Int)
        case transcriptions(Int)
        case terminations(Int)

        func matches(_ state: State) -> Bool {
            switch self {
            case let .updates(count): return state.updates.count >= count
            case let .transcriptions(count): return state.transcribedFiles.count >= count
            case let .terminations(count): return state.terminationCount >= count
            }
        }
    }

    struct State: Sendable {
        var time: TimeInterval = 10
        var power: Float? = -60
        var startResult = true
        var hasAudio = true
        let audioURL = URL(fileURLWithPath: "/synthetic/echo-\(UUID().uuidString).m4a")
        let recordEntryID = UUID()
        var transcribeResult: Result<String, TranscriptionError>? = .success(" hello world ")
        var outputResult = TextPaster.OutputResult.inserted
        var recordResult: Result<TranscriptionHistoryEntry, HistoryStoreFailure>?
        var recordHandler: (@Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>)?
        var startCount = 0
        var stopCount = 0
        var powerReadCount = 0
        var terminationCount = 0
        var streams: [AsyncStream<Void>.Continuation] = []
        var transcribedFiles: [URL] = []
        var removedFiles: [URL] = []
        var outputTexts: [String] = []
        var recordedTexts: [String] = []
        var recordedDates: [Date] = []
        var statuses: [String] = []
        var updates: [DictationUpdate] = []
        var ledger: [String] = []
        var completion: CheckedContinuation<Result<String, TranscriptionError>, Never>?
        var waiters: [(Condition, CheckedContinuation<Void, Never>)] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func snapshot() -> State {
        state.withLock { $0 }
    }

    func configure(_ change: @Sendable (inout State) -> Void) {
        state.withLock { change(&$0) }
        notifyWaiters()
    }

    func controller(generation: UUID = UUID(), engineLabel: String = "Gemini · fixture-model") -> DictationController {
        DictationController(
            dependencies: dependencies,
            providerLabel: "Gemini (Vertex)",
            controllerGeneration: generation,
            engineLabel: engineLabel,
            onUpdate: { update in self.configure { $0.updates.append(update) } },
            onStatus: { status in self.configure { $0.statuses.append(status) } }
        )
    }

    func tick(time: TimeInterval, power: Float?) async {
        let target = state.withLock { state in
            state.time = time
            state.power = power
            return state.updates.count + 1
        }
        yieldTick()
        await wait(for: .updates(target))
    }

    func yieldTick(stream index: Int? = nil) {
        let continuation = state.withLock { state in
            index.map { state.streams[$0] } ?? state.streams.last
        }
        continuation?.yield(())
    }

    func wait(for condition: Condition) async {
        await withCheckedContinuation { continuation in
            let ready = state.withLock { state in
                if condition.matches(state) { return true }
                state.waiters.append((condition, continuation))
                return false
            }
            if ready { continuation.resume() }
        }
    }

    func completeTranscription(_ result: Result<String, TranscriptionError>) {
        let completion = state.withLock { state in
            defer { state.completion = nil }
            return state.completion
        }
        completion?.resume(returning: result)
    }

    private func notifyWaiters() {
        let ready = state.withLock { state in
            let ready = state.waiters.filter { $0.0.matches(state) }.map { $0.1 }
            let waiting = state.waiters.filter { !$0.0.matches(state) }
            state.waiters = waiting
            return ready
        }
        for continuation in ready { continuation.resume() }
    }

    var dependencies: DictationDependencies {
        DictationDependencies(
            startRecording: {
                self.state.withLock {
                    $0.startCount += 1
                    $0.ledger.append("start")
                    return $0.startResult
                }
            },
            stopRecording: {
                self.state.withLock {
                    $0.stopCount += 1
                    $0.ledger.append("stop")
                    return $0.hasAudio ? $0.audioURL : nil
                }
            },
            transcribe: { audioURL in
                await withCheckedContinuation { continuation in
                    let immediate = self.state.withLock { state in
                        state.transcribedFiles.append(audioURL)
                        state.ledger.append("transcribe")
                        if state.transcribeResult == nil { state.completion = continuation }
                        return state.transcribeResult
                    }
                    self.notifyWaiters()
                    if let immediate { continuation.resume(returning: immediate) }
                }
            },
            outputText: { text in
                self.state.withLock {
                    $0.outputTexts.append(text)
                    $0.ledger.append("output")
                    return $0.outputResult
                }
            },
            recordTranscript: { text, date in
                let (handler, configured) = self.state.withLock { state -> (
                    (@Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>)?,
                    Result<TranscriptionHistoryEntry, HistoryStoreFailure>?) in
                    state.recordedTexts.append(text)
                    state.recordedDates.append(date)
                    state.ledger.append("record")
                    return (state.recordHandler, state.recordResult)
                }
                self.notifyWaiters()
                if let handler { return await handler(text, date) }
                if let configured { return configured }
                let entryID = self.state.withLock { $0.recordEntryID }
                return .success(TranscriptionHistoryEntry(id: entryID, recordedAt: date, text: text))
            },
            now: { Date(timeIntervalSince1970: self.state.withLock { $0.time }) },
            byteCount: { _ in 1_024 },
            removeFile: { url in self.configure { $0.removedFiles.append(url) } },
            averagePower: {
                self.state.withLock {
                    $0.powerReadCount += 1
                    $0.ledger.append("sample")
                    return $0.power
                }
            },
            meterTicks: {
                let (stream, continuation) = AsyncStream<Void>.makeStream()
                continuation.onTermination = { _ in self.configure { $0.terminationCount += 1 } }
                self.configure { $0.streams.append(continuation) }
                return stream
            },
            monotonicTime: { self.state.withLock { $0.time } }
        )
    }
}

import Foundation
import XCTest

@testable import Echo

final class DictationControllerBehaviorTests: OfflineTestCase {
    func testGivenShortHoldWhenKeyUpThenIgnoreAndRemoveAudio() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-short-hold.m4a")
        runtime.byteCount = 64
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 10),
            Date(timeIntervalSince1970: 10.05),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.transcribeCallCount, 0)
        XCTAssertEqual(runtime.outputTexts, [])
        XCTAssertTrue(runtime.recordedTexts.isEmpty, "a short hold never records history")
        XCTAssertEqual(runtime.removedFiles, [URL(fileURLWithPath: "/tmp/echo-short-hold.m4a")])
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: hold key slightly longer",
            ]
        )
    }

    func testEmptyCaptureIsDiscardedOnceAndNextRecordingCanSucceed() async {
        let runtime = DictationRuntimeBox()
        let empty = TestPaths.root.appendingPathComponent("empty.m4a")
        let valid = TestPaths.root.appendingPathComponent("valid.m4a")
        runtime.stopURL = empty
        runtime.byteCount = 0
        runtime.nowQueue = [Date(timeIntervalSince1970: 10), Date(timeIntervalSince1970: 11)]
        runtime.transcribeResult = .success("next")
        let controller = DictationController(dependencies: runtime.dependencies, onUpdate: { update in
            if let outcome = update.outcome { runtime.updateOutcomes.append(outcome) }
        }, onStatus: { _ in })
        await controller.handleKeyDown()
        await controller.handleKeyUp()
        await controller.handleKeyUp()
        XCTAssertEqual(runtime.updateOutcomes, [.missingAudio])
        XCTAssertEqual(runtime.removedFiles, [empty])
        XCTAssertEqual(runtime.transcribeCallCount, 0)
        XCTAssertTrue(runtime.recordedTexts.isEmpty)
        XCTAssertTrue(runtime.outputTexts.isEmpty)

        runtime.stopURL = valid
        runtime.byteCount = 1_024
        runtime.nowQueue = [Date(timeIntervalSince1970: 12), Date(timeIntervalSince1970: 13)]
        await controller.handleKeyDown()
        await controller.handleKeyUp()
        XCTAssertEqual(runtime.transcribedAudioURLs, [valid])
        XCTAssertEqual(runtime.removedFiles, [empty, valid])
        XCTAssertEqual(runtime.outputTexts, ["next"])
    }

    func testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-valid-hold.m4a")
        runtime.byteCount = 1_024
        runtime.transcribeResult = .success(" hello world ")
        runtime.outputResult = .inserted
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 20),
            Date(timeIntervalSince1970: 20.30),
            Date(timeIntervalSince1970: 20.75),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies, onUpdate: { update in
            if let outcome = update.outcome { runtime.updateOutcomes.append(outcome) }
        }) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.transcribeCallCount, 1)
        XCTAssertEqual(runtime.transcribedAudioURLs, [URL(fileURLWithPath: "/tmp/echo-valid-hold.m4a")])
        XCTAssertEqual(runtime.outputTexts, ["hello world"])
        XCTAssertEqual(runtime.recordedTexts, ["hello world"], "the trimmed transcript is saved once")
        XCTAssertEqual(runtime.recordedDates, [Date(timeIntervalSince1970: 20.75)], "the injected clock date is passed")
        XCTAssertEqual(runtime.events, ["record", "output"], "history is saved before insertion is attempted")
        XCTAssertEqual(runtime.removedFiles, [URL(fileURLWithPath: "/tmp/echo-valid-hold.m4a")])
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: transcribing... (captured 1024 bytes)",
                "Status: inserted at the cursor",
                "Status: ready - hold right option",
            ]
        )
        XCTAssertEqual(runtime.updateOutcomes.last, .output(
            insertion: .inserted,
            history: .saved(TranscriptionHistoryEntry(id: runtime.recordEntryID,
                recordedAt: Date(timeIntervalSince1970: 20.75), text: "hello world"))))
    }

    func testGivenTranscriptionFailureWhenKeyUpThenReportDistinctStatus() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-api-failure.m4a")
        runtime.byteCount = 512
        runtime.transcribeResult = .failure(.api(statusCode: 429, reason: "insufficient_quota"))
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 40),
            Date(timeIntervalSince1970: 40.5),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.outputTexts, [])
        XCTAssertTrue(runtime.recordedTexts.isEmpty, "a failed transcription never records history")
        XCTAssertEqual(runtime.removedFiles, [URL(fileURLWithPath: "/tmp/echo-api-failure.m4a")])
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: transcribing... (captured 512 bytes)",
                "Status: transcription failed - insufficient_quota",
                "Status: ready - hold right option",
            ]
        )
    }

    func testGivenEmptyTranscriptWhenKeyUpThenReportNoTranscription() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-empty.m4a")
        runtime.byteCount = 2_048
        runtime.transcribeResult = .success("   ")
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 50),
            Date(timeIntervalSince1970: 50.5),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.outputTexts, [])
        XCTAssertTrue(runtime.recordedTexts.isEmpty, "an empty transcript never records history")
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: transcribing... (captured 2048 bytes)",
                "Status: no transcription returned",
                "Status: ready - hold right option",
            ]
        )
    }

    func testGivenClipboardOnlyOutputWhenKeyUpThenExplainAccessibilityFallback() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-clipboard-only.m4a")
        runtime.byteCount = 3_072
        runtime.transcribeResult = .success("hello")
        runtime.outputResult = .notInserted(.postEventAccessMissing)
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 60),
            Date(timeIntervalSince1970: 60.5),
            Date(timeIntervalSince1970: 60.75),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies, onUpdate: { update in
            if let outcome = update.outcome { runtime.updateOutcomes.append(outcome) }
        }) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.outputTexts, ["hello"], "insertion is attempted even when PostEvent access is missing")
        XCTAssertEqual(runtime.recordedTexts, ["hello"], "the transcript is saved to history first")
        XCTAssertEqual(runtime.events, ["record", "output"])
        XCTAssertEqual(runtime.updateOutcomes.last, .output(
            insertion: .notInserted(.postEventAccessMissing),
            history: .saved(TranscriptionHistoryEntry(id: runtime.recordEntryID,
                recordedAt: Date(timeIntervalSince1970: 60.75), text: "hello"))))
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: transcribing... (captured 3072 bytes)",
                "Status: saved to history — grant Accessibility/PostEvent access to insert at the cursor",
                "Status: ready - hold right option",
            ]
        )
        XCTAssertFalse(statuses.snapshot().contains { $0.localizedCaseInsensitiveContains("clipboard") })
        XCTAssertFalse(statuses.snapshot().contains { $0.localizedCaseInsensitiveContains("copied") })
    }

    func testGivenHistoryStoreFailureWhenKeyUpThenInsertionStillAttempted() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-history-failure.m4a")
        runtime.byteCount = 4_096
        runtime.transcribeResult = .success("saved nowhere")
        runtime.outputResult = .inserted
        runtime.recordFailure = .writeFailed
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 80),
            Date(timeIntervalSince1970: 80.5),
            Date(timeIntervalSince1970: 80.75),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies, onUpdate: { update in
            if let outcome = update.outcome { runtime.updateOutcomes.append(outcome) }
        }) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.events, ["record", "output"], "a failed save never aborts insertion")
        XCTAssertEqual(runtime.outputTexts, ["saved nowhere"])
        XCTAssertEqual(runtime.updateOutcomes.last,
                       .output(insertion: .inserted, history: .failed(.writeFailed)))
        let outputStatus = statuses.snapshot()[2]
        XCTAssertTrue(outputStatus.contains("inserted at the cursor"), outputStatus)
        XCTAssertTrue(outputStatus.contains("history save failed"), outputStatus)
        XCTAssertFalse(outputStatus.contains("saved"), "a failed save is never reported as saved")
        XCTAssertEqual(statuses.snapshot().last, "Status: ready - hold right option")
    }

    func testGivenCombinedInsertionAndHistoryFailureWhenKeyUpThenBothFactsAreReported() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-combined-failure.m4a")
        runtime.byteCount = 5_120
        runtime.transcribeResult = .success("lost either way")
        runtime.outputResult = .notInserted(.typingFailed)
        runtime.recordFailure = .unreadableExistingFile
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 90),
            Date(timeIntervalSince1970: 90.5),
            Date(timeIntervalSince1970: 90.75),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies, onUpdate: { update in
            if let outcome = update.outcome { runtime.updateOutcomes.append(outcome) }
        }) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.updateOutcomes.last, .output(
            insertion: .notInserted(.typingFailed), history: .failed(.unreadableExistingFile)))
        let outputStatus = statuses.snapshot()[2]
        XCTAssertTrue(outputStatus.contains("couldn't insert"), outputStatus)
        XCTAssertTrue(outputStatus.contains("typing at the cursor failed"), outputStatus)
        XCTAssertTrue(outputStatus.contains("history save failed"), outputStatus)
        XCTAssertTrue(outputStatus.contains("check the history file and log"), outputStatus)
        XCTAssertFalse(outputStatus.contains("saved to history"), "the combined failure never claims a save")
        XCTAssertFalse(outputStatus.contains("copied"), "the combined failure never claims a copy")
    }

    func testGivenRetiredControllerWhenKeyUpThenNoHistoryRecordOrOutput() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.nowQueue = [Date(timeIntervalSince1970: 30)]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.shutdown()
        await controller.handleKeyUp()

        XCTAssertTrue(runtime.recordedTexts.isEmpty, "a retired session never records history")
        XCTAssertTrue(runtime.outputTexts.isEmpty, "a retired session never outputs")
        XCTAssertTrue(runtime.transcribedAudioURLs.isEmpty)
        XCTAssertTrue(statuses.snapshot().allSatisfy { !$0.contains("saved") })
    }

    func testGivenProviderLabelWhenTranscriptionFailsThenStatusNamesProvider() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-gemini-fail.m4a")
        runtime.byteCount = 256
        runtime.transcribeResult = .failure(.api(statusCode: 403, reason: "PERMISSION_DENIED"))
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 70),
            Date(timeIntervalSince1970: 70.5),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(
            dependencies: runtime.dependencies,
            providerLabel: "Gemini (Vertex)"
        ) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertTrue(
            statuses.snapshot().contains("Status: Gemini (Vertex) transcription failed - PERMISSION_DENIED"),
            "expected provider-named failure, got \(statuses.snapshot())"
        )
    }

    func testGivenRecordingWhenKeyDownAgainThenBusyStatus() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.nowQueue = [Date(timeIntervalSince1970: 30)]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyDown()

        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: busy - waiting for previous transcription",
            ]
        )
    }
}

private final class DictationRuntimeBox: @unchecked Sendable {
    let recordEntryID = UUID()
    var startResult = true
    var stopURL: URL?
    var transcribeResult: Result<String, TranscriptionError> = .success("")
    var transcribeCallCount = 0
    var transcribedAudioURLs: [URL] = []
    var outputResult: TextPaster.OutputResult = .inserted
    var outputTexts: [String] = []
    var recordFailure: HistoryStoreFailure?
    var recordedTexts: [String] = []
    var recordedDates: [Date] = []
    var events: [String] = []
    var updateOutcomes: [DictationOutcome] = []
    var byteCount = 0
    var removedFiles: [URL] = []
    var nowQueue: [Date] = []

    var dependencies: DictationDependencies {
        DictationDependencies(
            startRecording: {
                self.startResult
            },
            stopRecording: {
                self.stopURL
            },
            transcribe: { audioURL in
                self.transcribeCallCount += 1
                self.transcribedAudioURLs.append(audioURL)
                return self.transcribeResult
            },
            outputText: { text in
                self.events.append("output")
                self.outputTexts.append(text)
                return self.outputResult
            },
            recordTranscript: { text, date in
                self.events.append("record")
                self.recordedTexts.append(text)
                self.recordedDates.append(date)
                if let failure = self.recordFailure {
                    return .failure(failure)
                }
                return .success(TranscriptionHistoryEntry(id: self.recordEntryID,
                    recordedAt: date, text: text))
            },
            now: {
                if self.nowQueue.isEmpty {
                    return Date(timeIntervalSince1970: 0)
                }
                return self.nowQueue.removeFirst()
            },
            byteCount: { _ in
                self.byteCount
            },
            removeFile: { audioURL in
                self.removedFiles.append(audioURL)
            }
        )
    }
}

private final class StatusCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String] = []

    func append(_ value: String) {
        lock.lock()
        values.append(value)
        lock.unlock()
    }

    func snapshot() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }
}

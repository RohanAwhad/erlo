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
        XCTAssertEqual(runtime.removedFiles, [URL(fileURLWithPath: "/tmp/echo-short-hold.m4a")])
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: hold key slightly longer",
            ]
        )
    }

    func testGivenValidHoldWhenKeyUpThenTranscribeOutputAndReady() async {
        let runtime = DictationRuntimeBox()
        runtime.startResult = true
        runtime.stopURL = URL(fileURLWithPath: "/tmp/echo-valid-hold.m4a")
        runtime.byteCount = 1_024
        runtime.transcribeResult = .success(" hello world ")
        runtime.outputResult = TextPaster.OutputResult(method: .unicode, copiedToClipboard: true)
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 20),
            Date(timeIntervalSince1970: 20.30),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.transcribeCallCount, 1)
        XCTAssertEqual(runtime.transcribedAudioURLs, [URL(fileURLWithPath: "/tmp/echo-valid-hold.m4a")])
        XCTAssertEqual(runtime.outputTexts, ["hello world"])
        XCTAssertEqual(runtime.removedFiles, [URL(fileURLWithPath: "/tmp/echo-valid-hold.m4a")])
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: transcribing... (captured 1024 bytes)",
                "Status: transcription copied; output via unicode",
                "Status: ready - hold right option",
            ]
        )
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
        runtime.outputResult = TextPaster.OutputResult(method: .clipboardOnly, copiedToClipboard: true)
        runtime.nowQueue = [
            Date(timeIntervalSince1970: 60),
            Date(timeIntervalSince1970: 60.5),
        ]

        let statuses = StatusCollector()
        let controller = DictationController(dependencies: runtime.dependencies) { message in
            statuses.append(message)
        }

        await controller.handleKeyDown()
        await controller.handleKeyUp()

        XCTAssertEqual(runtime.outputTexts, ["hello"])
        XCTAssertEqual(
            statuses.snapshot(),
            [
                "Status: recording... (right option is active)",
                "Status: transcribing... (captured 3072 bytes)",
                "Status: copied to clipboard - grant Accessibility to type automatically",
                "Status: ready - hold right option",
            ]
        )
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
    var startResult = true
    var stopURL: URL?
    var transcribeResult: Result<String, TranscriptionError> = .success("")
    var transcribeCallCount = 0
    var transcribedAudioURLs: [URL] = []
    var outputResult = TextPaster.OutputResult(method: .unicode, copiedToClipboard: true)
    var outputTexts: [String] = []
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
                self.outputTexts.append(text)
                return self.outputResult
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

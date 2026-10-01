import AppKit
import AVFoundation
import Foundation

private let vKeyCode: CGKeyCode = 9

final class AudioRecorder: @unchecked Sendable {
    private var recorder: AVAudioRecorder?
    private var outputURL: URL?

    func start() -> Bool {
        let fileURL = temporaryRecordingURL()
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]

        guard let recorder = try? AVAudioRecorder(url: fileURL, settings: settings) else {
            return false
        }

        recorder.prepareToRecord()
        guard recorder.record() else {
            return false
        }

        self.recorder = recorder
        self.outputURL = fileURL
        return true
    }

    func stop() -> URL? {
        recorder?.stop()
        recorder = nil
        return outputURL
    }

    private func temporaryRecordingURL() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("echo-\(UUID().uuidString).m4a")
    }
}

enum TextPaster {
    enum OutputMethod: String, Sendable, Equatable {
        case unicode
        case commandV = "cmdv_fallback"
        case clipboardOnly = "clipboard_only"
    }

    struct OutputResult: Sendable {
        let method: OutputMethod
        let copiedToClipboard: Bool
    }

    static func pasteAtCursor(_ text: String) -> OutputResult {
        pasteAtCursor(text, canPostEvents: CGPreflightPostEventAccess())
    }

    /// `canPostEvents` is injected so the no-permission path is testable. Without
    /// post-event access the synthetic keystrokes below are silently dropped, so
    /// reporting `unicode`/`cmdv_fallback` would claim a delivery that never happened.
    static func pasteAtCursor(_ text: String, canPostEvents: Bool) -> OutputResult {
        let frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
        EchoLogger.log("text_output frontmost=\(frontmostBundleID)")
        EchoLogger.log("text_output access ax=\(AXIsProcessTrusted()) post=\(canPostEvents) listen=\(CGPreflightListenEventAccess())")

        let copiedToClipboard = copyToClipboard(text)
        EchoLogger.log("text_output clipboard=\(copiedToClipboard)")

        guard canPostEvents else {
            EchoLogger.log("text_output method=clipboard_only reason=post_event_access_missing")
            return OutputResult(method: .clipboardOnly, copiedToClipboard: copiedToClipboard)
        }

        if typeAtCursor(text) {
            EchoLogger.log("text_output method=unicode")
            return OutputResult(method: .unicode, copiedToClipboard: copiedToClipboard)
        }

        if pasteWithCommandV() {
            EchoLogger.log("text_output method=cmdv_fallback")
            return OutputResult(method: .commandV, copiedToClipboard: copiedToClipboard)
        }

        EchoLogger.log("text_output method=clipboard_only")
        return OutputResult(method: .clipboardOnly, copiedToClipboard: copiedToClipboard)
    }

    private static func copyToClipboard(_ text: String) -> Bool {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }

    private static func typeAtCursor(_ text: String) -> Bool {
        guard !text.isEmpty else {
            return false
        }

        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return false
        }

        let utf16 = Array(text.utf16)
        let chunkSize = 120
        var startIndex = 0

        while startIndex < utf16.count {
            let endIndex = min(startIndex + chunkSize, utf16.count)
            let chunk = Array(utf16[startIndex..<endIndex])

            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else {
                return false
            }

            keyDown.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
            keyUp.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)

            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)

            startIndex = endIndex
            usleep(1_500)
        }

        return true
    }

    private static func pasteWithCommandV() -> Bool {
        usleep(30_000)

        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return false
        }

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cghidEventTap)

        return true
    }
}

struct DictationDependencies: Sendable {
    let startRecording: @Sendable () -> Bool
    let stopRecording: @Sendable () -> URL?
    let transcribe: @Sendable (URL) async -> Result<String, TranscriptionError>
    let outputText: @Sendable (String) -> TextPaster.OutputResult
    let now: @Sendable () -> Date
    let byteCount: @Sendable (URL?) -> Int
    let removeFile: @Sendable (URL) -> Void

    static func live(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>
    ) -> DictationDependencies {
        let recorder = AudioRecorder()
        return DictationDependencies(
            startRecording: {
                recorder.start()
            },
            stopRecording: {
                recorder.stop()
            },
            transcribe: transcribe,
            outputText: { text in
                TextPaster.pasteAtCursor(text)
            },
            now: {
                Date()
            },
            byteCount: { audioURL in
                let path = audioURL?.path ?? ""
                return (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue ?? 0
            },
            removeFile: { audioURL in
                try? FileManager.default.removeItem(at: audioURL)
            }
        )
    }
}

actor DictationController {
    private let dependencies: DictationDependencies
    private let onStatus: @Sendable (String) -> Void
    private let providerLabel: String

    private var state = DictationState()

    init(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        providerLabel: String = "",
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        dependencies = .live(transcribe: transcribe)
        self.providerLabel = providerLabel
        self.onStatus = onStatus
    }

    init(
        dependencies: DictationDependencies,
        providerLabel: String = "",
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        self.dependencies = dependencies
        self.providerLabel = providerLabel
        self.onStatus = onStatus
    }

    func handleKeyDown() {
        switch DictationBehavior.keyDownDecision(for: state.phase) {
        case .busy:
            onStatus("Status: busy - waiting for previous transcription")
        case .startRecording:
            guard dependencies.startRecording() else {
                print("Could not start microphone recording.")
                onStatus("Status: failed to start microphone recording")
                return
            }

            state.phase = .recording
            state.recordingStartTime = dependencies.now()
            print("Recording... (hold right option)")
            onStatus("Status: recording... (right option is active)")
        }
    }

    func handleKeyUp() async {
        guard state.phase == .recording else {
            onStatus("Status: hold right option to record")
            return
        }

        let now = dependencies.now()
        let heldFor = now.timeIntervalSince(state.recordingStartTime ?? now)
        let audioURL = dependencies.stopRecording()
        state.recordingStartTime = nil
        let byteCount = dependencies.byteCount(audioURL)

        let decision = DictationBehavior.keyUpDecision(
            for: .recording,
            heldFor: heldFor,
            audioURL: audioURL,
            byteCount: byteCount
        )

        switch decision {
        case .idlePrompt:
            state.phase = .idle
            onStatus("Status: hold right option to record")
            return
        case .ignoreShortHold:
            if let audioURL {
                dependencies.removeFile(audioURL)
            }
            state.phase = .idle
            print("Ignored: key hold too short.")
            onStatus("Status: hold key slightly longer")
            return
        case .missingAudio:
            state.phase = .idle
            print("Could not read captured audio.")
            onStatus("Status: captured audio missing")
            return
        case let .transcribe(audioURL, byteCount):
            EchoLogger.log("recording_file bytes=\(byteCount)")

            state.phase = .transcribing
            print("Transcribing...")
            onStatus("Status: transcribing... (captured \(byteCount) bytes)")

            let outcome = await dependencies.transcribe(audioURL)
            dependencies.removeFile(audioURL)

            switch outcome {
            case let .success(transcript):
                let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    print("No transcription returned.")
                    onStatus("Status: no transcription returned")
                } else {
                    let result = dependencies.outputText(text)
                    print("Output transcription with method: \(result.method.rawValue)")

                    if !result.copiedToClipboard {
                        onStatus("Status: output via \(result.method.rawValue); clipboard write failed")
                    } else if result.method == .clipboardOnly {
                        onStatus("Status: copied to clipboard - grant Accessibility to type automatically")
                    } else {
                        onStatus("Status: transcription copied; output via \(result.method.rawValue)")
                    }
                }
            case let .failure(error):
                print("Transcription failed: \(error)")
                let prefix = providerLabel.isEmpty ? "" : "\(providerLabel) "
                onStatus("Status: \(prefix)transcription failed - \(error.shortReason)")
            }

            state.phase = .idle
            onStatus("Status: ready - hold right option")
        }
    }
}

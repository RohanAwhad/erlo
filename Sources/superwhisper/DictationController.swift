import AppKit
import AVFoundation
import Foundation

private let vKeyCode: CGKeyCode = 9

final class AudioRecorder: @unchecked Sendable {
    private var recorder: AVAudioRecorder?
    private var outputURL: URL?

    func start() -> Bool {
        if let staleURL = stop() {
            try? FileManager.default.removeItem(at: staleURL)
        }
        let fileURL = temporaryRecordingURL()
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]

        guard let recorder = try? AVAudioRecorder(url: fileURL, settings: settings) else {
            try? FileManager.default.removeItem(at: fileURL)
            return false
        }

        recorder.isMeteringEnabled = true
        guard recorder.prepareToRecord(), recorder.record() else {
            recorder.stop()
            try? FileManager.default.removeItem(at: fileURL)
            return false
        }

        self.recorder = recorder
        self.outputURL = fileURL
        return true
    }

    func stop() -> URL? {
        recorder?.stop()
        recorder = nil
        defer { outputURL = nil }
        return outputURL
    }

    func averagePower() -> Float? {
        guard let recorder, recorder.isRecording else { return nil }
        recorder.updateMeters()
        return recorder.averagePower(forChannel: 0)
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

    struct Dependencies {
        let canPostEvents: () -> Bool
        let copy: (String) -> Bool
        let type: (String) -> Bool
        let commandV: () -> Bool
        let context: () -> String

        static func live(canPostEvents: (() -> Bool)? = nil) -> Dependencies {
            Dependencies(
                canPostEvents: canPostEvents ?? { CGPreflightPostEventAccess() },
                copy: TextPaster.copyToClipboard,
                type: TextPaster.typeAtCursor,
                commandV: TextPaster.pasteWithCommandV,
                context: {
                    let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
                    return "frontmost=\(bundleID) access ax=\(AXIsProcessTrusted()) listen=\(CGPreflightListenEventAccess())"
                }
            )
        }
    }

    static func pasteAtCursor(_ text: String) -> OutputResult {
        pasteAtCursor(text, dependencies: .live())
    }

    static func pasteAtCursor(_ text: String, canPostEvents: Bool) -> OutputResult {
        pasteAtCursor(text, dependencies: .live(canPostEvents: { canPostEvents }))
    }

    static func pasteAtCursor(_ text: String, dependencies: Dependencies) -> OutputResult {
        let canPostEvents = dependencies.canPostEvents()
        EchoLogger.log("text_output \(dependencies.context()) post=\(canPostEvents)")

        let copiedToClipboard = dependencies.copy(text)
        EchoLogger.log("text_output clipboard=\(copiedToClipboard)")

        guard canPostEvents else {
            EchoLogger.log("text_output method=clipboard_only reason=post_event_access_missing")
            return OutputResult(method: .clipboardOnly, copiedToClipboard: copiedToClipboard)
        }

        if dependencies.type(text) {
            EchoLogger.log("text_output method=unicode")
            return OutputResult(method: .unicode, copiedToClipboard: copiedToClipboard)
        }

        if dependencies.commandV() {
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

enum DictationOutcome: Equatable, Sendable {
    case failedToStart
    case shortHold
    case missingAudio
    case emptyTranscript
    case transcriptionFailed(String)
    case output(method: TextPaster.OutputMethod, copiedToClipboard: Bool)
    case cancelled
}

struct DictationUpdate: Equatable, Sendable {
    let controllerGeneration: UUID
    let sessionID: UUID
    let sequence: UInt64
    let phase: DictationPhase
    let elapsedSeconds: TimeInterval
    let normalizedLevel: Float?
    let engineLabel: String
    let outcome: DictationOutcome?
}

enum RecordingMeter {
    static let samplesPerSecond: Double = 20
    static let historyLimit = 40

    static func normalize(decibels: Float?) -> Float {
        guard let decibels, decibels.isFinite else { return 0 }
        return min(1, max(0, (decibels + 60) / 60))
    }

    static func history(appending level: Float, to history: [Float]) -> [Float] {
        let sample = level.isFinite ? min(1, max(0, level)) : 0
        return Array((history + [sample]).suffix(historyLimit))
    }

    static func elapsed(start: TimeInterval, now: TimeInterval, previous: TimeInterval = 0) -> TimeInterval {
        let previous = previous.isFinite ? max(0, previous) : 0
        guard start.isFinite, now.isFinite else { return previous }
        let elapsed = now - start
        return elapsed.isFinite ? max(previous, max(0, elapsed)) : previous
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
    let averagePower: @Sendable () -> Float?
    let meterTicks: @Sendable () -> AsyncStream<Void>
    let monotonicTime: (@Sendable () -> TimeInterval)?

    init(
        startRecording: @escaping @Sendable () -> Bool,
        stopRecording: @escaping @Sendable () -> URL?,
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        outputText: @escaping @Sendable (String) -> TextPaster.OutputResult,
        now: @escaping @Sendable () -> Date,
        byteCount: @escaping @Sendable (URL?) -> Int,
        removeFile: @escaping @Sendable (URL) -> Void,
        averagePower: @escaping @Sendable () -> Float? = { nil },
        meterTicks: @escaping @Sendable () -> AsyncStream<Void> = { AsyncStream { $0.finish() } },
        monotonicTime: (@Sendable () -> TimeInterval)? = nil
    ) {
        self.startRecording = startRecording
        self.stopRecording = stopRecording
        self.transcribe = transcribe
        self.outputText = outputText
        self.now = now
        self.byteCount = byteCount
        self.removeFile = removeFile
        self.averagePower = averagePower
        self.meterTicks = meterTicks
        self.monotonicTime = monotonicTime
    }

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
            },
            averagePower: {
                recorder.averagePower()
            },
            meterTicks: {
                AsyncStream(unfolding: {
                    try? await Task.sleep(for: .milliseconds(50))
                    return Task.isCancelled ? nil : ()
                })
            },
            monotonicTime: {
                ProcessInfo.processInfo.systemUptime
            }
        )
    }
}

actor DictationController {
    private let dependencies: DictationDependencies
    private let onStatus: @Sendable (String) -> Void
    private let onUpdate: (@Sendable (DictationUpdate) -> Void)?
    private let providerLabel: String
    private let engineLabel: String
    let controllerGeneration: UUID

    private var state = DictationState()
    private var sessionID: UUID?
    private var sequence: UInt64 = 0
    private var recordingStartClock: TimeInterval?
    private var elapsedSeconds: TimeInterval = 0
    private var sampler: Task<Void, Never>?
    private var isRetired = false

    init(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        providerLabel: String = "",
        controllerGeneration: UUID = UUID(),
        engineLabel: String? = nil,
        onUpdate: (@Sendable (DictationUpdate) -> Void)? = nil,
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        dependencies = .live(transcribe: transcribe)
        self.providerLabel = providerLabel
        self.controllerGeneration = controllerGeneration
        self.engineLabel = engineLabel ?? providerLabel
        self.onUpdate = onUpdate
        self.onStatus = onStatus
    }

    init(
        dependencies: DictationDependencies,
        providerLabel: String = "",
        controllerGeneration: UUID = UUID(),
        engineLabel: String? = nil,
        onUpdate: (@Sendable (DictationUpdate) -> Void)? = nil,
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        self.dependencies = dependencies
        self.providerLabel = providerLabel
        self.controllerGeneration = controllerGeneration
        self.engineLabel = engineLabel ?? providerLabel
        self.onUpdate = onUpdate
        self.onStatus = onStatus
    }

    func isBusy() -> Bool {
        state.phase != .idle
    }

    func handleKeyDown() {
        guard !isRetired, !Task.isCancelled else { return }
        switch DictationBehavior.keyDownDecision(for: state.phase) {
        case .busy:
            onStatus("Status: busy - waiting for previous transcription")
        case .startRecording:
            sessionID = UUID()
            elapsedSeconds = 0
            guard dependencies.startRecording() else {
                onStatus("Status: failed to start microphone recording")
                publish(outcome: .failedToStart)
                return
            }

            state.phase = .recording
            recordingStartClock = currentTime()
            onStatus("Status: recording... (right option is active)")
            publish()
            startSampler()
        }
    }

    func handleKeyUp() async {
        guard !isRetired, !Task.isCancelled else { return }
        guard state.phase == .recording else {
            if state.phase == .idle {
                onStatus("Status: hold right option to record")
            }
            return
        }

        cancelSampler()
        updateElapsed()
        let audioURL = dependencies.stopRecording()
        recordingStartClock = nil
        let byteCount = dependencies.byteCount(audioURL)

        let decision = DictationBehavior.keyUpDecision(
            for: .recording,
            heldFor: elapsedSeconds,
            audioURL: audioURL,
            byteCount: byteCount
        )

        switch decision {
        case .idlePrompt:
            state.phase = .idle
            onStatus("Status: hold right option to record")
            publish()
        case .ignoreShortHold:
            if let audioURL {
                dependencies.removeFile(audioURL)
            }
            state.phase = .idle
            onStatus("Status: hold key slightly longer")
            publish(outcome: .shortHold)
        case .missingAudio:
            state.phase = .idle
            onStatus("Status: captured audio missing")
            publish(outcome: .missingAudio)
        case let .transcribe(audioURL, byteCount):
            EchoLogger.log("recording_file bytes=\(byteCount)")
            state.phase = .transcribing
            onStatus("Status: transcribing... (captured \(byteCount) bytes)")
            publish()

            let transcribingSession = sessionID
            let result = await dependencies.transcribe(audioURL)
            // An in-flight consumer owns the file until it returns, even after shutdown.
            dependencies.removeFile(audioURL)
            guard !isRetired, !Task.isCancelled, sessionID == transcribingSession else { return }

            let outcome: DictationOutcome
            switch result {
            case let .success(transcript):
                let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    onStatus("Status: no transcription returned")
                    outcome = .emptyTranscript
                } else {
                    let output = dependencies.outputText(text)
                    outcome = .output(method: output.method, copiedToClipboard: output.copiedToClipboard)
                    if !output.copiedToClipboard {
                        onStatus("Status: output via \(output.method.rawValue); clipboard write failed")
                    } else if output.method == .clipboardOnly {
                        onStatus("Status: copied to clipboard - grant Accessibility to type automatically")
                    } else {
                        onStatus("Status: transcription copied; output via \(output.method.rawValue)")
                    }
                }
            case let .failure(error):
                let prefix = providerLabel.isEmpty ? "" : "\(providerLabel) "
                onStatus("Status: \(prefix)transcription failed - \(error.shortReason)")
                outcome = .transcriptionFailed(error.shortReason)
            }

            state.phase = .idle
            onStatus("Status: ready - hold right option")
            publish(outcome: outcome)
        }
    }

    func shutdown() {
        guard !isRetired else { return }
        let wasBusy = state.phase != .idle
        cancelSampler()
        if state.phase == .recording {
            updateElapsed()
            if let audioURL = dependencies.stopRecording() {
                dependencies.removeFile(audioURL)
            }
        }
        recordingStartClock = nil
        isRetired = true
        state.phase = .idle
        if wasBusy {
            publish(outcome: .cancelled)
        }
    }

    private func currentTime() -> TimeInterval {
        dependencies.monotonicTime?() ?? dependencies.now().timeIntervalSinceReferenceDate
    }

    private func updateElapsed() {
        guard let start = recordingStartClock else { return }
        elapsedSeconds = RecordingMeter.elapsed(start: start, now: currentTime(), previous: elapsedSeconds)
    }

    private func startSampler() {
        guard sampler == nil, let sessionID else { return }
        let ticks = dependencies.meterTicks()
        sampler = Task { [weak self] in
            for await _ in ticks {
                guard !Task.isCancelled else { return }
                await self?.sample(sessionID: sessionID)
            }
        }
    }

    private func cancelSampler() {
        sampler?.cancel()
        sampler = nil
    }

    private func sample(sessionID: UUID) {
        guard !isRetired, state.phase == .recording, self.sessionID == sessionID else { return }
        updateElapsed()
        publish(level: RecordingMeter.normalize(decibels: dependencies.averagePower()))
    }

    private func publish(level: Float? = nil, outcome: DictationOutcome? = nil) {
        guard let sessionID else { return }
        sequence += 1
        onUpdate?(DictationUpdate(
            controllerGeneration: controllerGeneration,
            sessionID: sessionID,
            sequence: sequence,
            phase: state.phase,
            elapsedSeconds: elapsedSeconds,
            normalizedLevel: state.phase == .recording ? level : nil,
            engineLabel: engineLabel,
            outcome: outcome
        ))
    }
}

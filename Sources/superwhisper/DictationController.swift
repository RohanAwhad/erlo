import Accelerate
import AppKit
import AVFoundation
import Foundation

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
        EchoLogger.debug("audio_capture default_input_type=\(AVCaptureDevice.default(for: .audio)?.deviceType.rawValue ?? "unknown")")
        return true
    }

    func stop() -> URL? {
        if let recorder {
            EchoLogger.debug("audio_capture active_at_stop=\(recorder.isRecording) seconds=\(recorder.currentTime)")
        }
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

    /// Inspect finalized mono audio in bounded chunks. File size alone includes container overhead.
    static func captureSummary(_ url: URL) -> String {
        guard let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096),
              let samples = buffer.floatChannelData?[0] else { return "decode=unreadable" }
        var frames = 0
        var peak: Float = 0
        while file.framePosition < file.length {
            guard (try? file.read(into: buffer)) != nil, buffer.frameLength > 0 else { return "decode=incomplete" }
            var chunkPeak: Float = 0
            vDSP_maxmgv(samples, 1, &chunkPeak, vDSP_Length(buffer.frameLength))
            peak = max(peak, chunkPeak)
            frames += Int(buffer.frameLength)
        }
        return "decoded_frames=\(frames) seconds=\(Double(frames) / file.processingFormat.sampleRate) peak=\(peak)"
    }

    private func temporaryRecordingURL() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("echo-\(UUID().uuidString).m4a")
    }
}

/// Why cursor insertion was unavailable. Raw values are the stable diagnostic vocabulary.
enum TextInsertionFailure: String, Equatable, Sendable {
    case postEventAccessMissing = "post_event_access_missing"
    case typingFailed = "typing_failed"
}

enum TextPaster {
    enum OutputResult: Equatable, Sendable {
        case inserted
        case notInserted(TextInsertionFailure)

        var logValue: String {
            switch self {
            case .inserted:
                return "inserted"
            case let .notInserted(reason):
                return "insertion_unavailable:\(reason.rawValue)"
            }
        }
    }

    struct Dependencies {
        let canPostEvents: () -> Bool
        let type: (String) -> Bool
        let context: () -> String

        static func live(canPostEvents: (() -> Bool)? = nil) -> Dependencies {
            Dependencies(
                canPostEvents: canPostEvents ?? { CGPreflightPostEventAccess() },
                type: TextPaster.typeAtCursor,
                context: {
                    let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
                    return "frontmost=\(bundleID) access ax=\(AXIsProcessTrusted()) listen=\(CGPreflightListenEventAccess())"
                }
            )
        }
    }

    static func insertAtCursor(_ text: String) -> OutputResult {
        insertAtCursor(text, dependencies: .live())
    }

    static func insertAtCursor(_ text: String, canPostEvents: Bool) -> OutputResult {
        insertAtCursor(text, dependencies: .live(canPostEvents: { canPostEvents }))
    }

    /// Types at the cursor through PostEvent only. It never reads or writes the pasteboard and
    /// never sends Cmd+V: there is no clipboard dependency to call.
    static func insertAtCursor(_ text: String, dependencies: Dependencies) -> OutputResult {
        let canPostEvents = dependencies.canPostEvents()
        let context = dependencies.context()
        let result: OutputResult
        if canPostEvents {
            result = dependencies.type(text) ? .inserted : .notInserted(.typingFailed)
        } else {
            result = .notInserted(.postEventAccessMissing)
        }
        EchoLogger.log("text_output \(context) post=\(canPostEvents) method=\(result.logValue)"
            + Self.reasonSuffix(for: result))
        return result
    }

    private static func reasonSuffix(for result: OutputResult) -> String {
        guard case let .notInserted(reason) = result else { return "" }
        return " reason=\(reason.rawValue)"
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
}

enum DictationOutcome: Equatable, Sendable {
    case failedToStart
    case shortHold
    case missingAudio
    case emptyTranscript
    case transcriptionFailed(String)
    case output(insertion: TextPaster.OutputResult, history: HistoryRecordOutcome)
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
    /// Saves a live, non-empty, trimmed transcript before insertion is attempted. Non-optional:
    /// production composition cannot silently skip history.
    let recordTranscript: @Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>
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
        recordTranscript: @escaping @Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>,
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
        self.recordTranscript = recordTranscript
        self.now = now
        self.byteCount = byteCount
        self.removeFile = removeFile
        self.averagePower = averagePower
        self.meterTicks = meterTicks
        self.monotonicTime = monotonicTime
    }

    /// The single production save closure. It trims and refuses empty text before the store is
    /// called (the fixed failure enum has no empty-text case; the controller never offers empty
    /// text), then appends with the injected clock date.
    static func recordSeam(historyStore: TranscriptionHistoryStore)
        -> @Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure> {
        { text, date in
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                EchoLogger.log("history_record_rejected reason=empty_text")
                return .failure(.writeFailed)
            }
            return await historyStore.append(text: trimmed, recordedAt: date)
        }
    }

    /// Production factory: the history store is required (there is no store-less overload).
    static func live(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        historyStore: TranscriptionHistoryStore
    ) -> DictationDependencies {
        let recorder = AudioRecorder()
        return DictationDependencies(
            startRecording: {
                recorder.start()
            },
            stopRecording: {
                recorder.stop()
            },
            transcribe: { url in
                EchoLogger.debug("audio_finalized \(AudioRecorder.captureSummary(url))")
                return await transcribe(url)
            },
            outputText: { text in
                TextPaster.insertAtCursor(text)
            },
            recordTranscript: recordSeam(historyStore: historyStore),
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
    private var meterUnavailable = false
    private var traceID: String { sessionID?.uuidString ?? "none" }

    init(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        historyStore: TranscriptionHistoryStore,
        providerLabel: String = "",
        controllerGeneration: UUID = UUID(),
        engineLabel: String? = nil,
        onUpdate: (@Sendable (DictationUpdate) -> Void)? = nil,
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        dependencies = .live(transcribe: transcribe, historyStore: historyStore)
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
            meterUnavailable = false
            guard dependencies.startRecording() else {
                EchoLogger.debug("recording_start session=\(traceID) success=false")
                onStatus("Status: failed to start microphone recording")
                publish(outcome: .failedToStart)
                return
            }

            state.phase = .recording
            recordingStartClock = currentTime()
            EchoLogger.debug("recording_start session=\(traceID) success=true")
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
        EchoLogger.debug("recording_stop session=\(traceID) reason=release seconds=\(elapsedSeconds) bytes=\(byteCount)")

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
            if let audioURL { dependencies.removeFile(audioURL) }
            state.phase = .idle
            onStatus("Status: captured audio missing")
            publish(outcome: .missingAudio)
        case let .transcribe(audioURL, byteCount):
            EchoLogger.log("recording_file bytes=\(byteCount)")
            state.phase = .transcribing
            onStatus("Status: transcribing... (captured \(byteCount) bytes)")
            publish()

            let transcribingSession = sessionID
            let started = ProcessInfo.processInfo.systemUptime
            let result = await dependencies.transcribe(audioURL)
            EchoLogger.debug("transcription_end session=\(traceID) seconds=\(ProcessInfo.processInfo.systemUptime - started)"
                + " success=\((try? result.get()) != nil)")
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
                    // Save before insertion (R-003); a failed save never aborts insertion.
                    let history = await recordHistory(text)
                    guard !isRetired, !Task.isCancelled, sessionID == transcribingSession else { return }
                    let insertion = dependencies.outputText(text)
                    outcome = .output(insertion: insertion, history: history)
                    onStatus("Status: \(DictationStatusText.output(insertion: insertion, history: history))")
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

    func cancelRecording() {
        guard state.phase == .recording else { return }
        cancelSampler()
        updateElapsed()
        EchoLogger.debug("recording_stop session=\(traceID) reason=cancel seconds=\(elapsedSeconds)")
        if let audioURL = dependencies.stopRecording() {
            dependencies.removeFile(audioURL)
        }
        recordingStartClock = nil
        state.phase = .idle
        onStatus("Status: ready - hold right option")
        publish(outcome: .cancelled)
    }

    func shutdown() {
        guard !isRetired else { return }
        let wasBusy = state.phase != .idle
        cancelSampler()
        if state.phase == .recording {
            updateElapsed()
            EchoLogger.debug("recording_stop session=\(traceID) reason=shutdown seconds=\(elapsedSeconds)")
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

    private func recordHistory(_ text: String) async -> HistoryRecordOutcome {
        switch await dependencies.recordTranscript(text, dependencies.now()) {
        case let .success(entry):
            return .saved(entry)
        case let .failure(failure):
            return .failed(failure)
        }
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
        let power = dependencies.averagePower()
        if meterUnavailable != (power == nil) {
            meterUnavailable = power == nil
            EchoLogger.debug("recording_meter session=\(traceID) unavailable=\(meterUnavailable)")
        }
        publish(level: RecordingMeter.normalize(decibels: power))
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

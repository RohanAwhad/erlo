import Accelerate
import AppKit
import AVFoundation
import Foundation

private final class AudioTapCursor: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    var offset: AVAudioFrameCount = 0

    init(buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }
}

final class AudioTapConverter: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let outputFormat: AVAudioFormat

    init?(from inputFormat: AVAudioFormat, to outputFormat: AVAudioFormat) {
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else { return nil }
        self.converter = converter
        self.outputFormat = outputFormat
    }

    /// Each input buffer is sliced to the packet count requested by AVAudioConverter so
    /// streaming sample-rate conversion consumes every frame.
    func convert(_ input: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        let ratio = outputFormat.sampleRate / input.format.sampleRate
        let capacity = AVAudioFrameCount((Double(input.frameLength) * ratio).rounded(.up)) + 64
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: max(1, capacity)) else {
            return nil
        }
        let cursor = AudioTapCursor(buffer: input)
        var conversionError: NSError?
        let status = converter.convert(to: output, error: &conversionError) { requested, state in
            let available = cursor.buffer.frameLength - cursor.offset
            guard available > 0 else {
                state.pointee = .noDataNow
                return nil
            }
            let take = min(AVAudioFrameCount(requested), available)
            guard let chunk = Self.slice(cursor.buffer, offset: cursor.offset, count: take) else {
                state.pointee = .noDataNow
                return nil
            }
            cursor.offset += take
            state.pointee = .haveData
            return chunk
        }
        guard conversionError == nil, status != .error, output.frameLength > 0 else { return nil }
        return output
    }

    private static func slice(
        _ buffer: AVAudioPCMBuffer,
        offset: AVAudioFrameCount,
        count: AVAudioFrameCount
    ) -> AVAudioPCMBuffer? {
        guard let source = buffer.floatChannelData,
              let slice = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: count),
              let destination = slice.floatChannelData else { return nil }
        slice.frameLength = count
        let bytes = Int(count) * MemoryLayout<Float>.size
        for channel in 0 ..< Int(buffer.format.channelCount) {
            memcpy(destination[channel], source[channel].advanced(by: Int(offset)), bytes)
        }
        return slice
    }
}

final class AudioRecorder: @unchecked Sendable {
    private static let captureFormat: AVAudioFormat? = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)

    private let lock = NSLock()
    private let lifecycleLock = NSLock()
    private let configurationQueue = DispatchQueue(label: "erlo.audio-capture.configuration")
    private var engine: AVAudioEngine?
    private var pcmURL: URL?
    private var pcmHandle: FileHandle?
    private var outputURL: URL?
    private var tapConverter: AudioTapConverter?
    private var lastLevel: Float?
    private var configurationObserver: NSObjectProtocol?
    private var captureFailed = false

    var currentRecordingURL: URL? {
        lock.lock()
        defer { lock.unlock() }
        return pcmURL
    }

    func start() -> Bool {
        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }
        return startLocked()
    }

    private func startLocked() -> Bool {
        if let staleURL = stopLocked() {
            try? FileManager.default.removeItem(at: staleURL)
        }
        let finalURL = temporaryRecordingURL(extension: "m4a")
        let rawURL = temporaryRecordingURL(extension: "pcm")
        guard FileManager.default.createFile(atPath: rawURL.path, contents: nil),
              let handle = try? FileHandle(forWritingTo: rawURL),
              let targetFormat = Self.captureFormat else {
            try? FileManager.default.removeItem(at: rawURL)
            return false
        }
        let engine = AVAudioEngine()
        let inputFormat = engine.inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0,
              let tapConverter = AudioTapConverter(from: inputFormat, to: targetFormat) else {
            try? handle.close()
            try? FileManager.default.removeItem(at: rawURL)
            return false
        }
        lock.lock()
        self.engine = engine
        self.pcmURL = rawURL
        self.pcmHandle = handle
        self.outputURL = finalURL
        self.tapConverter = tapConverter
        self.lastLevel = nil
        self.captureFailed = false
        lock.unlock()

        engine.inputNode.installTap(onBus: 0, bufferSize: 4_096, format: inputFormat) { [weak self] buffer, _ in
            self?.consume(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            lock.lock()
            self.engine = nil
            self.pcmURL = nil
            self.outputURL = nil
            self.tapConverter = nil
            self.pcmHandle = nil
            lock.unlock()
            try? handle.close()
            try? FileManager.default.removeItem(at: rawURL)
            try? FileManager.default.removeItem(at: finalURL)
            return false
        }
        let observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] notification in
            guard let notifiedEngine = notification.object as? AVAudioEngine else { return }
            self?.configurationQueue.async { [weak self] in
                self?.restartAfterConfigurationChange(engine: notifiedEngine)
            }
        }
        lock.lock()
        self.configurationObserver = observer
        lock.unlock()
        ErloLogger.debug("audio_capture engine=AVAudioEngine sample_rate=\(inputFormat.sampleRate) channels=\(inputFormat.channelCount) default_input_type=\(AVCaptureDevice.default(for: .audio)?.deviceType.rawValue ?? "unknown")")
        return true
    }

    /// The engine stops and the input format can change when the route or sample rate changes.
    /// Requery the input format, rebuild the converter and restart capture on the same buffer.
    private func restartAfterConfigurationChange(engine notifiedEngine: AVAudioEngine) {
        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }
        lock.lock()
        guard let engine, engine === notifiedEngine, !captureFailed,
              let targetFormat = Self.captureFormat else {
            lock.unlock()
            return
        }
        lock.unlock()
        ErloLogger.log("audio_capture_configuration_change")

        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        let inputFormat = engine.inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0,
              let converter = AudioTapConverter(from: inputFormat, to: targetFormat) else {
            lock.lock()
            captureFailed = true
            lock.unlock()
            ErloLogger.log("audio_capture_restart_failed reason=input_format")
            return
        }
        lock.lock()
        guard self.engine === engine, !captureFailed else {
            lock.unlock()
            return
        }
        tapConverter = converter
        lock.unlock()
        engine.inputNode.installTap(onBus: 0, bufferSize: 4_096, format: inputFormat) { [weak self] buffer, _ in
            self?.consume(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            lock.lock()
            captureFailed = true
            lock.unlock()
            ErloLogger.log("audio_capture_restart_failed reason=start")
        }
    }

    func stop() -> URL? {
        lifecycleLock.lock()
        defer { lifecycleLock.unlock() }
        return stopLocked()
    }

    private func stopLocked() -> URL? {
        lock.lock()
        let engine = self.engine
        let handle = self.pcmHandle
        let rawURL = self.pcmURL
        let finalURL = self.outputURL
        let observer = self.configurationObserver
        let failed = self.captureFailed
        self.engine = nil
        self.pcmURL = nil
        self.pcmHandle = nil
        self.outputURL = nil
        self.tapConverter = nil
        self.configurationObserver = nil
        self.captureFailed = false
        lock.unlock()

        if let observer { NotificationCenter.default.removeObserver(observer) }
        if let engine {
            let wasRunning = engine.isRunning
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            ErloLogger.debug("audio_capture active_at_stop=\(wasRunning)")
        }
        if let handle { try? handle.close() }
        guard let rawURL, let finalURL else { return nil }
        if failed {
            try? FileManager.default.removeItem(at: rawURL)
            try? FileManager.default.removeItem(at: finalURL)
            ErloLogger.log("audio_capture_failed reason=capture_incomplete")
            return nil
        }
        let encoded = Self.writeFinalM4A(fromPCM: rawURL, to: finalURL)
        try? FileManager.default.removeItem(at: rawURL)
        guard encoded else {
            try? FileManager.default.removeItem(at: finalURL)
            return nil
        }
        return finalURL
    }

    func averagePower() -> Float? {
        lock.lock()
        defer { lock.unlock() }
        return engine == nil ? nil : lastLevel
    }

    private func consume(_ input: AVAudioPCMBuffer) {
        lock.lock()
        guard let tapConverter else {
            lock.unlock()
            return
        }
        lock.unlock()
        guard let output = tapConverter.convert(input) else { return }
        let frames = Int(output.frameLength)
        guard frames > 0, let samples = output.floatChannelData?[0] else { return }
        let data = Data(bytes: samples, count: frames * MemoryLayout<Float>.size)
        var rms: Float = 0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(frames))
        let level = max(-160, min(0, 20 * log10(max(rms, 0.000_000_1))))
        var writeFailed = false
        lock.lock()
        if let handle = pcmHandle {
            do {
                try handle.write(contentsOf: data)
                lastLevel = level
            } catch {
                captureFailed = true
                writeFailed = true
            }
        }
        lock.unlock()
        if writeFailed { ErloLogger.log("audio_capture_write_failed") }
    }

    static func writeFinalM4A(fromPCM rawURL: URL, to finalURL: URL) -> Bool {
        guard let data = try? Data(contentsOf: rawURL) else { return false }
        return writeM4A(pcmFloatData: data, to: finalURL)
    }

    static func writeM4A(pcmFloatData data: Data, to finalURL: URL) -> Bool {
        let floatCount = data.count / MemoryLayout<Float>.size
        guard floatCount > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                         channels: 1, interleaved: false) else { return false }
        do {
            let file = try AVAudioFile(forWriting: finalURL, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ])
            let chunkFrames = 16_000
            return data.withUnsafeBytes { raw -> Bool in
                guard let base = raw.baseAddress else { return false }
                var offset = 0
                while offset < floatCount {
                    let count = min(chunkFrames, floatCount - offset)
                    guard let chunk = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
                          let destination = chunk.floatChannelData?[0] else { return false }
                    chunk.frameLength = AVAudioFrameCount(count)
                    memcpy(destination, base.advanced(by: offset * MemoryLayout<Float>.size),
                           count * MemoryLayout<Float>.size)
                    do { try file.write(from: chunk) } catch { return false }
                    offset += count
                }
                return true
            }
        } catch {
            return false
        }
    }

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

    private func temporaryRecordingURL(extension pathExtension: String) -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("erlo-\(UUID().uuidString).\(pathExtension)")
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
        ErloLogger.log("text_output \(context) post=\(canPostEvents) method=\(result.logValue)"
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

struct LiveTranscriptPreview: Equatable, Sendable {
    let text: String
    let revision: UInt64
}

enum HistoryDraftChange: Equatable, Sendable {
    case upserted(TranscriptionHistoryEntry)
    case removed(UUID)
}

extension TranscriptionError {
    static func isTransient(_ error: TranscriptionError) -> Bool {
        switch error {
        case .transportUnavailable:
            return true
        case let .api(statusCode, _):
            return statusCode == 408 || statusCode == 429 || (500...599).contains(statusCode)
        case .audioUnreadable, .malformedResponse:
            return false
        }
    }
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
    let preview: LiveTranscriptPreview?
    let historyDraft: HistoryDraftChange?

    init(
        controllerGeneration: UUID,
        sessionID: UUID,
        sequence: UInt64,
        phase: DictationPhase,
        elapsedSeconds: TimeInterval,
        normalizedLevel: Float?,
        engineLabel: String,
        outcome: DictationOutcome?,
        preview: LiveTranscriptPreview? = nil,
        historyDraft: HistoryDraftChange? = nil
    ) {
        self.controllerGeneration = controllerGeneration
        self.sessionID = sessionID
        self.sequence = sequence
        self.phase = phase
        self.elapsedSeconds = elapsedSeconds
        self.normalizedLevel = normalizedLevel
        self.engineLabel = engineLabel
        self.outcome = outcome
        self.preview = preview
        self.historyDraft = historyDraft
    }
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
    static let previewTickInterval: TimeInterval = 3.0
    static let defaultAttemptTimeout: TimeInterval = 15.0
    static let shutdownConsumerWaitTimeout: TimeInterval = 1.0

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
    let currentAudioURL: @Sendable () -> URL?
    let previewTicks: @Sendable () -> AsyncStream<Void>
    let previewSleep: (@Sendable (TimeInterval) async -> Void)?
    let snapshotAudio: @Sendable (URL) async -> URL?
    let currentClearEpoch: @Sendable () async -> UInt64
    /// Synchronous clear-epoch snapshot captured at recording start without a
    /// suspension gap. Production supplies it; nil falls back to the async seam for legacy callers.
    let currentClearEpochSnapshot: (@Sendable () -> UInt64)?
    let previewDraftUpsert: @Sendable (UUID, String, Date, UInt64) async -> HistoryDraftResult
    let previewDraftRemove: @Sendable (UUID) async -> Result<Void, HistoryStoreFailure>
    let finalTranscript: @Sendable (UUID?, String, Date, HistorySessionLiveness) async
        -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>
    let retryJitter: (@Sendable () -> Double)?
    let retrySleep: (@Sendable (TimeInterval) async -> Void)?
    let attemptTimeout: TimeInterval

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
        monotonicTime: (@Sendable () -> TimeInterval)? = nil,
        currentAudioURL: @escaping @Sendable () -> URL? = { nil },
        previewTicks: (@Sendable () -> AsyncStream<Void>)? = nil,
        previewSleep: (@Sendable (TimeInterval) async -> Void)? = nil,
        snapshotAudio: @escaping @Sendable (URL) async -> URL? = { _ in nil },
        currentClearEpoch: @escaping @Sendable () async -> UInt64 = { 0 },
        currentClearEpochSnapshot: (@Sendable () -> UInt64)? = nil,
        previewDraftUpsert: @escaping @Sendable (UUID, String, Date, UInt64) async -> HistoryDraftResult = { _, _, _, _ in
            .failed(.writeFailed)
        },
        previewDraftRemove: @escaping @Sendable (UUID) async -> Result<Void, HistoryStoreFailure> = { _ in .success(()) },
        finalTranscript: (@Sendable (UUID?, String, Date, HistorySessionLiveness) async
            -> Result<TranscriptionHistoryEntry, HistoryStoreFailure>)? = nil,
        retryJitter: (@Sendable () -> Double)? = nil,
        retrySleep: (@Sendable (TimeInterval) async -> Void)? = nil,
        attemptTimeout: TimeInterval = DictationDependencies.defaultAttemptTimeout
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
        self.currentAudioURL = currentAudioURL
        if let previewTicks {
            self.previewTicks = previewTicks
        } else if let previewSleep {
            self.previewTicks = { DictationDependencies.previewTickStream(sleep: previewSleep) }
        } else {
            self.previewTicks = { AsyncStream { $0.finish() } }
        }
        self.previewSleep = previewSleep
        self.snapshotAudio = snapshotAudio
        self.currentClearEpoch = currentClearEpoch
        self.currentClearEpochSnapshot = currentClearEpochSnapshot
        self.previewDraftUpsert = previewDraftUpsert
        self.previewDraftRemove = previewDraftRemove
        self.finalTranscript = finalTranscript ?? { draftID, text, date, _ in
            guard draftID == nil else {
                ErloLogger.log("history_save_rejected reason=default_seam_cannot_replace_draft")
                return .failure(.writeFailed)
            }
            return await recordTranscript(text, date)
        }
        self.retryJitter = retryJitter
        self.retrySleep = retrySleep
        self.attemptTimeout = attemptTimeout
    }

    /// Production tick source: sleep 3.0 s, then yield once. The next sleep only
    /// begins when the consumer asks for the next tick, after its attempt returned.
    static func previewTickStream(
        sleep: @escaping @Sendable (TimeInterval) async -> Void
    ) -> AsyncStream<Void> {
        AsyncStream(unfolding: {
            guard !Task.isCancelled else { return nil }
            await sleep(previewTickInterval)
            return Task.isCancelled ? nil : ()
        })
    }

    /// Whole-buffer byte snapshot of the active recording to a unique temporary URL.
    static func snapshotWholeFile(_ url: URL) -> URL? {
        if url.pathExtension.lowercased() == "pcm" {
            return snapshotPCMFile(url)
        }
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        let destination = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("erlo-preview-\(UUID().uuidString).m4a")
        guard (try? data.write(to: destination, options: .atomic)) != nil else { return nil }
        return destination
    }

    /// Whole-buffer preview snapshot: the raw 16 kHz mono float PCM captured at this tick
    /// is written as a self-contained 16-bit WAV an AVAudioFile reader (and the provider)
    /// can decode. The snapshot is fixed once written; later capture appends do not change it.
    static func snapshotPCMFile(_ url: URL) -> URL? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let floatCount = data.count / MemoryLayout<Float>.size
        guard floatCount > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000,
                                         channels: 1, interleaved: false),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(floatCount)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(floatCount)
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            memcpy(channel, base, floatCount * MemoryLayout<Float>.size)
        }
        let destination = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("erlo-preview-\(UUID().uuidString).wav")
        do {
            let file = try AVAudioFile(forWriting: destination, settings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 16_000,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
            try file.write(from: buffer)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: destination)
            return nil
        }
    }

    static func recordSeam(historyStore: TranscriptionHistoryStore)
        -> @Sendable (String, Date) async -> Result<TranscriptionHistoryEntry, HistoryStoreFailure> {
        { text, date in
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                ErloLogger.log("history_record_rejected reason=empty_text")
                return .failure(.writeFailed)
            }
            return await historyStore.append(text: trimmed, recordedAt: date)
        }
    }

    static func live(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        historyStore: TranscriptionHistoryStore
    ) -> DictationDependencies {
        let recorder = AudioRecorder()
        let sleep: @Sendable (TimeInterval) async -> Void = { seconds in
            try? await Task.sleep(for: .seconds(seconds))
        }
        return DictationDependencies(
            startRecording: {
                recorder.start()
            },
            stopRecording: {
                recorder.stop()
            },
            transcribe: { url in
                ErloLogger.debug("audio_finalized \(AudioRecorder.captureSummary(url))")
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
            },
            currentAudioURL: {
                recorder.currentRecordingURL
            },
            previewSleep: sleep,
            snapshotAudio: { url in
                DictationDependencies.snapshotWholeFile(url)
            },
            currentClearEpoch: {
                await historyStore.currentClearEpoch()
            },
            currentClearEpochSnapshot: {
                historyStore.clearEpochSnapshot
            },
            previewDraftUpsert: { id, text, recordedAt, sessionClearEpoch in
                await historyStore.upsertPreviewDraft(
                    id: id,
                    text: text,
                    recordedAt: recordedAt,
                    sessionClearEpoch: sessionClearEpoch
                )
            },
            previewDraftRemove: { id in
                await historyStore.removePreviewDraft(id: id)
            },
            finalTranscript: { draftID, text, recordedAt, liveness in
                await historyStore.append(
                    text: text,
                    recordedAt: recordedAt,
                    replacingDraftID: draftID,
                    sessionLiveness: liveness
                )
            },
            retryJitter: {
                Double.random(in: 0..<1)
            },
            retrySleep: sleep
        )
    }
}

private enum TimedTranscriptionOutcome: Sendable {
    case completed(Result<String, TranscriptionError>)
    case timedOut
    case cancelled
}

private final class TranscriptionAttemptGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<TimedTranscriptionOutcome, Never>?
    private var finished = false
    private var pending: TimedTranscriptionOutcome?

    func install(_ continuation: CheckedContinuation<TimedTranscriptionOutcome, Never>) {
        lock.lock()
        if let pending {
            lock.unlock()
            continuation.resume(returning: pending)
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func finish(_ outcome: TimedTranscriptionOutcome) {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        let continuation = self.continuation
        self.continuation = nil
        if continuation == nil {
            pending = outcome
        }
        lock.unlock()
        continuation?.resume(returning: outcome)
    }
}

private final class RetryWaitGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var finished = false

    func install(_ continuation: CheckedContinuation<Void, Never>) {
        lock.lock()
        if finished {
            lock.unlock()
            continuation.resume()
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func finish() {
        lock.lock()
        guard !finished else {
            lock.unlock()
            return
        }
        finished = true
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume()
    }
}

/// Session-liveness token for the pending final history write. `shutdown()` revokes it
/// synchronously; the store checks it under its own isolation before mutating, so a
/// retired session cannot replace the last accepted preview draft.
final class HistorySessionLiveness: @unchecked Sendable {
    private let lock = NSLock()
    private var live = true

    var isLive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return live
    }

    func revoke() {
        lock.lock()
        live = false
        lock.unlock()
    }

    func withLock<T>(_ body: (Bool) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(live)
    }
}

private final class FinalAudioCleanup: @unchecked Sendable {
    private let lock = NSLock()
    private let url: URL
    private let remove: @Sendable (URL) -> Void
    private var consumers = 0
    private var isClosed = false
    private var isRemoved = false

    init(url: URL, remove: @escaping @Sendable (URL) -> Void) {
        self.url = url
        self.remove = remove
    }

    func addConsumer() {
        lock.lock()
        consumers += 1
        lock.unlock()
    }

    func consumerFinished() {
        lock.lock()
        consumers -= 1
        let shouldRemove = readyToRemove()
        lock.unlock()
        if shouldRemove { remove(url) }
    }

    func close() {
        lock.lock()
        isClosed = true
        let shouldRemove = readyToRemove()
        lock.unlock()
        if shouldRemove { remove(url) }
    }

    private func readyToRemove() -> Bool {
        guard isClosed, consumers <= 0, !isRemoved else { return false }
        isRemoved = true
        return true
    }
}

actor DictationController {
    private let dependencies: DictationDependencies
    private let onStatus: @Sendable (String) -> Void
    private let onUpdate: (@Sendable (DictationUpdate) -> Void)?
    private let providerLabel: String
    private let engineLabel: String
    private let liveTranscriptionEnabled: Bool
    nonisolated let controllerGeneration: UUID

    private var state = DictationState()
    private var sessionID: UUID?
    private var sequence: UInt64 = 0
    private var recordingStartClock: TimeInterval?
    private var elapsedSeconds: TimeInterval = 0
    private var sampler: Task<Void, Never>?
    private var isRetired = false
    private var meterUnavailable = false
    private var previewTask: Task<Void, Never>?
    private var currentPreview: LiveTranscriptPreview?
    private var previewRevision: UInt64 = 0
    private var previewDraftID: UUID?
    private var previewDraftRecordedAt: Date?
    private var previewAttemptToken: UUID?
    private var sessionClearEpoch: UInt64 = 0
    private var previewHistorySuppressed = false
    /// Final entries saved by this controller, across sessions. A late preview write
    /// or removal must never overwrite, delete or duplicate one of these.
    private var finalizedEntries: [UUID: TranscriptionHistoryEntry] = [:]
    private var currentAttemptGate: TranscriptionAttemptGate?
    private var retryWaitGate: RetryWaitGate?
    private let historySession = HistorySessionLiveness()
    private var previewAcceptanceTasks: [UUID: Task<Void, Never>] = [:]
    private var currentAttemptTask: Task<Void, Never>?
    private var currentAttemptID: UUID?
    private var inFlightAttempts: [UUID: Task<Void, Never>] = [:]
    private var orphanedAttemptIDs: Set<UUID> = []
    private var isCancelling = false
    private var traceID: String { sessionID?.uuidString ?? "none" }

    init(
        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,
        historyStore: TranscriptionHistoryStore,
        providerLabel: String = "",
        controllerGeneration: UUID = UUID(),
        engineLabel: String? = nil,
        liveTranscriptionEnabled: Bool = true,
        onUpdate: (@Sendable (DictationUpdate) -> Void)? = nil,
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        dependencies = .live(transcribe: transcribe, historyStore: historyStore)
        self.providerLabel = providerLabel
        self.controllerGeneration = controllerGeneration
        self.engineLabel = engineLabel ?? providerLabel
        self.liveTranscriptionEnabled = liveTranscriptionEnabled
        self.onUpdate = onUpdate
        self.onStatus = onStatus
    }

    init(
        dependencies: DictationDependencies,
        providerLabel: String = "",
        controllerGeneration: UUID = UUID(),
        engineLabel: String? = nil,
        liveTranscriptionEnabled: Bool = true,
        onUpdate: (@Sendable (DictationUpdate) -> Void)? = nil,
        onStatus: @escaping @Sendable (String) -> Void
    ) {
        self.dependencies = dependencies
        self.providerLabel = providerLabel
        self.controllerGeneration = controllerGeneration
        self.engineLabel = engineLabel ?? providerLabel
        self.liveTranscriptionEnabled = liveTranscriptionEnabled
        self.onUpdate = onUpdate
        self.onStatus = onStatus
    }

    func isBusy() -> Bool {
        state.phase != .idle
    }

    func handleKeyDown() async {
        guard !isRetired, !Task.isCancelled, !isCancelling else { return }
        switch DictationBehavior.keyDownDecision(for: state.phase) {
        case .busy:
            onStatus("Status: busy - waiting for previous transcription")
        case .startRecording:
            let session = UUID()
            sessionID = session
            elapsedSeconds = 0
            meterUnavailable = false
            resetPreviewState()
            guard dependencies.startRecording() else {
                ErloLogger.debug("recording_start session=\(session.uuidString) success=false")
                onStatus("Status: failed to start microphone recording")
                publish(outcome: .failedToStart)
                return
            }
            state.phase = .recording
            recordingStartClock = currentTime()
            ErloLogger.debug("recording_start session=\(session.uuidString) success=true")
            onStatus("Status: recording... (right option is active)")
            if let snapshotEpoch = dependencies.currentClearEpochSnapshot?() {
                // Capture the epoch synchronously at recording start: no suspension
                // gap in which a Clear could slip between start and capture.
                sessionClearEpoch = snapshotEpoch
                publish()
                startSampler()
                startPreviewLoop(sessionID: session)
            } else {
                publish()
                startSampler()
                let clearEpoch = await dependencies.currentClearEpoch()
                guard !isRetired, state.phase == .recording, sessionID == session else { return }
                sessionClearEpoch = clearEpoch
                startPreviewLoop(sessionID: session)
            }
        }
    }

    func handleKeyUp() async {
        guard !isRetired, !Task.isCancelled, !isCancelling else { return }
        guard state.phase == .recording else {
            if state.phase == .idle {
                onStatus("Status: hold right option to record")
            }
            return
        }

        let session = sessionID
        invalidatePreviewForRelease()
        cancelSampler()
        updateElapsed()
        let audioURL = dependencies.stopRecording()
        recordingStartClock = nil
        let byteCount = dependencies.byteCount(audioURL)
        ErloLogger.debug("recording_stop session=\(traceID) reason=release seconds=\(elapsedSeconds) bytes=\(byteCount)")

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
            if let audioURL { dependencies.removeFile(audioURL) }
            var draftChange: HistoryDraftChange?
            if let session { draftChange = await discardPreviewDraft(session: session) }
            guard !isRetired, !Task.isCancelled, sessionID == session else { return }
            state.phase = .idle
            onStatus("Status: hold key slightly longer")
            publish(outcome: .shortHold, historyDraft: draftChange)
        case .missingAudio:
            if let audioURL { dependencies.removeFile(audioURL) }
            var draftChange: HistoryDraftChange?
            if let session { draftChange = await discardPreviewDraft(session: session) }
            guard !isRetired, !Task.isCancelled, sessionID == session else { return }
            state.phase = .idle
            onStatus("Status: captured audio missing")
            publish(outcome: .missingAudio, historyDraft: draftChange)
        case let .transcribe(audioURL, byteCount):
            await transcribeFinal(audioURL: audioURL, byteCount: byteCount, session: session)
        }
    }

    private func transcribeFinal(audioURL: URL, byteCount: Int, session: UUID?) async {
        ErloLogger.log("recording_file bytes=\(byteCount)")
        state.phase = .transcribing
        onStatus("Status: transcribing... (captured \(byteCount) bytes)")
        publish()

        let transcribingSession = session
        let started = ProcessInfo.processInfo.systemUptime
        let cleanup = FinalAudioCleanup(url: audioURL, remove: dependencies.removeFile)
        defer { cleanup.close() }

        var attempt = 0
        var finalResult: Result<String, TranscriptionError>?
        var finalTimedOut = false
        while attempt < 2 {
            attempt += 1
            cleanup.addConsumer()
            let attemptOutcome = await timedTranscription(of: audioURL, timeout: dependencies.attemptTimeout) {
                cleanup.consumerFinished()
            }
            ErloLogger.debug("transcription_end session=\(traceID) attempt=\(attempt) seconds=\(ProcessInfo.processInfo.systemUptime - started) outcome=\(Self.logValue(attemptOutcome))")
            guard !isRetired, !Task.isCancelled, sessionID == transcribingSession else { return }
            var transient = false
            switch attemptOutcome {
            case .cancelled:
                return
            case .timedOut:
                finalTimedOut = true
                finalResult = nil
                transient = true
            case let .completed(result):
                finalTimedOut = false
                finalResult = result
                if case let .failure(error) = result {
                    transient = TranscriptionError.isTransient(error)
                }
            }
            if attempt == 1, transient, let retryJitter = dependencies.retryJitter,
               dependencies.retrySleep != nil {
                let fraction = min(1, max(0, retryJitter()))
                let delay = 0.8 + 0.4 * fraction
                await waitForRetryGap(delay)
                guard !isRetired, !Task.isCancelled, sessionID == transcribingSession else { return }
                continue
            }
            break
        }

        guard !isRetired, !Task.isCancelled, sessionID == transcribingSession else { return }
        cleanup.close()

        let outcome: DictationOutcome
        if finalTimedOut {
            let prefix = providerLabel.isEmpty ? "" : "\(providerLabel) "
            onStatus("Status: \(prefix)transcription failed - timed out")
            outcome = .transcriptionFailed("timed out")
        } else if let finalResult {
            switch finalResult {
            case let .success(transcript):
                let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    onStatus("Status: no transcription returned")
                    outcome = .emptyTranscript
                } else {
                    let history = await recordFinalHistory(text, session: transcribingSession)
                    guard let history, !isRetired, !Task.isCancelled,
                          sessionID == transcribingSession else { return }
                    let insertion = dependencies.outputText(text)
                    outcome = .output(insertion: insertion, history: history)
                    onStatus("Status: \(DictationStatusText.output(insertion: insertion, history: history))")
                }
            case let .failure(error):
                let prefix = providerLabel.isEmpty ? "" : "\(providerLabel) "
                onStatus("Status: \(prefix)transcription failed - \(error.shortReason)")
                outcome = .transcriptionFailed(error.shortReason)
            }
        } else {
            let prefix = providerLabel.isEmpty ? "" : "\(providerLabel) "
            onStatus("Status: \(prefix)transcription failed - timed out")
            outcome = .transcriptionFailed("timed out")
        }

        state.phase = .idle
        onStatus("Status: ready - hold right option")
        publish(outcome: outcome)
    }

    func cancelRecording() async {
        guard state.phase == .recording, !isCancelling else { return }
        isCancelling = true
        let session = sessionID
        invalidatePreviewForRelease()
        cancelSampler()
        updateElapsed()
        ErloLogger.debug("recording_stop session=\(traceID) reason=cancel seconds=\(elapsedSeconds)")
        if let audioURL = dependencies.stopRecording() {
            dependencies.removeFile(audioURL)
        }
        recordingStartClock = nil
        await finishPreviewAcceptance()
        guard !isRetired, sessionID == session else { return }
        var draftChange: HistoryDraftChange?
        if let session { draftChange = await discardPreviewDraft(session: session) }
        isCancelling = false
        guard !isRetired, sessionID == session else { return }
        state.phase = .idle
        onStatus("Status: ready - hold right option")
        publish(outcome: .cancelled, historyDraft: draftChange)
    }

    func shutdown() async {
        guard !isRetired else { return }
        let wasBusy = state.phase != .idle
        let phaseAtShutdown = state.phase
        let session = sessionID
        isRetired = true
        historySession.revoke()
        cancelSampler()
        var draftChange: HistoryDraftChange?
        switch phaseAtShutdown {
        case .recording:
            invalidatePreviewForRelease()
            updateElapsed()
            ErloLogger.debug("recording_stop session=\(traceID) reason=shutdown seconds=\(elapsedSeconds)")
            if let audioURL = dependencies.stopRecording() {
                dependencies.removeFile(audioURL)
            }
            await finishPreviewAcceptance()
            if let session, previewDraftID != nil {
                draftChange = await discardPreviewDraft(session: session)
            }
        case .transcribing:
            previewAttemptToken = nil
            previewTask?.cancel()
            previewTask = nil
            retryWaitGate?.finish()
            cancelCurrentAttempt()
            await finishPreviewAcceptance()
        case .idle:
            break
        }
        await waitForOrphanedAttempts()
        recordingStartClock = nil
        state.phase = .idle
        if wasBusy {
            publish(outcome: .cancelled, historyDraft: draftChange)
        }
    }

    private func resetPreviewState() {
        previewTask?.cancel()
        previewTask = nil
        cancelCurrentAttempt()
        retryWaitGate?.finish()
        retryWaitGate = nil
        currentPreview = nil
        previewRevision = 0
        previewDraftID = nil
        previewDraftRecordedAt = nil
        previewAttemptToken = nil
        sessionClearEpoch = 0
        previewHistorySuppressed = false
    }

    private func invalidatePreviewForRelease() {
        previewAttemptToken = nil
        previewTask?.cancel()
        previewTask = nil
        cancelCurrentAttempt()
    }

    private func cancelCurrentAttempt() {
        guard let gate = currentAttemptGate else { return }
        gate.finish(.cancelled)
        if let task = currentAttemptTask, let id = currentAttemptID {
            orphanedAttemptIDs.insert(id)
            task.cancel()
        }
        currentAttemptGate = nil
        currentAttemptTask = nil
        currentAttemptID = nil
    }

    private func startPreviewLoop(sessionID: UUID) {
        guard liveTranscriptionEnabled else { return }
        previewTask?.cancel()
        let ticks = dependencies.previewTicks()
        previewTask = Task { [weak self] in
            var iterator = ticks.makeAsyncIterator()
            while true {
                guard !Task.isCancelled else { return }
                guard await iterator.next() != nil else { return }
                guard let self else { return }
                await self.previewTick(sessionID: sessionID)
            }
        }
    }

    private func previewTick(sessionID: UUID) async {
        guard !isRetired, !Task.isCancelled, state.phase == .recording, self.sessionID == sessionID else { return }
        guard let audioURL = dependencies.currentAudioURL() else {
            ErloLogger.debug("preview_skip session=\(sessionID.uuidString) reason=no_active_url")
            return
        }
        let token = UUID()
        previewAttemptToken = token
        guard let snapshotURL = await dependencies.snapshotAudio(audioURL) else {
            guard isValidPreviewToken(token, sessionID: sessionID) else { return }
            ErloLogger.debug("preview_skip session=\(sessionID.uuidString) reason=snapshot_unavailable")
            return
        }
        guard isValidPreviewToken(token, sessionID: sessionID) else {
            dependencies.removeFile(snapshotURL)
            return
        }
        let removeFile = dependencies.removeFile
        let outcome = await timedTranscription(of: snapshotURL, timeout: dependencies.attemptTimeout) {
            removeFile(snapshotURL)
        }
        guard isValidPreviewToken(token, sessionID: sessionID) else { return }
        switch outcome {
        case .cancelled:
            return
        case .timedOut:
            ErloLogger.debug("preview_ignored session=\(sessionID.uuidString) reason=timed_out")
            return
        case let .completed(result):
            switch result {
            case let .failure(error):
                ErloLogger.debug("preview_ignored session=\(sessionID.uuidString) reason=\(Self.errorLogValue(error))")
            case let .success(raw):
                let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else {
                    ErloLogger.debug("preview_ignored session=\(sessionID.uuidString) reason=empty_text")
                    return
                }
                let acceptanceID = UUID()
                let acceptance = Task {
                    await self.acceptPreview(text, token: token, sessionID: sessionID)
                }
                previewAcceptanceTasks[acceptanceID] = acceptance
                await acceptance.value
                previewAcceptanceTasks[acceptanceID] = nil
            }
        }
    }

    private func isValidPreviewToken(_ token: UUID, sessionID: UUID) -> Bool {
        !isRetired && !Task.isCancelled && state.phase == .recording
            && self.sessionID == sessionID && previewAttemptToken == token
    }

    private struct PreviewCompensation {
        let draftID: UUID
        let priorPreview: LiveTranscriptPreview?
        let priorRecordedAt: Date?
        let clearEpoch: UInt64
    }

    private func acceptPreview(_ text: String, token: UUID, sessionID: UUID) async {
        let revision = previewRevision + 1
        let recordedAt = previewDraftRecordedAt ?? dependencies.now()
        let draftID = previewDraftID ?? UUID()
        // Snapshot the attempt's own session state before any await. Compensation must
        // use this attempt's prior draft/epoch, never live state that a new session or
        // a completed final may already have replaced.
        let compensation = PreviewCompensation(
            draftID: draftID,
            priorPreview: currentPreview,
            priorRecordedAt: previewDraftRecordedAt,
            clearEpoch: sessionClearEpoch
        )
        var draftChange: HistoryDraftChange?
        if !previewHistorySuppressed {
            let result = await dependencies.previewDraftUpsert(draftID, text, recordedAt, sessionClearEpoch)
            guard isValidPreviewToken(token, sessionID: sessionID) else {
                await compensateStalePreviewUpsert(result, context: compensation)
                return
            }
            switch result {
            case let .saved(entry):
                // A Clear that completed while this write was in flight wins: the
                // store already removed/retired the id, so only the HUD preview advances.
                let epochAfterUpsert = await dependencies.currentClearEpoch()
                guard isValidPreviewToken(token, sessionID: sessionID) else {
                    await compensateStalePreviewUpsert(result, context: compensation)
                    return
                }
                if epochAfterUpsert == sessionClearEpoch {
                    draftChange = .upserted(entry)
                } else {
                    previewHistorySuppressed = true
                }
            case .retired:
                previewHistorySuppressed = true
            case let .failed(failure):
                ErloLogger.log("preview_draft_failed session=\(sessionID.uuidString) draft=\(draftID.uuidString) failure=\(failure)")
            }
        }
        previewDraftID = draftID
        previewDraftRecordedAt = recordedAt
        previewRevision = revision
        currentPreview = LiveTranscriptPreview(text: text, revision: revision)
        ErloLogger.debug("preview_accepted session=\(sessionID.uuidString) revision=\(revision) chars=\(text.count) draft=\(draftID.uuidString)")
        publish(historyDraft: draftChange)
    }

    private func compensateStalePreviewUpsert(
        _ result: HistoryDraftResult,
        context: PreviewCompensation
    ) async {
        guard case .saved = result else { return }
        let draftID = context.draftID
        // A final entry (from this session or an earlier one) is never a preview draft.
        guard finalizedEntries[draftID] == nil else { return }
        if let prior = context.priorPreview, let priorRecordedAt = context.priorRecordedAt {
            // Restore only this attempt's own previous accepted preview. The store refuses
            // preview writes once an id is finalized, so a final committed while this await
            // is in flight always wins.
            _ = await dependencies.previewDraftUpsert(
                draftID, prior.text, priorRecordedAt, context.clearEpoch
            )
        } else {
            // This attempt was the first preview; remove only its own unfinalized draft.
            _ = await dependencies.previewDraftRemove(draftID)
        }
    }

    private func discardPreviewDraft(session: UUID) async -> HistoryDraftChange? {
        guard let id = previewDraftID else { return nil }
        let result = await dependencies.previewDraftRemove(id)
        if case let .failure(failure) = result {
            ErloLogger.log("preview_draft_remove_failed session=\(session.uuidString) draft=\(id.uuidString) failure=\(failure)")
            guard self.sessionID == session else { return nil }
            return nil
        }
        guard self.sessionID == session else { return nil }
        previewDraftID = nil
        previewDraftRecordedAt = nil
        return .removed(id)
    }

    private func timedTranscription(
        of url: URL,
        timeout: TimeInterval,
        afterConsumerReturns: @escaping @Sendable () async -> Void
    ) async -> TimedTranscriptionOutcome {
        let gate = TranscriptionAttemptGate()
        currentAttemptGate = gate
        let transcribe = dependencies.transcribe
        let attemptID = UUID()
        let attempt = Task {
            let result = await transcribe(url)
            await afterConsumerReturns()
            gate.finish(.completed(result))
            self.removeAttempt(attemptID)
        }
        inFlightAttempts[attemptID] = attempt
        currentAttemptTask = attempt
        currentAttemptID = attemptID
        let timeoutTask = Task {
            do {
                try await Task.sleep(for: .seconds(timeout))
            } catch {
                return
            }
            gate.finish(.timedOut)
        }
        let outcome = await withCheckedContinuation { (continuation: CheckedContinuation<TimedTranscriptionOutcome, Never>) in
            gate.install(continuation)
        }
        timeoutTask.cancel()
        switch outcome {
        case .timedOut, .cancelled:
            if inFlightAttempts[attemptID] != nil {
                orphanedAttemptIDs.insert(attemptID)
            }
            attempt.cancel()
        case .completed:
            break
        }
        if currentAttemptGate === gate {
            currentAttemptGate = nil
        }
        if currentAttemptTask == attempt {
            currentAttemptTask = nil
            currentAttemptID = nil
        }
        return outcome
    }

    private func removeAttempt(_ id: UUID) {
        inFlightAttempts[id] = nil
        orphanedAttemptIDs.remove(id)
    }

    private func waitForOrphanedAttempts() async {
        let deadline = Date().addingTimeInterval(DictationDependencies.shutdownConsumerWaitTimeout)
        while let id = orphanedAttemptIDs.first {
            while inFlightAttempts[id] != nil, Date() < deadline {
                try? await Task.sleep(for: .milliseconds(5))
            }
            if inFlightAttempts[id] != nil {
                ErloLogger.log("shutdown_consumer_wait_timeout id=\(id.uuidString)")
            }
            orphanedAttemptIDs.remove(id)
        }
    }

    private func finishPreviewAcceptance() async {
        while !previewAcceptanceTasks.isEmpty {
            let acceptances = Array(previewAcceptanceTasks.values)
            previewAcceptanceTasks = [:]
            for acceptance in acceptances {
                await acceptance.value
            }
        }
    }

    private func waitForRetryGap(_ delay: TimeInterval) async {
        guard let sleep = dependencies.retrySleep else { return }
        let gate = RetryWaitGate()
        retryWaitGate = gate
        let sleepTask = Task {
            await sleep(delay)
            gate.finish()
        }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                gate.install(continuation)
            }
        } onCancel: {
            gate.finish()
        }
        sleepTask.cancel()
        if retryWaitGate === gate {
            retryWaitGate = nil
        }
    }

    private static func logValue(_ outcome: TimedTranscriptionOutcome) -> String {
        switch outcome {
        case let .completed(result):
            switch result {
            case let .success(text):
                return "success chars=\(text.count)"
            case let .failure(error):
                return "failure=\(errorLogValue(error))"
            }
        case .timedOut:
            return "timed_out"
        case .cancelled:
            return "cancelled"
        }
    }

    private static func errorLogValue(_ error: TranscriptionError) -> String {
        switch error {
        case .audioUnreadable:
            return "audio_unreadable"
        case .transportUnavailable:
            return "transport_unavailable"
        case let .api(statusCode, _):
            return "api_\(statusCode)"
        case .malformedResponse:
            return "malformed_response"
        }
    }

    private func recordFinalHistory(_ text: String, session: UUID?) async -> HistoryRecordOutcome? {
        let result = await dependencies.finalTranscript(previewDraftID, text, dependencies.now(), historySession)
        guard !isRetired, !Task.isCancelled, sessionID == session else { return nil }
        switch result {
        case let .success(entry):
            finalizedEntries[entry.id] = entry
            return .saved(entry)
        case let .failure(failure):
            return .failed(failure)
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
        let power = dependencies.averagePower()
        if meterUnavailable != (power == nil) {
            meterUnavailable = power == nil
            ErloLogger.debug("recording_meter session=\(traceID) unavailable=\(meterUnavailable)")
        }
        publish(level: RecordingMeter.normalize(decibels: power))
    }

    private func publish(level: Float? = nil, outcome: DictationOutcome? = nil, historyDraft: HistoryDraftChange? = nil) {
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
            outcome: outcome,
            preview: state.phase == .idle ? nil : currentPreview,
            historyDraft: historyDraft
        ))
    }
}

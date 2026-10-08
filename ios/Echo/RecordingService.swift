import AVFoundation
import Observation
import UIKit

/// Flow F: Back Tap opens the app and recording starts automatically, the user
/// talks, taps Done, and the transcript lands in the shared container for the
/// keyboard to insert.
///
/// Why capture starts here and not elsewhere (see devlogs): a keyboard
/// extension has no microphone at all, and a background-launched app is refused
/// audio-session activation. A foreground app is the only place capture can
/// begin.
@MainActor
@Observable
final class RecordingService {
    static let shared = RecordingService()
    static let groupID = "group.com.rohanawhad.echo"
    static let transcriptFileName = "transcript.txt"
    static let stopRequestFileName = "stop-request.txt"
    static let maxSeconds: Double = 120

    var isRecording = false
    var elapsed: Double = 0
    var peak: Float = -160
    var status = "idle"
    var transcript = ""
    var pendingAutoStart = false

    private var recorder: AVAudioRecorder?
    private var audioURL: URL?
    private var meterTask: Task<Void, Never>?

    static func containerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }

    static func transcriptURL() -> URL? {
        containerURL()?.appendingPathComponent(transcriptFileName)
    }

    static func stopRequestURL() -> URL? {
        containerURL()?.appendingPathComponent(stopRequestFileName)
    }

    /// The keyboard cannot record, but it can open us — `echo://record` — so the
    /// mic key there becomes the trigger instead of a Back Tap shortcut.
    func handle(_ url: URL) {
        guard url.scheme == "echo", url.host == "record" else { return }
        requestAutoStart()
    }

    /// The keyboard drops a stop request into the shared container; we poll for
    /// it while recording. Stopping needs no microphone, so the sandbox allows
    /// the keyboard to ask for it.
    private func consumeStopRequest() -> Bool {
        guard let url = Self.stopRequestURL(),
              FileManager.default.fileExists(atPath: url.path)
        else {
            return false
        }
        try? FileManager.default.removeItem(at: url)
        return true
    }

    /// Called by the intent before the app is on screen; the view starts the
    /// recording once the scene is actually active, so the session activates in
    /// the foreground.
    func requestAutoStart() {
        guard !isRecording else { return }
        pendingAutoStart = true
    }

    func refreshTranscript() {
        guard let url = Self.transcriptURL(),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else {
            transcript = ""
            return
        }
        transcript = text
    }

    func start() {
        guard !isRecording else { return }

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
        } catch {
            status = "session failed: \(error.localizedDescription)"
            return
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("echo-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]

        guard let recorder = try? AVAudioRecorder(url: url, settings: settings) else {
            status = "recorder init failed"
            return
        }

        recorder.isMeteringEnabled = true
        guard recorder.record() else {
            status = "record() returned false"
            return
        }

        self.recorder = recorder
        audioURL = url
        isRecording = true
        elapsed = 0
        peak = -160
        status = "recording"

        if let stale = Self.stopRequestURL() {
            try? FileManager.default.removeItem(at: stale)
        }

        meterTask = Task { @MainActor in
            while !Task.isCancelled, self.isRecording {
                try? await Task.sleep(for: .milliseconds(150))
                guard let active = self.recorder, active.isRecording else { continue }
                active.updateMeters()
                self.peak = max(self.peak, active.averagePower(forChannel: 0))
                self.elapsed = active.currentTime

                if self.consumeStopRequest() || self.elapsed >= Self.maxSeconds {
                    await self.stopAndTranscribe()
                    return
                }
            }
        }
    }

    func stopAndTranscribe() async {
        guard isRecording else { return }

        meterTask?.cancel()
        meterTask = nil

        let captured = recorder?.currentTime ?? 0
        recorder?.stop()
        recorder = nil
        isRecording = false
        elapsed = captured
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        guard let url = audioURL, captured > 0.3 else {
            status = "too short (\(String(format: "%.1f", captured))s)"
            return
        }

        status = "transcribing \(String(format: "%.1f", captured))s…"

        switch await TranscriptionClient.transcribe(audioURL: url) {
        case .success(let text):
            transcript = text
            status = "done"
            if let out = Self.transcriptURL() {
                try? text.write(to: out, atomically: true, encoding: .utf8)
            }
        case .failure(let failure):
            status = "failed: \(failure.message)"
        }
    }
}

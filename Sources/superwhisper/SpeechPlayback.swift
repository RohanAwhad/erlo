import AVFoundation
import Foundation

/// Thin `AVAudioPlayer` wrapper for the Speak-with-Echo playback panel. Plays a
/// local WAV file (needed for ±10s seeking and replay), exposing only the
/// operations the four controls require. The ±10s seek math is factored into the
/// pure `clampedTime` helper so it can be unit-tested without an audio device.
@MainActor
final class SpeechPlayer: NSObject, AVAudioPlayerDelegate {
    private var player: AVAudioPlayer?

    /// Fires on play/pause/seek/stop and on natural end so the panel can refresh
    /// its play/pause button title.
    var onStateChange: (() -> Void)?

    var isPlaying: Bool { player?.isPlaying ?? false }
    var currentTime: TimeInterval { player?.currentTime ?? 0 }
    var duration: TimeInterval { player?.duration ?? 0 }
    var hasAudio: Bool { player != nil }

    @discardableResult
    func load(url: URL) -> Bool {
        guard let loaded = try? AVAudioPlayer(contentsOf: url) else {
            EchoLogger.log("speak_playback_failed stage=load file=\(url.lastPathComponent)")
            return false
        }
        loaded.delegate = self
        loaded.prepareToPlay()
        player = loaded
        return true
    }

    func play() {
        player?.play()
        onStateChange?()
    }

    func pause() {
        player?.pause()
        onStateChange?()
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    /// Seeks by `seconds` (negative to go back), clamped to the track bounds.
    func skip(_ seconds: TimeInterval) {
        guard let player else {
            return
        }
        player.currentTime = Self.clampedTime(current: player.currentTime, delta: seconds, duration: player.duration)
        onStateChange?()
    }

    func stop() {
        player?.stop()
        player = nil
        onStateChange?()
    }

    /// Clamps `current + delta` into `[0, duration]`.
    static func clampedTime(current: TimeInterval, delta: TimeInterval, duration: TimeInterval) -> TimeInterval {
        let target = current + delta
        if target < 0 {
            return 0
        }
        if target > duration {
            return duration
        }
        return target
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.onStateChange?()
        }
    }
}

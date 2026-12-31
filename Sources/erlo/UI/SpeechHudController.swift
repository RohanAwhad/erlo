import AppKit
import MediaPlayer

/// A non-activating floating panel that plays a Speak-with-Erlo summary and
/// shows exactly four controls — back 10s, play/pause, forward 10s, close
/// (DEC-026) — plus a transient status line (audio only, no summary text —
/// DEC-027). It never steals focus from the app the user is reading in
/// (RES-007), and the same four actions are mirrored onto the system media keys
/// via `MPRemoteCommandCenter`. Closing stops playback but leaves the generated
/// WAV on disk for the session (ASM-005).
@MainActor
final class SpeechHudController: NSObject {
    enum Control: String {
        case back10
        case playPause
        case forward10
        case close
    }

    struct ControlSpec {
        let id: Control
        let title: String
    }

    /// The four controls, in display order. Exposed for a structural test (W6).
    static let controls: [ControlSpec] = [
        ControlSpec(id: .back10, title: "⏪ 10s"),
        ControlSpec(id: .playPause, title: "⏯"),
        ControlSpec(id: .forward10, title: "10s ⏩"),
        ControlSpec(id: .close, title: "✕"),
    ]

    static let skipInterval: TimeInterval = 10

    private let player = SpeechPlayer()
    private var panel: SpeechHudPanel?
    private var statusLabel: NSTextField?
    private var playPauseButton: NSButton?
    private var currentAudioURL: URL?
    private var remoteCommandsWired = false

    override init() {
        super.init()
        player.onStateChange = { [weak self] in
            self?.refreshControls()
        }
    }

    /// Shows the panel with a transient status message (e.g. "Summarizing…",
    /// errors) without starting playback and without stealing focus.
    func showStatus(_ text: String) {
        ensurePanel()
        statusLabel?.stringValue = text
        orderFront()
    }

    /// Loads and plays the summary audio, keeping the file for the session.
    func present(audioURL: URL) {
        ensurePanel()
        currentAudioURL = audioURL

        guard player.load(url: audioURL) else {
            statusLabel?.stringValue = "Could not play speech audio"
            orderFront()
            return
        }

        wireRemoteCommandsIfNeeded()
        statusLabel?.stringValue = "Speaking"
        orderFront()
        player.play()
        updateNowPlaying()
        refreshControls()
    }

    // MARK: control actions

    @objc private func playPausePressed() {
        player.togglePlayPause()
        updateNowPlaying()
    }

    @objc private func back10Pressed() {
        player.skip(-Self.skipInterval)
        updateNowPlaying()
    }

    @objc private func forward10Pressed() {
        player.skip(Self.skipInterval)
        updateNowPlaying()
    }

    @objc private func closePressed() {
        close()
    }

    /// Stops playback and hides the panel; the generated audio file is left on
    /// disk for the session (ASM-005), so the OS temp cleanup owns it.
    func close() {
        player.stop()
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        panel?.orderOut(nil)
    }

    // MARK: panel

    private func ensurePanel() {
        guard panel == nil else {
            return
        }

        let panel = SpeechHudPanel(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 104),
            styleMask: [.titled, .closable, .nonactivatingPanel, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = "Speak with Erlo"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.onCancel = { [weak self] in
            self?.close()
        }

        let status = NSTextField(labelWithString: "Preparing…")
        status.textColor = .secondaryLabelColor
        status.maximumNumberOfLines = 2
        status.lineBreakMode = .byWordWrapping
        statusLabel = status

        let playPause = makeButton(for: .playPause, action: #selector(playPausePressed))
        playPauseButton = playPause
        let buttonRow = NSStackView(views: [
            makeButton(for: .back10, action: #selector(back10Pressed)),
            playPause,
            makeButton(for: .forward10, action: #selector(forward10Pressed)),
            makeButton(for: .close, action: #selector(closePressed)),
        ])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 10
        buttonRow.distribution = .fillEqually

        let stack = NSStackView(views: [status, buttonRow])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        if let contentView = panel.contentView {
            contentView.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
                stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
                stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),
                stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
            ])
        }

        positionTopTrailing(panel)
        self.panel = panel
    }

    private func makeButton(for control: Control, action: Selector) -> NSButton {
        let spec = Self.controls.first { $0.id == control }
        let button = NSButton(title: spec?.title ?? "", target: self, action: action)
        button.bezelStyle = .rounded
        return button
    }

    private func orderFront() {
        // Show without activating Erlo, so the app the user was reading stays
        // frontmost (RES-007).
        panel?.orderFrontRegardless()
    }

    private func positionTopTrailing(_ panel: NSPanel) {
        guard let screen = NSScreen.main else {
            panel.center()
            return
        }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let origin = NSPoint(
            x: visible.maxX - size.width - 24,
            y: visible.maxY - size.height - 24
        )
        panel.setFrameOrigin(origin)
    }

    private func refreshControls() {
        playPauseButton?.title = player.isPlaying ? "⏸" : "▶︎"
    }

    // MARK: system media keys (RES-007)

    private func wireRemoteCommandsIfNeeded() {
        guard !remoteCommandsWired else {
            return
        }
        remoteCommandsWired = true

        let center = MPRemoteCommandCenter.shared()
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.togglePlayPause() }
            return .success
        }
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.pause() }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [NSNumber(value: Self.skipInterval)]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.skip(Self.skipInterval) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [NSNumber(value: Self.skipInterval)]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.player.skip(-Self.skipInterval) }
            return .success
        }
    }

    private func updateNowPlaying() {
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = "Speak with Erlo"
        info[MPMediaItemPropertyArtist] = "Erlo"
        info[MPMediaItemPropertyPlaybackDuration] = player.duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = player.currentTime
        info[MPNowPlayingInfoPropertyPlaybackRate] = player.isPlaying ? 1.0 : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = player.isPlaying ? .playing : .paused
    }
}

/// Floating panel that can become key (so Esc routes here) and reports Esc as a
/// close request.
final class SpeechHudPanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool {
        true
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

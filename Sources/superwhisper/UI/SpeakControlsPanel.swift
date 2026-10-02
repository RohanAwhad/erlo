import AppKit
import AVFoundation

/// The controls panel's AppKit configuration, extracted from the view so it is
/// assertable without a window server. A `.normal`-level, activating panel would pass
/// every other check while breaking "the controls stay visible while the audio plays,
/// and a click lands without activating Echo".
struct SpeakPanelConfiguration: Equatable, Sendable {
    let styleMask: NSWindow.StyleMask
    let level: NSWindow.Level
    let isFloatingPanel: Bool
    let hidesOnDeactivate: Bool
    let becomesKeyOnlyIfNeeded: Bool
    let collectionBehavior: NSWindow.CollectionBehavior

    static let controlsPanel = SpeakPanelConfiguration(
        styleMask: [.nonactivatingPanel, .titled],   // no `.closable`: the four buttons are the controls
        level: .floating,
        isFloatingPanel: true,
        hidesOnDeactivate: false,
        becomesKeyOnlyIfNeeded: true,
        collectionBehavior: [.canJoinAllSpaces, .fullScreenAuxiliary]
    )
}

/// The panel the four controls live on. `canBecomeKey` is true so the buttons take
/// clicks without Echo becoming frontmost.
final class SpeakControlsPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    init() {
        let configuration = SpeakPanelConfiguration.controlsPanel
        super.init(
            contentRect: .zero,
            styleMask: configuration.styleMask,
            backing: .buffered,
            defer: false
        )
        level = configuration.level
        isFloatingPanel = configuration.isFloatingPanel
        hidesOnDeactivate = configuration.hidesOnDeactivate
        becomesKeyOnlyIfNeeded = configuration.becomesKeyOnlyIfNeeded
        collectionBehavior = configuration.collectionBehavior
    }
}

/// Owns the panel and the one `AVAudioPlayer` of a playback: builds the player, shows
/// the panel, routes the four controls into `SpeakPlaybackController`, and reports the
/// end of the run through `onPlaybackEnded`.
@MainActor
final class SpeakAudioPresenter: NSObject, @MainActor AVAudioPlayerDelegate {
    private var player: AVAudioPlayer?
    private var panel: SpeakControlsPanel?
    private var controller: SpeakPlaybackController?
    private var pauseResumeButton: NSButton?

    private(set) var isPlaying = false

    /// Set by the coordinator at accept time; the presenter calls it exactly once per
    /// playback, after teardown, so the coordinator can clear its busy flag at the real
    /// end of the run.
    var onPlaybackEnded: (() -> Void)?

    /// Callback-style control routing, matching `EchoWindowController`'s convention.
    /// `play(_:)` installs the defaults, which drive the controller of the playback on
    /// screen; a test seam may replace them.
    var onPauseResume: (() -> Void)?
    var onBack10: (() -> Void)?
    var onForward10: (() -> Void)?
    var onClose: (() -> Void)?

    /// Builds the player, starts it, then shows the panel. Returns `.undecodableAudio`
    /// when `AVAudioPlayer(data:)` throws and `.outputUnavailable` when the player
    /// builds but `play()` returns false (e.g. no output device) — never conflating the
    /// two, so the reported reason stays actionable.
    func play(_ audio: Data) -> SpeakPlaybackStart {
        let player: AVAudioPlayer
        do {
            player = try AVAudioPlayer(data: audio)
        } catch {
            return .undecodableAudio
        }

        player.delegate = self
        guard player.play() else {
            return .outputUnavailable
        }

        self.player = player

        let controller = SpeakPlaybackController(player: player) { [weak self] in
            self?.dismiss()
        }
        self.controller = controller
        isPlaying = true
        installControlRouting(controller)
        showPanel(controller: controller)

        return .started
    }

    /// Idempotent teardown: the **first** teardown of a playback clears `isPlaying`,
    /// stops and releases the player and the audio, hides the panel, and reports the run
    /// over exactly once; later calls are no-ops.
    func dismiss() {
        guard isPlaying else {
            return
        }

        isPlaying = false
        player?.stop()
        player = nil
        controller = nil
        onPauseResume = nil
        onBack10 = nil
        onForward10 = nil
        onClose = nil
        panel?.orderOut(nil)
        panel = nil
        pauseResumeButton = nil

        let completion = onPlaybackEnded
        onPlaybackEnded = nil
        completion?()
    }

    /// The one AppKit→logic hook for the natural end of the track. AppKit fires it when
    /// playback reaches the end while playing — it does not fire for a seek, which is
    /// why the controller owns the seek-to-end case. The identity guard lives here
    /// rather than in `dismiss()`, because `dismiss()` takes no player and cannot know
    /// which one ended: a late or foreign callback (a previous run's player) must not
    /// tear down the current playback.
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard player === self.player else {
            return
        }

        controller?.handlePlaybackFinished()
    }

    private func installControlRouting(_ controller: SpeakPlaybackController) {
        onPauseResume = { [weak self] in
            controller.togglePauseResume()
            self?.pauseResumeButton?.title = controller.pauseResumeTitle
        }
        onBack10 = { [weak self] in
            self?.controller?.skipBackward(by: SpeakPlaybackPosition.skipInterval)
        }
        onForward10 = { [weak self] in
            self?.controller?.skipForward(by: SpeakPlaybackPosition.skipInterval)
        }
        onClose = { [weak self] in
            self?.controller?.close()
        }
    }

    private func showPanel(controller: SpeakPlaybackController) {
        let titles = SpeakControlsLayout.titles(pauseResumeTitle: controller.pauseResumeTitle)
        let actions: [Selector] = [
            #selector(pauseResumePressed),
            #selector(back10Pressed),
            #selector(forward10Pressed),
            #selector(closePressed),
        ]
        let buttons = zip(titles, actions).map { makeButton(title: $0.0, action: $0.1) }

        let row = NSStackView(views: buttons)
        row.orientation = .horizontal
        row.spacing = 10
        row.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)

        let panel = SpeakControlsPanel()
        panel.contentView = row
        panel.setContentSize(row.fittingSize)
        placeAtBottomCentreOfPointerScreen(panel)
        panel.orderFrontRegardless()

        self.panel = panel
        self.pauseResumeButton = buttons.first
    }

    /// Bottom centre of the screen holding the pointer, so the controls appear where the
    /// user is looking, and shown with `orderFrontRegardless()` so they appear without
    /// activating Echo.
    private func placeAtBottomCentreOfPointerScreen(_ panel: NSPanel) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
            ?? NSScreen.main
        else {
            return
        }

        let visible = screen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: visible.midX - (size.width / 2), y: visible.minY + 60))
    }

    private func makeButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        return button
    }

    @objc private func pauseResumePressed() {
        onPauseResume?()
    }

    @objc private func back10Pressed() {
        onBack10?()
    }

    @objc private func forward10Pressed() {
        onForward10?()
    }

    @objc private func closePressed() {
        onClose?()
    }
}

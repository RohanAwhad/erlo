import AppKit

@MainActor
final class RecordingHudController {
    let panel: NSPanel
    private(set) var isPresented = false
    private let showPanel: (NSPanel) -> Void
    private let hidePanel: (NSPanel) -> Void
    private let timerLabel = NSTextField(labelWithString: "0:00")
    private let engineLabel = NSTextField(labelWithString: "")
    private let waveform = RecordingWaveformView()

    init(
        show: @escaping (NSPanel) -> Void = { $0.orderFrontRegardless() },
        hide: @escaping (NSPanel) -> Void = { $0.orderOut(nil) }
    ) {
        showPanel = show
        hidePanel = hide
        panel = RecordingPanel(
            contentRect: NSRect(x: 0, y: 0, width: 430, height: 140),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "Echo recording"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        setupUI()
    }

    func render(_ projection: DictationProjection) {
        guard let recording = projection.recording else {
            hide()
            return
        }
        let elapsed = recording.elapsedSeconds.isFinite ? max(0, min(recording.elapsedSeconds, 359999)) : 0
        let seconds = Int(elapsed)
        timerLabel.stringValue = String(format: "%d:%02d", seconds / 60, seconds % 60)
        engineLabel.stringValue = recording.engineLabel
        engineLabel.toolTip = recording.engineLabel
        waveform.levels = projection.levels
        if !isPresented {
            positionPanel()
            isPresented = true
            showPanel(panel)
        }
    }

    func hide() {
        waveform.levels = []
        guard isPresented else { return }
        isPresented = false
        hidePanel(panel)
    }

    private func setupUI() {
        let background = NSVisualEffectView()
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 14
        background.layer?.masksToBounds = true
        background.identifier = NSUserInterfaceItemIdentifier("recording-hud")
        panel.contentView = background

        let listening = NSTextField(labelWithString: "● Listening…")
        listening.font = .systemFont(ofSize: 18, weight: .semibold)
        let title = NSMutableAttributedString(string: listening.stringValue)
        title.addAttribute(.foregroundColor, value: NSColor.systemRed, range: NSRange(location: 0, length: 1))
        listening.attributedStringValue = title
        listening.identifier = NSUserInterfaceItemIdentifier("recording-listening")
        listening.setAccessibilityLabel("Recording: listening")
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .regular)
        timerLabel.textColor = .secondaryLabelColor
        timerLabel.identifier = NSUserInterfaceItemIdentifier("recording-elapsed")
        timerLabel.setAccessibilityLabel("Recording elapsed time")
        engineLabel.font = .systemFont(ofSize: 11, weight: .medium)
        engineLabel.lineBreakMode = .byTruncatingTail
        engineLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        engineLabel.identifier = NSUserInterfaceItemIdentifier("recording-engine")
        engineLabel.setAccessibilityLabel("Pinned recording engine and model")
        let hint = NSTextField(labelWithString: "Release right Option to transcribe")
        hint.font = .systemFont(ofSize: 10)
        hint.textColor = .secondaryLabelColor
        hint.identifier = NSUserInterfaceItemIdentifier("recording-release-hint")
        hint.setAccessibilityLabel(hint.stringValue)
        waveform.identifier = NSUserInterfaceItemIdentifier("recording-waveform")
        waveform.setAccessibilityLabel("Live microphone levels")
        let chip = NSView()
        chip.wantsLayer = true
        chip.layer?.cornerRadius = 9
        chip.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.08).cgColor
        engineLabel.translatesAutoresizingMaskIntoConstraints = false
        chip.addSubview(engineLabel)
        NSLayoutConstraint.activate([
            engineLabel.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 7),
            engineLabel.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -7),
            engineLabel.topAnchor.constraint(equalTo: chip.topAnchor, constant: 4),
            engineLabel.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -4),
        ])
        let header = row([listening, NSView(), timerLabel])
        let footer = row([chip, hint])
        let column = NSStackView(views: [header, waveform, footer])
        column.orientation = .vertical
        column.alignment = .width
        column.spacing = 10
        column.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(column)
        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 16),
            column.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -16),
            column.topAnchor.constraint(equalTo: background.topAnchor, constant: 14),
            column.bottomAnchor.constraint(equalTo: background.bottomAnchor, constant: -14),
            waveform.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        return row
    }

    private func positionPanel() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let size = NSSize(width: min(430, visible.width), height: min(140, visible.height))
        panel.setFrame(NSRect(
            x: visible.midX - size.width / 2,
            y: min(visible.maxY - size.height, visible.minY + 28),
            width: size.width,
            height: size.height
        ), display: false)
    }
}

private final class RecordingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { false }
}

@MainActor
final class RecordingWaveformView: NSView {
    var levels: [Float] = [] {
        didSet { needsDisplay = true }
    }

    override var acceptsFirstResponder: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let count = RecordingMeter.historyLimit
        let samples = Array(repeating: Float(0), count: max(0, count - levels.count)) + Array(levels.suffix(count))
        let step = bounds.width / CGFloat(count)
        let width = max(1, step * 0.55)
        for (index, sample) in samples.enumerated() {
            let level = sample.isFinite ? CGFloat(min(1, max(0, sample))) : 0
            let height = max(3, level * bounds.height)
            let fraction = CGFloat(index) / CGFloat(max(1, count - 1))
            let color = NSColor.systemBlue.blended(withFraction: fraction, of: .systemTeal) ?? .systemBlue
            color.setFill()
            NSBezierPath(roundedRect: NSRect(
                x: CGFloat(index) * step + (step - width) / 2,
                y: bounds.midY - height / 2,
                width: width,
                height: height
            ), xRadius: width / 2, yRadius: width / 2).fill()
        }
    }
}

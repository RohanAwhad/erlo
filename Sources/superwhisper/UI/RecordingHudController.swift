import AppKit

/// An 8-bit sRGB colour: the unit the recording HUD palette is authored and modeled in.
struct RGB8: Equatable, Sendable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    init(_ red: UInt8, _ green: UInt8, _ blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var hex: UInt32 {
        (UInt32(red) << 16) | (UInt32(green) << 8) | UInt32(blue)
    }
}

/// The single warm amber-ember palette for the recording HUD and any later recording indicator.
/// Constants and derivations only: no I/O, no persisted state, no appearance-dependent colour.
@MainActor
enum RecordingHudPalette {
    static let smokedGlassTint = RGB8(0x40, 0x2A, 0x10)
    static let smokedGlassTintAlpha: CGFloat = 0.97
    static let emberDot = RGB8(0xE8, 0x6A, 0x1F)
    static let waveformAmber = RGB8(0xEE, 0x97, 0x33)
    static let waveformAmberHoney = RGB8(0xF4, 0xB4, 0x5A)
    static let waveformHoney = RGB8(0xF8, 0xD9, 0x8C)
    static let primaryText = RGB8(0xF7, 0xE9, 0xD2)
    static let secondaryText = RGB8(0xD2, 0xB5, 0x8A)
    static let chipFill = RGB8(0x4A, 0x35, 0x24)
    static let chipFillAlpha: CGFloat = 0.62

    static let warmHueLowerBound: Double = 18
    static let warmHueUpperBound: Double = 55
    static let surfaceHueMargin: Double = 2.0
    static let surfaceBrightnessLimit: Double = 0.35
    static let channelLimit: UInt8 = 0xF8

    static func color(_ rgb: RGB8, alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat(rgb.red) / 255,
            green: CGFloat(rgb.green) / 255,
            blue: CGFloat(rgb.blue) / 255,
            alpha: unitClamped(alpha)
        )
    }

    /// Piecewise-linear amber → amber-honey → honey in encoded sRGB, byte rounded.
    static func waveformColor(at fraction: CGFloat) -> NSColor {
        let position = unitClamped(fraction)
        let start: RGB8
        let end: RGB8
        let progress: CGFloat
        if position <= 0.5 {
            start = waveformAmber
            end = waveformAmberHoney
            progress = position / 0.5
        } else {
            start = waveformAmberHoney
            end = waveformHoney
            progress = (position - 0.5) / 0.5
        }
        return color(RGB8(
            interpolated(start.red, end.red, progress),
            interpolated(start.green, end.green, progress),
            interpolated(start.blue, end.blue, progress)
        ))
    }

    /// Encoded-sRGB alpha composite; each channel rounds with halves away from zero.
    static func composite(_ top: RGB8, alpha: CGFloat, over bottom: RGB8) -> RGB8 {
        let opacity = Double(unitClamped(alpha))
        func blend(_ top: UInt8, _ bottom: UInt8) -> UInt8 {
            byte(opacity * Double(top) + (1 - opacity) * Double(bottom))
        }
        return RGB8(blend(top.red, bottom.red), blend(top.green, bottom.green), blend(top.blue, bottom.blue))
    }

    static func relativeLuminance(_ rgb: RGB8) -> Double {
        0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
    }

    static func contrastRatio(_ foreground: RGB8, _ background: RGB8) -> Double {
        let foregroundLuminance = relativeLuminance(foreground)
        let backgroundLuminance = relativeLuminance(background)
        return (max(foregroundLuminance, backgroundLuminance) + 0.05)
            / (min(foregroundLuminance, backgroundLuminance) + 0.05)
    }

    /// HSB hue in degrees for 8-bit sRGB; an achromatic colour has hue 0 by definition.
    static func hue(of rgb: RGB8) -> Double {
        let red = Double(rgb.red)
        let green = Double(rgb.green)
        let blue = Double(rgb.blue)
        let maximum = max(red, green, blue)
        let delta = maximum - min(red, green, blue)
        guard delta > 0 else { return 0 }
        let sector: Double
        if maximum == red {
            sector = ((green - blue) / delta).truncatingRemainder(dividingBy: 6)
        } else if maximum == green {
            sector = (blue - red) / delta + 2
        } else {
            sector = (red - green) / delta + 4
        }
        let degrees = sector * 60
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// Warm-band predicate: hue inside the closed band, strict channel order and the channel bound.
    static func isWarm(_ rgb: RGB8) -> Bool {
        let degrees = hue(of: rgb)
        return degrees >= warmHueLowerBound
            && degrees <= warmHueUpperBound
            && rgb.red > rgb.green
            && rgb.green > rgb.blue
            && max(rgb.red, rgb.green, rgb.blue) <= channelLimit
    }

    /// Area-fill brightness predicate: max channel / 255 at or below the low-brightness limit.
    static func isLowBrightness(_ rgb: RGB8) -> Bool {
        Double(max(rgb.red, rgb.green, rgb.blue)) / 255 <= surfaceBrightnessLimit
    }

    private static func unitClamped(_ value: CGFloat) -> CGFloat {
        value.isFinite ? min(1, max(0, value)) : 0
    }

    private static func interpolated(_ start: UInt8, _ end: UInt8, _ progress: CGFloat) -> UInt8 {
        byte(Double(start) + (Double(end) - Double(start)) * Double(progress))
    }

    private static func byte(_ value: Double) -> UInt8 {
        UInt8(min(255, max(0, value.rounded(.toNearestOrAwayFromZero))))
    }

    private static func linear(_ channel: UInt8) -> Double {
        let value = Double(channel) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
}

/// Passive smoked-glass tint behind the HUD stack: colour only, no identity, label or control behavior.
@MainActor
final class RecordingHudGlassTintView: NSView {
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = RecordingHudPalette.color(
            RecordingHudPalette.smokedGlassTint,
            alpha: RecordingHudPalette.smokedGlassTintAlpha
        ).cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
}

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
        background.appearance = NSAppearance(named: .darkAqua)
        panel.contentView = background

        let tint = RecordingHudGlassTintView()
        tint.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(tint)
        NSLayoutConstraint.activate([
            tint.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            tint.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            tint.topAnchor.constraint(equalTo: background.topAnchor),
            tint.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])

        let listening = NSTextField(labelWithString: "● Listening…")
        listening.font = .systemFont(ofSize: 18, weight: .semibold)
        let title = NSMutableAttributedString(
            string: listening.stringValue,
            attributes: [.foregroundColor: RecordingHudPalette.color(RecordingHudPalette.primaryText)]
        )
        title.addAttribute(.foregroundColor,
                           value: RecordingHudPalette.color(RecordingHudPalette.emberDot),
                           range: NSRange(location: 0, length: 1))
        listening.attributedStringValue = title
        listening.identifier = NSUserInterfaceItemIdentifier("recording-listening")
        listening.setAccessibilityLabel("Recording: listening")
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .regular)
        timerLabel.textColor = RecordingHudPalette.color(RecordingHudPalette.secondaryText)
        timerLabel.identifier = NSUserInterfaceItemIdentifier("recording-elapsed")
        timerLabel.setAccessibilityLabel("Recording elapsed time")
        engineLabel.font = .systemFont(ofSize: 11, weight: .medium)
        engineLabel.lineBreakMode = .byTruncatingTail
        engineLabel.textColor = RecordingHudPalette.color(RecordingHudPalette.primaryText)
        engineLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        engineLabel.identifier = NSUserInterfaceItemIdentifier("recording-engine")
        engineLabel.setAccessibilityLabel("Pinned recording engine and model")
        let hint = NSTextField(labelWithString: "Release right Option to transcribe")
        hint.font = .systemFont(ofSize: 10)
        hint.textColor = RecordingHudPalette.color(RecordingHudPalette.secondaryText)
        hint.identifier = NSUserInterfaceItemIdentifier("recording-release-hint")
        hint.setAccessibilityLabel(hint.stringValue)
        waveform.identifier = NSUserInterfaceItemIdentifier("recording-waveform")
        waveform.setAccessibilityLabel("Live microphone levels")
        let chip = NSView()
        chip.wantsLayer = true
        chip.layer?.cornerRadius = 9
        chip.layer?.backgroundColor = RecordingHudPalette.color(
            RecordingHudPalette.chipFill,
            alpha: RecordingHudPalette.chipFillAlpha
        ).cgColor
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

    static func hudFrame(in visibleFrame: NSRect) -> NSRect {
        let size = NSSize(width: min(430, visibleFrame.width), height: min(140, visibleFrame.height))
        return NSRect(
            x: visibleFrame.midX - size.width / 2,
            y: min(visibleFrame.maxY - size.height, visibleFrame.minY + 28),
            width: size.width,
            height: size.height
        )
    }

    func positionPanel(in visibleFrame: NSRect) {
        panel.setFrame(Self.hudFrame(in: visibleFrame), display: false)
    }

    private func positionPanel() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        positionPanel(in: screen.visibleFrame)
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
            let color = RecordingHudPalette.waveformColor(at: fraction)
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

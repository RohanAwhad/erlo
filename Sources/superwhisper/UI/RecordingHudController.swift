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

struct LiveTranscriptLines: Equatable, Sendable {
    let lines: [String]
    let isTruncated: Bool
}

enum LiveTranscriptLayout {
    static let maxVisibleLines = 3
    static let ellipsis = "…"

    static func visibleLines(
        text: String,
        columnWidth: CGFloat,
        measure: (String) -> CGFloat
    ) -> LiveTranscriptLines {
        let paragraphs = text.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline })
        var wrapped: [String] = []
        for paragraph in paragraphs {
            let trimmed = paragraph.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            wrapped.append(contentsOf: wrapParagraph(trimmed, columnWidth: columnWidth, measure: measure))
        }
        guard wrapped.count > maxVisibleLines else {
            return LiveTranscriptLines(lines: wrapped, isTruncated: false)
        }
        let visible = Array(wrapped.suffix(maxVisibleLines))
        return LiveTranscriptLines(
            lines: [ellipsizedFirstLine(visible[0], columnWidth: columnWidth, measure: measure)]
                + Array(visible.dropFirst()),
            isTruncated: true
        )
    }

    // NSTextField re-wraps an overlong first line and clips the last; drop leading words until it fits.
    private static func ellipsizedFirstLine(
        _ line: String,
        columnWidth: CGFloat,
        measure: (String) -> CGFloat
    ) -> String {
        let full = ellipsis + line
        if measure(full) <= columnWidth { return full }
        let words = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        if words.count > 1 {
            for drop in 1 ..< words.count {
                let candidate = ellipsis + words[drop...].joined(separator: " ")
                if measure(candidate) <= columnWidth { return candidate }
            }
        }
        let characters = Array(line)
        if characters.count > 1 {
            for drop in 1 ..< characters.count {
                let candidate = ellipsis + String(characters[drop...])
                if measure(candidate) <= columnWidth { return candidate }
            }
        }
        return ellipsis
    }

    static func preferredHeight(lineCount: Int, lineHeight: CGFloat, lineSpacing: CGFloat) -> CGFloat {
        let count = min(maxVisibleLines, max(0, lineCount))
        let block = textBlockHeight(lineCount: count, lineHeight: lineHeight, lineSpacing: lineSpacing)
        return 92 + max(48, block)
    }

    static func textBlockHeight(lineCount: Int, lineHeight: CGFloat, lineSpacing: CGFloat) -> CGFloat {
        guard lineCount > 0 else { return 0 }
        return CGFloat(lineCount) * lineHeight + CGFloat(lineCount - 1) * lineSpacing
    }

    private static func wrapParagraph(
        _ paragraph: String,
        columnWidth: CGFloat,
        measure: (String) -> CGFloat
    ) -> [String] {
        let words = paragraph.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        var lines: [String] = []
        var current = ""
        for word in words {
            let candidate = current.isEmpty ? word : current + " " + word
            if measure(candidate) <= columnWidth {
                current = candidate
                continue
            }
            if !current.isEmpty {
                lines.append(current)
                current = ""
            }
            if measure(word) <= columnWidth {
                current = word
                continue
            }
            var chunk = ""
            for character in word {
                let next = chunk + String(character)
                if !chunk.isEmpty, measure(next) > columnWidth {
                    lines.append(chunk)
                    chunk = String(character)
                } else {
                    chunk = next
                }
            }
            current = chunk
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }
}

@MainActor
final class RecordingHudController {
    static let transcriptFont = NSFont.systemFont(ofSize: 14)
    static let transcriptLineHeight: CGFloat = 17
    static let transcriptLineSpacing: CGFloat = 2
    /// Horizontal space between the waveform column and the transcript column.
    static let transcriptGap: CGFloat = 12

    let panel: NSPanel
    private(set) var isPresented = false
    private let showPanel: (NSPanel) -> Void
    private let hidePanel: (NSPanel) -> Void
    private let listeningLabel = NSTextField(labelWithString: "● Listening…")
    private let timerLabel = NSTextField(labelWithString: "0:00")
    private let engineLabel = NSTextField(labelWithString: "")
    private let hintLabel = NSTextField(labelWithString: "Release right Option to transcribe")
    private let waveform = RecordingWaveformView()
    private let transcriptLabel = NSTextField(labelWithString: "")
    private let middleContainer = NSView()
    private var compactMiddleConstraints: [NSLayoutConstraint] = []
    private var previewMiddleConstraints: [NSLayoutConstraint] = []
    private var middleHeightConstraint: NSLayoutConstraint?
    private var isPreviewLayout = false
    private var cachedPreviewLines: (text: String, columnWidth: CGFloat, lines: LiveTranscriptLines)?
    private var lastPreviewLineCount: Int?
    private var shownPreviewText: String?
    private var previewRevealTask: Task<Void, Never>?
    private var previewWipeView: NSView?
    private var previewWipeTask: Task<Void, Never>?
    private var isShowingTranscribingState = false
    private var transcribingPulseTask: Task<Void, Never>?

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
        guard let presentation = projection.hudPresentation else {
            hide()
            return
        }
        let elapsed = presentation.elapsedSeconds.isFinite
            ? max(0, min(presentation.elapsedSeconds, 359999)) : 0
        let seconds = Int(elapsed)
        timerLabel.stringValue = String(format: "%d:%02d", seconds / 60, seconds % 60)
        engineLabel.stringValue = presentation.engineLabel
        engineLabel.toolTip = presentation.engineLabel
        waveform.levels = presentation.levels
        applyTranscribingAppearance(isTranscribing: presentation.phase == .transcribing)
        let screen = NSScreen.main ?? NSScreen.screens.first
        if let previewText = presentation.previewText {
            if lastPreviewLineCount == nil { beginPreviewWipeIfNeeded() }
            waveform.showTrailingQuarter()
            let visibleWidth = screen?.visibleFrame.width ?? 430
            let columnWidth = max(0, min(430, visibleWidth) - 32) * 0.75 - Self.transcriptGap
            let lines: LiveTranscriptLines
            if let cached = cachedPreviewLines, cached.text == previewText,
               cached.columnWidth == columnWidth {
                lines = cached.lines
            } else {
                let font = Self.transcriptFont
                lines = LiveTranscriptLayout.visibleLines(
                    text: previewText,
                    columnWidth: columnWidth
                ) { text in
                    (text as NSString).size(withAttributes: [.font: font]).width
                }
                cachedPreviewLines = (previewText, columnWidth, lines)
            }
            let text = lines.lines.joined(separator: "\n")
            let previous = shownPreviewText ?? ""
            if previous != text {
                shownPreviewText = text
                transcriptLabel.setAccessibilityValue(text)
                revealPreviewText(text, previous: previous)
            }
            if lastPreviewLineCount != lines.lines.count {
                lastPreviewLineCount = lines.lines.count
                applyPreviewLayout(lineCount: lines.lines.count)
            }
            positionPanel(previewLineCount: lines.lines.count)
        } else {
            cachedPreviewLines = nil
            lastPreviewLineCount = nil
            shownPreviewText = nil
            previewRevealTask?.cancel()
            previewRevealTask = nil
            waveform.clearTrailingQuarter()
            transcriptLabel.stringValue = ""
            transcriptLabel.setAccessibilityValue("")
            applyCompactLayout()
            positionPanel(previewLineCount: 0)
        }
        if !isPresented {
            isPresented = true
            showPanel(panel)
        }
    }

    func hide() {
        applyTranscribingAppearance(isTranscribing: false)
        clearPreviewWipe()
        waveform.clearTrailingQuarter()
        waveform.levels = []
        cachedPreviewLines = nil
        lastPreviewLineCount = nil
        shownPreviewText = nil
        previewRevealTask?.cancel()
        previewRevealTask = nil
        guard isPresented else { return }
        isPresented = false
        hidePanel(panel)
    }

    /// The release-to-final round trip is network time we cannot remove. Show a visibly
    /// active state at once instead of a frozen "Listening…" header and static waveform.
    private func applyTranscribingAppearance(isTranscribing: Bool) {
        guard isTranscribing != isShowingTranscribingState else { return }
        isShowingTranscribingState = isTranscribing
        transcribingPulseTask?.cancel()
        transcribingPulseTask = nil
        if isTranscribing {
            hintLabel.stringValue = "Finishing your transcript…"
            hintLabel.setAccessibilityLabel(hintLabel.stringValue)
            listeningLabel.setAccessibilityLabel("Recording: transcribing")
            waveform.setTranscribingAnimation(true)
            startTranscribingPulse()
        } else {
            setListeningTitle("● Listening…")
            listeningLabel.setAccessibilityLabel("Recording: listening")
            hintLabel.stringValue = "Release right Option to transcribe"
            hintLabel.setAccessibilityLabel(hintLabel.stringValue)
            waveform.setTranscribingAnimation(false)
        }
    }

    private func startTranscribingPulse() {
        setListeningTitle("● Transcribing…")
        transcribingPulseTask = Task { @MainActor [weak self] in
            var tick = 0
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(280)) } catch { return }
                guard let self else { return }
                tick = tick % 3 + 1
                self.setListeningTitle("● Transcribing" + String(repeating: ".", count: tick))
            }
        }
    }

    private func setListeningTitle(_ text: String) {
        let title = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: 18, weight: .semibold),
                .foregroundColor: RecordingHudPalette.color(RecordingHudPalette.primaryText),
            ]
        )
        title.addAttribute(.foregroundColor,
                           value: RecordingHudPalette.color(RecordingHudPalette.emberDot),
                           range: NSRange(location: 0, length: 1))
        listeningLabel.attributedStringValue = title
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

        let listening = listeningLabel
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
        let hint = hintLabel
        hint.font = .systemFont(ofSize: 10)
        hint.textColor = RecordingHudPalette.color(RecordingHudPalette.secondaryText)
        hint.identifier = NSUserInterfaceItemIdentifier("recording-release-hint")
        hint.setAccessibilityLabel(hint.stringValue)
        waveform.identifier = NSUserInterfaceItemIdentifier("recording-waveform")
        waveform.setAccessibilityLabel("Live microphone levels")
        transcriptLabel.font = Self.transcriptFont
        transcriptLabel.textColor = RecordingHudPalette.color(RecordingHudPalette.primaryText)
        transcriptLabel.lineBreakMode = .byWordWrapping
        transcriptLabel.maximumNumberOfLines = LiveTranscriptLayout.maxVisibleLines
        transcriptLabel.isEditable = false
        transcriptLabel.isSelectable = false
        transcriptLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        transcriptLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        transcriptLabel.isHidden = true
        transcriptLabel.identifier = NSUserInterfaceItemIdentifier("recording-transcript-preview")
        transcriptLabel.setAccessibilityLabel("Live transcript preview")
        transcriptLabel.setAccessibilityValue("")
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
        middleContainer.translatesAutoresizingMaskIntoConstraints = false
        waveform.translatesAutoresizingMaskIntoConstraints = false
        transcriptLabel.translatesAutoresizingMaskIntoConstraints = false
        middleContainer.addSubview(waveform)
        middleContainer.addSubview(transcriptLabel)
        let middleHeight = middleContainer.heightAnchor.constraint(equalToConstant: 48)
        middleHeightConstraint = middleHeight
        compactMiddleConstraints = [
            waveform.leadingAnchor.constraint(equalTo: middleContainer.leadingAnchor),
            waveform.trailingAnchor.constraint(equalTo: middleContainer.trailingAnchor),
            waveform.topAnchor.constraint(equalTo: middleContainer.topAnchor),
            waveform.bottomAnchor.constraint(equalTo: middleContainer.bottomAnchor),
        ]
        previewMiddleConstraints = [
            waveform.leadingAnchor.constraint(equalTo: middleContainer.leadingAnchor),
            waveform.centerYAnchor.constraint(equalTo: middleContainer.centerYAnchor),
            waveform.heightAnchor.constraint(equalToConstant: 48),
            waveform.widthAnchor.constraint(equalTo: middleContainer.widthAnchor, multiplier: 0.25),
            transcriptLabel.leadingAnchor.constraint(equalTo: waveform.trailingAnchor,
                                                     constant: Self.transcriptGap),
            transcriptLabel.trailingAnchor.constraint(equalTo: middleContainer.trailingAnchor),
            transcriptLabel.topAnchor.constraint(equalTo: middleContainer.topAnchor),
            transcriptLabel.bottomAnchor.constraint(equalTo: middleContainer.bottomAnchor),
        ]
        NSLayoutConstraint.activate(compactMiddleConstraints + [middleHeight])
        let column = NSStackView(views: [header, middleContainer, footer])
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
            middleContainer.widthAnchor.constraint(equalTo: column.widthAnchor),
        ])
    }

    /// Reveal newly visible transcript characters with a short typewriter-style fade. The label's
    /// string value is the full card text from the first frame (layout and accessibility stay exact);
    /// only the foreground alpha of the not-yet-revealed suffix is animated.
    private func revealPreviewText(_ text: String, previous: String) {
        previewRevealTask?.cancel()
        previewRevealTask = nil
        let length = (text as NSString).length
        guard length > 0 else { return }
        let reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // Type the newest line only: earlier lines are already stable context, while the fresh
        // words land at the end of the tail. Compare the previous last line so an unchanged prefix
        // of that line does not flash again when the provider appends to it.
        let textNS = text as NSString
        let lastNewline = textNS.range(of: "\n", options: .backwards)
        let lineStart = lastNewline.location == NSNotFound ? 0 : lastNewline.location + lastNewline.length
        let lastLine = textNS.substring(from: lineStart)
        let previousLastLine = (previous as NSString).components(separatedBy: "\n").last ?? ""
        let shared = (previousLastLine as NSString).commonPrefix(with: lastLine)
        let start = min(lineStart + (shared as NSString).length, length)
        let hiddenCount = length - start
        guard !reducedMotion, hiddenCount > 0 else {
            transcriptLabel.attributedStringValue = previewAttributedText(text, visibleUpTo: length)
            return
        }
        let duration = min(0.60, max(0.24, Double(hiddenCount) / 170.0))
        let steps = max(1, Int((duration * 30).rounded()))
        transcriptLabel.attributedStringValue = previewAttributedText(text, visibleUpTo: start)
        previewRevealTask = Task { @MainActor [weak self] in
            for step in 1 ... steps {
                do { try await Task.sleep(for: .milliseconds(33)) } catch { return }
                guard !Task.isCancelled, let self, self.shownPreviewText == text else { return }
                let end = start + Int((Double(hiddenCount) * Double(step) / Double(steps)).rounded(.up))
                self.transcriptLabel.attributedStringValue = self.previewAttributedText(
                    text, visibleUpTo: min(end, length))
            }
            guard !Task.isCancelled, let self, self.shownPreviewText == text else { return }
            self.transcriptLabel.attributedStringValue = self.previewAttributedText(text, visibleUpTo: length)
            self.previewRevealTask = nil
        }
    }

    private func previewAttributedText(_ text: String, visibleUpTo visible: Int) -> NSAttributedString {
        let attributed = NSMutableAttributedString(string: text, attributes: [
            .font: Self.transcriptFont,
            .foregroundColor: RecordingHudPalette.color(RecordingHudPalette.primaryText),
        ])
        let length = attributed.length
        let end = max(0, min(visible, length))
        if end < length {
            attributed.addAttribute(
                .foregroundColor,
                value: RecordingHudPalette.color(RecordingHudPalette.primaryText, alpha: 0),
                range: NSRange(location: end, length: length - end)
            )
        }
        return attributed
    }

    /// Wipe the old compact HUD away from the right edge to reveal the split preview layout.
    /// The old surface is a fixed image in a left-anchored clipping view; the clip narrows
    /// from full width to zero, so the waveform is trimmed rather than scaled.
    private func beginPreviewWipeIfNeeded() {
        guard isPresented, previewWipeView == nil,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              let host = panel.contentView, host.bounds.width > 1, host.bounds.height > 1 else { return }
        let bounds = host.bounds
        guard let rep = host.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        host.cacheDisplay(in: bounds, to: rep)
        guard let image = rep.cgImage else { return }
        let clip = NSView(frame: bounds)
        clip.wantsLayer = true
        clip.layer?.masksToBounds = true
        let snapshot = NSView(frame: bounds)
        snapshot.wantsLayer = true
        snapshot.layer?.contents = image
        snapshot.layer?.contentsGravity = .resize
        clip.addSubview(snapshot)
        host.addSubview(clip)
        previewWipeView = clip
        let fullWidth = bounds.width
        previewWipeTask = Task { @MainActor [weak self] in
            let steps = 16
            for step in 1 ... steps {
                do { try await Task.sleep(for: .milliseconds(15)) } catch { return }
                guard !Task.isCancelled, let self, self.previewWipeView === clip else { return }
                let progress = Double(step) / Double(steps)
                let eased = progress * progress * (3 - 2 * progress)
                clip.frame = NSRect(x: bounds.minX, y: bounds.minY,
                                    width: fullWidth * (1 - eased), height: bounds.height)
            }
            guard let self, self.previewWipeView === clip else { return }
            clip.removeFromSuperview()
            self.previewWipeView = nil
            self.previewWipeTask = nil
        }
    }

    private func clearPreviewWipe() {
        previewWipeTask?.cancel()
        previewWipeTask = nil
        previewWipeView?.removeFromSuperview()
        previewWipeView = nil
    }

    private func applyCompactLayout() {
        transcriptLabel.isHidden = true
        middleHeightConstraint?.constant = 48
        guard isPreviewLayout else { return }
        NSLayoutConstraint.deactivate(previewMiddleConstraints)
        NSLayoutConstraint.activate(compactMiddleConstraints)
        isPreviewLayout = false
    }

    private func applyPreviewLayout(lineCount: Int) {
        let block = LiveTranscriptLayout.textBlockHeight(
            lineCount: min(LiveTranscriptLayout.maxVisibleLines, max(0, lineCount)),
            lineHeight: Self.transcriptLineHeight,
            lineSpacing: Self.transcriptLineSpacing
        )
        middleHeightConstraint?.constant = max(48, block)
        transcriptLabel.isHidden = false
        guard !isPreviewLayout else { return }
        NSLayoutConstraint.deactivate(compactMiddleConstraints)
        NSLayoutConstraint.activate(previewMiddleConstraints)
        isPreviewLayout = true
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        return row
    }

    static func hudFrame(in visibleFrame: NSRect) -> NSRect {
        hudFrame(in: visibleFrame, previewLineCount: 0)
    }

    static func hudFrame(in visibleFrame: NSRect, previewLineCount: Int) -> NSRect {
        let width = min(430, visibleFrame.width)
        let preferred = LiveTranscriptLayout.preferredHeight(
            lineCount: previewLineCount,
            lineHeight: transcriptLineHeight,
            lineSpacing: transcriptLineSpacing
        )
        let height = min(preferred, visibleFrame.height)
        return NSRect(
            x: visibleFrame.midX - width / 2,
            y: min(visibleFrame.maxY - height, visibleFrame.minY + 28),
            width: width,
            height: height
        )
    }

    func positionPanel(in visibleFrame: NSRect) {
        panel.setFrame(Self.hudFrame(in: visibleFrame), display: false)
    }

    func positionPanel(in visibleFrame: NSRect, previewLineCount: Int) {
        panel.setFrame(Self.hudFrame(in: visibleFrame, previewLineCount: previewLineCount), display: false)
    }

    private func positionPanel(previewLineCount: Int) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        positionPanel(in: screen.visibleFrame, previewLineCount: previewLineCount)
    }
}

private final class RecordingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { false }
}

@MainActor
final class RecordingWaveformView: NSView {
    /// Fraction of the 40 sampled bars shown by the compact-width preview column.
    /// 0.5 gives ~20 bars at half the compact bar pitch (about the density of the design reference).
    static let trailingBarFraction = 0.5

    var levels: [Float] = [] {
        didSet { needsDisplay = true }
    }
    private(set) var isShowingTrailingQuarter = false
    /// Index (in bar positions) of the leftmost visible bar while the preview column is active.
    private(set) var trailingScrollOffset: CGFloat = 0
    private(set) var isTranscribingAnimated = false
    private var transcribingPhase: CGFloat = 0
    private var transcribingAnimationTask: Task<Void, Never>?

    override var acceptsFirstResponder: Bool { false }

    /// A gentle moving shimmer while the final request is in flight. It only changes
    /// drawing alpha; `levels` stays the frozen recording data.
    func setTranscribingAnimation(_ enabled: Bool) {
        guard enabled != isTranscribingAnimated else { return }
        isTranscribingAnimated = enabled
        transcribingAnimationTask?.cancel()
        transcribingAnimationTask = nil
        transcribingPhase = 0
        needsDisplay = true
        guard enabled else { return }
        transcribingAnimationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.transcribingPhase += 0.35
                self.needsDisplay = true
                do { try await Task.sleep(for: .milliseconds(40)) } catch { return }
            }
        }
    }

    /// The preview column is a viewport of the same waveform, not a scaled copy: keep the
    /// compact bar pitch (bar width + gap) and show only the newest (rightmost) half.
    static func barStep(forBoundsWidth width: CGFloat, isShowingTrailingQuarter: Bool) -> CGFloat {
        let total = CGFloat(RecordingMeter.historyLimit)
        let visibleFraction = isShowingTrailingQuarter ? trailingBarFraction : 1
        return width / CGFloat(visibleFraction) / total
    }

    static func trailingScrollTarget() -> CGFloat {
        let total = CGFloat(RecordingMeter.historyLimit)
        let visible = max(1, (total * CGFloat(trailingBarFraction)).rounded())
        return total - visible
    }

    /// Called when the HUD enters the preview layout. The first transition slides the
    /// viewport from the oldest quarter to the newest quarter at the fixed bar pitch.
    func showTrailingQuarter() {
        guard !isShowingTrailingQuarter else { return }
        isShowingTrailingQuarter = true
        trailingScrollOffset = Self.trailingScrollTarget()
        needsDisplay = true
    }

    func clearTrailingQuarter() {
        guard isShowingTrailingQuarter || trailingScrollOffset != 0 else { return }
        isShowingTrailingQuarter = false
        trailingScrollOffset = 0
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let count = RecordingMeter.historyLimit
        let samples = Array(repeating: Float(0), count: max(0, count - levels.count)) + Array(levels.suffix(count))
        let step = Self.barStep(forBoundsWidth: bounds.width, isShowingTrailingQuarter: isShowingTrailingQuarter)
        let width = max(1, step * 0.55)
        let offset = isShowingTrailingQuarter ? trailingScrollOffset : 0
        for (index, sample) in samples.enumerated() {
            let x = (CGFloat(index) - offset) * step + (step - width) / 2
            guard x + width > 0, x < bounds.width else { continue }
            let level = sample.isFinite ? CGFloat(min(1, max(0, sample))) : 0
            let height = max(3, level * bounds.height)
            let fraction = CGFloat(index) / CGFloat(max(1, count - 1))
            let baseColor = RecordingHudPalette.waveformColor(at: fraction)
            let color = isTranscribingAnimated
                ? baseColor.withAlphaComponent(0.35 + 0.65 * (0.55 + 0.45 * sin(transcribingPhase + CGFloat(index) * 0.55)))
                : baseColor
            color.setFill()
            NSBezierPath(roundedRect: NSRect(
                x: x,
                y: bounds.midY - height / 2,
                width: width,
                height: height
            ), xRadius: width / 2, yRadius: width / 2).fill()
        }
    }
}

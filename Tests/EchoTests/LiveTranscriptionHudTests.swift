import AppKit
import Foundation
import XCTest

@testable import Echo

final class LiveTranscriptionHudTests: OfflineTestCase {
    @MainActor
    func testVisibleLinesAreLastThreeAndEllipsisOnlyWhenEarlierTextIsHidden() {
        let measure: (String) -> CGFloat = { CGFloat($0.count) }
        let fourParagraphs = "first paragraph\nsecond paragraph\nthird paragraph\nfourth paragraph"
        let visible = LiveTranscriptLayout.visibleLines(text: fourParagraphs, columnWidth: 30, measure: measure)
        XCTAssertEqual(visible.lines.count, 3)
        XCTAssertTrue(visible.isTruncated)
        XCTAssertEqual(visible.lines[0], "…second paragraph", "exactly one leading ellipsis on the first visible line")
        XCTAssertEqual(Array(visible.lines.dropFirst()), ["third paragraph", "fourth paragraph"])
        XCTAssertFalse(visible.lines[0].hasPrefix("……"))
        XCTAssertFalse(visible.lines[1].hasPrefix("…"))
        XCTAssertFalse(visible.lines[2].hasPrefix("…"))

        let fits = LiveTranscriptLayout.visibleLines(text: "alpha\nbeta\ngamma", columnWidth: 30, measure: measure)
        XCTAssertEqual(fits.lines, ["alpha", "beta", "gamma"])
        XCTAssertFalse(fits.isTruncated, "exactly-fitting text has no ellipsis")

        let fewer = LiveTranscriptLayout.visibleLines(text: "alpha\nbeta", columnWidth: 30, measure: measure)
        XCTAssertEqual(fewer.lines, ["alpha", "beta"])
        XCTAssertFalse(fewer.isTruncated)

        let longParagraph = String(repeating: "word ", count: 20)
        let wrapped = LiveTranscriptLayout.visibleLines(text: longParagraph, columnWidth: 12, measure: measure)
        XCTAssertLessThanOrEqual(wrapped.lines.count, 3, "never more than three visible lines")
        XCTAssertEqual(wrapped.lines.count, 3)
        XCTAssertTrue(wrapped.isTruncated)
        XCTAssertTrue(wrapped.lines[0].hasPrefix("…"))
        XCTAssertFalse(wrapped.lines.contains { $0.isEmpty })

        let empty = LiveTranscriptLayout.visibleLines(text: " \n\n ", columnWidth: 30, measure: measure)
        XCTAssertTrue(empty.lines.isEmpty)
        XCTAssertFalse(empty.isTruncated)
    }

    @MainActor
    func testLineWrappingUsesInjectedMeasureAndPreservesText() {
        let measure: (String) -> CGFloat = { CGFloat($0.count) }

        let greedy = LiveTranscriptLayout.visibleLines(text: "alpha beta gamma", columnWidth: 10, measure: measure)
        XCTAssertEqual(greedy.lines, ["alpha beta", "gamma"])
        XCTAssertFalse(greedy.isTruncated)

        let forced = LiveTranscriptLayout.visibleLines(text: "abcdefghij", columnWidth: 4, measure: measure)
        XCTAssertEqual(forced.lines, ["abcd", "efgh", "ij"],
                       "a word wider than the column is force-broken by characters")

        let newlines = LiveTranscriptLayout.visibleLines(text: "one two\nthree four", columnWidth: 7, measure: measure)
        XCTAssertEqual(newlines.lines, ["one two", "three", "four"],
                       "explicit newlines create breaks and wrap greedily")

        let trailing = LiveTranscriptLayout.visibleLines(text: "alpha\n\nbeta\n   \n", columnWidth: 20, measure: measure)
        XCTAssertEqual(trailing.lines, ["alpha", "beta"], "empty/trailing paragraphs are dropped")

        let interior = LiveTranscriptLayout.visibleLines(
            text: "alpha beta gamma delta", columnWidth: 11, measure: measure
        )
        XCTAssertEqual(interior.lines, ["alpha beta", "gamma delta"])
        XCTAssertEqual(interior.lines.joined(separator: " "), "alpha beta gamma delta",
                       "interior words are preserved, never merged, rewritten or summarised")

        let suffix = LiveTranscriptLayout.visibleLines(
            text: "one two three four five six seven eight", columnWidth: 9, measure: measure
        )
        XCTAssertEqual(suffix.lines, ["…five", "six seven", "eight"],
                       "the ellipsized first line shrinks to fit; the trailing wrapped lines stay intact")
        XCTAssertTrue(suffix.lines.allSatisfy { $0.count <= 9 },
                      "the ellipsis cannot widen the first visible line past the column")

        var measured: [String] = []
        _ = LiveTranscriptLayout.visibleLines(text: "one two three", columnWidth: 10) { candidate in
            measured.append(candidate)
            return CGFloat(candidate.count)
        }
        XCTAssertFalse(measured.isEmpty, "the injected measure is the only width source")
        XCTAssertTrue(measured.contains("one two"))
        XCTAssertTrue(measured.contains("one two three"))
    }

    @MainActor
    func testRealFontMeasureEllipsisKeepsLastThreeLinesAndFinalWords() {
        let font = NSFont.systemFont(ofSize: 14)
        let measure: (String) -> CGFloat = { candidate in
            (candidate as NSString).size(withAttributes: [.font: font]).width
        }
        let text = "I am speaking through the microphone so the recording HUD can show a live preview before I let go of the key, and the final transcription should replace that preview."
        let columnWidth: CGFloat = 298.5
        let wrapped = greedyWrappedLines(text, columnWidth: columnWidth, measure: measure)
        XCTAssertGreaterThanOrEqual(wrapped.count, 4,
                                    "regression precondition: the real 14 pt measure wraps this text to 4+ lines")
        let visible = LiveTranscriptLayout.visibleLines(text: text, columnWidth: columnWidth, measure: measure)
        XCTAssertEqual(visible.lines.count, 3)
        XCTAssertTrue(visible.isTruncated)
        XCTAssertTrue(visible.lines[0].hasPrefix("…"))
        XCTAssertFalse(visible.lines[0].hasPrefix("……"))
        XCTAssertEqual(Array(visible.lines.dropFirst()), Array(wrapped.suffix(2)),
                       "the two trailing wrapped lines are unchanged")
        XCTAssertEqual(visible.lines.last, "should replace that preview.",
                       "the final words must survive the ellipsis fitting")
        XCTAssertTrue(visible.lines.joined(separator: " ").hasSuffix("should replace that preview."))
        for line in visible.lines {
            XCTAssertLessThanOrEqual(measure(line), columnWidth,
                                     "every displayed line, including the ellipsized one, fits the column: \(line)")
        }
    }

    @MainActor
    func testPreviewHeightGrowsUpwardOnlyAsNeededAndCapsAtThreeLines() {
        let heights = (0 ... 4).map {
            LiveTranscriptLayout.preferredHeight(lineCount: $0, lineHeight: 17, lineSpacing: 2)
        }
        XCTAssertEqual(heights[0], 140, "compact baseline")
        XCTAssertEqual(heights[1], 140, "one line fits inside the existing 48 pt row")
        XCTAssertEqual(heights[2], 140, "two lines fit inside the existing 48 pt row")
        XCTAssertGreaterThan(heights[3], 140, "three lines grow only as needed")
        XCTAssertEqual(heights[4], heights[3], "height is capped at three lines")
        XCTAssertEqual(heights, heights.sorted(), "preferred height is monotonically non-decreasing")

        let frame = NSRect(x: 0, y: 0, width: 1440, height: 875)
        let compact = RecordingHudController.hudFrame(in: frame)
        let preview = RecordingHudController.hudFrame(in: frame, previewLineCount: 3)
        XCTAssertEqual(preview.minY, compact.minY, "height grows upward from the same bottom anchor")
        XCTAssertGreaterThan(preview.maxY, compact.maxY)
        XCTAssertEqual(preview.width, compact.width)
        XCTAssertEqual(preview.midX, compact.midX)
        XCTAssertEqual(preview.height, heights[3])

        let short = NSRect(x: 0, y: 0, width: 1440, height: 120)
        let clamped = RecordingHudController.hudFrame(in: short, previewLineCount: 3)
        XCTAssertEqual(clamped.height, 120, "preview height is clamped to the visible frame")
        XCTAssertLessThanOrEqual(clamped.height, short.height)
        XCTAssertEqual(clamped.minY, 0)
    }

    @MainActor
    func testHudKeepsFourThirtyWidthAndAnchorsBottomEdge() {
        let frames = [
            NSRect(x: 0, y: 0, width: 1440, height: 875),
            NSRect(x: 0, y: 0, width: 320, height: 200),
            NSRect(x: 0, y: 0, width: 1440, height: 120),
        ]
        for visible in frames {
            for lines in 0 ... 3 {
                let preview = RecordingHudController.hudFrame(in: visible, previewLineCount: lines)
                let width = min(430, visible.width)
                let preferred = LiveTranscriptLayout.preferredHeight(
                    lineCount: lines,
                    lineHeight: RecordingHudController.transcriptLineHeight,
                    lineSpacing: RecordingHudController.transcriptLineSpacing
                )
                let height = min(preferred, visible.height)
                XCTAssertEqual(preview.width, width, "width stays today's 430 pt, clamped as today")
                XCTAssertEqual(preview.midX, visible.midX, "x stays centered")
                XCTAssertEqual(preview.height, height)
                XCTAssertEqual(preview.minY, min(visible.maxY - height, visible.minY + 28),
                               "the same bottom-anchored y formula is used")
            }
        }
        let visible = frames[0]
        XCTAssertEqual(RecordingHudController.hudFrame(in: visible),
                       NSRect(x: 505, y: 28, width: 430, height: 140), "compact assertions stay")
        XCTAssertEqual(RecordingHudController.hudFrame(in: NSRect(x: 0, y: 0, width: 320, height: 200)),
                       NSRect(x: 0, y: 28, width: 320, height: 140))
    }

    func testCompactHudUnchangedUntilFirstPreviewThenSplitsTwentyFiveSeventyFive() async throws {
        try await MainActor.run {
            var shown = 0, hidden = 0
            let hud = RecordingHudController(show: { _ in shown += 1 }, hide: { _ in hidden += 1 })
            let generation = UUID(), session = UUID()
            var projection = DictationProjection()
            projection.replaceController(generation)

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875))
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertTrue(hud.isPresented)
            XCTAssertEqual(shown, 1)
            XCTAssertEqual(hud.panel.frame.width, 430)
            XCTAssertEqual(hud.panel.frame.height, 140, "compact HUD is unchanged before the first preview")
            let waveform: RecordingWaveformView = try XCTUnwrap(
                hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
            let transcript: NSTextField = try XCTUnwrap(
                hudView("recording-transcript-preview", in: hud.panel.contentView) as? NSTextField)
            XCTAssertTrue(transcript.isHidden)
            XCTAssertEqual(waveform.frame.width, 430 - 32, accuracy: 1.5,
                           "compact waveform keeps the full content width")
            let column: NSStackView = try XCTUnwrap(
                hud.panel.contentView?.subviews.compactMap { $0 as? NSStackView }.first)
            XCTAssertEqual(column.bounds.width, 430 - 32, accuracy: 1.5)

            let previewText = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty"
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
                phase: .recording, elapsedSeconds: 2, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil,
                preview: LiveTranscriptPreview(text: previewText, revision: 1)))
            hud.render(projection)
            let lineCount = previewLines(previewText).count
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: lineCount)
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertFalse(transcript.isHidden)
            XCTAssertEqual(hud.panel.frame.width, 430, "preview keeps the 430 pt width")
            XCTAssertEqual(waveform.frame.width, (430 - 32) * 0.25, accuracy: 1.5,
                           "waveform is constrained to 25% of the content width")
            XCTAssertEqual(transcript.alignmentRect(forFrame: transcript.frame).width,
                           (430 - 32) * 0.75 - RecordingHudController.transcriptGap,
                           accuracy: 1.5, "the transcript label takes the remaining 75% minus the gap")
            XCTAssertEqual(transcript.alignmentRect(forFrame: transcript.frame).minX - waveform.frame.maxX,
                           RecordingHudController.transcriptGap, accuracy: 1.5,
                           "waveform and transcript are separated by a readable gap")
            XCTAssertEqual(waveform.frame.minX, 0, accuracy: 1.5)
            XCTAssertEqual(try XCTUnwrap(column.arrangedSubviews.first).frame.width, column.bounds.width, accuracy: 1.5,
                           "the header stays full width")
            XCTAssertEqual(try XCTUnwrap(column.arrangedSubviews.last).frame.width, column.bounds.width, accuracy: 1.5,
                           "the footer stays full width")

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 3,
                phase: .recording, elapsedSeconds: 3, normalizedLevel: 0.25,
                engineLabel: "Fixture engine", outcome: nil,
                preview: LiveTranscriptPreview(text: previewText + " twentyone", revision: 2)))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: lineCount)
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertEqual(hud.panel.frame.width, 430, "a second preview does not shrink the width")
            XCTAssertEqual(waveform.frame.width, (430 - 32) * 0.25, accuracy: 1.5)
            XCTAssertEqual(shown, 1)
            XCTAssertEqual(hidden, 0)
        }
    }

    func testPreviewLayoutHasNoDividerViewsAndHeaderFooterStayFullWidth() async throws {
        try await MainActor.run {
            let hud = RecordingHudController(show: { _ in }, hide: { _ in })
            let generation = UUID(), session = UUID()
            var projection = DictationProjection()
            projection.replaceController(generation)
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 65, normalizedLevel: 0.5,
                engineLabel: "Gemini · pinned-model", outcome: nil,
                preview: LiveTranscriptPreview(text: "preview words that are shown", revision: 1)))
            hud.render(projection)
            let lineCount = previewLines("preview words that are shown").count
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: lineCount)
            hud.panel.contentView?.layoutSubtreeIfNeeded()

            let nodes = hudDescendants(hud.panel.contentView)
            XCTAssertTrue(nodes.compactMap { $0 as? NSBox }.isEmpty, "no NSBox separator or divider is added")
            for node in nodes {
                if let layer = node.layer {
                    XCTAssertEqual(layer.borderWidth, 0, "no new layer border or hairline is added")
                }
                XCTAssertFalse(node.identifier?.rawValue.contains("separator") ?? false)
                XCTAssertFalse(node.identifier?.rawValue.contains("divider") ?? false)
            }
            let identifiers = nodes.compactMap { $0.identifier?.rawValue }
            XCTAssertEqual(identifiers.count, 7)
            XCTAssertEqual(Set(identifiers).count, 7)
            XCTAssertEqual(nodes.compactMap { $0 as? NSControl }.count, 5)
            XCTAssertTrue(nodes.compactMap { $0 as? NSButton }.isEmpty)
            XCTAssertTrue(nodes.compactMap { $0 as? NSSlider }.isEmpty)
            XCTAssertTrue(nodes.compactMap { $0 as? NSTextView }.isEmpty)

            let listening: NSTextField = try XCTUnwrap(hudView("recording-listening", in: hud.panel.contentView) as? NSTextField)
            let timer: NSTextField = try XCTUnwrap(hudView("recording-elapsed", in: hud.panel.contentView) as? NSTextField)
            let engine: NSTextField = try XCTUnwrap(hudView("recording-engine", in: hud.panel.contentView) as? NSTextField)
            let hint: NSTextField = try XCTUnwrap(hudView("recording-release-hint", in: hud.panel.contentView) as? NSTextField)
            let waveform: RecordingWaveformView = try XCTUnwrap(
                hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
            let transcript: NSTextField = try XCTUnwrap(
                hudView("recording-transcript-preview", in: hud.panel.contentView) as? NSTextField)

            XCTAssertEqual(listening.stringValue, "● Listening…")
            XCTAssertEqual(timer.stringValue, "1:05")
            XCTAssertEqual(engine.stringValue, "Gemini · pinned-model")
            XCTAssertEqual(hint.stringValue, "Release right Option to transcribe")
            XCTAssertEqual(listening.font, .systemFont(ofSize: 18, weight: .semibold))
            XCTAssertEqual(timer.font, .monospacedDigitSystemFont(ofSize: 18, weight: .regular))
            XCTAssertEqual(engine.font, .systemFont(ofSize: 11, weight: .medium))
            XCTAssertEqual(hint.font, .systemFont(ofSize: 10))
            XCTAssertEqual(listening.accessibilityLabel(), "Recording: listening")
            XCTAssertEqual(timer.accessibilityLabel(), "Recording elapsed time")
            XCTAssertEqual(engine.accessibilityLabel(), "Pinned recording engine and model")
            XCTAssertEqual(hint.accessibilityLabel(), hint.stringValue)
            XCTAssertEqual(waveform.accessibilityLabel(), "Live microphone levels")
            XCTAssertEqual(transcript.accessibilityLabel(), "Live transcript preview")
            XCTAssertFalse(nodes.compactMap { ($0 as? NSTextField)?.stringValue }.contains { $0.contains("LIVE") },
                           "no new label or badge is added")

            let column: NSStackView = try XCTUnwrap(
                hud.panel.contentView?.subviews.compactMap { $0 as? NSStackView }.first)
            XCTAssertEqual(column.arrangedSubviews.count, 3)
            XCTAssertEqual(column.arrangedSubviews[0].frame.width, column.bounds.width, accuracy: 1.5,
                           "header is still full width")
            XCTAssertEqual(column.arrangedSubviews[2].frame.width, column.bounds.width, accuracy: 1.5,
                           "footer is still full width")
            let middle = column.arrangedSubviews[1]
            XCTAssertEqual(middle.subviews.count, 2, "the middle band is just waveform + transcript")
            XCTAssertFalse(middle is NSBox)
            XCTAssertTrue(middle.subviews.contains { $0 === waveform })
            XCTAssertTrue(middle.subviews.contains { $0 === transcript })
            let waves = nodes.compactMap { $0 as? RecordingWaveformView }
            XCTAssertEqual(waves.count, 1, "the existing waveform view is reused, not duplicated")
        }
    }

    func testHudStaysVisibleThroughTranscribingAndRetryHoldingPreview() async throws {
        try await MainActor.run {
            var shown = 0, hidden = 0
            let hud = RecordingHudController(show: { _ in shown += 1 }, hide: { _ in hidden += 1 })
            let generation = UUID(), session = UUID()
            var projection = DictationProjection()
            projection.replaceController(generation)
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 5, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil))
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
                phase: .recording, elapsedSeconds: 6, normalizedLevel: 0.25,
                engineLabel: "Fixture engine", outcome: nil,
                preview: LiveTranscriptPreview(text: "preview stays visible", revision: 1)))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: 1)
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertTrue(hud.isPresented)
            XCTAssertEqual(shown, 1)
            let transcript: NSTextField = try XCTUnwrap(
                hudView("recording-transcript-preview", in: hud.panel.contentView) as? NSTextField)
            let waveform: RecordingWaveformView = try XCTUnwrap(
                hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
            let timer: NSTextField = try XCTUnwrap(
                hudView("recording-elapsed", in: hud.panel.contentView) as? NSTextField)

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 3,
                phase: .transcribing, elapsedSeconds: 6.5, normalizedLevel: nil,
                engineLabel: "Fixture engine", outcome: nil))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: 1)
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertTrue(hud.isPresented, "the HUD stays presented through .transcribing")
            XCTAssertEqual(hidden, 0)
            XCTAssertEqual(shown, 1)
            XCTAssertEqual(transcript.stringValue, "preview stays visible")
            XCTAssertEqual(waveform.levels, [0.5, 0.25], "levels are frozen during transcribing")
            XCTAssertEqual(timer.stringValue, "0:06", "the timer holds the release-time value")

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 4,
                phase: .transcribing, elapsedSeconds: 7, normalizedLevel: nil,
                engineLabel: "Fixture engine", outcome: nil))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: 1)
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertTrue(hud.isPresented, "the retry gap is still presented")
            XCTAssertEqual(transcript.stringValue, "preview stays visible")
            XCTAssertEqual(waveform.levels, [0.5, 0.25])
            XCTAssertEqual(timer.stringValue, "0:07")

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 5,
                phase: .idle, elapsedSeconds: 7, normalizedLevel: nil,
                engineLabel: "Fixture engine", outcome: .cancelled))
            hud.render(projection)
            XCTAssertFalse(hud.isPresented, "the HUD hides only at .idle")
            XCTAssertEqual(hidden, 1)
            XCTAssertNil(projection.preview)
        }
    }

    func testHudHidesAtIdleAndStaysCompactWhenNoPreview() async throws {
        try await MainActor.run {
            var shown = 0, hidden = 0
            let hud = RecordingHudController(show: { _ in shown += 1 }, hide: { _ in hidden += 1 })
            let generation = UUID(), session = UUID()
            var projection = DictationProjection()
            projection.replaceController(generation)

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875))
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            let transcript: NSTextField = try XCTUnwrap(
                hudView("recording-transcript-preview", in: hud.panel.contentView) as? NSTextField)
            let waveform: RecordingWaveformView = try XCTUnwrap(
                hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
            XCTAssertTrue(hud.isPresented)
            XCTAssertTrue(transcript.isHidden, "no preview label until the first accepted preview")
            XCTAssertEqual(hud.panel.frame.height, 140)
            XCTAssertEqual(waveform.frame.width, 430 - 32, accuracy: 1.5)

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
                phase: .transcribing, elapsedSeconds: 1.5, normalizedLevel: nil,
                engineLabel: "Fixture engine", outcome: nil))
            hud.render(projection)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875))
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            XCTAssertTrue(hud.isPresented, "transcribing without a preview still shows the compact HUD")
            XCTAssertTrue(transcript.isHidden)
            XCTAssertEqual(hud.panel.frame.height, 140)
            XCTAssertEqual(waveform.frame.width, 430 - 32, accuracy: 1.5)

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 3,
                phase: .idle, elapsedSeconds: 1.5, normalizedLevel: nil,
                engineLabel: "Fixture engine", outcome: .cancelled))
            hud.render(projection)
            XCTAssertFalse(hud.isPresented)
            XCTAssertEqual(hidden, 1)

            projection.replaceController(generation)
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 4,
                phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil,
                preview: LiveTranscriptPreview(text: "preview text", revision: 1)))
            XCTAssertNotNil(projection.preview)
            XCTAssertEqual(projection.hudPresentation?.previewText, "preview text")
            hud.render(projection)
            XCTAssertTrue(hud.isPresented)
            XCTAssertFalse(transcript.isHidden)
            projection.replaceController(UUID())
            XCTAssertNil(projection.preview)
            XCTAssertNil(projection.hudPresentation)
            hud.render(projection)
            XCTAssertFalse(hud.isPresented)

            let nextGeneration = UUID()
            projection.replaceController(nextGeneration)
            projection.accept(DictationUpdate(controllerGeneration: nextGeneration, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil,
                preview: LiveTranscriptPreview(text: "old session preview", revision: 1)))
            XCTAssertNotNil(projection.preview)
            projection.accept(DictationUpdate(controllerGeneration: nextGeneration, sessionID: UUID(), sequence: 2,
                phase: .recording, elapsedSeconds: 0, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil))
            XCTAssertNil(projection.preview)
            XCTAssertNil(projection.hudPresentation?.previewText)
            hud.render(projection)
            XCTAssertTrue(transcript.isHidden)
            XCTAssertEqual(hud.panel.frame.height, 140)
            XCTAssertEqual(shown, 3)
        }
    }

    func testPreviewAccessibilityAndAdditiveIdentifierUpdatesGeometryExpectations() async throws {
        try await MainActor.run {
            let hud = RecordingHudController(show: { _ in }, hide: { _ in })
            let generation = UUID(), session = UUID()
            var projection = DictationProjection()
            projection.replaceController(generation)
            let previewText = "alpha beta gamma delta epsilon zeta eta theta iota kappa lambda mu"
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
                engineLabel: "Fixture engine", outcome: nil,
                preview: LiveTranscriptPreview(text: previewText, revision: 1)))
            hud.render(projection)
            let lines = previewLines(previewText)
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875), previewLineCount: lines.count)
            hud.panel.contentView?.layoutSubtreeIfNeeded()

            let nodes = hudDescendants(hud.panel.contentView)
            for identifier in ["recording-hud", "recording-listening", "recording-elapsed",
                               "recording-engine", "recording-release-hint", "recording-waveform"] {
                XCTAssertEqual(nodes.filter { $0.identifier?.rawValue == identifier }.count, 1, identifier)
            }
            XCTAssertEqual(nodes.filter { $0.identifier?.rawValue == "recording-transcript-preview" }.count, 1)
            XCTAssertEqual(nodes.compactMap { $0.identifier?.rawValue }.count, 7,
                           "the six existing identifiers plus the one added preview identifier")
            let controls = nodes.compactMap { $0 as? NSControl }
            XCTAssertEqual(controls.count, 5)
            XCTAssertTrue(controls.allSatisfy { $0 is NSTextField })

            let transcript: NSTextField = try XCTUnwrap(
                hudView("recording-transcript-preview", in: hud.panel.contentView) as? NSTextField)
            XCTAssertEqual(transcript.accessibilityLabel(), "Live transcript preview")
            XCTAssertEqual(transcript.accessibilityValue() as? String, transcript.stringValue)
            XCTAssertFalse(transcript.stringValue.isEmpty)
            XCTAssertEqual(transcript.stringValue.components(separatedBy: "\n"), lines)
            XCTAssertTrue(transcript.stringValue.contains("lambda mu"))
            XCTAssertEqual(transcript.maximumNumberOfLines, 3)
            if lines.count == 3 {
                XCTAssertTrue(transcript.stringValue.hasPrefix("…"), "hidden earlier text starts with one ellipsis")
            }
            XCTAssertEqual(hud.panel.frame.width, 430)
            let waveform: RecordingWaveformView = try XCTUnwrap(
                hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
            XCTAssertEqual(waveform.frame.width, (430 - 32) * 0.25, accuracy: 1.5)
            XCTAssertEqual(transcript.alignmentRect(forFrame: transcript.frame).width, (430 - 32) * 0.75 - RecordingHudController.transcriptGap,
                           accuracy: 1.5)
            XCTAssertEqual(RecordingHudController.hudFrame(in: NSRect(x: 0, y: 0, width: 1440, height: 875)),
                           NSRect(x: 505, y: 28, width: 430, height: 140))
        }
    }

    @MainActor
    func testTrimmedWaveformUsesHalfPitchAndShowsNewestHalf() async throws {
        let hud = RecordingHudController(show: { _ in }, hide: { _ in })
        let generation = UUID(), session = UUID()
        var projection = DictationProjection()
        projection.replaceController(generation)
        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
            phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
            engineLabel: "Fixture engine", outcome: nil))
        hud.render(projection)
        let waveform: RecordingWaveformView = try XCTUnwrap(
            hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
        XCTAssertFalse(waveform.isShowingTrailingQuarter)

        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
            phase: .recording, elapsedSeconds: 2, normalizedLevel: 0.5,
            engineLabel: "Fixture engine", outcome: nil,
            preview: LiveTranscriptPreview(text: "preview text", revision: 1)))
        hud.render(projection)
        hud.panel.contentView?.layoutSubtreeIfNeeded()
        XCTAssertTrue(waveform.isShowingTrailingQuarter)
        let compactStep = RecordingWaveformView.barStep(forBoundsWidth: 430 - 32, isShowingTrailingQuarter: false)
        let trimmedStep = RecordingWaveformView.barStep(
            forBoundsWidth: (430 - 32) * 0.25, isShowingTrailingQuarter: true)
        XCTAssertEqual(trimmedStep, compactStep / 2, accuracy: 0.01,
                       "the preview column is a viewport at half the compact bar pitch, not a scaled waveform")
        XCTAssertEqual(trimmedStep, (430 - 32) / 80, accuracy: 0.01)
        XCTAssertEqual(waveform.trailingScrollOffset, RecordingWaveformView.trailingScrollTarget(), accuracy: 0.01)
        XCTAssertEqual(waveform.trailingScrollOffset, 20, accuracy: 0.01,
                       "the viewport shows the newest half (last 20 of 40 bars) at half pitch")

        hud.hide()
        XCTAssertFalse(waveform.isShowingTrailingQuarter)
        XCTAssertEqual(waveform.trailingScrollOffset, 0)
    }

    @MainActor
    func testTranscribingShowsActiveIndicatorInsteadOfFrozenListeningState() async throws {
        let hud = RecordingHudController(show: { _ in }, hide: { _ in })
        let generation = UUID(), session = UUID()
        var projection = DictationProjection()
        projection.replaceController(generation)
        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
            phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
            engineLabel: "Fixture engine", outcome: nil))
        hud.render(projection)
        let listening: NSTextField = try XCTUnwrap(
            hudView("recording-listening", in: hud.panel.contentView) as? NSTextField)
        let hint: NSTextField = try XCTUnwrap(
            hudView("recording-release-hint", in: hud.panel.contentView) as? NSTextField)
        let waveform: RecordingWaveformView = try XCTUnwrap(
            hudView("recording-waveform", in: hud.panel.contentView) as? RecordingWaveformView)
        XCTAssertEqual(listening.stringValue, "● Listening…")
        XCTAssertFalse(waveform.isTranscribingAnimated)

        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
            phase: .transcribing, elapsedSeconds: 1, normalizedLevel: nil,
            engineLabel: "Fixture engine", outcome: nil))
        hud.render(projection)
        XCTAssertTrue(listening.stringValue.hasPrefix("● Transcribing"))
        XCTAssertEqual(hint.stringValue, "Finishing your transcript…")
        XCTAssertEqual(listening.accessibilityLabel(), "Recording: transcribing")
        XCTAssertTrue(waveform.isTranscribingAnimated)
        XCTAssertEqual(waveform.levels, [0.5], "the shimmer does not alter the frozen recording levels")
        let firstText = listening.stringValue
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertNotEqual(listening.stringValue, firstText, "the transcribing indicator keeps moving")

        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 3,
            phase: .idle, elapsedSeconds: 1, normalizedLevel: nil,
            engineLabel: "Fixture engine", outcome: .cancelled))
        hud.render(projection)
        XCTAssertFalse(waveform.isTranscribingAnimated)
        XCTAssertEqual(listening.stringValue, "● Listening…")
        XCTAssertEqual(hint.stringValue, "Release right Option to transcribe")
    }

    @MainActor
    func testPreviewRevealAnimatesNewCharactersAndSettlesOpaque() async throws {
        let hud = RecordingHudController(show: { _ in }, hide: { _ in })
        let generation = UUID(), session = UUID()
        var projection = DictationProjection()
        projection.replaceController(generation)
        let first = "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty"
        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
            phase: .recording, elapsedSeconds: 1, normalizedLevel: 0.5,
            engineLabel: "Fixture engine", outcome: nil,
            preview: LiveTranscriptPreview(text: first, revision: 1)))
        hud.render(projection)
        let transcript: NSTextField = try XCTUnwrap(
            hudView("recording-transcript-preview", in: hud.panel.contentView) as? NSTextField)
        let fullText = previewLines(first).joined(separator: "\n")
        XCTAssertEqual(transcript.stringValue, fullText, "the full string is present immediately for layout/accessibility")
        let reducedMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !reducedMotion {
            let initialColor = transcript.attributedStringValue.attribute(
                .foregroundColor, at: transcript.attributedStringValue.length - 1, effectiveRange: nil) as? NSColor
            XCTAssertEqual(initialColor?.alphaComponent ?? 1, 0, accuracy: 0.02,
                           "newly arrived text starts transparent and is revealed over time")
        }
        try await Task.sleep(for: .seconds(1))
        let finishedColor = transcript.attributedStringValue.attribute(
            .foregroundColor, at: transcript.attributedStringValue.length - 1, effectiveRange: nil) as? NSColor
        XCTAssertEqual(finishedColor?.alphaComponent ?? 0, 1, accuracy: 0.02)
        XCTAssertEqual(transcript.stringValue, fullText)

        let second = first + " twentyone"
        projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
            phase: .recording, elapsedSeconds: 2, normalizedLevel: 0.5,
            engineLabel: "Fixture engine", outcome: nil,
            preview: LiveTranscriptPreview(text: second, revision: 2)))
        hud.render(projection)
        let secondText = previewLines(second).joined(separator: "\n")
        XCTAssertEqual(transcript.stringValue, secondText)
        if !reducedMotion {
            let newLines = secondText.components(separatedBy: "\n")
            let lastLineStart = newLines.dropLast().reduce(0) { $0 + ($1 as NSString).length + 1 }
            if lastLineStart < transcript.attributedStringValue.length {
                let front = transcript.attributedStringValue.attribute(
                    .foregroundColor, at: 0, effectiveRange: nil) as? NSColor
                let firstOfLastLine = transcript.attributedStringValue.attribute(
                    .foregroundColor, at: lastLineStart, effectiveRange: nil) as? NSColor
                XCTAssertEqual(front?.alphaComponent ?? 0, 1, accuracy: 0.02,
                               "earlier lines stay fully opaque")
                XCTAssertLessThan(firstOfLastLine?.alphaComponent ?? 1, 0.99,
                                  "the newest line is revealed progressively")
            }
            let tail = transcript.attributedStringValue.attribute(
                .foregroundColor, at: transcript.attributedStringValue.length - 1, effectiveRange: nil) as? NSColor
            XCTAssertLessThanOrEqual(tail?.alphaComponent ?? 1, 1)
        }
        try await Task.sleep(for: .seconds(1))
        let endColor = transcript.attributedStringValue.attribute(
            .foregroundColor, at: transcript.attributedStringValue.length - 1, effectiveRange: nil) as? NSColor
        XCTAssertEqual(endColor?.alphaComponent ?? 0, 1, accuracy: 0.02)
        hud.hide()
    }

    func testLoggingNeverContainsPreviewOrFinalTranscriptText() async throws {
        let harness = try LiveHarness()
        defer { harness.cleanup() }
        let previewText = "distinctive-preview-phrase-98765"
        let finalText = "distinctive-final-phrase-54321"
        harness.transcribeQueue = [.success(previewText), .success(finalText)]
        let controller = harness.makeController()
        await controller.handleKeyDown()
        harness.yieldTick()
        await liveWaitUntil({ harness.previewUpdates.contains { $0.preview?.revision == 1 } }, "revision 1")
        harness.monotonic = 2
        await controller.handleKeyUp()
        await liveWaitUntil({ harness.updates.last?.phase == .idle }, "idle after final")

        let log = try String(contentsOf: EchoLogger.logFileURL, encoding: .utf8)
        XCTAssertFalse(log.contains(previewText), "no preview transcript text is logged")
        XCTAssertFalse(log.contains(finalText), "no final transcript text is logged")
        XCTAssertFalse(log.contains("98765"))
        XCTAssertFalse(log.contains("54321"))
        XCTAssertTrue(log.contains("chars="), "only counts are logged")
        let draftID = try XCTUnwrap(harness.upserts.first?.id)
        XCTAssertTrue(log.contains(draftID.uuidString), "draft ids are logged")
        XCTAssertTrue(log.contains("history_draft_saved"))
        XCTAssertTrue(log.contains("history_replaced"))
        await controller.shutdown()

        let controllerSource = try String(
            contentsOf: TestPaths.worktreeRoot.appendingPathComponent("Sources/superwhisper/DictationController.swift"),
            encoding: .utf8
        )
        for interpolated in ["\\(text)", "\\(trimmed)", "\\(transcript)", "\\(raw)", "\\(previewText)",
                             "\\(entry.text)", "\\(savedEntry.text)"] {
            XCTAssertFalse(controllerSource.contains(interpolated),
                           "EchoLogger calls must not interpolate transcript text: \(interpolated)")
        }
        for line in controllerSource.split(separator: "\n") where line.contains("EchoLogger") {
            XCTAssertFalse(line.contains(".prefix("), "no transcript excerpt is logged: \(line)")
        }
    }
}

@MainActor
private func previewLines(_ text: String) -> [String] {
    let visibleWidth = NSScreen.main?.visibleFrame.width ?? 430
    let contentWidth = max(0, min(430, visibleWidth) - 32)
    return LiveTranscriptLayout.visibleLines(
        text: text,
        columnWidth: contentWidth * 0.75 - RecordingHudController.transcriptGap
    ) { candidate in
        (candidate as NSString).size(withAttributes: [.font: RecordingHudController.transcriptFont]).width
    }.lines
}

@MainActor
private func hudDescendants(_ root: NSView?) -> [NSView] {
    guard let root else { return [] }
    return [root] + root.subviews.flatMap { hudDescendants($0) }
}

@MainActor
private func hudView(_ identifier: String, in root: NSView?) -> NSView? {
    hudDescendants(root).first { $0.identifier?.rawValue == identifier }
}


private func greedyWrappedLines(
    _ text: String,
    columnWidth: CGFloat,
    measure: (String) -> CGFloat
) -> [String] {
    var lines: [String] = []
    for paragraph in text.split(whereSeparator: { $0.isNewline }) {
        let words = paragraph.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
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
    }
    return lines
}

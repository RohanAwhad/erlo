import AppKit
import XCTest

@testable import Echo

/// Offline T-001…T-004 and T-007 of the INT-022 palette contract: constants, composites, ratios,
/// the gradient, offscreen waveform pixels and the every-backdrop warm-surface proof.
/// No screen, TCC, microphone, network or clipboard operation is used.
final class RecordingHudPaletteTests: OfflineTestCase {
    func testPaletteHexTableMatchesContract() async throws {
        try await MainActor.run {
            let entries: [(name: String, palette: RGB8, expected: RGB8, alpha: CGFloat)] = [
                ("smokedGlassTint", RecordingHudPalette.smokedGlassTint, RGB8(0x40, 0x2A, 0x10),
                 RecordingHudPalette.smokedGlassTintAlpha),
                ("emberDot", RecordingHudPalette.emberDot, RGB8(0xE8, 0x6A, 0x1F), 1),
                ("waveformAmber", RecordingHudPalette.waveformAmber, RGB8(0xEE, 0x97, 0x33), 1),
                ("waveformAmberHoney", RecordingHudPalette.waveformAmberHoney, RGB8(0xF4, 0xB4, 0x5A), 1),
                ("waveformHoney", RecordingHudPalette.waveformHoney, RGB8(0xF8, 0xD9, 0x8C), 1),
                ("primaryText", RecordingHudPalette.primaryText, RGB8(0xF7, 0xE9, 0xD2), 1),
                ("secondaryText", RecordingHudPalette.secondaryText, RGB8(0xD2, 0xB5, 0x8A), 1),
                ("chipFill", RecordingHudPalette.chipFill, RGB8(0x4A, 0x35, 0x24), RecordingHudPalette.chipFillAlpha),
            ]
            XCTAssertEqual(entries.count, 8, "the palette table has exactly eight entries")
            for entry in entries {
                XCTAssertEqual(entry.palette, entry.expected, "\(entry.name) exact 8-bit value")
                XCTAssertEqual(entry.palette.hex, entry.expected.hex, "\(entry.name) hex")
                let color = RecordingHudPalette.color(entry.palette, alpha: entry.alpha)
                XCTAssertEqual(color.type, .componentBased, "\(entry.name) is an explicit component colour")
                XCTAssertEqual(color.colorSpace, NSColorSpace.sRGB,
                               "\(entry.name) is sRGB, not a system dynamic colour")
                XCTAssertEqual(color.alphaComponent, entry.alpha, accuracy: 0.0005, "\(entry.name) alpha")
                XCTAssertEqual(try paletteRGB8(color), entry.palette,
                               "\(entry.name) resolves to its authored 8-bit value")
            }
            XCTAssertEqual(RecordingHudPalette.smokedGlassTint.hex, 0x402A10)
            XCTAssertEqual(RecordingHudPalette.smokedGlassTintAlpha, 0.97, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.chipFillAlpha, 0.62, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.warmHueLowerBound, 18)
            XCTAssertEqual(RecordingHudPalette.warmHueUpperBound, 55)
            XCTAssertEqual(RecordingHudPalette.surfaceHueMargin, 2.0)
            XCTAssertEqual(RecordingHudPalette.surfaceBrightnessLimit, 0.35)
            XCTAssertEqual(RecordingHudPalette.channelLimit, 0xF8)
        }
    }

    func testWarmPredicateAcceptsPaletteAndRejectsProhibitedFamilies() async throws {
        try await MainActor.run {
            let palette: [(String, RGB8)] = [
                ("smokedGlassTint", RecordingHudPalette.smokedGlassTint),
                ("emberDot", RecordingHudPalette.emberDot),
                ("waveformAmber", RecordingHudPalette.waveformAmber),
                ("waveformAmberHoney", RecordingHudPalette.waveformAmberHoney),
                ("waveformHoney", RecordingHudPalette.waveformHoney),
                ("primaryText", RecordingHudPalette.primaryText),
                ("secondaryText", RecordingHudPalette.secondaryText),
                ("chipFill", RecordingHudPalette.chipFill),
            ]
            let tint = RecordingHudPalette.smokedGlassTint
            let chip = RecordingHudPalette.chipFill
            let white = RGB8(0xFF, 0xFF, 0xFF)
            let black = RGB8(0x00, 0x00, 0x00)
            let glassWhite = RecordingHudPalette.composite(tint, alpha: 0.97, over: white)
            let glassBlack = RecordingHudPalette.composite(tint, alpha: 0.97, over: black)
            let composites: [(String, RGB8)] = [
                ("glass over white", glassWhite),
                ("glass over black", glassBlack),
                ("chip over white", RecordingHudPalette.composite(chip, alpha: 0.62, over: glassWhite)),
                ("chip over black", RecordingHudPalette.composite(chip, alpha: 0.62, over: glassBlack)),
            ]
            let gridGlass = backdropGrid().map { RecordingHudPalette.composite(tint, alpha: 0.97, over: $0) }
            let gridChips = gridGlass.map { RecordingHudPalette.composite(chip, alpha: 0.62, over: $0) }
            let samples = try (0...100).map {
                try paletteRGB8(RecordingHudPalette.waveformColor(at: CGFloat($0) / 100))
            }

            for (name, rgb) in palette + composites {
                XCTAssertTrue(RecordingHudPalette.isWarm(rgb), "\(name) is warm")
            }
            XCTAssertEqual(gridGlass.filter { !RecordingHudPalette.isWarm($0) }, [],
                           "every glass composite over the T-007 backdrop grid is warm")
            XCTAssertEqual(gridChips.filter { !RecordingHudPalette.isWarm($0) }, [],
                           "every chip composite over the T-007 backdrop grid is warm")
            XCTAssertEqual(samples.filter { !RecordingHudPalette.isWarm($0) }, [],
                           "all 101 waveform samples are warm")

            XCTAssertTrue(RecordingHudPalette.isLowBrightness(tint), "the tint is an area fill")
            XCTAssertTrue(RecordingHudPalette.isLowBrightness(chip), "the chip fill is an area fill")
            for (name, rgb) in composites {
                XCTAssertTrue(RecordingHudPalette.isLowBrightness(rgb), "\(name) is low brightness")
            }
            XCTAssertEqual((gridGlass + gridChips).filter { !RecordingHudPalette.isLowBrightness($0) }, [],
                           "every glass and chip composite over every backdrop stays low brightness")
            XCTAssertTrue(RecordingHudPalette.isLowBrightness(RGB8(0x59, 0x59, 0x59)),
                          "max channel 89 is exactly at the inclusive area-fill brightness limit (MR1-001)")
            XCTAssertFalse(RecordingHudPalette.isLowBrightness(RGB8(0x5A, 0x5A, 0x5A)),
                           "max channel 90 exceeds the area-fill brightness limit (MR1-001)")

            let prohibited: [(String, RGB8)] = [
                ("#FF0000 red", RGB8(0xFF, 0x00, 0x00)),
                ("#FF3B30 system red family", RGB8(0xFF, 0x3B, 0x30)),
                ("#0000FF blue", RGB8(0x00, 0x00, 0xFF)),
                ("#008080 teal", RGB8(0x00, 0x80, 0x80)),
                ("#800080 purple", RGB8(0x80, 0x00, 0x80)),
                ("#808080 neutral gray", RGB8(0x80, 0x80, 0x80)),
                ("#FFFFFF white", RGB8(0xFF, 0xFF, 0xFF)),
            ]
            for (name, rgb) in prohibited {
                XCTAssertFalse(RecordingHudPalette.isWarm(rgb), "\(name) is rejected")
            }
            XCTAssertEqual(RecordingHudPalette.hue(of: RGB8(0x80, 0x80, 0x80)), 0,
                           "an achromatic colour has hue 0 by definition and fails the band")

            let hueOnly = RGB8(0x17, 0x07, 0x02)
            XCTAssertFalse(RecordingHudPalette.isWarm(hueOnly), "#170702 fails the hue rule only")
            XCTAssertEqual(RecordingHudPalette.hue(of: hueOnly), 14.2857, accuracy: 0.0005)
            XCTAssertTrue(hueOnly.red > hueOnly.green && hueOnly.green > hueOnly.blue,
                          "#170702 passes the channel-order rule")
            XCTAssertLessThanOrEqual(max(hueOnly.red, hueOnly.green, hueOnly.blue), RecordingHudPalette.channelLimit,
                                     "#170702 passes the channel bound")
            XCTAssertTrue(RecordingHudPalette.isLowBrightness(hueOnly), "#170702 passes area brightness")

            let brightnessOnly = RGB8(0xE8, 0xC0, 0x80)
            XCTAssertTrue(RecordingHudPalette.isWarm(brightnessOnly),
                          "#E8C080 passes hue, order and the channel bound")
            XCTAssertEqual(RecordingHudPalette.hue(of: brightnessOnly), 36.9231, accuracy: 0.0005)
            XCTAssertTrue(brightnessOnly.red > brightnessOnly.green && brightnessOnly.green > brightnessOnly.blue)
            XCTAssertLessThanOrEqual(max(brightnessOnly.red, brightnessOnly.green, brightnessOnly.blue),
                                     RecordingHudPalette.channelLimit)
            XCTAssertFalse(RecordingHudPalette.isLowBrightness(brightnessOnly),
                           "#E8C080 fails area brightness only")

            let lowerEdge = RGB8(240, 72, 0)
            let upperEdge = RGB8(240, 220, 0)
            XCTAssertEqual(RecordingHudPalette.hue(of: lowerEdge), 18, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.hue(of: upperEdge), 55, accuracy: 0.0005)
            XCTAssertTrue(RecordingHudPalette.isWarm(lowerEdge),
                          "a hue of exactly 18° is inside the inclusive warm band (MR1-002)")
            XCTAssertTrue(RecordingHudPalette.isWarm(upperEdge),
                          "a hue of exactly 55° is inside the inclusive warm band (MR1-002)")
            let belowLower = RGB8(245, 73, 0)
            let aboveUpper = RGB8(245, 225, 0)
            XCTAssertEqual(RecordingHudPalette.hue(of: belowLower), 17.9, accuracy: 0.05,
                           "≈17.9°, just below the band")
            XCTAssertEqual(RecordingHudPalette.hue(of: aboveUpper), 55.1, accuracy: 0.05,
                           "≈55.1°, just above the band")
            for probe in [belowLower, aboveUpper] {
                XCTAssertTrue(probe.red > probe.green && probe.green > probe.blue,
                              "the just-outside hue probes pass the channel-order rule")
                XCTAssertLessThanOrEqual(max(probe.red, probe.green, probe.blue),
                                         RecordingHudPalette.channelLimit,
                                         "the just-outside hue probes pass the channel bound")
            }
            XCTAssertFalse(RecordingHudPalette.isWarm(belowLower), "just below 18° is rejected (MR1-002)")
            XCTAssertFalse(RecordingHudPalette.isWarm(aboveUpper), "just above 55° is rejected (MR1-002)")

            let channelOnly = RGB8(0xFF, 0xF0, 0xE0)
            XCTAssertFalse(RecordingHudPalette.isWarm(channelOnly), "#FFF0E0 fails the channel bound only")
            XCTAssertEqual(RecordingHudPalette.hue(of: channelOnly), 30.9677, accuracy: 0.0005)
            XCTAssertTrue(channelOnly.red > channelOnly.green && channelOnly.green > channelOnly.blue,
                          "#FFF0E0 passes the channel-order rule")
            XCTAssertGreaterThan(max(channelOnly.red, channelOnly.green, channelOnly.blue),
                                 RecordingHudPalette.channelLimit)

            let warmValues = palette.map { $0.1 } + composites.map { $0.1 } + gridGlass + samples
            let orderViolations = warmValues.filter { rgb in
                let degrees = RecordingHudPalette.hue(of: rgb)
                let inBand = degrees >= RecordingHudPalette.warmHueLowerBound
                    && degrees <= RecordingHudPalette.warmHueUpperBound
                return inBand && !(rgb.red > rgb.green && rgb.green > rgb.blue)
            }
            XCTAssertEqual(orderViolations, [],
                           "strict R > G > B is implied by the hue band, so the order rule has no isolating failure")
        }
    }

    func testSurfaceAndChipCompositeHexesMatchModel() async throws {
        try await MainActor.run {
            let tint = RecordingHudPalette.smokedGlassTint
            let chip = RecordingHudPalette.chipFill
            let white = RGB8(0xFF, 0xFF, 0xFF)
            let black = RGB8(0x00, 0x00, 0x00)
            let glassWhite = RecordingHudPalette.composite(tint, alpha: 0.97, over: white)
            let glassBlack = RecordingHudPalette.composite(tint, alpha: 0.97, over: black)
            let chipWhite = RecordingHudPalette.composite(chip, alpha: 0.62, over: glassWhite)
            let chipBlack = RecordingHudPalette.composite(chip, alpha: 0.62, over: glassBlack)

            XCTAssertEqual(glassWhite, RGB8(0x46, 0x30, 0x17), "tint 0.97 over #FFFFFF")
            XCTAssertEqual(glassBlack, RGB8(0x3E, 0x29, 0x10), "tint 0.97 over #000000")
            XCTAssertEqual(chipWhite, RGB8(0x48, 0x33, 0x1F), "chip 0.62 over glass-over-white")
            XCTAssertEqual(chipBlack, RGB8(0x45, 0x30, 0x1C), "chip 0.62 over glass-over-black")
            XCTAssertEqual(glassWhite.hex, 0x463017)
            XCTAssertEqual(glassBlack.hex, 0x3E2910)
            XCTAssertEqual(chipWhite.hex, 0x48331F)
            XCTAssertEqual(chipBlack.hex, 0x45301C)

            XCTAssertEqual(RecordingHudPalette.relativeLuminance(glassWhite), 0.034779, accuracy: 0.0000005)
            XCTAssertEqual(RecordingHudPalette.relativeLuminance(glassBlack), 0.026474, accuracy: 0.0000005)
            XCTAssertEqual(RecordingHudPalette.relativeLuminance(chipWhite), 0.038443, accuracy: 0.0000005)
            XCTAssertEqual(RecordingHudPalette.relativeLuminance(chipBlack), 0.034630, accuracy: 0.0000005)

            XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: 2, over: black),
                           RecordingHudPalette.composite(tint, alpha: 1, over: black), "alpha clamps to 1")
            XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: -1, over: black), black, "alpha clamps to 0")
            XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: .nan, over: black), black,
                           "a non-finite alpha maps to 0")
            XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: .infinity, over: black), black,
                           "a non-finite alpha maps to 0")
            XCTAssertEqual(RecordingHudPalette.composite(RGB8(1, 1, 1), alpha: 0.5, over: black), RGB8(1, 1, 1),
                           "halves round away from zero")
            XCTAssertEqual(RecordingHudPalette.composite(RGB8(3, 3, 3), alpha: 0.5, over: black), RGB8(2, 2, 2),
                           "halves round away from zero")
            XCTAssertEqual(RecordingHudPalette.color(tint, alpha: 2).alphaComponent, 1)
            XCTAssertEqual(RecordingHudPalette.color(tint, alpha: -1).alphaComponent, 0)
            XCTAssertEqual(RecordingHudPalette.color(tint, alpha: .nan).alphaComponent, 0)
        }
    }

    func testContrastRatiosMatchPublishedValuesAndThresholds() async throws {
        try await MainActor.run {
            let tint = RecordingHudPalette.smokedGlassTint
            let chip = RecordingHudPalette.chipFill
            let white = RGB8(0xFF, 0xFF, 0xFF)
            let black = RGB8(0x00, 0x00, 0x00)
            let glassWhite = RecordingHudPalette.composite(tint, alpha: 0.97, over: white)
            let glassBlack = RecordingHudPalette.composite(tint, alpha: 0.97, over: black)
            let chipWhite = RecordingHudPalette.composite(chip, alpha: 0.62, over: glassWhite)
            let chipBlack = RecordingHudPalette.composite(chip, alpha: 0.62, over: glassBlack)
            let rows: [(name: String, foreground: RGB8, background: RGB8, published: Double, threshold: Double)] = [
                ("primary over glass-white", RecordingHudPalette.primaryText, glassWhite, 10.3452, 7),
                ("primary over glass-black", RecordingHudPalette.primaryText, glassBlack, 11.4686, 7),
                ("secondary over glass-white", RecordingHudPalette.secondaryText, glassWhite, 6.3205, 4.5),
                ("secondary over glass-black", RecordingHudPalette.secondaryText, glassBlack, 7.0069, 4.5),
                ("chip text over chip-white", RecordingHudPalette.primaryText, chipWhite, 9.9166, 4.5),
                ("chip text over chip-black", RecordingHudPalette.primaryText, chipBlack, 10.3634, 4.5),
                ("ember over glass-white", RecordingHudPalette.emberDot, glassWhite, 3.8409, 3),
                ("ember over glass-black", RecordingHudPalette.emberDot, glassBlack, 4.2580, 3),
                ("amber over glass-white", RecordingHudPalette.waveformAmber, glassWhite, 5.3727, 3),
                ("amber over glass-black", RecordingHudPalette.waveformAmber, glassBlack, 5.9562, 3),
                ("amber-honey over glass-white", RecordingHudPalette.waveformAmberHoney, glassWhite, 6.7958, 3),
                ("amber-honey over glass-black", RecordingHudPalette.waveformAmberHoney, glassBlack, 7.5338, 3),
                ("honey over glass-white", RecordingHudPalette.waveformHoney, glassWhite, 9.0206, 3),
                ("honey over glass-black", RecordingHudPalette.waveformHoney, glassBlack, 10.0002, 3),
            ]
            XCTAssertEqual(rows.count, 14, "all fourteen published ratios are asserted")
            for row in rows {
                let ratio = RecordingHudPalette.contrastRatio(row.foreground, row.background)
                XCTAssertEqual(ratio, row.published, accuracy: 0.0005, row.name)
                XCTAssertGreaterThanOrEqual(ratio, row.threshold, row.name)
                XCTAssertEqual(RecordingHudPalette.contrastRatio(row.background, row.foreground), ratio,
                               accuracy: 0.0000001, "\(row.name) contrast is symmetric")
            }
            XCTAssertEqual(RecordingHudPalette.contrastRatio(black, white), 21, accuracy: 0.0005,
                           "black/white sanity is 21:1")
        }
    }

    func testWaveformGradientStopsClampAndRemainWarm() async throws {
        try await MainActor.run {
            let amber = RecordingHudPalette.waveformAmber
            let amberHoney = RecordingHudPalette.waveformAmberHoney
            let honey = RecordingHudPalette.waveformHoney
            XCTAssertEqual(try paletteRGB8(RecordingHudPalette.waveformColor(at: 0)), amber)
            XCTAssertEqual(try paletteRGB8(RecordingHudPalette.waveformColor(at: 0.5)), amberHoney)
            XCTAssertEqual(try paletteRGB8(RecordingHudPalette.waveformColor(at: 1)), honey)
            XCTAssertEqual(try paletteRGB8(RecordingHudPalette.waveformColor(at: -1)), amber,
                           "a fraction below 0 clamps to the 0.0 stop")
            XCTAssertEqual(try paletteRGB8(RecordingHudPalette.waveformColor(at: .nan)), amber,
                           "a non-finite fraction maps to the 0.0 stop")
            XCTAssertEqual(try paletteRGB8(RecordingHudPalette.waveformColor(at: 2)), honey,
                           "a fraction above 1 clamps to the 1.0 stop")

            let samples = try (0...100).map {
                try paletteRGB8(RecordingHudPalette.waveformColor(at: CGFloat($0) / 100))
            }
            XCTAssertEqual(samples.count, 101)
            XCTAssertEqual(samples.filter { !RecordingHudPalette.isWarm($0) }, [],
                           "all 101 gradient samples are warm")
            XCTAssertTrue(samples.allSatisfy { $0.red > $0.green && $0.green > $0.blue },
                          "no gradient sample is blue dominant")
            let hues = samples.map { RecordingHudPalette.hue(of: $0) }
            XCTAssertEqual(try XCTUnwrap(hues.min()), 32.09, accuracy: 0.005)
            XCTAssertEqual(try XCTUnwrap(hues.max()), 42.78, accuracy: 0.005)
            XCTAssertEqual(try XCTUnwrap(samples.map { max($0.red, $0.green, $0.blue) }.max()), 248,
                           "the honey stop reaches the channel limit")
            for index in 1..<samples.count {
                XCTAssertLessThanOrEqual(samples[index - 1].red, samples[index].red)
                XCTAssertLessThanOrEqual(samples[index - 1].green, samples[index].green)
                XCTAssertLessThanOrEqual(samples[index - 1].blue, samples[index].blue)
            }
            XCTAssertEqual(samples[0].red, samples[1].red,
                           "byte rounding is non-decreasing, not strictly increasing")
            XCTAssertNotEqual(samples[0], samples[1])

            let tint = RecordingHudPalette.smokedGlassTint
            let glassWhite = RecordingHudPalette.composite(tint, alpha: 0.97, over: RGB8(0xFF, 0xFF, 0xFF))
            let glassBlack = RecordingHudPalette.composite(tint, alpha: 0.97, over: RGB8(0x00, 0x00, 0x00))
            XCTAssertEqual(RecordingHudPalette.contrastRatio(amber, glassWhite), 5.3727, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.contrastRatio(amber, glassBlack), 5.9562, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.contrastRatio(amberHoney, glassWhite), 6.7958, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.contrastRatio(amberHoney, glassBlack), 7.5338, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.contrastRatio(honey, glassWhite), 9.0206, accuracy: 0.0005)
            XCTAssertEqual(RecordingHudPalette.contrastRatio(honey, glassBlack), 10.0002, accuracy: 0.0005)
        }
    }

    func testWaveformDrawsPalettePixelsOffscreen() async throws {
        try await MainActor.run {
            XCTAssertEqual(RecordingMeter.historyLimit, 40)
            let bitmap = try waveformBitmap(levels: Array(repeating: 1, count: 40))
            XCTAssertEqual(bitmap.pixelsWide, 400)
            XCTAssertEqual(bitmap.pixelsHigh, 48)
            XCTAssertEqual(bitmap.colorSpace, NSColorSpace.deviceRGB)
            XCTAssertEqual(bitmap.bitsPerSample, 8)
            XCTAssertEqual(bitmap.samplesPerPixel, 4)

            for index in 0..<40 {
                let pixel = try XCTUnwrap(bitmap.colorAt(x: index * 10 + 5, y: 24), "bar \(index) centre")
                XCTAssertEqual(pixel.alphaComponent, 1, "bar \(index) centre is opaque")
                let actual = pixelRGB8(pixel)
                let expected = try paletteRGB8(RecordingHudPalette.waveformColor(at: CGFloat(index) / 39))
                XCTAssertLessThanOrEqual(abs(Int(actual.red) - Int(expected.red)), 1, "bar \(index) red")
                XCTAssertLessThanOrEqual(abs(Int(actual.green) - Int(expected.green)), 1, "bar \(index) green")
                XCTAssertLessThanOrEqual(abs(Int(actual.blue) - Int(expected.blue)), 1, "bar \(index) blue")
            }
            for index in 0..<39 {
                let gap = try XCTUnwrap(bitmap.colorAt(x: index * 10 + 10, y: 24), "gap \(index)")
                XCTAssertEqual(gap.alphaComponent, 0, "the inter-bar gap after bar \(index) stays cleared")
            }

            var notWarm: [String] = []
            var blueDominant: [String] = []
            for y in 0..<48 {
                for x in 0..<400 {
                    guard let pixel = bitmap.colorAt(x: x, y: y) else { continue }
                    let rgb = pixelRGB8(pixel)
                    if pixel.alphaComponent == 1, !RecordingHudPalette.isWarm(rgb) {
                        notWarm.append("(\(x),\(y))=\(rgb.hex)")
                    }
                    if rgb.blue > rgb.red || rgb.blue > rgb.green {
                        blueDominant.append("(\(x),\(y))=\(rgb.hex)")
                    }
                }
            }
            XCTAssertEqual(notWarm, [], "every fully opaque pixel is warm")
            XCTAssertEqual(blueDominant, [], "no pixel has a blue-dominant channel")
        }
    }

    func testEmptyLevelsDrawFortyPaletteBaselineBars() async throws {
        try await MainActor.run {
            let bitmap = try waveformBitmap(levels: [])
            for index in 0..<40 {
                let pixel = try XCTUnwrap(bitmap.colorAt(x: index * 10 + 5, y: 24), "baseline bar \(index) centre")
                XCTAssertEqual(pixel.alphaComponent, 1, "baseline bar \(index) is opaque at the mid-line")
                let actual = pixelRGB8(pixel)
                let expected = try paletteRGB8(RecordingHudPalette.waveformColor(at: CGFloat(index) / 39))
                XCTAssertLessThanOrEqual(abs(Int(actual.red) - Int(expected.red)), 1, "baseline bar \(index) red")
                XCTAssertLessThanOrEqual(abs(Int(actual.green) - Int(expected.green)), 1, "baseline bar \(index) green")
                XCTAssertLessThanOrEqual(abs(Int(actual.blue) - Int(expected.blue)), 1, "baseline bar \(index) blue")
            }
            var runs = 0
            var insideBar = false
            for x in 0..<400 {
                let pixel = try XCTUnwrap(bitmap.colorAt(x: x, y: 24))
                let opaque = pixel.alphaComponent > 0
                if opaque && !insideBar { runs += 1 }
                insideBar = opaque
            }
            XCTAssertEqual(runs, 40, "exactly forty baseline bars are drawn, with no extra bars")
        }
    }

    func testSurfaceStaysWarmOverEveryBackdrop() async throws {
        try await MainActor.run {
            let tint = RecordingHudPalette.smokedGlassTint
            let chip = RecordingHudPalette.chipFill
            let backdrops = backdropGrid()
            XCTAssertEqual(backdrops.count, 4096, "the deterministic backdrop grid is 16^3 points")
            var glassViolations: [String] = []
            var chipViolations: [String] = []
            var glassMinHue = Double.infinity
            var glassMaxHue = -Double.infinity
            var glassMinRGB = tint
            var glassMaxRGB = tint
            var glassMaxChannel = 0
            var glassMinRedGreen = 255
            var glassMinGreenBlue = 255
            var chipMinHue = Double.infinity
            var chipMaxHue = -Double.infinity
            var chipMaxChannel = 0
            var chipMinRedGreen = 255
            var chipMinGreenBlue = 255
            let lower = RecordingHudPalette.warmHueLowerBound + RecordingHudPalette.surfaceHueMargin
            let upper = RecordingHudPalette.warmHueUpperBound - RecordingHudPalette.surfaceHueMargin

            for backdrop in backdrops {
                let glass = RecordingHudPalette.composite(tint, alpha: 0.97, over: backdrop)
                let glassHue = RecordingHudPalette.hue(of: glass)
                let glassChannel = max(glass.red, glass.green, glass.blue)
                if glassHue < glassMinHue {
                    glassMinHue = glassHue
                    glassMinRGB = glass
                }
                if glassHue > glassMaxHue {
                    glassMaxHue = glassHue
                    glassMaxRGB = glass
                }
                glassMaxChannel = max(glassMaxChannel, Int(glassChannel))
                glassMinRedGreen = min(glassMinRedGreen, Int(glass.red) - Int(glass.green))
                glassMinGreenBlue = min(glassMinGreenBlue, Int(glass.green) - Int(glass.blue))
                if glassHue < lower || glassHue > upper
                    || !(glass.red > glass.green && glass.green > glass.blue)
                    || glassChannel > 89 || glassChannel > RecordingHudPalette.channelLimit
                    || !RecordingHudPalette.isWarm(glass) || !RecordingHudPalette.isLowBrightness(glass) {
                    glassViolations.append("\(backdrop.hex)->\(glass.hex)")
                }

                let chipComposite = RecordingHudPalette.composite(chip, alpha: 0.62, over: glass)
                let chipHue = RecordingHudPalette.hue(of: chipComposite)
                let chipChannel = max(chipComposite.red, chipComposite.green, chipComposite.blue)
                chipMinHue = min(chipMinHue, chipHue)
                chipMaxHue = max(chipMaxHue, chipHue)
                chipMaxChannel = max(chipMaxChannel, Int(chipChannel))
                chipMinRedGreen = min(chipMinRedGreen, Int(chipComposite.red) - Int(chipComposite.green))
                chipMinGreenBlue = min(chipMinGreenBlue, Int(chipComposite.green) - Int(chipComposite.blue))
                if chipHue < lower || chipHue > upper
                    || !(chipComposite.red > chipComposite.green && chipComposite.green > chipComposite.blue)
                    || chipChannel > 89 || chipChannel > RecordingHudPalette.channelLimit
                    || !RecordingHudPalette.isWarm(chipComposite)
                    || !RecordingHudPalette.isLowBrightness(chipComposite) {
                    chipViolations.append("\(backdrop.hex)->\(chipComposite.hex)")
                }
            }

            XCTAssertEqual(glassViolations, [],
                           "every glass composite over every backdrop satisfies the warm surface predicate")
            XCTAssertEqual(chipViolations, [],
                           "every chip composite over every backdrop satisfies the warm surface predicate")
            XCTAssertEqual(glassMinHue, 22.9787, accuracy: 0.0005)
            XCTAssertEqual(glassMinRGB, RGB8(0x46, 0x29, 0x17), "minimum-hue glass composite")
            XCTAssertEqual(glassMaxHue, 41.7391, accuracy: 0.0005)
            XCTAssertEqual(glassMaxRGB, RGB8(0x3E, 0x30, 0x10), "maximum-hue glass composite")
            XCTAssertEqual(chipMinHue, 24.8780, accuracy: 0.0005)
            XCTAssertEqual(chipMaxHue, 33.6585, accuracy: 0.0005)
            XCTAssertEqual(glassMaxChannel, 70)
            XCTAssertEqual(chipMaxChannel, 72)
            XCTAssertEqual(glassMinRedGreen, 14)
            XCTAssertEqual(glassMinGreenBlue, 18)
            XCTAssertEqual(chipMinRedGreen, 18)
            XCTAssertEqual(chipMinGreenBlue, 17)

            XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: 0.97, over: RGB8(0xFF, 0x00, 0xFF)),
                           RGB8(0x46, 0x29, 0x17), "backdrop (255, 0, 255)")
            XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: 0.97, over: RGB8(0x00, 0xFF, 0x00)),
                           RGB8(0x3E, 0x30, 0x10), "backdrop (0, 255, 0)")
            let corners: [(backdrop: RGB8, hex: UInt32)] = [
                (RGB8(0x00, 0x00, 0x00), 0x3E2910),
                (RGB8(0x00, 0x00, 0xFF), 0x3E2917),
                (RGB8(0x00, 0xFF, 0x00), 0x3E3010),
                (RGB8(0x00, 0xFF, 0xFF), 0x3E3017),
                (RGB8(0xFF, 0x00, 0x00), 0x462910),
                (RGB8(0xFF, 0x00, 0xFF), 0x462917),
                (RGB8(0xFF, 0xFF, 0x00), 0x463010),
                (RGB8(0xFF, 0xFF, 0xFF), 0x463017),
            ]
            XCTAssertEqual(Set(corners.map { $0.hex }).count, 8)
            for corner in corners {
                XCTAssertTrue(backdrops.contains(corner.backdrop), "the grid includes every corner")
                XCTAssertEqual(RecordingHudPalette.composite(tint, alpha: 0.97, over: corner.backdrop).hex, corner.hex,
                               "glass corner from \(corner.backdrop.hex)")
            }
        }
    }

    func testHudAppliesPaletteToEveryColorSite() async throws {
        try await MainActor.run {
            let hud = RecordingHudController(show: { _ in }, hide: { _ in })
            let background = try XCTUnwrap(hud.panel.contentView as? NSVisualEffectView)
            XCTAssertEqual(background.material, .hudWindow)
            XCTAssertEqual(background.blendingMode, .behindWindow)
            XCTAssertEqual(background.state, .active)
            XCTAssertEqual(background.layer?.cornerRadius, 14)
            XCTAssertEqual(background.identifier?.rawValue, "recording-hud")
            XCTAssertEqual(background.appearance?.name, .darkAqua)
            XCTAssertEqual(background.effectiveAppearance.name, .darkAqua)

            let tints = hudDescendants(background).compactMap { $0 as? RecordingHudGlassTintView }
            XCTAssertEqual(tints.count, 1, "exactly one passive glass tint view")
            let tint = try XCTUnwrap(tints.first)
            let tintColor = try layerColor(tint.layer)
            XCTAssertEqual(tintColor.type, .componentBased, "the tint is not a system colour")
            try assertPaletteColor(tintColor, RecordingHudPalette.smokedGlassTint,
                                   alpha: RecordingHudPalette.smokedGlassTintAlpha, "glass tint")

            let listening: NSTextField = try XCTUnwrap(hudView("recording-listening", in: background) as? NSTextField)
            XCTAssertEqual(listening.stringValue, "● Listening…")
            let title = listening.attributedStringValue
            XCTAssertEqual(title.string, "● Listening…")
            let dot = try XCTUnwrap(title.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor)
            XCTAssertEqual(dot.type, .componentBased, "the dot is not a system colour")
            XCTAssertEqual(try paletteRGB8(dot), RecordingHudPalette.emberDot, "the ● glyph is ember")
            for index in 1..<title.length {
                let color = try XCTUnwrap(title.attribute(.foregroundColor, at: index, effectiveRange: nil) as? NSColor)
                XCTAssertEqual(try paletteRGB8(color), RecordingHudPalette.primaryText,
                               "title character \(index) is primary text")
            }

            let timer: NSTextField = try XCTUnwrap(hudView("recording-elapsed", in: background) as? NSTextField)
            let timerColor = try XCTUnwrap(timer.textColor)
            XCTAssertEqual(timerColor.type, .componentBased, "the timer is not a system colour")
            XCTAssertEqual(try paletteRGB8(timerColor), RecordingHudPalette.secondaryText)
            let hint: NSTextField = try XCTUnwrap(hudView("recording-release-hint", in: background) as? NSTextField)
            let hintColor = try XCTUnwrap(hint.textColor)
            XCTAssertEqual(hintColor.type, .componentBased, "the hint is not a system colour")
            XCTAssertEqual(try paletteRGB8(hintColor), RecordingHudPalette.secondaryText)
            let engine: NSTextField = try XCTUnwrap(hudView("recording-engine", in: background) as? NSTextField)
            let engineColor = try XCTUnwrap(engine.textColor)
            XCTAssertEqual(engineColor.type, .componentBased, "the engine label is not a system colour")
            XCTAssertEqual(try paletteRGB8(engineColor), RecordingHudPalette.primaryText)

            let chip = try XCTUnwrap(engine.superview, "the engine label lives in the chip")
            let chipColor = try layerColor(chip.layer)
            XCTAssertEqual(chipColor.type, .componentBased, "the chip fill is not a system colour")
            try assertPaletteColor(chipColor, RecordingHudPalette.chipFill,
                                   alpha: RecordingHudPalette.chipFillAlpha, "engine-chip fill")

            // Every site above is pinned to an explicit sRGB palette value, so none resolves to a system colour.
        }
    }

    func testHudPinsDarkAppearanceInBothSystemAppearances() async throws {
        try await MainActor.run {
            let app = NSApplication.shared
            let previous = app.appearance
            defer { app.appearance = previous }
            for host in [NSAppearance.Name.aqua, .darkAqua] {
                app.appearance = NSAppearance(named: host)
                XCTAssertEqual(app.appearance?.name, host)
                XCTAssertEqual(NSView().effectiveAppearance.name, host,
                               "the host appearance is applied to an unpinned view")
                let hud = RecordingHudController(show: { _ in }, hide: { _ in })
                let background = try XCTUnwrap(hud.panel.contentView as? NSVisualEffectView)
                XCTAssertEqual(background.appearance?.name, .darkAqua,
                               "the effect view is pinned under \(host.rawValue)")
                XCTAssertEqual(background.effectiveAppearance.name, .darkAqua,
                               "the effective appearance stays dark under \(host.rawValue)")

                let listening: NSTextField = try XCTUnwrap(
                    hudView("recording-listening", in: background) as? NSTextField)
                let title = listening.attributedStringValue
                let dot = try XCTUnwrap(title.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor)
                XCTAssertEqual(try paletteRGB8(dot), RecordingHudPalette.emberDot,
                               "the ember dot does not follow the host appearance")
                for index in 1..<title.length {
                    let color = try XCTUnwrap(
                        title.attribute(.foregroundColor, at: index, effectiveRange: nil) as? NSColor)
                    XCTAssertEqual(try paletteRGB8(color), RecordingHudPalette.primaryText,
                                   "title character \(index) is primary under \(host.rawValue)")
                }
                let tint = try XCTUnwrap(
                    hudDescendants(background).compactMap { $0 as? RecordingHudGlassTintView }.first)
                try assertPaletteColor(try layerColor(tint.layer), RecordingHudPalette.smokedGlassTint,
                                       alpha: RecordingHudPalette.smokedGlassTintAlpha,
                                       "the tint stays explicit under \(host.rawValue)")
            }
        }
    }

    func testHudKeepsGeometryControlsAndAccessibilityLabels() async throws {
        try await MainActor.run {
            XCTAssertEqual(RecordingHudController.hudFrame(in: NSRect(x: 0, y: 0, width: 1440, height: 875)),
                           NSRect(x: 505, y: 28, width: 430, height: 140))
            XCTAssertEqual(RecordingHudController.hudFrame(in: NSRect(x: 0, y: 0, width: 320, height: 200)),
                           NSRect(x: 0, y: 28, width: 320, height: 140))
            XCTAssertEqual(RecordingHudController.hudFrame(in: NSRect(x: 0, y: 0, width: 1440, height: 120)),
                           NSRect(x: 505, y: 0, width: 430, height: 120))

            var shown = 0
            let hud = RecordingHudController(show: { _ in shown += 1 }, hide: { _ in })
            let background = try XCTUnwrap(hud.panel.contentView as? NSVisualEffectView)
            XCTAssertEqual(background.frame.size, NSSize(width: 430, height: 140))
            XCTAssertTrue(hud.panel.styleMask.contains(.borderless))
            XCTAssertTrue(hud.panel.styleMask.contains(.nonactivatingPanel))
            XCTAssertTrue(hud.panel.isFloatingPanel)
            XCTAssertEqual(hud.panel.level, .floating)
            XCTAssertTrue(hud.panel.ignoresMouseEvents)
            XCTAssertFalse(hud.panel.hidesOnDeactivate)
            XCTAssertTrue(hud.panel.becomesKeyOnlyIfNeeded)
            XCTAssertFalse(hud.panel.isOpaque)
            XCTAssertEqual(hud.panel.backgroundColor, .clear)
            XCTAssertTrue(hud.panel.hasShadow)
            XCTAssertTrue(hud.panel.collectionBehavior.contains(.canJoinAllSpaces))
            XCTAssertTrue(hud.panel.collectionBehavior.contains(.fullScreenAuxiliary))

            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 875))
            XCTAssertEqual(hud.panel.frame, NSRect(x: 505, y: 28, width: 430, height: 140))
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 320, height: 200))
            XCTAssertEqual(hud.panel.frame, NSRect(x: 0, y: 28, width: 320, height: 140))
            hud.positionPanel(in: NSRect(x: 0, y: 0, width: 1440, height: 120))
            XCTAssertEqual(hud.panel.frame, NSRect(x: 505, y: 0, width: 430, height: 120))

            let nodes = hudDescendants(background)
            for identifier in ["recording-hud", "recording-listening", "recording-elapsed", "recording-engine",
                               "recording-release-hint", "recording-waveform",
                               "recording-transcript-preview"] {
                XCTAssertEqual(nodes.filter { $0.identifier?.rawValue == identifier }.count, 1, identifier)
            }
            XCTAssertEqual(nodes.compactMap { $0.identifier?.rawValue }.count, 7,
                           "the one additive preview identifier is present exactly once")
            let controls = nodes.compactMap { $0 as? NSControl }
            XCTAssertEqual(controls.count, 5, "the HUD has exactly the five labels as controls")
            XCTAssertTrue(controls.allSatisfy { $0 is NSTextField })
            XCTAssertTrue(nodes.compactMap { $0 as? NSButton }.isEmpty)
            XCTAssertTrue(nodes.compactMap { $0 as? NSSlider }.isEmpty)
            XCTAssertTrue(nodes.compactMap { $0 as? NSSecureTextField }.isEmpty)
            XCTAssertTrue(nodes.compactMap { $0 as? NSTextView }.isEmpty)

            let tint = try XCTUnwrap(background.subviews.compactMap { $0 as? RecordingHudGlassTintView }.first)
            XCTAssertNil(tint.identifier)
            XCTAssertNil(tint.accessibilityLabel())
            XCTAssertFalse(tint is NSControl)
            let tintIndex = try XCTUnwrap(background.subviews.firstIndex { $0 === tint })
            let stackIndex = try XCTUnwrap(background.subviews.firstIndex { $0 is NSStackView })
            XCTAssertLessThan(tintIndex, stackIndex, "the tint is added below the existing stack")

            let listening: NSTextField = try XCTUnwrap(hudView("recording-listening", in: background) as? NSTextField)
            let timer: NSTextField = try XCTUnwrap(hudView("recording-elapsed", in: background) as? NSTextField)
            let engine: NSTextField = try XCTUnwrap(hudView("recording-engine", in: background) as? NSTextField)
            let hint: NSTextField = try XCTUnwrap(hudView("recording-release-hint", in: background) as? NSTextField)
            let waveform: RecordingWaveformView = try XCTUnwrap(
                hudView("recording-waveform", in: background) as? RecordingWaveformView)

            XCTAssertEqual(listening.stringValue, "● Listening…")
            XCTAssertEqual(timer.stringValue, "0:00")
            XCTAssertEqual(engine.stringValue, "")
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
            XCTAssertNil(engine.toolTip)

            var projection = DictationProjection()
            let generation = UUID(), session = UUID()
            projection.replaceController(generation)
            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
                phase: .recording, elapsedSeconds: 65, normalizedLevel: 0.5,
                engineLabel: "Gemini · pinned-model", outcome: nil))
            hud.render(projection)
            XCTAssertEqual(shown, 1, "the injected show spy receives exactly one presentation")
            XCTAssertEqual(engine.toolTip, "Gemini · pinned-model")
            XCTAssertEqual(timer.stringValue, "1:05")
            if let screen = NSScreen.main ?? NSScreen.screens.first {
                XCTAssertEqual(hud.panel.frame, RecordingHudController.hudFrame(in: screen.visibleFrame),
                               "the screen-picking caller uses the pure placement helper")
            }

            projection.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
                phase: .recording, elapsedSeconds: 66, normalizedLevel: 0.5,
                engineLabel: "Gemini · pinned-model", outcome: nil,
                preview: LiveTranscriptPreview(
                    text: "one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty twentyone twentytwo twentythree twentyfour twentyfive twentysix twentyseven twentyeight twentynine thirty",
                    revision: 1
                )))
            hud.render(projection)
            let previewFrame = NSRect(x: 0, y: 0, width: 1440, height: 875)
            hud.positionPanel(in: previewFrame, previewLineCount: 3)
            hud.panel.contentView?.layoutSubtreeIfNeeded()
            let transcript = try XCTUnwrap(
                hudView("recording-transcript-preview", in: background) as? NSTextField)
            XCTAssertFalse(transcript.isHidden)
            XCTAssertEqual(transcript.accessibilityLabel(), "Live transcript preview")
            XCTAssertEqual(transcript.accessibilityValue() as? String, transcript.stringValue)
            XCTAssertTrue(transcript.stringValue.hasPrefix("…"))
            XCTAssertEqual(transcript.maximumNumberOfLines, 3)
            XCTAssertEqual(hud.panel.frame.width, 430)
            XCTAssertEqual(hud.panel.frame.height,
                           RecordingHudController.hudFrame(in: previewFrame, previewLineCount: 3).height)
            XCTAssertGreaterThan(hud.panel.frame.height, 140)
            XCTAssertEqual(waveform.frame.width, (430 - 32) * 0.25, accuracy: 1.5)
            XCTAssertEqual(transcript.alignmentRect(forFrame: transcript.frame).width,
                           (430 - 32) * 0.75 - RecordingHudController.transcriptGap, accuracy: 1.5)
            XCTAssertEqual(transcript.alignmentRect(forFrame: transcript.frame).minX - waveform.frame.maxX,
                           RecordingHudController.transcriptGap, accuracy: 1.5,
                           "there is a visible gap between the waveform and the transcript")
        }
    }
}

/// The deterministic 16-value backdrop grid of T-007: 0, 17, …, 238, 255, including all eight corners.
private func backdropGrid() -> [RGB8] {
    let values = (0...15).map { UInt8($0 * 17) }
    var grid: [RGB8] = []
    grid.reserveCapacity(values.count * values.count * values.count)
    for red in values {
        for green in values {
            for blue in values {
                grid.append(RGB8(red, green, blue))
            }
        }
    }
    return grid
}

/// The eight-bit value of a palette colour after conversion to sRGB.
@MainActor
private func paletteRGB8(_ color: NSColor) throws -> RGB8 {
    let converted = try XCTUnwrap(color.usingColorSpace(.sRGB), "colour converts to sRGB")
    func byte(_ value: CGFloat) -> UInt8 {
        UInt8((min(1, max(0, value)) * 255).rounded())
    }
    return RGB8(byte(converted.redComponent), byte(converted.greenComponent), byte(converted.blueComponent))
}

/// The eight-bit value of a `.deviceRGB` bitmap sample.
@MainActor
private func pixelRGB8(_ color: NSColor) -> RGB8 {
    func byte(_ value: CGFloat) -> UInt8 {
        UInt8((min(1, max(0, value)) * 255).rounded())
    }
    return RGB8(byte(color.redComponent), byte(color.greenComponent), byte(color.blueComponent))
}

/// Draws `RecordingWaveformView` into an explicitly cleared 400 x 48 `.deviceRGB` bitmap.
@MainActor
private func waveformBitmap(levels: [Float]) throws -> NSBitmapImageRep {
    let width = 400
    let height = 48
    let bitmap = try XCTUnwrap(NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), "400 x 48 device-RGB bitmap")
    bitmap.size = NSSize(width: width, height: height)
    let context = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: bitmap), "bitmap graphics context")
    let bounds = NSRect(x: 0, y: 0, width: width, height: height)
    let previous = NSGraphicsContext.current
    NSGraphicsContext.current = context
    defer { NSGraphicsContext.current = previous }
    NSGraphicsContext.current?.cgContext.clear(bounds)
    let view = RecordingWaveformView(frame: bounds)
    view.levels = levels
    view.draw(bounds)
    return bitmap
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

@MainActor
private func layerColor(_ layer: CALayer?) throws -> NSColor {
    let color = try XCTUnwrap(layer?.backgroundColor, "layer background colour")
    return try XCTUnwrap(NSColor(cgColor: color), "layer colour converts to NSColor")
}

@MainActor
private func assertPaletteColor(_ color: NSColor, _ rgb: RGB8, alpha: CGFloat,
                                _ message: String = "",
                                file: StaticString = #filePath, line: UInt = #line) throws {
    XCTAssertEqual(try paletteRGB8(color), rgb, message, file: file, line: line)
    let resolved = try XCTUnwrap(color.usingColorSpace(.sRGB), message, file: file, line: line)
    XCTAssertEqual(resolved.alphaComponent, alpha, accuracy: 0.001, message, file: file, line: line)
}

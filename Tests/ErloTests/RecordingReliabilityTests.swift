import AppKit
import AVFoundation
import XCTest

@testable import Erlo

@MainActor
final class RecordingReliabilityTests: OfflineTestCase {
    func testUninterruptedHoldsThroughRefreshAndRelease() async throws {
        let fixture = try MainPageFixture()
        defer { fixture.cleanup() }
        let runtime = fixture.makeRuntime()
        var shows = 0
        var hides = 0
        let hud = RecordingHudController(show: { _ in shows += 1 }, hide: { _ in hides += 1 })
        runtime.onRender = { hud.render($0.dictation) }
        await runtime.start()
        await runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.monitors.first)
        let input = HotkeyInputFixture(onKeyDown: monitor.down, onKeyUp: monitor.up, onCancel: monitor.cancel)
        for (index, seconds) in [1, 5, 30, 120, 600].enumerated() {
            let start = Double(index * 1_000)
            fixture.audio.configure { $0.time = start }
            try input.pressOption()
            await waitForState(runtime) { $0.dictation.recording != nil }
            let id = try XCTUnwrap(runtime.state.dictation.recording?.sessionID)
            await runtime.refresh()
            // Advance both the physical samples and the actor's independent monotonic clock.
            for second in 1...seconds {
                input.poll(second * 1_000 / 35 - (second - 1) * 1_000 / 35)
                guard input.events.last == "down" else { return XCTFail("Early release at \(second)s") }
                await fixture.audio.tick(time: start + Double(second), power: second == 1 ? nil : -12)
            }
            await waitForState(runtime) { $0.dictation.recording?.elapsedSeconds == Double(seconds) }
            XCTAssertEqual(runtime.state.dictation.recording?.sessionID, id)
            XCTAssertTrue(hud.isPresented)
            XCTAssertEqual(shows, index + 1)
            XCTAssertEqual(hides, index)
            XCTAssertEqual(fixture.audio.snapshot().stopCount, index)
            try input.releaseOption()
            input.poll(3)
            await runtime.finishKeyEvents()
            await waitForState(runtime) { $0.dictation.latest?.phase == .idle }
            XCTAssertEqual(hides, index + 1)
            XCTAssertEqual(fixture.audio.snapshot().transcribedFiles.count, index + 1)
            XCTAssertEqual(fixture.audio.snapshot().outputTexts.count, index + 1)
            XCTAssertEqual(runtime.state.history.entries.count, index + 1)
        }
        XCTAssertEqual(fixture.audio.snapshot().removedFiles.count, 5)
        ErloLogger.log("cases=01-04,24,31,69 simulated_holds_s=1,5,30,120,600 shows=\(shows) hides=\(hides)")
        await runtime.shutdown()
    }

    func testUnsidedSamplesAndTransientLossRecoverWithoutRelease() throws {
        for lost in [1, 3, 23] {
            let input = HotkeyInputFixture()
            try input.pressOption()
            input.keysDown = []
            input.poll(lost)
            input.keysDown = [58]
            input.poll(60)
            try input.send(.flagsChanged, code: 61, flags: [], appKit: true)
            input.poll(30)
            XCTAssertEqual(input.events, ["down"], "lost=\(lost)")
            input.keysDown = []
            try input.releaseOption()
            input.poll(3)
            XCTAssertEqual(input.events, ["down", "up"])
        }
    }

    func testDisabledTapAndOutOfOrderDuplicateSignals() throws {
        for reason in [CGEventType.tapDisabledByTimeout, .tapDisabledByUserInput] {
            let input = HotkeyInputFixture()
            try input.releaseOption()
            try input.pressOption()
            try input.send(.flagsChanged, code: 61, flags: .maskAlternate, appKit: true)
            input.monitor.handle(eventType: reason, event: try XCTUnwrap(CGEvent(source: nil)))
            input.keysDown = [58]
            input.poll(60)
            XCTAssertEqual(input.events, ["down"])
            input.keysDown = []
            try input.releaseOption()
            try input.releaseOption(appKit: true)
            input.poll(30)
            try input.releaseOption()
            XCTAssertEqual(input.events, ["down", "up"])
        }
    }

    func testRapidRepressBeforeAndAfterStableRelease() throws {
        for gap in 0...5 {
            let input = HotkeyInputFixture()
            try input.pressOption()
            try input.releaseOption()
            input.poll(gap)
            try input.pressOption()
            input.poll(30)
            try input.releaseOption()
            input.poll(24)
            let expected = gap < 3 ? ["down", "up"] : ["down", "up", "down", "up"]
            XCTAssertEqual(input.events, expected, "gap=\(gap) polls")
        }
    }

    func testShortHoldBoundaryAndNetworkRecovery() async {
        let audio = FeedbackRuntime()
        let controller = audio.controller()
        for duration in [0.0, 0.149, 0.150, 1.0] {
            audio.configure {
                $0.time = 0
                $0.transcribeResult = duration == 0.150 ? .failure(.transportUnavailable) : .success("next")
            }
            await controller.handleKeyDown()
            audio.configure { $0.time = duration }
            await controller.handleKeyUp()
            let state = audio.snapshot()
            XCTAssertEqual(state.updates.last?.phase, .idle)
            if duration < 0.150 {
                XCTAssertEqual(state.updates.last?.outcome, .shortHold)
                XCTAssertTrue(state.transcribedFiles.isEmpty)
            } else if duration == 0.150 {
                XCTAssertEqual(state.updates.last?.outcome, .transcriptionFailed("network request failed"))
                XCTAssertEqual(state.transcribedFiles.count, 1)
                XCTAssertTrue(state.recordedTexts.isEmpty)
                XCTAssertTrue(state.outputTexts.isEmpty)
            }
        }
        XCTAssertEqual(audio.snapshot().outputTexts, ["next"])
        XCTAssertEqual(audio.snapshot().recordedTexts, ["next"])
        XCTAssertEqual(audio.snapshot().removedFiles.count, 4)
    }

    func testZeroByteCaptureWithAValidURL() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("empty.m4a")
        try Data().write(to: file)
        XCTAssertEqual(AudioRecorder.captureSummary(file), "decode=unreadable")
        let decision = DictationBehavior.keyUpDecision(for: .recording, heldFor: 3, audioURL: file, byteCount: 0)
        XCTAssertEqual(decision, .missingAudio)
    }

    func testCaptureDiagnosticsDistinguishSilenceFromSignalBeyondFirstBuffer() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 8_000))
        buffer.frameLength = buffer.frameCapacity
        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        samples.update(repeating: 0, count: 8_000)
        for level: Float in [0, 0.5] {
            let url = directory.appendingPathComponent("fixture-\(level).caf")
            samples[7_999] = -level
            try autoreleasepool {
                let file = try AVAudioFile(forWriting: url, settings: format.settings)
                try file.write(from: buffer)
            }
            XCTAssertEqual(AudioRecorder.captureSummary(url), "decoded_frames=8000 seconds=0.5 peak=\(level)")
        }

        // Also exercise the AAC container and sample rate used by AudioRecorder.
        let url = directory.appendingPathComponent("synthetic.m4a")
        for i in 0..<8_000 { samples[i] = sin(Float(i) * 0.1) * 0.5 }
        try autoreleasepool {
            let file = try AVAudioFile(forWriting: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1,
            ])
            try file.write(from: buffer)
        }
        let summary = AudioRecorder.captureSummary(url)
        ErloLogger.debug("synthetic_aac \(summary)")
        XCTAssertTrue(summary.hasPrefix("decoded_frames=8000 seconds=0.5 "), summary)
        XCTAssertFalse(summary.hasSuffix("peak=0.0"), summary)
    }

    func testDebugTraceIsOptInAndExcludesText() async throws {
        let directory = try TestPaths.makeDirectory()
        let log = directory.appendingPathComponent("trace.log")
        ErloLogger.setDestination(log)
        defer {
            ErloLogger.setDestination(TestPaths.logURL)
            try? FileManager.default.removeItem(at: directory)
        }
        let audio = FeedbackRuntime()
        let privateText = UUID().uuidString
        audio.configure { $0.transcribeResult = .success(privateText) }
        let controller = audio.controller()
        await controller.handleKeyDown()
        await audio.tick(time: 10.1, power: nil)
        await audio.tick(time: 10.2, power: nil)
        await audio.tick(time: 10.3, power: -12)
        await controller.handleKeyUp()
        let session = try XCTUnwrap(audio.snapshot().updates.first?.sessionID)
        let trace = try String(contentsOf: log, encoding: .utf8)
        XCTAssertEqual(audio.snapshot().outputTexts, [privateText])
        XCTAssertFalse(trace.contains(privateText))
        let enabled = ProcessInfo.processInfo.environment["LOGGING_LEVEL"]?.lowercased() == "debug"
        XCTAssertEqual(trace.contains("debug uptime_ms="), enabled)
        XCTAssertEqual(trace.contains("recording_start session=\(session)"), enabled)
        XCTAssertEqual(trace.contains("recording_stop session=\(session) reason=release"), enabled)
        XCTAssertEqual(trace.contains("transcription_end session=\(session)"), enabled)
        XCTAssertEqual(trace.components(separatedBy: "recording_meter session=\(session)").count - 1,
                       enabled ? 2 : 0, "Log changes in availability only")
    }

    func testMissingBothKeyCodesWhileOptionFlagStaysDown() async throws {
        let fixture = try MainPageFixture()
        defer { fixture.cleanup() }
        let runtime = fixture.makeRuntime()
        let hud = RecordingHudController(show: { _ in }, hide: { _ in })
        runtime.onRender = { hud.render($0.dictation) }
        await runtime.start()
        await runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.monitors.first)
        let input = HotkeyInputFixture(onKeyDown: monitor.down, onKeyUp: monitor.up, onCancel: monitor.cancel)
        fixture.audio.configure { $0.time = 0 }
        try input.pressOption()
        await waitForState(runtime) { $0.dictation.recording != nil }
        XCTAssertTrue(hud.isPresented)

        // A clean physical hold until t=3. Only the per-key samples drop out.
        input.keysDown = []
        input.poll(23)
        XCTAssertEqual(input.events, ["down"])
        XCTAssertTrue(hud.isPresented)
        XCTAssertEqual(fixture.audio.snapshot().stopCount, 0)
        fixture.audio.configure { $0.time = 0.840 }
        input.poll(1)
        await runtime.finishKeyEvents()
        let beforeRelease = fixture.audio.snapshot()
        XCTAssertEqual(input.flags, .maskAlternate)
        ErloLogger.log("case=09 simulated_ms=840 polls=24 option_flag=true release_sent=false"
            + " events=\(input.events) stops=\(beforeRelease.stopCount) hud=\(hud.isPresented)"
            + " transcriptions=\(beforeRelease.transcribedFiles.count) history=\(beforeRelease.recordedTexts.count)"
            + " insertions=\(beforeRelease.outputTexts.count)")
        XCTAssertEqual(input.events, ["down"], "No release has been sent")
        XCTAssertTrue(hud.isPresented)
        XCTAssertEqual(beforeRelease.stopCount, 0)
        XCTAssertTrue(beforeRelease.transcribedFiles.isEmpty)
        XCTAssertTrue(beforeRelease.recordedTexts.isEmpty)
        XCTAssertTrue(beforeRelease.outputTexts.isEmpty)

        input.poll(61)
        XCTAssertEqual(input.events, ["down"])
        fixture.audio.configure { $0.time = 3 }
        ErloLogger.log("case=09 simulated_ms=3000 release_sent=true")
        try input.releaseOption()
        input.poll(3)
        await runtime.finishKeyEvents()
        XCTAssertEqual(input.events, ["down", "up"])
        let completed = fixture.audio.snapshot()
        XCTAssertEqual(completed.stopCount, 1)
        XCTAssertEqual(completed.transcribedFiles.count, 1)
        XCTAssertEqual(completed.updates.last?.elapsedSeconds, 3)
        XCTAssertEqual(completed.outputTexts.count, 1)
        let history = await fixture.historyStore.load()
        XCTAssertEqual(history.entries.count, 1)
        await runtime.shutdown()
    }

    func testSpuriousReleaseEventWithThreeMissingSamplesDuringHold() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        input.poll(30)
        try input.send(.flagsChanged, code: 61, flags: [])
        input.keysDown = []
        input.poll(2)
        XCTAssertEqual(input.events, ["down"])
        input.poll(1)
        XCTAssertEqual(input.flags, .maskAlternate)
        XCTAssertEqual(input.events, ["down"])
        try input.releaseOption()
        input.poll(3)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testOptionFlagOnlySustainsActiveHoldsAndReleaseCanStillBePolled() throws {
        let input = HotkeyInputFixture()
        input.flags = .maskAlternate
        input.poll(30)
        XCTAssertTrue(input.events.isEmpty, "An unsided flag cannot start recording")
        try input.pressOption()
        input.keysDown = []
        try input.send(.flagsChanged, code: 61, flags: [], appKit: true)
        input.poll(60)
        XCTAssertEqual(input.events, ["down"])

        // The real key-up event was lost. Only start counting once all signals agree.
        input.flags = []
        input.poll(23)
        XCTAssertEqual(input.events, ["down"])
        input.poll(1)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testOptionFlagReturnsAtFinalReleaseRecheck() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        try input.releaseOption()
        input.poll(2)
        var reads = 0
        input.keyStateOverride = { code in
            if code == 61 {
                reads += 1
                if reads == 2 { input.flags = .maskAlternate }
            }
            return false
        }
        input.poll(1)
        input.keyStateOverride = nil
        XCTAssertEqual(input.events, ["down"])
        // The recheck invalidated the release event. A later poll-only release
        // must still get the full debounce window.
        input.flags = []
        input.poll(23)
        XCTAssertEqual(input.events, ["down"])
        input.poll(1)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testBusyHoldAcrossProviderChangeCannotRestartWithoutRelease() async throws {
        try await checkBusyHold(changeProvider: true)
    }

    func testBusyHoldWithoutReconfigurationStaysRejectedUntilFreshPress() async throws {
        try await checkBusyHold(changeProvider: false)
    }

    private func checkBusyHold(changeProvider: Bool) async throws {
        let fixture = try MainPageFixture()
        defer { fixture.cleanup() }
        fixture.audio.configure { $0.transcribeResult = nil }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        let first = try XCTUnwrap(fixture.monitors.first)
        let input = HotkeyInputFixture(onKeyDown: first.down, onKeyUp: first.up, onCancel: first.cancel)
        try input.pressOption()
        await waitForState(runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 11 }
        try input.releaseOption()
        input.poll(3)
        await fixture.audio.wait(for: .transcriptions(1))
        try input.pressOption()
        if changeProvider { runtime.selectProvider(.gemini) }
        fixture.audio.completeTranscription(.success("first"))
        await runtime.finishKeyEvents()
        await waitForState(runtime) { $0.dictation.latest?.phase == .idle || $0.dictation.latest == nil }
        await runtime.finishEffects()
        XCTAssertEqual(fixture.audio.snapshot().outputTexts, ["first"])
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1)

        // No new press. Any replacement monitor samples the same still-held key.
        let current = try XCTUnwrap(fixture.monitors.last)
        let active = current === first ? input : HotkeyInputFixture(
            onKeyDown: current.down, onKeyUp: current.up, onCancel: current.cancel)
        active.keysDown = input.keysDown
        active.flags = input.flags
        active.poll(60)
        await runtime.finishKeyEvents()
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1)
        XCTAssertEqual(first.stopCount, 0, "Keep the monitor that owns the rejected hold")
        try active.releaseOption()
        active.poll(3)
        await runtime.finishEffects()
        XCTAssertEqual(fixture.controllerConfigs.last?.provider, changeProvider ? .gemini : .openai)
        XCTAssertEqual(first.stopCount, changeProvider ? 1 : 0)
        let next = try XCTUnwrap(fixture.monitors.last)
        let fresh = next === current ? active : HotkeyInputFixture(
            onKeyDown: next.down, onKeyUp: next.up, onCancel: next.cancel)
        try fresh.pressOption()
        await runtime.finishKeyEvents()
        XCTAssertEqual(fixture.audio.snapshot().startCount, 2)
        await runtime.shutdown()
        XCTAssertEqual(fixture.audio.snapshot().removedFiles.count, fixture.audio.snapshot().startCount)
        XCTAssertEqual(fixture.audio.snapshot().outputTexts, ["first"])
    }

    func testThousandRecordingCycles() async throws {
        let fixture = try MainPageFixture()
        defer { fixture.cleanup() }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.monitors.first)
        let input = HotkeyInputFixture(onKeyDown: monitor.down, onKeyUp: monitor.up, onCancel: monitor.cancel)
        for cycle in 1...1_000 {
            let time = Double(cycle * 2)
            fixture.audio.configure { $0.time = time }
            try input.pressOption()
            await runtime.finishKeyEvents()
            XCTAssertEqual(fixture.audio.snapshot().startCount, cycle)
            input.poll(10)
            fixture.audio.configure { $0.time = time + 0.5 }
            try input.releaseOption()
            input.poll(3)
            await runtime.finishKeyEvents()
            guard fixture.audio.snapshot().outputTexts.count == cycle else {
                return XCTFail("Missing or duplicate output at cycle \(cycle)")
            }
            // A dropped terminal update must fail this cycle instead of hanging the stress run.
            let deadline = ContinuousClock.now + .seconds(2)
            while runtime.state.history.entries.count < cycle && ContinuousClock.now < deadline {
                await Task.yield()
            }
            guard runtime.state.history.entries.count == cycle, runtime.state.dictation.latest?.phase == .idle else {
                return XCTFail("Missing or duplicate terminal update at cycle \(cycle)")
            }
        }
        await runtime.shutdown()
        let state = fixture.audio.snapshot()
        let stored = await fixture.historyStore.load()
        XCTAssertEqual(state.stopCount, 1_000)
        XCTAssertEqual(state.transcribedFiles.count, 1_000)
        XCTAssertEqual(state.removedFiles, state.transcribedFiles)
        XCTAssertEqual(Set(stored.entries.map(\.id)).count, 1_000)
        XCTAssertEqual(input.events, Array(repeating: ["down", "up"], count: 1_000).flatMap { $0 })
        ErloLogger.log("case=66 starts=\(state.startCount) stops=\(state.stopCount) history=\(stored.entries.count)"
            + " outputs=\(state.outputTexts.count) cleanups=\(state.removedFiles.count)")
    }

    func testTenThousandSeededKeyboardSequences() throws {
        // Include dropouts longer than both release thresholds.
        for seed in 1...10_000 {
            try autoreleasepool {
                var random = SequenceRandom(state: UInt64(seed))
                let input = HotkeyInputFixture()
                let pollStart = random.pick(3) == 0
                let combo = random.pick(5) == 0
                let lost = random.pick(61)
                let falseRelease = random.pick(2) == 0
                let pollEnd = random.pick(3) == 0
                let context = "seed=\(seed) pollStart=\(pollStart) combo=\(combo) lost=\(lost)"
                    + " falseRelease=\(falseRelease) pollEnd=\(pollEnd)"
                input.keysDown = [61]
                input.flags = .maskAlternate
                if pollStart {
                    input.poll(1)
                } else {
                    try input.send(.flagsChanged, code: 61, flags: .maskAlternate, appKit: random.pick(2) == 0)
                }
                if random.pick(2) == 0 { try input.pressOption() }
                input.poll(random.pick(8))
                input.keysDown = []
                input.poll(lost)
                input.keysDown = random.pick(2) == 0 ? [58] : [61]
                input.poll(1)
                if falseRelease {
                    try input.send(.flagsChanged, code: 61, flags: [], appKit: random.pick(2) == 0)
                    input.keysDown = []
                    input.poll(random.pick(31))
                    input.keysDown = [61]
                    input.poll(1)
                }
                XCTAssertEqual(input.events, ["down"], context)
                if combo {
                    let key = Int64([0, 51, 117, 123][random.pick(4)])
                    input.keysDown.insert(key)
                    if random.pick(2) == 0 {
                        try input.send(.keyDown, code: key, flags: .maskAlternate)
                    }
                    input.poll(1)
                    input.keysDown.remove(key)
                    input.poll(random.pick(5))
                }
                let held = combo ? ["down", "cancel"] : ["down"]
                XCTAssertEqual(input.events, held, context)
                input.keysDown = []
                input.flags = []
                if !pollEnd {
                    try input.releaseOption(appKit: random.pick(2) == 0)
                    if random.pick(2) == 0 { try input.releaseOption() }
                }
                input.poll(24 + random.pick(8))
                XCTAssertEqual(input.events, held + ["up"], context)
            }
        }
        ErloLogger.log("case=67 completed_seeds=1...10000")
    }
}

private struct SequenceRandom {
    var state: UInt64

    mutating func pick(_ count: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int(state >> 32) % count
    }
}

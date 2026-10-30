import AppKit
import Foundation
import os
@testable import Echo

// A transport-return boundary, not a replacement for the actor or runtime.
// Releasing is synchronous so native retirement renders can release before scheduling shutdown.
final class ReviewReturnGate: Sendable {
    struct State {
        var armed = false
        var pending: CheckedContinuation<Void, Never>?
        var observers: [CheckedContinuation<Void, Never>] = []
    }
    let lock = OSAllocatedUnfairLock(initialState: State())
    func arm() { lock.withLock { precondition($0.pending == nil); $0.armed = true } }
    func parkIfArmed() async {
        guard lock.withLock({ $0.armed }) else { return }
        await withCheckedContinuation { continuation in
            let observers = lock.withLock { state in
                precondition(state.pending == nil)
                state.pending = continuation
                let observers = state.observers
                state.observers.removeAll()
                return observers
            }
            observers.forEach { $0.resume() }
        }
    }
    func reached() async {
        await withCheckedContinuation { continuation in
            let immediate = lock.withLock { state in
                if state.pending != nil { return true }
                state.observers.append(continuation)
                return false
            }
            if immediate { continuation.resume() }
        }
    }
    func release() {
        let pending = lock.withLock { state in
            precondition(state.pending != nil)
            let pending = state.pending!
            state.pending = nil
            state.armed = false
            return pending
        }
        pending.resume()
    }
}

extension ReviewIntegration {
    @MainActor
    static func traceHUD(_ hud: RecordingHudController, ledger: ReviewLedger) {
        let root = hud.panel.contentView!
        root.layoutSubtreeIfNeeded()
        for id in ["recording-listening", "recording-elapsed", "recording-waveform", "recording-engine", "recording-release-hint"] {
            let child = allViews(root).first { $0.identifier?.rawValue == id }!
            let rect = child.convert(child.bounds, to: root)
            ledger.event("hud.native:\(id):frame=\(NSStringFromRect(rect)):root=\(NSStringFromRect(root.bounds)):ambiguous=\(child.hasAmbiguousLayout)")
            ledger.check(rect.width > 0 && rect.height > 0 && rect.minX >= -1 && rect.maxX <= root.bounds.maxX + 1 && rect.minY >= -1 && rect.maxY <= root.bounds.maxY + 1, "HUD native visible positive in-panel geometry: \(id)")
        }
        let waveform = allViews(root).first { $0.identifier?.rawValue == "recording-waveform" } as! RecordingWaveformView
        ledger.check(waveform.levels.count == 40 && Set(waveform.levels).count > 1, "HUD consumer holds actual varying actor meter samples")
        ledger.event("hud.native:columnAlignment=\((waveform.superview as! NSStackView).alignment.rawValue)")
    }

    @MainActor
    static func nativeGeometryMatrix(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO W001 UC001/010/011 centered heading at640/700 bothproviders blocked/ready")
        for provider in TranscriptionProvider.allCases {
            let f = try ReviewFixture("geometry-\(provider.rawValue)", ledger: ledger, provider: provider, preference: false)
            await f.launch()
            f.click("test-connection"); await f.runtime.finishEffects()
            for width in [CGFloat(640), CGFloat(700)] {
                for ready in [false, true] {
                    if !f.runtime.state.advancedIsExpanded { f.click("advanced-disclosure") }
                    f.permissions = ready ? .init(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true) : .init(microphone: .denied, accessibility: false, postEvents: false, listenEvents: false)
                    f.click("refresh-status"); await f.runtime.finishEffects()
                    if ready { f.click("advanced-disclosure") }
                    let window = f.delegate.windowController.window!
                    window.setContentSize(NSSize(width: width, height: 560))
                    f.root.layoutSubtreeIfNeeded()
                    let scroll = f.view("setup-scroll") as! NSScrollView
                    let document = scroll.documentView!
                    document.layoutSubtreeIfNeeded()
                    let label = "width=\(Int(width)):\(provider.rawValue):ready=\(ready)"
                    ledger.check(f.runtime.state.setupReadiness.isSetupComplete == ready, "native geometry scenario uses actual readiness effects \(label)")
                    for id in ["setup-title", "setup-subtitle"] {
                        let child = f.field(id)
                        let rect = child.convert(child.bounds, to: document)
                        ledger.event("heading.native:\(label):\(id):frame=\(NSStringFromRect(rect)):center=\(rect.midX):documentCenter=\(document.bounds.midX)")
                        ledger.check(abs(rect.midX - document.bounds.midX) < 0.5 && child.alignment == .center && !child.hasAmbiguousLayout, "W001 actual centered fullwidth heading \(label):\(id)")
                    }
                    let ids = ["engine-card", "microphone-card", "keyboard-card", "login-card", "ready-hint", "test-connection", "login-enabled", "request-microphone", "request-accessibility", "request-input-monitoring"]
                    let inside = ids.allSatisfy { id in
                        let child = f.view(id), rect = child.convert(child.bounds, to: document)
                        return rect.width > 0 && rect.height > 0 && rect.minX >= -1 && rect.maxX <= document.bounds.width + 1 && rect.minY >= -1 && rect.maxY <= document.bounds.height + 1
                    }
                    ledger.check(inside && scroll.hasVerticalScroller && !scroll.hasHorizontalScroller && document.bounds.height > scroll.contentView.bounds.height, "native controls are reachable inside scrolling document \(label)")
                    if provider == .openai { ledger.check(abs(f.field("openai-api-key").frame.width - 460) < 0.5, "460pt key survives \(label)") }
                    ledger.check(!window.isVisible && f.root.identifier?.rawValue == "setup-page", "layout retains offscreen setup without activation \(label)")
                    if width == 640 && !ready { try offscreen(document, named: "matrix-\(provider.rawValue)-640-blocked", ledger: ledger) }
                }
            }
            try await f.cleanup()
        }
    }

    @MainActor
    static func synchronousRetirementEdges(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO C001 UC005/008 consumer released inside native synchronous retirement before actor shutdown task exists")
        for mode in ["quit", "permission"] {
            for turn in 1...2 {
                let f = try ReviewFixture("edge-\(mode)-\(turn)", ledger: ledger, preference: false)
                await f.launch()
                f.audio.returnGate.arm()
                f.monitors[0].down(); await awaitState(f.runtime) { $0.dictation.recording != nil }
                f.audio.lock.withLock { $0.now += 1.75 }
                f.monitors[0].up(); await f.audio.returnGate.reached()
                await awaitState(f.runtime) { $0.dictation.latest?.phase == .transcribing }
                ledger.check(f.audio.snapshot().removed.isEmpty && f.terminationReplies.isEmpty, "\(mode) edge begins with genuinely held actual-parser consumer/file")
                let originalRender = f.runtime.onRender
                var released = false
                f.runtime.onRender = { state in
                    originalRender?(state)
                    let retired = state.dictation.controllerGeneration == nil
                    let expected = mode == "quit" ? f.runtime.isShutdown : state.microphonePermission == .denied
                    if retired && expected && !released {
                        released = true
                        ledger.check(f.terminationReplies.isEmpty && !f.delegate.recordingHUD.isPresented && f.audio.snapshot().output.isEmpty, "\(mode) synchronous retirement hides HUD, has no output and has not replied")
                        ledger.event("edge.release-inside-retirement-render:\(mode):\(turn):before-async-actor-shutdown-scheduled")
                        f.audio.returnGate.release()
                    }
                }
                if mode == "quit" {
                    ledger.check(f.delegate.applicationShouldTerminate(NSApplication.shared) == .terminateLater && f.runtime.isShutdown, "native Quit synchronous retirement returns terminateLater")
                    await f.delegate.terminationTask!.value
                } else {
                    f.permissions = .init(microphone: .denied, accessibility: true, postEvents: true, listenEvents: true)
                    f.click("advanced-disclosure"); f.click("refresh-status")
                    await f.runtime.finishEffects(); await f.runtime.finishKeyEvents()
                    ledger.check(!f.runtime.isShutdown && f.terminationReplies.isEmpty, "permission retirement is not Quit")
                }
                ledger.check(released && f.audio.snapshot().output.isEmpty && f.audio.snapshot().removed.count == 1 && f.monitors[0].stops == 1, "\(mode) return-before-scheduled-shutdown cancels late output but cleans actual owned file")
                ledger.check(f.runtime.state.dictation.controllerGeneration == nil && !f.delegate.recordingHUD.isPresented, "\(mode) late actor result cannot resurrect generation/HUD")
                if mode == "quit" { ledger.check(f.terminationReplies == [true], "Quit reply occurs once after the held consumer file is cleaned") }
                f.runtime.onRender = originalRender
                try await f.cleanup()
            }
        }
        let f = try ReviewFixture("queued-actor-entry", ledger: ledger, preference: false)
        await f.launch()
        f.monitors[0].down(); f.monitors[0].up()
        _ = f.delegate.applicationShouldTerminate(NSApplication.shared)
        ledger.check(f.runtime.isShutdown && f.audio.snapshot().starts == 0, "queued down/up are revoked in actual native Quit turn before actor entry")
        await f.delegate.terminationTask!.value; await f.runtime.finishKeyEvents(); await f.runtime.finishEffects()
        ledger.check(f.audio.snapshot().starts == 0 && f.audio.snapshot().stops == 0 && f.audio.snapshot().removed.isEmpty && f.audio.snapshot().output.isEmpty && f.terminationReplies == [true], "queued actor entry never starts/consumes/outputs and deferred Quit completes")
        try await f.cleanup()
    }

    @MainActor
    static func cancelledActorEntriesAndConsumer(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC008 cancellation alone before any actor shutdown including cancelled shutdown")
        let f = try ReviewFixture("direct-cancel-contract", ledger: ledger, preference: false)
        await f.launch()
        let actor = f.controllers[0]
        let down = Task { await actor.handleKeyDown() }
        down.cancel(); await down.value
        ledger.check(f.audio.snapshot().starts == 0, "cancelled task reaches actual keyDown method but cannot start recorder")
        await actor.handleKeyDown()
        let up = Task { await actor.handleKeyUp() }
        up.cancel(); await up.value
        ledger.check(f.audio.snapshot().starts == 1 && f.audio.snapshot().stops == 0, "cancelled actual keyUp entry cannot stop/launch transcription")
        f.audio.lock.withLock { $0.now += 2 }
        f.audio.returnGate.arm()
        let release = Task { await actor.handleKeyUp() }
        await f.audio.returnGate.reached()
        release.cancel(); f.audio.returnGate.release(); await release.value
        ledger.check(f.audio.snapshot().removed.count == 1 && f.audio.snapshot().output.isEmpty, "cancelled actual consumer returns and cleans file before ANY actor.shutdown call; no output")
        let retired = Task { await actor.shutdown() }
        retired.cancel(); await retired.value
        ledger.check(!(await actor.isBusy()), "already cancelled shutdown task still retires actual actor")
        await actor.handleKeyDown()
        ledger.check(f.audio.snapshot().starts == 1, "retired generation rejects subsequent direct actor entry")
        try await f.cleanup()
    }

    @MainActor
    static func externalKeyInvalidAndBusyTest(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO C002 UC002/008 external sameprovider credentials, invalid settings and busy Test pin")
        let key = try ReviewFixture("external-key", ledger: ledger, preference: false)
        await key.launch()
        let generation = key.runtime.state.dictation.controllerGeneration
        precondition(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "r2-replaced-key", model: "r2-replaced-model", endpoint: "https://r2.invalid/proxy/v1/audio/transcriptions", launchAtLogin: false), to: key.configURL))
        await key.probe.setHeld(true)
        key.click("test-connection"); await key.probe.wait(1)
        await awaitState(key.runtime) { $0.isMonitoring && $0.dictation.controllerGeneration != generation }
        key.monitors.last!.down(); await awaitState(key.runtime) { $0.dictation.recording != nil }
        ledger.check(key.runtime.state.dictation.recording?.engineLabel.contains("r2-replaced-model") == true && key.configs.last?.apiKey == "r2-replaced-key", "Test reconciles idle key/model actor before held metadata transport completes")
        key.audio.lock.withLock { $0.now += 1 }
        key.monitors.last!.up(); await key.runtime.finishKeyEvents()
        let request = ReviewURLProtocol.state.withLock { $0.requests.last { $0.url?.path.hasSuffix("/audio/transcriptions") == true } }
        ledger.check(request?.value(forHTTPHeaderField: "Authorization") == "Bearer r2-replaced-key", "next actual transcriber request uses new saved credentials while Test is held")
        await key.probe.release(1); await key.runtime.finishEffects()
        try await key.cleanup()

        for missing in [false, true] {
            let bad = try ReviewFixture("external-invalid-\(missing)", ledger: ledger, preference: false)
            await bad.launch()
            if missing {
                precondition(bad.configURL.resolvingSymlinksInPath().deletingLastPathComponent() == bad.directory.resolvingSymlinksInPath())
                try FileManager.default.removeItem(at: bad.configURL)
            } else { precondition(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "", launchAtLogin: false), to: bad.configURL)) }
            bad.click("test-connection"); await bad.runtime.finishEffects()
            bad.monitors[0].down(); bad.monitors[0].up(); await bad.runtime.finishKeyEvents()
            await bad.controllers[0].handleKeyDown()
            let badRequests = await bad.probe.requests
            ledger.check(bad.audio.snapshot().starts == 0 && bad.runtime.state.config == nil && !bad.runtime.state.isMonitoring && bad.monitors[0].stops == 1 && badRequests.isEmpty, "native Test observes \(missing ? "missing" : "invalid") disk config and denies stale new sessions without HTTP")
            try await bad.cleanup()
        }

        let busy = try ReviewFixture("external-busy-test", ledger: ledger, preference: false)
        await busy.launch()
        busy.monitors[0].down(); await awaitState(busy.runtime) { $0.dictation.recording != nil }
        let old = busy.runtime.state.dictation.controllerGeneration
        precondition(AppConfig.write(PersistedConfig(provider: "gemini", apiKey: "r2-key-A", model: "r2-openai-a", endpoint: "https://r2.invalid/proxy/v1/audio/transcriptions", geminiProject: "r2-busy-project", geminiModel: "r2-busy-model", launchAtLogin: false), to: busy.configURL))
        await busy.probe.setHeld(true)
        busy.click("test-connection"); await busy.probe.wait(2)
        ledger.check(busy.runtime.state.setup.saved?.provider == .gemini && busy.runtime.state.dictation.controllerGeneration == old && busy.runtime.state.dictation.recording?.engineLabel.contains("r2-openai-a") == true, "Test observed external provider while busy preserves pinned existing session")
        busy.monitors[0].down()
        busy.audio.lock.withLock { $0.now += 1 }
        busy.monitors[0].up(); await busy.runtime.finishKeyEvents()
        await awaitState(busy.runtime) { $0.isMonitoring && $0.dictation.controllerGeneration != old }
        ledger.check(busy.audio.snapshot().starts == 1 && busy.audio.snapshot().output == ["roundtwo openai transcript"] && busy.configs.last?.provider == .gemini, "busy Test does not replay rejected down; old output completes before new actor installation")
        await busy.probe.release(2); await busy.runtime.finishEffects()
        try await busy.cleanup()
    }

    @MainActor
    static func loginApprovalAndForeignIsolation(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC006/007 native approval and foreign legacy protection")
        let approval = try ReviewFixture("login-approval", ledger: ledger, preference: false)
        approval.loginSystem.successfulRegistrationStatus = .requiresApproval
        await approval.launch()
        approval.click("login-enabled"); await approval.runtime.finishEffects()
        ledger.check(approval.field("login-status").stringValue == "Needs approval" && approval.button("login-enabled").state == .on && approval.loginSystem.registrations == 1, "successful register request requiring approval never renders observed On")
        approval.click("advanced-disclosure"); approval.click("refresh-status"); await approval.runtime.finishEffects()
        ledger.check(approval.loginSystem.registrations == 1 && approval.runtime.state.login.observed?.status == .requiresApproval, "native Refresh is read-only even with requested On and approval outstanding")
        try await approval.cleanup()
        let foreign = try ReviewFixture("login-foreign", ledger: ledger, preference: false)
        foreign.loginSystem.legacyData = try PropertyListSerialization.data(fromPropertyList: ["Label": "not.echo.owned", "ProgramArguments": ["/usr/bin/open", foreign.loginSystem.bundle.path], "RunAtLoad": true, "KeepAlive": false], format: .xml, options: 0)
        let original = foreign.loginSystem.legacyData
        let commands = ledger.count("login.command-spy:")
        await foreign.launch()
        foreign.click("login-enabled"); await foreign.runtime.finishEffects()
        ledger.check(foreign.field("login-status").stringValue == "Unavailable" && foreign.loginSystem.registrations == 0 && foreign.loginSystem.unregistrations == 0 && foreign.loginSystem.legacyData == original && ledger.count("login.command-spy:") == commands, "native login enable with foreign legacy fixture reports conflict, never overwrites or launches second backend")
        try await foreign.cleanup()
    }

    @MainActor
    static func recordingQuitLateTestAndMultipleConsumers(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC003/005/008 active-recorder Quit, post-Quit HTTP, plural retired consumers")
        let recording = try ReviewFixture("quit-recording", ledger: ledger, preference: false)
        await recording.launch()
        recording.monitors[0].down(); await awaitState(recording.runtime) { $0.dictation.recording != nil }
        _ = recording.delegate.applicationShouldTerminate(NSApplication.shared)
        ledger.check(!recording.delegate.recordingHUD.isPresented && recording.terminationReplies.isEmpty, "native Quit hides active-recording HUD synchronously before async stop/reply")
        await recording.delegate.terminationTask!.value
        ledger.check(recording.audio.snapshot().starts == 1 && recording.audio.snapshot().stops == 1 && recording.audio.snapshot().removed.count == 1 && recording.audio.snapshot().output.isEmpty && recording.terminationReplies == [true], "native Quit during recording stops recorder and removes non-consumed file before replying")
        try await recording.cleanup()

        let network = try ReviewFixture("quit-late-test", ledger: ledger)
        await network.launch(); await network.probe.setHeld(true)
        network.click("test-connection"); await network.probe.wait(1)
        _ = network.delegate.applicationShouldTerminate(NSApplication.shared)
        await network.delegate.terminationTask!.value
        let requests = await network.probe.requests
        ledger.check(requests.count == 1 && network.terminationReplies == [true], "Quit does not wait for non-audio metadata transport already held")
        await network.probe.release(1); await network.runtime.finishEffects()
        ledger.check(!network.runtime.state.setup.isConnected && network.runtime.state.dictation.controllerGeneration == nil && network.loginSystem.registrations == 0 && network.audio.snapshot().output.isEmpty, "late real-parser Test response cannot resurrect Connected, default login, actor or output after Quit")
        try await network.cleanup()

        let plural = try ReviewFixture("quit-two-generations", ledger: ledger, preference: false)
        await plural.launch(); await plural.consumer.setHeld(true)
        plural.monitors[0].down(); await awaitState(plural.runtime) { $0.dictation.recording != nil }
        plural.audio.lock.withLock { $0.now += 1 }
        plural.monitors[0].up(); await plural.consumer.untilPending(1)
        plural.permissions = .init(microphone: .denied, accessibility: true, postEvents: true, listenEvents: true)
        plural.click("advanced-disclosure"); plural.click("refresh-status"); await plural.runtime.finishEffects()
        plural.permissions = .init(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true)
        plural.click("refresh-status"); await plural.runtime.finishEffects()
        ledger.check(plural.controllers.count == 2 && plural.runtime.state.isMonitoring && plural.audio.snapshot().removed.isEmpty, "permission recovery installs new generation while previous retired consumer still owns its file")
        plural.monitors[1].down(); await awaitState(plural.runtime) { $0.dictation.recording != nil }
        plural.audio.lock.withLock { $0.now += 1 }
        plural.monitors[1].up(); await plural.consumer.untilPending(2)
        _ = plural.delegate.applicationShouldTerminate(NSApplication.shared)
        await plural.controllers[1].shutdown()
        ledger.check(plural.terminationReplies.isEmpty && plural.audio.snapshot().removed.isEmpty, "native Quit cannot reply while two generations' actual consumers are held")
        await plural.consumer.release()
        ledger.check(plural.terminationReplies.isEmpty, "releasing only older consumer cannot prematurely complete Quit")
        await plural.consumer.release()
        await plural.delegate.terminationTask!.value
        ledger.check(plural.audio.snapshot().starts == 2 && plural.audio.snapshot().stops == 2 && plural.audio.snapshot().removed.count == 2 && plural.audio.snapshot().output.isEmpty && plural.terminationReplies == [true], "native Quit drains both retired generations and both files with one reply and zero late output")
        try await plural.cleanup()
    }

    @MainActor
    static func runtimeFallbackAndOutcomes(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC004/008/009 setup truth versus legacy runtime fallback and terminal outcomes")
        for mode in ["clipboard", "clipboard-failed", "short", "empty", "api-failed"] {
            let f = try ReviewFixture("outcome-\(mode)", ledger: ledger, preference: false)
            f.permissions = .init(microphone: .granted, accessibility: false, postEvents: false, listenEvents: false)
            f.audio.lock.withLock { $0.eventsAllowed = false; $0.copyAllowed = mode != "clipboard-failed" }
            await f.launch()
            ledger.check(f.runtime.state.isMonitoring && !f.runtime.state.setupReadiness.isSetupComplete && !f.field("ready-hint").stringValue.hasPrefix("Ready"), "\(mode) valid saved+mic permits runtime fallback without false setup readiness")
            if mode == "empty" { ReviewURLProtocol.state.withLock { $0.reply = .emptyTranscript } }
            if mode == "api-failed" { ReviewURLProtocol.state.withLock { $0.reply = .audioFailure } }
            f.monitors[0].down(); await awaitState(f.runtime) { $0.dictation.recording != nil }
            if mode != "short" { f.audio.lock.withLock { $0.now += 1 } }
            f.monitors[0].up(); await f.runtime.finishKeyEvents(); await f.runtime.finishEffects()
            await awaitState(f.runtime) { $0.dictation.latest?.phase == .idle }
            let text = f.field("runtime-feedback").stringValue
            let valid: Bool
            switch mode {
            case "clipboard": valid = f.runtime.state.dictation.outcome == .output(method: .clipboardOnly, copiedToClipboard: true) && text.contains("Copied to clipboard")
            case "clipboard-failed": valid = f.runtime.state.dictation.outcome == .output(method: .clipboardOnly, copiedToClipboard: false) && text.contains("clipboard write failed") && !text.contains("Copied to clipboard")
            case "short": valid = f.runtime.state.dictation.outcome == .shortHold && text.contains("slightly longer")
            case "empty": valid = f.runtime.state.dictation.outcome == .emptyTranscript && text.contains("No transcription")
            default: if case .transcriptionFailed = f.runtime.state.dictation.outcome { valid = text.contains("Transcription failed") } else { valid = false }
            }
            ledger.event("outcome.native:\(mode):\(text)")
            ledger.check(valid && !f.delegate.recordingHUD.isPresented && f.audio.snapshot().removed.count == 1 && f.root.identifier?.rawValue == "setup-page", "\(mode) actual actor/parser/output outcome remains visible in retained setup; HUD hidden and file cleaned")
            ledger.check((await f.probe.requests).isEmpty && f.loginSystem.registrations == 0, "\(mode) fallback never invents API-check receipt or default login")
            try await f.cleanup()
        }
    }
}

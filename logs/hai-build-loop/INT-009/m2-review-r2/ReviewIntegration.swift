import AppKit
import Foundation
import Darwin
@testable import Echo

@main
struct ReviewIntegration {
    @MainActor
    static func main() async throws {
        precondition(ProcessInfo.processInfo.environment["ECHO_TEST_ROOT"] == fixtureRoot.path)
        precondition(reviewRoot.standardizedFileURL.resolvingSymlinksInPath().path == reviewRoot.path)
        precondition(reviewAttempt.hasPrefix("attempt-") && !reviewAttempt.contains("/") && !reviewAttempt.contains(".."))
        precondition(reviewArtifacts.deletingLastPathComponent() == reviewRoot)
        try FileManager.default.createDirectory(at: fixtureRoot, withIntermediateDirectories: true)
        EchoLogger.setDestination(reviewArtifacts.appendingPathComponent("integration-diagnostics.log"))
        _ = NSApplication.shared // Construction only; never run/activate/install menus/present.
        let ledger = ReviewLedger()
        let watchdog = DispatchSource.makeTimerSource(queue: .global())
        watchdog.schedule(deadline: .now() + 90)
        watchdog.setEventHandler { print("FAIL WATCHDOG: integration did not finish in 90 seconds"); fflush(nil); exit(97) }
        watchdog.resume()
        ledger.event("mode=offline; native-controls=true; presentation=spy; physical-UX=NOT_RUN; external-requests=0")
        try await nativeProvidersAndFailures(ledger)
        try await loginPolicies(ledger)
        try await staleConnections(ledger)
        try await repeatedTestObservations(ledger)
        try await recordingAndLifecycle(ledger)
        try await retiredConsumerQuit(ledger)
        try await queuedEffectsOnDelegateQuit(ledger)
        try await externallyObservedFutureConfig(ledger)
        try await nativeGeometryMatrix(ledger)
        try await synchronousRetirementEdges(ledger)
        try await cancelledActorEntriesAndConsumer(ledger)
        try await externalKeyInvalidAndBusyTest(ledger)
        try await loginApprovalAndForeignIsolation(ledger)
        try await runtimeFallbackAndOutcomes(ledger)
        try await recordingQuitLateTestAndMultipleConsumers(ledger)
        watchdog.cancel()
        let result = ledger.snapshot()
        let report: [String: Any] = ["checks": result.checks, "failures": result.failures, "events": result.events.count, "mode": "offline-native-with-injected-boundaries"]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: reviewArtifacts.appendingPathComponent("integration-result.json"))
        print("SUMMARY checks=\(result.checks) failures=\(result.failures.count) events=\(result.events.count)")
        print("[exit code: \(result.failures.isEmpty ? 0 : 1)]")
        fflush(nil)
        exit(result.failures.isEmpty ? 0 : 1)
    }

    @MainActor
    static func clickHint(_ fixture: ReviewFixture, _ ledger: ReviewLedger) {
        let hint = fixture.field("ready-hint")
        let original = fixture.root
        let starts = fixture.audio.snapshot().starts
        let shown = fixture.presentations
        let event = NSEvent.mouseEvent(with: .leftMouseDown, location: hint.convert(NSPoint(x: hint.bounds.midX, y: hint.bounds.midY), to: nil), modifierFlags: [], timestamp: 1, windowNumber: fixture.delegate.windowController.window!.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        ledger.check(hint.target == nil && hint.action == nil && hint.gestureRecognizers.isEmpty && !hint.isEditable && !hint.isSelectable, "ready hint has no action, editor, selectable or gesture behavior")
        hint.mouseDown(with: event)
        ledger.check(fixture.audio.snapshot().starts == starts && fixture.presentations == shown && fixture.root === original && fixture.audio.snapshot().output.isEmpty, "native ready-hint region click never records, closes, changes setup or outputs")
    }

    @MainActor
    static func nativeProvidersAndFailures(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC001/002/003/009/010/011 native providers, controls and render")
        let f = try ReviewFixture("providers", ledger: ledger)
        await f.launch()
        ledger.check(f.presentations == 1 && f.serviceRegistrations == 1 && f.prepareCalls == 1, "actual launch uses exactly one injected presentation, Service and prefill boundary")
        ledger.check(f.runtime.state.setup.connection == .untested && f.loginSystem.registrations == 0, "launch does not automatically probe or register default login")
        ledger.check(f.button("login-enabled").state == .on && !f.button("login-enabled").allowsMixedState && f.field("login-status").stringValue == "Off", "nil login preference displays intended On separately from observed Off; no mixed state")
        clickHint(f, ledger)
        f.click("login-enabled")
        await f.runtime.finishEffects()
        let persistedOff = try AppConfig.loadLoginPreference(from: f.configURL).get()
        ledger.check(f.runtime.state.login.desired == false && persistedOff == false && f.button("login-enabled").state == .off, "one real checkbox click nil/default→Off persists explicit false")
        let sibling = AppConfig.loadForDisplay(from: f.configURL)!.geminiProject
        let longKey = String(repeating: "synthetic-key-", count: 100)
        f.edit("openai-api-key", longKey)
        ledger.check(!f.button("test-connection").isEnabled && f.field("connection-detail").stringValue == "Save changes to test.", "native draft edit clears receipt and disables Test without hidden save")
        f.delegate.windowController.window!.setContentSize(NSSize(width: 640, height: 560))
        f.root.layoutSubtreeIfNeeded()
        ledger.check(abs(f.field("openai-api-key").frame.width - 460) < 0.5, "synthetic long secure key remains fixed 460-point field at minimum window width")
        f.click("save-settings")
        await f.runtime.finishEffects()
        ledger.check(AppConfig.loadForDisplay(from: f.configURL)!.apiKey == longKey && AppConfig.loadForDisplay(from: f.configURL)!.geminiProject == sibling, "native selected-provider Save persists key and preserves Gemini sibling")
        f.click("test-connection")
        await f.runtime.finishEffects()
        let openai = await f.probe.requests
        ledger.check(openai.count == 1 && openai[0].url!.absoluteString == "https://r2.invalid/proxy/v1/models/r2-openai-a" && openai[0].httpMethod == "GET" && openai[0].httpBody == nil && openai[0].value(forHTTPHeaderField: "Authorization") == "Bearer \(longKey)", "actual OpenAI request retains custom base/model and bearer key; metadata-only GET")
        ledger.check(f.field("connection-status").stringValue == "Connected" && f.field("connection-detail").stringValue.contains("API checked") && f.field("connection-detail").stringValue.contains("does not verify audio, billing or cursor insertion"), "HTTP parser receipt reaches actual Connected label with limited-proof wording")
        ledger.check(f.runtime.state.setupReadiness.isSetupComplete && f.loginSystem.registrations == 0, "setup completion respects explicit Off; no default registration")
        clickHint(f, ledger)
        ledger.check(!allViews(f.root).compactMap { $0 as? NSButton }.contains { $0.title.contains("Speak") || $0.title.contains("Services") || $0.title == "Start dictating" }, "actual native hierarchy contains no Speak, Services or Start dictating UI")
        f.select(.gemini)
        await f.runtime.finishEffects()
        ledger.check(f.field("openai-api-key").isHiddenOrHasHiddenAncestor && !f.field("gemini-project").isHiddenOrHasHiddenAncestor && AppConfig.loadForDisplay(from: f.configURL)?.provider == .gemini, "native provider selection persists and changes only selected field visibility")
        f.edit("gemini-project", "  r2-project-2  ")
        f.edit("gemini-location", "")
        f.edit("gemini-model", "")
        f.click("save-settings")
        await f.runtime.finishEffects()
        ledger.check(f.field("gemini-project").stringValue == "r2-project-2" && f.field("gemini-location").stringValue == "global" && f.field("gemini-model").stringValue == "gemini-3.5-flash" && AppConfig.loadForDisplay(from: f.configURL)?.apiKey == longKey, "Gemini Save normalizes defaults and preserves OpenAI key")
        f.click("test-connection")
        await f.runtime.finishEffects()
        let calls = await f.probe.requests
        let token = calls.first { $0.url?.host == "oauth2.googleapis.com" }!
        let vertex = calls.last!
        ledger.check(calls.count == 3 && token.httpMethod == "POST" && String(decoding: token.httpBody!, as: UTF8.self).contains("grant_type=refresh_token"), "real Vertex auth refresh executes through isolated ADC and URLSession protocol boundary")
        let json = try JSONSerialization.jsonObject(with: vertex.httpBody!) as! [String: Any]
        let contents = json["contents"] as! [[String: Any]]
        let parts = contents[0]["parts"] as! [[String: Any]]
        ledger.check(vertex.url!.path == "/v1/projects/r2-project-2/locations/global/publishers/google/models/gemini-3.5-flash:countTokens" && vertex.httpMethod == "POST" && parts[0]["text"] as? String == "Echo connection check." && vertex.value(forHTTPHeaderField: "Authorization") == "Bearer r2-fixture-token" && !String(decoding: vertex.httpBody!, as: UTF8.self).contains("inlineData"), "actual Vertex countTokens builder is project/model scoped and text-only, not generation/audio")
        ledger.check(f.field("connection-status").stringValue == "Connected" && f.field("connection-detail").stringValue.contains("Gemini"), "Vertex parser result flows through real runtime into native Connected")
        for (reply, expected) in [(ReviewURLProtocol.Reply.rejected(403), "HTTP 403"), (.malformed, "unreadable"), (.timeout, "timed out after 15 seconds")] {
            ReviewURLProtocol.state.withLock { $0.reply = reply }
            f.click("test-connection")
            await f.runtime.finishEffects()
            ledger.check(f.field("connection-status").stringValue == "Check failed" && f.field("connection-detail").stringValue.contains(expected) && f.button("test-connection").isEnabled, "actual HTTP adapter/parser failure reaches timely visible retryable state: \(expected)")
        }
        ReviewURLProtocol.state.withLock { $0.reply = .normal }
        f.click("test-connection")
        await f.runtime.finishEffects()
        ledger.check(f.runtime.state.setup.isConnected, "explicit native retry reconnects selected provider")
        f.permissions = .init(microphone: .denied, accessibility: true, postEvents: false, listenEvents: false)
        await f.runtime.refresh(); await f.runtime.finishEffects()
        ledger.check(f.field("accessibility-detail").stringValue.contains("PostEvent access is missing") && f.field("accessibility-detail").stringValue.contains("relaunch") && f.field("input-monitoring-detail").stringValue.contains("polling fallback") && !f.field("readiness-banner").stringValue.contains("Ready"), "permission loss renders differentiated guidance and removes ready claim")
        let beforeActions = f.actions
        f.click("advanced-disclosure")
        ledger.check(f.actions == beforeActions && !f.view("advanced-content").isHiddenOrHasHiddenAncestor, "Advanced disclosure alone has no I/O effects")
        for id in ["request-microphone", "request-accessibility", "request-input-monitoring", "run-diagnostics", "run-output-test", "open-privacy-settings"] { f.click(id) }
        await f.runtime.finishEffects()
        ledger.check(f.permissionRequests == 3 && f.actions.contains("diagnostics") && f.actions.contains("output") && f.actions.contains("privacy"), "actual Grant/Advanced buttons reach only explicit injected boundaries")
        ledger.check(f.audio.snapshot().starts == 0 && f.audio.snapshot().output.isEmpty, "setup/Test/diagnostic-spy paths never start recorder or emit dictation output")
        let document = (f.view("setup-scroll") as! NSScrollView).documentView!
        f.root.layoutSubtreeIfNeeded(); document.layoutSubtreeIfNeeded()
        for id in ["engine-card", "microphone-card", "keyboard-card", "login-card", "ready-hint", "diagnostics-detail"] {
            let control = f.view(id), rect = f.view(id).convert(f.view(id).bounds, to: document)
            ledger.check(rect.minX >= -1 && rect.maxX <= document.bounds.width + 1 && rect.height > 0 && rect.maxY <= document.bounds.height + 1 && !control.isHiddenOrHasHiddenAncestor, "actual minimum-width layout bounds: \(id)")
        }
        traceLayout(f, mode: "minimum-blocked-advanced", ledger: ledger)
        try offscreen(document, named: "synthetic-setup-gemini-advanced-minimum", ledger: ledger)
        f.permissions = .init(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true)
        await f.runtime.refresh(); await f.runtime.finishEffects()
        f.click("advanced-disclosure")
        f.delegate.windowController.window!.setContentSize(NSSize(width: 700, height: 1000))
        f.root.layoutSubtreeIfNeeded()
        traceLayout(f, mode: "ready", ledger: ledger)
        try offscreen(document, named: "synthetic-setup-gemini-ready", ledger: ledger)
        try await f.cleanup()
    }

    @MainActor
    static func traceLayout(_ fixture: ReviewFixture, mode: String, ledger: ReviewLedger) {
        let document = (fixture.view("setup-scroll") as! NSScrollView).documentView!
        document.layoutSubtreeIfNeeded()
        let fields = allViews(document).compactMap { $0 as? NSTextField }
        let title = fields.first { $0.stringValue == "Echo" }!
        let subtitle = fields.first { $0.stringValue == "Hold right Option to dictate. Release to transcribe and insert." }!
        let views: [(String, NSView)] = [("title", title), ("subtitle", subtitle)] + ["engine-card", "microphone-card", "keyboard-card", "login-card"].map { ($0, fixture.view($0)) }
        for (name, view) in views {
            let rect = view.convert(view.bounds, to: document)
            ledger.event("layout.native:\(mode):\(name):frame=\(NSStringFromRect(rect)):centerX=\(rect.midX):documentCenterX=\(document.bounds.midX):ambiguous=\(view.hasAmbiguousLayout)")
        }
        ledger.event("layout.native:\(mode):columnAlignment=\((title.superview as! NSStackView).alignment.rawValue)")
    }

    @MainActor
    static func loginPolicies(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC006/007 login default/failure/latest-intent/observed truth")
        let f = try ReviewFixture("login-default", ledger: ledger)
        f.persistLoginFails = true
        await f.launch(loginLaunch: true)
        f.click("test-connection"); await f.runtime.finishEffects()
        ledger.check(f.runtime.state.setupReadiness.isSetupComplete && f.loginSystem.registrations == 0 && f.field("login-detail").stringValue.contains("Couldn't save preference"), "first completed setup persistence failure blocks actual login adapter registration")
        f.persistLoginFails = false
        f.click("retry-login"); await f.runtime.finishEffects()
        let persistedOn = try AppConfig.loadLoginPreference(from: f.configURL).get()
        ledger.check(f.loginSystem.registrations == 1 && persistedOn == true && f.field("login-status").stringValue == "On", "explicit Retry persists true before actual login adapter register and observed On")
        for _ in 0..<3 { await f.runtime.refresh(); await f.runtime.finishEffects() }
        f.permissions = .init(microphone: .granted, accessibility: false, postEvents: false, listenEvents: true)
        await f.runtime.refresh(); await f.runtime.finishEffects()
        f.permissions = .init(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true)
        await f.runtime.refresh(); await f.runtime.finishEffects()
        ledger.check(f.loginSystem.registrations == 1, "repeated refresh/readiness never repeats once-only default login operation")
        f.loginSystem.native = .notRegistered
        await f.runtime.refresh(); await f.runtime.finishEffects()
        ledger.check(f.runtime.state.login.desired == true && f.field("login-status").stringValue == "Off" && f.loginSystem.registrations == 1, "Refresh reports OS-disabled truth without countermanding it or changing requested On")
        f.loginSystem.native = .enabled
        f.loginSystem.unregisterFailure = LoginSystemFailure("review policy denied unregister")
        f.click("login-enabled"); await f.runtime.finishEffects()
        ledger.check(f.button("login-enabled").state == .off && f.field("login-status").stringValue == "On" && f.field("login-detail").stringValue.contains("Couldn't disable") && f.field("login-detail").stringValue.contains("Requested: Off"), "failed native-adapter disable honestly shows requested Off versus actual On with reason")
        f.loginSystem.unregisterFailure = nil
        f.click("retry-login"); await f.runtime.finishEffects()
        ledger.check(f.field("login-status").stringValue == "Off" && f.runtime.state.login.desired == false, "explicit disable Retry reconciles actual Off")
        try await f.cleanup()

        let latest = try ReviewFixture("login-latest", ledger: ledger, preference: false)
        await latest.launch()
        latest.login.holdEnable = true
        latest.click("login-enabled")
        await latest.login.wait()
        latest.click("login-enabled")
        ledger.check(latest.runtime.state.login.desired == false && latest.button("login-enabled").state == .off, "new native Off remains desired while previous enable completion is held")
        latest.login.release()
        await latest.runtime.finishEffects()
        ledger.check(latest.loginSystem.registrations == 1 && latest.loginSystem.unregistrations == 1 && latest.field("login-status").stringValue == "Off" && latest.runtime.state.login.pending == nil, "latest login intent serialized through real adapter; old On completion cannot win")
        try await latest.cleanup()

        let legacy = try ReviewFixture("login-legacy", ledger: ledger)
        legacy.loginSystem.legacyData = try LegacyLoginItem(bundleURL: legacy.loginSystem.bundle, disabled: false).plistData().get()
        legacy.loginSystem.legacyNative = .enabled
        await legacy.launch()
        legacy.click("test-connection"); await legacy.runtime.finishEffects()
        ledger.check(legacy.loginSystem.registrations == 0 && legacy.runtime.state.login.observed?.status == .enabled, "actual login adapter adopts verified legacy fixture without second backend")
        legacy.click("login-enabled"); await legacy.runtime.finishEffects()
        ledger.check(legacy.loginSystem.legacyDisabled == true && legacy.field("login-status").stringValue == "Off" && legacy.loginSystem.unregistrations == 0, "legacy Off uses pure launchctl command through fake boundary; durable Off visible")
        try await legacy.cleanup()
    }

    @MainActor
    static func staleConnections(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC002/003 stale config, identity and ADC observations")
        let f = try ReviewFixture("stale", ledger: ledger)
        await f.launch()
        await f.probe.setHeld(true)
        f.click("test-connection"); await f.probe.wait(1)
        f.edit("openai-api-key", "r2-key-B"); f.click("save-settings")
        // Retirement is finite; the held provider request is deliberately not drained here.
        f.click("test-connection"); await f.probe.wait(2)
        await f.probe.release(2)
        await awaitState(f.runtime) { $0.setup.isConnected }
        await f.probe.release(1)
        await f.runtime.finishEffects()
        ledger.check(f.runtime.state.setup.isConnected && f.runtime.state.setup.saved?.apiKey == "r2-key-B" && f.field("connection-status").stringValue == "Connected", "late old provider completion cannot overwrite newest saved-config receipt")
        f.edit("openai-api-key", "review-draft"); f.edit("openai-api-key", "r2-key-B")
        ledger.check(!f.runtime.state.setup.isConnected && f.runtime.state.setup.connection == .untested, "edit then exact revert does not resurrect prior receipt")
        await f.probe.setHeld(false)
        f.select(.gemini); await f.runtime.finishEffects()
        await f.probe.setHeld(true)
        let prior = await f.probe.requests.count
        f.click("test-connection"); await f.probe.wait(prior + 2)
        try f.writeADC("r2-refresh-B")
        await f.probe.release(prior + 2)
        await f.runtime.finishEffects()
        ledger.check(!f.runtime.state.setup.isConnected && f.runtime.state.setup.connection == .untested, "ADC mutation during metadata request invalidates old receipt before native green state")
        await f.probe.setHeld(false)
        f.click("test-connection"); await f.runtime.finishEffects()
        let calls = await f.probe.requests
        ledger.check(f.runtime.state.setup.isConnected && calls.filter { $0.url?.host == "oauth2.googleapis.com" }.count == 2, "next Test refreshes actual token cache under new isolated ADC and reaches Connected")
        try await f.cleanup()
    }

    @MainActor
    static func repeatedTestObservations(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC002/003 repeated Test scheduling and superseded async observations")
        let f = try ReviewFixture("test-races", ledger: ledger, provider: .gemini, preference: false)
        await f.launch()
        let base = f.context.calls
        f.context.holdCalls = [base + 1, base + 2]
        f.click("test-connection"); f.click("test-connection")
        await f.context.wait(base + 2)
        f.context.release(base + 2)
        await f.probe.wait(2)
        f.context.release(base + 1)
        await f.runtime.finishEffects()
        ledger.check((await f.probe.requests).filter { $0.url!.path.hasSuffix(":countTokens") }.count == 1 && f.runtime.state.setup.isConnected, "two native taps queued before preflight completion coalesce to one provider check")
        await f.probe.setHeld(true)
        let count = (await f.probe.requests).count
        f.click("test-connection")
        await f.probe.wait(count + 1)
        let held = await f.probe.requests.count
        let postflight = f.context.calls + 1
        f.context.holdCalls.insert(postflight)
        await f.probe.release(held)
        await f.context.wait(postflight)
        await f.runtime.refresh()
        f.context.release(postflight)
        await f.runtime.finishEffects()
        if case .testing = f.runtime.state.setup.connection { ledger.check(false, "superseded postflight observation must not leave Testing hung") }
        else { ledger.check(true, "superseded postflight observation exits Testing without blessing stale result") }
        await f.probe.setHeld(false)
        f.click("test-connection"); await f.runtime.finishEffects()
        ledger.check(f.runtime.state.setup.isConnected, "native explicit retry works after observation retirement")
        try await f.cleanup()
    }

    @MainActor
    static func recordingAndLifecycle(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC004/005/008 recording, busy configuration, no replay, native lifecycle")
        let f = try ReviewFixture("recording", ledger: ledger, preference: false)
        await f.launch()
        let window = f.delegate.windowController.window!
        let content = window.contentView
        let responder = window.firstResponder
        window.performClose(nil)
        ledger.check(!f.delegate.applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared) && !f.runtime.isShutdown && f.monitors[0].stops == 0, "actual native close/delegate callback retains runtime and monitor")
        await f.consumer.setHeld(true)
        f.monitors[0].down()
        await awaitState(f.runtime) { $0.dictation.recording != nil }
        for index in 1...40 {
            let sequence = f.runtime.state.dictation.latest!.sequence
            f.audio.tick(seconds: 0.1, power: -60 + Float((index * 13) % 60))
            await awaitState(f.runtime) { ($0.dictation.latest?.sequence ?? 0) > sequence }
        }
        ledger.check(f.delegate.recordingHUD.isPresented && f.presentations == 1 && window.contentView === content && window.firstResponder === responder, "recording/meter render changes neither setup presentation/content nor process-owned responder")
        ledger.check(f.runtime.state.dictation.levels.count == 40 && f.audio.snapshot().samples == 40, "actual actor ticks feed bounded 40-level waveform; not decorative data")
        ledger.check(f.delegate.recordingHUD.panel.styleMask.contains(.nonactivatingPanel) && !f.delegate.recordingHUD.panel.canBecomeKey && !f.delegate.recordingHUD.panel.canBecomeMain && f.delegate.recordingHUD.panel.ignoresMouseEvents, "real panel is nonactivating/nonkey/floating; structural not OS focus proof")
        traceHUD(f.delegate.recordingHUD, ledger: ledger)
        try offscreen(f.delegate.recordingHUD.panel.contentView!, named: "synthetic-recording-hud", ledger: ledger)
        let old = f.runtime.state.dictation.controllerGeneration
        f.select(.gemini)
        ledger.check(f.runtime.state.dictation.controllerGeneration == old && f.runtime.state.dictation.recording?.engineLabel.contains("r2-openai-a") == true && f.controllers.count == 1, "busy selection saves new provider but pins active recorder/config/engine")
        f.monitors[0].up()
        await f.consumer.wait()
        await awaitState(f.runtime) { $0.dictation.latest?.phase == .transcribing }
        ledger.check(!f.delegate.recordingHUD.isPresented && f.audio.snapshot().stops == 1 && f.audio.snapshot().removed.isEmpty, "release stops recorder/HUD before awaited real-parser consumer; file still owned")
        f.monitors[0].down(); f.monitors[0].up()
        await f.consumer.release()
        await f.runtime.finishKeyEvents(); await f.runtime.finishEffects()
        ledger.check(f.audio.snapshot().starts == 1 && f.audio.snapshot().output == ["roundtwo openai transcript"] && f.controllers.count == 2 && f.configs.last?.provider == .gemini, "busy hotkey rejected without replay; old result completes then new owner uses saved provider")
        await f.controllers[0].handleKeyDown()
        ledger.check(f.audio.snapshot().starts == 1, "previous actual actor retired before replacement and rejects late calls")
        let showBefore = f.presentations
        ledger.check(f.delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: true) && f.presentations == showBefore + 1 && f.delegate.windowController.window === window, "Dock reopen ignores visible-HUD flag and reuses retained setup window")
        await f.consumer.setHeld(false)
        f.monitors.last!.down(); await awaitState(f.runtime) { $0.dictation.recording != nil }
        f.audio.tick(seconds: 1, power: -20)
        await awaitState(f.runtime) { ($0.dictation.recording?.elapsedSeconds ?? 0) >= 1 }
        f.monitors.last!.up(); await f.runtime.finishKeyEvents(); await f.runtime.finishEffects()
        ledger.check(f.audio.snapshot().output == ["roundtwo openai transcript", "roundtwo vertex transcript"], "future session invokes actual new Vertex transcriber/token/request/parser through fake URLSession")
        ledger.check(f.audio.snapshot().removed.count == 2 && f.presentations == showBefore + 1, "both owned audio files cleaned and no recording-triggered setup show")
        try await f.cleanup()
    }

    @MainActor
    static func retiredConsumerQuit(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC005/008 permission-retired consumer and explicit Quit cleanup")
        let f = try ReviewFixture("retired-quit", ledger: ledger, preference: false)
        await f.launch()
        await f.consumer.setHeld(true)
        f.monitors[0].down(); await awaitState(f.runtime) { $0.dictation.recording != nil }
        f.audio.tick(seconds: 1, power: -20)
        await awaitState(f.runtime) { ($0.dictation.recording?.elapsedSeconds ?? 0) >= 1 }
        f.monitors[0].up(); await f.consumer.wait()
        f.permissions = .init(microphone: .denied, accessibility: true, postEvents: true, listenEvents: true)
        await f.runtime.refresh(); await f.runtime.finishEffects()
        ledger.check(f.runtime.state.dictation.controllerGeneration == nil && !f.runtime.state.isMonitoring && !f.delegate.recordingHUD.isPresented && f.audio.snapshot().removed.isEmpty, "permission loss retires owner and feedback but keeps suspended consumer file until return")
        ledger.check(f.delegate.applicationShouldTerminate(NSApplication.shared) == .terminateLater, "actual Quit callback requests deferred termination")
        await awaitState(f.runtime) { _ in f.runtime.isShutdown }
        ledger.check(f.terminationReplies.isEmpty, "termination reply waits for previously permission-retired audio consumer")
        await f.consumer.release()
        await f.delegate.terminationTask!.value
        ledger.check(f.terminationReplies == [true] && f.audio.snapshot().removed.count == 1 && f.audio.snapshot().output.isEmpty, "Quit reply follows consumer/file cleanup and suppresses late transcript output")
        ledger.check(!f.delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: true), "terminating delegate rejects Dock reopen")
        try await f.cleanup()
    }

    @MainActor
    static func queuedEffectsOnDelegateQuit(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC005/008 queued native effects cancelled by actual delegate Quit")
        let f = try ReviewFixture("queued-quit", ledger: ledger, preference: false)
        f.permissions = .init(microphone: .notRequested, accessibility: false, postEvents: false, listenEvents: false)
        await f.launch()
        f.click("test-connection")
        f.click("login-enabled")
        f.click("request-microphone")
        f.click("request-accessibility")
        f.click("request-input-monitoring")
        f.click("advanced-disclosure")
        f.click("run-output-test")
        // Synchronous MainActor actions above only queue tasks. Actual lifecycle callback follows
        // before relinquishing MainActor; no effect is allowed to begin after Quit is requested.
        ledger.event("quit.request-boundary")
        _ = f.delegate.applicationShouldTerminate(NSApplication.shared)
        ledger.check(f.runtime.isShutdown && f.terminationReplies.isEmpty, "C001 native Quit synchronously revokes runtime admission but defers termination reply")
        await f.delegate.terminationTask!.value
        await f.runtime.finishEffects()
        ledger.check(f.loginSystem.registrations == 0 && f.permissionRequests == 0 && !f.actions.contains("output"), "actual delegate Quit cancels all queued OS/output effects before entering injected boundary")
        ledger.check((await f.probe.requests).isEmpty, "actual delegate Quit prevents queued Test from entering HTTP/auth boundary")
        ledger.event("queued-quit.observed registrations=\(f.loginSystem.registrations) permissionRequests=\(f.permissionRequests) actions=\(f.actions)")
        try await f.cleanup()
    }

    @MainActor
    static func externallyObservedFutureConfig(_ ledger: ReviewLedger) async throws {
        ledger.event("SCENARIO UC002/008 Test observes external config before next dictation")
        let f = try ReviewFixture("observed-config", ledger: ledger, preference: false)
        await f.launch()
        let original = f.runtime.state.dictation.controllerGeneration
        var external = PersistedConfig(provider: "gemini", apiKey: "r2-key-A", model: "r2-openai-a", endpoint: "https://r2.invalid/proxy/v1/audio/transcriptions", geminiProject: "r2-external-project", geminiLocation: "global", geminiModel: "r2-new-model", launchAtLogin: false)
        external.geminiModel = "r2-new-model"
        precondition(AppConfig.write(external, to: f.configURL))
        await f.probe.setHeld(true)
        f.click("test-connection")
        await f.probe.wait(2)
        ledger.check(f.runtime.state.setup.saved?.provider == .gemini && f.runtime.state.setup.draft.provider == .gemini, "Test preflight actually observes external selected-provider change and rerenders it")
        f.monitors.last!.down()
        await awaitState(f.runtime) { $0.dictation.recording != nil }
        ledger.event("observed-config.recording-engine:\(f.runtime.state.dictation.recording!.engineLabel)")
        ledger.check(f.runtime.state.dictation.recording?.engineLabel.contains("r2-new-model") == true && f.runtime.state.dictation.controllerGeneration != original, "next idle dictation uses newly observed effective config without waiting for Test network completion")
        f.audio.tick(seconds: 1, power: -20)
        await awaitState(f.runtime) { ($0.dictation.recording?.elapsedSeconds ?? 0) >= 1 }
        f.monitors.last!.up(); await f.runtime.finishKeyEvents()
        await f.probe.release(2)
        await f.runtime.finishEffects()
        try await f.cleanup()
    }
}

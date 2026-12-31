import AppKit
import XCTest

@testable import Erlo

@MainActor
final class WindowLifecycleTests: OfflineTestCase {
    func testActualLaunchAndLoginLaunchUseSameMainWindowAndKeepServiceRegistrationBoundary() async throws {
        for loginLaunch in [false, true] {
            let fixture = try MainPageFixture()
            let ledger = LifecycleLedger()
            let delegate = makeDelegate(fixture, ledger)
            let notification = Notification(name: NSApplication.didFinishLaunchingNotification,
                object: NSApplication.shared, userInfo: ["fixture-login-launch": loginLaunch])
            delegate.applicationDidFinishLaunching(notification)
            await delegate.launchTask?.value
            await delegate.runtime.finishEffects()
            delegate.applicationDidFinishLaunching(notification)
            XCTAssertEqual(ledger.shownWindows, [ObjectIdentifier(delegate.windowController)])
            XCTAssertEqual(ledger.registrations, 1)
            XCTAssertEqual(fixture.monitors.count, 1)
            XCTAssertEqual(fixture.monitors[0].startCount, 1)
            XCTAssertEqual(delegate.windowController.window?.contentView?.identifier?.rawValue, "setup-page")
            XCTAssertFalse(delegate.recordingHUD.isPresented)
            XCTAssertFalse(delegate.windowController.window?.isVisible ?? true, "injected presentation never shows native window")
            await delegate.runtime.shutdown()
            fixture.cleanup()
        }
    }

    func testCloseKeepsActualActorAndMonitorAliveDockReopensOriginalEvenWhenHUDIsVisible() async throws {
        let fixture = try MainPageFixture()
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        let original = try XCTUnwrap(delegate.windowController.window)
        original.performClose(nil)
        XCTAssertFalse(delegate.applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared))
        XCTAssertEqual(fixture.monitors[0].stopCount, 0)
        XCTAssertFalse(delegate.runtime.isShutdown)
        fixture.monitors[0].down()
        await waitForState(delegate.runtime) { $0.dictation.recording != nil }
        XCTAssertTrue(delegate.recordingHUD.isPresented)
        XCTAssertEqual(ledger.hudShows, 1)
        XCTAssertEqual(ledger.shownWindows.count, 1, "recording feedback never presents setup")
        XCTAssertTrue(delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: true))
        XCTAssertTrue(delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: false))
        XCTAssertTrue(delegate.windowController.window === original)
        XCTAssertEqual(ledger.shownWindows, Array(repeating: ObjectIdentifier(delegate.windowController), count: 3))
        XCTAssertEqual(fixture.monitors.count, 1)
        original.performClose(nil)
        XCTAssertTrue(delegate.recordingHUD.isPresented)
        XCTAssertEqual(fixture.audio.snapshot().stopCount, 0)
        fixture.audio.configure { $0.time = 10.5 }
        fixture.monitors[0].up()
        await delegate.runtime.finishKeyEvents()
        await waitForState(delegate.runtime) { $0.dictation.latest?.phase == .idle }
        XCTAssertFalse(delegate.recordingHUD.isPresented)
        XCTAssertEqual(ledger.hudHides, 1)
        XCTAssertEqual(fixture.audio.snapshot().outputTexts, ["hello world"])
        XCTAssertEqual(ledger.shownWindows.count, 3)
        await delegate.runtime.shutdown()
        fixture.cleanup()
    }

    func testQuitRetiresImmediatelyButTerminationReplyWaitsForActualAudioConsumerCleanup() async throws {
        let fixture = try MainPageFixture()
        fixture.audio.configure { $0.transcribeResult = nil }
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        fixture.monitors[0].down()
        await waitForState(delegate.runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 10.5 }
        fixture.monitors[0].up()
        await fixture.audio.wait(for: .transcriptions(1))
        await waitForState(delegate.runtime) { $0.dictation.latest?.phase == .transcribing }
        XCTAssertEqual(delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
        await waitForShutdown(delegate.runtime)
        XCTAssertEqual(fixture.monitors[0].stopCount, 1)
        XCTAssertFalse(delegate.recordingHUD.isPresented)
        XCTAssertEqual(ledger.terminationReplies, [])
        XCTAssertTrue(fixture.audio.snapshot().removedFiles.isEmpty)
        XCTAssertFalse(delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: true))
        fixture.monitors[0].down()
        fixture.audio.completeTranscription(.success("late output must be rejected"))
        await delegate.terminationTask?.value
        XCTAssertEqual(ledger.terminationReplies, [true])
        XCTAssertEqual(ledger.removedAtTermination, [1], "owned file cleanup precedes authorization to exit")
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
        XCTAssertNil(delegate.runtime.state.dictation.recording)
        XCTAssertEqual(ledger.shownWindows.count, 1)
        fixture.cleanup()
    }

    func testActualNativeControlsRouteThroughDelegateStoreEffectsAndRealProviderValidator() async throws {
        let fixture = try MainPageFixture()
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        let root = try XCTUnwrap(delegate.windowController.window?.contentView)
        let test: NSButton = try control("test-connection", root)
        test.performClick(nil)
        await delegate.runtime.finishEffects()
        let connection: NSTextField = try control("connection-status", root)
        let detail: NSTextField = try control("connection-detail", root)
        XCTAssertEqual(connection.stringValue, "Connected")
        XCTAssertTrue(detail.stringValue.contains("API checked"))
        XCTAssertEqual(fixture.login.operations, [true])
        let advanced: NSButton = try control("advanced-disclosure", root)
        advanced.performClick(nil)
        XCTAssertTrue(delegate.runtime.state.advancedIsExpanded)
        XCTAssertTrue(fixture.actions.isEmpty)
        let diagnostics: NSButton = try control("run-diagnostics", root)
        diagnostics.performClick(nil)
        XCTAssertEqual(fixture.actions, ["diagnostics"])
        let provider: NSSegmentedControl = try control("provider-selector", root)
        provider.selectedSegment = 1
        _ = provider.sendAction(provider.action, to: provider.target)
        XCTAssertEqual(AppConfig.loadForDisplay(from: fixture.configURL)?.provider, .gemini)
        await delegate.runtime.finishEffects()
        test.performClick(nil)
        await delegate.runtime.finishEffects()
        XCTAssertEqual(connection.stringValue, "Connected")
        XCTAssertTrue(detail.stringValue.contains("Gemini"))
        let requests = await fixture.probe.requests
        XCTAssertEqual(requests.map { $0.url?.host }, ["api.openai.com", "oauth2.googleapis.com", "aiplatform.googleapis.com"])
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
        XCTAssertEqual(fixture.audio.snapshot().startCount, 0)
        XCTAssertEqual(ledger.shownWindows.count, 1)
        await delegate.runtime.shutdown()
        fixture.cleanup()
    }

    func testNativeRefreshPermissionRetirementSuppressesConsumerReleasedBeforeActorShutdownIsScheduled() async throws {
        let fixture = try MainPageFixture()
        fixture.audio.configure { $0.transcribeResult = nil }
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        fixture.monitors[0].down()
        await waitForState(delegate.runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 10.5 }
        fixture.monitors[0].up()
        await fixture.audio.wait(for: .transcriptions(1))
        await waitForState(delegate.runtime) { $0.dictation.latest?.phase == .transcribing }
        let render = delegate.runtime.onRender
        var releasedAtRetirement = false
        delegate.runtime.onRender = { state in
            render?(state)
            if state.microphonePermission == .denied, state.dictation.controllerGeneration == nil, !releasedAtRetirement {
                // Actual reconcileController sends retired generation BEFORE scheduling old actor.shutdown.
                releasedAtRetirement = true
                fixture.audio.completeTranscription(.success("must not output after permission retirement"))
            }
        }
        fixture.permissions = MainPagePermissions(microphone: .denied, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
        let root = try XCTUnwrap(delegate.windowController.window?.contentView)
        let advanced: NSButton = try control("advanced-disclosure", root)
        advanced.performClick(nil)
        let refresh: NSButton = try control("refresh-status", root)
        refresh.performClick(nil)
        await delegate.runtime.finishEffects()
        await delegate.runtime.finishKeyEvents()
        XCTAssertTrue(releasedAtRetirement)
        XCTAssertFalse(delegate.runtime.isShutdown, "ordinary permission retirement remains non-Quit")
        XCTAssertNil(delegate.runtime.state.dictation.controllerGeneration)
        XCTAssertEqual(fixture.monitors[0].stopCount, 1)
        XCTAssertEqual(fixture.audio.snapshot().removedFiles.count, 1)
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty, "runtime retirement must revoke output before asynchronously entering actor.shutdown")
        delegate.runtime.onRender = render
        await delegate.runtime.shutdown()
        fixture.cleanup()
    }

    func testActualDelegateQuitSynchronouslyRejectsQueuedNativeLoginPermissionAndOutputEffects() async throws {
        let fixture = try MainPageFixture()
        XCTAssertNoThrow(try AppConfig.save(launchAtLogin: false, to: fixture.configURL).get())
        fixture.permissions = MainPagePermissions(microphone: .notRequested, accessibility: false, postEvents: false, preflightListenEventAccess: false, iohidListenAccess: .unknown)
        let ledger = LifecycleLedger()
        var nativeLoginActions: [String] = []
        let bundle = fixture.directory.appendingPathComponent("Erlo.app")
        let login = LoginItemAdapter(legacyPlistURL: fixture.directory.appendingPathComponent("com.echo.app.plist"),
            dependencies: LoginAdapterDependencies(currentBundleURL: bundle, userID: 123,
                bundleInfo: { url in LoginBundleInfo(bundleURL: url, identifier: "com.echo.app", packageType: "APPL",
                    executableName: "Erlo", executableURL: url.appendingPathComponent("Contents/MacOS/Erlo"), isExecutable: true) },
                readLegacyPlist: { _ in .success(nil) }, removeLegacyPlist: { _ in .success(()) },
                mainAppStatus: { .notRegistered }, legacyStatus: { _ in .notRegistered },
                registerMainApp: { nativeLoginActions.append("register"); return .success(()) },
                unregisterMainApp: { nativeLoginActions.append("unregister"); return .success(()) },
                runCommand: { _ in nativeLoginActions.append("command"); return .failure(LoginSystemFailure("unexpected fixture command")) }))
        let delegate = makeDelegate(fixture, ledger, loginAdapter: login)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        let root = try XCTUnwrap(delegate.windowController.window?.contentView)
        // Deliberately no suspension between native actions and the actual delegate Quit boundary.
        for id in ["test-connection", "login-enabled", "request-microphone", "request-accessibility",
                   "request-input-monitoring", "advanced-disclosure", "run-output-test"] {
            let button: NSButton = try control(id, root)
            XCTAssertTrue(button.isEnabled, id)
            button.performClick(nil)
        }
        XCTAssertTrue(fixture.actions.isEmpty)
        XCTAssertTrue(nativeLoginActions.isEmpty)
        XCTAssertEqual(delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
        XCTAssertTrue(delegate.runtime.isShutdown, "eligibility is retired BEFORE the native callback returns")
        XCTAssertEqual(ledger.terminationReplies, [], "synchronous retirement is not immediate termination")
        await delegate.terminationTask?.value
        await delegate.runtime.finishEffects()
        XCTAssertTrue(nativeLoginActions.isEmpty, "actual LoginItemAdapter never enters OS/register boundary after Quit")
        XCTAssertTrue(fixture.actions.isEmpty, "Grant/delay/output boundaries never enter after Quit")
        let requests = await fixture.probe.requests
        XCTAssertTrue(requests.isEmpty, "queued Test never enters HTTP/auth")
        XCTAssertEqual(ledger.terminationReplies, [true])
        XCTAssertEqual(fixture.audio.snapshot().startCount, 0)
        fixture.cleanup()
    }

    func testActualDelegateQuitPreventsQueuedHotkeyActorEntryBeforeYield() async throws {
        let fixture = try MainPageFixture()
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        fixture.monitors[0].down()
        fixture.monitors[0].up()
        XCTAssertEqual(delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
        XCTAssertTrue(delegate.runtime.isShutdown)
        XCTAssertEqual(fixture.monitors[0].stopCount, 1)
        await delegate.terminationTask?.value
        await delegate.runtime.finishKeyEvents()
        XCTAssertEqual(fixture.audio.snapshot().startCount, 0)
        XCTAssertTrue(fixture.audio.snapshot().transcribedFiles.isEmpty)
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
        XCTAssertEqual(ledger.terminationReplies, [true])
        fixture.cleanup()
    }

    func testActualTestPreflightReplacesIdleExternalProviderCredentialsAndModelWhileProbeIsHeld() async throws {
        for provider in TranscriptionProvider.allCases {
            let fixture = try MainPageFixture()
            let ledger = LifecycleLedger()
            let delegate = makeDelegate(fixture, ledger)
            delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
            await delegate.launchTask?.value
            await delegate.runtime.finishEffects()
            let generation = delegate.runtime.state.dictation.controllerGeneration
            let oldMonitor = fixture.monitors[0]
            let newModel = provider == .openai ? "fixture-new-openai" : "fixture-new-gemini"
            XCTAssertTrue(AppConfig.write(PersistedConfig(provider: provider.rawValue, apiKey: "fixture-new-key",
                model: newModel, geminiProject: "fixture-new-project", geminiModel: newModel), to: fixture.configURL))
            await fixture.probe.setHeld(true)
            let root = try XCTUnwrap(delegate.windowController.window?.contentView)
            let test: NSButton = try control("test-connection", root)
            test.performClick(nil)
            await fixture.probe.waitForRequests(provider == .openai ? 1 : 2)
            await waitForState(delegate.runtime) { $0.isMonitoring && $0.dictation.controllerGeneration != generation }
            XCTAssertEqual(oldMonitor.stopCount, 1, "old owner retired without waiting for metadata response")
            XCTAssertEqual(fixture.controllers.count, 2)
            XCTAssertEqual(fixture.controllerConfigs.last?.provider, provider)
            XCTAssertEqual(fixture.controllerConfigs.last?.apiKey, "fixture-new-key")
            XCTAssertEqual(fixture.controllerConfigs.last?.selectedModel, newModel)
            if case .testing = delegate.runtime.state.setup.connection {} else { XCTFail("probe must still be held") }
            let requests = await fixture.probe.requests
            XCTAssertTrue(try XCTUnwrap(requests.last?.url?.absoluteString).contains(newModel))
            if provider == .openai { XCTAssertEqual(requests.last?.value(forHTTPHeaderField: "Authorization"), "Bearer fixture-new-key") }
            let providerControl: NSSegmentedControl = try control("provider-selector", root)
            XCTAssertEqual(providerControl.selectedSegment, TranscriptionProvider.allCases.firstIndex(of: provider))
            fixture.monitors.last?.down()
            await waitForState(delegate.runtime) { $0.dictation.recording != nil }
            XCTAssertEqual(delegate.runtime.state.dictation.recording?.engineLabel, fixture.controllerConfigs.last?.engineLabel)
            fixture.audio.configure { $0.time = 10.5 }
            fixture.monitors.last?.up()
            await delegate.runtime.finishKeyEvents()
            await waitForState(delegate.runtime) { $0.dictation.latest?.phase == .idle }
            XCTAssertEqual(fixture.audio.snapshot().startCount, 1, "no replay of an old/blocked down")
            await fixture.probe.release(0)
            await delegate.runtime.finishEffects()
            XCTAssertTrue(delegate.runtime.state.setup.isConnected)
            await delegate.runtime.shutdown()
            fixture.cleanup()
        }
    }

    func testActualTestPreflightBlocksInvalidOrMissingExternalSettingsBeforeNewHotkey() async throws {
        for missing in [false, true] {
            let fixture = try MainPageFixture()
            let ledger = LifecycleLedger()
            let delegate = makeDelegate(fixture, ledger)
            delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
            await delegate.launchTask?.value
            await delegate.runtime.finishEffects()
            let oldMonitor = fixture.monitors[0]
            let oldController = fixture.controllers[0]
            if missing {
                guard fixture.configURL.standardizedFileURL == fixture.directory.standardizedFileURL.appendingPathComponent("config.json") else {
                    XCTFail("unexpected delete target"); return
                }
                try FileManager.default.removeItem(at: fixture.configURL)
            } else {
                XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "openai", apiKey: ""), to: fixture.configURL))
            }
            let root = try XCTUnwrap(delegate.windowController.window?.contentView)
            let test: NSButton = try control("test-connection", root)
            test.performClick(nil)
            await delegate.runtime.finishEffects()
            XCTAssertNil(delegate.runtime.state.config)
            XCTAssertFalse(delegate.runtime.state.isMonitoring)
            XCTAssertFalse(test.isEnabled)
            XCTAssertEqual(oldMonitor.stopCount, 1)
            oldMonitor.down()
            await oldController.handleKeyDown()
            await delegate.runtime.finishKeyEvents()
            XCTAssertEqual(fixture.audio.snapshot().startCount, 0, "retired actor and stale monitor cannot start old settings")
            let requests = await fixture.probe.requests
            XCTAssertTrue(requests.isEmpty)
            XCTAssertEqual(fixture.controllers.count, 1)
            await delegate.runtime.shutdown()
            fixture.cleanup()
        }
    }

    func testActualTestExternalObservationPreservesBusyPinnedSessionAndDoesNotReplayDown() async throws {
        let fixture = try MainPageFixture()
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        fixture.monitors[0].down()
        await waitForState(delegate.runtime) { $0.dictation.recording != nil }
        let pinned = delegate.runtime.state.dictation.recording?.engineLabel
        let generation = delegate.runtime.state.dictation.controllerGeneration
        XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "gemini", apiKey: "fixture-key", geminiProject: "fixture-new-project",
            geminiModel: "fixture-new-gemini"), to: fixture.configURL))
        await fixture.probe.setHeld(true)
        let root = try XCTUnwrap(delegate.windowController.window?.contentView)
        let test: NSButton = try control("test-connection", root)
        test.performClick(nil)
        await fixture.probe.waitForRequests(2)
        XCTAssertEqual(delegate.runtime.state.setup.saved?.provider, .gemini)
        XCTAssertEqual(delegate.runtime.state.dictation.recording?.engineLabel, pinned)
        XCTAssertEqual(fixture.controllers.count, 1)
        fixture.monitors[0].down()
        fixture.audio.configure { $0.time = 10.5 }
        fixture.monitors[0].up()
        await delegate.runtime.finishKeyEvents()
        await waitForState(delegate.runtime) { $0.isMonitoring && $0.dictation.controllerGeneration != generation }
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1, "busy down was not replayed on replacement")
        XCTAssertEqual(fixture.controllerConfigs.last?.provider, .gemini)
        fixture.monitors.last?.down()
        await waitForState(delegate.runtime) { $0.dictation.recording != nil }
        XCTAssertEqual(delegate.runtime.state.dictation.recording?.engineLabel, "Gemini (Vertex) · fixture-new-gemini")
        await fixture.probe.release(0)
        await delegate.runtime.finishEffects()
        await delegate.runtime.shutdown()
        fixture.cleanup()
    }

    func testReturningToTheAppRechecksPermissionsWithoutRelaunch() async throws {
        let fixture = try MainPageFixture()
        fixture.permissions = MainPagePermissions(microphone: .granted, accessibility: false,
                                                  postEvents: false, preflightListenEventAccess: false, iohidListenAccess: .unknown)
        let ledger = LifecycleLedger()
        let delegate = makeDelegate(fixture, ledger)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        await delegate.launchTask?.value
        await delegate.runtime.finishEffects()
        XCTAssertTrue(delegate.runtime.state.setupReadiness.blockers.contains(.keyboardOutput))
        XCTAssertTrue(delegate.runtime.state.setupReadiness.blockers.contains(.inputMonitoring))
        XCTAssertEqual(delegate.runtime.state.inputMonitoringAccess, .unknown)
        let root = try XCTUnwrap(delegate.windowController.window?.contentView)
        let detail: NSTextField = try control("input-monitoring-detail", root)
        XCTAssertTrue(detail.stringValue.contains("required to complete setup"))

        fixture.permissions = MainPagePermissions(microphone: .granted, accessibility: true,
                                                  postEvents: true, preflightListenEventAccess: false, iohidListenAccess: .denied)
        delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
        await delegate.runtime.finishEffects()
        XCTAssertEqual(delegate.runtime.state.inputMonitoringAccess, .denied, "activation renders the observed tri-state")
        XCTAssertFalse(delegate.runtime.state.listenEventAccess)
        XCTAssertTrue(detail.stringValue.contains("switch off"))

        fixture.permissions = MainPagePermissions(microphone: .granted, accessibility: true,
                                                  postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
        delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
        await delegate.runtime.finishEffects()
        XCTAssertTrue(delegate.runtime.state.accessibilityTrusted)
        XCTAssertTrue(delegate.runtime.state.listenEventAccess)
        XCTAssertEqual(delegate.runtime.state.inputMonitoringAccess, .granted)
        XCTAssertFalse(delegate.runtime.state.setupReadiness.blockers.contains(.keyboardOutput))
        XCTAssertFalse(delegate.runtime.state.setupReadiness.blockers.contains(.inputMonitoring))
        XCTAssertTrue(delegate.runtime.state.setupReadiness.isSetupComplete)
        await delegate.runtime.shutdown()
        fixture.cleanup()
    }

    private func control<T: NSView>(_ id: String, _ root: NSView) throws -> T {
        try XCTUnwrap(([root] + root.subviews.flatMap(allViews)).first { $0.identifier?.rawValue == id } as? T)
    }
    private func allViews(_ root: NSView) -> [NSView] { [root] + root.subviews.flatMap(allViews) }

    private func makeDelegate(_ fixture: MainPageFixture, _ ledger: LifecycleLedger, loginAdapter: (any LoginItemManaging)? = nil) -> ErloAppDelegate {
        _ = NSApplication.shared // Construction only: no run/activation/foreground show.
        let window = ErloWindowController()
        let hud = RecordingHudController(show: { _ in ledger.hudShows += 1 }, hide: { _ in ledger.hudHides += 1 })
        return ErloAppDelegate(runtime: fixture.makeRuntime(loginAdapter: loginAdapter), windowController: window, recordingHUD: hud,
            application: ErloApplicationIO(showMainWindow: { ledger.shownWindows.append(ObjectIdentifier($0)) },
                registerServices: { _ in ledger.registrations += 1 },
                replyToTermination: { reply in
                    ledger.removedAtTermination.append(fixture.audio.snapshot().removedFiles.count)
                    ledger.terminationReplies.append(reply)
                }))
    }
}

@MainActor
private final class LifecycleLedger {
    var shownWindows: [ObjectIdentifier] = []
    var registrations = 0
    var hudShows = 0
    var hudHides = 0
    var terminationReplies: [Bool] = []
    var removedAtTermination: [Int] = []
}

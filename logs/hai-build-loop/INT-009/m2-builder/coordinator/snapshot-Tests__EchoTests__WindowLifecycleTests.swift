import AppKit
import XCTest

@testable import Echo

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

    private func control<T: NSView>(_ id: String, _ root: NSView) throws -> T {
        try XCTUnwrap(([root] + root.subviews.flatMap(allViews)).first { $0.identifier?.rawValue == id } as? T)
    }
    private func allViews(_ root: NSView) -> [NSView] { [root] + root.subviews.flatMap(allViews) }

    private func makeDelegate(_ fixture: MainPageFixture, _ ledger: LifecycleLedger) -> EchoAppDelegate {
        _ = NSApplication.shared // Construction only: no run/activation/foreground show.
        let window = EchoWindowController()
        let hud = RecordingHudController(show: { _ in ledger.hudShows += 1 }, hide: { _ in ledger.hudHides += 1 })
        return EchoAppDelegate(runtime: fixture.makeRuntime(), windowController: window, recordingHUD: hud,
            application: EchoApplicationIO(showMainWindow: { ledger.shownWindows.append(ObjectIdentifier($0)) },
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

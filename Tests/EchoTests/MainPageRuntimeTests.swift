import AppKit
import Foundation
import XCTest

@testable import Echo

@MainActor
final class MainPageRuntimeTests: OfflineTestCase {
    func testNativeOptionDeleteCancelsRecordingAndHUDWithoutTranscriptionAndAllowsNextHold() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        var shows = 0
        var hides = 0
        let hud = RecordingHudController(show: { _ in shows += 1 }, hide: { _ in hides += 1 })
        runtime.onRender = { hud.render($0.dictation) }
        await runtime.start()
        await runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.monitors.first)
        let input = HotkeyInputFixture(onKeyDown: monitor.down, onKeyUp: monitor.up, onCancel: monitor.cancel)

        try input.pressOption()
        await waitForState(runtime) { $0.dictation.recording != nil }
        XCTAssertTrue(hud.isPresented)
        fixture.audio.configure { $0.time = 30 }
        input.keysDown.insert(51)
        try input.send(.keyDown, code: 51, flags: .maskAlternate)
        await runtime.finishKeyEvents()
        await waitForState(runtime) { $0.dictation.latest?.outcome == .cancelled }
        XCTAssertFalse(hud.isPresented)
        XCTAssertEqual(shows, 1)
        XCTAssertEqual(hides, 1)
        XCTAssertEqual(fixture.audio.snapshot().stopCount, 1)
        XCTAssertEqual(fixture.audio.snapshot().removedFiles.count, 1)
        XCTAssertTrue(fixture.audio.snapshot().transcribedFiles.isEmpty)
        XCTAssertTrue(fixture.audio.snapshot().recordedTexts.isEmpty)
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
        XCTAssertTrue(runtime.state.history.entries.isEmpty)
        let history = await fixture.historyStore.load()
        XCTAssertTrue(history.entries.isEmpty)

        input.keysDown.remove(51)
        try input.send(.keyUp, code: 51, flags: .maskAlternate)
        input.poll(60)
        await runtime.finishKeyEvents()
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1)
        XCTAssertFalse(hud.isPresented)
        try input.releaseOption()
        input.poll(3)
        fixture.audio.configure { $0.time = 40 }
        try input.pressOption()
        await waitForState(runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 40.5 }
        try input.releaseOption()
        input.poll(3)
        await runtime.finishKeyEvents()
        await waitForState(runtime) { $0.dictation.latest?.phase == .idle && $0.history.entries.count == 1 }
        XCTAssertEqual(fixture.audio.snapshot().startCount, 2)
        XCTAssertEqual(fixture.audio.snapshot().transcribedFiles.count, 1)
        XCTAssertEqual(fixture.audio.snapshot().recordedTexts, ["hello world"])
        XCTAssertEqual(fixture.audio.snapshot().outputTexts, ["hello world"])
        XCTAssertFalse(hud.isPresented)
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testComboCancellationRevokesQueuedStartWithReleaseBeforeOrAfterCleanup() async throws {
        for releaseBeforeCleanup in [true, false] {
            let fixture = try MainPageFixture()
            let runtime = fixture.makeRuntime()
            await runtime.start()
            await runtime.finishEffects()
            let monitor = try XCTUnwrap(fixture.monitors.first)
            monitor.down()
            monitor.cancel()
            monitor.cancel()
            if releaseBeforeCleanup { monitor.up() }
            await runtime.finishKeyEvents()
            if !releaseBeforeCleanup { monitor.up() }
            XCTAssertEqual(fixture.audio.snapshot().startCount, 0)
            XCTAssertEqual(fixture.audio.snapshot().stopCount, 0)
            XCTAssertTrue(fixture.audio.snapshot().transcribedFiles.isEmpty)
            XCTAssertTrue(fixture.audio.snapshot().recordedTexts.isEmpty)
            XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)

            monitor.down()
            await waitForState(runtime) { $0.dictation.recording != nil }
            monitor.cancel()
            monitor.up()
            await runtime.finishKeyEvents()
            XCTAssertEqual(fixture.audio.snapshot().startCount, 1, "the next clean hold is admitted")
            XCTAssertEqual(fixture.audio.snapshot().stopCount, 1)
            await runtime.shutdown()
            fixture.cleanup()
        }
    }

    func testCancelledHoldDefersPendingControllerReplacementUntilPhysicalRelease() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.monitors.first)
        monitor.down()
        await waitForState(runtime) { $0.dictation.recording != nil }
        let generation = runtime.state.dictation.controllerGeneration
        runtime.selectProvider(.gemini)
        monitor.cancel()
        await runtime.finishKeyEvents()
        await waitForState(runtime) { $0.dictation.latest?.outcome == .cancelled }
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.dictation.controllerGeneration, generation)
        XCTAssertEqual(fixture.controllers.count, 1)
        XCTAssertEqual(monitor.stopCount, 0)
        XCTAssertTrue(fixture.audio.snapshot().transcribedFiles.isEmpty)
        monitor.up()
        await runtime.finishEffects()
        XCTAssertEqual(fixture.controllers.count, 2)
        XCTAssertNotEqual(runtime.state.dictation.controllerGeneration, generation)
        XCTAssertEqual(fixture.controllerConfigs.map(\.provider), [.openai, .gemini])
        XCTAssertEqual(monitor.stopCount, 1)
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testSuppressedHoldSurvivesConfigChangeAndPreviousTranscriptionCompletion() async throws {
        for previousTranscription in [false, true] {
            let fixture = try MainPageFixture()
            if previousTranscription { fixture.audio.configure { $0.transcribeResult = nil } }
            let runtime = fixture.makeRuntime()
            await runtime.start()
            await runtime.finishEffects()
            let monitor = try XCTUnwrap(fixture.monitors.first)
            let generation = runtime.state.dictation.controllerGeneration
            if previousTranscription {
                monitor.down()
                await waitForState(runtime) { $0.dictation.recording != nil }
                fixture.audio.configure { $0.time = 10.5 }
                monitor.up()
                await fixture.audio.wait(for: .transcriptions(1))
            }
            let input = HotkeyInputFixture(onKeyDown: monitor.down, onKeyUp: monitor.up, onCancel: monitor.cancel)
            if previousTranscription { try input.pressOption() }
            input.keysDown.insert(51)
            try input.send(.keyDown, code: 51, flags: previousTranscription ? .maskAlternate : [])
            if !previousTranscription { try input.pressOption() }
            input.keysDown.remove(51)
            try input.send(.keyUp, code: 51, flags: .maskAlternate)
            runtime.selectProvider(.gemini)
            if previousTranscription {
                fixture.audio.completeTranscription(.success(" previous dictation "))
                await runtime.finishKeyEvents()
                await waitForState(runtime) { $0.dictation.latest?.phase == .idle }
            }
            await runtime.finishEffects()
            input.poll(30)
            XCTAssertEqual(runtime.state.dictation.controllerGeneration, generation)
            XCTAssertEqual(fixture.controllers.count, 1)
            XCTAssertEqual(monitor.stopCount, 0)
            XCTAssertEqual(fixture.audio.snapshot().startCount, previousTranscription ? 1 : 0)
            XCTAssertEqual(fixture.audio.snapshot().transcribedFiles.count, previousTranscription ? 1 : 0)
            XCTAssertEqual(fixture.audio.snapshot().recordedTexts, previousTranscription ? ["previous dictation"] : [])
            XCTAssertEqual(fixture.audio.snapshot().outputTexts, previousTranscription ? ["previous dictation"] : [])
            XCTAssertEqual(runtime.state.history.entries.count, previousTranscription ? 1 : 0)

            try input.releaseOption()
            input.poll(3)
            await runtime.finishEffects()
            XCTAssertEqual(fixture.controllers.count, 2)
            XCTAssertEqual(monitor.stopCount, 1)
            XCTAssertNotEqual(runtime.state.dictation.controllerGeneration, generation)
            fixture.audio.configure { $0.time = 20 }
            let next = try XCTUnwrap(fixture.monitors.last)
            next.down()
            await waitForState(runtime) { $0.dictation.recording != nil }
            next.cancel()
            next.up()
            await runtime.finishKeyEvents()
            XCTAssertEqual(fixture.audio.snapshot().startCount, previousTranscription ? 2 : 1)
            XCTAssertEqual(fixture.audio.snapshot().transcribedFiles.count, previousTranscription ? 1 : 0)
            await runtime.shutdown()
            fixture.cleanup()
        }
    }

    func testNewComboWhilePreviousTranscriptionIsBusyDoesNotCancelItsResult() async throws {
        let fixture = try MainPageFixture()
        fixture.audio.configure { $0.transcribeResult = nil }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.monitors.first)
        monitor.down()
        await waitForState(runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 10.5 }
        monitor.up()
        await fixture.audio.wait(for: .transcriptions(1))
        monitor.down()
        monitor.cancel()
        monitor.up()
        fixture.audio.completeTranscription(.success(" previous dictation "))
        await runtime.finishKeyEvents()
        await waitForState(runtime) { $0.dictation.latest?.phase == .idle }
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1)
        XCTAssertEqual(fixture.audio.snapshot().recordedTexts, ["previous dictation"])
        XCTAssertEqual(fixture.audio.snapshot().outputTexts, ["previous dictation"])
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testCancelledActorEntryAndReturnedConsumerCannotRecordOrOutputBeforeRetirement() async {
        let audio = FeedbackRuntime()
        let controller = audio.controller()
        let cancelledDown = Task { await controller.handleKeyDown() }
        cancelledDown.cancel()
        await cancelledDown.value
        XCTAssertEqual(audio.snapshot().startCount, 0)
        await controller.handleKeyDown()
        audio.configure { $0.time = 10.5; $0.transcribeResult = nil }
        let cancelledRelease = Task { await controller.handleKeyUp() }
        cancelledRelease.cancel()
        await cancelledRelease.value
        XCTAssertEqual(audio.snapshot().stopCount, 0, "cancelled actor entry cannot start transcription")
        let consumer = Task { await controller.handleKeyUp() }
        await audio.wait(for: .transcriptions(1))
        consumer.cancel()
        // Return BEFORE requesting actor.shutdown: cancellation itself must prevent late output.
        audio.completeTranscription(.success("must not emit after cancellation"))
        await consumer.value
        XCTAssertEqual(audio.snapshot().removedFiles, [audio.snapshot().audioURL], "cleanup always precedes cancellation guard")
        XCTAssertTrue(audio.snapshot().outputTexts.isEmpty)
        XCTAssertTrue(audio.snapshot().recordedTexts.isEmpty, "a cancelled transcript never records history")
        let retirement = Task { await controller.shutdown() }
        retirement.cancel()
        await retirement.value
        let busy = await controller.isBusy()
        XCTAssertFalse(busy, "retirement cleanup itself is never suppressed by task cancellation")
    }

    func testProductionRunnerUsesActualOpenAIAndVertexProbesAndSettledLoginDefault() async throws {
        for provider in TranscriptionProvider.allCases {
            let fixture = try MainPageFixture(provider: provider)
            let runtime = fixture.makeRuntime()
            await runtime.start()
            await runtime.finishEffects()
            XCTAssertFalse(runtime.state.setup.isConnected)
            // The provider Test is advisory: saved settings + granted permissions complete
            // setup (and settle the login default) with no live API check.
            XCTAssertTrue(runtime.state.setupReadiness.isSetupComplete)
            XCTAssertEqual(fixture.login.operations, [true])
            XCTAssertEqual(try AppConfig.loadLoginPreference(from: fixture.configURL).get(), true)
            XCTAssertEqual(fixture.login.ledger, ["persist:true", "set:true"])
            runtime.requestConnectionTest()
            await runtime.finishEffects()
            XCTAssertTrue(runtime.state.setup.isConnected)
            XCTAssertEqual(fixture.login.operations, [true])
            let requests = await fixture.probe.requests
            XCTAssertEqual(requests.count, provider == .gemini ? 2 : 1)
            XCTAssertEqual(requests.last?.timeoutInterval, 15)
            XCTAssertEqual(requests.last?.url?.host, provider == .gemini ? "aiplatform.googleapis.com" : "api.openai.com")
            XCTAssertEqual(requests.last?.httpMethod, provider == .gemini ? "POST" : "GET")
            XCTAssertFalse(String(decoding: requests.last?.httpBody ?? Data(), as: UTF8.self).contains("inlineData"))
            await runtime.refresh()
            await runtime.refresh()
            await runtime.finishEffects()
            XCTAssertEqual(fixture.login.operations, [true])
            XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
            XCTAssertEqual(fixture.audio.snapshot().startCount, 0)
            await runtime.shutdown()
            fixture.cleanup()
        }
    }

    func testADCChangedDuringMetadataRequestCannotApplyGreenReceipt() async throws {
        let fixture = try MainPageFixture(provider: .gemini)
        await fixture.probe.setHeld(true)
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        runtime.requestConnectionTest()
        await fixture.probe.waitForRequests(2)
        try fixture.writeADC(refreshToken: "replacement-fixture")
        await fixture.probe.release(0)
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.setup.connection, .untested)
        XCTAssertFalse(runtime.state.setup.isConnected)
        XCTAssertEqual(fixture.login.operations, [true], "login default settles once setup completes")
        await fixture.probe.setHeld(false)
        runtime.requestConnectionTest()
        await runtime.finishEffects()
        XCTAssertTrue(runtime.state.setup.isConnected)
        let requestCount = await fixture.probe.requestCount()
        XCTAssertEqual(requestCount, 4, "changed ADC must refresh again before metadata")
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testRepeatedTestTapsEditRevertAndOldResponseCannotBlessNewSave() async throws {
        let fixture = try MainPageFixture()
        await fixture.probe.setHeld(true)
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        runtime.requestConnectionTest()
        await fixture.probe.waitForRequests(1)
        runtime.requestConnectionTest()
        var draft = runtime.state.setup.draft
        draft.apiKey = "edited-fixture"
        runtime.edit(draft)
        draft.apiKey = "fixture-key"
        runtime.edit(draft)
        XCTAssertEqual(runtime.state.setup.connection, .untested)
        await fixture.probe.release(0)
        // The second tap was made while the first identity was active; don't allow extra HTTP.
        await runtime.finishEffects()
        XCTAssertFalse(runtime.state.setup.isConnected)
        let requestCount = await fixture.probe.requestCount()
        XCTAssertEqual(requestCount, 1)
        runtime.saveSettings()
        await fixture.probe.setHeld(false)
        runtime.requestConnectionTest()
        await runtime.finishEffects()
        XCTAssertTrue(runtime.state.setup.isConnected)
        draft = runtime.state.setup.draft
        draft.apiKey = ""
        runtime.edit(draft)
        runtime.saveSettings()
        XCTAssertEqual(runtime.state.setup.saveFailure, .invalidProviderSettings)
        XCTAssertFalse(runtime.state.setup.isConnected)
        XCTAssertEqual(AppConfig.loadForDisplay(from: fixture.configURL)?.apiKey, "fixture-key")
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testExplicitOffAndExternalOSDisableAreNeverCountermandedByRefresh() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        runtime.send(.loginEnabledRequested(false))
        await runtime.finishEffects()
        runtime.requestConnectionTest()
        await runtime.finishEffects()
        XCTAssertTrue(runtime.state.setupReadiness.isSetupComplete)
        XCTAssertEqual(fixture.login.operations, [true, false])
        runtime.send(.loginEnabledRequested(true))
        await runtime.finishEffects()
        fixture.login.observation = .init(status: .disabled, backend: .mainApp)
        await runtime.refresh()
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.login.desired, true)
        XCTAssertEqual(runtime.state.login.observed?.status, .disabled)
        XCTAssertEqual(fixture.login.operations, [true, false, true])
        runtime.send(.loginRetryRequested)
        await runtime.finishEffects()
        XCTAssertEqual(fixture.login.operations, [true, false, true, true])
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testBusySavePinsActualActorUntilIdleThenRetiresBeforeNewOwner() async throws {
        let fixture = try MainPageFixture()
        fixture.audio.configure { $0.transcribeResult = nil }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        fixture.monitors[0].down()
        await waitForState(runtime) { $0.dictation.recording != nil }
        let oldGeneration = runtime.state.dictation.controllerGeneration
        fixture.audio.configure { $0.time = 10.5 }
        fixture.monitors[0].up()
        await fixture.audio.wait(for: .transcriptions(1))
        await waitForState(runtime) { $0.dictation.latest?.phase == .transcribing }
        runtime.selectProvider(.gemini)
        XCTAssertEqual(runtime.state.setup.saved?.provider, .gemini)
        XCTAssertEqual(runtime.state.dictation.controllerGeneration, oldGeneration)
        XCTAssertTrue(runtime.state.needsControllerReconfiguration)
        XCTAssertEqual(fixture.controllers.count, 1)
        fixture.monitors[0].down()
        fixture.monitors[0].up()
        fixture.audio.completeTranscription(.success(" pinned old result "))
        await runtime.finishKeyEvents()
        await runtime.finishEffects()
        XCTAssertEqual(fixture.audio.snapshot().outputTexts, ["pinned old result"])
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1, "busy down never replays")
        XCTAssertEqual(fixture.controllers.count, 2)
        XCTAssertNotEqual(runtime.state.dictation.controllerGeneration, oldGeneration)
        XCTAssertEqual(fixture.controllerConfigs.map(\.provider), [.openai, .gemini])
        XCTAssertEqual(fixture.monitors[0].stopCount, 1)
        let oldIsBusy = await fixture.controllers[0].isBusy()
        XCTAssertFalse(oldIsBusy)
        await fixture.controllers[0].handleKeyDown()
        XCTAssertEqual(fixture.audio.snapshot().startCount, 1, "old actual actor is retired")
        XCTAssertTrue(runtime.state.dictationStatus?.contains("inserted") == true)
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testPermissionLossRetiresInflightActorAndQuitDrainsPreviouslyRetiredAudioConsumer() async throws {
        let fixture = try MainPageFixture()
        fixture.audio.configure { $0.transcribeResult = nil }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        runtime.hotkeyDown()
        await waitForState(runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 10.5 }
        runtime.hotkeyUp()
        await fixture.audio.wait(for: .transcriptions(1))
        fixture.permissions = .init(microphone: .denied, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
        await runtime.refresh()
        await runtime.finishEffects()
        XCTAssertNil(runtime.state.dictation.controllerGeneration)
        XCTAssertFalse(runtime.state.isMonitoring)
        XCTAssertTrue(fixture.audio.snapshot().removedFiles.isEmpty)
        var quitFinished = false
        let quit = Task { await runtime.shutdown(); quitFinished = true }
        await waitForShutdown(runtime)
        XCTAssertFalse(quitFinished)
        fixture.audio.completeTranscription(.success("must not output"))
        await quit.value
        XCTAssertTrue(quitFinished)
        XCTAssertEqual(fixture.audio.snapshot().removedFiles.count, 1)
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
        fixture.cleanup()
    }

    func testQueuedEffectsNeverEnterDependencyAfterImmediateQuit() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        runtime.send(.connectionTestRequested(UUID()))
        runtime.send(.loginEnabledRequested(true))
        runtime.send(.loginRefreshRequested)
        runtime.send(.microphonePermissionRequestTapped)
        runtime.send(.accessibilityPermissionRequestTapped)
        runtime.send(.inputMonitoringPermissionRequestTapped)
        runtime.send(.outputTestRequested)
        // All sends above are synchronous MainActor work. Quit marks shutdown before they enter.
        await runtime.shutdown()
        await runtime.finishEffects()
        let requestCount = await fixture.probe.requestCount()
        XCTAssertEqual(requestCount, 0)
        XCTAssertEqual(fixture.login.operations, [true], "only the settled setup-default ran before shutdown")
        XCTAssertTrue(fixture.actions.isEmpty)
        XCTAssertEqual(fixture.monitors[0].stopCount, 1)
        XCTAssertNil(runtime.state.dictation.controllerGeneration)
        fixture.cleanup()
    }

    func testDeliberatePermissionDiagnosticOutputEffectsReachOnlyInjectedBoundaries() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        runtime.send(.advancedChanged(true))
        XCTAssertEqual(fixture.actions, [])
        runtime.send(.microphonePermissionRequestTapped)
        runtime.send(.accessibilityPermissionRequestTapped)
        runtime.send(.inputMonitoringPermissionRequestTapped)
        runtime.send(.diagnosticsRequested)
        runtime.send(.outputTestRequested)
        runtime.openPrivacySettings()
        await runtime.finishEffects()
        XCTAssertEqual(fixture.actions.sorted(), ["accessibility", "diagnostics", "inputMonitoring", "microphone", "output", "privacy", "wait-output"].sorted())
        XCTAssertEqual(runtime.state.diagnosticsText, "fixture output")
        let requestCount = await fixture.probe.requestCount()
        XCTAssertEqual(requestCount, 0)
        XCTAssertTrue(fixture.audio.snapshot().outputTexts.isEmpty)
        await runtime.shutdown()
        fixture.cleanup()
    }

    /// T-004: one Grant tap is exactly one injected attempt followed by the existing refresh, a
    /// second tap while that attempt is unanswered is ignored (SD-012), and the production branch
    /// registers then re-reads with no pane, sleep or CG request.
    func testInputMonitoringGrantTapIsSingleAttemptAndRefreshes() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        let readsBefore = fixture.permissionReads

        runtime.send(.inputMonitoringPermissionRequestTapped)
        await runtime.finishEffects()
        XCTAssertEqual(fixture.actions, ["inputMonitoring"], "one tap reaches the injected boundary exactly once")
        XCTAssertEqual(runtime.state.runtimeOverride, "fixture permission guidance")
        XCTAssertGreaterThan(fixture.permissionReads, readsBefore, "the grant action re-reads through the existing refresh")

        fixture.suspendsPermissionRequests = true
        fixture.actions.removeAll()
        runtime.send(.inputMonitoringPermissionRequestTapped)
        runtime.send(.inputMonitoringPermissionRequestTapped)
        await fixture.permissionGate.waitUntilEntered()
        XCTAssertEqual(fixture.actions, ["inputMonitoring"], "a second tap is ignored while the first attempt is in flight")
        await fixture.permissionGate.release()
        fixture.suspendsPermissionRequests = false
        await runtime.finishEffects()
        XCTAssertEqual(fixture.actions, ["inputMonitoring"], "the double tap never fans out a second attempt")

        runtime.send(.inputMonitoringPermissionRequestTapped)
        await runtime.finishEffects()
        XCTAssertEqual(fixture.actions, ["inputMonitoring", "inputMonitoring"],
                       "after the attempt finished, a later tap is a fresh attempt")

        fixture.actions.removeAll()
        runtime.send(.accessibilityPermissionRequestTapped)
        await runtime.finishEffects()
        runtime.send(.microphonePermissionRequestTapped)
        await runtime.finishEffects()
        XCTAssertEqual(fixture.actions, ["accessibility", "microphone"])
        XCTAssertFalse(fixture.actions.contains("inputMonitoring"), "the Accessibility action never requests Input Monitoring")

        let branch = try inputMonitoringGrantBranchSource()
        XCTAssertTrue(branch.contains("IOHID" + "RequestAccess(" + "kIOHIDRequestTypeListenEvent)"),
                      "the branch performs one request-access attempt")
        XCTAssertTrue(branch.contains("livePermissions()"), "the branch re-reads the observed snapshot")
        for forbidden in ["NSWorkspace" + ".shared", "Task" + ".sleep", "CG" + "RequestListenEventAccess"] {
            XCTAssertFalse(branch.contains(forbidden), "the Input Monitoring branch must not contain \(forbidden)")
        }
        await runtime.shutdown()
        fixture.cleanup()
    }

    /// T-005: launch, Refresh Status and the activation-equivalent refresh re-read the snapshot and
    /// never request Input Monitoring (which would create a launch-time prompt or row).
    func testLaunchAndRefreshNeverRequestInputMonitoring() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        let afterLaunch = fixture.permissionReads
        XCTAssertGreaterThan(afterLaunch, 0, "launch reads the injected permission snapshot")
        XCTAssertTrue(fixture.actions.isEmpty, "launch never requests a permission")

        await runtime.refresh()
        await runtime.finishEffects()
        XCTAssertGreaterThan(fixture.permissionReads, afterLaunch, "Refresh Status re-reads the snapshot")
        XCTAssertTrue(fixture.actions.isEmpty)

        let afterRefresh = fixture.permissionReads
        runtime.requestRefresh()
        await runtime.finishEffects()
        XCTAssertGreaterThan(fixture.permissionReads, afterRefresh, "activation re-reads the snapshot")
        XCTAssertTrue(fixture.actions.isEmpty, "no launch/refresh/activation path requests Input Monitoring")
        await runtime.shutdown()
        fixture.cleanup()
    }

    private func inputMonitoringGrantBranchSource() throws -> String {
        let sourceURL = TestPaths.worktreeRoot.appendingPathComponent("Sources/superwhisper/MainPageRuntime.swift")
        let source = try String(contentsOf: sourceURL, encoding: .utf8)
        let lines = source.components(separatedBy: "\n")
        let requestSwitch = try XCTUnwrap(lines.firstIndex { $0.contains("func liveRequestPermission(") },
                                          "the production permission request function is missing")
        let start = try XCTUnwrap(lines[(requestSwitch + 1)...].firstIndex {
            $0.trimmingCharacters(in: .whitespaces) == "case .inputMonitoring:"
        }, "the production request switch has no Input Monitoring branch")
        let strippedHeader = lines[start].drop { $0 == " " || $0 == "\t" }
        let caseIndent = lines[start].count - strippedHeader.count
        var block: [String] = []
        for line in lines[(start + 1)...] {
            let stripped = line.drop { $0 == " " || $0 == "\t" }
            let indent = line.count - stripped.count
            if !stripped.isEmpty, indent <= caseIndent,
               stripped.hasPrefix("case ") || stripped.hasPrefix("default:") || stripped.hasPrefix("}") {
                break
            }
            block.append(line)
        }
        XCTAssertFalse(block.isEmpty, "the Input Monitoring branch is not empty")
        return block.joined(separator: "\n")
    }

    func testPersistedProviderReceiptRestoresAtLaunchAndSuccessfulTestReplacesIt() async throws {
        let fixture = try MainPageFixture()
        let saved = try XCTUnwrap(AppConfig.loadForDisplay(from: fixture.configURL))
        let restored = ConnectionReceipt(provider: saved.provider, model: saved.selectedModel,
                                         testedAt: Date(timeIntervalSince1970: 777))
        fixture.receipt = restored
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.setup.connection, .connected(restored))
        XCTAssertTrue(runtime.state.setup.isConnected)
        XCTAssertTrue(runtime.state.setupReadiness.isSetupComplete, "a saved check is advisory, never a blocker")
        let requests = await fixture.probe.requests
        XCTAssertTrue(requests.isEmpty, "restoring the last check never probes the provider")
        runtime.requestConnectionTest()
        await runtime.finishEffects()
        XCTAssertTrue(runtime.state.setup.isConnected)
        let persisted = try XCTUnwrap(fixture.receipt)
        XCTAssertEqual(persisted.provider, saved.provider)
        XCTAssertEqual(persisted.model, saved.selectedModel)
        XCTAssertEqual(persisted.testedAt, Date(timeIntervalSince1970: 42))
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testProductionRecordSeamCommitsToRealStoreAndRejectsEmptyText() async throws {
        let fixture = try MainPageFixture()
        let seam = DictationDependencies.recordSeam(historyStore: fixture.historyStore)
        let date = Date(timeIntervalSince1970: 123)

        let saved = await seam("  report seam  ", date)
        guard case let .success(entry) = saved else { return XCTFail("the production seam must commit to the store") }
        XCTAssertEqual(entry.text, "report seam")
        XCTAssertEqual(entry.recordedAt, date)
        let snapshot = await fixture.historyStore.load()
        XCTAssertEqual(snapshot.entries.map(\.text), ["report seam"])

        let rejected = await seam("  \n\t ", Date(timeIntervalSince1970: 124))
        guard case .failure(.writeFailed) = rejected else {
            return XCTFail("empty text is refused before the store, without a new failure case")
        }
        let afterReject = await fixture.historyStore.load()
        XCTAssertEqual(afterReject.entries.map(\.text), ["report seam"], "a refused seam write changes nothing")
        fixture.cleanup()
    }

    func testLaunchLoadsHistoryBeforeMonitoring() async throws {
        let fixture = try MainPageFixture()
        let seeded = await fixture.historyStore.append(text: "seeded history", recordedAt: Date(timeIntervalSince1970: 5))
        guard case let .success(entry) = seeded else { return XCTFail("seed failed") }
        let runtime = fixture.makeRuntime()
        var firstRenderEntries: [TranscriptionHistoryEntry]?
        var firstRenderFileURL: URL?
        var monitorsAtFirstRender: Int?
        runtime.onRender = { state in
            guard firstRenderEntries == nil else { return }
            firstRenderEntries = state.history.entries
            firstRenderFileURL = state.history.fileURL
            monitorsAtFirstRender = fixture.monitors.count
        }

        await runtime.start()
        await runtime.finishEffects()

        XCTAssertEqual(firstRenderEntries, [entry], "the first render already carries the loaded history")
        XCTAssertEqual(firstRenderFileURL, TranscriptionHistoryStore.url(alongside: fixture.configURL))
        XCTAssertEqual(monitorsAtFirstRender, 0, "history load precedes monitor creation")
        XCTAssertEqual(fixture.monitors.count, 1)
        XCTAssertEqual(runtime.state.history.entries, [entry])
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testRuntimeDictationSavesThroughProductionRecordSeam() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        fixture.monitors[0].down()
        await waitForState(runtime) { $0.dictation.recording != nil }
        fixture.audio.configure { $0.time = 10.5 }
        fixture.monitors[0].up()
        await runtime.finishKeyEvents()
        await runtime.finishEffects()
        await waitForState(runtime) { $0.dictation.latest?.phase == .idle }

        let snapshot = await fixture.historyStore.load()
        XCTAssertEqual(snapshot.entries.map(\.text), ["hello world"])
        XCTAssertEqual(snapshot.entries.first?.recordedAt, Date(timeIntervalSince1970: 10.5))
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["hello world"])
        XCTAssertEqual(runtime.state.dictationStatus, "inserted at the cursor")
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty, "dictation performs no pasteboard write")
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testOutputTestReportBuilderDescribesTypedInsertionWithoutClipboardVerification() {
        let permissions = MainPagePermissions(microphone: .granted, accessibility: true,
                                              postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
        let inserted = OutputTestReportBuilder.make(token: "echo-output-test-7", frontmost: "com.example.target",
                                                    permissions: permissions, result: .inserted)
        XCTAssertEqual(inserted.method, "inserted")
        XCTAssertTrue(inserted.diagnosticsText.contains("OUTPUT TEST token=echo-output-test-7"))
        XCTAssertTrue(inserted.diagnosticsText.contains("INFO frontmost=com.example.target"))
        XCTAssertTrue(inserted.diagnosticsText.contains("INFO ax_trusted=true"))
        XCTAssertTrue(inserted.diagnosticsText.contains("INFO post_event_access=true"))
        XCTAssertTrue(inserted.diagnosticsText.contains("INFO listen_event_access=true"))
        XCTAssertTrue(inserted.diagnosticsText.contains("verify the token appeared"))

        let blocked = OutputTestReportBuilder.make(token: "echo-output-test-8", frontmost: "com.example.target",
            permissions: MainPagePermissions(microphone: .granted, accessibility: false,
                                             postEvents: false, preflightListenEventAccess: true, iohidListenAccess: .granted),
            result: .notInserted(.postEventAccessMissing))
        XCTAssertEqual(blocked.method, "insertion_unavailable:post_event_access_missing")
        XCTAssertTrue(blocked.diagnosticsText.contains("verify the token appeared"))
        XCTAssertTrue(blocked.diagnosticsText.contains("Accessibility/PostEvent"))
        for report in [inserted, blocked] {
            XCTAssertFalse(report.diagnosticsText.localizedCaseInsensitiveContains("clipboard"))
            XCTAssertFalse(report.diagnosticsText.localizedCaseInsensitiveContains("pasteboard"))
        }
    }

    func testCopyEffectWritesExactlyTheTileTextThroughInjectedSink() async throws {
        let fixture = try MainPageFixture()
        let first = await fixture.historyStore.append(text: "older tile", recordedAt: Date(timeIntervalSince1970: 5))
        let duplicateA = await fixture.historyStore.append(text: "duplicate text", recordedAt: Date(timeIntervalSince1970: 6))
        _ = await fixture.historyStore.append(text: "duplicate text", recordedAt: Date(timeIntervalSince1970: 7))
        guard case let .success(olderEntry) = first, case let .success(duplicateEntry) = duplicateA else {
            return XCTFail("seed failed")
        }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["duplicate text", "duplicate text", "older tile"])

        runtime.send(.historyCopyRequested(duplicateEntry))
        XCTAssertEqual(fixture.pasteboardWrites, ["duplicate text"],
                       "exactly one sink call with exactly the tile text")
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.copySucceeded)

        fixture.pasteboardWrites.removeAll()
        runtime.send(.historyCopyRequested(TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 8),
                                                                     text: "older tile")))
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty,
                      "a non-projected request never copies a different entry that shares its text")
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.copyFailed,
                       "the requested id is authoritative: a same-text sibling is never substituted")

        fixture.pasteboardWrites.removeAll()
        let beforeCopy = await fixture.historyStore.load()
        runtime.send(.historyCopyRequested(TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 8),
                                                                     text: "text that is not in history")))
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty, "an unresolved copy write never reaches the sink")
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.copyFailed,
                       "a miss still completes so the status is never silently lost")
        let afterCopy = await fixture.historyStore.load()
        XCTAssertEqual(afterCopy.entries, beforeCopy.entries, "a copy never mutates history")

        fixture.pasteboardWrites.removeAll()
        fixture.copySucceeds = false
        runtime.send(.historyCopyRequested(olderEntry))
        XCTAssertEqual(fixture.pasteboardWrites, ["older tile"])
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.copyFailed, "sink failure is surfaced")

        await runtime.shutdown()
        let afterShutdown = await fixture.historyStore.load()
        fixture.pasteboardWrites.removeAll()
        runtime.send(.historyClearRequested)
        runtime.send(.historyCopyRequested(olderEntry))
        await runtime.finishEffects()
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty, "a copy after shutdown never touches the sink")
        let stillStored = await fixture.historyStore.load()
        XCTAssertEqual(stillStored.entries, afterShutdown.entries, "a clear after shutdown never reaches the store")
        fixture.cleanup()
    }

    func testClearEffectEmptiesStoreAndState() async throws {
        let fixture = try MainPageFixture()
        _ = await fixture.historyStore.append(text: "first", recordedAt: Date(timeIntervalSince1970: 5))
        _ = await fixture.historyStore.append(text: "second", recordedAt: Date(timeIntervalSince1970: 6))
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["second", "first"])

        runtime.send(.historyClearRequested)
        await runtime.finishEffects()
        XCTAssertTrue(runtime.state.history.entries.isEmpty, "the clear completes through the store before the state update")
        XCTAssertEqual(runtime.state.history.condition, .readable)
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.cleared)
        let cleared = await fixture.historyStore.load()
        XCTAssertTrue(cleared.entries.isEmpty)
        let historyURL = TranscriptionHistoryStore.url(alongside: fixture.configURL)
        let object = try JSONSerialization.jsonObject(with: Data(contentsOf: historyURL))
        let document = try XCTUnwrap(object as? [String: Any])
        XCTAssertEqual(document["version"] as? Int, 1)
        XCTAssertEqual((document["entries"] as? [Any])?.count, 0)

        runtime.send(.historyClearRequested)
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.cleared, "a second clear is an idempotent no-op")
        await runtime.shutdown()
        fixture.cleanup()

        let unreadableFixture = try MainPageFixture()
        let unreadableURL = TranscriptionHistoryStore.url(alongside: unreadableFixture.configURL)
        let corrupt = Data("not a history document".utf8)
        try corrupt.write(to: unreadableURL)
        let unreadableRuntime = unreadableFixture.makeRuntime()
        await unreadableRuntime.start()
        await unreadableRuntime.finishEffects()
        XCTAssertEqual(unreadableRuntime.state.history.condition, .unreadable)
        unreadableRuntime.send(.historyClearRequested)
        await unreadableRuntime.finishEffects()
        XCTAssertEqual(unreadableRuntime.state.history.condition, .unreadable)
        XCTAssertTrue(unreadableRuntime.state.history.entries.isEmpty)
        XCTAssertEqual(unreadableRuntime.state.history.statusText,
                       HistoryStatusText.clearFailed(.unreadableExistingFile))
        XCTAssertEqual(try Data(contentsOf: unreadableURL), corrupt, "an unreadable history file is never overwritten")
        await unreadableRuntime.shutdown()
        unreadableFixture.cleanup()
    }

    func testRuntimeClearSuppressesLatePreClearTerminalAndProjectsPostClearSave() async throws {
        let fixture = try MainPageFixture()
        guard case let .success(preClear) = await fixture.historyStore.append(
            text: "pre clear", recordedAt: Date(timeIntervalSince1970: 5)) else {
            return XCTFail("seeding the real store failed")
        }
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["pre clear"])

        runtime.send(.historyClearRequested)
        await runtime.finishEffects()
        XCTAssertTrue(runtime.state.history.entries.isEmpty)
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.cleared)

        let generation = try XCTUnwrap(runtime.state.dictation.controllerGeneration)
        let session = UUID()
        func update(_ sequence: UInt64, _ entry: TranscriptionHistoryEntry) -> DictationUpdate {
            DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: sequence,
                phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .inserted, history: .saved(entry)))
        }

        // The pre-Clear save's terminal is accepted after the clear; the completion-time
        // marker keeps it out of the projection while the store stays authoritative.
        runtime.send(.dictationUpdated(update(1, preClear)))
        XCTAssertEqual(runtime.state.dictation.latest?.sequence, 1, "the late pre-clear terminal is accepted")
        XCTAssertTrue(runtime.state.history.entries.isEmpty, "a late pre-clear terminal cannot resurrect a cleared tile")
        XCTAssertEqual(runtime.state.history.statusText, HistoryStatusText.cleared)

        guard case let .success(postClear) = await fixture.historyStore.append(
            text: "post clear", recordedAt: Date(timeIntervalSince1970: 43)) else {
            return XCTFail("real post-clear append failed")
        }
        runtime.send(.dictationUpdated(update(2, postClear)))
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["post clear"])
        let storedAfter = await fixture.historyStore.load()
        XCTAssertEqual(runtime.state.history.entries, storedAfter.entries,
                       "a post-clear save is projected and the live state agrees with the store")
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testMidSaveCancellationRecoversCommittedEntryOnNextLoad() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("transcription-history.json")
        let store = TranscriptionHistoryStore(fileURL: storeURL)
        let gate = SuspendingRecordGate()
        let audioURL = directory.appendingPathComponent("cancelled.m4a")
        let clock = TickClock([10, 10.5, 10.75])
        let outputs = LockedValues<String>()
        let outcomes = LockedValues<DictationOutcome>()
        let removed = LockedValues<URL>()
        let controller = DictationController(dependencies: DictationDependencies(
            startRecording: { true },
            stopRecording: { audioURL },
            transcribe: { _ in .success(" mid-save cancellation ") },
            outputText: { text in outputs.append(text); return .inserted },
            recordTranscript: { text, date in
                await gate.suspend()
                return await store.append(text: text, recordedAt: date)
            },
            now: { Date(timeIntervalSince1970: clock.next()) },
            byteCount: { _ in 128 },
            removeFile: { removed.append($0) }
        ), onUpdate: { update in
            if let outcome = update.outcome { outcomes.append(outcome) }
        }, onStatus: { _ in })

        await controller.handleKeyDown()
        let release = Task { await controller.handleKeyUp() }
        await gate.waitUntilSuspended()
        await controller.shutdown()
        await gate.release()
        await release.value

        XCTAssertTrue(outputs.snapshot().isEmpty, "retirement suppresses insertion")
        XCTAssertEqual(outcomes.snapshot(), [.cancelled], "no terminal output update is published after retirement")
        XCTAssertEqual(removed.snapshot(), [audioURL])
        let saved = await store.load()
        XCTAssertEqual(saved.entries.map(\.text), ["mid-save cancellation"], "the live save commits exactly once")
        XCTAssertEqual(saved.entries.count, 1)
        let reloaded = await TranscriptionHistoryStore(fileURL: storeURL).load()
        XCTAssertEqual(reloaded.entries.map(\.text), ["mid-save cancellation"],
                       "no rollback: the committed entry is recovered on the next load")
    }

    func testRejectedLateTerminalUpdateCannotCorruptStateAndRecoversOnNextLoad() async throws {
        let fixture = try MainPageFixture()
        let runtime = fixture.makeRuntime()
        await runtime.start()
        await runtime.finishEffects()
        guard let generation = runtime.state.dictation.controllerGeneration else {
            return XCTFail("expected a configured controller")
        }
        let session = UUID()
        let accepted = await fixture.historyStore.append(text: "accepted entry", recordedAt: Date(timeIntervalSince1970: 10))
        let late = await fixture.historyStore.append(text: "late committed entry", recordedAt: Date(timeIntervalSince1970: 11))
        guard case let .success(acceptedEntry) = accepted, case let .success(lateEntry) = late else {
            return XCTFail("seed failed")
        }
        func update(_ sequence: UInt64, _ entry: TranscriptionHistoryEntry) -> DictationUpdate {
            DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: sequence,
                phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .inserted, history: .saved(entry)))
        }

        runtime.send(.dictationUpdated(update(5, acceptedEntry)))
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["accepted entry"])
        runtime.send(.dictationUpdated(update(4, lateEntry)))
        XCTAssertEqual(runtime.state.dictation.latest?.sequence, 5)
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["accepted entry"],
                       "a rejected late terminal update is never folded")
        XCTAssertEqual(runtime.state.history.condition, .readable)
        XCTAssertNil(runtime.state.history.statusText, "a rejected update never corrupts status")
        XCTAssertEqual(runtime.state.dictationStatus, "inserted at the cursor")

        runtime.send(.historyLoaded(await fixture.historyStore.load()))
        XCTAssertEqual(runtime.state.history.entries.map(\.text), ["late committed entry", "accepted entry"],
                       "the store is authoritative: the next load recovers the committed entry")
        await runtime.shutdown()
        fixture.cleanup()
    }

    func testProductionControllerCompositionRequiresHistoryStoreBySourceAudit() throws {
        let sourceRoot = TestPaths.worktreeRoot.appendingPathComponent("Sources/superwhisper")
        let controllerSource = try String(contentsOf: sourceRoot.appendingPathComponent("DictationController.swift"),
                                          encoding: .utf8)
        XCTAssertTrue(controllerSource.contains(
            "static func live(\n        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,\n        historyStore: TranscriptionHistoryStore\n    ) -> DictationDependencies"),
            "the production factory requires the history store")
        XCTAssertTrue(controllerSource.contains(
            "init(\n        transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>,\n        historyStore: TranscriptionHistoryStore,"),
            "the production convenience init requires the history store")
        XCTAssertFalse(controllerSource.contains("func live(transcribe:"), "no store-less production factory exists")
        XCTAssertFalse(controllerSource.contains("init(transcribe:"), "no store-less production controller init exists")
        let runtimeSource = try String(contentsOf: sourceRoot.appendingPathComponent("MainPageRuntime.swift"),
                                       encoding: .utf8)
        XCTAssertTrue(runtimeSource.contains(
            "DictationController(transcribe: TranscriberFactory.makeTranscribe(config: config),\n                    historyStore: historyStore,"),
            "the single production construction is store-backed")
        XCTAssertTrue(runtimeSource.contains("historyStore: historyStore,\n            copyTextToPasteboard: { text in"))
    }
}

@MainActor
func waitForState(_ runtime: MainPageRuntime, _ predicate: @escaping (AppState) -> Bool) async {
    if predicate(runtime.state) { return }
    await withCheckedContinuation { continuation in
        let previous = runtime.onRender
        runtime.onRender = { [weak runtime] state in
            previous?(state)
            if predicate(state) {
                runtime?.onRender = previous
                continuation.resume()
            }
        }
    }
}

@MainActor
func waitForShutdown(_ runtime: MainPageRuntime) async {
    if runtime.isShutdown { return }
    await waitForState(runtime) { _ in runtime.isShutdown }
}

@MainActor
final class MainPageFixture {
    let directory: URL
    let configURL: URL
    let adcURL: URL
    let historyStore: TranscriptionHistoryStore
    var pasteboardWrites: [String] = []
    var copySucceeds = true
    let probe = MainPageProbeFixture()
    let audio = FeedbackRuntime()
    let login = MainPageLoginFixture()
    var permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
    /// Counts the injected permission reads so a test can prove launch/refresh/activation re-read
    /// without ever reaching a real TCC API.
    private(set) var permissionReads = 0
    let permissionGate = SuspendedPermissionGate()
    var suspendsPermissionRequests = false
    var receipt: ConnectionReceipt?
    var monitors: [MainPageMonitorFixture] = []
    var controllers: [DictationController] = []
    var controllerConfigs: [AppConfig] = []
    var actions: [String] = []

    init(provider: TranscriptionProvider = .openai) throws {
        directory = try TestPaths.makeDirectory()
        configURL = directory.appendingPathComponent("config.json")
        adcURL = directory.appendingPathComponent("adc.json")
        historyStore = TranscriptionHistoryStore(fileURL: TranscriptionHistoryStore.url(alongside: configURL))
        XCTAssertTrue(AppConfig.write(PersistedConfig(provider: provider.rawValue, apiKey: "fixture-key", geminiProject: "fixture-project"), to: configURL))
        try writeADC(refreshToken: "fixture-refresh")
    }

    func writeADC(refreshToken: String) throws {
        let data = try JSONSerialization.data(withJSONObject: ["type": "authorized_user", "client_id": "fixture-client", "client_secret": "fixture-secret", "refresh_token": refreshToken])
        try data.write(to: adcURL)
    }

    func makeRuntime(loginAdapter: (any LoginItemManaging)? = nil) -> MainPageRuntime {
        let auth = VertexTokenProvider(adcURL: adcURL, http: { [probe] request in await probe.http(request) })
        // Production composition: the controller's required seam is the single production closure
        // over this fixture's real, run-owned store instance.
        let historyStore = self.historyStore
        audio.configure { [historyStore] in
            $0.recordHandler = DictationDependencies.recordSeam(historyStore: historyStore)
        }
        let dependencies = MainPageDependencies(
            prepareConfiguration: { [self] in SetupDraft(config: AppConfig.loadForDisplay(from: configURL) ?? AppConfig()) },
            readSaved: { [self] in AppConfig.loadForDisplay(from: configURL) },
            saveDraft: { [self] in AppConfig.save(draft: $0, to: configURL) },
            saveProvider: { [self] provider in
                guard AppConfig.save(provider: provider, to: configURL), let config = AppConfig.loadForDisplay(from: configURL) else { return .failure(.writeFailed) }
                return .success(config)
            },
            authContext: { await auth.credentialContext() },
            validateConnection: { [probe] request in
                await ProviderConnection.validate(request, http: { await probe.http($0) }, token: { await auth.connectionToken() }, now: { Date(timeIntervalSince1970: 42) })
            },
            loadConnectionReceipt: { [self] _ in receipt },
            saveConnectionReceipt: { [self] _, stored in receipt = stored },
            permissions: { [self] in permissionReads += 1; return permissions },
            requestPermission: { [self] request in
                switch request {
                case .microphone: actions.append("microphone")
                case .accessibility: actions.append("accessibility")
                case .inputMonitoring: actions.append("inputMonitoring")
                }
                if suspendsPermissionRequests { await permissionGate.suspend() }
                return "fixture permission guidance"
            },
            makeMonitor: { [self] down, up, cancel in
                let monitor = MainPageMonitorFixture(down: down, up: up, cancel: cancel)
                monitors.append(monitor)
                return monitor
            },
            makeController: { [self] config, generation, update in
                let audio = audio
                let controller = DictationController(dependencies: audio.dependencies, providerLabel: config.provider.displayName,
                    controllerGeneration: generation, engineLabel: config.engineLabel,
                    onUpdate: { value in audio.configure { $0.updates.append(value) }; update(value) }, onStatus: { _ in })
                controllers.append(controller)
                controllerConfigs.append(config)
                return controller
            },
            loadLoginPreference: { [self] in AppConfig.loadLoginPreference(from: configURL).mapError { _ in LoginFailure(operation: .loadPreference, reason: "fixture read") } },
            persistLoginPreference: { [self] enabled in
                login.ledger.append("persist:\(enabled)")
                return AppConfig.save(launchAtLogin: enabled, to: configURL).mapError { _ in LoginFailure(operation: .persistPreference, reason: "fixture write") }
            },
            login: loginAdapter ?? login,
            diagnostics: { [self] in actions.append("diagnostics"); return "fixture diagnostics" },
            outputTest: { [self] _ in actions.append("output"); return OutputTestReport(diagnosticsText: "fixture output", method: "fixture") },
            waitForOutputTest: { [self] _ in actions.append("wait-output") },
            openPrivacySettings: { [self] in actions.append("privacy") },
            now: { Date(timeIntervalSince1970: 42) },
            historyStore: historyStore,
            copyTextToPasteboard: { [self] text in pasteboardWrites.append(text); return copySucceeds }
        )
        return MainPageRuntime(dependencies: dependencies)
    }

    func cleanup() {
        XCTAssertTrue(directory.standardizedFileURL.pathComponents.starts(with: TestPaths.root.standardizedFileURL.pathComponents))
        XCTAssertNoThrow(try FileManager.default.removeItem(at: directory))
    }
}

@MainActor
final class MainPageMonitorFixture: ModifierMonitoring {
    let down: @MainActor () -> Void
    let up: @MainActor () -> Void
    let cancel: @MainActor () -> Void
    let backendDescription = "fixture-poll"
    var startCount = 0
    var stopCount = 0
    init(down: @escaping @MainActor () -> Void, up: @escaping @MainActor () -> Void,
         cancel: @escaping @MainActor () -> Void) {
        self.down = down
        self.up = up
        self.cancel = cancel
    }
    func start() -> Bool { startCount += 1; return true }
    func stop() { stopCount += 1 }
}

@MainActor
final class MainPageLoginFixture: LoginItemManaging {
    var observation = LoginObservation(status: .disabled, backend: .mainApp)
    var operations: [Bool] = []
    var ledger: [String] = []
    func status() async -> Result<LoginObservation, LoginFailure> { .success(observation) }
    func setEnabled(_ enabled: Bool) async -> Result<LoginObservation, LoginFailure> {
        operations.append(enabled)
        ledger.append("set:\(enabled)")
        observation = .init(status: enabled ? .enabled : .disabled, backend: .mainApp)
        return .success(observation)
    }
}

actor MainPageProbeFixture {
    var requests: [URLRequest] = []
    private var held = false
    private var pending: [(URLRequest, CheckedContinuation<Result<ProbeHTTPReply, ConnectionFailure>, Never>)] = []
    private var waiters: [(Int, CheckedContinuation<Void, Never>)] = []
    func setHeld(_ value: Bool) { held = value }
    func requestCount() -> Int { requests.count }
    func http(_ request: URLRequest) async -> Result<ProbeHTTPReply, ConnectionFailure> {
        requests.append(request)
        if held, request.url?.host != "oauth2.googleapis.com" {
            return await withCheckedContinuation { continuation in
                pending.append((request, continuation))
                notifyWaiters()
            }
        }
        notifyWaiters()
        return reply(request)
    }
    private func reply(_ request: URLRequest) -> Result<ProbeHTTPReply, ConnectionFailure> {
        let body: String
        switch request.url?.host {
        case "oauth2.googleapis.com": body = #"{"access_token":"fixture-token","expires_in":3600}"#
        case "api.openai.com": body = "{\"id\":\"\(request.url?.lastPathComponent ?? "")\"}"
        case "aiplatform.googleapis.com": body = #"{"totalTokens":4}"#
        default: return .failure(.transport)
        }
        return .success(ProbeHTTPReply(data: Data(body.utf8), statusCode: 200))
    }
    func waitForRequests(_ count: Int) async {
        if requests.count >= count { return }
        await withCheckedContinuation { waiters.append((count, $0)) }
    }
    private func notifyWaiters() {
        let ready = waiters.filter { requests.count >= $0.0 }
        waiters.removeAll { requests.count >= $0.0 }
        ready.forEach { $0.1.resume() }
    }
    func release(_ index: Int) {
        let (request, continuation) = pending.remove(at: index)
        continuation.resume(returning: reply(request))
    }
}

/// Sendable accumulator for values recorded from `@Sendable` dependency closures.
private final class LockedValues<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Value] = []

    func append(_ value: Value) {
        lock.lock()
        values.append(value)
        lock.unlock()
    }

    func snapshot() -> [Value] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }
}

/// Injected clock: successive reads return the queued timestamps so a hold is long enough.
private final class TickClock: @unchecked Sendable {
    private let lock = NSLock()
    private var ticks: [TimeInterval]

    init(_ ticks: [TimeInterval]) {
        self.ticks = ticks
    }

    func next() -> TimeInterval {
        lock.lock()
        defer { lock.unlock() }
        return ticks.isEmpty ? 0 : ticks.removeFirst()
    }
}

/// Suspends an injected permission request so a test can tap Grant twice while the first attempt
/// is still unanswered, and releases it explicitly (no sleeps).
actor SuspendedPermissionGate {
    private var entered = false
    private var enteredWaiter: CheckedContinuation<Void, Never>?
    private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

    func suspend() async {
        entered = true
        enteredWaiter?.resume()
        enteredWaiter = nil
        await withCheckedContinuation { releaseWaiters.append($0) }
    }

    func waitUntilEntered() async {
        guard !entered else { return }
        await withCheckedContinuation { enteredWaiter = $0 }
    }

    /// Releases every suspended attempt: a regression that fans out a second attempt fails the
    /// assertion instead of hanging the suite.
    func release() {
        let waiters = releaseWaiters
        releaseWaiters.removeAll()
        waiters.forEach { $0.resume() }
    }
}

/// Suspends the production record seam mid-save so a test can retire the controller before the
/// save returns, with no sleeps: continuations are released explicitly.
private actor SuspendingRecordGate {    private var entered = false
    private var releasedEarly = false
    private var enteredWaiter: CheckedContinuation<Void, Never>?
    private var releaseWaiter: CheckedContinuation<Void, Never>?

    func suspend() async {
        entered = true
        enteredWaiter?.resume()
        enteredWaiter = nil
        guard !releasedEarly else { return }
        await withCheckedContinuation { releaseWaiter = $0 }
    }

    func waitUntilSuspended() async {
        guard !entered else { return }
        await withCheckedContinuation { enteredWaiter = $0 }
    }

    func release() {
        releasedEarly = true
        releaseWaiter?.resume()
        releaseWaiter = nil
    }
}

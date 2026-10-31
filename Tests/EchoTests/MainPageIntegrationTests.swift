import AppKit
import Foundation
import os
import XCTest

@testable import Echo

@MainActor
final class MainPageIntegrationTests: OfflineTestCase {
    func testUC001FreshSetupAndExplicitAdvancedControlsStayOffline() async throws {
        let fixture = try ReviewNativeFixture()
        try fixture.removeOwned(fixture.storage.configURL)
        fixture.storage.permissions = MainPagePermissions(microphone: .notRequested, accessibility: false, postEvents: false, listenEvents: false)
        await fixture.launch()
        let content = fixture.delegate.windowController.window?.contentView
        XCTAssertEqual(content?.identifier?.rawValue, "setup-page")
        XCTAssertEqual(fixture.runtime.state.setupReadiness.remainingSteps, 5)
        XCTAssertFalse(try fixture.button("test-connection").isEnabled)
        XCTAssertTrue(fixture.http.requests.isEmpty)
        XCTAssertNil(fixture.runtime.state.login.desired)
        XCTAssertTrue(fixture.storage.monitors.isEmpty)
        let key: NSSecureTextField = try fixture.control("openai-api-key")
        let width = key.frame.width
        try fixture.edit("openai-api-key", "  synthetic-m3-" + String(repeating: "k", count: 300) + "  ")
        XCTAssertEqual(key.frame.width, width, accuracy: 0.5)
        XCTAssertEqual(width, 460, accuracy: 0.5)
        XCTAssertTrue(key.isEditable && key.isSelectable)
        try fixture.click("save-settings")
        XCTAssertTrue(try XCTUnwrap(AppConfig.loadForDisplay(from: fixture.storage.configURL)).apiKey.hasPrefix("synthetic-m3-"))
        try fixture.select(.gemini)
        try fixture.edit("gemini-project", "  synthetic-m3-project  ")
        try fixture.edit("gemini-location", "")
        try fixture.edit("gemini-model", "")
        try fixture.click("save-settings")
        let saved = try XCTUnwrap(AppConfig.loadForDisplay(from: fixture.storage.configURL))
        XCTAssertEqual(saved.provider, .gemini)
        XCTAssertEqual(saved.geminiProject, "synthetic-m3-project")
        XCTAssertEqual(saved.geminiLocation, AppConfig.defaultGeminiLocation)
        XCTAssertEqual(saved.geminiModel, AppConfig.defaultGeminiModel)
        XCTAssertTrue(saved.apiKey.hasPrefix("synthetic-m3-"), "Vertex save retains the other provider")
        XCTAssertTrue(key.isHiddenOrHasHiddenAncestor)
        let project: NSTextField = try fixture.control("gemini-project")
        XCTAssertFalse(project.isHiddenOrHasHiddenAncestor)
        for id in ["request-microphone", "request-accessibility", "request-input-monitoring"] { try fixture.click(id) }
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.storage.actions, ["microphone", "accessibility", "inputMonitoring"])
        XCTAssertTrue(try fixture.text("accessibility-detail").contains("re-checks"))
        XCTAssertTrue(try fixture.text("input-monitoring-detail").contains("polling fallback"))
        let actions = fixture.storage.actions
        try fixture.click("advanced-disclosure")
        XCTAssertEqual(fixture.storage.actions, actions)
        XCTAssertTrue(fixture.runtime.state.advancedIsExpanded)
        for id in ["run-diagnostics", "run-output-test", "open-privacy-settings", "refresh-status"] { try fixture.click(id) }
        await fixture.runtime.finishEffects()
        XCTAssertTrue(fixture.storage.actions.contains("diagnostics"))
        XCTAssertTrue(fixture.storage.actions.contains("output"))
        XCTAssertTrue(fixture.storage.actions.contains("privacy"))
        XCTAssertTrue(fixture.http.requests.isEmpty)
        XCTAssertTrue(fixture.login.mutations.isEmpty)
        XCTAssertFalse(fixture.runtime.state.setup.isConnected)
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 0)
        XCTAssertTrue(fixture.delegate.windowController.window?.contentView === content)
        let controls = fixture.views(content) + fixture.views(fixture.delegate.recordingHUD.panel.contentView)
        XCTAssertFalse(controls.compactMap { $0 as? NSButton }.contains { $0.title.localizedCaseInsensitiveContains("speak") || $0.title.localizedCaseInsensitiveContains("services") || $0.title == "Start dictating" })
        await fixture.finish()
    }

    func testUC002BothProvidersSaveTestReceiptsAndActualTranscription() async throws {
        for provider in TranscriptionProvider.allCases {
            let fixture = try ReviewNativeFixture(provider: provider)
            await fixture.launch(login: provider == .gemini)
            let content = fixture.delegate.windowController.window?.contentView
            XCTAssertEqual(fixture.shown, 1)
            XCTAssertEqual(fixture.registrations, 1)
            XCTAssertTrue(fixture.http.requests.isEmpty)
            XCTAssertEqual(fixture.login.mutations, ["register"],
                           "setup completes at launch without a provider Test, so the login default settles")
            try fixture.assertHint(ready: true)
            try fixture.edit(provider == .openai ? "openai-api-key" : "gemini-project", provider == .openai ? "synthetic-m3-saved-key" : "synthetic-m3-saved-project")
            XCTAssertFalse(try fixture.button("test-connection").isEnabled)
            XCTAssertEqual(try fixture.text("connection-detail"), "Save changes to test.")
            try fixture.click("save-settings")
            await fixture.runtime.finishEffects()
            XCTAssertFalse(fixture.runtime.state.setup.isConnected)
            let test = try fixture.button("test-connection")
            test.performClick(nil)
            test.performClick(nil)
            await fixture.runtime.finishEffects()
            XCTAssertEqual(fixture.http.requests.count, provider == .openai ? 1 : 2)
            let request = try XCTUnwrap(fixture.http.requests.last)
            XCTAssertEqual(request.timeoutInterval, 15)
            XCTAssertEqual(request.httpMethod, provider == .openai ? "GET" : "POST")
            XCTAssertEqual(request.url?.host, provider == .openai ? "api.openai.com" : "aiplatform.googleapis.com")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), provider == .openai ? "Bearer synthetic-m3-saved-key" : "Bearer synthetic-m3-token")
            let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            if provider == .gemini {
                XCTAssertEqual(request.url?.path, "/v1/projects/synthetic-m3-saved-project/locations/global/publishers/google/models/synthetic-m3-gemini:countTokens")
                let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: request.httpBody!) as? [String: Any])
                let contents = try XCTUnwrap(json["contents"] as? [[String: Any]])
                let parts = try XCTUnwrap(contents.first?["parts"] as? [[String: String]])
                XCTAssertEqual(parts, [["text": "Echo connection check."]])
                XCTAssertFalse(body.contains("inlineData") || body.contains("generationConfig"))
                let tokenRequest = fixture.http.requests[0]
                XCTAssertEqual(tokenRequest.url?.absoluteString, "https://oauth2.googleapis.com/token")
                XCTAssertEqual(tokenRequest.httpMethod, "POST")
                XCTAssertEqual(tokenRequest.timeoutInterval, 15)
                XCTAssertTrue(String(decoding: tokenRequest.httpBody ?? Data(), as: UTF8.self).contains("grant_type=refresh_token"))
            } else {
                XCTAssertEqual(request.url?.path, "/v1/models/synthetic-m3-openai")
                XCTAssertNil(request.httpBody)
            }
            guard case let .connected(receipt) = fixture.runtime.state.setup.connection else { return XCTFail("actual parser must supply receipt") }
            XCTAssertEqual(receipt.provider, provider)
            XCTAssertEqual(receipt.model, fixture.runtime.state.setup.saved?.selectedModel)
            XCTAssertEqual(receipt.testedAt, ReviewNativeFixture.instant)
            XCTAssertEqual(try fixture.text("connection-status"), "Connected")
            XCTAssertTrue(try fixture.text("connection-detail").contains("API checked"))
            XCTAssertTrue(try fixture.text("connection-detail").contains("does not verify audio, billing or cursor insertion"))
            XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 0)
            XCTAssertTrue(fixture.storage.audio.snapshot().outputTexts.isEmpty)
            XCTAssertEqual(fixture.login.ledger.filter { $0.hasPrefix("persist") || $0 == "register" }, ["persist:true", "register"])
            XCTAssertEqual(try AppConfig.loadLoginPreference(from: fixture.storage.configURL).get(), true)
            try fixture.assertHint(ready: true)
            let window = try XCTUnwrap(fixture.delegate.windowController.window)
            window.performClose(nil)
            XCTAssertFalse(fixture.delegate.applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared))
            XCTAssertEqual(fixture.storage.monitors.last?.stopCount, 0)
            fixture.storage.monitors.last?.down()
            await waitForState(fixture.runtime) { $0.dictation.recording != nil }
            await fixture.storage.audio.tick(time: 14.25, power: -30)
            await waitForState(fixture.runtime) { $0.dictation.recording?.elapsedSeconds == 4.25 && $0.dictation.levels == [0.5] }
            XCTAssertTrue(fixture.delegate.recordingHUD.isPresented)
            XCTAssertEqual(try fixture.hudText("recording-elapsed"), "0:04")
            XCTAssertEqual(try fixture.hudText("recording-engine"), fixture.runtime.state.setup.saved?.engineLabel)
            let waveform: RecordingWaveformView = try fixture.hudControl("recording-waveform")
            XCTAssertEqual(waveform.levels, [0.5])
            XCTAssertTrue(fixture.delegate.recordingHUD.panel.styleMask.contains(.nonactivatingPanel))
            XCTAssertFalse(fixture.delegate.recordingHUD.panel.canBecomeKey || fixture.delegate.recordingHUD.panel.canBecomeMain)
            XCTAssertEqual(fixture.shown, 1, "recording cannot show/activate setup")
            XCTAssertTrue(fixture.delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: true))
            XCTAssertTrue(fixture.delegate.windowController.window === window)
            XCTAssertTrue(window.contentView === content)
            fixture.storage.monitors.last?.up()
            await fixture.runtime.finishKeyEvents()
            await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .idle }
            XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)
            XCTAssertEqual(fixture.storage.audio.snapshot().outputTexts, ["synthetic M3 dictation"])
            XCTAssertEqual(fixture.storage.audio.snapshot().removedFiles.count, 1)
            let transcription = try XCTUnwrap(fixture.http.requests.last)
            XCTAssertEqual(ReviewHTTP.route(transcription), .transcription)
            let audioBody = String(decoding: transcription.httpBody ?? Data(), as: UTF8.self)
            XCTAssertTrue(audioBody.contains(provider == .openai ? "synthetic-m3-openai" : "inlineData"))
            XCTAssertEqual(transcription.value(forHTTPHeaderField: "Authorization"), request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertTrue(window.contentView === content)
            fixture.login.mainStatus = .notRegistered
            try fixture.click("advanced-disclosure")
            try fixture.click("refresh-status")
            await fixture.runtime.finishEffects()
            XCTAssertEqual(try fixture.text("login-status"), "Off")
            XCTAssertEqual(fixture.runtime.state.login.desired, true)
            XCTAssertEqual(fixture.login.mutations, ["register"], "refresh never counteracts external disable")
            try fixture.edit(provider == .openai ? "openai-api-key" : "gemini-project", "synthetic-m3-dirty")
            try fixture.assertHint(ready: true)
            XCTAssertFalse(fixture.runtime.state.setup.isConnected)
            XCTAssertEqual(fixture.shown, 2)
            await fixture.finish()
        }
    }

    func testUC003NativeRetryFailuresAndNewerReceiptRejectStaleCompletion() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let launchMutations = fixture.login.mutations
        let failures: [Result<ProbeHTTPReply, ConnectionFailure>] = [
            .failure(.timeout), .failure(.transport), ReviewHTTP.reply("{}", status: 401),
            ReviewHTTP.reply("{}", status: 403), ReviewHTTP.reply("{}", status: 429), ReviewHTTP.reply("not-json"),
        ]
        for failure in failures {
            fixture.http.override(.check, with: failure)
            try fixture.click("test-connection")
            await fixture.runtime.finishEffects()
            XCTAssertFalse(fixture.runtime.state.setup.isConnected)
            XCTAssertEqual(try fixture.text("connection-status"), "Check failed")
            XCTAssertEqual(try fixture.button("test-connection").title, "Retry Test")
            XCTAssertEqual(fixture.login.mutations, launchMutations, "retry failures never mutate the OS login item")
        }
        fixture.http.override(.check, with: nil)
        fixture.http.hold(.check)
        let priorCount = fixture.http.requests.count
        try fixture.click("test-connection")
        await fixture.http.waitForRequests(priorCount + 1)
        let firstRevision = fixture.runtime.state.setup.configRevision
        try fixture.edit("openai-api-key", "synthetic-m3-new-key")
        try fixture.click("save-settings")
        try fixture.click("test-connection")
        await fixture.http.waitForRequests(priorCount + 2)
        XCTAssertGreaterThan(fixture.runtime.state.setup.configRevision, firstRevision)
        fixture.http.release(.check, occurrence: 1)
        await waitForState(fixture.runtime) { $0.setup.isConnected }
        let accepted = fixture.runtime.state.setup.connection
        fixture.http.release(.check, result: .failure(.timeout))
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.runtime.state.setup.connection, accepted)
        XCTAssertEqual(try fixture.text("connection-status"), "Connected")
        XCTAssertEqual(fixture.http.requests.suffix(2).map { $0.value(forHTTPHeaderField: "Authorization") }, ["Bearer synthetic-m3-key", "Bearer synthetic-m3-new-key"])
        try fixture.edit("openai-api-key", "synthetic-m3-edit-and-revert")
        try fixture.edit("openai-api-key", "synthetic-m3-new-key")
        XCTAssertFalse(fixture.runtime.state.setup.isConnected, "reverting text never restores an old receipt")
        await fixture.finish()
    }

    func testUC003ADCInvalidationAndLocalFailuresNeverReachMetadata() async throws {
        let fixture = try ReviewNativeFixture(provider: .gemini)
        try fixture.removeOwned(fixture.storage.adcURL)
        await fixture.launch()
        for (data, expected) in [(nil, ConnectionFailure.adcMissing), (Data("not-json".utf8), .adcUnreadable),
                                 (Data(#"{"type":"service_account","client_id":"synthetic","client_secret":"synthetic","refresh_token":"synthetic"}"#.utf8), .adcUnsupported)] {
            if let data { try data.write(to: fixture.storage.adcURL) }
            try fixture.click("test-connection")
            await fixture.runtime.finishEffects()
            XCTAssertEqual(fixture.runtime.state.setup.connection, .failed(expected))
            XCTAssertTrue(fixture.http.requests.isEmpty)
        }
        try fixture.storage.writeADC(refreshToken: "synthetic-m3-refresh")
        try fixture.edit("gemini-project", "bad/project")
        try fixture.click("save-settings")
        XCTAssertFalse(try fixture.button("test-connection").isEnabled)
        XCTAssertTrue(fixture.http.requests.isEmpty)
        try fixture.edit("gemini-project", "synthetic-m3-project")
        try fixture.click("save-settings")
        fixture.http.hold(.check)
        try fixture.click("test-connection")
        await fixture.http.waitForRequests(2)
        try fixture.storage.writeADC(refreshToken: "synthetic-m3-rotated-refresh")
        fixture.http.release(.check)
        await fixture.runtime.finishEffects()
        XCTAssertFalse(fixture.runtime.state.setup.isConnected)
        XCTAssertEqual(fixture.runtime.state.setup.connection, .untested)
        fixture.http.unhold(.check)
        try fixture.click("test-connection")
        await fixture.runtime.finishEffects()
        XCTAssertTrue(fixture.runtime.state.setup.isConnected)
        XCTAssertEqual(fixture.http.requests.filter { ReviewHTTP.route($0) == .token }.count, 2)
        try fixture.storage.writeADC(refreshToken: "synthetic-m3-next-refresh")
        try fixture.click("advanced-disclosure")
        try fixture.click("refresh-status")
        await fixture.runtime.finishEffects()
        XCTAssertFalse(fixture.runtime.state.setup.isConnected)
        fixture.http.override(.token, with: ReviewHTTP.reply(#"{"error":"invalid_grant"}"#, status: 400))
        try fixture.click("test-connection")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.runtime.state.setup.connection, .failed(.tokenRefresh(statusCode: 400, code: "invalid_grant")))
        XCTAssertEqual(fixture.http.requests.filter { ReviewHTTP.route($0) == .check }.count, 2)
        await fixture.finish()
    }

    func testUC003ObservedExternalConfigReplacesIdleActorBeforeHeldProbe() async throws {
        for provider in TranscriptionProvider.allCases {
            let fixture = try ReviewNativeFixture()
            await fixture.launch()
            let oldGeneration = fixture.runtime.state.dictation.controllerGeneration
            let oldMonitor = try XCTUnwrap(fixture.storage.monitors.last)
            XCTAssertTrue(AppConfig.write(PersistedConfig(provider: provider.rawValue, apiKey: "synthetic-m3-external-key", model: "synthetic-m3-external-openai", geminiProject: "synthetic-m3-external-project", geminiModel: "synthetic-m3-external-gemini"), to: fixture.storage.configURL))
            fixture.http.hold(.check)
            try fixture.click("test-connection")
            await fixture.http.waitForRequests(provider == .openai ? 1 : 2)
            await waitForState(fixture.runtime) { $0.isMonitoring && $0.dictation.controllerGeneration != oldGeneration }
            XCTAssertEqual(oldMonitor.stopCount, 1)
            XCTAssertEqual(fixture.storage.controllerConfigs.last?.provider, provider)
            XCTAssertEqual(fixture.storage.controllerConfigs.last?.apiKey, "synthetic-m3-external-key")
            XCTAssertEqual(try fixture.text("connection-status"), "Testing…")
            fixture.storage.monitors.last?.down()
            await waitForState(fixture.runtime) { $0.dictation.recording != nil }
            XCTAssertEqual(fixture.runtime.state.dictation.recording?.engineLabel, fixture.storage.controllerConfigs.last?.engineLabel)
            fixture.storage.audio.configure { $0.time = 11 }
            fixture.storage.monitors.last?.up()
            await fixture.runtime.finishKeyEvents()
            let request = try XCTUnwrap(fixture.http.requests.last)
            XCTAssertEqual(ReviewHTTP.route(request), .transcription)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), provider == .openai ? "Bearer synthetic-m3-external-key" : "Bearer synthetic-m3-token")
            XCTAssertTrue(provider == .openai ? String(decoding: request.httpBody ?? Data(), as: UTF8.self).contains("synthetic-m3-external-openai") : request.url!.path.contains("synthetic-m3-external-gemini"))
            XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 1)
            fixture.http.release(.check)
            await fixture.runtime.finishEffects()
            XCTAssertTrue(fixture.runtime.state.setup.isConnected)
            await fixture.finish()
        }
    }

    func testUC003MissingInvalidAndUnsupportedObservedConfigNeverProbeOldSettings() async throws {
        for variant in ["missing", "invalid", "unsupported"] {
            let fixture = try ReviewNativeFixture()
            await fixture.launch()
            let oldMonitor = try XCTUnwrap(fixture.storage.monitors.last)
            let oldActor = try XCTUnwrap(fixture.storage.controllers.last)
            if variant == "missing" { try fixture.removeOwned(fixture.storage.configURL) }
            else { XCTAssertTrue(AppConfig.write(PersistedConfig(apiKey: variant == "invalid" ? "" : "synthetic-m3-key", endpoint: variant == "unsupported" ? "https://synthetic.invalid/not-metadata" : nil), to: fixture.storage.configURL)) }
            try fixture.click("test-connection")
            await fixture.runtime.finishEffects()
            XCTAssertFalse(try fixture.button("test-connection").isEnabled)
            XCTAssertFalse(fixture.runtime.state.setup.isConnected)
            XCTAssertTrue(fixture.http.requests.isEmpty)
            if variant != "unsupported" {
                XCTAssertNil(fixture.runtime.state.config)
                XCTAssertFalse(fixture.runtime.state.isMonitoring)
                XCTAssertEqual(oldMonitor.stopCount, 1)
                oldMonitor.down()
                await oldActor.handleKeyDown()
                await fixture.runtime.finishKeyEvents()
                XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 0)
            }
            await fixture.finish()
        }
    }

    func testUC008BusySavePinsActualProviderAndNeverReplaysRejectedDown() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let generation = fixture.runtime.state.dictation.controllerGeneration
        fixture.storage.monitors.last?.down()
        await waitForState(fixture.runtime) { $0.dictation.recording != nil }
        let pinned = fixture.runtime.state.dictation.recording?.engineLabel
        try fixture.select(.gemini)
        try fixture.edit("gemini-model", "synthetic-m3-next-model")
        try fixture.click("save-settings")
        XCTAssertEqual(fixture.runtime.state.dictation.recording?.engineLabel, pinned)
        XCTAssertEqual(fixture.storage.controllers.count, 1)
        fixture.http.hold(.transcription)
        fixture.storage.audio.configure { $0.time = 11 }
        fixture.storage.monitors.last?.up()
        await fixture.http.waitForRequests(1)
        await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .transcribing }
        XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)
        fixture.storage.monitors.last?.down()
        let oldRequest = try XCTUnwrap(fixture.http.requests.last)
        XCTAssertEqual(oldRequest.url?.path, "/v1/audio/transcriptions")
        XCTAssertTrue(String(decoding: oldRequest.httpBody ?? Data(), as: UTF8.self).contains("synthetic-m3-openai"))
        fixture.http.release(.transcription)
        await fixture.runtime.finishKeyEvents()
        await fixture.runtime.finishEffects()
        await waitForState(fixture.runtime) { $0.isMonitoring && $0.dictation.controllerGeneration != generation }
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 1)
        XCTAssertEqual(fixture.storage.controllerConfigs.last?.geminiModel, "synthetic-m3-next-model")
        fixture.http.unhold(.transcription)
        fixture.storage.monitors.last?.down()
        await waitForState(fixture.runtime) { $0.dictation.recording != nil }
        XCTAssertEqual(fixture.runtime.state.dictation.recording?.engineLabel, "Gemini (Vertex) · synthetic-m3-next-model")
        fixture.storage.audio.configure { $0.time = 12 }
        fixture.storage.monitors.last?.up()
        await fixture.runtime.finishKeyEvents()
        XCTAssertEqual(fixture.storage.audio.snapshot().outputTexts.count, 2)
        XCTAssertTrue(fixture.http.requests.last!.url!.path.contains("synthetic-m3-next-model:generateContent"))
        await fixture.finish()
    }

    func testUC005QueuedNativeEffectsAndHotkeysAreRevokedInQuitTurn() async throws {
        for queueKeys in [false, true] {
            let fixture = try ReviewNativeFixture()
            _ = try AppConfig.save(launchAtLogin: false, to: fixture.storage.configURL).get()
            if !queueKeys { fixture.storage.permissions = MainPagePermissions(microphone: .notRequested, accessibility: false, postEvents: false, listenEvents: false) }
            await fixture.launch()
            if queueKeys {
                fixture.storage.monitors.last?.down()
                fixture.storage.monitors.last?.up()
            } else {
                for id in ["test-connection", "login-enabled", "request-microphone", "request-accessibility", "request-input-monitoring", "advanced-disclosure", "run-output-test"] { try fixture.click(id) }
            }
            XCTAssertEqual(fixture.delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
            XCTAssertTrue(fixture.runtime.isShutdown)
            XCTAssertTrue(fixture.terminationReplies.isEmpty)
            XCTAssertEqual(fixture.delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
            await fixture.delegate.terminationTask?.value
            await fixture.runtime.finishEffects()
            await fixture.runtime.finishKeyEvents()
            XCTAssertTrue(fixture.login.mutations.isEmpty)
            XCTAssertTrue(fixture.storage.actions.isEmpty)
            XCTAssertTrue(fixture.http.requests.isEmpty)
            XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 0)
            XCTAssertEqual(fixture.terminationReplies, [true])
            XCTAssertFalse(fixture.delegate.applicationShouldHandleReopen(NSApplication.shared, hasVisibleWindows: false))
            await fixture.finish()
        }
    }

    func testUC008RetirementRenderReleasesActualConsumerBeforeActorShutdown() async throws {
        for quit in [false, true] {
            let fixture = try ReviewNativeFixture()
            await fixture.launch()
            fixture.http.hold(.transcription)
            fixture.storage.monitors.last?.down()
            await waitForState(fixture.runtime) { $0.dictation.recording != nil }
            fixture.storage.audio.configure { $0.time = 11 }
            fixture.storage.monitors.last?.up()
            await fixture.http.waitForRequests(1)
            await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .transcribing }
            let render = fixture.runtime.onRender
            var released = false
            fixture.runtime.onRender = { state in
                render?(state)
                if state.dictation.controllerGeneration == nil, !released {
                    released = true
                    fixture.http.release(.transcription)
                }
            }
            if quit {
                XCTAssertEqual(fixture.delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
                XCTAssertTrue(released, "transport continuation resumes in retirement render, before shutdown Task is installed")
                await fixture.delegate.terminationTask?.value
                XCTAssertEqual(fixture.removedAtTermination, [1])
            } else {
                fixture.storage.permissions = MainPagePermissions(microphone: .denied, accessibility: true, postEvents: true, listenEvents: true)
                try fixture.click("advanced-disclosure")
                try fixture.click("refresh-status")
                await fixture.runtime.finishEffects()
                await fixture.runtime.finishKeyEvents()
                XCTAssertTrue(released)
                XCTAssertFalse(fixture.runtime.isShutdown)
            }
            XCTAssertTrue(fixture.storage.audio.snapshot().outputTexts.isEmpty)
            XCTAssertEqual(fixture.storage.audio.snapshot().removedFiles.count, 1)
            XCTAssertNil(fixture.runtime.state.dictation.controllerGeneration)
            XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)
            XCTAssertEqual(fixture.shown, 1)
            fixture.runtime.onRender = render
            await fixture.finish()
        }
    }

    func testUC005QuitDrainsMultipleRetiredConsumersAndRejectsLateProvider() async throws {
        let removals = AsyncStream<URL>.makeStream()
        let fixture = try ReviewNativeFixture(onRemoved: { removals.continuation.yield($0) })
        await fixture.launch()
        fixture.http.hold(.transcription)
        try fixture.click("advanced-disclosure")
        for index in 0..<2 {
            fixture.storage.audio.configure { $0.time = Double(10 + index * 10) }
            fixture.storage.monitors.last?.down()
            await waitForState(fixture.runtime) { $0.dictation.recording != nil }
            fixture.storage.audio.configure { $0.time += 1 }
            fixture.storage.monitors.last?.up()
            await fixture.http.waitForRequests(index + 1)
            await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .transcribing }
            if index == 0 {
                fixture.storage.permissions = MainPagePermissions(microphone: .denied, accessibility: true, postEvents: true, listenEvents: true)
                try fixture.click("refresh-status")
                await fixture.runtime.finishEffects()
                fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true)
                try fixture.click("refresh-status")
                await fixture.runtime.finishEffects()
            }
        }
        XCTAssertEqual(fixture.storage.controllers.count, 2)
        XCTAssertEqual(Set(fixture.storage.audio.snapshot().transcribedFiles).count, 2)
        fixture.http.hold(.check)
        try fixture.click("test-connection")
        await fixture.http.waitForRequests(3)
        XCTAssertEqual(fixture.delegate.applicationShouldTerminate(NSApplication.shared), .terminateLater)
        XCTAssertTrue(fixture.terminationReplies.isEmpty)
        var iterator = removals.stream.makeAsyncIterator()
        fixture.http.release(.transcription)
        let firstRemoved = await iterator.next()
        XCTAssertEqual(firstRemoved, fixture.storage.audio.snapshot().transcribedFiles.first)
        XCTAssertTrue(fixture.terminationReplies.isEmpty, "one previously retired consumer is not the whole ownership set")
        XCTAssertEqual(fixture.storage.audio.snapshot().removedFiles.count, 1)
        fixture.http.release(.transcription)
        await fixture.delegate.terminationTask?.value
        XCTAssertEqual(fixture.terminationReplies, [true])
        XCTAssertEqual(fixture.removedAtTermination, [2])
        fixture.http.release(.check)
        await fixture.runtime.finishEffects()
        XCTAssertFalse(fixture.runtime.state.setup.isConnected)
        XCTAssertEqual(try fixture.text("connection-status"), "Not tested")
        XCTAssertTrue(fixture.storage.audio.snapshot().outputTexts.isEmpty)
        XCTAssertEqual(fixture.login.mutations, ["register"], "only the launch login default registered")
        removals.continuation.finish()
        await fixture.finish()
    }

    func testUC006UC007ActualLoginAdapterHonorsOffApprovalFailureRetryAndLegacyOwnership() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let launchMutations = fixture.login.mutations
        try fixture.click("login-enabled")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try AppConfig.loadLoginPreference(from: fixture.storage.configURL).get(), false)
        try fixture.click("test-connection")
        await fixture.runtime.finishEffects()
        XCTAssertTrue(fixture.runtime.state.setupReadiness.isSetupComplete)
        XCTAssertEqual(fixture.runtime.state.login.desired, false)
        XCTAssertEqual(fixture.login.mutations, launchMutations + ["unregister"],
                       "turning the switch off unregisters exactly once")
        fixture.login.mainStatus = .enabled
        try fixture.click("advanced-disclosure")
        try fixture.click("refresh-status")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try fixture.text("login-status"), "On")
        XCTAssertTrue(try fixture.text("login-detail").contains("Requested: Off"))
        XCTAssertEqual(fixture.login.mutations, launchMutations + ["unregister"],
                       "refresh never counteracts external OS state")
        try fixture.click("login-enabled")
        await fixture.runtime.finishEffects()
        fixture.login.mainStatus = .requiresApproval
        try fixture.click("refresh-status")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try fixture.text("login-status"), "Needs approval")
        XCTAssertTrue(try fixture.text("login-detail").contains("System Settings"))
        try fixture.click("retry-login")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.login.mutations, launchMutations + ["unregister"],
                       "a needs-approval retry performs no OS mutation")
        fixture.login.mainStatus = .notRegistered
        fixture.login.enableFailure = LoginSystemFailure("synthetic policy refused enable")
        try fixture.click("retry-login")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try fixture.text("login-status"), "Off")
        XCTAssertTrue(try fixture.text("login-detail").contains("synthetic policy refused enable"))
        fixture.login.enableFailure = nil
        try fixture.click("retry-login")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try fixture.text("login-status"), "On")
        fixture.login.disableFailure = LoginSystemFailure("synthetic policy refused disable")
        try fixture.click("login-enabled")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try fixture.text("login-status"), "On")
        XCTAssertTrue(try fixture.text("login-detail").contains("Requested: Off"))
        fixture.login.disableFailure = nil
        try fixture.click("retry-login")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(try fixture.text("login-status"), "Off")
        await fixture.finish()

        for owned in [false, true] {
            let legacy = try ReviewNativeFixture()
            let data = owned ? try LegacyLoginItem(bundleURL: legacy.login.bundleURL, disabled: false).plistData().get() : Data("synthetic foreign launch agent".utf8)
            try data.write(to: legacy.login.plistURL)
            legacy.login.legacyStatus = .enabled
            await legacy.launch()
            try legacy.click("test-connection")
            await legacy.runtime.finishEffects()
            XCTAssertFalse(legacy.login.mutations.contains("register"))
            if owned {
                XCTAssertEqual(legacy.runtime.state.login.observed?.backend, .legacy(legacy.login.plistURL))
                XCTAssertEqual(try legacy.text("login-status"), "On")
                try legacy.click("login-enabled")
                await legacy.runtime.finishEffects()
                XCTAssertEqual(legacy.login.commands.filter { $0.arguments.first != "print-disabled" }, [.legacySetEnabled(false, plistURL: legacy.login.plistURL)])
                XCTAssertEqual(try legacy.text("login-status"), "Off")
            } else {
                XCTAssertEqual(try legacy.text("login-status"), "Unavailable")
                XCTAssertTrue(legacy.login.commands.isEmpty)
                XCTAssertTrue(legacy.login.mutations.isEmpty)
            }
            XCTAssertEqual(try Data(contentsOf: legacy.login.plistURL), data)
            await legacy.finish()
        }
    }

    func testUC008UC009FailureAndOutputFallbackRemainVisibleWithoutFullSetup() async throws {
        let cases = ["start", "short", "missing", "empty", "api", "no-post-events", "typing-failed", "history-failed"]
        for variant in cases {
            let fixture = try ReviewNativeFixture()
            fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: false, listenEvents: false)
            fixture.storage.audio.configure { state in
                state.startResult = variant != "start"
                state.hasAudio = variant != "missing"
                state.outputResult = variant == "no-post-events"
                    ? .notInserted(.postEventAccessMissing)
                    : (variant == "typing-failed" ? .notInserted(.typingFailed) : .inserted)
            }
            if variant == "empty" { fixture.http.override(.transcription, with: ReviewHTTP.reply(#"{"text":"  "}"#)) }
            if variant == "api" { fixture.http.override(.transcription, with: ReviewHTTP.reply(#"{"error":{"code":"synthetic_unavailable"}}"#, status: 503)) }
            let historyURL = TranscriptionHistoryStore.url(alongside: fixture.storage.configURL)
            let corruptHistory = Data("not a history document".utf8)
            if variant == "history-failed" { try corruptHistory.write(to: historyURL) }
            await fixture.launch()
            XCTAssertTrue(fixture.runtime.state.isMonitoring)
            XCTAssertFalse(fixture.runtime.state.setupReadiness.isSetupComplete)
            XCTAssertTrue(try fixture.text("accessibility-detail").contains("PostEvent access is missing"))
            XCTAssertTrue(try fixture.text("input-monitoring-detail").contains("polling fallback"))
            fixture.storage.monitors.last?.down()
            if variant != "start" {
                await waitForState(fixture.runtime) { $0.dictation.recording != nil }
                fixture.storage.audio.configure { $0.time = variant == "short" ? 10.01 : 11 }
                fixture.storage.monitors.last?.up()
            }
            await fixture.runtime.finishKeyEvents()
            await waitForState(fixture.runtime) { $0.dictation.outcome != nil }
            XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)
            let feedback = try fixture.text("runtime-feedback")
            let expected = ["start": "Couldn't start", "short": "slightly longer", "missing": "audio is missing",
                            "empty": "No transcription", "api": "synthetic_unavailable",
                            "no-post-events": "saved to history", "typing-failed": "saved to history",
                            "history-failed": "history save failed"]
            let expectedText = try XCTUnwrap(expected[variant], "\(variant): \(feedback)")
            XCTAssertTrue(feedback.contains(expectedText), "\(variant): \(feedback)")
            XCTAssertEqual(fixture.storage.audio.snapshot().outputTexts.count,
                           ["no-post-events", "typing-failed", "history-failed"].contains(variant) ? 1 : 0)
            if variant == "history-failed" {
                XCTAssertFalse(feedback.contains("saved to history"), "a failed save is never reported as saved")
                XCTAssertEqual(try Data(contentsOf: historyURL), corruptHistory,
                               "an unreadable history file is never overwritten")
            }
            if variant == "no-post-events" || variant == "typing-failed" {
                let snapshot = await fixture.storage.historyStore.load()
                XCTAssertEqual(snapshot.entries.count, 1, "the transcript is saved to history")
            }
            XCTAssertTrue(fixture.storage.pasteboardWrites.isEmpty, "dictation performs no pasteboard write")
            XCTAssertTrue(fixture.login.mutations.isEmpty)
            await fixture.finish()
        }
    }

    func testUC008CancelledShutdownCallerStillRetiresActorAndCleansOwnedFile() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let actor = try XCTUnwrap(fixture.storage.controllers.last)
        let rejected = Task { await actor.handleKeyDown() }
        rejected.cancel()
        await rejected.value
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 0)
        fixture.storage.monitors.last?.down()
        await waitForState(fixture.runtime) { $0.dictation.recording != nil }
        let shutdown = Task { await actor.shutdown() }
        shutdown.cancel()
        await shutdown.value
        await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .idle }
        XCTAssertEqual(fixture.storage.audio.snapshot().removedFiles.count, 1)
        XCTAssertEqual(fixture.storage.audio.snapshot().stopCount, 1)
        XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)
        XCTAssertTrue(fixture.http.requests.isEmpty)
        await actor.handleKeyDown()
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, 1)
        await fixture.finish()
    }
}

// Reuse the audited config, clock, meter and monitor primitives, not their final transcribe result.
@MainActor
private final class ReviewNativeFixture {
    nonisolated static let instant = Date(timeIntervalSince1970: 314159)
    let storage: MainPageFixture
    let http = ReviewHTTP()
    let login: ReviewLoginIO
    let onRemoved: @Sendable (URL) -> Void
    var shown = 0
    var registrations = 0
    var terminationReplies: [Bool] = []
    var removedAtTermination: [Int] = []
    lazy var delegate: EchoAppDelegate = makeDelegate()
    var runtime: MainPageRuntime { delegate.runtime }

    init(provider: TranscriptionProvider = .openai, onRemoved: @escaping @Sendable (URL) -> Void = { _ in }) throws {
        storage = try MainPageFixture(provider: provider)
        login = ReviewLoginIO(directory: storage.directory)
        self.onRemoved = onRemoved
        XCTAssertTrue(AppConfig.write(PersistedConfig(provider: provider.rawValue, apiKey: "synthetic-m3-key", model: "synthetic-m3-openai", geminiProject: "synthetic-m3-project", geminiModel: "synthetic-m3-gemini"), to: storage.configURL))
        try storage.writeADC(refreshToken: "synthetic-m3-refresh")
    }

    func makeDelegate() -> EchoAppDelegate {
        _ = NSApplication.shared
        let storage = storage, http = http, login = login
        let auth = VertexTokenProvider(adcURL: storage.adcURL, http: { await http.request($0) })
        let dependencies = MainPageDependencies(
            prepareConfiguration: { SetupDraft(config: AppConfig.loadForDisplay(from: storage.configURL) ?? AppConfig()) },
            readSaved: { AppConfig.loadForDisplay(from: storage.configURL) },
            saveDraft: { AppConfig.save(draft: $0, to: storage.configURL) },
            saveProvider: { provider in
                guard AppConfig.save(provider: provider, to: storage.configURL), let saved = AppConfig.loadForDisplay(from: storage.configURL) else { return .failure(.writeFailed) }
                return .success(saved)
            },
            authContext: { await auth.credentialContext() },
            validateConnection: { request in await ProviderConnection.validate(request, http: { await http.request($0) }, token: { await auth.connectionToken() }, now: { Self.instant }) },
            loadConnectionReceipt: { [self] _ in storage.receipt },
            saveConnectionReceipt: { [self] _, stored in storage.receipt = stored },
            permissions: { storage.permissions },
            requestPermission: { request in
                switch request {
                case .microphone: storage.actions.append("microphone")
                case .accessibility: storage.actions.append("accessibility")
                case .inputMonitoring: storage.actions.append("inputMonitoring")
                }
                return PermissionGuidance.statusMessage(for: PermissionGuidance.paneToOpen(accessibilityTrusted: storage.permissions.accessibility, postEventAccess: storage.permissions.postEvents, listenEventAccess: storage.permissions.listenEvents))
            },
            makeMonitor: { down, up in
                let monitor = MainPageMonitorFixture(down: down, up: up)
                storage.monitors.append(monitor)
                return monitor
            },
            makeController: { [self] config, generation, update in makeController(config, generation, update, auth) },
            loadLoginPreference: { AppConfig.loadLoginPreference(from: storage.configURL).mapError { _ in LoginFailure(operation: .loadPreference, reason: "synthetic config read failed") } },
            persistLoginPreference: { enabled in
                login.ledger.append("persist:\(enabled)")
                return AppConfig.save(launchAtLogin: enabled, to: storage.configURL).mapError { _ in LoginFailure(operation: .persistPreference, reason: "synthetic config save failed") }
            },
            login: login.adapter(),
            diagnostics: { storage.actions.append("diagnostics"); return "synthetic diagnostics only" },
            outputTest: { _ in storage.actions.append("output"); return OutputTestReport(diagnosticsText: "synthetic output only", method: "fixture") },
            waitForOutputTest: { _ in storage.actions.append("wait-output") },
            openPrivacySettings: { storage.actions.append("privacy") }, now: { Self.instant },
            historyStore: storage.historyStore,
            copyTextToPasteboard: { [storage] text in storage.pasteboardWrites.append(text); return true })
        return EchoAppDelegate(runtime: MainPageRuntime(dependencies: dependencies), windowController: EchoWindowController(),
            recordingHUD: RecordingHudController(show: { _ in }, hide: { _ in }),
            application: EchoApplicationIO(showMainWindow: { [self] _ in shown += 1 }, registerServices: { [self] _ in registrations += 1 }, replyToTermination: { [self] reply in
                removedAtTermination.append(storage.audio.snapshot().removedFiles.count)
                terminationReplies.append(reply)
            }))
    }

    func makeController(_ config: AppConfig, _ generation: UUID, _ update: @escaping @Sendable (DictationUpdate) -> Void, _ auth: VertexTokenProvider) -> DictationController {
        let audio = storage.audio, base = audio.dependencies, http = http, directory = storage.directory, onRemoved = onRemoved
        let historyStore = storage.historyStore
        let currentFile = OSAllocatedUnfairLock<URL?>(initialState: nil)
        let transcribe: @Sendable (URL) async -> Result<String, TranscriptionError>
        if config.provider == .openai {
            let transcriber = OpenAITranscriber(config: config, dataLoader: { try await http.load($0) })
            transcribe = { await transcriber.transcribe(audioURL: $0) }
        } else {
            let transcriber = VertexGeminiTranscriber(project: config.geminiProject, location: config.geminiLocation, model: config.geminiModel, tokenProvider: { try await auth.accessToken() }, dataLoader: { try await http.load($0) })
            transcribe = { await transcriber.transcribe(audioURL: $0) }
        }
        let dependencies = DictationDependencies(startRecording: {
            guard base.startRecording() else { return false }
            guard audio.snapshot().hasAudio else { return true }
            let file = directory.appendingPathComponent("synthetic-audio-\(UUID().uuidString).m4a")
            let created = FileManager.default.createFile(atPath: file.path, contents: Data("synthetic-m3-audio-not-microphone".utf8))
            currentFile.withLock { $0 = file }
            return created
        }, stopRecording: {
            _ = base.stopRecording()
            return currentFile.withLock { file in defer { file = nil }; return file }
        }, transcribe: { url in
            audio.configure { $0.transcribedFiles.append(url); $0.ledger.append("transcribe") }
            return await transcribe(url)
        }, outputText: { text in
            base.outputText(text)
        }, recordTranscript: DictationDependencies.recordSeam(historyStore: historyStore), now: base.now, byteCount: { url in
            guard let url else { return 0 }
            return (try? Data(contentsOf: url))?.count ?? 0
        }, removeFile: { url in
            precondition(url.resolvingSymlinksInPath().deletingLastPathComponent() == directory.resolvingSymlinksInPath())
            let removal = Result { try FileManager.default.removeItem(at: url) }
            if case let .failure(error) = removal { XCTFail("Owned audio cleanup failed: \(error)") }
            base.removeFile(url)
            onRemoved(url)
        }, averagePower: base.averagePower, meterTicks: base.meterTicks, monotonicTime: base.monotonicTime)
        let controller = DictationController(dependencies: dependencies, providerLabel: config.provider.displayName, controllerGeneration: generation, engineLabel: config.engineLabel, onUpdate: { value in audio.configure { $0.updates.append(value) }; update(value) }, onStatus: { value in audio.configure { $0.statuses.append(value) } })
        storage.controllers.append(controller)
        storage.controllerConfigs.append(config)
        return controller
    }

    func launch(login: Bool = false) async {
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification, object: NSApplication.shared, userInfo: ["synthetic-login-launch": login]))
        await delegate.launchTask?.value
        await runtime.finishEffects()
    }
    func views(_ view: NSView?) -> [NSView] { guard let view else { return [] }; return [view] + view.subviews.flatMap { views($0) } }
    func control<T: NSView>(_ id: String) throws -> T { try XCTUnwrap(views(delegate.windowController.window?.contentView).first { $0.identifier?.rawValue == id } as? T, id) }
    func hudControl<T: NSView>(_ id: String) throws -> T { try XCTUnwrap(views(delegate.recordingHUD.panel.contentView).first { $0.identifier?.rawValue == id } as? T, id) }
    func button(_ id: String) throws -> NSButton { try control(id) }
    func text(_ id: String) throws -> String { let field: NSTextField = try control(id); return field.stringValue }
    func hudText(_ id: String) throws -> String { let field: NSTextField = try hudControl(id); return field.stringValue }
    func click(_ id: String) throws { let button = try button(id); XCTAssertTrue(button.isEnabled, id); button.performClick(nil) }
    func edit(_ id: String, _ value: String) throws {
        let field: NSTextField = try control(id)
        field.stringValue = value
        delegate.windowController.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
    }
    func select(_ provider: TranscriptionProvider) throws {
        let control: NSSegmentedControl = try self.control("provider-selector")
        control.selectedSegment = TranscriptionProvider.allCases.firstIndex(of: provider)!
        XCTAssertTrue(control.sendAction(control.action, to: control.target))
    }
    func assertHint(ready: Bool) throws {
        let hint: NSTextField = try control("ready-hint")
        XCTAssertEqual(hint.stringValue.contains("Ready — hold right Option"), ready)
        XCTAssertNil(hint.target)
        XCTAssertNil(hint.action)
        XCTAssertFalse(hint.isEditable || hint.isSelectable)
        XCTAssertTrue(hint.gestureRecognizers.isEmpty)
        let window = try XCTUnwrap(delegate.windowController.window)
        let content = window.contentView
        let starts = storage.audio.snapshot().startCount, outputs = storage.audio.snapshot().outputTexts.count
        let event = try XCTUnwrap(NSEvent.mouseEvent(with: .leftMouseDown, location: hint.convert(NSPoint(x: hint.bounds.midX, y: hint.bounds.midY), to: nil), modifierFlags: [], timestamp: 1, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        hint.mouseDown(with: event)
        XCTAssertTrue(window.contentView === content)
        XCTAssertEqual(storage.audio.snapshot().startCount, starts)
        XCTAssertEqual(storage.audio.snapshot().outputTexts.count, outputs)
        XCTAssertFalse(window.isVisible)
    }
    func removeOwned(_ url: URL) throws {
        precondition(url.resolvingSymlinksInPath().deletingLastPathComponent() == storage.directory.resolvingSymlinksInPath())
        try FileManager.default.removeItem(at: url)
    }
    func finish() async {
        await runtime.shutdown()
        await runtime.finishEffects()
        await runtime.finishKeyEvents()
        XCTAssertEqual(http.pendingCount, 0)
        XCTAssertFalse(delegate.windowController.window?.isVisible ?? true)
        XCTAssertFalse(delegate.recordingHUD.panel.isVisible)
        let remaining = try! FileManager.default.contentsOfDirectory(at: storage.directory, includingPropertiesForKeys: nil)
        XCTAssertFalse(remaining.contains { $0.pathExtension == "m4a" }, "all owned audio must be removed by production consumer cleanup")
        precondition(storage.directory.resolvingSymlinksInPath().deletingLastPathComponent() == TestPaths.root.resolvingSymlinksInPath())
        EchoLogger.log("m3_native_fixture closed requests=\(http.requests.count) starts=\(storage.audio.snapshot().startCount) outputs=\(storage.audio.snapshot().outputTexts.count) removals=\(storage.audio.snapshot().removedFiles.count) replies=\(terminationReplies.count)")
        storage.cleanup()
    }
}

private final class ReviewHTTP: Sendable {
    enum Route: Hashable, Sendable { case token, check, transcription }
    struct State {
        var requests: [URLRequest] = []
        var held: Set<Route> = []
        var overrides: [Route: Result<ProbeHTTPReply, ConnectionFailure>] = [:]
        var pending: [(Route, Result<ProbeHTTPReply, ConnectionFailure>, CheckedContinuation<Result<ProbeHTTPReply, ConnectionFailure>, Never>)] = []
        var waiters: [(Int, CheckedContinuation<Void, Never>)] = []
    }
    private let state = OSAllocatedUnfairLock(initialState: State())
    var requests: [URLRequest] { state.withLock { $0.requests } }
    var pendingCount: Int { state.withLock { $0.pending.count } }
    static func route(_ request: URLRequest) -> Route {
        if request.url?.host == "oauth2.googleapis.com" { return .token }
        return request.url!.path.contains("audio/transcriptions") || request.url!.path.hasSuffix(":generateContent") ? .transcription : .check
    }
    static func reply(_ body: String, status: Int = 200) -> Result<ProbeHTTPReply, ConnectionFailure> { .success(ProbeHTTPReply(data: Data(body.utf8), statusCode: status)) }
    func override(_ route: Route, with value: Result<ProbeHTTPReply, ConnectionFailure>?) { state.withLock { $0.overrides[route] = value } }
    func hold(_ route: Route) { state.withLock { _ = $0.held.insert(route) } }
    func unhold(_ route: Route) { state.withLock { _ = $0.held.remove(route) } }
    func request(_ request: URLRequest) async -> Result<ProbeHTTPReply, ConnectionFailure> {
        XCTAssertTrue(["api.openai.com", "oauth2.googleapis.com", "aiplatform.googleapis.com"].contains(request.url!.host!), "unexpected request must not escape fake transport")
        return await withCheckedContinuation { continuation in
            let ready = state.withLock { state in
                let route = Self.route(request)
                let defaultBody: String
                switch route {
                case .token: defaultBody = #"{"access_token":"synthetic-m3-token","expires_in":3600}"#
                case .check: defaultBody = request.httpMethod == "GET" ? "{\"id\":\"\(request.url!.lastPathComponent)\"}" : #"{"totalTokens":7}"#
                case .transcription: defaultBody = request.url!.host == "api.openai.com" ? #"{"text":"  synthetic M3 dictation  "}"# : #"{"candidates":[{"content":{"parts":[{"text":"  synthetic M3 dictation  "}]}}]}"#
                }
                let result = state.overrides[route] ?? Self.reply(defaultBody)
                state.requests.append(request)
                if state.held.contains(route) { state.pending.append((route, result, continuation)) }
                else { continuation.resume(returning: result) }
                let ready = state.waiters.filter { state.requests.count >= $0.0 }
                state.waiters.removeAll { state.requests.count >= $0.0 }
                return ready
            }
            ready.forEach { $0.1.resume() }
        }
    }
    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        let reply = try await self.request(request).get()
        return (reply.data, try XCTUnwrap(HTTPURLResponse(url: request.url!, statusCode: reply.statusCode!, httpVersion: nil, headerFields: nil)))
    }
    func waitForRequests(_ count: Int) async {
        await withCheckedContinuation { continuation in
            let ready = state.withLock { state in
                if state.requests.count >= count { return true }
                state.waiters.append((count, continuation))
                return false
            }
            if ready { continuation.resume() }
        }
    }
    func release(_ route: Route, occurrence: Int = 0, result: Result<ProbeHTTPReply, ConnectionFailure>? = nil) {
        let pending = state.withLock { state in
            let indices = state.pending.indices.filter { state.pending[$0].0 == route }
            precondition(indices.indices.contains(occurrence))
            return state.pending.remove(at: indices[occurrence])
        }
        pending.2.resume(returning: result ?? pending.1)
    }
}

@MainActor
private final class ReviewLoginIO {
    let bundleURL: URL
    let plistURL: URL
    var mainStatus: LoginServiceStatus = .notRegistered
    var legacyStatus: LoginServiceStatus = .notRegistered
    var launchDisabled: Bool?
    var enableFailure: LoginSystemFailure?
    var disableFailure: LoginSystemFailure?
    var ledger: [String] = []
    var mutations: [String] = []
    var commands: [LoginCommand] = []
    init(directory: URL) { bundleURL = directory.appendingPathComponent("Echo.app"); plistURL = directory.appendingPathComponent("com.echo.app.plist") }
    func adapter() -> LoginItemAdapter {
        LoginItemAdapter(legacyPlistURL: plistURL, dependencies: LoginAdapterDependencies(currentBundleURL: bundleURL, userID: 123,
            bundleInfo: { url in url == self.bundleURL ? LoginBundleInfo(bundleURL: url, identifier: "com.echo.app", packageType: "APPL", executableName: "Echo", executableURL: url.appendingPathComponent("Contents/MacOS/Echo"), isExecutable: true) : nil },
            readLegacyPlist: { url in
                XCTAssertEqual(url, self.plistURL)
                guard FileManager.default.fileExists(atPath: url.path) else { return .success(nil) }
                return Result { try Data(contentsOf: url) }.map(Optional.some).mapError { _ in LoginSystemFailure("synthetic plist read failed") }
            }, removeLegacyPlist: { url in
                XCTAssertEqual(url, self.plistURL)
                try? FileManager.default.removeItem(at: url)
                return .success(())
            }, mainAppStatus: { self.mainStatus }, legacyStatus: { _ in self.legacyStatus },
            registerMainApp: {
                self.mutations.append("register"); self.ledger.append("register")
                if let error = self.enableFailure { return .failure(error) }
                self.mainStatus = .enabled
                return .success(())
            }, unregisterMainApp: {
                self.mutations.append("unregister")
                if let error = self.disableFailure { return .failure(error) }
                self.mainStatus = .notRegistered
                return .success(())
            }, runCommand: { command in
                self.commands.append(command)
                if command.arguments.first == "print-disabled" {
                    let entry = self.launchDisabled.map { "\"com.echo.app\" => \($0)\n" } ?? ""
                    return .success(LoginProcessReply(exitCode: 0, standardOutput: "disabled services = {\n\(entry)}", standardError: ""))
                }
                XCTAssertEqual(command, .legacySetEnabled(command.arguments.first == "load", plistURL: self.plistURL))
                self.mutations.append(command.arguments[0])
                self.launchDisabled = command.arguments.first == "unload"
                self.legacyStatus = self.launchDisabled == true ? .notRegistered : .enabled
                return .success(LoginProcessReply(exitCode: 0, standardOutput: "", standardError: ""))
            }))
    }
}

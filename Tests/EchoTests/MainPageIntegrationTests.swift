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
        fixture.storage.permissions = MainPagePermissions(microphone: .notRequested, accessibility: false, postEvents: false, preflightListenEventAccess: false, iohidListenAccess: .unknown)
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
            if !queueKeys { fixture.storage.permissions = MainPagePermissions(microphone: .notRequested, accessibility: false, postEvents: false, preflightListenEventAccess: false, iohidListenAccess: .unknown) }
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
                fixture.storage.permissions = MainPagePermissions(microphone: .denied, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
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
                fixture.storage.permissions = MainPagePermissions(microphone: .denied, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
                try fixture.click("refresh-status")
                await fixture.runtime.finishEffects()
                fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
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
            fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: false, preflightListenEventAccess: false, iohidListenAccess: .unknown)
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

    // MARK: - M3 reviewer-facing integration (INT-020 shortcut, real delegate composition)

    func testUC002ShortcutCaptureThroughDelegatePersistsRebuildsAndRenamesGuidance() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let chord = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
        XCTAssertEqual(fixture.storage.monitors.count, 1)
        XCTAssertEqual(fixture.storage.monitors.first?.shortcut, .rightOption)
        XCTAssertEqual(try fixture.text("shortcut-value"), "right Option")
        XCTAssertEqual(try fixture.text("setup-subtitle"), "Hold right Option to dictate. Release to transcribe and insert.")
        XCTAssertTrue(try fixture.text("hotkey-status").contains("binding: right Option"))
        try fixture.assertHint(ready: true)

        // The real Record control installs the injected capture source and enters recording.
        try fixture.click("shortcut-record")
        XCTAssertEqual(fixture.capture.startCount, 1)
        XCTAssertEqual(try fixture.button("shortcut-record").title, "Cancel")
        XCTAssertTrue(try fixture.text("shortcut-detail").contains("Press the combination you want to hold. Escape cancels."))

        fixture.capture.flagsChanged(55, active: [.command])
        fixture.capture.flagsChanged(56, active: [.command, .shift])
        fixture.capture.keyDown(2, active: [.command, .shift], characters: "d")
        await fixture.runtime.finishEffects()
        await fixture.runtime.finishKeyEvents()

        XCTAssertEqual(fixture.capture.stopCount, 1)
        XCTAssertEqual(try fixture.button("shortcut-record").title, "Record shortcut")
        XCTAssertEqual(try XCTUnwrap(AppConfig.loadForDisplay(from: fixture.storage.configURL)).dictationShortcut,
                       .configured(chord))
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: fixture.storage.configURL)) as? [String: Any])
        XCTAssertNotNil(raw["dictation_shortcut"])
        let shortcut = try XCTUnwrap(raw["dictation_shortcut"] as? [String: Any])
        XCTAssertEqual(shortcut["kind"] as? String, "key_combination")
        XCTAssertEqual(shortcut["modifiers"] as? [String], ["shift", "command"])
        XCTAssertEqual(shortcut["key_code"] as? Int, 2)
        XCTAssertEqual(shortcut["key_label"] as? String, "D")
        XCTAssertNil(shortcut["is_valid"], "the decode-time verdict is never persisted")
        XCTAssertEqual(raw["transcription_provider"] as? String, "openai")
        XCTAssertEqual(raw["openai_api_key"] as? String, "synthetic-m3-key")
        XCTAssertEqual(raw["openai_transcription_model"] as? String, "synthetic-m3-openai")
        XCTAssertEqual(raw["gemini_project"] as? String, "synthetic-m3-project")
        XCTAssertEqual(raw["gemini_model"] as? String, "synthetic-m3-gemini")

        XCTAssertEqual(fixture.storage.monitors.count, 2)
        XCTAssertEqual(fixture.storage.monitors.first?.stopCount, 1)
        XCTAssertEqual(fixture.storage.monitors.last?.shortcut, chord)
        XCTAssertEqual(fixture.storage.monitors.last?.suppressInitialBegin, true)
        XCTAssertEqual(fixture.runtime.state.activeDictationShortcut, chord)
        XCTAssertEqual(try fixture.text("shortcut-value"), "⇧⌘D")
        XCTAssertEqual(try fixture.text("setup-subtitle"), "Hold ⇧⌘D to dictate. Release to transcribe and insert.")
        XCTAssertEqual(try fixture.text("ready-hint"), "Ready — hold ⇧⌘D to dictate; release to transcribe and insert")
        XCTAssertTrue(try fixture.text("hotkey-status").contains("binding: ⇧⌘D"))
        XCTAssertEqual(try fixture.text("runtime-feedback"), "Status: ready - hold ⇧⌘D")
        XCTAssertTrue(try fixture.text("shortcut-detail").isEmpty, "⌘⇧D is not in the reserved advisory table")
        await fixture.finish()
    }

    // These two methods cover R-004 (capture gate) and R-006 (held-chord suppression); UC-004 exactness lives in the matcher/tracker suites.
    func testShortcutCaptureGateBlocksTheInstalledMonitorThroughDelegate() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let monitor = try XCTUnwrap(fixture.storage.monitors.last)
        XCTAssertEqual(monitor.shortcut, .rightOption)
        let starts = fixture.storage.audio.snapshot().startCount
        let status = fixture.runtime.state.dictationStatus

        // While the card records, the installed monitor's callbacks still run but start nothing.
        try fixture.click("shortcut-record")
        XCTAssertEqual(try fixture.button("shortcut-record").title, "Cancel")
        monitor.down()
        monitor.up()
        await fixture.runtime.finishKeyEvents()
        await fixture.runtime.finishEffects()
        XCTAssertNil(fixture.runtime.state.dictation.recording)
        XCTAssertNil(fixture.runtime.state.dictation.latest)
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, starts)
        XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)
        XCTAssertEqual(fixture.runtime.state.dictationStatus, status)
        XCTAssertEqual(fixture.runtime.state.hotkeyDownCount, 0)
        XCTAssertEqual(fixture.runtime.state.hotkeyUpCount, 0)
        XCTAssertEqual(fixture.storage.monitors.count, 1, "the gate never rebuilds the monitor")

        // Cancel releases the gate; the same callbacks now start a normal session.
        try fixture.click("shortcut-record")
        XCTAssertEqual(fixture.capture.stopCount, 1)
        XCTAssertEqual(try fixture.button("shortcut-record").title, "Record shortcut")
        monitor.down()
        await waitForState(fixture.runtime) { $0.dictation.recording != nil }
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, starts + 1)
        XCTAssertTrue(fixture.delegate.recordingHUD.isPresented)
        fixture.storage.audio.configure { $0.time = 10.5 }
        monitor.up()
        await fixture.runtime.finishKeyEvents()
        await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .idle }
        XCTAssertEqual(fixture.storage.audio.snapshot().outputTexts, ["synthetic M3 dictation"])
        await fixture.finish()
    }

    func testShortcutCompletionSuppressionBlocksTheHeldChordThroughDelegate() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let chord = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
        try fixture.click("shortcut-record")
        fixture.capture.flagsChanged(55, active: [.command])
        fixture.capture.flagsChanged(56, active: [.command, .shift])
        fixture.capture.keyDown(2, active: [.command, .shift], characters: "d")
        await fixture.runtime.finishEffects()
        let monitor = try XCTUnwrap(fixture.storage.monitors.last)
        XCTAssertEqual(monitor.shortcut, chord)
        XCTAssertEqual(monitor.suppressInitialBegin, true)
        let controllers = fixture.storage.controllers.count
        let starts = fixture.storage.audio.snapshot().startCount

        // The captured chord is still held when the fresh monitor takes its first sample.
        monitor.sample(beginSatisfied: true, endSatisfied: false)
        await fixture.runtime.finishKeyEvents()
        await fixture.runtime.finishEffects()
        XCTAssertNil(fixture.runtime.state.dictation.recording, "the captured chord never starts a session")
        XCTAssertNil(fixture.runtime.state.dictation.latest)
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, starts)
        XCTAssertEqual(fixture.storage.controllers.count, controllers)
        XCTAssertEqual(fixture.runtime.state.hotkeyDownCount, 0)
        XCTAssertFalse(fixture.delegate.recordingHUD.isPresented)

        // Releasing disarms; the next real hold dictates and completes normally.
        monitor.sample(beginSatisfied: false, endSatisfied: true)
        monitor.sample(beginSatisfied: true, endSatisfied: false)
        await waitForState(fixture.runtime) { $0.dictation.recording != nil }
        XCTAssertEqual(fixture.storage.audio.snapshot().startCount, starts + 1)
        XCTAssertEqual(fixture.runtime.state.hotkeyDownCount, 1)
        fixture.storage.audio.configure { $0.time = 10.5 }
        monitor.up()
        await fixture.runtime.finishKeyEvents()
        await waitForState(fixture.runtime) { $0.dictation.latest?.phase == .idle }
        XCTAssertEqual(fixture.storage.audio.snapshot().outputTexts, ["synthetic M3 dictation"])
        await fixture.finish()
    }

    func testUC008ResetThroughDelegateRemovesTheFieldAndRestoresDefaultGuidance() async throws {
        let fixture = try ReviewNativeFixture()
        let chord = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
        XCTAssertEqual(try AppConfig.save(dictationShortcut: chord, to: fixture.storage.configURL).get().dictationShortcut,
                       .configured(chord))
        await fixture.launch()
        XCTAssertEqual(fixture.storage.monitors.count, 1)
        XCTAssertEqual(fixture.storage.monitors.last?.shortcut, chord)
        XCTAssertEqual(try fixture.text("shortcut-value"), "⇧⌘D")
        XCTAssertEqual(try fixture.text("setup-subtitle"), "Hold ⇧⌘D to dictate. Release to transcribe and insert.")
        XCTAssertTrue(try fixture.text("ready-hint").contains("⇧⌘D"))

        try fixture.click("shortcut-reset")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.capture.startCount, 0, "Reset performs no capture")
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: fixture.storage.configURL)) as? [String: Any])
        XCTAssertNil(raw["dictation_shortcut"], "Reset omits the field instead of writing a default object")
        XCTAssertEqual(raw["transcription_provider"] as? String, "openai")
        XCTAssertEqual(raw["openai_api_key"] as? String, "synthetic-m3-key")
        XCTAssertEqual(try XCTUnwrap(AppConfig.loadForDisplay(from: fixture.storage.configURL)).dictationShortcut, .default)
        XCTAssertEqual(fixture.storage.monitors.count, 2)
        XCTAssertEqual(fixture.storage.monitors.first?.stopCount, 1)
        XCTAssertEqual(fixture.storage.monitors.last?.shortcut, .rightOption)
        XCTAssertEqual(fixture.storage.monitors.last?.suppressInitialBegin, false, "reset is not a capture completion")
        XCTAssertEqual(fixture.runtime.state.activeDictationShortcut, .rightOption)
        XCTAssertEqual(try fixture.text("shortcut-value"), "right Option")
        XCTAssertEqual(try fixture.text("setup-subtitle"), "Hold right Option to dictate. Release to transcribe and insert.")
        XCTAssertEqual(try fixture.text("ready-hint"), "Ready — hold right Option to dictate; release to transcribe and insert")
        XCTAssertTrue(try fixture.text("hotkey-status").contains("binding: right Option"))
        XCTAssertEqual(try fixture.text("runtime-feedback"), "Status: ready - hold right Option")
        await fixture.finish()
    }

    func testUC003FunctionOnlyCaptureThroughDelegatePersistsAndRendersFn() async throws {
        let fixture = try ReviewNativeFixture()
        await fixture.launch()
        let fn = try XCTUnwrap(DictationShortcut.modifierKeys([.function]))
        try fixture.click("shortcut-record")
        fixture.capture.flagsChanged(63, active: [.function])
        fixture.capture.flagsChanged(63, active: [])
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.capture.stopCount, 1)
        XCTAssertEqual(try XCTUnwrap(AppConfig.loadForDisplay(from: fixture.storage.configURL)).dictationShortcut,
                       .configured(fn))
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: fixture.storage.configURL)) as? [String: Any])
        let shortcut = try XCTUnwrap(raw["dictation_shortcut"] as? [String: Any])
        XCTAssertEqual(shortcut["kind"] as? String, "modifier_keys")
        XCTAssertEqual(shortcut["modifier_keys"] as? [String], ["function"])
        XCTAssertEqual(fixture.storage.monitors.count, 2)
        XCTAssertEqual(fixture.storage.monitors.last?.shortcut, fn)
        XCTAssertEqual(fixture.storage.monitors.last?.suppressInitialBegin, true)
        XCTAssertEqual(try fixture.text("shortcut-value"), "fn")
        XCTAssertEqual(try fixture.text("setup-subtitle"), "Hold fn to dictate. Release to transcribe and insert.")
        XCTAssertEqual(try fixture.text("ready-hint"), "Ready — hold fn to dictate; release to transcribe and insert")
        XCTAssertTrue(try fixture.text("hotkey-status").contains("binding: fn"))
        XCTAssertEqual(try fixture.text("runtime-feedback"), "Status: ready - hold fn")
        await fixture.finish()
    }

    // MARK: - T-007 reviewer-owned integration (spec §10.1, §9.1)

    func testUC001DictationInsertsAndAppendsToHistoryWithoutPasteboard() async throws {
        let fixture = try HistoryIntegrationFixture()
        await fixture.launch()
        defer { fixture.cleanup() }

        // Absent store: empty readable history, empty state, Clear disabled.
        XCTAssertEqual(fixture.runtime.state.selectedMainTab, .setup)
        XCTAssertEqual(fixture.runtime.state.history.condition, .readable)
        XCTAssertTrue(fixture.runtime.state.history.entries.isEmpty)
        XCTAssertEqual(fixture.runtime.state.history.fileURL, fixture.historyURL)
        try fixture.showHistory()
        XCTAssertFalse(try fixture.control("history-page").isHidden)
        XCTAssertTrue(try fixture.control("setup-scroll").isHidden)
        XCTAssertFalse(try fixture.text("history-empty").isEmpty)
        XCTAssertEqual(try fixture.text("history-count"), "0 of 1000 entries")
        XCTAssertFalse(try fixture.button("history-clear").isEnabled)
        try fixture.showSetup()

        fixture.provider.enqueue(.success("  synthetic history dictation  "))
        try await fixture.dictate()
        let output = fixture.output.snapshot()
        XCTAssertEqual(fixture.runtime.state.dictationStatus, "inserted at the cursor")
        XCTAssertEqual(output.typedTexts, ["synthetic history dictation"])
        XCTAssertEqual(output.insertionAttempts, 1)
        XCTAssertEqual(output.historyTextsAtInsertion, ["synthetic history dictation"],
                       "the store commit is observed before insertion is attempted (append before status)")
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty, "dictation performs zero pasteboard writes")
        let document = try fixture.readHistoryDocument()
        XCTAssertEqual(document.version, 1)
        XCTAssertEqual(document.entries.map(\.text), ["synthetic history dictation"])
        XCTAssertEqual(fixture.runtime.state.history.entries.map(\.text), ["synthetic history dictation"])
        XCTAssertEqual(fixture.runtime.state.history.cap, 1000)

        try fixture.showHistory()
        let saved = document.entries[0]
        let id = saved.id.uuidString
        XCTAssertNotNil(try fixture.control("history-tile-\(id)"))
        XCTAssertEqual(try fixture.text("history-text-\(id)"), "synthetic history dictation",
                       "the tile shows the full stored text")
        XCTAssertEqual(try fixture.text("history-time-\(id)"), saved.recordedAt.formatted(date: .abbreviated, time: .shortened))
        XCTAssertTrue(try fixture.button("history-copy-\(id)").isEnabled)
        XCTAssertEqual(try fixture.text("history-count"), "1 of 1000 entries")
        XCTAssertTrue(try fixture.button("history-clear").isEnabled)
        XCTAssertEqual(try fixture.renderedTileTexts(), ["synthetic history dictation"], "newest-first tile order")
        XCTAssertEqual(fixture.runtime.state.history.fileURL, fixture.historyURL)
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty)
        await fixture.shutdown()
    }

    func testUC002NoPostEventSavesHistoryAndReportsSaved() async throws {
        let fixture = try HistoryIntegrationFixture()
        await fixture.launch()
        defer { fixture.cleanup() }
        fixture.output.configure { $0.canPostEvents = false }
        fixture.provider.enqueue(.success("saved without post events"))
        try await fixture.dictate()
        let output = fixture.output.snapshot()
        XCTAssertEqual(output.insertionAttempts, 1, "the real insertAtCursor ran and observed the missing permission")
        XCTAssertTrue(output.typedTexts.isEmpty, "no PostEvent means the real insertAtCursor never types")
        XCTAssertEqual(output.historyTextsAtInsertion, ["saved without post events"],
                       "the transcript is committed to the store before the insertion attempt")
        XCTAssertEqual(fixture.runtime.state.dictationStatus,
                       "saved to history — grant Accessibility/PostEvent access to insert at the cursor")
        XCTAssertEqual(try fixture.readHistoryDocument().entries.map(\.text), ["saved without post events"])
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty, "no clipboard fallback on the insertion-unavailable path")
        try fixture.showHistory()
        let id = try XCTUnwrap(fixture.runtime.state.history.entries.first).id.uuidString
        XCTAssertEqual(try fixture.text("history-text-\(id)"), "saved without post events")
        XCTAssertTrue(try fixture.button("history-copy-\(id)").isEnabled, "the saved tile is copyable")
        XCTAssertEqual(try fixture.text("history-count"), "1 of 1000 entries")
        XCTAssertFalse(try fixture.text("history-status").contains("copied"))
        await fixture.shutdown()
    }

    func testUC003TypingFailureSavesHistoryWithoutPasteboard() async throws {
        let fixture = try HistoryIntegrationFixture()
        await fixture.launch()
        defer { fixture.cleanup() }
        fixture.output.configure {
            $0.canPostEvents = true
            $0.typingSucceeds = false
        }
        fixture.provider.enqueue(.success("typing failed but saved"))
        try await fixture.dictate()
        let output = fixture.output.snapshot()
        XCTAssertEqual(output.insertionAttempts, 1)
        XCTAssertEqual(output.typedTexts, ["typing failed but saved"], "the real insertAtCursor attempts typing once")
        XCTAssertEqual(output.historyTextsAtType, ["typing failed but saved"])
        XCTAssertEqual(fixture.runtime.state.dictationStatus,
                       "saved to history — couldn't type at the cursor; check the target app accepts text input")
        XCTAssertNotEqual(fixture.runtime.state.dictationStatus,
                          "saved to history — grant Accessibility/PostEvent access to insert at the cursor",
                          "typing failure guidance is distinct from the missing-PostEvent guidance")
        XCTAssertEqual(try fixture.readHistoryDocument().entries.map(\.text), ["typing failed but saved"])
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty, "no stale-clipboard paste or write")
        try fixture.showHistory()
        let id = try XCTUnwrap(fixture.runtime.state.history.entries.first).id.uuidString
        XCTAssertEqual(try fixture.text("history-text-\(id)"), "typing failed but saved")
        await fixture.shutdown()
    }

    func testUC007CopyWritesExactlyOneTileThenClearEmptiesFileAndState() async throws {
        let fixture = try HistoryIntegrationFixture()
        await fixture.launch()
        defer { fixture.cleanup() }
        fixture.provider.enqueue(.success("older tile text"))
        try await fixture.dictate()
        fixture.clock.set(date: Date(timeIntervalSince1970: 200))
        fixture.provider.enqueue(.success("newest tile text"))
        try await fixture.dictate()
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty)

        try fixture.showHistory()
        let entries = fixture.runtime.state.history.entries
        XCTAssertEqual(entries.map(\.text), ["newest tile text", "older tile text"])
        XCTAssertEqual(try fixture.renderedTileTexts(), ["newest tile text", "older tile text"])
        let older = try XCTUnwrap(entries.last)
        try fixture.click("history-copy-\(older.id.uuidString)")
        XCTAssertEqual(fixture.pasteboardWrites, ["older tile text"], "exactly one sink write with that tile's text")
        XCTAssertEqual(try fixture.text("history-status"), HistoryStatusText.copySucceeded)
        XCTAssertEqual(fixture.runtime.state.history.entries, entries, "copy does not mutate history")

        // A dictation after the copy performs zero further pasteboard writes.
        fixture.clock.set(date: Date(timeIntervalSince1970: 300))
        fixture.provider.enqueue(.success("after copy"))
        try await fixture.dictate()
        XCTAssertEqual(fixture.pasteboardWrites.count, 1)
        XCTAssertEqual(try fixture.readHistoryDocument().entries.map(\.text), ["after copy", "newest tile text", "older tile text"])

        // Copy failure is surfaced honestly through the injected sink, still exactly one attempt.
        fixture.copySucceeds = false
        let newest = try XCTUnwrap(fixture.runtime.state.history.entries.first)
        try fixture.click("history-copy-\(newest.id.uuidString)")
        XCTAssertEqual(fixture.pasteboardWrites.count, 2)
        XCTAssertEqual(try fixture.text("history-status"), HistoryStatusText.copyFailed)

        fixture.copySucceeds = true
        try fixture.click("history-clear")
        await fixture.runtime.finishEffects()
        XCTAssertTrue(fixture.runtime.state.history.entries.isEmpty)
        XCTAssertEqual(fixture.runtime.state.history.statusText, HistoryStatusText.cleared)
        let cleared = try fixture.readHistoryDocument()
        XCTAssertEqual(cleared.version, 1)
        XCTAssertTrue(cleared.entries.isEmpty, "Clear writes the empty version-1 document")
        XCTAssertFalse(try fixture.text("history-empty").isEmpty)
        XCTAssertTrue(fixture.renderedTileTexts().isEmpty, "cleared tiles are removed from the rendered page")
        XCTAssertTrue(try fixture.control("history-empty").isHidden == false)
        XCTAssertFalse(try fixture.button("history-clear").isEnabled)
        XCTAssertEqual(try fixture.text("history-count"), "0 of 1000 entries")
        XCTAssertEqual(fixture.pasteboardWrites.count, 2, "Clear performs no pasteboard write")
        await fixture.shutdown()
    }

    func testUC006ClearThenCompletionAppearsAfter() async throws {
        let fixture = try HistoryIntegrationFixture()
        await fixture.launch()
        defer { fixture.cleanup() }
        fixture.clock.set(date: Date(timeIntervalSince1970: 100))
        fixture.provider.enqueue(.success("before clear"))
        try await fixture.dictate()
        XCTAssertEqual(try fixture.readHistoryDocument().entries.map(\.text), ["before clear"])

        fixture.clock.set(date: Date(timeIntervalSince1970: 200))
        try fixture.showHistory()
        try fixture.click("history-clear")
        await fixture.runtime.finishEffects()
        XCTAssertTrue(fixture.runtime.state.history.entries.isEmpty)
        XCTAssertEqual(fixture.runtime.state.history.statusText, HistoryStatusText.cleared)
        XCTAssertTrue(try fixture.readHistoryDocument().entries.isEmpty)
        XCTAssertFalse(try fixture.text("history-empty").isEmpty)
        XCTAssertTrue(try fixture.control("history-empty").isHidden == false)
        XCTAssertFalse(try fixture.button("history-clear").isEnabled)

        // A transcription that completes after Clear is saved and appears as the newest tile.
        fixture.clock.set(date: Date(timeIntervalSince1970: 300))
        fixture.provider.enqueue(.success("appears after clear"))
        try await fixture.dictate()
        XCTAssertEqual(fixture.runtime.state.history.entries.map(\.text), ["appears after clear"])
        XCTAssertEqual(try fixture.readHistoryDocument().entries.map(\.text), ["appears after clear"])
        XCTAssertEqual(try fixture.text("history-count"), "1 of 1000 entries")
        XCTAssertTrue(try fixture.button("history-clear").isEnabled)
        XCTAssertEqual(try fixture.renderedTileTexts(), ["appears after clear"])
        XCTAssertEqual(fixture.runtime.state.dictationStatus, "inserted at the cursor")
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty)
        await fixture.shutdown()
    }

    func testUC008CorruptStoreBannerPreservesBytes() async throws {
        let corrupt = Data("not a valid transcription history document".utf8)
        let fixture = try HistoryIntegrationFixture(corruptHistory: corrupt)
        await fixture.launch()
        defer { fixture.cleanup() }
        XCTAssertEqual(fixture.runtime.state.history.condition, .unreadable)
        XCTAssertEqual(fixture.runtime.state.history.fileURL, fixture.historyURL)
        XCTAssertEqual(try Data(contentsOf: fixture.historyURL), corrupt, "loading never rewrites the unreadable file")
        try fixture.showHistory()
        let banner = try fixture.text("history-unreadable")
        XCTAssertTrue(banner.contains(fixture.historyURL.path), "the banner names the run-owned store path: \(banner)")
        XCTAssertFalse(banner.contains(HistoryIntegrationFixture.productionDefaultPath) &&
                       fixture.historyURL.path != HistoryIntegrationFixture.productionDefaultPath,
                       "a run-owned path is never replaced by the production default")
        XCTAssertFalse(try fixture.button("history-clear").isEnabled, "Clear is disabled for an unreadable store")
        XCTAssertTrue(try fixture.control("history-count").isHidden)

        fixture.provider.enqueue(.success("cannot be saved"))
        try await fixture.dictate()
        XCTAssertEqual(fixture.runtime.state.dictationStatus,
                       "inserted at the cursor, but the history save failed — the history file is unreadable")
        XCTAssertEqual(fixture.output.snapshot().typedTexts, ["cannot be saved"], "insertion is still attempted")
        XCTAssertTrue(fixture.output.snapshot().historyTextsAtInsertion.isEmpty)
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty)
        XCTAssertEqual(try Data(contentsOf: fixture.historyURL), corrupt, "a failed save never overwrites the file")
        XCTAssertEqual(fixture.runtime.state.history.condition, .unreadable)
        await fixture.shutdown()
    }

    func testUC011RelaunchLoadsPersistedHistory() async throws {
        let first = try HistoryIntegrationFixture()
        defer { first.cleanup() }
        await first.launch()
        first.clock.set(date: Date(timeIntervalSince1970: 500))
        first.provider.enqueue(.success("first persisted"))
        try await first.dictate()
        first.clock.set(date: Date(timeIntervalSince1970: 600))
        first.provider.enqueue(.success("second persisted"))
        try await first.dictate()
        let persisted = try first.readHistoryDocument()
        XCTAssertEqual(persisted.entries.map(\.text), ["second persisted", "first persisted"])
        XCTAssertTrue(first.pasteboardWrites.isEmpty)
        await first.shutdown()

        let second = try HistoryIntegrationFixture(directory: first.directory)
        await second.launch()
        XCTAssertEqual(second.runtime.state.selectedMainTab, .setup, "the tab defaults to Setup on every launch")
        XCTAssertEqual(second.runtime.state.history.entries.map(\.text), ["second persisted", "first persisted"],
                       "relaunch loads the persisted content unchanged in order")
        XCTAssertEqual(second.runtime.state.history.entries.map(\.id), persisted.entries.map(\.id),
                       "reload creates no duplicate entries")
        XCTAssertEqual(second.runtime.state.history.entries.map(\.recordedAt), persisted.entries.map(\.recordedAt),
                       "timestamps survive the round trip")
        try second.showHistory()
        XCTAssertEqual(try second.renderedTileTexts(), ["second persisted", "first persisted"])
        XCTAssertEqual(try second.text("history-count"), "2 of 1000 entries")
        XCTAssertTrue(try second.control("history-clear").isHidden == false)
        XCTAssertTrue(try second.button("history-clear").isEnabled)
        XCTAssertTrue(second.pasteboardWrites.isEmpty)
        await second.shutdown()
    }

    func testUC013CombinedInsertionAndStoreFailureClaimsNeither() async throws {
        let corrupt = Data("corrupt history for combined failure".utf8)
        let fixture = try HistoryIntegrationFixture(corruptHistory: corrupt)
        await fixture.launch()
        defer { fixture.cleanup() }
        fixture.output.configure { $0.canPostEvents = false }
        fixture.provider.enqueue(.success("text that is neither inserted nor saved"))
        try await fixture.dictate()
        let status = fixture.runtime.state.dictationStatus
        XCTAssertEqual(status, "couldn't insert (Accessibility/PostEvent access missing) and the history save failed — the history file is unreadable; check the history file and log")
        XCTAssertFalse(try XCTUnwrap(status).contains("saved to history"), "the combined failure never claims a save")
        XCTAssertFalse(try XCTUnwrap(status).contains("copied"), "the combined failure never claims a clipboard fallback")
        XCTAssertTrue(try XCTUnwrap(status).contains("couldn't insert"))
        XCTAssertTrue(try XCTUnwrap(status).contains("history save failed"))
        XCTAssertTrue(fixture.output.snapshot().typedTexts.isEmpty)
        XCTAssertTrue(fixture.output.snapshot().historyTextsAtInsertion.isEmpty)
        XCTAssertTrue(fixture.pasteboardWrites.isEmpty)
        XCTAssertEqual(try Data(contentsOf: fixture.historyURL), corrupt)
        XCTAssertEqual(fixture.runtime.state.history.condition, .unreadable)
        XCTAssertTrue(fixture.runtime.state.history.entries.isEmpty)
        await fixture.shutdown()
    }

    /// T-007: the rendered Input Monitoring row carries R-004's exact actions per observed state,
    /// and the Grant action renders its status message without opening any pane.
    func testInputMonitoringGuidanceRendersEveryTriStateWithoutOpeningAPane() async throws {
        let fixture = try ReviewNativeFixture()
        fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true,
            postEvents: true, preflightListenEventAccess: false, iohidListenAccess: .denied)
        await fixture.launch()

        XCTAssertEqual(fixture.runtime.state.inputMonitoringAccess, .denied)
        let denied = try fixture.text("input-monitoring-detail")
        for fragment in ["Echo appears in the Input Monitoring list with its switch off",
                         "System Settings", "Privacy & Security", "Input Monitoring",
                         "turn Echo on", "Echo.app", "quit and reopen Echo", "polling fallback"] {
            XCTAssertTrue(denied.contains(fragment), "denied row is missing \(fragment)")
        }

        fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true,
            postEvents: true, preflightListenEventAccess: false, iohidListenAccess: .unknown)
        try fixture.click("refresh-status")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.runtime.state.inputMonitoringAccess, .unknown)
        let unknown = try fixture.text("input-monitoring-detail")
        XCTAssertTrue(unknown.contains("required to complete setup"))
        XCTAssertTrue(unknown.contains("Applications"))
        XCTAssertTrue(unknown.contains("quit and reopen Echo"))
        XCTAssertFalse(unknown.contains("Echo appears in the Input Monitoring list"),
                       "the unknown state never claims Echo is already listed")

        fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true,
            postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
        try fixture.click("refresh-status")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.runtime.state.inputMonitoringAccess, .granted)
        XCTAssertTrue(try fixture.text("input-monitoring-detail").localizedCaseInsensitiveContains("granted"))
        XCTAssertTrue(try fixture.button("request-input-monitoring").isHidden, "Grant is hidden once granted")

        fixture.storage.permissions = MainPagePermissions(microphone: .granted, accessibility: true,
            postEvents: true, preflightListenEventAccess: false, iohidListenAccess: .unknown)
        try fixture.click("refresh-status")
        await fixture.runtime.finishEffects()
        fixture.storage.actions.removeAll()
        try fixture.click("request-input-monitoring")
        await fixture.runtime.finishEffects()
        XCTAssertEqual(fixture.storage.actions, ["inputMonitoring"])
        XCTAssertFalse(fixture.storage.actions.contains("privacy"), "the Grant action never opens a pane")
        XCTAssertEqual(fixture.runtime.state.runtimeOverride,
                       PermissionGuidance.inputMonitoringStep(access: .unknown).statusMessage,
                       "the returned step message is rendered in the status line")
        await fixture.finish()
    }
}

/// Injected capture-source seam: tests push synthetic inputs instead of installing a local key monitor.
@MainActor
private final class CaptureSourceFixture: ShortcutCaptureSource {
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var onEvent: ((ShortcutCaptureInput) -> Void)?

    func start(onEvent: @escaping (ShortcutCaptureInput) -> Void) -> Bool {
        startCount += 1
        self.onEvent = onEvent
        return true
    }

    func stop() {
        stopCount += 1
        onEvent = nil
    }

    func flagsChanged(_ keyCode: Int, active: [DictationShortcutModifier]) {
        onEvent?(ShortcutCaptureInput(kind: .flagsChanged, keyCode: keyCode, activeModifiers: active,
                                      charactersIgnoringModifiers: nil))
    }

    func keyDown(_ keyCode: Int, active: [DictationShortcutModifier], characters: String?) {
        onEvent?(ShortcutCaptureInput(kind: .keyDown, keyCode: keyCode, activeModifiers: active,
                                      charactersIgnoringModifiers: characters))
    }
}

// Reuse the audited config, clock, meter and monitor primitives, not their final transcribe result.
@MainActor
private final class ReviewNativeFixture {
    nonisolated static let instant = Date(timeIntervalSince1970: 314159)
    let storage: MainPageFixture
    let http = ReviewHTTP()
    let login: ReviewLoginIO
    let capture = CaptureSourceFixture()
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
        let storage = storage, http = http, login = login, capture = capture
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
                if request == .inputMonitoring {
                    return PermissionGuidance.inputMonitoringStep(access: storage.permissions.inputMonitoring).statusMessage
                }
                return PermissionGuidance.statusMessage(for: PermissionGuidance.paneToOpen(accessibilityTrusted: storage.permissions.accessibility, postEventAccess: storage.permissions.postEvents, listenEventAccess: storage.permissions.listenEvents))
            },
            makeMonitor: { shortcut, suppressInitialBegin, down, up in
                let monitor = MainPageMonitorFixture(shortcut: shortcut, suppressInitialBegin: suppressInitialBegin,
                                                     down: down, up: up)
                storage.monitors.append(monitor)
                return monitor
            },
            saveDictationShortcut: { shortcut in
                AppConfig.save(dictationShortcut: shortcut, to: storage.configURL)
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
        let windowController = EchoWindowController()
        windowController.makeCaptureSource = { capture }
        windowController.heldModifierState = { ([], []) }
        return EchoAppDelegate(runtime: MainPageRuntime(dependencies: dependencies), windowController: windowController,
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

// MARK: - T-007 reviewer-owned integration fixture

private struct HistoryDocumentFixture: Decodable {
    let version: Int
    let entries: [TranscriptionHistoryEntry]
}

private final class HistoryProviderSpy: @unchecked Sendable {
    private let lock = NSLock()
    private var queue: [Result<String, TranscriptionError>] = []

    func enqueue(_ result: Result<String, TranscriptionError>) {
        lock.lock()
        queue.append(result)
        lock.unlock()
    }

    func next() -> Result<String, TranscriptionError> {
        lock.lock()
        defer { lock.unlock() }
        guard !queue.isEmpty else { return .failure(.transportUnavailable) }
        return queue.removeFirst()
    }
}

private final class HistoryTestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var monotonicValue: TimeInterval = 10
    private var dateValue = Date(timeIntervalSince1970: 100)

    var monotonic: TimeInterval {
        lock.lock()
        defer { lock.unlock() }
        return monotonicValue
    }

    var now: Date {
        lock.lock()
        defer { lock.unlock() }
        return dateValue
    }

    func set(monotonic value: TimeInterval) {
        lock.lock()
        monotonicValue = value
        lock.unlock()
    }

    func set(date value: Date) {
        lock.lock()
        dateValue = value
        lock.unlock()
    }
}

/// Real `TextPaster.insertAtCursor` dependency injector. It records what the shared history file
/// contained at the moment insertion was attempted/typed, so "append committed before status"
/// is proven without inspecting private controller state.
private final class HistoryOutputSpy: @unchecked Sendable {
    struct State {
        var canPostEvents = true
        var typingSucceeds = true
        var typedTexts: [String] = []
        var insertionAttempts = 0
        var historyTextsAtInsertion: [String] = []
        var historyTextsAtType: [String] = []
        var historyFileURL: URL?
    }

    private let lock = NSLock()
    private var state = State()

    func configure(_ change: (inout State) -> Void) {
        lock.lock()
        change(&state)
        lock.unlock()
    }

    func snapshot() -> State {
        lock.lock()
        defer { lock.unlock() }
        return state
    }

    func dependencies() -> TextPaster.Dependencies {
        TextPaster.Dependencies(
            canPostEvents: { self.snapshot().canPostEvents },
            type: { text in
                var succeeded = true
                self.configure { state in
                    state.typedTexts.append(text)
                    state.historyTextsAtType = Self.historyTexts(at: state.historyFileURL)
                    succeeded = state.typingSucceeds
                }
                return succeeded
            },
            context: {
                self.configure { state in
                    state.insertionAttempts += 1
                    state.historyTextsAtInsertion = Self.historyTexts(at: state.historyFileURL)
                }
                return "fixture frontmost=com.example.target"
            }
        )
    }

    private static func historyTexts(at url: URL?) -> [String] {
        guard let url,
              let data = try? Data(contentsOf: url),
              let document = try? JSONDecoder().decode(HistoryDocumentFixture.self, from: data) else { return [] }
        return document.entries.map(\.text)
    }
}

@MainActor
private final class HistoryIntegrationFixture {
    static var productionDefaultPath: String { TranscriptionHistoryStore.defaultFileURL.path }

    let directory: URL
    let configURL: URL
    let historyURL: URL
    let historyStore: TranscriptionHistoryStore
    let output = HistoryOutputSpy()
    let clock = HistoryTestClock()
    let provider = HistoryProviderSpy()
    let login = MainPageLoginFixture()
    let windowController: EchoWindowController
    var permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: true, preflightListenEventAccess: true, iohidListenAccess: .granted)
    var pasteboardWrites: [String] = []
    var copySucceeds = true
    var monitors: [MainPageMonitorFixture] = []
    var shown = 0
    var registrations = 0
    private(set) var runtime: MainPageRuntime!
    private(set) var delegate: EchoAppDelegate!

    init(directory: URL? = nil, corruptHistory: Data? = nil) throws {
        let ownedDirectory = try directory ?? TestPaths.makeDirectory()
        self.directory = ownedDirectory
        configURL = ownedDirectory.appendingPathComponent("config.json")
        historyURL = TranscriptionHistoryStore.url(alongside: configURL)
        historyStore = TranscriptionHistoryStore(fileURL: historyURL)
        _ = NSApplication.shared
        windowController = EchoWindowController()
        XCTAssertTrue(AppConfig.write(
            PersistedConfig(provider: TranscriptionProvider.openai.rawValue, apiKey: "fixture-key", model: "fixture-model"),
            to: configURL))
        if let corruptHistory {
            try corruptHistory.write(to: historyURL)
        }
        output.configure { $0.historyFileURL = self.historyURL }
    }

    func launch() async {
        let application = EchoApplicationIO(
            showMainWindow: { [weak self] _ in self?.shown += 1 },
            registerServices: { [weak self] _ in self?.registrations += 1 },
            replyToTermination: { _ in })
        runtime = makeRuntime()
        delegate = EchoAppDelegate(runtime: runtime, windowController: windowController,
            recordingHUD: RecordingHudController(show: { _ in }, hide: { _ in }), application: application)
        delegate.applicationDidFinishLaunching(Notification(
            name: NSApplication.didFinishLaunchingNotification, object: NSApplication.shared))
        await delegate.launchTask?.value
        await runtime.finishEffects()
        XCTAssertEqual(shown, 1, "the retained window is presented once")
    }

    func makeRuntime() -> MainPageRuntime {
        let store = historyStore
        let output = output
        let clock = clock
        let provider = provider
        let directory = directory
        return MainPageRuntime(dependencies: MainPageDependencies(
            prepareConfiguration: { [self] in SetupDraft(config: AppConfig.loadForDisplay(from: configURL) ?? AppConfig()) },
            readSaved: { [self] in AppConfig.loadForDisplay(from: configURL) },
            saveDraft: { [self] draft in AppConfig.save(draft: draft, to: configURL) },
            saveProvider: { [self] provider in
                guard AppConfig.save(provider: provider, to: configURL),
                      let saved = AppConfig.loadForDisplay(from: configURL) else { return .failure(.writeFailed) }
                return .success(saved)
            },
            authContext: { nil },
            validateConnection: { _ in .failure(.invalidConfiguration) },
            loadConnectionReceipt: { _ in nil },
            saveConnectionReceipt: { _, _ in },
            permissions: { [self] in permissions },
            requestPermission: { _ in nil },
            makeMonitor: { [self] shortcut, suppressInitialBegin, down, up in
                let monitor = MainPageMonitorFixture(shortcut: shortcut, suppressInitialBegin: suppressInitialBegin,
                                                     down: down, up: up)
                monitors.append(monitor)
                return monitor
            },
            saveDictationShortcut: { [self] shortcut in
                AppConfig.save(dictationShortcut: shortcut, to: configURL)
            },
            makeController: { config, generation, update in
                let dependencies = DictationDependencies(
                    startRecording: { true },
                    stopRecording: {
                        let url = directory.appendingPathComponent("synthetic-audio-\(UUID().uuidString).m4a")
                        FileManager.default.createFile(atPath: url.path, contents: Data("synthetic-history-audio".utf8))
                        return url
                    },
                    transcribe: { _ in provider.next() },
                    outputText: { text in TextPaster.insertAtCursor(text, dependencies: output.dependencies()) },
                    recordTranscript: DictationDependencies.recordSeam(historyStore: store),
                    now: { clock.now },
                    byteCount: { url in
                        guard let url else { return 0 }
                        return (try? Data(contentsOf: url))?.count ?? 0
                    },
                    removeFile: { url in
                        precondition(url.resolvingSymlinksInPath().deletingLastPathComponent() == directory.resolvingSymlinksInPath())
                        try? FileManager.default.removeItem(at: url)
                    },
                    averagePower: { nil },
                    meterTicks: { AsyncStream { $0.finish() } },
                    monotonicTime: { clock.monotonic }
                )
                return DictationController(dependencies: dependencies,
                    providerLabel: config.provider.displayName, controllerGeneration: generation,
                    engineLabel: config.engineLabel, onUpdate: update, onStatus: { _ in })
            },
            loadLoginPreference: { .success(Optional<Bool>.none) },
            persistLoginPreference: { _ in .success(()) },
            login: login,
            diagnostics: { "fixture diagnostics" },
            outputTest: { _ in OutputTestReport(diagnosticsText: "fixture output", method: "fixture") },
            waitForOutputTest: { _ in },
            openPrivacySettings: {},
            now: { clock.now },
            historyStore: store,
            copyTextToPasteboard: { [weak self] text in
                guard let self else { return false }
                pasteboardWrites.append(text)
                return copySucceeds
            }
        ))
    }

    func dictate() async throws {
        let monitor = try XCTUnwrap(monitors.last, "a monitor must exist before dictating")
        let previous = runtime.state.dictation.latest?.sequence ?? 0
        clock.set(monotonic: 10)
        monitor.down()
        await waitForState(runtime) { $0.dictation.recording != nil }
        clock.set(monotonic: 11)
        monitor.up()
        await runtime.finishKeyEvents()
        await waitForState(runtime) { state in
            (state.dictation.latest?.sequence ?? 0) > previous && state.dictation.latest?.phase == .idle
        }
    }

    func showHistory() throws {
        let selector: NSSegmentedControl = try control("main-tab-selector")
        XCTAssertEqual(selector.segmentCount, 2)
        selector.selectedSegment = 1
        XCTAssertTrue(selector.sendAction(selector.action, to: selector.target))
        XCTAssertEqual(runtime.state.selectedMainTab, .history)
    }

    func showSetup() throws {
        let selector: NSSegmentedControl = try control("main-tab-selector")
        selector.selectedSegment = 0
        XCTAssertTrue(selector.sendAction(selector.action, to: selector.target))
        XCTAssertEqual(runtime.state.selectedMainTab, .setup)
    }

    func readHistoryDocument() throws -> HistoryDocumentFixture {
        try JSONDecoder().decode(HistoryDocumentFixture.self, from: Data(contentsOf: historyURL))
    }

    func renderedTileTexts() -> [String] {
        views(windowController.window?.contentView).compactMap { view in
            guard let id = view.identifier?.rawValue, id.hasPrefix("history-text-"),
                  let field = view as? NSTextField else { return nil }
            return field.stringValue
        }
    }

    func views(_ view: NSView?) -> [NSView] {
        guard let view else { return [] }
        return [view] + view.subviews.flatMap { views($0) }
    }

    func control<T: NSView>(_ id: String) throws -> T {
        try XCTUnwrap(views(windowController.window?.contentView).first { $0.identifier?.rawValue == id } as? T, id)
    }

    func button(_ id: String) throws -> NSButton {
        try control(id)
    }

    func text(_ id: String) throws -> String {
        let field: NSTextField = try control(id)
        return field.stringValue
    }

    func click(_ id: String) throws {
        let button = try button(id)
        XCTAssertTrue(button.isEnabled, id)
        button.performClick(nil)
    }

    func shutdown() async {
        await runtime.shutdown()
        await runtime.finishEffects()
        let remaining = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        XCTAssertFalse(remaining.contains { $0.pathExtension == "m4a" }, "owned audio is cleaned up")
    }

    func cleanup() {
        XCTAssertTrue(directory.standardizedFileURL.pathComponents.starts(with: TestPaths.root.standardizedFileURL.pathComponents))
        XCTAssertNoThrow(try FileManager.default.removeItem(at: directory))
    }
}

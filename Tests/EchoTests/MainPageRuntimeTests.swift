import AppKit
import Foundation
import XCTest

@testable import Echo

@MainActor
final class MainPageRuntimeTests: OfflineTestCase {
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
        fixture.permissions = .init(microphone: .denied, accessibility: true, postEvents: true, listenEvents: true)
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
                                              postEvents: true, listenEvents: true)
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
                                             postEvents: false, listenEvents: true),
            result: .notInserted(.postEventAccessMissing))
        XCTAssertEqual(blocked.method, "insertion_unavailable:post_event_access_missing")
        XCTAssertTrue(blocked.diagnosticsText.contains("verify the token appeared"))
        XCTAssertTrue(blocked.diagnosticsText.contains("Accessibility/PostEvent"))
        for report in [inserted, blocked] {
            XCTAssertFalse(report.diagnosticsText.localizedCaseInsensitiveContains("clipboard"))
            XCTAssertFalse(report.diagnosticsText.localizedCaseInsensitiveContains("pasteboard"))
        }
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
    let probe = MainPageProbeFixture()
    let audio = FeedbackRuntime()
    let login = MainPageLoginFixture()
    var permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true)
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
            permissions: { [self] in permissions },
            requestPermission: { [self] request in
                switch request {
                case .microphone: actions.append("microphone")
                case .accessibility: actions.append("accessibility")
                case .inputMonitoring: actions.append("inputMonitoring")
                }
                return "fixture permission guidance"
            },
            makeMonitor: { [self] down, up in
                let monitor = MainPageMonitorFixture(down: down, up: up)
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
            copyTextToPasteboard: { [self] text in pasteboardWrites.append(text); return true }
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
    let backendDescription = "fixture-poll"
    var startCount = 0
    var stopCount = 0
    init(down: @escaping @MainActor () -> Void, up: @escaping @MainActor () -> Void) { self.down = down; self.up = up }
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

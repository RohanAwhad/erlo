import Foundation
import os

private final class ReviewHTTP: URLProtocol {
    static let requests = OSAllocatedUnfairLock(initialState: [URLRequest]())
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let capturedRequest = request
        Self.requests.withLock { $0.append(capturedRequest) }
        let url = request.url!
        let json: String
        switch (url.host, url.path) {
        case ("custom.invalid", "/proxy/v2/models/gpt-4o-mini-transcribe"):
            json = #"{"id":"gpt-4o-mini-transcribe"}"#
        case ("oauth2.googleapis.com", "/token"):
            json = #"{"access_token":"review-fixture-token","expires_in":3600}"#
        case ("aiplatform.googleapis.com", "/v1/projects/review-project/locations/global/publishers/google/models/gemini-3.5-flash:countTokens"):
            json = #"{"totalTokens":5}"#
        default:
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL)); return
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@MainActor
private final class LoginFixture {
    let bundle = URL(fileURLWithPath: "/review-fixture/Echo.app")
    var native: LoginServiceStatus = .notRegistered
    var operations: [String] = []
    func adapter(plist: URL) -> LoginItemAdapter {
        LoginItemAdapter(legacyPlistURL: plist, dependencies: LoginAdapterDependencies(
            currentBundleURL: bundle, userID: 987,
            bundleInfo: { url in
                guard url == self.bundle else { return nil }
                return LoginBundleInfo(bundleURL: url, identifier: "com.echo.app", packageType: "APPL", executableName: "Echo", executableURL: url.appendingPathComponent("Contents/MacOS/Echo"), isExecutable: true)
            },
            readLegacyPlist: { _ in .success(nil) },
            mainAppStatus: { self.native }, legacyStatus: { _ in .notRegistered },
            registerMainApp: { self.operations.append("register"); self.native = .enabled; return .success(()) },
            unregisterMainApp: { self.operations.append("unregister"); self.native = .notRegistered; return .success(()) },
            runCommand: { _ in preconditionFailure("Unexpected login process boundary") }
        ))
    }
}

@main
struct ComponentProbes {
    @MainActor static func main() async {
        let evidence = URL(fileURLWithPath: "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m1-review-r1")
        let fixture = evidence.appendingPathComponent("fixtures-\(UUID().uuidString)", isDirectory: true)
        try! FileManager.default.createDirectory(at: fixture, withIntermediateDirectories: true)
        EchoLogger.setDestination(evidence.appendingPathComponent("component-diagnostics.log"))
        var failures = 0
        func check(_ okay: Bool, _ id: String) {
            print("\(okay ? "PASS" : "FAIL") \(id)")
            if !okay { failures += 1 }
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReviewHTTP.self]
        let session = URLSession(configuration: configuration)
        let http = ProviderConnection.liveHTTP(session: session)
        let configURL = fixture.appendingPathComponent("config.json")
        let seeded = PersistedConfig(provider: "openai", apiKey: "synthetic-review-key", endpoint: "https://custom.invalid/proxy/v2/audio/transcriptions", geminiProject: "review-project", launchAtLogin: nil)
        check(AppConfig.write(seeded, to: configURL), "UC-001 isolated config persists")
        var state = AppState()
        let openai = AppConfig.loadForDisplay(from: configURL)!
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(openai, authContext: nil))
        _ = AppReducer.reduce(state: &state, event: .connectionTestRequested(UUID()))
        guard case let .testing(identity) = state.setup.connection, let saved = state.setup.saved else { preconditionFailure("No active request seam") }
        let result = await ProviderConnection.validate(ConnectionRequest(identity: identity, config: saved), http: http, token: { preconditionFailure("OpenAI requested ADC") })
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(identity, result))
        check(state.setup.isConnected, "UC-002 reducer + custom OpenAI production callback/builder/parser receipt")
        var draft = state.setup.draft
        draft.apiKey = "changed"
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(draft))
        draft.apiKey = saved.apiKey
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(draft))
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(identity, result))
        check(!state.setup.isConnected && state.setup.canTest, "UC-003 edit/revert invalidates receipt and allows explicit retry")

        let adc = fixture.appendingPathComponent("adc.json")
        let adcData = #"{"client_id":"review-cid","client_secret":"review-secret","refresh_token":"review-refresh","type":"authorized_user"}"#
        try! Data(adcData.utf8).write(to: adc, options: .atomic)
        let auth = VertexTokenProvider(adcURL: adc, session: session)
        let context = await auth.credentialContext()
        let gemini = AppConfig(provider: .gemini, geminiProject: "review-project")
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(gemini, authContext: context))
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(SetupDraft(config: gemini)))
        _ = AppReducer.reduce(state: &state, event: .connectionTestRequested(UUID()))
        guard case let .testing(vertexIdentity) = state.setup.connection else { preconditionFailure("No Vertex request") }
        let vertexResult = await ProviderConnection.validate(ConnectionRequest(identity: vertexIdentity, config: gemini), http: http, token: { await auth.connectionToken() })
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(vertexIdentity, vertexResult))
        check(state.setup.isConnected, "UC-002 temporary ADC -> actual OAuth refresh -> countTokens -> reducer receipt")
        try! Data(adcData.replacingOccurrences(of: "review-refresh", with: "changed-refresh").utf8).write(to: adc, options: .atomic)
        let changedContext = await auth.credentialContext()
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(gemini, authContext: changedContext))
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(vertexIdentity, vertexResult))
        check(changedContext != context && !state.setup.isConnected, "UC-003 changed ADC rejects retired receipt")
        let freshToken = await auth.connectionToken()
        check((try? freshToken.get()) != nil, "UC-003 changed ADC performs fresh in-process refresh")
        let requests = ReviewHTTP.requests.withLock { $0 }
        check(requests.count == 4 && requests.filter { $0.url?.path == "/token" }.count == 2, "UC-002/003 exactly four fixture HTTP requests; no fallback or generation")
        for request in requests {
            print("HTTP ledger \(request.httpMethod ?? "?") \(request.url!.absoluteString) timeout=\(request.timeoutInterval) [URLProtocol fixture; auth/body omitted]")
        }

        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(try! AppConfig.loadLoginPreference(from: configURL).get()))
        let loginFixture = LoginFixture()
        let login = loginFixture.adapter(plist: fixture.appendingPathComponent("com.echo.app.plist"))
        let actions = policy.setupReadinessChanged(isComplete: true)
        guard case let .persistPreference(on) = actions.first else { preconditionFailure("No default login effect") }
        try! AppConfig.save(launchAtLogin: on.enabled, to: configURL).get()
        check(policy.completePersistence(on, result: .success(())) == [.reconcile(on)], "UC-006 desired On persisted before actual adapter")
        _ = policy.completeOperation(on, result: await login.setEnabled(on.enabled))
        check(policy.observed?.status == .enabled && loginFixture.operations == ["register"], "UC-006 actual adapter registers once through fake native service")
        check(policy.setupReadinessChanged(isComplete: true).isEmpty, "UC-006 repeated readiness has no registration")
        guard case let .persistPreference(off) = policy.requestEnabled(false).first else { preconditionFailure("No Off effect") }
        try! AppConfig.save(launchAtLogin: off.enabled, to: configURL).get()
        _ = policy.completePersistence(off, result: .success(()))
        _ = policy.completeOperation(off, result: await login.setEnabled(off.enabled))
        check(policy.persistedDesired == false && policy.observed?.status == .disabled && loginFixture.operations == ["register", "unregister"], "UC-007 explicit Off preserved, observed separately via real adapter")
        check(AppConfig.loadForDisplay(from: configURL) == openai, "UC-006/007 login saves preserve provider configuration")

        // Capture actual actor updates, then deliver in a possible asynchronous callback order.
        let clock = OSAllocatedUnfairLock(initialState: 0.0)
        let emitted = OSAllocatedUnfairLock(initialState: [DictationUpdate]())
        let ledger = OSAllocatedUnfairLock(initialState: [String]())
        let generation = UUID()
        let controller = DictationController(dependencies: DictationDependencies(
            startRecording: { ledger.withLock { $0.append("start") }; return true },
            stopRecording: { ledger.withLock { $0.append("stop") }; return fixture.appendingPathComponent("synthetic.m4a") },
            transcribe: { _ in ledger.withLock { $0.append("transcribe") }; return .success(" fixture transcript ") },
            outputText: { text in ledger.withLock { $0.append("output:" + text) }; return .init(method: .clipboardOnly, copiedToClipboard: true) },
            now: { Date(timeIntervalSince1970: clock.withLock { $0 }) },
            byteCount: { _ in 12 }, removeFile: { _ in ledger.withLock { $0.append("remove") } },
            averagePower: { preconditionFailure("No tick was emitted") },
            meterTicks: { AsyncStream { $0.finish() } },
            monotonicTime: { clock.withLock { $0 } }
        ), controllerGeneration: generation, engineLabel: "Pinned review engine", onUpdate: { value in emitted.withLock { $0.append(value) } }, onStatus: { _ in })
        await controller.handleKeyDown()
        clock.withLock { $0 = 1 }
        await controller.handleKeyUp()
        clock.withLock { $0 = 2 }
        await controller.handleKeyDown()
        clock.withLock { $0 = 3 }
        await controller.handleKeyUp()
        await controller.shutdown()
        let updates = emitted.withLock { $0 }
        check(updates.map(\.phase) == [.recording, .transcribing, .idle, .recording, .transcribing, .idle], "UC-004/008 actual actor emits two ordered sessions, pinned engine and retired sampler")
        check(ledger.withLock { $0 } == ["start","stop","transcribe","remove","output:fixture transcript","start","stop","transcribe","remove","output:fixture transcript"], "UC-004/008 output and cleanup order")
        var ordered = DictationProjection(); ordered.replaceController(generation)
        for value in updates { ordered.accept(value) }
        check(ordered.latest == updates.last, "UC-004/008 ordered actor-to-projection baseline")
        var reordered = DictationProjection(); reordered.replaceController(generation)
        for index in [0,1,3,4,5,2] {
            reordered.accept(updates[index])
            print("PROJECTION delivery=\(updates[index].sequence) phase=\(updates[index].phase) accepted=\(reordered.latest?.sequence ?? 0)")
        }
        check(reordered.latest == updates.last, "REPRO-R1 newer-session updates survive delayed previous idle; latest global sequence wins")

        let invalidURL = fixture.appendingPathComponent("invalid-endpoint.json")
        check(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "synthetic-review-key", endpoint: "https://["), to: invalidURL), "REPRO-R2 malformed custom endpoint fixture written")
        let malformedConfig = AppConfig.loadForDisplay(from: invalidURL)!
        let built = ProviderConnection.buildRequest(config: malformedConfig)
        print("CUSTOM-ENDPOINT parsed-effective=\(malformedConfig.endpoint.absoluteString) probe=\((try? built.get())?.url?.absoluteString ?? "unavailable") [no request sent]")
        check(built == .failure(.unsupportedEndpoint), "REPRO-R2 malformed saved custom endpoint must not default to api.openai.com probe")

        session.invalidateAndCancel()
        precondition(fixture.deletingLastPathComponent() == evidence && fixture.lastPathComponent.hasPrefix("fixtures-"))
        try! FileManager.default.removeItem(at: fixture)
        check(!FileManager.default.fileExists(atPath: fixture.path), "CLEANUP owned fixtures removed, fake session invalidated; zero server processes")
        print("RESULT failures=\(failures); external requests=0; real recorder/output/login/TCC=0")
        exit(failures == 0 ? 0 : 1)
    }
}

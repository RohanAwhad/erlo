import Foundation
import os

// Reviewer-owned HTTP boundary. Every URL is intercepted; unknown routes fail, never forward.
private final class FixtureHTTP: URLProtocol {
    static let requests = OSAllocatedUnfairLock(initialState: [URLRequest]())
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let captured = request
        Self.requests.withLock { $0.append(captured) }
        let url = request.url!
        let json: String
        if url.host == "oauth2.googleapis.com" && url.path == "/token" {
            json = #"{"access_token":"fixture-token","expires_in":3600}"#
        } else if ["custom.invalid", "api.openai.com"].contains(url.host ?? ""), url.path.contains("/models/") {
            json = #"{"id":"gpt-4o-mini-transcribe"}"#
        } else if url.host == "custom.invalid", url.path.hasSuffix("/audio/transcriptions") {
            json = #"{"text":" fixture transcript "}"#
        } else if url.host == "aiplatform.googleapis.com", url.path.hasSuffix(":countTokens") {
            json = #"{"totalTokens":5}"#
        } else if url.host == "aiplatform.googleapis.com", url.path.hasSuffix(":generateContent") {
            json = #"{"candidates":[{"content":{"parts":[{"text":" fixture Gemini transcript "}]}}]}"#
        } else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL)); return
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8)); client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

private final class ActorFixture: @unchecked Sendable {
    struct State {
        var time = 0.0
        var updates: [DictationUpdate] = []
        var operations: [String] = []
        var ticks: [AsyncStream<Void>.Continuation] = []
        var reads = 0
        var terminations = 0
    }
    let value = OSAllocatedUnfairLock(initialState: State())
    let audio: URL
    init(audio: URL) { self.audio = audio }
    func dependencies(transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>) -> DictationDependencies {
        DictationDependencies(startRecording: { self.value.withLock { $0.operations.append("start") }; return true },
            stopRecording: { self.value.withLock { $0.operations.append("stop") }; return self.audio },
            transcribe: { url in self.value.withLock { $0.operations.append("transcribe") }; return await transcribe(url) },
            outputText: { text in
                // Actual production output branch logic, fake OS boundaries only.
                TextPaster.pasteAtCursor(text, dependencies: .init(canPostEvents: { false }, copy: { text in
                    self.value.withLock { $0.operations.append("copy:" + text) }; return true
                }, type: { _ in preconditionFailure("No keyboard output authorized") }, commandV: { preconditionFailure("No paste authorized") }, context: { "fixture" }))
            }, now: { Date(timeIntervalSince1970: self.value.withLock { $0.time }) }, byteCount: { _ in 12 },
            removeFile: { _ in self.value.withLock { $0.operations.append("remove") } },
            averagePower: { self.value.withLock { $0.reads += 1 }; return -30 },
            meterTicks: {
                let (stream, continuation) = AsyncStream<Void>.makeStream()
                continuation.onTermination = { _ in self.value.withLock { $0.terminations += 1 } }
                self.value.withLock { $0.ticks.append(continuation) }; return stream
            }, monotonicTime: { self.value.withLock { $0.time } })
    }
    func controller(transcribe: @escaping @Sendable (URL) async -> Result<String, TranscriptionError>, generation: UUID) -> DictationController {
        DictationController(dependencies: dependencies(transcribe: transcribe), controllerGeneration: generation,
            engineLabel: "Pinned engine", onUpdate: { update in self.value.withLock { $0.updates.append(update) } }, onStatus: { _ in })
    }
    func wait(_ predicate: @Sendable (State) -> Bool) async {
        for _ in 0..<100_000 { if value.withLock({ predicate($0) }) { return }; await Task.yield() }
        preconditionFailure("Deterministic fixture did not reach expected state")
    }
}

private actor Suspension {
    var continuation: CheckedContinuation<Result<String, TranscriptionError>, Never>?
    func run() async -> Result<String, TranscriptionError> { await withCheckedContinuation { continuation = $0 } }
    func isEntered() -> Bool { continuation != nil }
    func finish() { continuation!.resume(returning: .success("must never escape")); continuation = nil }
}

@MainActor private final class LoginFixture {
    let bundle = URL(fileURLWithPath: "/r2-fixture/Echo.app")
    var status: LoginServiceStatus = .notRegistered
    var calls: [String] = []
    var plist: Data?
    var disabled = false
    func adapter(plistURL: URL) -> LoginItemAdapter {
        LoginItemAdapter(legacyPlistURL: plistURL, dependencies: .init(currentBundleURL: bundle, userID: 987,
            bundleInfo: { url in guard url == self.bundle else { return nil }; return .init(bundleURL: url, identifier: "com.echo.app", packageType: "APPL", executableName: "Echo", executableURL: url.appendingPathComponent("Contents/MacOS/Echo"), isExecutable: true) },
            readLegacyPlist: { _ in .success(self.plist) }, mainAppStatus: { self.status },
            legacyStatus: { _ in self.plist == nil ? .notRegistered : .enabled },
            registerMainApp: { self.calls.append("register"); self.status = .enabled; return .success(()) },
            unregisterMainApp: { self.calls.append("unregister"); self.status = .notRegistered; return .success(()) },
            runCommand: { command in
                self.calls.append(command.arguments.joined(separator: " "))
                switch command.arguments.first {
                case "print-disabled": return .success(.init(exitCode: 0, standardOutput: "disabled services = {\n\"com.echo.app\" => \(self.disabled)\n}", standardError: ""))
                case "load": self.disabled = false
                case "unload": self.disabled = true
                default: preconditionFailure("Unexpected process boundary")
                }
                return .success(.init(exitCode: 0, standardOutput: "", standardError: ""))
            }))
    }
}

@main struct ReviewR2 {
    @MainActor static func main() async {
        let out = URL(fileURLWithPath: "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m1-review-r2")
        let fixture = out.appendingPathComponent("fixtures/component-" + UUID().uuidString, isDirectory: true)
        try! FileManager.default.createDirectory(at: fixture, withIntermediateDirectories: true)
        EchoLogger.setDestination(out.appendingPathComponent("component-diagnostics-attempt3.log"))
        var checks = 0; var failures = 0
        func check(_ okay: Bool, _ label: String) { checks += 1; if !okay { failures += 1 }; print("\(okay ? "PASS" : "FAIL") \(label)") }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FixtureHTTP.self]
        let session = URLSession(configuration: configuration)
        let http = ProviderConnection.liveHTTP(session: session)
        let noToken: ProbeToken = { preconditionFailure("OpenAI must not read ADC") }
        let store = AppStore()
        func begin() -> ConnectionRequest {
            store.send(.connectionTestRequested(UUID()))
            guard case let .testing(id) = store.state.setup.connection else { preconditionFailure("No pending connection") }
            return ConnectionRequest(identity: id, config: store.state.setup.saved!)
        }
        let configURL = fixture.appendingPathComponent("config.json")
        let custom = "https://custom.invalid:8443/proxy/v2/audio/transcriptions"
        var persisted = PersistedConfig(provider: "openai", apiKey: "fixture-key", endpoint: custom, geminiProject: "r2-project")
        check(AppConfig.write(persisted, to: configURL), "UC-001 actual persisted fixture write")
        let openai = AppConfig.loadForDisplay(from: configURL)!
        store.send(.savedSettingsObserved(openai, authContext: nil))
        let first = begin()
        let firstResult = await ProviderConnection.validate(first, http: http, token: noToken)
        store.send(.connectionTestCompleted(first.identity, firstResult))
        check(store.state.setup.isConnected && FixtureHTTP.requests.withLock { $0.last?.url?.host } == "custom.invalid", "UC-002 actual AppStore -> custom-base metadata transport -> parser -> Connected")
        var draft = store.state.setup.draft; draft.apiKey = "edited"
        store.send(.setupDraftEdited(draft)); draft.apiKey = openai.apiKey; store.send(.setupDraftEdited(draft))
        store.send(.connectionTestCompleted(first.identity, firstResult))
        check(!store.state.setup.isConnected && store.state.setup.canTest, "UC-003 edit/revert rejects original receipt")
        let retry = begin(); let retryResult = await ProviderConnection.validate(retry, http: http, token: noToken)
        store.send(.connectionTestCompleted(first.identity, .failure(.timeout)))
        store.send(.connectionTestCompleted(retry.identity, retryResult))
        check(store.state.setup.isConnected, "UC-003 latest request identity wins over retired timeout")

        // C002: go through actual JSON loading, equality/revisions, validation and save behavior.
        persisted.endpoint = "https://["; check(AppConfig.write(persisted, to: configURL), "C002 malformed persisted fixture")
        let malformed = AppConfig.loadForDisplay(from: configURL)!
        store.send(.savedSettingsObserved(malformed, authContext: nil))
        store.send(.connectionTestCompleted(retry.identity, retryResult))
        let beforeInvalid = FixtureHTTP.requests.withLock { $0.count }
        let invalidRequest = ConnectionRequest(identity: retry.identity, config: malformed)
        let invalid = await ProviderConnection.validate(invalidRequest, http: http, token: noToken)
        check(invalid == .failure(.unsupportedEndpoint) && FixtureHTTP.requests.withLock { $0.count } == beforeInvalid && !store.state.setup.canTest && !store.state.setup.isConnected, "C002 malformed custom endpoint rejects without canonical HTTP; prior receipt invalid")
        let resaved = try! AppConfig.save(draft: store.state.setup.draft, to: configURL).get()
        check(resaved.malformedEndpointOverride == "https://[" && AppConfig.load(from: configURL) == resaved, "C002 unrelated save preserves malformed marker and legacy dictation fallback")
        persisted.endpoint = nil; check(AppConfig.write(persisted, to: configURL), "C002 absent endpoint fixture")
        let absent = AppConfig.loadForDisplay(from: configURL)!
        store.send(.savedSettingsObserved(absent, authContext: nil))
        check(store.state.setup.canTest && !store.state.setup.isConnected && absent.malformedEndpointOverride == nil, "C002 absent endpoint is defaultable, not equal to malformed override")
        let absentRequest = begin(); let absentResult = await ProviderConnection.validate(absentRequest, http: http, token: noToken)
        store.send(.connectionTestCompleted(absentRequest.identity, absentResult))
        check(store.state.setup.isConnected && FixtureHTTP.requests.withLock { $0.last?.url?.host } == "api.openai.com", "C002 only truly absent endpoint permits canonical fixture probe")
        persisted.endpoint = custom; check(AppConfig.write(persisted, to: configURL), "C002 return custom endpoint fixture")
        store.send(.savedSettingsObserved(AppConfig.loadForDisplay(from: configURL), authContext: nil))
        store.send(.connectionTestCompleted(absentRequest.identity, absentResult))
        check(!store.state.setup.isConnected && store.state.setup.canTest, "C002 default -> custom rejects stale default receipt")

        let adc = fixture.appendingPathComponent("adc.json")
        let validADC = #"{"type":"authorized_user","client_id":"fixture-id","client_secret":"fixture-secret","refresh_token":"fixture-refresh"}"#
        try! Data(validADC.utf8).write(to: adc, options: .atomic)
        let auth = VertexTokenProvider(adcURL: adc, session: session)
        let gemini = AppConfig(provider: .gemini, geminiProject: "r2-project")
        store.send(.providerSettingsSaved(.success(gemini)))
        let oldContext = await auth.credentialContext()
        store.send(.savedSettingsObserved(gemini, authContext: oldContext))
        let vertex = begin(); let vertexResult = await ProviderConnection.validate(vertex, http: http, token: { await auth.connectionToken() })
        store.send(.connectionTestCompleted(vertex.identity, vertexResult))
        check(store.state.setup.isConnected, "UC-002 actual temporary ADC -> OAuth refresh -> Vertex countTokens -> Connected")
        let vertexHTTP = FixtureHTTP.requests.withLock { $0.last! }
        check(vertexHTTP.httpMethod == "POST" && vertexHTTP.url?.absoluteString == "https://aiplatform.googleapis.com/v1/projects/r2-project/locations/global/publishers/google/models/gemini-3.5-flash:countTokens" && String(data: vertexHTTP.httpBody ?? Data(), encoding: .utf8)?.contains("inlineData") != true, "UC-002 countTokens project/model endpoint, static text only")
        try! Data(validADC.replacingOccurrences(of: "fixture-refresh", with: "fixture-refresh-changed").utf8).write(to: adc, options: .atomic)
        let newContext = await auth.credentialContext()
        store.send(.savedSettingsObserved(gemini, authContext: newContext)); store.send(.connectionTestCompleted(vertex.identity, vertexResult))
        check(newContext != oldContext && !store.state.setup.isConnected, "UC-003 changed real ADC fingerprint retires prior receipt/cache")
        let fresh = await auth.connectionToken(); check((try? fresh.get()) == "fixture-token", "UC-003 new ADC triggers actual refresh with fake HTTP")
        let unsupported = [#"{"type":"service_account","project_id":"r2","private_key_id":"fixture","private_key":"synthetic not a key","client_email":"fixture@r2.invalid","token_uri":"https://oauth2.googleapis.com/token"}"#, #"{"type":"external_account","audience":"fixture","subject_token_type":"urn:ietf:params:oauth:token-type:jwt","token_url":"https://sts.googleapis.com/v1/token","credential_source":{"file":"/never-open-fixture"}}"#, #"{"type":"impersonated_service_account","source_credentials":{"type":"authorized_user"},"service_account_impersonation_url":"https://synthetic.invalid"}"#]
        for document in unsupported {
            try! Data(document.utf8).write(to: adc, options: .atomic)
            let count = FixtureHTTP.requests.withLock { $0.count }
            let failed = await ProviderConnection.validate(vertex, http: http, token: { await auth.connectionToken() })
            check(failed == .failure(.adcUnsupported) && FixtureHTTP.requests.withLock { $0.count } == count, "C003 realistic unsupported ADC discriminator -> adcUnsupported, zero OAuth/provider HTTP")
        }
        try! Data(validADC.utf8).write(to: adc, options: .atomic)
        let audio = fixture.appendingPathComponent("fixture.m4a"); try! Data("synthetic audio bytes".utf8).write(to: audio)
        let geminiTranscriber = VertexGeminiTranscriber(config: gemini, auth: auth, session: session)
        let geminiTranscript = await geminiTranscriber.transcribe(audioURL: audio)
        check((try? geminiTranscript.get()) == "fixture Gemini transcript", "PRESERVE actual Vertex dictation uses in-process auth and injected session")

        // Actual actor produces the timeline; only callback delivery is reordered.
        let runtime = ActorFixture(audio: audio); let generation = UUID()
        let transcriber = OpenAITranscriber(config: openai, session: session)
        let controller = runtime.controller(transcribe: { url in await transcriber.transcribe(audioURL: url) }, generation: generation)
        await controller.handleKeyDown(); runtime.value.withLock { $0.time = 1 }; await controller.handleKeyUp()
        runtime.value.withLock { $0.time = 2 }; await controller.handleKeyDown()
        runtime.value.withLock { $0.time = 3 }; await controller.handleKeyUp(); await controller.shutdown()
        await runtime.wait { $0.terminations == 2 }
        let updates = runtime.value.withLock { $0.updates }
        check(updates.map(\.sequence) == [1,2,3,4,5,6] && updates.map(\.phase) == [.recording,.transcribing,.idle,.recording,.transcribing,.idle] && updates[0].sessionID != updates[3].sessionID, "C001 original six-update timeline comes from actual production actor, two distinct sessions")
        var projection = DictationProjection(); projection.replaceController(generation)
        for index in [0,1,3,4,5,2] { projection.accept(updates[index]); print("C001 delivery=\(updates[index].sequence) accepted=\(projection.latest?.sequence ?? 0)") }
        check(projection.latest == updates.last && projection.outcome == updates.last?.outcome, "C001 original delayed A-idle permutation retains B terminal/outcome")
        var permutationCount = 0; var permutationFailures = 0
        func permute(_ prefix: [Int], _ rest: [Int]) {
            if rest.isEmpty {
                var value = DictationProjection(); value.replaceController(generation)
                for index in prefix { value.accept(updates[index]) }
                permutationCount += 1
                if value.latest != updates.last || value.outcome != updates.last?.outcome { permutationFailures += 1 }; return
            }
            for index in rest.indices { var next = rest; let head = next.remove(at: index); permute(prefix + [head], next) }
        }
        permute([], Array(0..<6))
        check(permutationCount == 720 && permutationFailures == 0, "C001 all 720 deliveries of ACTUAL six actor updates converge; no fabricated timeline")
        projection.replaceController(UUID()); for update in updates { projection.accept(update) }
        check(projection.latest == nil && projection.levels.isEmpty, "UC-008 retired generation cannot resurrect projection")
        check(runtime.value.withLock { $0.operations } == ["start","stop","transcribe","remove","copy:fixture transcript","start","stop","transcribe","remove","copy:fixture transcript"], "UC-004 actor -> real OpenAI transcriber -> real TextPaster fake-output branch, owned cleanup ordering")

        let metered = ActorFixture(audio: audio); let suspended = Suspension(); let meteredGeneration = UUID()
        let pendingController = metered.controller(transcribe: { _ in await suspended.run() }, generation: meteredGeneration)
        await pendingController.handleKeyDown(); await pendingController.handleKeyDown()
        check(metered.value.withLock { $0.ticks.count } == 1, "UC-004 exactly one sampler across repeated down")
        metered.value.withLock { $0.time = 0.5; $0.ticks[0].yield() }
        await metered.wait { $0.updates.count == 2 }
        check(metered.value.withLock { $0.updates.last?.normalizedLevel == 0.5 && $0.updates.last?.elapsedSeconds == 0.5 }, "UC-004 injected tick reaches real normalization/timer/update")
        store.send(.dictationControllerChanged(meteredGeneration)); for value in metered.value.withLock({ $0.updates }) { store.send(.dictationUpdated(value)) }
        store.send(.providerSettingsSaved(.success(openai)))
        check(store.state.needsControllerReconfiguration && !store.state.shouldReconfigureController && store.state.dictation.recording?.engineLabel == "Pinned engine", "UC-008 save during capture defers replacement and pins engine")
        let pending = Task { await pendingController.handleKeyUp() }
        for _ in 0..<100_000 { if await suspended.isEntered() { break }; await Task.yield() }
        let entered = await suspended.isEntered(); precondition(entered)
        await pendingController.shutdown(); let retiredUpdates = metered.value.withLock { $0.updates }
        for value in retiredUpdates { store.send(.dictationUpdated(value)) }
        check(store.state.shouldReconfigureController && retiredUpdates.last?.outcome == .cancelled, "UC-008 shutdown publishes idle cancellation, pending reconfigure becomes eligible")
        await suspended.finish(); await pending.value; await metered.wait { $0.terminations == 1 }
        _ = metered.value.withLock { $0.ticks[0].yield() }; await pendingController.handleKeyDown()
        check(metered.value.withLock { $0.updates } == retiredUpdates && metered.value.withLock { $0.reads } == 1 && metered.value.withLock { $0.operations } == ["start","stop","transcribe","remove"], "UC-008 shutdown suppresses late output/UI, sampler read and restart; in-flight file removed once")

        let loginFixture = LoginFixture(); let adapter = loginFixture.adapter(plistURL: fixture.appendingPathComponent("login.plist"))
        var policy = LoginPolicy(); _ = policy.loadPreference(.success(try! AppConfig.loadLoginPreference(from: configURL).get()))
        check(!store.state.setupReadiness.isSetupComplete && policy.setupReadinessChanged(isComplete: store.state.setupReadiness.isSetupComplete).isEmpty, "UC-001/006 incomplete actual setup has no default login effect")
        let readyRequest = begin(); let readyResult = await ProviderConnection.validate(readyRequest, http: http, token: noToken)
        store.send(.connectionTestCompleted(readyRequest.identity, readyResult))
        let monitoringEffects = store.send(.refreshEnvironment(config: openai, microphonePermission: .granted, accessibilityTrusted: true, postEventAccess: true, listenEventAccess: true, isMonitoring: false, backendDescription: "none", runtimeOverride: nil))
        check(monitoringEffects == [.startMonitoring] && store.state.setupReadiness.isChecking && !store.state.setupReadiness.isSetupComplete, "UC-001/009 actual reducer requests monitoring; pending capability is not ready")
        store.send(.monitoringUpdated(isMonitoring: true, backendDescription: "fixture"))
        check(store.state.setupReadiness.isSetupComplete && store.state.setupReadiness.guidance.hasPrefix("Ready — hold right Option"), "UC-001/006/009 actual matching receipt and injected capabilities settle readiness")
        guard case let .persistPreference(on) = policy.setupReadinessChanged(isComplete: store.state.setupReadiness.isSetupComplete).first else { preconditionFailure("No default") }
        try! AppConfig.save(launchAtLogin: true, to: configURL).get()
        check(policy.completePersistence(on, result: .success(())) == [.reconcile(on)], "UC-006 default persists once before registration")
        _ = policy.completeOperation(on, result: await adapter.setEnabled(true))
        check(policy.observed?.status == .enabled && loginFixture.calls == ["register"] && policy.setupReadinessChanged(isComplete: true).isEmpty, "UC-006 actual native adapter fake service registers once, honest observed On")
        guard case let .persistPreference(off) = policy.requestEnabled(false).first else { preconditionFailure("No Off") }
        _ = policy.requestEnabled(true); _ = policy.requestEnabled(false)
        try! AppConfig.save(launchAtLogin: false, to: configURL).get()
        guard case let .persistPreference(latestOff) = policy.completePersistence(off, result: .success(())).first else { preconditionFailure("No latest queued Off") }
        try! AppConfig.save(launchAtLogin: latestOff.enabled, to: configURL).get()
        _ = policy.completePersistence(latestOff, result: .success(())); _ = policy.completeOperation(latestOff, result: await adapter.setEnabled(false))
        _ = policy.completeOperation(on, result: .success(.init(status: .enabled, backend: .mainApp)))
        check(policy.desired == false && policy.persistedDesired == false && policy.observed?.status == .disabled && loginFixture.calls == ["register","unregister"] && policy.setupReadinessChanged(isComplete: true).isEmpty, "UC-007 rapid Off/On/Off serializes latest; retired On cannot overwrite Off")
        check((try! AppConfig.loadLoginPreference(from: configURL).get()) == false && AppConfig.loadForDisplay(from: configURL) == openai, "UC-007 persistence no-clobber across providers, endpoint and login")
        var reloaded = LoginPolicy(); _ = reloaded.loadPreference(.success(try! AppConfig.loadLoginPreference(from: configURL).get()))
        check(reloaded.setupReadinessChanged(isComplete: true).isEmpty && reloaded.desired == false, "UC-007 fresh launch honors stored Off")
        loginFixture.status = .notRegistered
        loginFixture.plist = try! LegacyLoginItem(bundleURL: loginFixture.bundle, disabled: false).plistData().get()
        let legacy = loginFixture.adapter(plistURL: fixture.appendingPathComponent("legacy.plist")); let legacyOff = await legacy.setEnabled(false)
        check((try? legacyOff.get())?.status == .disabled && loginFixture.calls.filter { $0.hasPrefix("unload -w ") }.count == 1 && loginFixture.calls.filter { $0 == "register" }.count == 1, "UC-007 actual legacy detection/process command uses fake launchctl, no duplicate main backend")
        loginFixture.plist = Data("foreign bytes".utf8); let calls = loginFixture.calls.count
        let foreign = await loginFixture.adapter(plistURL: fixture.appendingPathComponent("foreign.plist")).setEnabled(true)
        check((try? foreign.get()) == nil && loginFixture.calls.count == calls, "UC-007 foreign plist untouched, no process/registration fallback")

        for request in FixtureHTTP.requests.withLock({ $0 }) { print("HTTP fixture-only \(request.httpMethod ?? "?") \(request.url!.absoluteString) timeout=\(request.timeoutInterval)") }
        session.invalidateAndCancel()
        precondition(fixture.deletingLastPathComponent() == out.appendingPathComponent("fixtures") && fixture.lastPathComponent.hasPrefix("component-"))
        try! FileManager.default.removeItem(at: fixture)
        check(!FileManager.default.fileExists(atPath: fixture.path), "CLEANUP owned component fixtures removed, session invalidated; zero servers")
        print("RESULT checks=\(checks) failures=\(failures); external/network/provider=0 real-config/ADC/profiles=0 real-mic/audio/clipboard/events/login/TCC/process-service=0")
        exit(failures == 0 ? 0 : 1)
    }
}

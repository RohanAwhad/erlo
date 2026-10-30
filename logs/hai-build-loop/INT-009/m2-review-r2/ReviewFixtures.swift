import AppKit
import Foundation
import os
@testable import Echo

let reviewRoot = URL(fileURLWithPath: "/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page/logs/hai-build-loop/INT-009/m2-review-r2", isDirectory: true)
let fixtureRoot = reviewRoot.appendingPathComponent("fixtures", isDirectory: true)
let reviewAttempt = ProcessInfo.processInfo.environment["REVIEW_ATTEMPT_NAME"]!
let reviewArtifacts = reviewRoot.appendingPathComponent(reviewAttempt, isDirectory: true)

final class ReviewLedger: Sendable {
    struct State { var events: [String] = []; var failures: [String] = []; var checks = 0 }
    let lock = OSAllocatedUnfairLock(initialState: State())
    func event(_ text: String) {
        lock.withLock { value in
            value.events.append(text)
            print("EVENT \(value.events.count) \(text)")
        }
    }
    func check(_ condition: Bool, _ text: String) {
        lock.withLock { value in
            value.checks += 1
            if !condition { value.failures.append(text) }
            print("\(condition ? "PASS" : "FAIL") CHECK \(value.checks) \(text)")
        }
    }
    func snapshot() -> State { lock.withLock { $0 } }
    func count(_ prefix: String) -> Int { lock.withLock { $0.events.filter { $0.hasPrefix(prefix) }.count } }
}

// Every URLSession request terminates here: no sockets, redirects, cache or user credentials.
final class ReviewURLProtocol: URLProtocol {
    enum Reply: Sendable { case normal, rejected(Int), malformed, timeout, emptyTranscript, audioFailure }
    struct State { var reply: Reply = .normal; var requests: [URLRequest] = [] }
    static let state = OSAllocatedUnfairLock(initialState: State())
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let capturedRequest = request
        let reply = Self.state.withLock { value in value.requests.append(capturedRequest); return value.reply }
        guard let url = request.url else { preconditionFailure("Unexpected URL-less request") }
        let body: String
        let status: Int
        let isToken = url.host == "oauth2.googleapis.com"
        let isDictation = url.path.hasSuffix("/audio/transcriptions") || url.path.hasSuffix(":generateContent")
        if case .timeout = reply, !isToken, !isDictation {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut)); return
        }
        if case .emptyTranscript = reply, isDictation {
            status = 200
            body = url.path.hasSuffix("/audio/transcriptions") ? #"{"text":"  "}"# : #"{"candidates":[{"content":{"parts":[{"text":"  "}]}}]}"#
        } else if case .audioFailure = reply, isDictation {
            status = 503; body = #"{"error":{"code":"service_unavailable","message":"synthetic audio failure"}}"#
        } else if case let .rejected(code) = reply, !isToken, !isDictation {
            status = code; body = #"{"error":{"code":"PERMISSION_DENIED","message":"fixture rejection"}}"#
        } else if case .malformed = reply, !isToken, !isDictation {
            status = 200; body = "not-json"
        } else {
            status = 200
            if isToken { body = #"{"access_token":"r2-fixture-token","expires_in":3600}"# }
            else if url.path.contains("/models/"), !url.path.contains(":") {
                let model = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
                body = String(decoding: try! JSONSerialization.data(withJSONObject: ["id": model]), as: UTF8.self)
            } else if url.path.hasSuffix(":countTokens") { body = #"{"totalTokens":6}"# }
            else if url.path.hasSuffix("/audio/transcriptions") { body = #"{"text":"  roundtwo openai transcript  "}"# }
            else if url.path.hasSuffix(":generateContent") { body = #"{"candidates":[{"content":{"parts":[{"text":"roundtwo vertex transcript"}]}}]}"# }
            else { preconditionFailure("Unexpected offline HTTP route: \(url)") }
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

actor ReviewProbe {
    let wire: ProbeHTTP
    let ledger: ReviewLedger
    var requests: [URLRequest] = []
    var hold = false
    var pending: [Int: CheckedContinuation<Void, Never>] = [:]
    var waiters: [(Int, CheckedContinuation<Void, Never>)] = []
    init(session: URLSession, ledger: ReviewLedger) { wire = ProviderConnection.liveHTTP(session: session); self.ledger = ledger }
    func setHeld(_ value: Bool) { hold = value }
    func http(_ request: URLRequest) async -> Result<ProbeHTTPReply, ConnectionFailure> {
        requests.append(request)
        let id = requests.count
        ledger.event("probe.request:\(id):\(request.httpMethod ?? "nil"):\(request.url!.absoluteString):timeout=\(request.timeoutInterval)")
        if hold, request.url?.host != "oauth2.googleapis.com" {
            await withCheckedContinuation { continuation in pending[id] = continuation; notify() }
        } else { notify() }
        let result = await wire(request)
        ledger.event("probe.reply:\(id)")
        return result
    }
    func wait(_ count: Int) async {
        if requests.count >= count { return }
        await withCheckedContinuation { waiters.append((count, $0)) }
    }
    private func notify() {
        let ready = waiters.filter { requests.count >= $0.0 }
        waiters.removeAll { requests.count >= $0.0 }
        ready.forEach { $0.1.resume() }
    }
    func release(_ id: Int) { precondition(pending[id] != nil); pending.removeValue(forKey: id)!.resume() }
}

@MainActor
final class ReviewContext {
    let auth: VertexTokenProvider
    let ledger: ReviewLedger
    var calls = 0
    var holdCalls: Set<Int> = []
    var pending: [Int: CheckedContinuation<Void, Never>] = [:]
    var waiters: [(Int, CheckedContinuation<Void, Never>)] = []
    init(_ auth: VertexTokenProvider, _ ledger: ReviewLedger) { self.auth = auth; self.ledger = ledger }
    func observe() async -> UUID? {
        calls += 1
        let id = calls
        let value = await auth.credentialContext()
        ledger.event("adc.observe:\(id)")
        if holdCalls.contains(id) {
            await withCheckedContinuation { pending[id] = $0; notify() }
        } else { notify() }
        return value
    }
    func wait(_ count: Int) async {
        if calls >= count, pending[count] != nil { return }
        await withCheckedContinuation { waiters.append((count, $0)) }
    }
    func release(_ id: Int) { precondition(pending[id] != nil); pending.removeValue(forKey: id)!.resume() }
    private func notify() {
        let ready = waiters.filter { calls >= $0.0 && pending[$0.0] != nil }
        waiters.removeAll { calls >= $0.0 && pending[$0.0] != nil }
        ready.forEach { $0.1.resume() }
    }
}

actor ReviewConsumer {
    var held = false
    var pending: [CheckedContinuation<Void, Never>] = []
    var waiters: [CheckedContinuation<Void, Never>] = []
    var pendingWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
    func setHeld(_ value: Bool) { held = value }
    func finish() async {
        guard held else { return }
        await withCheckedContinuation { continuation in
            pending.append(continuation)
            let ready = waiters; waiters.removeAll(); ready.forEach { $0.resume() }
            let counted = pendingWaiters.filter { pending.count >= $0.0 }
            pendingWaiters.removeAll { pending.count >= $0.0 }
            counted.forEach { $0.1.resume() }
        }
    }
    func untilPending(_ count: Int) async {
        if pending.count >= count { return }
        await withCheckedContinuation { pendingWaiters.append((count, $0)) }
    }
    func wait() async {
        if !pending.isEmpty { return }
        await withCheckedContinuation { waiters.append($0) }
    }
    func release() { precondition(!pending.isEmpty); pending.removeFirst().resume() }
}

final class ReviewAudio: Sendable {
    struct State {
        var now: TimeInterval = 100
        var power: Float = -30
        var active: URL?
        var starts = 0
        var stops = 0
        var removed: [URL] = []
        var output: [String] = []
        var streams: [AsyncStream<Void>.Continuation] = []
        var samples = 0
        var copyAllowed = true
        var eventsAllowed = true
    }
    let lock = OSAllocatedUnfairLock(initialState: State())
    let directory: URL
    let ledger: ReviewLedger
    let returnGate = ReviewReturnGate()
    init(directory: URL, ledger: ReviewLedger) { self.directory = directory; self.ledger = ledger }
    func snapshot() -> State { lock.withLock { $0 } }
    func dependencies(config: AppConfig, session: URLSession, auth: VertexTokenProvider, consumer: ReviewConsumer) -> DictationDependencies {
        let transcript: @Sendable (URL) async -> Result<String, TranscriptionError>
        switch config.provider {
        case .openai:
            let engine = OpenAITranscriber(config: config, session: session)
            transcript = { await engine.transcribe(audioURL: $0) }
        case .gemini:
            let engine = VertexGeminiTranscriber(config: config, auth: auth, session: session)
            transcript = { await engine.transcribe(audioURL: $0) }
        }
        return DictationDependencies(
            startRecording: { [self] in
                let url = directory.appendingPathComponent("synthetic-audio-\(UUID().uuidString).m4a")
                precondition(url.deletingLastPathComponent() == directory)
                try! Data("synthetic bytes, not microphone audio".utf8).write(to: url)
                lock.withLock { value in precondition(value.active == nil); value.active = url; value.starts += 1 }
                ledger.event("audio.start:\(config.provider.rawValue):\(config.selectedModel):cancelled=\(Task.isCancelled)")
                return true
            },
            stopRecording: { [self] in
                let url = lock.withLock { value in value.stops += 1; defer { value.active = nil }; return value.active }
                ledger.event("audio.stop:\(config.provider.rawValue)")
                return url
            },
            transcribe: { [self] url in
                ledger.event("audio.consume:\(config.provider.rawValue):\(config.selectedModel)")
                let result = await transcript(url)
                await consumer.finish()
                await returnGate.parkIfArmed()
                ledger.event("audio.consumer-return:\(config.provider.rawValue):cancelled=\(Task.isCancelled)")
                return result
            },
            outputText: { [self] text in
                TextPaster.pasteAtCursor(text, dependencies: TextPaster.Dependencies(
                    canPostEvents: { self.snapshot().eventsAllowed },
                    copy: { text in
                        self.ledger.event("output.copy:\(text)")
                        return self.lock.withLock { value in if value.copyAllowed { value.output.append(text) }; return value.copyAllowed }
                    },
                    type: { _ in self.ledger.event("output.type-spy"); return true },
                    commandV: { self.ledger.event("output.cmdv-spy"); return true },
                    context: { "review-offline-process-owned-spies" }
                ))
            },
            now: { [self] in Date(timeIntervalSince1970: snapshot().now) },
            byteCount: { url in url.flatMap { (try? Data(contentsOf: $0))?.count } ?? 0 },
            removeFile: { [self] url in
                precondition(url.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath() == directory.standardizedFileURL.resolvingSymlinksInPath())
                precondition(url.lastPathComponent.hasPrefix("synthetic-audio-"))
                try! FileManager.default.removeItem(at: url)
                lock.withLock { $0.removed.append(url) }
                ledger.event("audio.remove:\(url.lastPathComponent)")
            },
            averagePower: { [self] in lock.withLock { $0.samples += 1; return $0.power } },
            meterTicks: { [self] in
                let (stream, continuation) = AsyncStream<Void>.makeStream()
                continuation.onTermination = { [ledger] _ in ledger.event("audio.meter-terminated") }
                lock.withLock { $0.streams.append(continuation) }
                return stream
            },
            monotonicTime: { [self] in snapshot().now }
        )
    }
    func tick(seconds: Double, power: Float) {
        let stream = lock.withLock { value in value.now += seconds; value.power = power; return value.streams.last }
        stream?.yield()
    }
}

@MainActor
final class ReviewMonitor: ModifierMonitoring {
    let down: @MainActor () -> Void
    let up: @MainActor () -> Void
    let ledger: ReviewLedger
    let backendDescription = "review-spy-poll"
    var starts = 0
    var stops = 0
    init(down: @escaping @MainActor () -> Void, up: @escaping @MainActor () -> Void, ledger: ReviewLedger) {
        self.down = down; self.up = up; self.ledger = ledger
    }
    func start() -> Bool { starts += 1; ledger.event("monitor.start"); return true }
    func stop() { stops += 1; ledger.event("monitor.stop") }
}

@MainActor
final class ReviewLoginSystem {
    let directory: URL
    let ledger: ReviewLedger
    var native: LoginServiceStatus = .notRegistered
    var legacyNative: LoginServiceStatus = .notRegistered
    var legacyData: Data?
    var legacyDisabled: Bool?
    var registerFailure: LoginSystemFailure?
    var unregisterFailure: LoginSystemFailure?
    var successfulRegistrationStatus: LoginServiceStatus = .enabled
    var registrations = 0
    var unregistrations = 0
    var bundleIsValid = true
    init(directory: URL, ledger: ReviewLedger) { self.directory = directory; self.ledger = ledger }
    var bundle: URL { directory.appendingPathComponent("SyntheticEcho.app") }
    func adapter() -> LoginItemAdapter {
        LoginItemAdapter(legacyPlistURL: directory.appendingPathComponent("com.echo.app.plist"), dependencies: LoginAdapterDependencies(
            currentBundleURL: bundle, userID: 12345,
            bundleInfo: { [self] url in
                guard bundleIsValid, url == bundle else { return nil }
                return LoginBundleInfo(bundleURL: url, identifier: "com.echo.app", packageType: "APPL", executableName: "Echo", executableURL: url.appendingPathComponent("Contents/MacOS/Echo"), isExecutable: true)
            },
            readLegacyPlist: { [self] url in precondition(url.deletingLastPathComponent() == directory); ledger.event("login.read-fixture"); return .success(legacyData) },
            mainAppStatus: { [self] in ledger.event("login.native-status:\(native)"); return native },
            legacyStatus: { [self] _ in legacyNative },
            registerMainApp: { [self] in
                registrations += 1; ledger.event("login.register-spy")
                if let registerFailure { return .failure(registerFailure) }
                native = successfulRegistrationStatus; return .success(())
            },
            unregisterMainApp: { [self] in
                unregistrations += 1; ledger.event("login.unregister-spy")
                if let unregisterFailure { return .failure(unregisterFailure) }
                native = .notRegistered; return .success(())
            },
            runCommand: { [self] command in
                ledger.event("login.command-spy:\(command.arguments.joined(separator: ","))")
                switch command.arguments.first {
                case "load": legacyDisabled = false; legacyNative = .enabled
                case "unload": legacyDisabled = true
                case "print-disabled": break
                default: preconditionFailure("Unexpected offline command")
                }
                let entry = legacyDisabled.map { "\"com.echo.app\" => \($0)\n" } ?? ""
                return .success(LoginProcessReply(exitCode: 0, standardOutput: "disabled services = {\n\(entry)}", standardError: ""))
            }
        ))
    }
}

@MainActor
final class ReviewLoginGate: LoginItemManaging {
    let adapter: LoginItemAdapter
    var holdEnable = false
    var pending: CheckedContinuation<Void, Never>?
    var waiter: CheckedContinuation<Void, Never>?
    init(_ adapter: LoginItemAdapter) { self.adapter = adapter }
    func status() async -> Result<LoginObservation, LoginFailure> { await adapter.status() }
    func setEnabled(_ enabled: Bool) async -> Result<LoginObservation, LoginFailure> {
        let result = await adapter.setEnabled(enabled)
        if holdEnable && enabled {
            await withCheckedContinuation { pending = $0; waiter?.resume(); waiter = nil }
        }
        return result
    }
    func wait() async { if pending != nil { return }; await withCheckedContinuation { waiter = $0 } }
    func release() { precondition(pending != nil); pending?.resume(); pending = nil }
}

@MainActor
final class ReviewFixture {
    let name: String
    let ledger: ReviewLedger
    let directory: URL
    let configURL: URL
    let adcURL: URL
    let session: URLSession
    let probe: ReviewProbe
    let auth: VertexTokenProvider
    let context: ReviewContext
    let consumer = ReviewConsumer()
    let audio: ReviewAudio
    let loginSystem: ReviewLoginSystem
    let login: ReviewLoginGate
    var permissions = MainPagePermissions(microphone: .granted, accessibility: true, postEvents: true, listenEvents: true)
    var monitors: [ReviewMonitor] = []
    var controllers: [DictationController] = []
    var configs: [AppConfig] = []
    var presentations = 0
    var serviceRegistrations = 0
    var terminationReplies: [Bool] = []
    var actions: [String] = []
    var permissionRequests = 0
    var prepareCalls = 0
    var persistLoginFails = false
    var delegate: EchoAppDelegate!

    init(_ name: String, ledger: ReviewLedger, provider: TranscriptionProvider = .openai, preference: Bool? = nil) throws {
        self.name = name; self.ledger = ledger
        directory = fixtureRoot.appendingPathComponent("review-\(name)-\(UUID().uuidString)", isDirectory: true)
        precondition(directory.deletingLastPathComponent().standardizedFileURL == fixtureRoot.standardizedFileURL)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        configURL = directory.appendingPathComponent("config.json")
        adcURL = directory.appendingPathComponent("adc.json")
        precondition(AppConfig.write(PersistedConfig(provider: provider.rawValue, apiKey: "r2-key-A", model: "r2-openai-a", endpoint: "https://r2.invalid/proxy/v1/audio/transcriptions", geminiProject: "r2-project", geminiLocation: "global", geminiModel: "gemini-3.5-flash", launchAtLogin: preference), to: configURL))
        try Data(#"{"client_id":"r2-client","client_secret":"r2-synthetic-secret","refresh_token":"r2-refresh-A","type":"authorized_user"}"#.utf8).write(to: adcURL)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReviewURLProtocol.self]
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 15
        session = URLSession(configuration: configuration)
        probe = ReviewProbe(session: session, ledger: ledger)
        auth = VertexTokenProvider(adcURL: adcURL, http: { [probe] request in await probe.http(request) })
        context = ReviewContext(auth, ledger)
        audio = ReviewAudio(directory: directory, ledger: ledger)
        loginSystem = ReviewLoginSystem(directory: directory, ledger: ledger)
        login = ReviewLoginGate(loginSystem.adapter())
        ReviewURLProtocol.state.withLock { $0 = .init() }
    }

    func compose() {
        let dependencies = MainPageDependencies(
            prepareConfiguration: { [self] in prepareCalls += 1; ledger.event("config.prepare-fixture"); return SetupDraft(config: AppConfig.loadForDisplay(from: configURL)!) },
            readSaved: { [self] in AppConfig.loadForDisplay(from: configURL) },
            saveDraft: { [self] in ledger.event("config.save-draft"); return AppConfig.save(draft: $0, to: configURL) },
            saveProvider: { [self] provider in
                ledger.event("config.save-provider:\(provider.rawValue)")
                guard AppConfig.save(provider: provider, to: configURL), let config = AppConfig.loadForDisplay(from: configURL) else { return .failure(.writeFailed) }
                return .success(config)
            },
            authContext: { [context] in await context.observe() },
            validateConnection: { [probe, auth] request in
                await ProviderConnection.validate(request, http: { await probe.http($0) }, token: { await auth.connectionToken() }, now: { Date(timeIntervalSince1970: 1700000000) })
            },
            permissions: { [self] in permissions },
            requestPermission: { [self] request in
                permissionRequests += 1; actions.append("permission:\(request)"); ledger.event("permission.spy:\(request)")
                return "review permission guidance: enable in Settings, then relaunch"
            },
            makeMonitor: { [self] down, up in let monitor = ReviewMonitor(down: down, up: up, ledger: ledger); monitors.append(monitor); return monitor },
            makeController: { [self] config, generation, update in
                ledger.event("controller.make:\(config.provider.rawValue):\(config.selectedModel)")
                let controller = DictationController(dependencies: audio.dependencies(config: config, session: session, auth: auth, consumer: consumer), providerLabel: config.provider.displayName, controllerGeneration: generation, engineLabel: config.engineLabel,
                    onUpdate: { [ledger] value in ledger.event("dictation.update:\(value.phase):\(value.sequence):\(value.engineLabel)"); update(value) },
                    onStatus: { EchoLogger.log("review_actor_status \($0)") })
                controllers.append(controller); configs.append(config); return controller
            },
            loadLoginPreference: { [self] in AppConfig.loadLoginPreference(from: configURL).mapError { _ in LoginFailure(operation: .loadPreference, reason: "review preference read failure") } },
            persistLoginPreference: { [self] enabled in
                ledger.event("login.persist:\(enabled)")
                if persistLoginFails { return .failure(LoginFailure(operation: .persistPreference, reason: "review disk denied")) }
                return AppConfig.save(launchAtLogin: enabled, to: configURL).mapError { _ in LoginFailure(operation: .persistPreference, reason: "review write failure") }
            },
            login: login,
            diagnostics: { [self] in actions.append("diagnostics"); ledger.event("diagnostics.spy"); EchoLogger.log("review_diagnostics explicit=true source=fake"); return "PASS review fake diagnostics" },
            outputTest: { [self] token in actions.append("output"); ledger.event("output-test.spy:\(token)"); EchoLogger.log("review_output_test explicit=true source=fake"); return OutputTestReport(diagnosticsText: "OUTPUT TEST spy only", method: "spy") },
            waitForOutputTest: { [self] seconds in actions.append("wait-output"); ledger.event("output-test.delay-spy:\(seconds)") },
            openPrivacySettings: { [self] in actions.append("privacy"); ledger.event("privacy.spy") },
            now: { Date(timeIntervalSince1970: 1700000000) }
        )
        let runtime = MainPageRuntime(dependencies: dependencies)
        let window = EchoWindowController()
        let hud = RecordingHudController(show: { [ledger] _ in ledger.event("hud.show-spy") }, hide: { [ledger] _ in ledger.event("hud.hide-spy") })
        delegate = EchoAppDelegate(runtime: runtime, windowController: window, recordingHUD: hud, application: EchoApplicationIO(
            showMainWindow: { [self] controller in precondition(controller === delegate.windowController); presentations += 1; ledger.event("main.show-spy") },
            registerServices: { [self] _ in serviceRegistrations += 1; ledger.event("service.registration-spy") },
            replyToTermination: { [self] reply in terminationReplies.append(reply); ledger.event("termination.reply:\(reply):removed=\(audio.snapshot().removed.count)") }
        ))
    }
    var runtime: MainPageRuntime { delegate.runtime }
    var root: NSView { delegate.windowController.window!.contentView! }
    func launch(loginLaunch: Bool = false) async {
        compose()
        ledger.check(prepareCalls == 0 && serviceRegistrations == 0, "\(name) injected delegate construction has no prefill or Service effect")
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification, object: NSApplication.shared, userInfo: ["review-login-launch": loginLaunch]))
        await delegate.launchTask?.value
        await runtime.finishEffects()
    }
    func field(_ id: String) -> NSTextField { view(id) as! NSTextField }
    func button(_ id: String) -> NSButton { view(id) as! NSButton }
    func view(_ id: String) -> NSView { allViews(root).first { $0.identifier?.rawValue == id }! }
    func click(_ id: String) { ledger.event("native.click:\(id)"); button(id).performClick(nil) }
    func edit(_ id: String, _ text: String) {
        field(id).stringValue = text
        delegate.windowController.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field(id)))
    }
    func select(_ provider: TranscriptionProvider) {
        let control = view("provider-selector") as! NSSegmentedControl
        control.selectedSegment = TranscriptionProvider.allCases.firstIndex(of: provider)!
        precondition(control.sendAction(control.action, to: control.target))
    }
    func writeADC(_ revision: String) throws {
        try JSONSerialization.data(withJSONObject: ["client_id":"r2-client","client_secret":"r2-synthetic-secret","refresh_token":revision,"type":"authorized_user"]).write(to: adcURL)
    }
    func cleanup() async throws {
        await runtime.shutdown()
        await runtime.finishEffects()
        await runtime.finishKeyEvents()
        session.invalidateAndCancel()
        ledger.check(audio.snapshot().active == nil, "\(name) fake recorder stopped at cleanup")
        ledger.check(!delegate.windowController.window!.isVisible && !delegate.recordingHUD.panel.isVisible, "\(name) no native window ever presented")
        let remainingAudio = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).filter { $0.pathExtension == "m4a" }
        ledger.check(remainingAudio.isEmpty, "\(name) all owned audio fixtures removed before cleanup")
        let resolved = directory.standardizedFileURL.resolvingSymlinksInPath()
        precondition(resolved.deletingLastPathComponent() == fixtureRoot.standardizedFileURL.resolvingSymlinksInPath())
        precondition(resolved.lastPathComponent.hasPrefix("review-"))
        ledger.event("cleanup.owned-directory:\(resolved.path)")
        try FileManager.default.removeItem(at: resolved)
    }
}

@MainActor
func allViews(_ root: NSView) -> [NSView] { [root] + root.subviews.flatMap(allViews) }

@MainActor
func awaitState(_ runtime: MainPageRuntime, _ predicate: @escaping (AppState) -> Bool) async {
    if predicate(runtime.state) { return }
    await withCheckedContinuation { continuation in
        let previous = runtime.onRender
        runtime.onRender = { [weak runtime] state in
            previous?(state)
            if predicate(state) { runtime?.onRender = previous; continuation.resume() }
        }
    }
}

@MainActor
func offscreen(_ view: NSView, named: String, ledger: ReviewLedger) throws {
    view.layoutSubtreeIfNeeded()
    guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { preconditionFailure("Offscreen bitmap unavailable") }
    view.cacheDisplay(in: view.bounds, to: bitmap)
    // Composite only the cached process-owned pixels onto an explicit neutral background.
    // This makes transparent offscreen areas readable; it is not an OS screenshot or view edit.
    let flattened = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: bitmap.pixelsWide, pixelsHigh: bitmap.pixelsHigh, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let size = NSSize(width: bitmap.pixelsWide, height: bitmap.pixelsHigh)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: flattened)
    NSColor.windowBackgroundColor.setFill()
    NSBezierPath(rect: NSRect(origin: .zero, size: size)).fill()
    bitmap.draw(in: NSRect(origin: .zero, size: size))
    NSGraphicsContext.restoreGraphicsState()
    let data = flattened.representation(using: .png, properties: [:])!
    let url = reviewArtifacts.appendingPathComponent(named + ".png")
    precondition(!FileManager.default.fileExists(atPath: url.path))
    try data.write(to: url)
    ledger.event("synthetic.offscreen-render:\(named):\(Int(view.bounds.width))x\(Int(view.bounds.height))")
}

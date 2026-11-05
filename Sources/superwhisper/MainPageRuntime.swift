import AppKit
import ApplicationServices
import AVFoundation
import Foundation
import IOKit

/// The observed permission snapshot. Input Monitoring is one validating tri-state value and
/// `listenEvents` is derived from it, so a granted Boolean can never coexist with `.unknown`
/// or `.denied` (SD-011); the Boolean setup gate reads the computed property.
struct MainPagePermissions {
    let microphone: MicrophonePermission
    let accessibility: Bool
    let postEvents: Bool
    let inputMonitoring: InputMonitoringAccess

    var listenEvents: Bool { inputMonitoring == .granted }

    init(microphone: MicrophonePermission, accessibility: Bool, postEvents: Bool,
         preflightListenEventAccess: Bool, iohidListenAccess: IOHIDListenAccess) {
        self.microphone = microphone
        self.accessibility = accessibility
        self.postEvents = postEvents
        self.inputMonitoring = InputMonitoringAccess(preflightGranted: preflightListenEventAccess,
                                                     iohidListenAccess: iohidListenAccess)
    }
}

enum MainPagePermissionRequest: Hashable { case microphone, accessibility, inputMonitoring }

/// Pure output-diagnostic report builder (T-008). Insertion cannot be self-verified without a
/// clipboard or accessibility read, so the report asks the user to verify the token visually.
enum OutputTestReportBuilder {
    static func make(token: String, frontmost: String, permissions: MainPagePermissions,
                     result: TextPaster.OutputResult) -> OutputTestReport {
        var lines = ["OUTPUT TEST token=\(token)", "INFO frontmost=\(frontmost)",
            "INFO ax_trusted=\(permissions.accessibility)", "INFO post_event_access=\(permissions.postEvents)",
            "INFO listen_event_access=\(permissions.listenEvents)", "INFO method=\(result.logValue)"]
        switch result {
        case .inserted:
            break
        case let .notInserted(reason):
            switch reason {
            case .postEventAccessMissing:
                lines.append("TIP grant Echo Accessibility/PostEvent access, then rerun the output test")
            case .typingFailed:
                lines.append("TIP posting keystrokes was blocked for the target app")
            }
        }
        lines.append("TIP verify the token appeared at the cursor in the target app")
        return OutputTestReport(diagnosticsText: lines.joined(separator: "\n"), method: result.logValue)
    }
}

/// Pure diagnostics builder (SD-014); production `liveDiagnostics` calls it, offline tests call it
/// directly. The binding supplier is `AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption`
/// read beside `liveDiagnostics`'s existing `AppConfig.load()`, so the TIP cannot silently fall back
/// to the default.
enum HotkeyDiagnostics {
    static func text(binding: DictationShortcut, backend: String, hasEventDrivenBackend: Bool) -> String {
        let bindingText = binding.displayName
        var lines: [String] = []
        lines.append(hasEventDrivenBackend
            ? "PASS hotkey monitor start (event-driven backend active) · binding: \(bindingText)"
            : "WARN hotkey monitor start (poll fallback only; release may lag) · binding: \(bindingText)")
        lines.append("INFO hotkey backend=\(backend) · binding: \(bindingText)")
        lines.append("TIP hold \(bindingText) for 1s and click Refresh Status")
        return lines.joined(separator: "\n")
    }
}

/// These are the production composition boundaries, also supplied explicitly by offline drivers.
@MainActor
struct MainPageDependencies {
    let prepareConfiguration: () -> SetupDraft
    let readSaved: () -> AppConfig?
    let saveDraft: (SetupDraft) -> Result<AppConfig, ConfigPersistenceFailure>
    let saveProvider: (TranscriptionProvider) -> Result<AppConfig, ConfigPersistenceFailure>
    let authContext: () async -> UUID?
    let validateConnection: @Sendable (ConnectionRequest) async -> Result<ConnectionReceipt, ConnectionFailure>
    let loadConnectionReceipt: (AppConfig) -> ConnectionReceipt?
    let saveConnectionReceipt: (AppConfig, ConnectionReceipt) -> Void
    let permissions: () -> MainPagePermissions
    let requestPermission: (MainPagePermissionRequest) async -> String?
    let makeMonitor: (DictationShortcut, Bool, @escaping @MainActor () -> Void, @escaping @MainActor () -> Void) -> any ShortcutMonitoring
    let saveDictationShortcut: (DictationShortcut?) -> Result<AppConfig, ConfigPersistenceFailure>
    let makeController: (AppConfig, UUID, @escaping @Sendable (DictationUpdate) -> Void) -> DictationController
    let loadLoginPreference: () -> Result<Bool?, LoginFailure>
    let persistLoginPreference: (Bool) -> Result<Void, LoginFailure>
    let login: any LoginItemManaging
    let diagnostics: () -> String
    let outputTest: (String) -> OutputTestReport
    let waitForOutputTest: (TimeInterval) async -> Void
    let openPrivacySettings: () -> Void
    let now: () -> Date
    let historyStore: TranscriptionHistoryStore
    let copyTextToPasteboard: (String) -> Bool
}

/// The app delegate uses this same store/effect runner; tests replace I/O, never its behavior.
@MainActor
final class MainPageRuntime {
    let store: AppStore
    private let dependencies: MainPageDependencies
    var onRender: ((AppState) -> Void)?
    var onSpeak: ((String) -> Void)?
    private var monitor: (any ShortcutMonitoring)?
    private var controller: DictationController?
    private var controllerConfig: AppConfig?
    private var isReplacingController = false
    private var isCaptureActive = false
    /// Armed by a capture-completion save and consumed by the next monitor build: the captured
    /// chord may still be held, so that build's first satisfied sample must not start a session.
    private var suppressNextMonitorBegin = false
    /// Armed with `suppressNextMonitorBegin`: the capture-completion save replaces the installed
    /// monitor even when the effective binding is unchanged (M2R3-001), and the request survives
    /// an R-006 deferral until the build that consumes the one-shot.
    private var forceMonitorRebuild = false
    private var sessionInFlight = false
    private var releaseInFlight = false
    private var downTask: Task<Void, Never>?
    private var releaseTask: Task<Void, Never>?
    private var retirementTask: Task<Void, Never>?
    private var shutdownTask: Task<Void, Never>?
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private var audioTasks: [UUID: Task<Void, Never>] = [:]
    private var observationRevision: UInt64 = 0
    private var inFlightPermissionRequests: Set<MainPagePermissionRequest> = []
    private(set) var isShutdown = false
    private var didStart = false

    init(dependencies: MainPageDependencies, store: AppStore = AppStore()) {
        self.dependencies = dependencies
        self.store = store
    }

    var state: AppState { store.state }

    func start() async {
        guard !didStart, !isShutdown else { return }
        didStart = true
        // Load before the first render and before refresh()/monitor creation so no
        // dictation can race an unloaded store. Loading never creates or rewrites a file.
        send(.historyLoaded(await dependencies.historyStore.load()))
        let draft = dependencies.prepareConfiguration()
        await observeSavedSettings()
        // Once per launch: the load path runs two-to-three times, so only `start` logs (SD-012).
        if case .unreadable = state.savedDictationShortcut {
            EchoLogger.log("dictation_shortcut_unreadable source=config")
        }
        send(.setupDraftEdited(draft))
        send(.loginStarted)
        restorePersistedConnection()
        await refresh()
    }

    /// The provider Test is advisory, so show the last successful check for the
    /// current settings instead of asking again on every launch.
    private func restorePersistedConnection() {
        guard case .untested = state.setup.connection,
              let saved = state.setup.saved,
              let receipt = dependencies.loadConnectionReceipt(saved) else { return }
        send(.persistedConnectionRestored(receipt))
    }

    func send(_ event: AppEvent) {
        guard !isShutdown else { return }
        let effects = store.send(event)
        render()
        apply(effects)
    }

    func edit(_ draft: SetupDraft) { send(.setupDraftEdited(draft)) }

    func saveSettings() {
        guard !isShutdown else { return }
        observationRevision &+= 1
        send(.providerSettingsSaved(dependencies.saveDraft(state.setup.draft)))
        reconcileController()
    }

    func selectProvider(_ provider: TranscriptionProvider) {
        guard !isShutdown else { return }
        observationRevision &+= 1
        var draft = state.setup.draft
        draft.provider = provider
        send(.setupDraftEdited(draft))
        let result = dependencies.saveProvider(provider)
        // Selection persists independently of unsaved field edits.
        switch result {
        case let .success(config): send(.savedSettingsObserved(config, authContext: nil))
        case let .failure(error): send(.providerSettingsSaved(.failure(error)))
        }
        reconcileController()
    }

    /// Persists the captured binding, then forces exactly one monitor rebuild so the installed
    /// monitor carries the capture-completion suppression even when the effective binding is
    /// unchanged (M2R3-001). `reconcileController` defers while a session is in flight, so a live
    /// dictation finishes on the old binding and the rebuilt one applies from the next session
    /// (R-006); the deferred build still consumes the suppression.
    func setDictationShortcut(_ shortcut: DictationShortcut) {
        guard !isShutdown else { return }
        observationRevision &+= 1
        let result = dependencies.saveDictationShortcut(shortcut)
        if case .success = result {
            // The window controller released the capture gate before this call and the captured
            // keys are still physically held, so the build that follows sees a satisfied begin.
            suppressNextMonitorBegin = true
            forceMonitorRebuild = true
            if let entry = ShortcutReservedClassifier.reservation(for: shortcut) {
                EchoLogger.log("dictation_shortcut_reserved shortcut=\(shortcut.displayName) name=\(entry.name)")
            }
        }
        send(.dictationShortcutChanged(result))
        reconcileController()
    }

    func resetDictationShortcut() {
        guard !isShutdown else { return }
        observationRevision &+= 1
        send(.dictationShortcutChanged(dependencies.saveDictationShortcut(nil)))
        reconcileController()
    }

    func requestConnectionTest() {
        if case .testing = state.setup.connection { return }
        schedule { [weak self] in
            guard let self else { return }
            guard await self.observeSavedSettings() else { return }
            self.send(.connectionTestRequested(UUID()))
        }
    }

    func requestRefresh() {
        schedule { [weak self] in await self?.refresh() }
    }

    func refresh() async {
        guard !isShutdown else { return }
        await observeSavedSettings()
        guard !isShutdown else { return }
        let permissions = dependencies.permissions()
        send(.refreshEnvironment(config: state.setup.saved.flatMap { $0.isReady ? $0 : nil },
            microphonePermission: permissions.microphone, accessibilityTrusted: permissions.accessibility,
            postEventAccess: permissions.postEvents, inputMonitoring: permissions.inputMonitoring,
            isMonitoring: monitor != nil, backendDescription: monitor?.backendDescription ?? "none",
            runtimeOverride: state.runtimeOverride))
        send(.loginRefreshRequested)
        reconcileController()
    }

    @discardableResult
    private func observeSavedSettings() async -> Bool {
        observationRevision &+= 1
        let revision = observationRevision
        let initial = dependencies.readSaved()
        var context = initial?.provider == .gemini ? await dependencies.authContext() : nil
        var latest = dependencies.readSaved()
        if initial?.provider != .gemini, latest?.provider == .gemini {
            context = await dependencies.authContext()
            latest = dependencies.readSaved()
        }
        guard !isShutdown, revision == observationRevision else { return false }
        send(.savedSettingsObserved(latest, authContext: latest?.provider == .gemini ? context : nil))
        // Retire idle ownership before Test can suspend in HTTP with newly observed settings.
        reconcileController()
        return true
    }

    func openPrivacySettings() {
        guard !isShutdown else { return }
        dependencies.openPrivacySettings()
    }

    /// R-004/SD-008: while the setup card records, its local monitor consumes the keystrokes but
    /// the installed monitor's tap still sees them. No session may start from a captured binding;
    /// the controller releases this on every capture exit path (complete, cancel, reset, close).
    /// The window controller is app-retained and closes before deinit, so the latch is unreachable.
    func setCaptureActive(_ active: Bool) {
        isCaptureActive = active
    }

    func hotkeyDown() {
        guard !isShutdown, !isCaptureActive, let controller, !isReplacingController else { return }
        send(.hotkeyDownObserved)
        // Do not queue a down behind a suspended transcription: it would replay after completion.
        guard !sessionInFlight, !state.dictation.isBusy else {
            send(.runtimeOverrideUpdated("Status: busy - waiting for previous transcription"))
            return
        }
        sessionInFlight = true
        let generation = state.dictation.controllerGeneration
        let taskID = UUID()
        downTask = Task { [weak self] in
            defer { self?.audioTasks[taskID] = nil }
            guard let self, !self.isShutdown, !Task.isCancelled,
                  self.state.dictation.controllerGeneration == generation else { return }
            await controller.handleKeyDown()
            let busy = await controller.isBusy()
            guard !self.isShutdown, self.state.dictation.controllerGeneration == generation else { return }
            if !busy, !self.releaseInFlight {
                self.sessionInFlight = false
                self.reconcileController()
            }
        }
        audioTasks[taskID] = downTask
    }

    func hotkeyUp() {
        // A session that began before capture may still end: suppressing its release would strand
        // `sessionInFlight` and defer every later rebuild.
        guard !isShutdown, let controller, !isReplacingController,
              !isCaptureActive || sessionInFlight else { return }
        send(.hotkeyUpObserved)
        guard sessionInFlight, !releaseInFlight else { return }
        releaseInFlight = true
        let down = downTask
        let generation = state.dictation.controllerGeneration
        let taskID = UUID()
        releaseTask = Task { [weak self] in
            defer { self?.audioTasks[taskID] = nil }
            // The down must enter the actor first, even if release arrives before its Task runs.
            await down?.value
            guard let self, !self.isShutdown, !Task.isCancelled,
                  self.state.dictation.controllerGeneration == generation else { return }
            await controller.handleKeyUp()
            guard !self.isShutdown, self.state.dictation.controllerGeneration == generation else { return }
            self.releaseInFlight = false
            self.sessionInFlight = false
            self.reconcileController()
        }
        audioTasks[taskID] = releaseTask
    }

    private func accept(_ update: DictationUpdate) {
        guard !isShutdown, update.controllerGeneration == state.dictation.controllerGeneration else { return }
        send(.dictationUpdated(update))
        reconcileController()
    }

    private func reconcileController(forceStop: Bool = false) {
        guard !isShutdown, !isReplacingController else { return }
        let eligible = state.config != nil && state.microphonePermission.isGranted
        let changed = controllerConfig.map { old in state.config.map { !old.hasSameConnectionSettings(as: $0) } ?? true } ?? false
        let needsReplacement = forceStop || changed || state.needsControllerReconfiguration
            || forceMonitorRebuild
        if !forceStop, sessionInFlight || state.dictation.isBusy { return }
        if monitor != nil, !needsReplacement, eligible { return }
        if monitor == nil, controller == nil, !eligible {
            // Nothing installed can admit the held chord, so the capture latch must not seed a
            // later unrelated build (M2R3-002).
            clearPendingCaptureSuppression()
            return
        }

        isReplacingController = true
        if forceStop {
            downTask?.cancel()
            releaseTask?.cancel()
        }
        monitor?.stop()
        monitor = nil
        let retiring = controller
        controller = nil
        controllerConfig = nil
        sessionInFlight = false
        releaseInFlight = false
        send(.monitoringUpdated(isMonitoring: false, backendDescription: "none"))
        if eligible, !forceStop { send(.monitoringStarting) }
        send(.dictationControllerChanged(nil))
        retirementTask = schedule(runWhenCancelled: true) { [weak self] in
            await retiring?.shutdown()
            guard let self, !self.isShutdown else { return }
            self.isReplacingController = false
            // Re-read current state after retirement; saves during await never install an old owner.
            guard let config = self.state.config, self.state.microphonePermission.isGranted else {
                // No build follows here, so the capture latch must not suppress a later build (M2R3-002).
                self.clearPendingCaptureSuppression()
                self.send(.monitoringUpdated(isMonitoring: false, backendDescription: "none"))
                return
            }
            let generation = UUID()
            let controller = self.dependencies.makeController(config, generation) { [weak self] update in
                Task { @MainActor in self?.accept(update) }
            }
            self.controller = controller
            self.controllerConfig = config
            self.send(.dictationControllerChanged(generation))
            let monitor = self.dependencies.makeMonitor(
                self.state.activeDictationShortcut,
                self.takeSuppressNextMonitorBegin(),
                { [weak self] in self?.hotkeyDown() },
                { [weak self] in self?.hotkeyUp() })
            if monitor.start() {
                self.monitor = monitor
                self.send(.monitoringUpdated(isMonitoring: true, backendDescription: monitor.backendDescription))
            } else {
                monitor.stop()
                self.controller = nil
                self.controllerConfig = nil
                self.send(.dictationControllerChanged(nil))
                self.send(.monitoringUpdated(isMonitoring: false, backendDescription: "none"))
                await controller.shutdown()
            }
        }
    }

    /// One-shot: the first build after a capture save is suppressed, whichever reconcile attempt
    /// gets there (a deferred rebuild included); every later build is ordinary. A build also
    /// satisfies the forced rebuild armed with it.
    private func takeSuppressNextMonitorBegin() -> Bool {
        let suppress = suppressNextMonitorBegin
        clearPendingCaptureSuppression()
        return suppress
    }

    /// The capture-save latch only means something while a monitor build can follow; dropping it
    /// when no owner is installed keeps it from seeding a later unrelated build (M2R3-002).
    private func clearPendingCaptureSuppression() {
        suppressNextMonitorBegin = false
        forceMonitorRebuild = false
    }

    private func apply(_ effects: [AppEffect]) {
        for effect in effects {
            switch effect {
            case .startMonitoring: reconcileController()
            case .stopMonitoring:
                reconcileController(forceStop: !state.microphonePermission.isGranted)
            case let .validateConnection(request):
                schedule { [weak self] in
                    guard let self else { return }
                    let result = await self.dependencies.validateConnection(request)
                    // The metadata request may outlive external config/ADC edits. Observe *after* await.
                    guard await self.observeSavedSettings() else {
                        self.send(.connectionTestRetired(request.identity))
                        return
                    }
                    self.send(.connectionTestCompleted(request.identity, result))
                    if case let .connected(receipt) = self.state.setup.connection,
                       let saved = self.state.setup.saved {
                        self.dependencies.saveConnectionReceipt(saved, receipt)
                    }
                    self.reconcileController()
                }
            case let .login(effect): applyLogin(effect)
            case .requestMicrophonePermission: requestPermission(.microphone)
            case .requestAccessibilityPermission: requestPermission(.accessibility)
            case .requestInputMonitoringPermission: requestPermission(.inputMonitoring)
            case .runDiagnostics: send(.diagnosticsCompleted(dependencies.diagnostics()))
            case .prepareOutputTest:
                let token = "echo-output-test-\(Int(dependencies.now().timeIntervalSince1970))"
                send(.outputTestPrepared(token: token, delaySeconds: 2.5))
            case let .executeOutputTest(token, delay):
                schedule { [weak self] in
                    guard let self else { return }
                    await self.dependencies.waitForOutputTest(delay)
                    guard !self.isShutdown, !Task.isCancelled else { return }
                    self.send(.outputTestCompleted(self.dependencies.outputTest(token)))
                }
            case let .speakSelection(text): onSpeak?(text)
            case .clearHistory:
                schedule { [weak self] in
                    guard let self else { return }
                    let result = await self.dependencies.historyStore.clearAll()
                    // Sample the ordering marker after the store committed: a saved
                    // dictation terminal with an earlier save time is pre-clear even
                    // when its main-actor delivery lands after this event.
                    self.send(.historyCleared(result, completedAt: self.dependencies.now()))
                }
            case let .copyHistoryText(requestedEntry):
                // Resolve the requested entry by id from current state before writing (M1R2-003):
                // the sink gets exactly that tile's text, one call per request. Duplicate-text
                // entries are distinct (§4.4/SD-006), so id is authoritative; a text match would
                // resolve a different entry. If the entry is no longer projected, write nothing
                // and still complete the request so the status is never silent.
                if let entry = state.history.entries.first(where: { $0.id == requestedEntry.id }) {
                    let copied = dependencies.copyTextToPasteboard(entry.text)
                    send(.historyCopyCompleted(entry, copied))
                } else {
                    send(.historyCopyCompleted(nil, false))
                }
            }
        }
    }

    private func requestPermission(_ request: MainPagePermissionRequest) {
        // One explicit tap is one request attempt: a second tap while the first attempt is
        // unanswered is ignored (SD-012), never fanned out into a duplicate TCC attempt.
        guard !inFlightPermissionRequests.contains(request) else { return }
        inFlightPermissionRequests.insert(request)
        schedule { [weak self] in
            guard let self else { return }
            defer { self.inFlightPermissionRequests.remove(request) }
            let message = await self.dependencies.requestPermission(request)
            // A cancelled or shutting-down run makes no state claim and no UI action (R-005).
            guard !Task.isCancelled, !self.isShutdown else { return }
            if let message { self.send(.runtimeOverrideUpdated(message)) }
            // Microphone returns nil by design and still refreshes; Accessibility and Input
            // Monitoring return nil only when cancelled, a case already handled above.
            guard message != nil || request == .microphone else { return }
            await self.refresh()
        }
    }

    private func applyLogin(_ effect: LoginEffect) {
        switch effect {
        case .loadPreference: send(.loginPreferenceLoaded(dependencies.loadLoginPreference()))
        case let .persistPreference(request):
            send(.loginPreferencePersisted(request, dependencies.persistLoginPreference(request.enabled)))
        case let .reconcile(request):
            schedule { [weak self] in
                guard let self else { return }
                let result = await self.dependencies.login.setEnabled(request.enabled)
                self.send(.loginOperationCompleted(request, result))
            }
        case let .query(query):
            schedule { [weak self] in
                guard let self else { return }
                let result = await self.dependencies.login.status()
                self.send(.loginRefreshCompleted(query, result))
            }
        }
    }

    @discardableResult
    private func schedule(runWhenCancelled: Bool = false, _ operation: @escaping @MainActor () async -> Void) -> Task<Void, Never>? {
        guard !isShutdown else { return nil }
        let id = UUID()
        let task = Task { [weak self] in
            defer { self?.tasks[id] = nil }
            // Cancellation doesn't by itself prevent a queued Task from entering an OS effect.
            guard runWhenCancelled || (!Task.isCancelled && self?.isShutdown == false) else { return }
            await operation()
        }
        tasks[id] = task
        return task
    }

    private func render() { onRender?(state) }

    // Waits for scheduled finite effects, not for an intentionally held hotkey session.
    func finishEffects() async {
        while let task = tasks.values.first { await task.value }
    }

    func finishKeyEvents() async {
        await downTask?.value
        await releaseTask?.value
    }

    /// Revoke admission in the native Quit callback's turn, before any queued effect can run.
    func beginShutdown() {
        guard !isShutdown else { return }
        isShutdown = true
        observationRevision &+= 1
        tasks.values.forEach { $0.cancel() }
        downTask?.cancel()
        releaseTask?.cancel()
        monitor?.stop()
        monitor = nil
        let retiring = controller
        controller = nil
        controllerConfig = nil
        _ = store.send(.connectionTestCancelled)
        _ = store.send(.dictationControllerChanged(nil))
        _ = store.send(.monitoringUpdated(isMonitoring: false, backendDescription: "none"))
        render()
        let retirement = retirementTask
        shutdownTask = Task { [weak self] in
            await retiring?.shutdown()
            await retirement?.value
            // Owned audio files are cleaned after their dependency returns, before authorizing exit.
            while let task = self?.audioTasks.values.first { await task.value }
        }
    }

    func shutdown() async {
        beginShutdown()
        await shutdownTask?.value
    }
}

extension MainPageDependencies {
    static func live() -> MainPageDependencies {
        let configURL = AppConfig.configFileURL
        let auth = VertexTokenProvider()
        // Exactly one production store instance, shared by the runtime and (in the
        // output milestone) the controller's save seam.
        let historyStore = TranscriptionHistoryStore(fileURL: TranscriptionHistoryStore.defaultFileURL)
        return MainPageDependencies(
            prepareConfiguration: {
                ShellEnvSeed.seedIfConfigMissing()
                let display = AppConfig.loadForDisplay(from: configURL) ?? AppConfig()
                let scanned = ShellEnvSeed.scanValuesAtDefaultPaths()
                var draft = SetupDraft(config: display)
                if draft.apiKey.isEmpty { draft.apiKey = ShellEnvSeed.openAIKey(in: scanned) ?? "" }
                if draft.project.isEmpty { draft.project = ShellEnvSeed.geminiProject(in: scanned) ?? "" }
                return draft
            },
            readSaved: { AppConfig.loadForDisplay(from: configURL) },
            saveDraft: { AppConfig.save(draft: $0, to: configURL) },
            saveProvider: { provider in
                AppConfig.loadLoginPreference(from: configURL).flatMap { _ in
                    guard AppConfig.save(provider: provider, to: configURL),
                          let saved = AppConfig.loadForDisplay(from: configURL) else { return .failure(.writeFailed) }
                    return .success(saved)
                }
            },
            authContext: { await auth.credentialContext() },
            validateConnection: ProviderConnection.liveValidator(auth: auth),
            loadConnectionReceipt: { config in
                ConnectionReceiptStore.load(matching: config, configURL: configURL)
            },
            saveConnectionReceipt: { config, receipt in
                _ = ConnectionReceiptStore.save(receipt, for: config, configURL: configURL)
            },
            permissions: livePermissions,
            requestPermission: liveRequestPermission,
            makeMonitor: { shortcut, suppressInitialBegin, down, up in
                GlobalShortcutMonitor(shortcut: shortcut,
                    suppressInitialBegin: suppressInitialBegin,
                    onKeyDown: { MainActor.assumeIsolated { down() } },
                    onKeyUp: { MainActor.assumeIsolated { up() } })
            },
            saveDictationShortcut: { shortcut in
                AppConfig.save(dictationShortcut: shortcut, to: configURL)
            },
            makeController: { config, generation, update in
                // The same store instance backs the controller's required save seam.
                DictationController(transcribe: TranscriberFactory.makeTranscribe(config: config),
                    historyStore: historyStore,
                    providerLabel: config.provider.displayName, controllerGeneration: generation,
                    engineLabel: config.engineLabel, onUpdate: update,
                    onStatus: { EchoLogger.log("dictation_status \($0)") })
            },
            loadLoginPreference: {
                AppConfig.loadLoginPreference(from: configURL).mapError { loginFailure($0, operation: .loadPreference) }
            },
            persistLoginPreference: {
                AppConfig.save(launchAtLogin: $0, to: configURL).mapError { loginFailure($0, operation: .persistPreference) }
            },
            login: LoginItemAdapter.live(),
            diagnostics: liveDiagnostics,
            outputTest: liveOutputTest,
            waitForOutputTest: { seconds in try? await Task.sleep(for: .seconds(seconds)) },
            openPrivacySettings: { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app")) },
            now: { Date() },
            historyStore: historyStore,
            copyTextToPasteboard: { text in
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                return pasteboard.setString(text, forType: .string)
            }
        )
    }

    private static func loginFailure(_ failure: ConfigPersistenceFailure, operation: LoginOperation) -> LoginFailure {
        let reason: String
        switch failure {
        case .invalidExistingConfig: reason = "Existing configuration is unreadable; it was not replaced"
        case .invalidProviderSettings: reason = "Provider settings are invalid"
        case .writeFailed: reason = "Couldn't save the login preference"
        }
        return LoginFailure(operation: operation, reason: reason)
    }

    private static func livePermissions() -> MainPagePermissions {
        // The preflight stays the setup gate; the IOHID reading only distinguishes
        // "never asked" (`unknown`) from "listed with the switch off" (`denied`).
        MainPagePermissions(microphone: MicrophonePermission(authorizationStatus: AVCaptureDevice.authorizationStatus(for: .audio)),
            accessibility: AXIsProcessTrusted(), postEvents: CGPreflightPostEventAccess(),
            preflightListenEventAccess: CGPreflightListenEventAccess(),
            iohidListenAccess: IOHIDListenAccess(rawValue: Int(IOHIDCheckAccess(kIOHIDRequestTypeListenEvent).rawValue)))
    }

    private static func liveRequestPermission(_ request: MainPagePermissionRequest) async -> String? {
        switch request {
        case .microphone:
            if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .audio)
            }
            return nil
        case .accessibility:
            if !AXIsProcessTrusted() {
                _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            }
            _ = CGRequestListenEventAccess()
            _ = CGRequestPostEventAccess()
            try? await Task.sleep(for: .milliseconds(750))
            guard !Task.isCancelled else { return nil }
            let snapshot = livePermissions()
            let pane = PermissionGuidance.paneToOpen(accessibilityTrusted: snapshot.accessibility,
                postEventAccess: snapshot.postEvents, listenEventAccess: snapshot.listenEvents)
            if let url = pane?.settingsURL { NSWorkspace.shared.open(url) }
            return PermissionGuidance.statusMessage(for: pane)
        case .inputMonitoring:
            // One explicit request-access attempt can register a never-asked Echo; the Boolean
            // return is not the user's decision, so re-read instead of trusting it.
            _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
            guard !Task.isCancelled else { return nil }
            let access = livePermissions().inputMonitoring
            return PermissionGuidance.inputMonitoringStep(access: access).statusMessage
        }
    }

    private static func liveOutputTest(token: String) -> OutputTestReport {
        let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
        let snapshot = livePermissions()
        EchoLogger.log("output_test begin token=\(token) frontmost=\(frontmost) ax=\(snapshot.accessibility) post=\(snapshot.postEvents) listen=\(snapshot.listenEvents)")
        // Types the token through the no-clipboard path; the report reads no pasteboard.
        return OutputTestReportBuilder.make(token: token, frontmost: frontmost,
            permissions: snapshot, result: TextPaster.insertAtCursor(token))
    }

    private static func liveDiagnostics() -> String {
        let snapshot = livePermissions()
        let binding = AppConfig.loadForDisplay()?.dictationShortcut.effective ?? .rightOption
        var lines = [AppConfig.load() != nil ? "PASS config found" : "FAIL config missing",
            "INFO microphone status=\(snapshot.microphone.displayText)",
            "INFO accessibility trusted=\(snapshot.accessibility)", "INFO post-event access=\(snapshot.postEvents)",
            "INFO listen-event access=\(snapshot.listenEvents)"]
        let monitor = GlobalShortcutMonitor(shortcut: binding, onKeyDown: {}, onKeyUp: {})
        _ = monitor.start()
        lines.append(HotkeyDiagnostics.text(binding: binding, backend: monitor.backendDescription,
                                            hasEventDrivenBackend: monitor.hasEventDrivenBackend))
        monitor.stop()
        let recorder = AudioRecorder()
        let started = recorder.start()
        usleep(180_000)
        let url = recorder.stop()
        if started, let url {
            let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
            lines.append(bytes > 0 ? "PASS audio capture probe bytes=\(bytes)" : "FAIL audio capture probe empty")
            try? FileManager.default.removeItem(at: url)
        } else { lines.append("FAIL audio capture probe start") }
        lines.append("INFO log file=\(EchoLogger.logFileURL.path)")
        let text = lines.joined(separator: "\n")
        EchoLogger.log("diagnostics_run \(lines.joined(separator: " | "))")
        return text
    }
}

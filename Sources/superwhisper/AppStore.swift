import Foundation

struct OutputTestReport: Equatable, Sendable {
    let diagnosticsText: String
    let method: String
}

enum AppEffect: Equatable {
    case startMonitoring
    case stopMonitoring
    case requestMicrophonePermission
    case requestAccessibilityPermission
    case requestInputMonitoringPermission
    case runDiagnostics
    case prepareOutputTest
    case executeOutputTest(token: String, delaySeconds: TimeInterval)
    case speakSelection(text: String)
    case validateConnection(ConnectionRequest)
    case login(LoginEffect)
    case clearHistory
    case copyHistoryText(TranscriptionHistoryEntry)
}

enum AppEvent {
    case refreshEnvironment(
        config: AppConfig?,
        microphonePermission: MicrophonePermission,
        accessibilityTrusted: Bool,
        postEventAccess: Bool,
        inputMonitoring: InputMonitoringAccess,
        isMonitoring: Bool,
        backendDescription: String,
        runtimeOverride: String?
    )
    case monitoringUpdated(isMonitoring: Bool, backendDescription: String)
    case monitoringStarting
    case hotkeyDownObserved
    case hotkeyUpObserved
    case runtimeOverrideUpdated(String?)
    case microphonePermissionRequestTapped
    case accessibilityPermissionRequestTapped
    case inputMonitoringPermissionRequestTapped
    case diagnosticsRequested
    case diagnosticsCompleted(String)
    case outputTestRequested
    case outputTestPrepared(token: String, delaySeconds: TimeInterval)
    case outputTestCompleted(OutputTestReport)
    case diagnosticsUpdated(String)
    case speakSelectionRequested(String)
    case setupDraftEdited(SetupDraft)
    case providerSettingsSaved(Result<AppConfig, ConfigPersistenceFailure>)
    case dictationShortcutChanged(Result<AppConfig, ConfigPersistenceFailure>)
    case savedSettingsObserved(AppConfig?, authContext: UUID?)
    case connectionTestRequested(UUID)
    case connectionTestCompleted(ConnectionIdentity, Result<ConnectionReceipt, ConnectionFailure>)
    case persistedConnectionRestored(ConnectionReceipt)
    case dictationControllerChanged(UUID?)
    case dictationUpdated(DictationUpdate)
    case connectionTestCancelled
    case connectionTestRetired(ConnectionIdentity)
    case advancedChanged(Bool)
    case loginStarted
    case loginPreferenceLoaded(Result<Bool?, LoginFailure>)
    case loginEnabledRequested(Bool)
    case loginRetryRequested
    case loginRefreshRequested
    case loginPreferencePersisted(LoginRequest, Result<Void, LoginFailure>)
    case loginOperationCompleted(LoginRequest, Result<LoginObservation, LoginFailure>)
    case loginRefreshCompleted(LoginQuery, Result<LoginObservation, LoginFailure>)
    case mainTabChanged(MainTab)
    case historyLoaded(TranscriptionHistorySnapshot)
    case historyClearRequested
    /// `completedAt` is sampled by the runtime after `clearAll` returns. It is the
    /// reducer-owned ordering marker that stops a late dictation terminal from
    /// resurrecting entries the successful clear already removed (M3-001).
    case historyCleared(Result<Void, HistoryStoreFailure>, completedAt: Date)
    case historyCopyRequested(TranscriptionHistoryEntry)
    /// `nil` first value: the requested entry is no longer projected, so no pasteboard write
    /// happened and the completion still carries the failure status.
    case historyCopyCompleted(TranscriptionHistoryEntry?, Bool)
}

enum AppReducer {
    @discardableResult
    static func reduce(state: inout AppState, event: AppEvent) -> [AppEffect] {
        let effects = reduceEvent(state: &state, event: event)
        return effects + state.login.setupReadinessChanged(isComplete: state.setupReadiness.isSetupComplete).map(AppEffect.login)
    }

    private static func reduceEvent(state: inout AppState, event: AppEvent) -> [AppEffect] {
        switch event {
        case let .mainTabChanged(tab):
            state.selectedMainTab = tab
            return []
        case let .historyLoaded(snapshot):
            state.history.apply(snapshot)
            return []
        case .historyClearRequested:
            return [.clearHistory]
        case let .historyCleared(result, completedAt):
            state.history.completeClear(result, completedAt: completedAt)
            return []
        case let .historyCopyRequested(entry):
            return [.copyHistoryText(entry)]
        case let .historyCopyCompleted(_, succeeded):
            state.history.completeCopy(succeeded: succeeded)
            return []
        case .connectionTestCancelled:
            state.setup.cancelTest()
            return []
        case let .connectionTestRetired(identity):
            guard case let .testing(current) = state.setup.connection, current == identity else { return [] }
            state.setup.cancelTest()
            return []
        case let .advancedChanged(expanded):
            state.advancedIsExpanded = expanded
            return []
        case .loginStarted:
            return state.login.begin().map(AppEffect.login)
        case let .loginPreferenceLoaded(result):
            return state.login.loadPreference(result).map(AppEffect.login)
        case let .loginEnabledRequested(enabled):
            return state.login.requestEnabled(enabled).map(AppEffect.login)
        case .loginRetryRequested:
            return state.login.retry().map(AppEffect.login)
        case .loginRefreshRequested:
            return state.login.refresh().map(AppEffect.login)
        case let .loginPreferencePersisted(request, result):
            return state.login.completePersistence(request, result: result).map(AppEffect.login)
        case let .loginOperationCompleted(request, result):
            return state.login.completeOperation(request, result: result).map(AppEffect.login)
        case let .loginRefreshCompleted(query, result):
            return state.login.completeRefresh(query, result: result).map(AppEffect.login)
        case let .setupDraftEdited(draft):
            state.setup.edit(draft)
            return []
        case let .providerSettingsSaved(result):
            state.setup.savedSettings(result)
            if case .failure = result { state.setup.cancelTest() }
            if case let .success(config) = result {
                if state.config.map({ !$0.hasSameConnectionSettings(as: config) }) ?? true {
                    state.needsControllerReconfiguration = true
                }
                state.config = config.isReady ? config : nil
            }
            return []
        case let .dictationShortcutChanged(result):
            switch result {
            case let .failure(failure):
                state.dictationShortcutFailure = failure
            case let .success(config):
                // Lossless re-observation (SR4-W01): a shortcut save cannot change connection
                // settings, so a dirty draft and the Connected receipt must both survive.
                let previousBinding = state.setup.saved?.dictationShortcut.effective ?? .rightOption
                state.setup.observeShortcutSaved(config)
                state.dictationShortcutFailure = nil
                state.config = config.isReady ? config : nil
                // The reducer requests no restart for an unchanged binding (R-006/SD-007); a
                // capture-completion save forces the runtime rebuild itself (M2R3-001).
                if previousBinding != config.dictationShortcut.effective {
                    state.needsControllerReconfiguration = true
                }
                updateDerivedTexts(state: &state)
            }
            return []
        case let .savedSettingsObserved(config, context):
            if let old = state.setup.saved, let config {
                if !old.hasSameConnectionSettings(as: config)
                    || old.dictationShortcut.effective != config.dictationShortcut.effective {
                    state.needsControllerReconfiguration = true
                }
            } else if (state.setup.saved == nil) != (config == nil) {
                state.needsControllerReconfiguration = true
            }
            state.setup.observeSaved(config, authContext: context)
            state.config = config.flatMap { $0.isReady ? $0 : nil }
            return []
        case let .connectionTestRequested(requestID):
            guard let request = state.setup.beginTest(requestID: requestID) else { return [] }
            return [.validateConnection(request)]
        case let .connectionTestCompleted(identity, result):
            state.setup.completeTest(identity, result: result)
            return []
        case let .persistedConnectionRestored(receipt):
            state.setup.restoreConnection(receipt)
            return []
        case let .dictationControllerChanged(generation):
            state.dictation.replaceController(generation)
            state.needsControllerReconfiguration = false
            return []
        case let .dictationUpdated(update):
            state.dictation.accept(update)
            // Fold only the accepted terminal update; the projection's id check keeps replay idempotent.
            if state.dictation.latest == update, case let .output(_, history) = update.outcome {
                state.history.record(history)
            }
            return []
        case let .refreshEnvironment(
            config,
            microphonePermission,
            accessibilityTrusted,
            postEventAccess,
            inputMonitoring,
            isMonitoring,
            backendDescription,
            runtimeOverride
        ):
            let permissionsUpgraded = (!state.accessibilityTrusted && accessibilityTrusted)
                || (!state.listenEventAccess && inputMonitoring == .granted)
            let wasMonitoring = state.isMonitoring
            state.config = config
            state.microphonePermission = microphonePermission
            state.accessibilityTrusted = accessibilityTrusted
            state.postEventAccess = postEventAccess
            state.inputMonitoringAccess = inputMonitoring
            state.isMonitoring = isMonitoring
            state.hotkeyBackendDescription = backendDescription
            state.runtimeOverride = runtimeOverride
            updateDerivedTexts(state: &state)
            // A grant made in System Settings should upgrade an existing polling fallback
            // to the event-driven backend on the next refresh, without a relaunch.
            if permissionsUpgraded, wasMonitoring {
                state.needsControllerReconfiguration = true
            }

            let monitoringAction = AppBehavior.monitoringAction(
                hasConfig: state.config != nil,
                microphonePermission: state.microphonePermission,
                isMonitoring: state.isMonitoring
            )

            state.monitoringIsPending = monitoringAction == .start
            return effects(for: monitoringAction)
        case .monitoringStarting:
            state.monitoringIsPending = true
            state.isMonitoring = false
            return []
        case let .monitoringUpdated(isMonitoring, backendDescription):
            state.monitoringIsPending = false
            state.isMonitoring = isMonitoring
            state.hotkeyBackendDescription = backendDescription
            updateDerivedTexts(state: &state)
            return []
        case .hotkeyDownObserved:
            state.hotkeyDownCount += 1
            updateDerivedTexts(state: &state)
            return []
        case .hotkeyUpObserved:
            state.hotkeyUpCount += 1
            updateDerivedTexts(state: &state)
            return []
        case let .runtimeOverrideUpdated(runtimeOverride):
            state.runtimeOverride = runtimeOverride
            updateDerivedTexts(state: &state)
            return []
        case .microphonePermissionRequestTapped:
            return [.requestMicrophonePermission]
        case .accessibilityPermissionRequestTapped:
            return [.requestAccessibilityPermission]
        case .inputMonitoringPermissionRequestTapped:
            return [.requestInputMonitoringPermission]
        case .diagnosticsRequested:
            return [.runDiagnostics]
        case let .diagnosticsCompleted(text):
            state.diagnosticsText = text
            state.runtimeOverride = "Status: diagnostics completed"
            updateDerivedTexts(state: &state)
            return []
        case .outputTestRequested:
            return [.prepareOutputTest]
        case let .outputTestPrepared(token, delaySeconds):
            state.diagnosticsText = "OUTPUT TEST scheduled token=\(token)\nINFO switch to target app now; test will run in \(delaySeconds)s"
            state.runtimeOverride = "Status: output test scheduled - switch to target app now"
            updateDerivedTexts(state: &state)
            return [.executeOutputTest(token: token, delaySeconds: delaySeconds)]
        case let .outputTestCompleted(report):
            state.diagnosticsText = report.diagnosticsText
            state.runtimeOverride = "Status: output test ran (\(report.method))"
            updateDerivedTexts(state: &state)
            return []
        case let .diagnosticsUpdated(text):
            state.diagnosticsText = text
            return []
        case let .speakSelectionRequested(text):
            // Empty selection is a no-op trigger: report in the window status,
            // never silently (R9), and emit no effect.
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                state.runtimeOverride = "Status: nothing selected to speak"
                updateDerivedTexts(state: &state)
                return []
            }
            return [.speakSelection(text: trimmed)]
        }
    }

    private static func effects(for action: MonitoringAction) -> [AppEffect] {
        switch action {
        case .start:
            return [.startMonitoring]
        case .stop:
            return [.stopMonitoring]
        case .keep:
            return []
        }
    }

    private static func updateDerivedTexts(state: inout AppState) {
        let snapshot = AppRefreshSnapshot(
            hasConfig: state.config != nil,
            microphonePermission: state.microphonePermission,
            accessibilityTrusted: state.accessibilityTrusted,
            postEventAccess: state.postEventAccess,
            inputMonitoringAccess: state.inputMonitoringAccess,
            hotkeyDownCount: state.hotkeyDownCount,
            hotkeyUpCount: state.hotkeyUpCount,
            hotkeyBackendDescription: state.hotkeyBackendDescription,
            isMonitoring: state.isMonitoring
        )

        state.permissionText = AppBehavior.permissionText(for: snapshot)
        state.runtimeText = AppBehavior.runtimeText(for: snapshot, runtimeOverride: state.runtimeOverride,
                                                    shortcut: state.savedDictationShortcut.effective)
    }
}

@MainActor
final class AppStore {
    private(set) var state: AppState

    init(initialState: AppState = AppState()) {
        self.state = initialState
    }

    @discardableResult
    func send(_ event: AppEvent) -> [AppEffect] {
        AppReducer.reduce(state: &state, event: event)
    }
}

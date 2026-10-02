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
}

enum AppEvent {
    case refreshEnvironment(
        config: AppConfig?,
        microphonePermission: MicrophonePermission,
        accessibilityTrusted: Bool,
        postEventAccess: Bool,
        listenEventAccess: Bool,
        isMonitoring: Bool,
        backendDescription: String,
        runtimeOverride: String?
    )
    case monitoringUpdated(isMonitoring: Bool, backendDescription: String)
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
}

enum AppReducer {
    @discardableResult
    static func reduce(state: inout AppState, event: AppEvent) -> [AppEffect] {
        switch event {
        case let .refreshEnvironment(
            config,
            microphonePermission,
            accessibilityTrusted,
            postEventAccess,
            listenEventAccess,
            isMonitoring,
            backendDescription,
            runtimeOverride
        ):
            state.config = config
            state.microphonePermission = microphonePermission
            state.accessibilityTrusted = accessibilityTrusted
            state.postEventAccess = postEventAccess
            state.listenEventAccess = listenEventAccess
            state.isMonitoring = isMonitoring
            state.hotkeyBackendDescription = backendDescription
            state.runtimeOverride = runtimeOverride
            updateDerivedTexts(state: &state)

            let monitoringAction = AppBehavior.monitoringAction(
                hasConfig: state.config != nil,
                microphonePermission: state.microphonePermission,
                isMonitoring: state.isMonitoring
            )

            return effects(for: monitoringAction)
        case let .monitoringUpdated(isMonitoring, backendDescription):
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
            listenEventAccess: state.listenEventAccess,
            hotkeyDownCount: state.hotkeyDownCount,
            hotkeyUpCount: state.hotkeyUpCount,
            hotkeyBackendDescription: state.hotkeyBackendDescription,
            isMonitoring: state.isMonitoring
        )

        state.permissionText = AppBehavior.permissionText(for: snapshot)
        state.runtimeText = AppBehavior.runtimeText(for: snapshot, runtimeOverride: state.runtimeOverride)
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

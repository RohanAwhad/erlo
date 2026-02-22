import Foundation

enum AppEffect: Equatable {
    case startMonitoring
    case stopMonitoring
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
    case diagnosticsUpdated(String)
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
        case let .diagnosticsUpdated(text):
            state.diagnosticsText = text
            return []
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

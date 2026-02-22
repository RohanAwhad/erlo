import XCTest

@testable import Echo

final class AppBehaviorTests: XCTestCase {
    func testGivenMissingConfigWhenMonitoringActionEvaluatedThenKeep() {
        let action = AppBehavior.monitoringAction(
            hasConfig: false,
            microphonePermission: .granted,
            isMonitoring: false
        )

        XCTAssertEqual(action, .keep)
    }

    func testGivenConfigAndMicGrantedWhenMonitoringActionEvaluatedThenStart() {
        let action = AppBehavior.monitoringAction(
            hasConfig: true,
            microphonePermission: .granted,
            isMonitoring: false
        )

        XCTAssertEqual(action, .start)
    }

    func testGivenMicDeniedAndMonitorRunningWhenMonitoringActionEvaluatedThenStop() {
        let action = AppBehavior.monitoringAction(
            hasConfig: true,
            microphonePermission: .denied,
            isMonitoring: true
        )

        XCTAssertEqual(action, .stop)
    }

    func testGivenMissingConfigWhenRuntimeTextEvaluatedThenPromptSaveKey() {
        let text = AppBehavior.runtimeText(
            for: snapshot(hasConfig: false),
            runtimeOverride: nil
        )

        XCTAssertEqual(text, "Status: paste API key and click Save API Key")
    }

    func testGivenReadyAndAccessibilityMissingWhenRuntimeTextEvaluatedThenShowFallbackReady() {
        let text = AppBehavior.runtimeText(
            for: snapshot(
                hasConfig: true,
                microphonePermission: .granted,
                accessibilityTrusted: false,
                isMonitoring: true
            ),
            runtimeOverride: nil
        )

        XCTAssertEqual(text, "Status: ready (accessibility check shows missing; hotkey is active)")
    }

    func testGivenPermissionSnapshotWhenPermissionTextEvaluatedThenIncludeCountersAndBackend() {
        let text = AppBehavior.permissionText(
            for: snapshot(
                hasConfig: true,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                hotkeyDownCount: 5,
                hotkeyUpCount: 4,
                hotkeyBackendDescription: "eventTap,poll",
                isMonitoring: true
            )
        )

        XCTAssertEqual(
            text,
            "Permissions: microphone granted, accessibility granted, post-events granted, input monitoring required for hotkey (events down/up: 5/4, backend: eventTap,poll)"
        )
    }

    private func snapshot(
        hasConfig: Bool = true,
        microphonePermission: MicrophonePermission = .granted,
        accessibilityTrusted: Bool = true,
        postEventAccess: Bool = true,
        listenEventAccess: Bool = true,
        hotkeyDownCount: Int = 0,
        hotkeyUpCount: Int = 0,
        hotkeyBackendDescription: String = "none",
        isMonitoring: Bool = false
    ) -> AppRefreshSnapshot {
        AppRefreshSnapshot(
            hasConfig: hasConfig,
            microphonePermission: microphonePermission,
            accessibilityTrusted: accessibilityTrusted,
            postEventAccess: postEventAccess,
            listenEventAccess: listenEventAccess,
            hotkeyDownCount: hotkeyDownCount,
            hotkeyUpCount: hotkeyUpCount,
            hotkeyBackendDescription: hotkeyBackendDescription,
            isMonitoring: isMonitoring
        )
    }
}

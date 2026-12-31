import XCTest

@testable import Erlo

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
            "Permissions: microphone granted, accessibility granted, post-events granted, input monitoring granted (events down/up: 5/4, backend: eventTap,poll)"
        )
    }

    /// T-008: diagnostics say the step is required to complete setup (never hotkey-gating), and the
    /// hotkey-unavailable status text carries no Input Monitoring claim while still reflecting the
    /// config/microphone/monitoring state.
    func testPermissionTextStatesInputMonitoringRequiredToCompleteSetup() {
        let granted = AppBehavior.permissionText(for: snapshot(inputMonitoring: .granted))
        XCTAssertTrue(granted.contains("input monitoring granted"))

        for access in [InputMonitoringAccess.unknown, .denied] {
            let text = AppBehavior.permissionText(for: snapshot(
                inputMonitoring: access, hotkeyDownCount: 5, hotkeyUpCount: 4,
                hotkeyBackendDescription: "eventTap,poll"))
            XCTAssertTrue(text.contains("input monitoring required to complete setup"), text)
            XCTAssertFalse(text.localizedCaseInsensitiveContains("required for hotkey"), text)
            XCTAssertTrue(text.contains("events down/up: 5/4"), "counters are unchanged")
            XCTAssertTrue(text.contains("backend: eventTap,poll"), "the backend value is unchanged")
        }

        for accessibilityTrusted in [false, true] {
            let text = AppBehavior.runtimeText(
                for: snapshot(hasConfig: true, microphonePermission: .granted,
                              accessibilityTrusted: accessibilityTrusted, isMonitoring: false),
                runtimeOverride: nil)
            XCTAssertTrue(text.contains("global hotkey unavailable"), text)
            XCTAssertFalse(text.localizedCaseInsensitiveContains("input monitoring"), text)
            XCTAssertFalse(text.localizedCaseInsensitiveContains("hotkey requires"), text)
        }
        XCTAssertEqual(AppBehavior.runtimeText(for: snapshot(hasConfig: false, isMonitoring: false), runtimeOverride: nil),
                       "Status: paste API key and click Save API Key")
        XCTAssertEqual(AppBehavior.runtimeText(
            for: snapshot(microphonePermission: .denied, isMonitoring: false), runtimeOverride: nil),
            "Status: click Request Microphone")
    }

    private func snapshot(
        hasConfig: Bool = true,
        microphonePermission: MicrophonePermission = .granted,
        accessibilityTrusted: Bool = true,
        postEventAccess: Bool = true,
        inputMonitoring: InputMonitoringAccess = .granted,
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
            inputMonitoringAccess: inputMonitoring,
            hotkeyDownCount: hotkeyDownCount,
            hotkeyUpCount: hotkeyUpCount,
            hotkeyBackendDescription: hotkeyBackendDescription,
            isMonitoring: isMonitoring
        )
    }
}

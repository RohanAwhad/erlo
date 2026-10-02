import Foundation
import XCTest

@testable import Echo

@MainActor
final class AppStoreFlowTests: XCTestCase {
    func testGivenConfigAndMicGrantedWhenRefreshThenEmitStartMonitoringEffect() {
        let store = AppStore()

        let effects = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                listenEventAccess: true,
                isMonitoring: false,
                backendDescription: "none",
                runtimeOverride: nil
            )
        )

        XCTAssertEqual(effects, [.startMonitoring])
    }

    func testGivenMonitoringAndConfigMissingWhenRefreshThenEmitStopMonitoringEffect() {
        let store = AppStore()

        let effects = store.send(
            .refreshEnvironment(
                config: nil,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                listenEventAccess: true,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: nil
            )
        )

        XCTAssertEqual(effects, [.stopMonitoring])
    }

    func testGivenReadyEnvironmentWhenMonitoringUpdatedThenRuntimeShowsReady() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                listenEventAccess: true,
                isMonitoring: false,
                backendDescription: "none",
                runtimeOverride: nil
            )
        )

        let effects = store.send(.monitoringUpdated(isMonitoring: true, backendDescription: "eventTap,poll"))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.runtimeText, "Status: ready - hold right option")
    }

    func testGivenRuntimeOverrideWhenRefreshThenOverrideWins() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                listenEventAccess: true,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: "Status: transcribing..."
            )
        )

        XCTAssertEqual(store.state.runtimeText, "Status: transcribing...")
    }

    func testGivenRuntimeOverrideEventWhenSentThenTextUpdatesWithoutEffects() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                listenEventAccess: true,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: nil
            )
        )

        let effects = store.send(.runtimeOverrideUpdated("Status: transcribing..."))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.runtimeText, "Status: transcribing...")
    }

    func testGivenHotkeyEventsWhenObservedThenCountsAndFallbackTextUpdate() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: false,
                postEventAccess: false,
                listenEventAccess: false,
                isMonitoring: true,
                backendDescription: "poll",
                runtimeOverride: nil
            )
        )

        _ = store.send(.hotkeyDownObserved)
        _ = store.send(.hotkeyUpObserved)

        XCTAssertEqual(store.state.hotkeyDownCount, 1)
        XCTAssertEqual(store.state.hotkeyUpCount, 1)
        XCTAssertTrue(store.state.permissionText.contains("fallback active"))
        XCTAssertTrue(store.state.permissionText.contains("events down/up: 1/1"))
    }

    func testGivenMicrophoneRequestEventWhenSentThenEmitPermissionEffect() {
        let store = AppStore()

        let effects = store.send(.microphonePermissionRequestTapped)

        XCTAssertEqual(effects, [.requestMicrophonePermission])
    }

    func testGivenAccessibilityRequestEventWhenSentThenEmitPermissionEffect() {
        let store = AppStore()

        let effects = store.send(.accessibilityPermissionRequestTapped)

        XCTAssertEqual(effects, [.requestAccessibilityPermission])
    }

    func testGivenInputMonitoringRequestEventWhenSentThenEmitPermissionEffect() {
        let store = AppStore()

        let effects = store.send(.inputMonitoringPermissionRequestTapped)

        XCTAssertEqual(effects, [.requestInputMonitoringPermission])
    }

    func testGivenDiagnosticsRequestedWhenSentThenEmitRunDiagnosticsEffect() {
        let store = AppStore()

        let effects = store.send(.diagnosticsRequested)

        XCTAssertEqual(effects, [.runDiagnostics])
    }

    func testGivenDiagnosticsCompletedWhenSentThenUpdateDiagnosticsAndRuntime() {
        let store = seededReadyStore()

        let effects = store.send(.diagnosticsCompleted("PASS diagnostics"))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.diagnosticsText, "PASS diagnostics")
        XCTAssertEqual(store.state.runtimeText, "Status: diagnostics completed")
    }

    func testGivenOutputTestRequestedWhenSentThenEmitPrepareEffect() {
        let store = AppStore()

        let effects = store.send(.outputTestRequested)

        XCTAssertEqual(effects, [.prepareOutputTest])
    }

    func testGivenOutputTestPreparedWhenSentThenUpdateStateAndEmitExecuteEffect() {
        let store = seededReadyStore()

        let effects = store.send(.outputTestPrepared(token: "echo-output-test-42", delaySeconds: 2.5))

        XCTAssertEqual(
            effects,
            [.executeOutputTest(token: "echo-output-test-42", delaySeconds: 2.5)]
        )
        XCTAssertEqual(store.state.runtimeText, "Status: output test scheduled - switch to target app now")
        XCTAssertTrue(store.state.diagnosticsText.contains("OUTPUT TEST scheduled token=echo-output-test-42"))
    }

    func testGivenOutputTestCompletedWhenSentThenUpdateDiagnosticsAndRuntime() {
        let store = seededReadyStore()
        let report = OutputTestReport(
            diagnosticsText: "OUTPUT TEST token=echo-output-test-42\nINFO method=unicode",
            method: "unicode"
        )

        let effects = store.send(.outputTestCompleted(report))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.diagnosticsText, report.diagnosticsText)
        XCTAssertEqual(store.state.runtimeText, "Status: output test ran (unicode)")
    }

    func testGivenNonEmptySelectionWhenSpeakRequestedThenEmitSpeakEffect() {
        let store = AppStore()

        let effects = store.send(.speakSelectionRequested("  Summarize this passage.  "))

        XCTAssertEqual(effects, [.speakSelection(text: "Summarize this passage.")])
    }

    func testGivenEmptySelectionWhenSpeakRequestedThenNoEffectAndStatusShown() {
        let store = seededReadyStore()

        let effects = store.send(.speakSelectionRequested("   \n "))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.runtimeText, "Status: nothing selected to speak")
    }

    private func seededReadyStore() -> AppStore {
        let store = AppStore()
        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                listenEventAccess: true,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: nil
            )
        )
        return store
    }

    private var testConfig: AppConfig {
        AppConfig(
            apiKey: "test-api-key",
            model: "test-model",
            endpoint: URL(string: "https://example.test/v1/audio/transcriptions")!
        )
    }
}

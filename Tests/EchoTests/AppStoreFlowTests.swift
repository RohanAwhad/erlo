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

    private var testConfig: AppConfig {
        AppConfig(
            apiKey: "test-api-key",
            model: "test-model",
            endpoint: URL(string: "https://example.test/v1/audio/transcriptions")!
        )
    }
}

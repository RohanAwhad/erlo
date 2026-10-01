import XCTest

@testable import Echo

final class PermissionGuidanceTests: XCTestCase {
    func testGivenAccessibilityMissingWhenResolvingPaneThenAccessibilityPane() {
        let pane = PermissionGuidance.paneToOpen(
            accessibilityTrusted: false,
            postEventAccess: false,
            listenEventAccess: false
        )

        XCTAssertEqual(pane, .accessibility)
    }

    /// The post-rebuild state: Accessibility looks granted but PostEvent is orphaned.
    /// This is the case the Request Accessibility button used to silently ignore.
    func testGivenOnlyPostEventsMissingWhenResolvingPaneThenAccessibilityPane() {
        let pane = PermissionGuidance.paneToOpen(
            accessibilityTrusted: true,
            postEventAccess: false,
            listenEventAccess: true
        )

        XCTAssertEqual(pane, .accessibility)
    }

    func testGivenOnlyInputMonitoringMissingWhenResolvingPaneThenInputMonitoringPane() {
        let pane = PermissionGuidance.paneToOpen(
            accessibilityTrusted: true,
            postEventAccess: true,
            listenEventAccess: false
        )

        XCTAssertEqual(pane, .inputMonitoring)
    }

    func testGivenEverythingGrantedWhenResolvingPaneThenNoPane() {
        let pane = PermissionGuidance.paneToOpen(
            accessibilityTrusted: true,
            postEventAccess: true,
            listenEventAccess: true
        )

        XCTAssertNil(pane)
    }

    func testStatusMessagesNameTheMissingFix() {
        XCTAssertEqual(
            PermissionGuidance.statusMessage(for: .accessibility),
            "Status: post-events missing - enable Echo in Accessibility, then relaunch"
        )
        XCTAssertEqual(
            PermissionGuidance.statusMessage(for: .inputMonitoring),
            "Status: enable Echo in Input Monitoring for a faster hotkey"
        )
        XCTAssertEqual(PermissionGuidance.statusMessage(for: nil), "Status: permissions granted")
    }

    func testSettingsURLsUseTheSystemPreferencesScheme() {
        XCTAssertEqual(
            PermissionPane.accessibility.settingsURL?.absoluteString,
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        )
        XCTAssertEqual(
            PermissionPane.inputMonitoring.settingsURL?.absoluteString,
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        )
    }
}

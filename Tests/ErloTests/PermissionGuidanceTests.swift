import XCTest

@testable import Erlo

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
            "Status: post-events missing - enable Erlo in Accessibility, then relaunch"
        )
        let inputMonitoringMessage = PermissionGuidance.statusMessage(for: .inputMonitoring)
        XCTAssertTrue(inputMonitoringMessage.contains("System Settings"))
        XCTAssertTrue(inputMonitoringMessage.contains("Privacy & Security"))
        XCTAssertTrue(inputMonitoringMessage.contains("Input Monitoring"))
        XCTAssertFalse(inputMonitoringMessage.localizedCaseInsensitiveContains("faster hotkey"))
        XCTAssertEqual(PermissionGuidance.statusMessage(for: nil), "Status: permissions granted")
    }

    /// T-001: the tri-state is derived once from the observed preflight + IOHID pair, and the
    /// Boolean is always the derived one, so no construction shape can disagree with it.
    func testInputMonitoringTriStateDerivationIsStructurallyConsistent() {
        for iohid in [IOHIDListenAccess.unknown, .denied, .granted] {
            let permissions = MainPagePermissions(microphone: .granted, accessibility: true,
                                                  postEvents: true, preflightListenEventAccess: true,
                                                  iohidListenAccess: iohid)
            XCTAssertEqual(permissions.inputMonitoring, .granted, "a true preflight is the only granted path")
            XCTAssertTrue(permissions.listenEvents)
        }
        XCTAssertEqual(InputMonitoringAccess(preflightGranted: false, iohidListenAccess: .denied), .denied)
        XCTAssertEqual(InputMonitoringAccess(preflightGranted: false, iohidListenAccess: .unknown), .unknown)
        XCTAssertEqual(InputMonitoringAccess(preflightGranted: false, iohidListenAccess: .granted), .unknown,
                       "a false preflight is never rendered as granted")

        for preflight in [false, true] {
            for iohid in [IOHIDListenAccess.unknown, .denied, .granted] {
                let permissions = MainPagePermissions(microphone: .notRequested, accessibility: false,
                                                      postEvents: false, preflightListenEventAccess: preflight,
                                                      iohidListenAccess: iohid)
                XCTAssertEqual(permissions.inputMonitoring,
                               InputMonitoringAccess(preflightGranted: preflight, iohidListenAccess: iohid))
                XCTAssertEqual(permissions.listenEvents, permissions.inputMonitoring == .granted,
                               "preflight=\(preflight) iohid=\(iohid)")
            }
        }

        XCTAssertEqual(IOHIDListenAccess(rawValue: 0), .granted)
        XCTAssertEqual(IOHIDListenAccess(rawValue: 1), .denied)
        XCTAssertEqual(IOHIDListenAccess(rawValue: 2), .unknown)
        XCTAssertEqual(IOHIDListenAccess(rawValue: 99), .unknown, "an unrecognized raw value is unknown")

        let defaultState = AppState()
        XCTAssertEqual(defaultState.inputMonitoringAccess, .unknown)
        XCTAssertFalse(defaultState.listenEventAccess)
    }

    /// T-002: every state carries the exact remaining action, the explicit System Settings route
    /// and the preserved fallback explanation; no state calls the step optional or hotkey-gating.
    func testInputMonitoringStepCopyIsStateSpecific() {
        let grantedStep = PermissionGuidance.inputMonitoringStep(access: .granted)
        let grantedDetail = PermissionGuidance.inputMonitoringDetail(access: .granted)
        XCTAssertNil(grantedStep.pane)
        XCTAssertTrue(grantedStep.statusMessage.localizedCaseInsensitiveContains("granted"))
        XCTAssertTrue(grantedDetail.localizedCaseInsensitiveContains("granted"))

        let deniedStep = PermissionGuidance.inputMonitoringStep(access: .denied)
        let deniedDetail = PermissionGuidance.inputMonitoringDetail(access: .denied)
        XCTAssertNil(deniedStep.pane)
        XCTAssertFalse(deniedStep.statusMessage.isEmpty)
        for fragment in ["Erlo appears in the Input Monitoring list with its switch off",
                         "still asking", "Open System Settings", "System Settings", "Privacy & Security",
                         "Input Monitoring", "turn Erlo on", "remove Erlo", "Erlo.app",
                         "quit and reopen Erlo", "polling fallback"] {
            XCTAssertTrue(deniedDetail.contains(fragment), "denied copy is missing \(fragment)")
        }

        let unknownStep = PermissionGuidance.inputMonitoringStep(access: .unknown)
        let unknownDetail = PermissionGuidance.inputMonitoringDetail(access: .unknown)
        XCTAssertNil(unknownStep.pane)
        XCTAssertFalse(unknownStep.statusMessage.isEmpty)
        for fragment in ["required to complete setup", "Grant", "Keystroke Receiving", "System Settings",
                         "Privacy & Security", "Input Monitoring", "click +", "Applications",
                         "quit and reopen Erlo", "polling fallback"] {
            XCTAssertTrue(unknownDetail.contains(fragment), "unknown copy is missing \(fragment)")
        }
        XCTAssertFalse(unknownDetail.contains("Erlo appears in the Input Monitoring list"),
                       "unknown never asserts a present-tense listed row")
        XCTAssertFalse(unknownDetail.contains("with its switch off"))

        for copy in [grantedDetail, deniedDetail, unknownDetail, grantedStep.statusMessage,
                     deniedStep.statusMessage, unknownStep.statusMessage] {
            XCTAssertFalse(copy.localizedCaseInsensitiveContains("optional"), copy)
            XCTAssertFalse(copy.localizedCaseInsensitiveContains("faster hotkey"), copy)
            XCTAssertFalse(copy.localizedCaseInsensitiveContains("required for the hotkey"), copy)
        }
        XCTAssertFalse(deniedStep.statusMessage.localizedCaseInsensitiveContains("granted"),
                       "a non-granted status never claims granted")
        XCTAssertFalse(unknownStep.statusMessage.localizedCaseInsensitiveContains("granted"))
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

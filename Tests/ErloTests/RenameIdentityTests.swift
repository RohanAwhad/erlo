import Foundation
import XCTest

@testable import Erlo

final class RenameIdentityTests: OfflineTestCase {
    private func text(_ path: String) throws -> String {
        try String(contentsOf: TestPaths.worktreeRoot.appendingPathComponent(path), encoding: .utf8)
    }

    private func assertOrder(_ haystack: String, _ first: String, before second: String,
                             file: StaticString = #filePath, line: UInt = #line) throws {
        let firstRange = try XCTUnwrap(haystack.range(of: first), "missing \(first)", file: file, line: line)
        let secondRange = try XCTUnwrap(haystack.range(of: second), "missing \(second)", file: file, line: line)
        XCTAssertLessThan(firstRange.lowerBound, secondRange.lowerBound,
                          "\(first) must precede \(second)", file: file, line: line)
    }

    func testPackageDeclaresErloProductTargetAndPaths() throws {
        let package = try text("Package.swift")
        XCTAssertTrue(package.contains("name: \"Erlo\""))
        XCTAssertTrue(package.contains(".executable(name: \"Erlo\", targets: [\"Erlo\"])"))
        XCTAssertTrue(package.contains("path: \"Sources/erlo\""))
        XCTAssertTrue(package.contains("name: \"ErloTests\""))
        XCTAssertTrue(package.contains("dependencies: [\"Erlo\"]"))
        XCTAssertTrue(package.contains("path: \"Tests/ErloTests\""))
        XCTAssertFalse(package.contains("Echo"))
        XCTAssertFalse(package.contains("superwhisper"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: TestPaths.worktreeRoot.appendingPathComponent("Sources/erlo").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: TestPaths.worktreeRoot.appendingPathComponent("Tests/ErloTests").path))
    }

    func testInstallerUsesErloBundleCopyAndServices() throws {
        let install = try text("scripts/install_app.sh")
        XCTAssertTrue(install.contains("APP_NAME=\"Erlo\""))
        XCTAssertTrue(install.contains("APP_EXECUTABLE_NAME=\"${APP_NAME}\""))
        XCTAssertTrue(install.contains("CONFIG_DIR=\"$HOME/Library/Application Support/Erlo\""))
        XCTAssertTrue(install.contains("APP_DIR=\"$HOME/Applications/${APP_NAME}.app\""))
        XCTAssertTrue(install.contains("BUILD_OUTPUT_PATH=\"$ROOT_DIR/.build/release/Erlo\""))
        XCTAssertTrue(install.contains("Speak with Erlo"))
        XCTAssertFalse(install.contains("Speak with Echo"))
        XCTAssertTrue(install.contains("Erlo needs microphone access for hold-to-talk transcription."))
        XCTAssertTrue(install.contains("<key>NSPortName</key>\n      <string>${APP_NAME}</string>"))
        XCTAssertTrue(install.contains("<key>NSMessage</key>\n      <string>speakSelection</string>"))
        XCTAssertTrue(install.contains("ERLO_SIGNING_IDENTITY"))
        XCTAssertTrue(install.contains("Apple Development"))
        XCTAssertTrue(install.contains("codesign --force --deep --sign - --identifier \"$APP_BUNDLE_ID\" \"$APP_DIR\""))
        // Reloading an agent after `unload -w` must clear the durable Disabled
        // override, otherwise the enabled retargeted job never runs at next login.
        XCTAssertTrue(install.contains("launchctl load -w \"$LAUNCH_AGENT_PLIST\""))
        XCTAssertFalse(install.contains("launchctl load \"$LAUNCH_AGENT_PLIST\""))
        XCTAssertTrue(install.contains("launchctl unload -w \"$LAUNCH_AGENT_PLIST\""))
        // The disabled-services query status is captured before parsing so a failed
        // launchctl query is an honest abort, not an implicit enabled/true flip.
        XCTAssertTrue(install.contains("if ! disabled_output=\"$(launchctl print-disabled \"gui/$(id -u)\" 2>/dev/null)\"; then"))
        XCTAssertFalse(install.contains("override=\"$(launchctl print-disabled"))
        XCTAssertTrue(install.contains("<key>CFBundleIdentifier</key>\n  <string>${APP_BUNDLE_ID}</string>"))
        XCTAssertTrue(install.contains("<key>CFBundleDisplayName</key>\n  <string>${APP_NAME}</string>"))
        XCTAssertTrue(install.contains("<key>CFBundleExecutable</key>\n  <string>${APP_EXECUTABLE_NAME}</string>"))
        XCTAssertTrue(install.contains("<key>CFBundleName</key>\n  <string>${APP_NAME}</string>"))
        // Bundle versions line up with the packager defaults.
        XCTAssertTrue(install.contains("<key>CFBundleShortVersionString</key>\n  <string>0.8.0</string>"))
        XCTAssertTrue(install.contains("<key>CFBundleVersion</key>\n  <string>11</string>"))
    }

    func testPackagerUsesErloNamesEnvAndSharedVersionBuild() throws {
        let packager = try text("scripts/package_release.sh")
        let install = try text("scripts/install_app.sh")
        XCTAssertTrue(packager.contains("APP_NAME=\"Erlo\""))
        XCTAssertTrue(packager.contains("VERSION=\"${ERLO_VERSION:-0.8.0}\""))
        XCTAssertTrue(packager.contains("BUILD=\"${ERLO_BUILD:-11}\""))
        XCTAssertTrue(packager.contains("ERLO_SIGNING_IDENTITY"))
        XCTAssertTrue(packager.contains("BUILD_OUTPUT_PATH=\"$ROOT_DIR/.build/release/Erlo\""))
        XCTAssertTrue(packager.contains("DMG_PATH=\"$DIST_DIR/${APP_NAME}-${VERSION}.dmg\""))
        XCTAssertTrue(packager.contains("-volname \"${APP_NAME} ${VERSION}\""))
        XCTAssertTrue(packager.contains("Speak with Erlo"))
        XCTAssertTrue(packager.contains("Erlo needs microphone access for hold-to-talk transcription."))
        XCTAssertTrue(packager.contains("<key>NSPortName</key>\n      <string>${APP_NAME}</string>"))
        XCTAssertTrue(packager.contains("<key>NSMessage</key>\n      <string>speakSelection</string>"))
        XCTAssertFalse(packager.contains("Speak with Echo"))
        XCTAssertFalse(packager.contains("dist/Echo-"))
        XCTAssertTrue(packager.contains("CFBundleShortVersionString"))
        XCTAssertTrue(packager.contains("CFBundleVersion"))
        // The install defaults and packager defaults are the same aligned pair.
        XCTAssertEqual(install.contains("<string>0.8.0</string>"), true)
        XCTAssertTrue(packager.contains("${ERLO_VERSION:-0.8.0}"))
        XCTAssertTrue(packager.contains("${ERLO_BUILD:-11}"))
        XCTAssertTrue(install.contains("ERLO_SIGNING_IDENTITY") && packager.contains("ERLO_SIGNING_IDENTITY"))
    }

    func testInstallerGuardsConfigAndCapturesLegacyIdentityBeforeMovingApp() throws {
        let install = try text("scripts/install_app.sh")
        XCTAssertTrue(install.contains("if [ -e \"$CONFIG_FILE\" ] || [ -e \"$LEGACY_CONFIG_FILE\" ]; then"))
        XCTAssertTrue(install.contains("STAMP=\"$(date +%Y%m%d-%H%M%S)-$$-${RANDOM:-0}\""))
        XCTAssertTrue(install.contains("Existing settings found; preserving them."))
        XCTAssertFalse(install.contains("write_atomic \"$LEGACY_CONFIG_FILE\""),
                       "the installer never writes the legacy config path")
        XCTAssertTrue(install.contains("verify_agent_plist \"$LAUNCH_AGENT_PLIST\" \"$LEGACY_APP_NAME\""))
        XCTAssertTrue(install.contains("cp -p \"$LAUNCH_AGENT_PLIST\" \"$LEGACY_AGENT_BACKUP\""))
        XCTAssertTrue(install.contains("$LEGACY_APP_DIR.legacy-$STAMP"))
        XCTAssertTrue(install.contains("verify_app \"$LEGACY_APP_DIR\" \"$LEGACY_APP_NAME\""))
        XCTAssertTrue(install.contains("write_launch_agent \"$APP_DIR\" true"))
        XCTAssertTrue(install.contains("Conflicting launch agent at $LAUNCH_AGENT_PLIST was not changed"))
        try assertOrder(install, "verify_agent_plist \"$LAUNCH_AGENT_PLIST\" \"$LEGACY_APP_NAME\"",
                        before: "mv \"$LEGACY_APP_DIR\" \"$LEGACY_APP_BACKUP\"")
        try assertOrder(install, "cp -p \"$LAUNCH_AGENT_PLIST\" \"$LEGACY_AGENT_BACKUP\"",
                        before: "mv \"$LEGACY_APP_DIR\" \"$LEGACY_APP_BACKUP\"")
        try assertOrder(install, "cp -p \"$LAUNCH_AGENT_PLIST\" \"$LEGACY_AGENT_BACKUP\"",
                        before: "cp \"$BUILD_OUTPUT_PATH\" \"$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME\"")
        try assertOrder(install, "write_launch_agent \"$APP_DIR\" false",
                        before: "echo \"Launch with Spotlight by searching '${APP_NAME}'.\"")
    }

    func testIOSProjectUsesErloNamesAndIdentifiers() throws {
        let project = try text("ios/project.yml")
        XCTAssertTrue(project.contains("name: Erlo"))
        XCTAssertTrue(project.contains("bundleIdPrefix: com.rohanawhad.erlo"))
        XCTAssertTrue(project.contains("  Erlo:\n"))
        XCTAssertTrue(project.contains("  ErloKeyboard:\n"))
        XCTAssertTrue(project.contains("      - path: Erlo\n"))
        XCTAssertTrue(project.contains("      - path: ErloKeyboard\n"))
        XCTAssertTrue(project.contains("CFBundleDisplayName: Erlo"))
        XCTAssertTrue(project.contains("PRODUCT_BUNDLE_IDENTIFIER: com.rohanawhad.erlo"))
        XCTAssertTrue(project.contains("PRODUCT_BUNDLE_IDENTIFIER: com.rohanawhad.erlo.keyboard"))
        XCTAssertTrue(project.contains("group.com.rohanawhad.erlo"))
        XCTAssertTrue(project.contains("              - erlo"))
        XCTAssertTrue(project.contains("path: Erlo/Erlo.entitlements"))
        XCTAssertTrue(project.contains("path: ErloKeyboard/ErloKeyboard.entitlements"))
        XCTAssertFalse(project.contains("Echo"))
        XCTAssertFalse(project.contains("com.rohanawhad.echo"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: TestPaths.worktreeRoot.appendingPathComponent("ios/Erlo/ErloApp.swift").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: TestPaths.worktreeRoot.appendingPathComponent("ios/ErloKeyboard/KeyboardViewController.swift").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: TestPaths.worktreeRoot.appendingPathComponent("ios/Echo").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: TestPaths.worktreeRoot.appendingPathComponent("ios/EchoKeyboard").path))
    }
}

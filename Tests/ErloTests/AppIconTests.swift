import AppKit
import XCTest

@testable import Erlo

final class AppIconTests: XCTestCase {
    func testEmberRibbonIconIsPackagedAndLoads() throws {
        let iconURL = TestPaths.worktreeRoot.appendingPathComponent("Sources/erlo/Resources/AppIcon.icns")
        let data = try Data(contentsOf: iconURL)
        XCTAssertEqual(String(data: data.prefix(4), encoding: .ascii), "icns")
        XCTAssertGreaterThan(data.count, 100_000)

        let image = try XCTUnwrap(ErloAppIcon.image)
        XCTAssertTrue(image.isValid)
        XCTAssertFalse(image.representations.isEmpty)
    }

    func testInstallAndReleaseBundlesDeclareTheIcon() throws {
        let install = try String(contentsOf: TestPaths.worktreeRoot.appendingPathComponent("scripts/install_app.sh"), encoding: .utf8)
        let packager = try String(contentsOf: TestPaths.worktreeRoot.appendingPathComponent("scripts/package_release.sh"), encoding: .utf8)
        for script in [install, packager] {
            XCTAssertTrue(script.contains("<key>CFBundleIconFile</key>\n  <string>AppIcon</string>"))
            XCTAssertTrue(script.contains("Sources/erlo/Resources/AppIcon.icns"))
            XCTAssertTrue(script.contains("Contents/Resources/AppIcon.icns"))
        }
    }
}

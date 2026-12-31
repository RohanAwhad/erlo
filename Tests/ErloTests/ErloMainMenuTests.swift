import AppKit
import XCTest

@testable import Erlo

/// Guards the Edit menu wiring: AppKit routes Cmd+V through a menu item key
/// equivalent, so a missing Edit menu silently breaks paste in text fields.
final class ErloMainMenuTests: XCTestCase {
    func testEditMenuBindsPasteToCommandVThroughResponderChain() {
        let editMenu = submenu(titled: "Edit", in: ErloMainMenu.make())
        XCTAssertNotNil(editMenu, "no Edit menu means Cmd+V has nothing to bind to")

        let paste = editMenu?.items.first { $0.title == "Paste" }
        XCTAssertEqual(paste?.keyEquivalent, "v")
        XCTAssertEqual(paste?.keyEquivalentModifierMask, .command)
        XCTAssertEqual(paste?.action, #selector(NSText.paste(_:)))
        XCTAssertNil(paste?.target, "Paste must dispatch through the responder chain")
    }

    func testEditMenuProvidesStandardClipboardCommands() {
        let editMenu = submenu(titled: "Edit", in: ErloMainMenu.make())
        let expected: [(title: String, key: String, action: Selector)] = [
            ("Cut", "x", #selector(NSText.cut(_:))),
            ("Copy", "c", #selector(NSText.copy(_:))),
            ("Paste", "v", #selector(NSText.paste(_:))),
            ("Select All", "a", #selector(NSText.selectAll(_:))),
        ]

        for expectation in expected {
            let item = editMenu?.items.first { $0.title == expectation.title }
            XCTAssertEqual(item?.keyEquivalent, expectation.key, expectation.title)
            XCTAssertEqual(item?.action, expectation.action, expectation.title)
            XCTAssertNil(item?.target, expectation.title)
        }
    }

    func testApplicationMenuProvidesQuitShortcut() {
        let appMenu = ErloMainMenu.make().items.first?.submenu
        let quit = appMenu?.items.first { $0.title == "Quit Erlo" }
        XCTAssertEqual(quit?.keyEquivalent, "q")
        XCTAssertEqual(quit?.action, #selector(NSApplication.terminate(_:)))
    }

    func testFileMenuBindsCloseToCommandWThroughResponderChain() {
        let fileMenu = submenu(titled: "File", in: ErloMainMenu.make())
        XCTAssertNotNil(fileMenu, "no File menu means Cmd-W has nothing to bind to")

        let close = fileMenu?.items.first { $0.title == "Close" }
        XCTAssertEqual(close?.keyEquivalent, "w")
        XCTAssertEqual(close?.keyEquivalentModifierMask, .command)
        XCTAssertEqual(close?.action, #selector(NSWindow.performClose(_:)))
        XCTAssertNil(close?.target, "Close must dispatch through the responder chain")
    }

    private func submenu(titled title: String, in menu: NSMenu) -> NSMenu? {
        menu.items.first { $0.submenu?.title == title }?.submenu
    }
}

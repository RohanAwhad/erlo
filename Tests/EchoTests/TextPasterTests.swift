import AppKit
import XCTest

@testable import Echo

final class TextPasterTests: XCTestCase {
    /// Without post-event access the synthetic keystrokes are dropped, so the
    /// result must not claim `unicode` or `cmdv_fallback` delivery.
    func testGivenNoPostEventAccessWhenPastingThenReportsClipboardOnly() {
        withSavedPasteboard {
            let text = "echo-clipboard-only-\(UUID().uuidString)"

            let result = TextPaster.pasteAtCursor(text, canPostEvents: false)

            XCTAssertEqual(result.method, .clipboardOnly)
            XCTAssertTrue(result.copiedToClipboard)
            XCTAssertEqual(NSPasteboard.general.string(forType: .string), text)
        }
    }

    func testOutputMethodRawValuesAreStableForDiagnostics() {
        XCTAssertEqual(TextPaster.OutputMethod.unicode.rawValue, "unicode")
        XCTAssertEqual(TextPaster.OutputMethod.commandV.rawValue, "cmdv_fallback")
        XCTAssertEqual(TextPaster.OutputMethod.clipboardOnly.rawValue, "clipboard_only")
    }

    /// Restores the clipboard so running the suite is not destructive.
    private func withSavedPasteboard(_ body: () -> Void) {
        let pasteboard = NSPasteboard.general
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            if let saved {
                pasteboard.setString(saved, forType: .string)
            }
        }

        body()
    }
}

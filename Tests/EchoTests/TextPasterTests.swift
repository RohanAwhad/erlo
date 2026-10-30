import XCTest

@testable import Echo

final class TextPasterTests: OfflineTestCase {
    func testGivenNoPostEventAccessWhenPastingThenReportsClipboardOnly() {
        let text = "echo-clipboard-only-\(UUID().uuidString)"
        let sink = OutputSink()

        let result = TextPaster.pasteAtCursor(text, dependencies: sink.dependencies(canPostEvents: false))

        XCTAssertEqual(result.method, .clipboardOnly)
        XCTAssertTrue(result.copiedToClipboard)
        XCTAssertEqual(sink.clipboard, text)
        XCTAssertEqual(sink.calls, ["preflight", "context", "copy"])
    }

    func testUnicodeDeliveryCopiesFirstAndDoesNotSendCommandV() {
        let sink = OutputSink()
        sink.canType = true
        let result = TextPaster.pasteAtCursor("hello", dependencies: sink.dependencies())

        XCTAssertEqual(result.method, .unicode)
        XCTAssertTrue(result.copiedToClipboard)
        XCTAssertEqual(sink.typedTexts, ["hello"])
        XCTAssertEqual(sink.clipboard, "hello")
        XCTAssertEqual(sink.calls, ["preflight", "context", "copy", "type"])
    }

    func testFailedUnicodeUsesCommandVAfterCopying() {
        let sink = OutputSink()
        sink.canCommandV = true
        let result = TextPaster.pasteAtCursor("fallback", dependencies: sink.dependencies())

        XCTAssertEqual(result.method, .commandV)
        XCTAssertTrue(result.copiedToClipboard)
        XCTAssertEqual(sink.clipboard, "fallback")
        XCTAssertEqual(sink.calls, ["preflight", "context", "copy", "type", "cmdv"])
    }

    func testFailedEventOutputAndClipboardWriteRemainHonest() {
        let sink = OutputSink()
        sink.canCopy = false
        let result = TextPaster.pasteAtCursor("hello", dependencies: sink.dependencies())

        XCTAssertEqual(result.method, .clipboardOnly)
        XCTAssertFalse(result.copiedToClipboard)
        XCTAssertNil(sink.clipboard)
        XCTAssertEqual(sink.calls, ["preflight", "context", "copy", "type", "cmdv"])
    }

    func testOutputMethodRawValuesAreStableForDiagnostics() {
        XCTAssertEqual(TextPaster.OutputMethod.unicode.rawValue, "unicode")
        XCTAssertEqual(TextPaster.OutputMethod.commandV.rawValue, "cmdv_fallback")
        XCTAssertEqual(TextPaster.OutputMethod.clipboardOnly.rawValue, "clipboard_only")
    }
}

private final class OutputSink {
    var clipboard: String?
    var calls: [String] = []
    var typedTexts: [String] = []
    var canCopy = true
    var canType = false
    var canCommandV = false

    func dependencies(canPostEvents: Bool = true) -> TextPaster.Dependencies {
        TextPaster.Dependencies(
            canPostEvents: {
                self.calls.append("preflight")
                return canPostEvents
            },
            copy: { text in
                self.calls.append("copy")
                if self.canCopy { self.clipboard = text }
                return self.canCopy
            },
            type: { text in
                self.calls.append("type")
                self.typedTexts.append(text)
                return self.canType
            },
            commandV: {
                self.calls.append("cmdv")
                return self.canCommandV
            },
            context: {
                self.calls.append("context")
                return "offline-fixture"
            }
        )
    }
}

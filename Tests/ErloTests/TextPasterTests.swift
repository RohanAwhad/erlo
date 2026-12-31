import XCTest

@testable import Erlo

final class TextPasterTests: OfflineTestCase {
    func testGivenNoPostEventAccessWhenPastingThenReportsClipboardOnly() {
        let text = "erlo-no-post-event-\(UUID().uuidString)"
        let sink = OutputSink()

        let result = TextPaster.insertAtCursor(text, dependencies: sink.dependencies(canPostEvents: false))

        XCTAssertEqual(result, .notInserted(.postEventAccessMissing))
        XCTAssertEqual(result.logValue, "insertion_unavailable:post_event_access_missing")
        XCTAssertEqual(sink.calls, ["preflight", "context"])
        XCTAssertTrue(sink.typedTexts.isEmpty, "no PostEvent access must never attempt typing")
        XCTAssertEqual(OutputSink.dependencyLabels, ["canPostEvents", "context", "type"],
                       "the copy/Cmd+V clipboard dependencies no longer exist")
    }

    func testUnicodeDeliveryCopiesFirstAndDoesNotSendCommandV() {
        let sink = OutputSink()
        sink.canType = true
        let result = TextPaster.insertAtCursor("hello", dependencies: sink.dependencies())

        XCTAssertEqual(result, .inserted)
        XCTAssertEqual(result.logValue, "inserted")
        XCTAssertEqual(sink.typedTexts, ["hello"])
        XCTAssertEqual(sink.calls, ["preflight", "context", "type"])
        XCTAssertEqual(OutputSink.dependencyLabels, ["canPostEvents", "context", "type"],
                       "delivery has no clipboard copy dependency")
    }

    func testFailedUnicodeUsesCommandVAfterCopying() {
        let sink = OutputSink()
        let result = TextPaster.insertAtCursor("fallback", dependencies: sink.dependencies())

        XCTAssertEqual(result, .notInserted(.typingFailed))
        XCTAssertEqual(sink.typedTexts, ["fallback"])
        XCTAssertEqual(sink.calls, ["preflight", "context", "type"],
                       "typing failure has no copy or Cmd+V fallback of any kind")
        XCTAssertEqual(OutputSink.dependencyLabels, ["canPostEvents", "context", "type"],
                       "no clipboard fallback dependency exists")
    }

    func testFailedEventOutputAndClipboardWriteRemainHonest() {
        let noPostEvents = OutputSink()
        noPostEvents.canType = true
        XCTAssertEqual(TextPaster.insertAtCursor("hello", dependencies: noPostEvents.dependencies(canPostEvents: false)),
                       .notInserted(.postEventAccessMissing))
        XCTAssertTrue(noPostEvents.typedTexts.isEmpty)
        XCTAssertEqual(noPostEvents.calls, ["preflight", "context"])

        let typingFailure = OutputSink()
        XCTAssertEqual(TextPaster.insertAtCursor("hello", dependencies: typingFailure.dependencies()),
                       .notInserted(.typingFailed))
        XCTAssertEqual(typingFailure.typedTexts, ["hello"])
        XCTAssertEqual(typingFailure.calls, ["preflight", "context", "type"])
        XCTAssertEqual(OutputSink.dependencyLabels, ["canPostEvents", "context", "type"],
                       "the output contract carries no clipboard write result")
    }

    func testOutputMethodRawValuesAreStableForDiagnostics() {
        XCTAssertEqual(TextInsertionFailure.postEventAccessMissing.rawValue, "post_event_access_missing")
        XCTAssertEqual(TextInsertionFailure.typingFailed.rawValue, "typing_failed")
        XCTAssertEqual(TextPaster.OutputResult.inserted.logValue, "inserted")
        XCTAssertEqual(TextPaster.OutputResult.notInserted(.postEventAccessMissing).logValue,
                       "insertion_unavailable:post_event_access_missing")
        XCTAssertEqual(TextPaster.OutputResult.notInserted(.typingFailed).logValue,
                       "insertion_unavailable:typing_failed")
    }
}

private final class OutputSink {
    var calls: [String] = []
    var typedTexts: [String] = []
    var canType = false

    static var dependencyLabels: [String] {
        Mirror(reflecting: OutputSink().dependencies()).children.compactMap(\.label).sorted()
    }

    func dependencies(canPostEvents: Bool = true) -> TextPaster.Dependencies {
        TextPaster.Dependencies(
            canPostEvents: {
                self.calls.append("preflight")
                return canPostEvents
            },
            type: { text in
                self.calls.append("type")
                self.typedTexts.append(text)
                return self.canType
            },
            context: {
                self.calls.append("context")
                return "offline-fixture"
            }
        )
    }
}

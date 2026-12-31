import Foundation
import XCTest

@testable import Erlo

final class DictationBehaviorTests: XCTestCase {
    func testGivenIdleWhenKeyDownDecisionEvaluatedThenStartRecording() {
        let decision = DictationBehavior.keyDownDecision(for: .idle)
        XCTAssertEqual(decision, .startRecording)
    }

    func testGivenTranscribingWhenKeyDownDecisionEvaluatedThenBusy() {
        let decision = DictationBehavior.keyDownDecision(for: .transcribing)
        XCTAssertEqual(decision, .busy)
    }

    func testGivenNotRecordingWhenKeyUpDecisionEvaluatedThenIdlePrompt() {
        let decision = DictationBehavior.keyUpDecision(
            for: .idle,
            heldFor: 0.5,
            audioURL: URL(fileURLWithPath: "/tmp/erlo.m4a"),
            byteCount: 24
        )

        XCTAssertEqual(decision, .idlePrompt)
    }

    func testGivenShortHoldWhenKeyUpDecisionEvaluatedThenIgnore() {
        let decision = DictationBehavior.keyUpDecision(
            for: .recording,
            heldFor: DictationBehavior.minimumHoldSeconds - 0.01,
            audioURL: URL(fileURLWithPath: "/tmp/erlo.m4a"),
            byteCount: 24
        )

        XCTAssertEqual(decision, .ignoreShortHold)
    }

    func testGivenMissingAudioWhenKeyUpDecisionEvaluatedThenMissingAudio() {
        let decision = DictationBehavior.keyUpDecision(
            for: .recording,
            heldFor: DictationBehavior.minimumHoldSeconds + 0.1,
            audioURL: nil,
            byteCount: 0
        )

        XCTAssertEqual(decision, .missingAudio)
    }

    func testGivenValidRecordingWhenKeyUpDecisionEvaluatedThenTranscribe() {
        let url = URL(fileURLWithPath: "/tmp/erlo.m4a")
        let decision = DictationBehavior.keyUpDecision(
            for: .recording,
            heldFor: DictationBehavior.minimumHoldSeconds + 0.2,
            audioURL: url,
            byteCount: 2048
        )

        guard case let .transcribe(audioURL, byteCount) = decision else {
            return XCTFail("Expected transcribe decision")
        }

        XCTAssertEqual(audioURL, url)
        XCTAssertEqual(byteCount, 2048)
    }
}

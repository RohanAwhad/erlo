import Foundation
import XCTest

@testable import Echo

@MainActor
final class SpeechPlaybackTests: XCTestCase {
    // MARK: clampedTime (±10s seek math)

    func testClampedTimeSeeksForwardWithinBounds() {
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 5, delta: 10, duration: 30), 15)
    }

    func testClampedTimeClampsAtZero() {
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 5, delta: -10, duration: 30), 0)
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 0, delta: -10, duration: 30), 0)
    }

    func testClampedTimeClampsAtDuration() {
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 25, delta: 10, duration: 30), 30)
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 30, delta: 10, duration: 30), 30)
    }

    func testClampedTimeExactBoundaries() {
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 20, delta: 10, duration: 30), 30)
        XCTAssertEqual(SpeechPlayer.clampedTime(current: 10, delta: -10, duration: 30), 0)
    }

    func testPlayerWithNoAudioIsInert() {
        let player = SpeechPlayer()
        XCTAssertFalse(player.isPlaying)
        XCTAssertFalse(player.hasAudio)
        XCTAssertEqual(player.currentTime, 0)
        // Must not crash with no loaded audio.
        player.skip(10)
        player.togglePlayPause()
        player.stop()
    }

    // MARK: HUD controls (DEC-026)

    func testHudDeclaresExactlyFourControlsInOrder() {
        let ids = SpeechHudController.controls.map(\.id)
        XCTAssertEqual(ids, [.back10, .playPause, .forward10, .close])
        XCTAssertEqual(SpeechHudController.controls.count, 4)
        XCTAssertTrue(SpeechHudController.controls.allSatisfy { !$0.title.isEmpty })
    }

    func testHudSkipIntervalIsTenSeconds() {
        XCTAssertEqual(SpeechHudController.skipInterval, 10)
    }
}

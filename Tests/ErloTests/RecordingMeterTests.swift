import Foundation
import XCTest

@testable import Erlo

final class RecordingMeterTests: OfflineTestCase {
    func testDecibelNormalizationClampsSilenceExtremesAndInvalidSamples() {
        XCTAssertEqual(RecordingMeter.normalize(decibels: nil), 0)
        XCTAssertEqual(RecordingMeter.normalize(decibels: -.infinity), 0)
        XCTAssertEqual(RecordingMeter.normalize(decibels: .infinity), 0)
        XCTAssertEqual(RecordingMeter.normalize(decibels: .nan), 0)
        XCTAssertEqual(RecordingMeter.normalize(decibels: -160), 0)
        XCTAssertEqual(RecordingMeter.normalize(decibels: -60), 0)
        XCTAssertEqual(RecordingMeter.normalize(decibels: -30), 0.5)
        XCTAssertEqual(RecordingMeter.normalize(decibels: 0), 1)
        XCTAssertEqual(RecordingMeter.normalize(decibels: 50), 1)
        XCTAssertEqual(RecordingMeter.samplesPerSecond, 20)
    }

    func testHistoryKeepsOnlyNewestFortyClampedSamplesWithoutMutatingPriorSnapshot() {
        let original: [Float] = [0.25, 0.5]
        var history = original
        for value in 0..<100 {
            history = RecordingMeter.history(appending: Float(value) / 100, to: history)
        }
        XCTAssertEqual(original, [0.25, 0.5])
        XCTAssertEqual(history.count, 40)
        XCTAssertEqual(history.first, 0.6)
        XCTAssertEqual(history.last, 0.99)
        XCTAssertEqual(RecordingMeter.history(appending: .nan, to: []), [0])
        XCTAssertEqual(RecordingMeter.history(appending: -1, to: []), [0])
        XCTAssertEqual(RecordingMeter.history(appending: 2, to: []), [1])
    }

    func testElapsedIsFiniteNonnegativeAndNeverRegresses() {
        XCTAssertEqual(RecordingMeter.elapsed(start: 10, now: 9), 0)
        XCTAssertEqual(RecordingMeter.elapsed(start: 10, now: 11.25), 1.25)
        XCTAssertEqual(RecordingMeter.elapsed(start: 10, now: 10.5, previous: 1.25), 1.25)
        XCTAssertEqual(RecordingMeter.elapsed(start: .nan, now: 11, previous: 2), 2)
        XCTAssertEqual(RecordingMeter.elapsed(start: 10, now: .infinity, previous: 2), 2)
        XCTAssertEqual(RecordingMeter.elapsed(start: 10, now: 11, previous: .nan), 1)
        XCTAssertEqual(RecordingMeter.elapsed(start: 10, now: 9, previous: -2), 0)
    }

    func testOneSamplerFeedsActualLevelsAndMonotonicElapsedWithoutSleeping() async {
        let runtime = FeedbackRuntime()
        let controller = runtime.controller()
        await controller.handleKeyDown()
        await controller.handleKeyDown()
        XCTAssertEqual(runtime.snapshot().streams.count, 1)
        XCTAssertEqual(runtime.snapshot().powerReadCount, 0)

        await runtime.tick(time: 10.05, power: -60)
        await runtime.tick(time: 10.10, power: -30)
        await runtime.tick(time: 10.08, power: .nan)
        await runtime.tick(time: 10.25, power: 12)
        let beforeStop = runtime.snapshot()
        XCTAssertEqual(beforeStop.updates.dropFirst().map(\.normalizedLevel), [0, 0.5, 0, 1])
        let elapsed = beforeStop.updates.map(\.elapsedSeconds)
        XCTAssertEqual(elapsed, elapsed.sorted())
        XCTAssertEqual(elapsed.last ?? 0, 0.25, accuracy: 0.0001)
        XCTAssertEqual(beforeStop.powerReadCount, 4)

        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(1))
        let stopped = runtime.snapshot()
        runtime.yieldTick()
        await controller.handleKeyUp()
        XCTAssertEqual(runtime.snapshot().powerReadCount, stopped.powerReadCount)
        XCTAssertEqual(runtime.snapshot().updates, stopped.updates)
    }

    func testSamplerStopsForShortHoldAndShutdownAndOldTicksCannotEnterNextSession() async {
        let runtime = FeedbackRuntime()
        let controller = runtime.controller()
        await controller.handleKeyDown()
        await runtime.tick(time: 10.05, power: -20)
        await controller.handleKeyUp()
        await runtime.wait(for: .terminations(1))
        let short = runtime.snapshot()
        runtime.yieldTick(stream: 0)
        XCTAssertEqual(short.updates.last?.outcome, .shortHold)

        runtime.configure { $0.time = 20 }
        await controller.handleKeyDown()
        runtime.yieldTick(stream: 0)
        await runtime.tick(time: 20.1, power: -30)
        XCTAssertEqual(runtime.snapshot().streams.count, 2)
        XCTAssertEqual(runtime.snapshot().powerReadCount, 2, "cancelled session ticks cannot read the recorder")
        XCTAssertNotEqual(short.updates.first?.sessionID, runtime.snapshot().updates.last?.sessionID)

        await controller.shutdown()
        await runtime.wait(for: .terminations(2))
        let stopped = runtime.snapshot()
        runtime.yieldTick(stream: 0)
        runtime.yieldTick(stream: 1)
        await controller.handleKeyDown()
        XCTAssertEqual(runtime.snapshot().powerReadCount, stopped.powerReadCount)
        XCTAssertEqual(runtime.snapshot().updates, stopped.updates)
        XCTAssertEqual(runtime.snapshot().startCount, 2)
    }

    func testSeparateRetiredGenerationNeverPublishesWhileReplacementRecords() async {
        let oldRuntime = FeedbackRuntime()
        let oldGeneration = UUID()
        let oldController = oldRuntime.controller(generation: oldGeneration)
        await oldController.handleKeyDown()
        await oldController.shutdown()
        await oldRuntime.wait(for: .terminations(1))
        let retired = oldRuntime.snapshot()

        let newRuntime = FeedbackRuntime()
        let newGeneration = UUID()
        let replacement = newRuntime.controller(generation: newGeneration)
        await replacement.handleKeyDown()
        oldRuntime.yieldTick()
        await oldController.handleKeyDown()
        await newRuntime.tick(time: 10.5, power: -10)
        XCTAssertEqual(oldRuntime.snapshot().updates, retired.updates)
        XCTAssertTrue(newRuntime.snapshot().updates.allSatisfy { $0.controllerGeneration == newGeneration })
        XCTAssertNotEqual(oldGeneration, newGeneration)
        await replacement.shutdown()
        await newRuntime.wait(for: .terminations(1))
    }
}

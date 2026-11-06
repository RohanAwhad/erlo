import AppKit
import ApplicationServices
import IOKit
import XCTest

@testable import Echo

@MainActor
final class HotkeyMonitorTests: OfflineTestCase {
    func testStandaloneOptionBeginsImmediatelyAndEndsOnlyAfterStableRelease() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        XCTAssertEqual(input.events, ["down"])
        input.poll(30)
        XCTAssertEqual(input.events, ["down"])

        try input.releaseOption()
        input.poll(2)
        XCTAssertEqual(input.events, ["down"])
        input.poll(1)
        XCTAssertEqual(input.events, ["down", "up"])
        input.poll(30)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testOrdinaryKeyCancelsOnceAndCannotRearmUntilOptionIsReleased() throws {
        for code: Int64 in [51, 117, 0, 123, 124] {
            let input = HotkeyInputFixture()
            try input.pressOption()
            input.keysDown.insert(code)
            try input.send(.keyDown, code: code, flags: .maskAlternate)
            try input.send(.keyDown, code: code, flags: .maskAlternate, appKit: true, repeats: true)
            XCTAssertEqual(input.events, ["down", "cancel"], "key code \(code)")

            input.keysDown.remove(code)
            try input.send(.keyUp, code: code, flags: .maskAlternate)
            input.poll(60)
            XCTAssertEqual(input.events, ["down", "cancel"])
            try input.releaseOption()
            input.poll(3)
            XCTAssertEqual(input.events, ["down", "cancel", "up"])
            try input.pressOption()
            XCTAssertEqual(input.events, ["down", "cancel", "up", "down"])
        }
    }

    func testOrdinaryKeyAlreadyHeldBlocksTheEntireOptionHold() throws {
        for observedDown in [true, false] {
            let input = HotkeyInputFixture()
            input.keysDown.insert(51)
            if observedDown { try input.send(.keyDown, code: 51, flags: []) }
            try input.pressOption()
            XCTAssertEqual(input.events, ["cancel"])
            input.keysDown.remove(51)
            try input.send(.keyUp, code: 51, flags: .maskAlternate)
            input.poll(30)
            XCTAssertEqual(input.events, ["cancel"], "removing Delete does not rearm a blocked hold")
            try input.releaseOption()
            input.poll(3)
            try input.pressOption()
            XCTAssertEqual(input.events, ["cancel", "up", "down"])
        }
    }

    func testOtherModifiersAlreadyHeldBlockActivation() throws {
        let modifiers: [CGEventFlags] = [.maskShift, .maskControl, .maskSecondaryFn,
            CGEventFlags(rawValue: UInt64(NSEvent.ModifierFlags.command.rawValue)),
            CGEventFlags(rawValue: UInt64(NX_DEVICELALTKEYMASK))]
        for flags in modifiers {
            let input = HotkeyInputFixture()
            try input.pressOption(additionalFlags: flags)
            input.poll(30)
            XCTAssertEqual(input.events, ["cancel"], "flags \(flags.rawValue)")
        }
    }

    func testAnotherModifierCancelsAndRemovingItDoesNotRestartRecording() throws {
        let modifiers: [(Int64, CGEventFlags)] = [(56, .maskShift), (59, .maskControl),
            (55, CGEventFlags(rawValue: UInt64(NSEvent.ModifierFlags.command.rawValue))),
            (63, .maskSecondaryFn), (58, CGEventFlags(rawValue: UInt64(NX_DEVICELALTKEYMASK))),
            (57, .maskAlphaShift)]
        for (code, flags) in modifiers {
            let input = HotkeyInputFixture()
            try input.pressOption()
            try input.send(.flagsChanged, code: code, flags: flags.union(.maskAlternate))
            try input.send(.flagsChanged, code: code, flags: .maskAlternate, appKit: true)
            input.poll(30)
            XCTAssertEqual(input.events, ["down", "cancel"], "modifier key code \(code)")
        }
    }

    func testCapsLockStateDoesNotBlockStandaloneOption() throws {
        let input = HotkeyInputFixture()
        try input.pressOption(additionalFlags: .maskAlphaShift)
        input.poll(10)
        XCTAssertEqual(input.events, ["down"])
    }

    func testPollingDetectsOrdinaryKeyCombosWithoutNativeEvents() {
        let input = HotkeyInputFixture()
        input.keysDown = [61]
        input.flags = .maskAlternate
        input.poll(1)
        XCTAssertEqual(input.events, ["down"])
        input.keysDown.insert(51)
        input.poll(1)
        input.keysDown.remove(51)
        input.poll(30)
        XCTAssertEqual(input.events, ["down", "cancel"])
        input.keysDown = []
        input.flags = []
        input.poll(24)
        XCTAssertEqual(input.events, ["down", "cancel", "up"])
    }

    func testPollingBlocksAnAlreadyHeldComboAndDetectsExtraModifier() {
        let blocked = HotkeyInputFixture()
        blocked.keysDown = [61, 117]
        blocked.flags = .maskAlternate
        blocked.poll(1)
        blocked.keysDown.remove(117)
        blocked.poll(30)
        XCTAssertEqual(blocked.events, ["cancel"])

        let input = HotkeyInputFixture()
        input.keysDown = [61]
        input.flags = .maskAlternate
        input.poll(1)
        input.flags.insert(.maskControl)
        input.poll(1)
        XCTAssertEqual(input.events, ["down", "cancel"])
    }

    func testUnsidedOptionPollingPreservesAnActiveOrCancelledHold() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        input.keysDown = [58]
        input.poll(60)
        XCTAssertEqual(input.events, ["down"], "key 58 remains a release fallback, not a combo")
        try input.send(.keyDown, code: 51, flags: .maskAlternate)
        try input.send(.keyUp, code: 51, flags: .maskAlternate)
        input.poll(60)
        XCTAssertEqual(input.events, ["down", "cancel"])
        input.keysDown = []
        input.flags = []
        input.poll(24)
        XCTAssertEqual(input.events, ["down", "cancel", "up"])
    }

    func testPollOnlyReleaseRequiresTwentyFourSamplesAndResetsOnBounce() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        input.keysDown = []
        input.flags = []
        input.poll(23)
        XCTAssertEqual(input.events, ["down"])
        input.keysDown = [61]
        input.poll(1)
        input.keysDown = []
        input.poll(23)
        XCTAssertEqual(input.events, ["down"])
        input.poll(1)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testReleaseRechecksPhysicalOptionBeforeSendingUp() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        try input.releaseOption()
        input.poll(2)
        var rightReads = 0
        input.keyStateOverride = { code in
            guard code == 61 else { return false }
            rightReads += 1
            return rightReads > 1
        }
        input.poll(1)
        XCTAssertEqual(input.events, ["down"])
        input.keyStateOverride = nil
        input.keysDown = [61]
        input.poll(1)
        try input.releaseOption()
        input.poll(3)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testTypingAfterPhysicalOptionReleaseDoesNotCancelPendingTranscription() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        try input.releaseOption()
        input.keysDown.insert(0)
        try input.send(.keyDown, code: 0, flags: [])
        input.poll(3)
        XCTAssertEqual(input.events, ["down", "up"])
    }

    func testAppKitAdapterAndDuplicateTapDeliveryCancelOnlyOnce() throws {
        let input = HotkeyInputFixture()
        input.keysDown = [61]
        input.flags = .maskAlternate
        try input.send(.flagsChanged, code: 61, flags: .maskAlternate, appKit: true)
        try input.send(.flagsChanged, code: 61, flags: .maskAlternate)
        try input.send(.keyDown, code: 51, flags: .maskAlternate, appKit: true)
        try input.send(.keyDown, code: 51, flags: .maskAlternate)
        try input.send(.keyUp, code: 51, flags: .maskAlternate, appKit: true)
        input.poll(30)
        XCTAssertEqual(input.events, ["down", "cancel"])
        try input.releaseOption(appKit: true)
        input.poll(3)
        XCTAssertEqual(input.events, ["down", "cancel", "up"])
    }

    func testLeftOptionCannotActivateAndBothOptionsBlockRightOption() throws {
        let input = HotkeyInputFixture()
        input.keysDown = [58]
        input.flags = .maskAlternate
        try input.send(.flagsChanged, code: 58, flags: .maskAlternate)
        input.poll(30)
        XCTAssertTrue(input.events.isEmpty)
        try input.pressOption(additionalFlags: CGEventFlags(rawValue: UInt64(NX_DEVICELALTKEYMASK)))
        input.poll(30)
        XCTAssertEqual(input.events, ["cancel"])
    }

    func testStopClearsCancelledHoldAndHeldKeyHistory() throws {
        let input = HotkeyInputFixture()
        try input.pressOption()
        try input.send(.keyDown, code: 51, flags: .maskAlternate)
        input.monitor.stop()
        try input.pressOption()
        XCTAssertEqual(input.events, ["down", "cancel", "down"])
    }
}

@MainActor
final class HotkeyInputFixture {
    var keysDown: Set<Int64> = []
    var flags: CGEventFlags = []
    var keyStateOverride: ((Int64) -> Bool)?
    var events: [String] = []
    private let onKeyDown: @MainActor () -> Void
    private let onKeyUp: @MainActor () -> Void
    private let onCancel: @MainActor () -> Void

    init(onKeyDown: @escaping @MainActor () -> Void = {}, onKeyUp: @escaping @MainActor () -> Void = {},
         onCancel: @escaping @MainActor () -> Void = {}) {
        self.onKeyDown = onKeyDown
        self.onKeyUp = onKeyUp
        self.onCancel = onCancel
    }

    lazy var monitor = GlobalModifierMonitor(keyCode: rightOptionKeyCode, modifierFlag: .maskAlternate,
        onKeyDown: { @Sendable [weak self] in MainActor.assumeIsolated { self?.events.append("down"); self?.onKeyDown() } },
        onKeyUp: { @Sendable [weak self] in MainActor.assumeIsolated { self?.events.append("up"); self?.onKeyUp() } },
        onCancel: { @Sendable [weak self] in MainActor.assumeIsolated { self?.events.append("cancel"); self?.onCancel() } },
        keyState: { @Sendable [weak self] code in MainActor.assumeIsolated {
            self?.keyStateOverride?(code) ?? self?.keysDown.contains(code) ?? false
        } },
        currentModifierFlags: { @Sendable [weak self] in MainActor.assumeIsolated { self?.flags ?? [] } })

    func pressOption(additionalFlags: CGEventFlags = []) throws {
        keysDown.insert(61)
        flags = additionalFlags.union(.maskAlternate)
        try send(.flagsChanged, code: 61, flags: flags)
    }

    func releaseOption(appKit: Bool = false) throws {
        keysDown.remove(61)
        flags = []
        try send(.flagsChanged, code: 61, flags: flags, appKit: appKit)
    }

    func poll(_ count: Int) {
        for _ in 0..<count { monitor.poll() }
    }

    func send(_ type: CGEventType, code: Int64, flags: CGEventFlags,
              appKit: Bool = false, repeats: Bool = false) throws {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code), keyDown: type != .keyUp))
        event.type = type
        event.flags = flags
        event.setIntegerValueField(.keyboardEventAutorepeat, value: repeats ? 1 : 0)
        if appKit {
            monitor.handleNSEvent(try XCTUnwrap(NSEvent(cgEvent: event)))
        } else {
            monitor.handle(eventType: type, event: event)
        }
        XCTAssertEqual(event.type, type, "monitor does not consume or rewrite keyboard events")
        XCTAssertEqual(event.flags, flags)
        XCTAssertEqual(event.getIntegerValueField(.keyboardEventKeycode), code)
    }
}

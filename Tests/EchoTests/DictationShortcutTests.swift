import AppKit
import Foundation
import XCTest

@testable import Echo

final class ShortcutMatcherTests: OfflineTestCase {
    private func input(
        flags: [DictationShortcutModifier] = [],
        keys: [DictationModifierKey] = [],
        keysDown: [Int] = []
    ) -> ShortcutInputState {
        ShortcutInputState(modifierFlags: Set(flags), modifierKeys: Set(keys), keysDown: Set(keysDown))
    }

    private func keyCombination(
        _ modifiers: [DictationShortcutModifier],
        _ keyCode: Int,
        _ label: String? = nil
    ) -> DictationShortcut {
        XCTAssertNotNil(DictationShortcut.key(modifiers: modifiers, keyCode: keyCode, keyLabel: label))
        return DictationShortcut.key(modifiers: modifiers, keyCode: keyCode, keyLabel: label)!
    }

    func testModifierOnlyBindingRequiresExactSidedSet() {
        let shortcut = DictationShortcut.rightOption
        XCTAssertEqual(shortcut, .rightOption)
        XCTAssertTrue(shortcut.beginSatisfied(by: input(flags: [.option], keys: [.optionRight])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.option], keys: [.optionLeft])),
                       "left Option must not fire the right Option default")
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.option], keys: [.optionLeft, .optionRight])),
                       "holding both Option keys is not exactly the bound sided set")
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.option])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(keys: [.optionRight])),
                       "sided state without the matching flag is not reconciled")
        XCTAssertTrue(shortcut.beginSatisfied(by: input(flags: [.option], keys: [.optionRight], keysDown: [0])),
                      "an unrelated held key does not block a modifier-only binding")
        XCTAssertTrue(shortcut.endReleased(by: input()))
    }

    func testModifierOnlyBindingRejectsExtraModifierFlag() {
        let shortcut = DictationShortcut.rightOption
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.option, .shift], keys: [.optionRight])),
                       "Shift + right Option must not dictate (DEC-079)")
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.option, .command], keys: [.optionRight])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.option, .function], keys: [.optionRight])))
        let multi = DictationShortcut.modifierKeys([.controlLeft, .optionRight])!
        XCTAssertTrue(multi.beginSatisfied(by: input(flags: [.control, .option], keys: [.controlLeft, .optionRight])))
        XCTAssertFalse(multi.beginSatisfied(by: input(
            flags: [.control, .option, .shift], keys: [.controlLeft, .optionRight])))
    }

    func testKeyCombinationRequiresExactModifierSet() {
        let shortcut = keyCombination([.shift, .command], 2, "D")
        XCTAssertTrue(shortcut.beginSatisfied(by: input(flags: [.shift, .command], keysDown: [2])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.shift, .command, .control], keysDown: [2])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.shift], keysDown: [2])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.shift, .command], keysDown: [3])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.shift, .command])))
    }

    func testExtraModifierNegativeControlForDefaultAndCustomBinding() {
        let custom = keyCombination([.command, .shift], 2, "D")
        XCTAssertFalse(DictationShortcut.rightOption.beginSatisfied(by: input(
            flags: [.option, .shift], keys: [.optionRight])),
            "the implicit default is matched exactly too (DEC-079)")
        XCTAssertFalse(custom.beginSatisfied(by: input(
            flags: [.command, .shift, .control], keysDown: [2])))
        XCTAssertFalse(custom.beginSatisfied(by: input(
            flags: [.command, .shift, .option], keysDown: [2])))
        XCTAssertTrue(custom.beginSatisfied(by: input(flags: [.command, .shift], keysDown: [2])))
    }

    func testKeyCombinationWithoutModifiersMatchesBareKey() {
        let bare = keyCombination([], 96)
        XCTAssertTrue(bare.beginSatisfied(by: input(keysDown: [96])))
        XCTAssertFalse(bare.beginSatisfied(by: input(flags: [.shift], keysDown: [96])))
        XCTAssertFalse(bare.beginSatisfied(by: input(keysDown: [97])))
        XCTAssertEqual(bare.displayName, "F5", "a missing key label renders from the static table")
    }

    func testEmptyStateSatisfiesNothing() {
        let empty = input()
        let bindings = [
            DictationShortcut.rightOption,
            DictationShortcut.modifierKeys([.function])!,
            DictationShortcut.modifierKeys([.controlLeft, .optionRight])!,
            keyCombination([.command, .shift], 2, "D"),
            keyCombination([], 96),
        ]
        for shortcut in bindings {
            XCTAssertFalse(shortcut.beginSatisfied(by: empty), "\(shortcut.displayName) must not begin from empty state")
        }
        // End is "bound key(s) released", which is true when nothing is held.
        XCTAssertTrue(DictationShortcut.rightOption.endReleased(by: empty))
        XCTAssertTrue(bindings[3].endReleased(by: empty))
    }

    func testModifierKeyTrackerTracksSidesAndReconcilesFlags() {
        let expected: [(Int64, DictationModifierKey)] = [
            (54, .commandRight), (55, .commandLeft),
            (56, .shiftLeft), (60, .shiftRight),
            (58, .optionLeft), (61, .optionRight),
            (59, .controlLeft), (62, .controlRight),
            (63, .function),
        ]
        for (code, key) in expected {
            XCTAssertEqual(DictationModifierKey(keyCode: code), key)
            XCTAssertEqual(key.keyCode, code)
        }
        XCTAssertEqual(DictationModifierKey.optionRight.keyCode, rightOptionKeyCode)
        XCTAssertNil(DictationModifierKey(keyCode: 57), "Caps Lock is not bindable")

        let leftControl = DictationShortcut.modifierKeys([.controlLeft])!
        XCTAssertTrue(leftControl.beginSatisfied(by: input(flags: [.control], keys: [.controlLeft])))
        XCTAssertFalse(leftControl.beginSatisfied(by: input(flags: [.control], keys: [.controlRight])))
        XCTAssertFalse(DictationShortcut.rightOption.beginSatisfied(by: input(keys: [.optionRight])),
                       "sided keys without the matching flag must not begin")
        XCTAssertEqual(DictationShortcut.modifierKeys([.optionRight, .optionRight]), DictationShortcut.rightOption,
                       "the factory normalises duplicate keys")

        XCTAssertEqual(DictationShortcutModifier.modifiers(in: NSEvent.ModifierFlags.option), [.option])
        XCTAssertEqual(DictationShortcutModifier.modifiers(in: NSEvent.ModifierFlags([.control, .shift])),
                       [.control, .shift])
        XCTAssertTrue(DictationShortcutModifier.modifiers(in: NSEvent.ModifierFlags.function).contains(.function))
        XCTAssertEqual(DictationShortcut.rightOption.displayName, "right Option")
    }

    func testMultiModifierOnlyBinding() {
        let shortcut = DictationShortcut.modifierKeys([.optionRight, .controlLeft])!
        XCTAssertEqual(shortcut.displayName, "left Control + right Option")
        XCTAssertTrue(shortcut.beginSatisfied(by: input(
            flags: [.control, .option], keys: [.controlLeft, .optionRight])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(flags: [.control, .option], keys: [.optionRight])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(
            flags: [.control, .option], keys: [.controlLeft, .optionRight, .shiftLeft])))
        XCTAssertFalse(shortcut.beginSatisfied(by: input(
            flags: [.control, .option, .shift], keys: [.controlLeft, .optionRight])))
        XCTAssertTrue(shortcut.endReleased(by: input(flags: [.control, .option], keys: [.optionRight])),
                      "releasing any bound key ends the binding")
    }

    func testFunctionKeyBindingIsBindableAndExact() {
        let functionOnly = DictationShortcut.modifierKeys([.function])!
        XCTAssertEqual(functionOnly.displayName, "fn")
        XCTAssertTrue(functionOnly.beginSatisfied(by: input(flags: [.function], keys: [.function])))
        XCTAssertFalse(functionOnly.beginSatisfied(by: input(flags: [.function, .shift], keys: [.function])))
        XCTAssertFalse(functionOnly.beginSatisfied(by: input(flags: [], keys: [.function])))

        let functionCombination = keyCombination([.function], 2, "D")
        XCTAssertTrue(functionCombination.beginSatisfied(by: input(flags: [.function], keysDown: [2])))
        XCTAssertFalse(functionCombination.beginSatisfied(by: input(keysDown: [2])))
        XCTAssertEqual(functionCombination.displayName, "fnD")
        XCTAssertNil(DictationShortcut.key(modifiers: [], keyCode: 63, keyLabel: nil),
                     "fn is a modifier, not a combination key")
    }
}

final class ShortcutCaptureReducerTests: OfflineTestCase {
    private func flagsChanged(
        _ key: DictationModifierKey,
        active: [DictationShortcutModifier]
    ) -> ShortcutCaptureInput {
        ShortcutCaptureInput(
            kind: .flagsChanged,
            keyCode: Int(key.keyCode),
            activeModifiers: active,
            charactersIgnoringModifiers: nil)
    }

    private func keyDown(
        _ keyCode: Int,
        active: [DictationShortcutModifier] = [],
        characters: String? = nil
    ) -> ShortcutCaptureInput {
        ShortcutCaptureInput(
            kind: .keyDown,
            keyCode: keyCode,
            activeModifiers: active,
            charactersIgnoringModifiers: characters)
    }

    func testModifierOnlyCaptureBindsKeyHeldBeforeRelease() {
        var draft = ShortcutCaptureDraft()
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: [.option]), to: &draft),
                       .pending(held: [.optionRight], preview: "right Option"))
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: []), to: &draft),
                       .captured(.rightOption))
        XCTAssertTrue(draft.heldModifierKeys.isEmpty)
        XCTAssertTrue(draft.downModifierKeys.isEmpty)
    }

    func testMultiModifierOnlyCapture() {
        var draft = ShortcutCaptureDraft()
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.controlLeft, active: [.control]), to: &draft),
                       .pending(held: [.controlLeft], preview: "left Control"))
        XCTAssertEqual(ShortcutCaptureReducer.apply(
            flagsChanged(.optionRight, active: [.control, .option]), to: &draft),
            .pending(held: [.controlLeft, .optionRight], preview: "left Control + right Option"))
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.controlLeft, active: [.option]), to: &draft),
                       .pending(held: [.controlLeft, .optionRight], preview: "left Control + right Option"))
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: []), to: &draft),
                       .captured(DictationShortcut.modifierKeys([.controlLeft, .optionRight])!))
    }

    func testKeyCombinationCaptureIncludesActiveModifiers() {
        var draft = ShortcutCaptureDraft()
        XCTAssertEqual(ShortcutCaptureReducer.apply(
            keyDown(2, active: [.command, .shift], characters: "d"), to: &draft),
            .captured(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D")!))

        var functionDraft = ShortcutCaptureDraft()
        XCTAssertEqual(ShortcutCaptureReducer.apply(
            keyDown(2, active: [.function], characters: "d"), to: &functionDraft),
            .captured(DictationShortcut.key(modifiers: [.function], keyCode: 2, keyLabel: "D")!))
    }

    func testEscapeCancelsCapture() {
        var draft = ShortcutCaptureDraft()
        _ = ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: [.option]), to: &draft)
        XCTAssertEqual(ShortcutCaptureReducer.apply(keyDown(53, active: [.option]), to: &draft), .cancelled)
        XCTAssertTrue(draft.heldModifierKeys.isEmpty)
        XCTAssertTrue(draft.downModifierKeys.isEmpty)
    }

    func testCapsLockIsIgnoredAndCaptureStaysPending() {
        var draft = ShortcutCaptureDraft()
        _ = ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: [.option]), to: &draft)
        XCTAssertEqual(ShortcutCaptureReducer.apply(keyDown(57), to: &draft), .ignored)
        XCTAssertEqual(ShortcutCaptureReducer.apply(
            ShortcutCaptureInput(kind: .flagsChanged, keyCode: 57, activeModifiers: [], charactersIgnoringModifiers: nil),
            to: &draft), .ignored)
        XCTAssertEqual(draft.heldModifierKeys, [.optionRight],
                       "an ignored Caps Lock must not abort the in-progress capture")
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: []), to: &draft),
                       .captured(.rightOption))
    }

    func testFunctionKeyCaptureBindsFnAlone() {
        var draft = ShortcutCaptureDraft()
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.function, active: [.function]), to: &draft),
                       .pending(held: [.function], preview: "fn"))
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.function, active: []), to: &draft),
                       .captured(DictationShortcut.modifierKeys([.function])!))
    }

    func testLivePreviewNamesCandidate() {
        var draft = ShortcutCaptureDraft()
        _ = ShortcutCaptureReducer.apply(flagsChanged(.controlLeft, active: [.control]), to: &draft)
        let outcome = ShortcutCaptureReducer.apply(
            flagsChanged(.optionRight, active: [.control, .option]), to: &draft)
        guard case let .pending(held, preview) = outcome else {
            return XCTFail("expected a pending capture, got \(outcome)")
        }
        XCTAssertEqual(held, [.controlLeft, .optionRight])
        XCTAssertEqual(preview, "left Control + right Option")
    }

    func testPendingUntilLastModifierReleases() {
        var draft = ShortcutCaptureDraft()
        _ = ShortcutCaptureReducer.apply(flagsChanged(.controlLeft, active: [.control]), to: &draft)
        _ = ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: [.control, .option]), to: &draft)
        let firstRelease = ShortcutCaptureReducer.apply(flagsChanged(.controlLeft, active: [.option]), to: &draft)
        guard case .pending = firstRelease else {
            return XCTFail("one release of two bound keys must stay pending, got \(firstRelease)")
        }
        XCTAssertEqual(ShortcutCaptureReducer.apply(flagsChanged(.optionRight, active: []), to: &draft),
                       .captured(DictationShortcut.modifierKeys([.controlLeft, .optionRight])!))
    }
}

final class ShortcutReservedClassifierTests: OfflineTestCase {
    func testEveryTableEntryProducesWarning() throws {
        XCTAssertGreaterThanOrEqual(ShortcutReservedClassifier.table.count, 18)
        for entry in ShortcutReservedClassifier.table {
            let shortcut = try XCTUnwrap(
                DictationShortcut.key(modifiers: entry.modifiers, keyCode: entry.keyCode, keyLabel: nil),
                entry.name)
            XCTAssertEqual(ShortcutReservedClassifier.reservation(for: shortcut), entry)
            XCTAssertNotNil(ShortcutReservedClassifier.warningText(for: shortcut), entry.name)
        }
    }

    func testUnlistedCombinationHasNoWarning() throws {
        let unlisted = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.control, .shift], keyCode: 1, keyLabel: "S"))
        XCTAssertNil(ShortcutReservedClassifier.reservation(for: unlisted))
        XCTAssertNil(ShortcutReservedClassifier.warningText(for: unlisted))
    }

    func testModifierOnlyBindingsHaveNoWarning() throws {
        let bindings = [
            DictationShortcut.rightOption,
            try XCTUnwrap(DictationShortcut.modifierKeys([.function])),
            try XCTUnwrap(DictationShortcut.modifierKeys([.controlLeft, .optionRight])),
        ]
        for shortcut in bindings {
            XCTAssertNil(ShortcutReservedClassifier.reservation(for: shortcut))
            XCTAssertNil(ShortcutReservedClassifier.warningText(for: shortcut))
        }
    }

    func testWarningTextNamesTheReservedAction() throws {
        let spotlight = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.command], keyCode: 49, keyLabel: "Space"))
        let warning = try XCTUnwrap(ShortcutReservedClassifier.warningText(for: spotlight))
        XCTAssertTrue(warning.contains("Spotlight"), warning)
        let forceQuit = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.command, .option], keyCode: 53, keyLabel: "Escape"))
        XCTAssertTrue(try XCTUnwrap(ShortcutReservedClassifier.warningText(for: forceQuit)).contains("Force Quit"))
    }

    func testClassifierIsDeterministicAndNamesTheReservedAction() throws {
        let shortcut = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.command], keyCode: 43, keyLabel: ","))
        let first = ShortcutReservedClassifier.reservation(for: shortcut)
        let second = ShortcutReservedClassifier.reservation(for: shortcut)
        XCTAssertEqual(first, second)
        XCTAssertNotNil(first)
        let firstWarning = ShortcutReservedClassifier.warningText(for: shortcut)
        let secondWarning = ShortcutReservedClassifier.warningText(for: shortcut)
        XCTAssertEqual(firstWarning, secondWarning)
        let warning = try XCTUnwrap(firstWarning)
        XCTAssertTrue(warning.contains(try XCTUnwrap(first?.name)))
    }

    func testTableHasNoDuplicateEntries() {
        var seen = Set<String>()
        for entry in ShortcutReservedClassifier.table {
            let identity = entry.modifiers.map(\.rawValue).sorted().joined(separator: "+")
                + ":\(entry.keyCode)"
            XCTAssertTrue(seen.insert(identity).inserted, "duplicate reserved entry \(entry.name)")
        }
        XCTAssertEqual(seen.count, ShortcutReservedClassifier.table.count)
    }
}

final class ShortcutPressTrackerTests: OfflineTestCase {
    func testEventReleaseNeedsFourPollSamples() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .down)
        // The event release seeds the four-sample streak (base monitor behaviour).
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertTrue(tracker.isPressed)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .up)
        XCTAssertFalse(tracker.isPressed)
    }

    func testPollCannotInitiateReleaseWhenAnEventBackendOwnsSidedState() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .down)
        // `CGEventSource` reports a held right Option as left Option, so every poll sample reads the
        // bound key as released. None of them may end the hold: the poll has no sided truth.
        for sample in 1 ... 24 {
            XCTAssertEqual(
                tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll, pollMayInitiate: false),
                .none, "sample \(sample)")
        }
        XCTAssertTrue(tracker.isPressed, "an unsided poll release must not end an event-observed hold")
        // The event backend's release still ends it through the normal four-sample confirmation.
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event), .none)
        XCTAssertEqual(
            tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll, pollMayInitiate: false), .none)
        XCTAssertEqual(
            tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll, pollMayInitiate: false), .none)
        XCTAssertEqual(
            tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll, pollMayInitiate: false), .up)
        XCTAssertFalse(tracker.isPressed)
    }

    func testPollInitiatesReleaseWhenNoEventBackendIsLive() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .down)
        // Degraded poll-only mode keeps the six-times threshold, so it still ends holds without a tap.
        for sample in 1 ... 23 {
            XCTAssertEqual(
                tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll, pollMayInitiate: true),
                .none, "sample \(sample)")
        }
        XCTAssertEqual(
            tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll, pollMayInitiate: true), .up)
    }

    func testNoEventReleaseUsesSixTimesThreshold() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .down)
        for sample in 1 ... 23 {
            XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none,
                           "sample \(sample)")
        }
        XCTAssertTrue(tracker.isPressed)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .up)
        XCTAssertFalse(tracker.isPressed)
    }

    func testResampleSatisfiedCancelsRelease() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .down)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        // The bound key is held again mid-release: the streak restarts.
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: false, source: .poll), .none)
        XCTAssertTrue(tracker.isPressed)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .up)
    }

    func testRepeatDownIsThrottled() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .down)
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .none,
                       "a repeat keyDown while held must not fire a second down")
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .none)
        XCTAssertTrue(tracker.isPressed)
    }

    func testPollOnlyDownFiresOnce() {
        var tracker = ShortcutPressTracker()
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .down)
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .none)
        for sample in 1 ... 23 {
            XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none,
                           "sample \(sample)")
        }
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .up)
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .down,
                       "a fresh press after release fires again")
    }

    func testExtraModifierMidHoldKeepsRecordingUntilBoundKeyReleases() {
        var tracker = ShortcutPressTracker()
        var transitions: [ShortcutPressTracker.Transition] = []
        transitions.append(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event))
        for _ in 1 ... 5 {
            transitions.append(tracker.ingest(beginSatisfied: false, endSatisfied: false, source: .poll))
        }
        XCTAssertEqual(transitions.filter { $0 == .down }.count, 1, "a mid-hold extra modifier must not restart the press")
        XCTAssertTrue(tracker.isPressed, "a mid-hold extra modifier must not end the press")
        transitions.append(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event))
        transitions.append(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll))
        transitions.append(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll))
        transitions.append(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll))
        XCTAssertEqual(transitions.last, .up, "only releasing the bound key ends the recording")
        XCTAssertFalse(tracker.isPressed)
    }

    func testSuppressionIgnoresAHeldBeginAcrossTheMonitorBuild() {
        // M2R2-001: a capture completion rebuilds the monitor while the captured chord is held.
        var tracker = ShortcutPressTracker(suppressInitialBegin: true)
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .none,
                       "the fresh monitor's first poll sees the held chord and admits no press")
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .none,
                       "an autorepeat while still held stays suppressed")
        XCTAssertTrue(tracker.suppressInitialBegin)
        XCTAssertFalse(tracker.isPressed, "a satisfied begin during suppression is never a press")

        // The release only disarms: no press was admitted, so no release is owed.
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event), .none)
        XCTAssertFalse(tracker.suppressInitialBegin, "an observed release clears suppression")
        XCTAssertFalse(tracker.isPressed)

        // The next real hold dictates normally, end to end.
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .event), .down)
        XCTAssertTrue(tracker.isPressed)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .event), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .up)
        XCTAssertFalse(tracker.isPressed)
    }

    func testSuppressionSurvivesSamplesThatAreNeitherBeginNorRelease() {
        var tracker = ShortcutPressTracker(suppressInitialBegin: true)
        // An unrelated flag change while the captured chord is held neither disarms nor presses.
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: false, source: .poll), .none)
        XCTAssertTrue(tracker.suppressInitialBegin, "only an observed release disarms suppression")
        XCTAssertFalse(tracker.isPressed)
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .none)
        XCTAssertFalse(tracker.isPressed)
    }

    func testSuppressionDisarmsOnTheFirstIdleSampleAfterADeferredBuild() {
        // A rebuild deferred past the release (live session) builds when nothing is held: the
        // first sample disarms and the next real press works normally.
        var tracker = ShortcutPressTracker(suppressInitialBegin: true)
        XCTAssertEqual(tracker.ingest(beginSatisfied: false, endSatisfied: true, source: .poll), .none)
        XCTAssertFalse(tracker.suppressInitialBegin)
        XCTAssertEqual(tracker.ingest(beginSatisfied: true, endSatisfied: false, source: .poll), .down)
        XCTAssertTrue(tracker.isPressed)
    }
}

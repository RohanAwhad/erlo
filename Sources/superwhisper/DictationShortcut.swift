import AppKit
import Foundation

/// Hook for the AppKit modifier-flag mapping only (C-001): the Command flag is encoded by
/// converting `NSEvent.ModifierFlags`'s raw value, never by a pasteboard-adjacent literal.
enum DictationShortcutModifier: String, CaseIterable, Codable, Sendable {
    case control
    case option
    case shift
    case command
    case function

    var symbol: String {
        switch self {
        case .control: return "⌃"
        case .option: return "⌥"
        case .shift: return "⇧"
        case .command: return "⌘"
        case .function: return "fn"
        }
    }

    var displayName: String {
        switch self {
        case .control: return "Control"
        case .option: return "Option"
        case .shift: return "Shift"
        case .command: return "Command"
        case .function: return "fn"
        }
    }

    private var appKitFlag: NSEvent.ModifierFlags {
        switch self {
        case .control: return .control
        case .option: return .option
        case .shift: return .shift
        case .command: return .command
        case .function: return .function
        }
    }

    var flagRawValue: UInt64 {
        UInt64(appKitFlag.rawValue)
    }

    var flag: CGEventFlags {
        CGEventFlags(rawValue: flagRawValue)
    }

    static func modifiers(in flags: CGEventFlags) -> Set<DictationShortcutModifier> {
        modifiers(inRawFlags: flags.rawValue)
    }

    static func modifiers(in flags: NSEvent.ModifierFlags) -> Set<DictationShortcutModifier> {
        modifiers(inRawFlags: UInt64(flags.rawValue))
    }

    private static func modifiers(inRawFlags rawFlags: UInt64) -> Set<DictationShortcutModifier> {
        Set(allCases.filter { rawFlags & $0.flagRawValue != 0 })
    }

    /// Canonical order and de-duplication for display and persistence.
    static func normalized(_ modifiers: [DictationShortcutModifier]) -> [DictationShortcutModifier] {
        allCases.filter { modifiers.contains($0) }
    }

    static func ordered(_ modifiers: Set<DictationShortcutModifier>) -> [DictationShortcutModifier] {
        normalized(Array(modifiers))
    }
}

/// The nine bindable modifier keys: the eight physical keys plus `fn` (keyCode 63, DEC-080).
/// Caps Lock is deliberately absent: it latches instead of holding.
enum DictationModifierKey: String, CaseIterable, Codable, Sendable {
    case controlLeft = "control_left"
    case controlRight = "control_right"
    case optionLeft = "option_left"
    case optionRight = "option_right"
    case shiftLeft = "shift_left"
    case shiftRight = "shift_right"
    case commandLeft = "command_left"
    case commandRight = "command_right"
    case function = "function"

    var keyCode: Int64 {
        switch self {
        case .controlLeft: return 59
        case .controlRight: return 62
        case .optionLeft: return 58
        case .optionRight: return rightOptionKeyCode
        case .shiftLeft: return 56
        case .shiftRight: return 60
        case .commandLeft: return 55
        case .commandRight: return 54
        case .function: return 63
        }
    }

    var modifier: DictationShortcutModifier {
        switch self {
        case .controlLeft, .controlRight: return .control
        case .optionLeft, .optionRight: return .option
        case .shiftLeft, .shiftRight: return .shift
        case .commandLeft, .commandRight: return .command
        case .function: return .function
        }
    }

    var displayName: String {
        switch self {
        case .controlLeft: return "left Control"
        case .controlRight: return "right Control"
        case .optionLeft: return "left Option"
        case .optionRight: return "right Option"
        case .shiftLeft: return "left Shift"
        case .shiftRight: return "right Shift"
        case .commandLeft: return "left Command"
        case .commandRight: return "right Command"
        case .function: return "fn"
        }
    }

    init?(keyCode: Int64) {
        guard let match = Self.allCases.first(where: { $0.keyCode == keyCode }) else { return nil }
        self = match
    }

    /// Press/display order: modifier family first, left before right, `fn` last.
    private var canonicalIndex: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }

    static func normalizedKeys(_ keys: [DictationModifierKey]) -> [DictationModifierKey] {
        allCases.filter { keys.contains($0) }.sorted { $0.canonicalIndex < $1.canonicalIndex }
    }
}

/// Static display labels for keys whose capture produced no `charactersIgnoringModifiers` text.
/// Labels are display-only; matching never reads them.
enum ShortcutKeyLabel {
    static let table: [Int: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7",
        27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
        37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N",
        46: "M", 47: ".", 50: "`",
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Escape",
        96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11",
        109: "F10", 111: "F12", 118: "F4", 120: "F2", 122: "F1",
    ]

    static func label(for keyCode: Int) -> String? {
        table[keyCode]
    }
}

struct DictationShortcut: Equatable, Sendable {
    enum Binding: Equatable, Sendable {
        case modifierKeys([DictationModifierKey])
        case key(modifiers: [DictationShortcutModifier], keyCode: Int, keyLabel: String?)
    }

    let binding: Binding

    init(binding: Binding) {
        self.binding = binding
    }

    static let rightOption = DictationShortcut(binding: .modifierKeys([.optionRight]))

    /// Total, normalising factory: nil only for an empty key set.
    static func modifierKeys(_ keys: [DictationModifierKey]) -> DictationShortcut? {
        let normalized = DictationModifierKey.normalizedKeys(keys)
        guard !normalized.isEmpty else { return nil }
        return DictationShortcut(binding: .modifierKeys(normalized))
    }

    /// Total, normalising factory: nil for an unrepresentable key code or a modifier/lock key.
    static func key(modifiers: [DictationShortcutModifier], keyCode: Int, keyLabel: String?) -> DictationShortcut? {
        guard isBindableKeyCode(keyCode) else { return nil }
        let trimmedLabel = keyLabel?.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = (trimmedLabel?.isEmpty ?? true) ? nil : trimmedLabel
        return DictationShortcut(binding: .key(
            modifiers: DictationShortcutModifier.normalized(modifiers),
            keyCode: keyCode,
            keyLabel: label))
    }

    static func isBindableKeyCode(_ keyCode: Int) -> Bool {
        guard (0 ... 127).contains(keyCode), keyCode != 57 else { return false }
        return DictationModifierKey(keyCode: Int64(keyCode)) == nil
    }

    var displayName: String {
        switch binding {
        case let .modifierKeys(keys):
            return keys.map(\.displayName).joined(separator: " + ")
        case let .key(modifiers, keyCode, keyLabel):
            let symbols = modifiers.map(\.symbol).joined()
            return symbols + keyLabelComponent(keyCode: keyCode, keyLabel: keyLabel)
        }
    }

    private func keyLabelComponent(keyCode: Int, keyLabel: String?) -> String {
        keyLabel ?? ShortcutKeyLabel.label(for: keyCode) ?? "Key \(keyCode)"
    }

    /// R-003 begin: exactly the bound flags and the bound key(s), including the sided key set.
    func beginSatisfied(by state: ShortcutInputState) -> Bool {
        switch binding {
        case let .modifierKeys(keys):
            let expectedKeys = Set(keys)
            guard state.modifierKeys == expectedKeys else { return false }
            return state.modifierFlags == Set(keys.map(\.modifier))
        case let .key(modifiers, keyCode, _):
            return state.modifierFlags == Set(modifiers) && state.keysDown.contains(keyCode)
        }
    }

    /// R-003 end: the bound key(s) are no longer held, whatever the modifier flags do.
    func endReleased(by state: ShortcutInputState) -> Bool {
        switch binding {
        case let .modifierKeys(keys):
            return !keys.allSatisfy(state.modifierKeys.contains)
        case let .key(_, keyCode, _):
            return !state.keysDown.contains(keyCode)
        }
    }
}

enum DictationShortcutSetting: Equatable, Sendable {
    case `default`
    case configured(DictationShortcut)
    case unreadable

    var effective: DictationShortcut {
        switch self {
        case .`default`, .unreadable: return .rightOption
        case let .configured(shortcut): return shortcut
        }
    }
}

struct ShortcutInputState: Equatable, Sendable {
    var modifierFlags: Set<DictationShortcutModifier> = []
    var modifierKeys: Set<DictationModifierKey> = []
    var keysDown: Set<Int> = []
}

/// Extracted debounce machine (SD-004): preserves the base monitor's 4-poll release streak and
/// its 6× threshold when no event release was observed. The two predicates are judged by the caller.
struct ShortcutPressTracker: Equatable, Sendable {
    enum SignalSource: Equatable, Sendable {
        case event
        case poll
    }

    enum Transition: Equatable, Sendable {
        case none
        case down
        case up
    }

    private static let pollReleaseThreshold = 4
    private static let noEventReleaseMultiplier = 6

    private(set) var isPressed = false
    /// Armed for a monitor built at a capture completion: the captured keys may still be held, so
    /// the first satisfied begin is the leftover of that gesture and never a press.
    private(set) var suppressInitialBegin: Bool
    private var pollReleaseStreak = 0
    private var sawEventReleaseCandidate = false

    init(suppressInitialBegin: Bool = false) {
        self.suppressInitialBegin = suppressInitialBegin
    }

    mutating func ingest(
        beginSatisfied: Bool,
        endSatisfied: Bool,
        source: SignalSource,
        pollMayInitiate: Bool = true
    ) -> Transition {
        if suppressInitialBegin {
            // Pure gate: nothing is admitted until the bound keys are observed released. That
            // sample only disarms the suppression — no `.up`, because no press was ever admitted.
            guard !beginSatisfied, endSatisfied else { return .none }
            suppressInitialBegin = false
            return .none
        }

        if beginSatisfied {
            resetReleaseStreak()
            guard !isPressed else { return .none }
            isPressed = true
            return .down
        }

        guard isPressed else { return .none }

        guard endSatisfied else {
            // R-003: an extra modifier mid-hold (or a resample that sees the bound key held)
            // neither ends nor restarts the press.
            resetReleaseStreak()
            return .none
        }

        if source == .event {
            sawEventReleaseCandidate = true
            pollReleaseStreak = max(1, pollReleaseStreak)
            return .none
        }

        if !pollMayInitiate, !sawEventReleaseCandidate {
            return .none
        }

        pollReleaseStreak += 1
        let threshold = sawEventReleaseCandidate
            ? Self.pollReleaseThreshold
            : Self.pollReleaseThreshold * Self.noEventReleaseMultiplier
        guard pollReleaseStreak >= threshold else { return .none }

        resetReleaseStreak()
        isPressed = false
        return .up
    }

    private mutating func resetReleaseStreak() {
        pollReleaseStreak = 0
        sawEventReleaseCandidate = false
    }
}

struct ShortcutCaptureInput: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case flagsChanged
        case keyDown
    }

    let kind: Kind
    let keyCode: Int
    let activeModifiers: [DictationShortcutModifier]
    let charactersIgnoringModifiers: String?
}

struct ShortcutCaptureDraft: Equatable, Sendable {
    /// Modifier keys seen in this capture gesture, in press order.
    var heldModifierKeys: [DictationModifierKey] = []
    var activeModifiers: Set<DictationShortcutModifier> = []
    var lastNonModifierKeyCode: Int?
    var lastNonModifierKeyLabel: String?
    /// Currently held subset of `heldModifierKeys`; drives the final-release rule (SD-008).
    var downModifierKeys: Set<DictationModifierKey> = []
}

enum ShortcutCaptureOutcome: Equatable, Sendable {
    case pending(held: [DictationModifierKey], preview: String?)
    case captured(DictationShortcut)
    case cancelled
    case ignored
}

/// Pure capture reducer (§5.3): Escape cancels, Caps Lock is ignored, a modifier-only binding is
/// the set held before the final release, and a key press captures active flags plus that key.
enum ShortcutCaptureReducer {
    private static let escapeKeyCode = 53
    private static let capsLockKeyCode = 57

    // Capture start: the M2 capture-source caller must seed `draft` from the currently held modifiers/flags.
    static func apply(_ input: ShortcutCaptureInput, to draft: inout ShortcutCaptureDraft) -> ShortcutCaptureOutcome {
        draft.activeModifiers = Set(input.activeModifiers)
        switch input.kind {
        case .flagsChanged:
            return applyFlagsChanged(input, to: &draft)
        case .keyDown:
            return applyKeyDown(input, to: &draft)
        }
    }

    private static func applyFlagsChanged(
        _ input: ShortcutCaptureInput,
        to draft: inout ShortcutCaptureDraft
    ) -> ShortcutCaptureOutcome {
        guard let key = DictationModifierKey(keyCode: Int64(input.keyCode)) else {
            return .ignored
        }

        let flagHeld = draft.activeModifiers.contains(key.modifier)
        let wasDown = draft.downModifierKeys.contains(key)
        guard wasDown || flagHeld else {
            return .pending(held: draft.heldModifierKeys, preview: preview(for: draft))
        }

        if wasDown || !flagHeld {
            // A flagsChanged for a tracked key is a release even when a same-flag sibling keeps
            // the flag set (the widened event filter is what delivers that sibling event).
            draft.downModifierKeys.remove(key)
            guard draft.downModifierKeys.isEmpty, !draft.heldModifierKeys.isEmpty else {
                return .pending(held: draft.heldModifierKeys, preview: preview(for: draft))
            }
            let held = draft.heldModifierKeys
            reset(&draft)
            guard let shortcut = DictationShortcut.modifierKeys(held) else { return .ignored }
            return .captured(shortcut)
        }

        if !draft.heldModifierKeys.contains(key) {
            draft.heldModifierKeys.append(key)
        }
        draft.downModifierKeys.insert(key)
        return .pending(held: draft.heldModifierKeys, preview: preview(for: draft))
    }

    private static func applyKeyDown(
        _ input: ShortcutCaptureInput,
        to draft: inout ShortcutCaptureDraft
    ) -> ShortcutCaptureOutcome {
        if input.keyCode == escapeKeyCode {
            reset(&draft)
            return .cancelled
        }
        if input.keyCode == capsLockKeyCode || DictationModifierKey(keyCode: Int64(input.keyCode)) != nil {
            return .ignored
        }

        let label = keyLabel(from: input.charactersIgnoringModifiers)
        draft.lastNonModifierKeyCode = input.keyCode
        draft.lastNonModifierKeyLabel = label
        guard let shortcut = DictationShortcut.key(
            modifiers: DictationShortcutModifier.ordered(draft.activeModifiers),
            keyCode: input.keyCode,
            keyLabel: label) else {
            return .ignored
        }
        reset(&draft)
        return .captured(shortcut)
    }

    private static func keyLabel(from characters: String?) -> String? {
        guard let trimmed = characters?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed.uppercased()
    }

    private static func preview(for draft: ShortcutCaptureDraft) -> String? {
        guard !draft.heldModifierKeys.isEmpty else { return nil }
        return draft.heldModifierKeys.map(\.displayName).joined(separator: " + ")
    }

    private static func reset(_ draft: inout ShortcutCaptureDraft) {
        draft = ShortcutCaptureDraft()
    }
}

struct ReservedEntry: Equatable, Sendable {
    let name: String
    let modifiers: [DictationShortcutModifier]
    let keyCode: Int
}

/// Advisory-only table (SD-010). Echo reads no OS or third-party bindings (ASM-004).
enum ShortcutReservedClassifier {
    static let table: [ReservedEntry] = [
        ReservedEntry(name: "Spotlight", modifiers: [.command], keyCode: 49),
        ReservedEntry(name: "Finder search", modifiers: [.command, .option], keyCode: 49),
        ReservedEntry(name: "input-source switching", modifiers: [.control], keyCode: 49),
        ReservedEntry(name: "input-source selection", modifiers: [.control, .option], keyCode: 49),
        ReservedEntry(name: "app switching", modifiers: [.command], keyCode: 48),
        ReservedEntry(name: "window switching", modifiers: [.command], keyCode: 50),
        ReservedEntry(name: "screenshots", modifiers: [.command, .shift], keyCode: 20),
        ReservedEntry(name: "screenshots", modifiers: [.command, .shift], keyCode: 21),
        ReservedEntry(name: "screenshots", modifiers: [.command, .shift], keyCode: 23),
        ReservedEntry(name: "logging out", modifiers: [.command, .shift], keyCode: 12),
        ReservedEntry(name: "Force Quit", modifiers: [.command, .option], keyCode: 53),
        ReservedEntry(name: "Mission Control", modifiers: [.control], keyCode: 126),
        ReservedEntry(name: "Application windows", modifiers: [.control], keyCode: 125),
        ReservedEntry(name: "moving left a Space", modifiers: [.control], keyCode: 123),
        ReservedEntry(name: "moving right a Space", modifiers: [.control], keyCode: 124),
        ReservedEntry(name: "the Applications folder", modifiers: [.command, .shift], keyCode: 0),
        ReservedEntry(name: "Go to Folder", modifiers: [.command, .shift], keyCode: 5),
        ReservedEntry(name: "Paste and Match Style", modifiers: [.command, .shift], keyCode: 9),
        ReservedEntry(name: "Settings", modifiers: [.command], keyCode: 43),
        ReservedEntry(name: "Show Desktop", modifiers: [], keyCode: 103),
    ]

    static func reservation(for shortcut: DictationShortcut) -> ReservedEntry? {
        guard case let .key(modifiers, keyCode, _) = shortcut.binding else { return nil }
        let flags = Set(modifiers)
        return table.first { $0.keyCode == keyCode && Set($0.modifiers) == flags }
    }

    static func warningText(for shortcut: DictationShortcut) -> String? {
        guard let entry = reservation(for: shortcut) else { return nil }
        return "macOS commonly uses this combination for \(entry.name). "
            + "Echo will still use it; change the shortcut if it doesn't reach Echo."
    }
}

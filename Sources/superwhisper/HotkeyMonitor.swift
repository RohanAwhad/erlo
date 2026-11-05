import AppKit
import ApplicationServices
import Foundation

let rightOptionKeyCode: Int64 = 61

@MainActor
protocol ShortcutMonitoring: AnyObject {
    var backendDescription: String { get }
    func start() -> Bool
    func stop()
}

extension GlobalShortcutMonitor: ShortcutMonitoring {}

/// Generalized hold-to-talk monitor: modifier-only and modifier+key bindings, exact-match begin
/// and bound-key release end, all evaluated over event-observed state with a 35 ms poll fallback.
final class GlobalShortcutMonitor: @unchecked Sendable {
    typealias Handler = () -> Void

    private static let pollIntervalSeconds = 0.035
    /// The nine bindable modifier key codes; the event filter admits these plus the bound key
    /// so a same-flag sibling press is observed as an event (SD-005, SR3-W02).
    private static let modifierKeyCodes: Set<Int64> = Set(DictationModifierKey.allCases.map(\.keyCode))

    private let shortcut: DictationShortcut
    /// Capture-completion build: the captured keys may still be held, so the tracker must ignore
    /// its first satisfied begin until they release (R-004/SD-008 completion boundary).
    private let suppressInitialBegin: Bool
    private let keyState: (Int64) -> Bool
    private let flagsState: () -> Set<DictationShortcutModifier>
    private let onKeyDown: Handler
    private let onKeyUp: Handler
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?
    private var pollTimer: Timer?
    private(set) var backendDescription = "none"
    private(set) var hasEventTap = false
    private(set) var hasGlobalMonitor = false
    private var tracker = ShortcutPressTracker()
    private var modifierKeysDown: Set<DictationModifierKey> = []
    private var keysDown: Set<Int> = []
    private var activeFlags: Set<DictationShortcutModifier> = []

    init(
        shortcut: DictationShortcut,
        keyState: @escaping (Int64) -> Bool = { code in
            let key = CGKeyCode(code)
            return CGEventSource.keyState(.hidSystemState, key: key)
                || CGEventSource.keyState(.combinedSessionState, key: key)
        },
        flagsState: @escaping () -> Set<DictationShortcutModifier> = {
            DictationShortcutModifier.modifiers(in: CGEventSource.flagsState(.combinedSessionState))
        },
        suppressInitialBegin: Bool = false,
        onKeyDown: @escaping Handler,
        onKeyUp: @escaping Handler
    ) {
        self.shortcut = shortcut
        self.suppressInitialBegin = suppressInitialBegin
        self.keyState = keyState
        self.flagsState = flagsState
        self.onKeyDown = onKeyDown
        self.onKeyUp = onKeyUp
        self.tracker = ShortcutPressTracker(suppressInitialBegin: suppressInitialBegin)
    }

    /// True while the tracker still ignores satisfied begins (capture-completion suppression).
    var isSuppressingInitialBegin: Bool {
        tracker.suppressInitialBegin
    }

    /// True when at least one event-driven backend is active. The poll backend
    /// always starts, so its presence alone does not indicate a healthy monitor.
    var hasEventDrivenBackend: Bool {
        hasEventTap || hasGlobalMonitor
    }

    private var watchedKeyCodes: Set<Int64> {
        var codes = Self.modifierKeyCodes
        if case let .key(_, keyCode, _) = shortcut.binding {
            codes.insert(Int64(keyCode))
        }
        return codes
    }

    func start() -> Bool {
        stop()

        var backends: [String] = []
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
            | CGEventMask(1 << CGEventType.keyDown.rawValue)
            | CGEventMask(1 << CGEventType.keyUp.rawValue)
        let unmanagedSelf = Unmanaged.passUnretained(self)

        if let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else {
                    return Unmanaged.passUnretained(event)
                }

                let monitor = Unmanaged<GlobalShortcutMonitor>
                    .fromOpaque(userInfo)
                    .takeUnretainedValue()

                monitor.handle(eventType: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: unmanagedSelf.toOpaque()
        ) {
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: eventTap, enable: true)

            self.eventTap = eventTap
            runLoopSource = source
            hasEventTap = true
            backends.append("eventTap")
        }

        // Installed as backend evidence and as the state owner only when no tap exists (see the
        // single-owner rule in `handleNSEvent`).
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged, .keyDown, .keyUp]) { [weak self] event in
            self?.handleNSEvent(event)
        }
        if globalMonitor != nil {
            hasGlobalMonitor = true
            backends.append("globalMonitor")
        }

        startPolling()
        backends.append("poll")

        backendDescription = backends.joined(separator: ",")
        EchoLogger.log("monitor_start backends=\(backendDescription)")

        return !backends.isEmpty
    }

    func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }

        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }

        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
        }

        pollTimer?.invalidate()
        pollTimer = nil

        eventTap = nil
        runLoopSource = nil
        globalMonitor = nil
        hasEventTap = false
        hasGlobalMonitor = false
        backendDescription = "none"
        // `start()` calls `stop()` first, so a fresh tracker always keeps the build's suppression.
        tracker = ShortcutPressTracker(suppressInitialBegin: suppressInitialBegin)
        modifierKeysDown = []
        keysDown = []
        activeFlags = []
    }

    deinit {
        stop()
    }

    private func handleNSEvent(_ event: NSEvent) {
        // Single-owner rule (M1-001): while the tap is active it is the sole mutator of the tracked
        // press state, so the same physical event delivered by both installed backends cannot
        // toggle a key twice. Without the tap, this monitor owns the state instead.
        guard !hasEventTap else { return }

        let eventType: CGEventType
        switch event.type {
        case .flagsChanged: eventType = .flagsChanged
        case .keyDown: eventType = .keyDown
        case .keyUp: eventType = .keyUp
        default: return
        }

        let eventKeyCode = Int64(event.keyCode)
        guard watchedKeyCodes.contains(eventKeyCode) else {
            return
        }

        update(
            eventType: eventType,
            keyCode: eventKeyCode,
            flags: DictationShortcutModifier.modifiers(in: event.modifierFlags),
            source: .event)
    }

    private func handle(eventType: CGEventType, event: CGEvent) {
        if eventType == .tapDisabledByTimeout || eventType == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return
        }

        guard eventType == .flagsChanged || eventType == .keyDown || eventType == .keyUp else {
            return
        }

        let eventKeyCode = event.getIntegerValueField(.keyboardEventKeycode)
        guard watchedKeyCodes.contains(eventKeyCode) else {
            return
        }

        update(
            eventType: eventType,
            keyCode: eventKeyCode,
            flags: DictationShortcutModifier.modifiers(in: event.flags),
            source: .event)
    }

    private func update(
        eventType: CGEventType,
        keyCode: Int64,
        flags: Set<DictationShortcutModifier>,
        source: ShortcutPressTracker.SignalSource
    ) {
        activeFlags = flags

        if let modifierKey = DictationModifierKey(keyCode: keyCode) {
            switch eventType {
            case .flagsChanged:
                if modifierKeysDown.contains(modifierKey) || !flags.contains(modifierKey.modifier) {
                    modifierKeysDown.remove(modifierKey)
                } else {
                    modifierKeysDown.insert(modifierKey)
                }
            case .keyDown:
                modifierKeysDown.insert(modifierKey)
            case .keyUp:
                modifierKeysDown.remove(modifierKey)
            default:
                break
            }
        } else if case let .key(_, boundKeyCode, _) = shortcut.binding, Int(keyCode) == boundKeyCode {
            switch eventType {
            case .keyDown: keysDown.insert(Int(keyCode))
            case .keyUp: keysDown.remove(Int(keyCode))
            default: break
            }
        }

        evaluate(source: source)
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: Self.pollIntervalSeconds, repeats: true) { [weak self] _ in
            guard let self else {
                return
            }
            self.sampleState()
        }
        if let pollTimer {
            RunLoop.main.add(pollTimer, forMode: .common)
        }
    }

    private func pollMayInitiateRelease() -> Bool {
        !hasEventDrivenBackend || activeFlags.isEmpty
    }

    private func sampleState() {
        activeFlags = flagsState()
        modifierKeysDown = Set(DictationModifierKey.allCases.filter { keyState($0.keyCode) })
        var sampledKeys: Set<Int> = []
        if case let .key(_, boundKeyCode, _) = shortcut.binding, keyState(Int64(boundKeyCode)) {
            sampledKeys.insert(boundKeyCode)
        }
        keysDown = sampledKeys
        evaluate(source: .poll)
    }

    private func evaluate(source: ShortcutPressTracker.SignalSource) {
        let state = ShortcutInputState(
            modifierFlags: activeFlags,
            modifierKeys: modifierKeysDown,
            keysDown: keysDown)
        let transition = tracker.ingest(
            beginSatisfied: shortcut.beginSatisfied(by: state),
            endSatisfied: shortcut.endReleased(by: state),
            source: source,
            pollMayInitiate: pollMayInitiateRelease())
        switch transition {
        case .none: break
        case .down: onKeyDown()
        case .up: onKeyUp()
        }
    }
}

/// Injected capture seam (SD-008). `start` returning false means no recording state is entered.
/// The controller calls `stop()` on completion, cancel, reset and window close; when it is
/// released without a final `stop()` (controller deinit), the source owns its own `deinit`
/// teardown — the production `LocalKeyCaptureSource` removes its local monitor there. The
/// controller cannot call the main-actor `stop()` from its nonisolated `deinit`.
@MainActor
protocol ShortcutCaptureSource: AnyObject {
    func start(onEvent: @escaping (ShortcutCaptureInput) -> Void) -> Bool
    func stop()
}

/// Only production capture implementation: a local monitor that consumes captured keystrokes so
/// a recorded letter cannot leak into the focused text field. Installed only on demand.
@MainActor
final class LocalKeyCaptureSource: ShortcutCaptureSource {
    // `nonisolated(unsafe)` only so teardown can remove the monitor from `deinit`, which is
    // nonisolated; every mutation still happens on the main actor in `start`/`stop`.
    nonisolated(unsafe) private var monitor: Any?
    private var handler: ((ShortcutCaptureInput) -> Void)?

    func start(onEvent: @escaping (ShortcutCaptureInput) -> Void) -> Bool {
        stop()
        let monitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
            self?.deliver(event)
            return nil
        }
        guard let monitor else { return false }
        self.monitor = monitor
        handler = onEvent
        return true
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        handler = nil
    }

    deinit {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func deliver(_ event: NSEvent) {
        guard let handler else { return }
        let kind: ShortcutCaptureInput.Kind
        switch event.type {
        case .flagsChanged: kind = .flagsChanged
        case .keyDown: kind = .keyDown
        default: return
        }
        handler(ShortcutCaptureInput(
            kind: kind,
            keyCode: Int(event.keyCode),
            activeModifiers: DictationShortcutModifier.ordered(
                DictationShortcutModifier.modifiers(in: event.modifierFlags)),
            charactersIgnoringModifiers: event.charactersIgnoringModifiers))
    }
}

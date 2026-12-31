import AppKit
import ApplicationServices
import Foundation
import IOKit

let rightOptionKeyCode: Int64 = 61
private let optionFallbackKeyCode: Int64 = 58

@MainActor
protocol ModifierMonitoring: AnyObject {
    var backendDescription: String { get }
    func start() -> Bool
    func stop()
}

extension GlobalModifierMonitor: ModifierMonitoring {}

final class GlobalModifierMonitor: @unchecked Sendable {
    typealias Handler = () -> Void

    private enum SignalSource {
        case eventTap
        case appKit
        case poll
    }

    private let keyCode: Int64
    private let modifierFlag: CGEventFlags
    private let onKeyDown: Handler
    private let onKeyUp: Handler
    private let onCancel: Handler
    private let keyState: (Int64) -> Bool
    private let currentModifierFlags: () -> CGEventFlags
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var pollTimer: Timer?
    private(set) var backendDescription = "none"
    private(set) var hasEventTap = false
    private(set) var hasGlobalMonitor = false
    private var isPressed = false
    private var isCancelled = false
    private var otherKeysDown: Set<Int64> = []
    private var pollReleaseStreak = 0
    private var sawEventReleaseCandidate = false

    private let pollIntervalSeconds = 0.035
    private let pollReleaseThreshold = 4
    private static let ordinaryKeyCodes: [Int64] = (0...127).filter {
        ![54, 55, 56, 57, 58, 59, 60, 61, 62, 63].contains($0)
    }
    private static let combinationModifiers: CGEventFlags = [
        .maskShift, .maskControl, .maskSecondaryFn,
        CGEventFlags(rawValue: UInt64(NSEvent.ModifierFlags.command.rawValue)),
        CGEventFlags(rawValue: UInt64(NX_DEVICELALTKEYMASK)),
    ]

    init(
        keyCode: Int64,
        modifierFlag: CGEventFlags,
        onKeyDown: @escaping Handler,
        onKeyUp: @escaping Handler,
        onCancel: @escaping Handler,
        keyState: @escaping (Int64) -> Bool = { code in
            CGEventSource.keyState(.hidSystemState, key: CGKeyCode(code))
                || CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(code))
        },
        currentModifierFlags: @escaping () -> CGEventFlags = {
            CGEventSource.flagsState(.hidSystemState).union(CGEventSource.flagsState(.combinedSessionState))
        }
    ) {
        self.keyCode = keyCode
        self.modifierFlag = modifierFlag
        self.onKeyDown = onKeyDown
        self.onKeyUp = onKeyUp
        self.onCancel = onCancel
        self.keyState = keyState
        self.currentModifierFlags = currentModifierFlags
    }

    /// True when at least one event-driven backend is active. The poll backend
    /// always starts, so its presence alone does not indicate a healthy monitor.
    var hasEventDrivenBackend: Bool {
        hasEventTap || hasGlobalMonitor
    }

    func start() -> Bool {
        stop()

        var backends: [String] = []
        let mask = CGEventMask((1 << CGEventType.flagsChanged.rawValue)
            | (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.keyUp.rawValue))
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

                let monitor = Unmanaged<GlobalModifierMonitor>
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

        let eventMask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .keyUp]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: eventMask) { [weak self] event in
            self?.handleNSEvent(event)
        }
        if globalMonitor != nil {
            hasGlobalMonitor = true
            backends.append("globalMonitor")
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: eventMask) { [weak self] event in
            self?.handleNSEvent(event)
            return event
        }
        if localMonitor != nil { backends.append("localMonitor") }

        startPolling()
        backends.append("poll")

        backendDescription = backends.joined(separator: ",")
        ErloLogger.log("monitor_start backends=\(backendDescription)")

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
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }

        pollTimer?.invalidate()
        pollTimer = nil

        eventTap = nil
        runLoopSource = nil
        globalMonitor = nil
        localMonitor = nil
        hasEventTap = false
        hasGlobalMonitor = false
        backendDescription = "none"
        isPressed = false
        isCancelled = false
        otherKeysDown = []
        pollReleaseStreak = 0
        sawEventReleaseCandidate = false
    }

    deinit {
        stop()
    }

    func handleNSEvent(_ event: NSEvent) {
        let type: CGEventType
        switch event.type {
        case .flagsChanged: type = .flagsChanged
        case .keyDown: type = .keyDown
        case .keyUp: type = .keyUp
        default: return
        }
        handleKeyEvent(source: .appKit, type: type, keyCode: Int64(event.keyCode),
            flags: CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue)))
    }

    func handle(eventType: CGEventType, event: CGEvent) {
        if eventType == .tapDisabledByTimeout || eventType == .tapDisabledByUserInput {
            ErloLogger.debug("hotkey_tap_disabled timeout=\(eventType == .tapDisabledByTimeout) pressed=\(isPressed)")
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return
        }

        handleKeyEvent(source: .eventTap, type: eventType, keyCode: event.getIntegerValueField(.keyboardEventKeycode),
            flags: event.flags)
    }

    private func handleKeyEvent(source: SignalSource, type: CGEventType, keyCode eventKeyCode: Int64, flags: CGEventFlags) {
        switch type {
        case .keyDown:
            otherKeysDown.insert(eventKeyCode)
            if flags.contains(modifierFlag) { cancelPress(source: source, reason: "ordinary_key") }
        case .keyUp:
            otherKeysDown.remove(eventKeyCode)
        case .flagsChanged:
            if eventKeyCode == keyCode {
                ErloLogger.debug("hotkey_event source=\(source) option_flag=\(flags.contains(modifierFlag)) pressed=\(isPressed)")
                processPressedState(flags.contains(modifierFlag), source: source,
                    hasCombination: hasCombination(flags: flags))
            } else if flags.contains(modifierFlag) {
                cancelPress(source: source, reason: "modifier")
            }
        default:
            break
        }
    }

    private func hasCombination(flags: CGEventFlags) -> Bool {
        !flags.intersection(Self.combinationModifiers).isEmpty || !otherKeysDown.isEmpty
            || Self.ordinaryKeyCodes.contains(where: keyState)
    }

    private func cancelPress(source: SignalSource, reason: String) {
        guard isPressed, !isCancelled else { return }
        isCancelled = true
        ErloLogger.debug("hotkey_cancel source=\(source) reason=\(reason)")
        onCancel()
    }

    func poll() {
        let nowPressed = isPressed ? isOptionPressedIncludingFallback() : isRightOptionPressed()
        otherKeysDown = otherKeysDown.filter(keyState)
        processPressedState(nowPressed, source: .poll,
            hasCombination: nowPressed && hasCombination(flags: currentModifierFlags()))
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: pollIntervalSeconds, repeats: true) { [weak self] _ in
            guard let self else {
                return
            }

            self.poll()
        }
        if let pollTimer {
            RunLoop.main.add(pollTimer, forMode: .common)
        }
    }

    private func processPressedState(_ nowPressed: Bool, source: SignalSource, hasCombination: Bool) {
        if nowPressed, !isPressed {
            pollReleaseStreak = 0
            sawEventReleaseCandidate = false
            isPressed = true
            isCancelled = hasCombination
            ErloLogger.debug("hotkey_down source=\(source) blocked_by_combo=\(hasCombination)")
            if isCancelled {
                onCancel()
            } else {
                onKeyDown()
            }
            return
        }

        if nowPressed, isPressed {
            if pollReleaseStreak > 0 {
                ErloLogger.debug("hotkey_recovered source=\(source) streak=\(pollReleaseStreak)")
            }
            pollReleaseStreak = 0
            sawEventReleaseCandidate = false
            if hasCombination { cancelPress(source: source, reason: "sampled_combo") }
            return
        }

        if !nowPressed, isPressed {
            if source != .poll {
                sawEventReleaseCandidate = true
                pollReleaseStreak = max(1, pollReleaseStreak)
                return
            }

            pollReleaseStreak += 1
            // Without a release event, require 24 clear polls (~840 ms) to ride out transient key-state loss.
            let releaseThreshold = sawEventReleaseCandidate ? pollReleaseThreshold : (pollReleaseThreshold * 6)
            if pollReleaseStreak == (sawEventReleaseCandidate ? 2 : 1) {
                ErloLogger.debug("hotkey_poll keys_up=true option_flag=\(currentModifierFlags().contains(modifierFlag))"
                    + " threshold=\(releaseThreshold)")
            }
            if pollReleaseStreak < releaseThreshold {
                return
            }

            if isOptionPressedIncludingFallback() {
                ErloLogger.debug("hotkey_recheck held=true streak=\(pollReleaseStreak)")
                pollReleaseStreak = 0
                sawEventReleaseCandidate = false
                return
            }

            ErloLogger.debug("hotkey_up source=poll event_candidate=\(sawEventReleaseCandidate) streak=\(pollReleaseStreak)"
                + " option_flag=\(currentModifierFlags().contains(modifierFlag)) cancelled=\(isCancelled)")
            pollReleaseStreak = 0
            sawEventReleaseCandidate = false
            isPressed = false
            isCancelled = false
            // Release closes even a cancelled hold; it must not be treated as transcription.
            onKeyUp()
        }
    }

    private func isRightOptionPressed() -> Bool {
        keyIsPressed(keyCode)
    }

    private func isOptionPressedIncludingFallback() -> Bool {
        // Per-key samples can both drop out. The unsided flag can sustain an
        // existing hold (including the final release recheck), never start one.
        keyIsPressed(keyCode) || keyIsPressed(optionFallbackKeyCode) || currentModifierFlags().contains(modifierFlag)
    }

    private func keyIsPressed(_ code: Int64) -> Bool {
        keyState(code)
    }
}

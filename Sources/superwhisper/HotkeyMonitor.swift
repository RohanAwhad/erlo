import AppKit
import ApplicationServices
import Foundation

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
        case event
        case poll
    }

    private let keyCode: Int64
    private let modifierFlag: CGEventFlags
    private let onKeyDown: Handler
    private let onKeyUp: Handler
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?
    private var pollTimer: Timer?
    private(set) var backendDescription = "none"
    private(set) var hasEventTap = false
    private(set) var hasGlobalMonitor = false
    private var isPressed = false
    private var pollReleaseStreak = 0
    private var sawEventReleaseCandidate = false

    private let pollIntervalSeconds = 0.035
    private let pollReleaseThreshold = 4

    init(keyCode: Int64, modifierFlag: CGEventFlags, onKeyDown: @escaping Handler, onKeyUp: @escaping Handler) {
        self.keyCode = keyCode
        self.modifierFlag = modifierFlag
        self.onKeyDown = onKeyDown
        self.onKeyUp = onKeyUp
    }

    /// True when at least one event-driven backend is active. The poll backend
    /// always starts, so its presence alone does not indicate a healthy monitor.
    var hasEventDrivenBackend: Bool {
        hasEventTap || hasGlobalMonitor
    }

    func start() -> Bool {
        stop()

        var backends: [String] = []
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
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

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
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
        isPressed = false
        pollReleaseStreak = 0
        sawEventReleaseCandidate = false
    }

    deinit {
        stop()
    }

    private func handleNSEvent(_ event: NSEvent) {
        guard event.type == .flagsChanged else {
            return
        }

        let eventKeyCode = Int64(event.keyCode)
        guard eventKeyCode == keyCode else {
            return
        }

        let nowPressed = event.modifierFlags.contains(.option)
        processPressedState(nowPressed, source: .event)
    }

    private func handle(eventType: CGEventType, event: CGEvent) {
        if eventType == .tapDisabledByTimeout || eventType == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return
        }

        guard eventType == .flagsChanged else {
            return
        }

        let eventKeyCode = event.getIntegerValueField(.keyboardEventKeycode)
        guard eventKeyCode == keyCode else {
            return
        }

        let nowPressed = event.flags.contains(modifierFlag)
        processPressedState(nowPressed, source: .event)
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: pollIntervalSeconds, repeats: true) { [weak self] _ in
            guard let self else {
                return
            }

            let nowPressed = self.isPressed ? self.isOptionPressedIncludingFallback() : self.isRightOptionPressed()
            self.processPressedState(nowPressed, source: .poll)
        }
        if let pollTimer {
            RunLoop.main.add(pollTimer, forMode: .common)
        }
    }

    private func processPressedState(_ nowPressed: Bool, source: SignalSource) {
        if nowPressed, !isPressed {
            pollReleaseStreak = 0
            sawEventReleaseCandidate = false
            isPressed = true
            onKeyDown()
            return
        }

        if nowPressed, isPressed {
            pollReleaseStreak = 0
            sawEventReleaseCandidate = false
            return
        }

        if !nowPressed, isPressed {
            if source == .event {
                sawEventReleaseCandidate = true
                pollReleaseStreak = max(1, pollReleaseStreak)
                return
            }

            pollReleaseStreak += 1
            let releaseThreshold = sawEventReleaseCandidate ? pollReleaseThreshold : (pollReleaseThreshold * 6)
            if pollReleaseStreak < releaseThreshold {
                return
            }

            if isOptionPressedIncludingFallback() {
                pollReleaseStreak = 0
                return
            }

            pollReleaseStreak = 0
            sawEventReleaseCandidate = false
            isPressed = false
            onKeyUp()
        }
    }

    private func isRightOptionPressed() -> Bool {
        keyIsPressed(keyCode)
    }

    private func isOptionPressedIncludingFallback() -> Bool {
        keyIsPressed(keyCode) || keyIsPressed(optionFallbackKeyCode)
    }

    private func keyIsPressed(_ code: Int64) -> Bool {
        let keyCode = CGKeyCode(code)
        return CGEventSource.keyState(.hidSystemState, key: keyCode) || CGEventSource.keyState(.combinedSessionState, key: keyCode)
    }
}

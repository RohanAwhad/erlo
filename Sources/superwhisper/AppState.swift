import AVFoundation
import Foundation

enum MicrophonePermission: Equatable {
    case granted
    case notRequested
    case denied
    case restricted
    case unknown

    init(authorizationStatus: AVAuthorizationStatus) {
        switch authorizationStatus {
        case .authorized:
            self = .granted
        case .notDetermined:
            self = .notRequested
        case .denied:
            self = .denied
        case .restricted:
            self = .restricted
        @unknown default:
            self = .unknown
        }
    }

    var isGranted: Bool {
        self == .granted
    }

    var displayText: String {
        switch self {
        case .granted:
            return "granted"
        case .notRequested:
            return "not requested"
        case .denied:
            return "denied"
        case .restricted:
            return "restricted"
        case .unknown:
            return "unknown"
        }
    }
}

enum MonitoringAction: Equatable {
    case start
    case stop
    case keep
}

enum MainTab: String, Equatable, Sendable {
    case setup
    case history
}

/// SD-008 derivation from the typed insertion and history results. No status-string parsing.
enum DictationStatusText {
    static func output(insertion: TextPaster.OutputResult, history: HistoryRecordOutcome) -> String {
        switch (insertion, history) {
        case (.inserted, .saved):
            return "inserted at the cursor"
        case let (.inserted, .failed(failure)):
            return "inserted at the cursor, but the history save failed — \(historyFailure(failure))"
        case let (.notInserted(reason), .saved):
            return "saved to history — \(insertionGuidance(reason))"
        case let (.notInserted(reason), .failed(failure)):
            return "couldn't insert (\(insertionReason(reason))) and the history save failed — \(historyFailure(failure)); check the history file and log"
        }
    }

    static func insertionReason(_ failure: TextInsertionFailure) -> String {
        switch failure {
        case .postEventAccessMissing: return "Accessibility/PostEvent access missing"
        case .typingFailed: return "typing at the cursor failed"
        }
    }

    private static func insertionGuidance(_ failure: TextInsertionFailure) -> String {
        switch failure {
        case .postEventAccessMissing:
            return "grant Accessibility/PostEvent access to insert at the cursor"
        case .typingFailed:
            return "couldn't type at the cursor; check the target app accepts text input"
        }
    }

    private static func historyFailure(_ failure: HistoryStoreFailure) -> String {
        switch failure {
        case .unreadableExistingFile: return "the history file is unreadable"
        case .writeFailed: return "the history file could not be written"
        }
    }
}

struct AppState {
    var config: AppConfig?
    var microphonePermission: MicrophonePermission = .notRequested
    var accessibilityTrusted = false
    var postEventAccess = false
    var listenEventAccess = false
    var hotkeyDownCount = 0
    var hotkeyUpCount = 0
    var hotkeyBackendDescription = "none"
    var isMonitoring = false
    var runtimeOverride: String?
    var dictationShortcutFailure: ConfigPersistenceFailure?
    var permissionText = "Permissions: checking..."
    var runtimeText = "Status: starting..."
    var diagnosticsText = "Diagnostics: not run yet"
    var setup = ProviderSetupState()
    var monitoringIsPending: Bool = false
    var dictation = DictationProjection()
    var needsControllerReconfiguration: Bool = false
    var shouldReconfigureController: Bool { needsControllerReconfiguration && !dictation.isBusy }
    var login = LoginPolicy()
    var advancedIsExpanded = false
    var selectedMainTab: MainTab = .setup
    var history = HistoryProjection()

    /// The binding the next dictation session uses (SD-013): the saved config's setting, not
    /// the installed monitor's binding, which lags while an R-006 rebuild is deferred.
    var savedDictationShortcut: DictationShortcutSetting {
        setup.saved?.dictationShortcut ?? .`default`
    }

    var activeDictationShortcut: DictationShortcut {
        savedDictationShortcut.effective
    }

    var dictationStatus: String? {
        let shortcut = activeDictationShortcut.displayName
        if dictation.latest?.phase == .recording { return "Recording — release \(shortcut) to transcribe" }
        if dictation.latest?.phase == .transcribing { return "Transcribing…" }
        guard let outcome = dictation.outcome else { return nil }
        switch outcome {
        case .failedToStart: return "Couldn't start microphone recording"
        case .shortHold: return "Hold \(shortcut) slightly longer"
        case .missingAudio: return "Captured audio is missing"
        case .emptyTranscript: return "No transcription returned"
        case let .transcriptionFailed(reason): return "Transcription failed — \(reason)"
        case let .output(insertion, history):
            return DictationStatusText.output(insertion: insertion, history: history)
        case .cancelled: return "Dictation stopped"
        }
    }

    var setupReadiness: SetupReadiness {
        SetupReadiness(engineConfigured: config != nil, microphoneGranted: microphonePermission.isGranted,
                       accessibilityTrusted: accessibilityTrusted, postEventAccess: postEventAccess,
                       listenEventAccess: listenEventAccess, isMonitoring: isMonitoring,
                       monitoringIsPending: monitoringIsPending,
                       dictationShortcut: activeDictationShortcut)
    }
}

struct AppRefreshSnapshot: Equatable {
    let hasConfig: Bool
    let microphonePermission: MicrophonePermission
    let accessibilityTrusted: Bool
    let postEventAccess: Bool
    let listenEventAccess: Bool
    let hotkeyDownCount: Int
    let hotkeyUpCount: Int
    let hotkeyBackendDescription: String
    let isMonitoring: Bool
}

enum AppBehavior {
    static func monitoringAction(
        hasConfig: Bool,
        microphonePermission: MicrophonePermission,
        isMonitoring: Bool
    ) -> MonitoringAction {
        if !hasConfig || !microphonePermission.isGranted {
            return isMonitoring ? .stop : .keep
        }

        return isMonitoring ? .keep : .start
    }

    static func permissionText(for snapshot: AppRefreshSnapshot) -> String {
        let accessibilityText: String
        if snapshot.accessibilityTrusted {
            accessibilityText = "granted"
        } else if snapshot.hotkeyDownCount > 0 || snapshot.hotkeyUpCount > 0 {
            accessibilityText = "fallback active"
        } else {
            accessibilityText = "missing"
        }

        let postEventText = snapshot.postEventAccess ? "granted" : "missing"

        return "Permissions: microphone \(snapshot.microphonePermission.displayText), accessibility \(accessibilityText), post-events \(postEventText), input monitoring required for hotkey (events down/up: \(snapshot.hotkeyDownCount)/\(snapshot.hotkeyUpCount), backend: \(snapshot.hotkeyBackendDescription))"
    }

    static func runtimeText(for snapshot: AppRefreshSnapshot, runtimeOverride: String?,
                            shortcut: DictationShortcut = .rightOption) -> String {
        if let runtimeOverride {
            return runtimeOverride
        }

        if !snapshot.hasConfig {
            return "Status: paste API key and click Save API Key"
        }

        if !snapshot.microphonePermission.isGranted {
            return "Status: click Request Microphone"
        }

        if snapshot.isMonitoring {
            if snapshot.accessibilityTrusted {
                return "Status: ready - hold \(shortcut.displayName)"
            }

            return "Status: ready (accessibility check shows missing; hotkey is active)"
        }

        if snapshot.accessibilityTrusted {
            return "Status: global hotkey unavailable; enable Input Monitoring, then return to Echo"
        }

        return "Status: global hotkey unavailable; enable Input Monitoring (accessibility may still show missing)"
    }
}

enum DictationPhase: Equatable, Sendable {
    case idle
    case recording
    case transcribing
}

struct DictationState {
    var phase: DictationPhase = .idle
    var recordingStartTime: Date?
}

enum DictationKeyDownDecision: Equatable {
    case startRecording
    case busy
}

enum DictationKeyUpDecision: Equatable {
    case idlePrompt
    case ignoreShortHold
    case missingAudio
    case transcribe(audioURL: URL, byteCount: Int)
}

enum DictationBehavior {
    static let minimumHoldSeconds: TimeInterval = 0.15

    static func keyDownDecision(for phase: DictationPhase) -> DictationKeyDownDecision {
        phase == .idle ? .startRecording : .busy
    }

    static func keyUpDecision(
        for phase: DictationPhase,
        heldFor: TimeInterval,
        audioURL: URL?,
        byteCount: Int
    ) -> DictationKeyUpDecision {
        guard phase == .recording else {
            return .idlePrompt
        }

        guard heldFor >= minimumHoldSeconds else {
            return .ignoreShortHold
        }

        guard let audioURL else {
            return .missingAudio
        }

        return .transcribe(audioURL: audioURL, byteCount: byteCount)
    }
}

enum PermissionPane: String, Equatable {
    case accessibility = "Privacy_Accessibility"
    case inputMonitoring = "Privacy_ListenEvent"

    var settingsURL: URL? {
        URL(string: "x-apple.systempreferences:com.apple.preference.security?\(rawValue)")
    }
}

enum PermissionGuidance {
    /// Which System Settings pane the user must visit to finish granting access.
    ///
    /// macOS silently ignores `CGRequest*Access()` when a TCC record is stale rather
    /// than "not determined" — the normal state after a rebuild — so no prompt ever
    /// appears and the app has to send the user to the pane itself.
    ///
    /// Accessibility comes first because PostEvent (which it covers) is required for
    /// typing at the cursor; Input Monitoring only affects hotkey release latency.
    static func paneToOpen(
        accessibilityTrusted: Bool,
        postEventAccess: Bool,
        listenEventAccess: Bool
    ) -> PermissionPane? {
        if !accessibilityTrusted || !postEventAccess {
            return .accessibility
        }

        if !listenEventAccess {
            return .inputMonitoring
        }

        return nil
    }

    static func statusMessage(for pane: PermissionPane?) -> String {
        guard let pane else {
            return "Status: permissions granted"
        }

        switch pane {
        case .accessibility:
            return "Status: post-events missing - enable Echo in Accessibility, then relaunch"
        case .inputMonitoring:
            return "Status: enable Echo in Input Monitoring for a faster hotkey"
        }
    }
}

import Foundation

struct SetupDraft: Equatable, Sendable {
    var provider: TranscriptionProvider
    var apiKey: String
    var project: String
    var location: String
    var model: String

    init(config: AppConfig = AppConfig()) {
        provider = config.provider
        apiKey = config.apiKey
        project = config.geminiProject
        location = config.geminiLocation
        model = config.geminiModel
    }

    func config(preserving saved: AppConfig, normalize: Bool) -> AppConfig {
        let project = normalize ? project.trimmingCharacters(in: .whitespacesAndNewlines) : project
        let location = normalize ? location.trimmingCharacters(in: .whitespacesAndNewlines) : location
        let model = normalize ? model.trimmingCharacters(in: .whitespacesAndNewlines) : model
        return AppConfig(provider: provider,
                         apiKey: normalize ? apiKey.trimmingCharacters(in: .whitespacesAndNewlines) : apiKey,
                         model: saved.model, endpoint: saved.endpoint, geminiProject: project,
                         geminiLocation: normalize && location.isEmpty ? AppConfig.defaultGeminiLocation : location,
                         geminiModel: normalize && model.isEmpty ? AppConfig.defaultGeminiModel : model,
                         malformedEndpointOverride: saved.malformedEndpointOverride,
                         liveTranscriptionEnabled: saved.liveTranscriptionEnabled)
    }
}

enum ConnectionState: Equatable, Sendable {
    case untested
    case testing(ConnectionIdentity)
    case connected(ConnectionReceipt)
    case failed(ConnectionFailure)
}

struct ProviderSetupState: Sendable {
    private(set) var saved: AppConfig?
    private(set) var draft = SetupDraft()
    private(set) var configRevision: UInt64 = 0
    private(set) var authRevision: UInt64 = 0
    private(set) var connection: ConnectionState = .untested
    private(set) var saveFailure: ConfigPersistenceFailure?
    private var authContext: UUID?

    var isDirty: Bool {
        guard let saved else { return true }
        return !draft.config(preserving: saved, normalize: false).hasSameConnectionSettings(as: saved)
    }

    var canTest: Bool {
        guard let saved, saved.isReady, !isDirty else { return false }
        if case .testing = connection { return false }
        return (try? ProviderConnection.buildRequest(config: saved).get()) != nil
    }

    var isConnected: Bool {
        guard !isDirty, let saved, case let .connected(receipt) = connection else { return false }
        return receipt.provider == saved.provider && receipt.model == saved.selectedModel
    }

    /// Restores a previously persisted successful API check for the current saved
    /// settings. Persistence is best-effort and advisory only: never a setup blocker.
    mutating func restoreConnection(_ receipt: ConnectionReceipt) {
        guard case .untested = connection, !isDirty, let saved,
              receipt.provider == saved.provider,
              receipt.model == saved.selectedModel else { return }
        connection = .connected(receipt)
    }

    mutating func edit(_ updated: SetupDraft) {
        let baseline = saved ?? AppConfig()
        let old = draft.config(preserving: baseline, normalize: false)
        let new = updated.config(preserving: baseline, normalize: false)
        draft = updated
        if !old.hasSameConnectionSettings(as: new) { invalidateConfig() }
        saveFailure = nil
    }

    mutating func observeSaved(_ config: AppConfig?, authContext observedContext: UUID? = nil) {
        let changed: Bool
        if let old = saved, let config { changed = !old.hasSameConnectionSettings(as: config) }
        else { changed = (saved == nil) != (config == nil) }
        let wasDirty = isDirty
        saved = config
        if changed {
            invalidateConfig()
            // Revision 1 is the first observed config: seed the draft even though
            // the empty draft counted as dirty while `saved` was nil (isDirty == true),
            // or the loaded settings would never reach the editor.
            if !wasDirty || configRevision == 1 { draft = SetupDraft(config: config ?? AppConfig()) }
        }
        if config?.provider == .gemini, authContext != observedContext {
            authContext = observedContext
            authRevision &+= 1
            connection = .untested
        }
    }

    mutating func savedSettings(_ result: Result<AppConfig, ConfigPersistenceFailure>) {
        switch result {
        case let .failure(failure): saveFailure = failure
        case let .success(config):
            saved = config
            draft = SetupDraft(config: config)
            saveFailure = nil
            invalidateConfig()
        }
    }

    mutating func beginTest(requestID: UUID = UUID()) -> ConnectionRequest? {
        guard canTest, let saved else { return nil }
        let identity = ConnectionIdentity(requestID: requestID, configRevision: configRevision, authRevision: authRevision)
        connection = .testing(identity)
        return ConnectionRequest(identity: identity, config: saved)
    }

    mutating func completeTest(_ identity: ConnectionIdentity, result: Result<ConnectionReceipt, ConnectionFailure>) {
        guard case let .testing(active) = connection, active == identity,
              identity.configRevision == configRevision, identity.authRevision == authRevision,
              !isDirty, let saved else { return }
        switch result {
        case let .success(receipt):
            guard receipt.provider == saved.provider, receipt.model == saved.selectedModel else {
                connection = .failed(.malformedSuccess)
                return
            }
            connection = .connected(receipt)
        case let .failure(failure): connection = .failed(failure)
        }
    }

    mutating func cancelTest() { connection = .untested }

    private mutating func invalidateConfig() {
        configRevision &+= 1
        connection = .untested
    }
}

/// A provider Test is advisory: `.engine` means valid provider settings are saved,
/// never that the live API check has passed (that result is shown separately and
/// persisted as a receipt).
enum SetupBlocker: String, CaseIterable, Equatable, Sendable {
    case engine, microphone, keyboardOutput, inputMonitoring, hotkey
}

struct SetupReadiness: Equatable, Sendable {
    let blockers: [SetupBlocker]
    let isChecking: Bool
    var remainingSteps: Int { blockers.count }
    var isSetupComplete: Bool { blockers.isEmpty && !isChecking }
    var guidance: String {
        if isChecking { return "Checking hotkey availability…" }
        if isSetupComplete { return "Ready — hold right Option to dictate; release to transcribe and insert" }
        return "\(remainingSteps) \(remainingSteps == 1 ? "step" : "steps") left"
    }

    init(engineConfigured: Bool, microphoneGranted: Bool, accessibilityTrusted: Bool,
         postEventAccess: Bool, listenEventAccess: Bool, isMonitoring: Bool, monitoringIsPending: Bool) {
        var blockers: [SetupBlocker] = []
        if !engineConfigured { blockers.append(.engine) }
        if !microphoneGranted { blockers.append(.microphone) }
        if !accessibilityTrusted || !postEventAccess { blockers.append(.keyboardOutput) }
        if !listenEventAccess { blockers.append(.inputMonitoring) }
        if !isMonitoring && !monitoringIsPending { blockers.append(.hotkey) }
        self.blockers = blockers
        self.isChecking = monitoringIsPending
    }
}

struct DictationHudPresentation: Equatable, Sendable {
    let phase: DictationPhase
    let elapsedSeconds: TimeInterval
    let engineLabel: String
    let levels: [Float]
    let previewText: String?
}

struct DictationProjection {
    private(set) var controllerGeneration: UUID?
    private(set) var latest: DictationUpdate?
    private(set) var levels: [Float] = []
    private(set) var outcome: DictationOutcome?
    private(set) var preview: LiveTranscriptPreview?

    var isBusy: Bool { latest?.phase == .recording || latest?.phase == .transcribing }
    var recording: DictationUpdate? { latest?.phase == .recording ? latest : nil }

    var hudPresentation: DictationHudPresentation? {
        guard let latest, latest.phase == .recording || latest.phase == .transcribing else { return nil }
        return DictationHudPresentation(
            phase: latest.phase,
            elapsedSeconds: latest.elapsedSeconds,
            engineLabel: latest.engineLabel,
            levels: levels,
            previewText: preview?.text
        )
    }

    mutating func replaceController(_ generation: UUID?) {
        controllerGeneration = generation
        latest = nil
        levels = []
        preview = nil
    }

    mutating func accept(_ update: DictationUpdate) {
        guard update.controllerGeneration == controllerGeneration else { return }
        var isNewSession = false
        if let latest {
            guard update.sequence > latest.sequence else { return }
            if update.sessionID == latest.sessionID {
                guard !(latest.phase == .transcribing && update.phase == .recording),
                      !(latest.phase == .idle && update.phase != .idle) else { return }
            } else {
                // Sequence is controller-global: a new session may overtake the prior idle callback.
                isNewSession = true
            }
        }
        latest = update
        if isNewSession {
            levels = []
            preview = nil
        }
        if let value = update.normalizedLevel, update.phase == .recording {
            levels = RecordingMeter.history(appending: value, to: levels)
        }
        if update.phase == .idle {
            levels = []
            preview = nil
        } else if let updatePreview = update.preview {
            preview = updatePreview
        }
        if let value = update.outcome { outcome = value }
    }
}

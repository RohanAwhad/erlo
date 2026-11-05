import AppKit
import CoreGraphics

@MainActor
final class EchoWindowController: NSWindowController, NSWindowDelegate, NSTextFieldDelegate {
    var onDraftEdited: ((SetupDraft) -> Void)?
    var onSaveSettings: (() -> Void)?
    var onSelectProvider: ((TranscriptionProvider) -> Void)?
    var onTestConnection: (() -> Void)?
    var onRequestMicrophone: (() -> Void)?
    var onRequestAccessibility: (() -> Void)?
    var onRequestInputMonitoring: (() -> Void)?
    var onRefreshStatus: (() -> Void)?
    var onRunDiagnostics: (() -> Void)?
    var onRunOutputTest: (() -> Void)?
    var onOpenPrivacySettings: (() -> Void)?
    var onRetryLogin: (() -> Void)?
    var onLoginEnabled: ((Bool) -> Void)?
    var onAdvancedChanged: ((Bool) -> Void)?
    var onMainTabChanged: ((MainTab) -> Void)?
    var onHistoryCopy: ((TranscriptionHistoryEntry) -> Void)?
    var onHistoryClear: (() -> Void)?
    var onShortcutCaptured: ((DictationShortcut) -> Void)?
    var onShortcutReset: (() -> Void)?
    /// R-004/SD-008: the runtime must ignore the installed monitor while this card records.
    var onShortcutCaptureActiveChanged: ((Bool) -> Void)?

    /// Injected capture seams (SD-008): tests push synthetic inputs and never install a local
    /// key monitor. `heldModifierState` seeds the draft so a pre-held modifier reads as held
    /// (M1-005) instead of as a fresh press.
    var makeCaptureSource: () -> any ShortcutCaptureSource = { LocalKeyCaptureSource() }
    var heldModifierState: () -> (keys: [DictationModifierKey], flags: Set<DictationShortcutModifier>) = {
        EchoWindowController.liveHeldModifierState()
    }

    private enum ShortcutCaptureFailure: String {
        case sourceUnavailable = "Couldn't start shortcut capture. Close apps that capture keystrokes, then try again."
    }

    private let providerControl = NSSegmentedControl()
    private let apiKeyField = NSSecureTextField()
    private let projectField = NSTextField()
    private let locationField = NSTextField()
    private let modelField = NSTextField()
    private let bannerLabel = NSTextField(wrappingLabelWithString: "Checking setup…")
    private let connectionLabel = NSTextField(labelWithString: "Not tested")
    private let connectionDetail = NSTextField(wrappingLabelWithString: "Save settings, then test the selected provider.")
    private let saveDetail = NSTextField(wrappingLabelWithString: "")
    private let microphoneStatus = NSTextField(labelWithString: "Not requested")
    private let microphoneDetail = NSTextField(wrappingLabelWithString: "")
    private let accessibilityStatus = NSTextField(labelWithString: "Needs action")
    private let accessibilityDetail = NSTextField(wrappingLabelWithString: "")
    private let inputStatus = NSTextField(labelWithString: "Needs action")
    private let inputDetail = NSTextField(wrappingLabelWithString: "")
    private let hotkeyDetail = NSTextField(wrappingLabelWithString: "")
    private let shortcutValue = NSTextField(labelWithString: "right Option")
    private let shortcutDetail = NSTextField(wrappingLabelWithString: "")
    private let subtitleLabel = NSTextField(wrappingLabelWithString: "Hold right Option to dictate. Release to transcribe and insert.")
    private let loginStatus = NSTextField(labelWithString: "Checking…")
    private let loginDetail = NSTextField(wrappingLabelWithString: "")
    private let readyHint = NSTextField(wrappingLabelWithString: "Complete the setup checks above, then hold right Option to dictate.")
    private let runtimeLabel = NSTextField(wrappingLabelWithString: "Status: starting…")
    private let diagnosticsLabel = NSTextField(wrappingLabelWithString: "Diagnostics: not run yet")
    private let editUndoManager = UndoManager()
    private let setupScroll = NSScrollView()
    private let historyPage = HistoryPageView()
    private var isRendering = false
    private var lastRenderedState: AppState?
    // `nonisolated(unsafe)` only so deinit can release (tear down) the source; every mutation
    // still happens on the main actor in the capture methods and `windowWillClose`.
    nonisolated(unsafe) private var captureSource: (any ShortcutCaptureSource)?
    private var captureDraft = ShortcutCaptureDraft()
    private var isRecordingShortcut = false
    private var isShortcutCaptureActive = false
    private var captureNotice: String?
    private var captureFailure: ShortcutCaptureFailure?

    private lazy var tabSelector: NSSegmentedControl = {
        let control = NSSegmentedControl(labels: ["Setup", "History"], trackingMode: .selectOne,
                                         target: self, action: #selector(tabPressed))
        control.segmentDistribution = .fillEqually
        control.selectedSegment = 0
        identify(control, "main-tab-selector", "Main window tab")
        return control
    }()

    private lazy var saveButton = button("Save API Key", "save-settings", #selector(savePressed))
    private lazy var shortcutRecordButton = button("Record shortcut", "shortcut-record", #selector(shortcutRecordPressed))
    private lazy var shortcutResetButton = button("Reset to default", "shortcut-reset", #selector(shortcutResetPressed))
    private lazy var testButton = button("Test", "test-connection", #selector(testPressed))
    private lazy var microphoneButton = button("Grant", "request-microphone", #selector(microphonePressed))
    private lazy var accessibilityButton = button("Grant", "request-accessibility", #selector(accessibilityPressed))
    private lazy var inputButton = button("Grant", "request-input-monitoring", #selector(inputPressed))
    private lazy var retryLoginButton = button("Retry", "retry-login", #selector(retryLoginPressed))
    private lazy var loginSwitch: NSButton = {
        let control = NSButton(checkboxWithTitle: "Start Echo at login", target: self, action: #selector(loginPressed))
        identify(control, "login-enabled", "Desired start at login preference")
        control.allowsMixedState = false
        return control
    }()
    private lazy var advancedButton: NSButton = {
        let control = NSButton(checkboxWithTitle: "Advanced diagnostics", target: self, action: #selector(advancedPressed))
        identify(control, "advanced-disclosure", "Advanced diagnostics")
        return control
    }()
    private lazy var openAIRow = vertical([
        label("API key", secondary: true), apiKeyField,
    ], alignment: .centerX)
    private lazy var geminiRows = vertical([
        fieldRow("Project", projectField), fieldRow("Location", locationField), fieldRow("Model", modelField),
    ])
    private lazy var advancedContent = vertical([
        horizontal([
            button("Refresh Status", "refresh-status", #selector(refreshPressed)),
            button("Run Diagnostics", "run-diagnostics", #selector(diagnosticsPressed)),
        ]),
        horizontal([
            button("Run Output Test", "run-output-test", #selector(outputPressed)),
            button("Open Privacy Settings", "open-privacy-settings", #selector(privacyPressed)),
        ]),
        diagnosticsLabel,
    ])

    init() {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.defaultContentSize()),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Echo"
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 640, height: 560)
        // The setup page is tall; keep the default on screen on laptop displays,
        // then center it instead of leaving AppKit's bottom-left placement.
        window.center()
        super.init(window: window)
        window.delegate = self
        setupUI()
    }

    /// Preferred setup-page height, clamped to the current screen's visible frame.
    static func defaultContentSize() -> NSSize {
        let width: CGFloat = 700
        let preferredHeight: CGFloat = 860
        guard let visible = NSScreen.main?.visibleFrame else {
            return NSSize(width: width, height: preferredHeight)
        }
        return NSSize(width: width, height: min(preferredHeight, max(560, visible.height - 40)))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { editUndoManager }

    func render(_ state: AppState) {
        isRendering = true
        defer { isRendering = false }
        lastRenderedState = state
        let shortcutLabel = state.activeDictationShortcut.displayName
        let showingSetup = state.selectedMainTab == .setup
        tabSelector.selectedSegment = showingSetup ? 0 : 1
        setupScroll.isHidden = !showingSetup
        historyPage.isHidden = showingSetup
        historyPage.render(state.history)
        let setup = state.setup
        let draft = setup.draft
        providerControl.selectedSegment = TranscriptionProvider.allCases.firstIndex(of: draft.provider) ?? 0
        setText(apiKeyField, draft.apiKey)
        setText(projectField, draft.project)
        setText(locationField, draft.location)
        setText(modelField, draft.model)
        openAIRow.isHidden = draft.provider != .openai
        geminiRows.isHidden = draft.provider != .gemini
        saveButton.title = draft.provider == .openai ? "Save API Key" : "Save Gemini Settings"
        testButton.isEnabled = setup.canTest
        testButton.title = "Test"
        connectionLabel.textColor = .secondaryLabelColor
        if setup.isConnected, case let .connected(receipt) = setup.connection {
            connectionLabel.stringValue = "Connected"
            connectionLabel.textColor = .systemGreen
            connectionDetail.stringValue = "API checked · \(receipt.testedAt.formatted(date: .abbreviated, time: .shortened))\n\(receipt.provider.displayName) · \(receipt.model). This check does not verify audio, billing or cursor insertion."
        } else if setup.isDirty {
            connectionLabel.stringValue = "Not tested"
            connectionDetail.stringValue = "Save changes to test."
        } else {
            switch setup.connection {
            case .testing:
                connectionLabel.stringValue = "Testing…"
                connectionDetail.stringValue = "Checking the saved provider settings. No audio is sent."
                testButton.title = "Testing…"
            case let .failed(failure):
                connectionLabel.stringValue = "Check failed"
                connectionLabel.textColor = .systemOrange
                connectionDetail.stringValue = failure.message
                testButton.title = "Retry Test"
            case .untested, .connected:
                connectionLabel.stringValue = "Not tested"
                connectionDetail.stringValue = setup.canTest
                    ? "Optional: test the saved settings to check this provider's API. Dictation works without it."
                    : "Test unavailable — save valid settings and check the selected model or endpoint."
            }
        }
        switch setup.saveFailure {
        case .invalidExistingConfig: saveDetail.stringValue = "Couldn't save — the existing configuration is unreadable. It was not replaced. Move it aside to recover (docs/SETUP.md §12.1)."
        case .invalidProviderSettings: saveDetail.stringValue = "Couldn't save — enter an API key or Gemini project for the selected provider."
        case .writeFailed: saveDetail.stringValue = "Couldn't save settings. Check configuration file access, then retry."
        case nil: saveDetail.stringValue = ""
        }
        saveDetail.isHidden = setup.saveFailure == nil

        let readiness = state.setupReadiness
        bannerLabel.stringValue = readiness.guidance
        bannerLabel.superview?.layer?.backgroundColor = (readiness.isSetupComplete
            ? NSColor.systemGreen.withAlphaComponent(0.13) : NSColor.systemOrange.withAlphaComponent(0.16)).cgColor
        subtitleLabel.stringValue = "Hold \(shortcutLabel) to dictate. Release to transcribe and insert."
        identify(subtitleLabel, "setup-subtitle", "\(shortcutLabel) dictation guidance")
        readyHint.stringValue = readiness.isSetupComplete ? readiness.guidance
            : "Complete the setup checks above, then hold \(shortcutLabel) to dictate. Release to transcribe and insert."
        identify(readyHint, "ready-hint", "\(shortcutLabel) dictation instruction")
        microphoneStatus.stringValue = state.microphonePermission.isGranted ? "Granted" : state.microphonePermission.displayText.capitalized
        microphoneStatus.textColor = state.microphonePermission.isGranted ? .systemGreen : .secondaryLabelColor
        microphoneButton.isHidden = state.microphonePermission.isGranted
        switch state.microphonePermission {
        case .granted: microphoneDetail.stringValue = "Microphone access is granted."
        case .notRequested: microphoneDetail.stringValue = "Allow microphone access to record dictation."
        case .denied: microphoneDetail.stringValue = "Enable Echo in Privacy & Security → Microphone, then refresh."
        case .restricted: microphoneDetail.stringValue = "Microphone access is restricted by system policy."
        case .unknown: microphoneDetail.stringValue = "Microphone status is unknown. Refresh or check Privacy Settings."
        }
        let keyboardGranted = !readiness.blockers.contains(.keyboardOutput)
        accessibilityStatus.stringValue = keyboardGranted ? "Granted" : "Needs action"
        accessibilityStatus.textColor = keyboardGranted ? .systemGreen : .secondaryLabelColor
        accessibilityButton.isHidden = keyboardGranted
        if keyboardGranted {
            accessibilityDetail.stringValue = "Accessibility and PostEvent access granted for cursor insertion."
        } else if state.accessibilityTrusted {
            accessibilityDetail.stringValue = "Accessibility is granted, but PostEvent access is missing. Toggle Echo off and on in Accessibility; Echo re-checks when you return. If it still shows missing, quit and reopen Echo. Until PostEvent is granted, dictation is saved to the History tab instead of being inserted; grant Accessibility/PostEvent to insert at the cursor."
        } else {
            accessibilityDetail.stringValue = "Grant Accessibility for cursor insertion. Enable Echo in Accessibility; Echo re-checks when you return. If it still shows missing, quit and reopen Echo. PostEvent access: \(state.postEventAccess ? "granted" : "missing"). Until insertion works, transcripts are saved to the History tab."
        }
        inputStatus.stringValue = state.listenEventAccess ? "Granted" : "Needs action"
        inputStatus.textColor = state.listenEventAccess ? .systemGreen : .secondaryLabelColor
        inputButton.isHidden = state.listenEventAccess
        inputDetail.stringValue = state.listenEventAccess ? "Input Monitoring access is granted."
            : "Enable Echo in Input Monitoring; Echo re-checks when you return. If it still shows missing, quit and reopen Echo. The polling fallback may still work, with slower release detection."
        if readiness.isChecking {
            hotkeyDetail.stringValue = "Checking hotkey availability…"
        } else if readiness.blockers.contains(.hotkey) {
            hotkeyDetail.stringValue = "Hotkey unavailable for \(shortcutLabel) — save valid settings, grant Microphone, then refresh. Check Input Monitoring and reopen Echo if needed."
        } else {
            hotkeyDetail.stringValue = "Hotkey active · backend: \(state.hotkeyBackendDescription) · binding: \(shortcutLabel). Setup checks and runtime fallback availability are separate."
        }
        renderShortcut(state)
        renderLogin(state.login)
        advancedButton.state = state.advancedIsExpanded ? .on : .off
        advancedContent.isHidden = !state.advancedIsExpanded
        runtimeLabel.stringValue = state.dictationStatus ?? state.runtimeText
        diagnosticsLabel.stringValue = "\(state.diagnosticsText)\nDefault diagnostics log: ~/logs/echo_diagnostics.log\nBackend: \(state.hotkeyBackendDescription) · down/up: \(state.hotkeyDownCount)/\(state.hotkeyUpCount)\nPostEvent: \(state.postEventAccess ? "granted" : "missing") · Input Monitoring: \(state.listenEventAccess ? "granted" : "missing")\n\(state.permissionText)"
        window?.contentView?.layoutSubtreeIfNeeded()
    }

    private func renderLogin(_ login: LoginPolicy) {
        loginSwitch.state = (login.desired ?? true) ? .on : .off
        let observed: String
        loginStatus.textColor = .secondaryLabelColor
        switch login.observed?.status {
        case .enabled:
            observed = "On"
            if login.pending == nil && login.failure == nil { loginStatus.textColor = .systemGreen }
        case .disabled: observed = "Off"
        case .requiresApproval: observed = "Needs approval"
        case .unavailable: observed = "Unavailable"
        case nil: observed = "Not yet observed"
        }
        loginStatus.stringValue = observed
        var details = ["Actual system status: \(observed)."]
        if let desired = login.desired { details.append("Requested: \(desired ? "On" : "Off").") }
        else { details.append("Defaults on after setup is complete; choose Off anytime.") }
        if let pending = login.pending {
            switch pending {
            case .saving: details.append("Saving preference…")
            case .reconciling: details.append("Updating login registration…")
            }
        } else if login.query != nil || login.isLoadingPreference { details.append("Checking…") }
        if case let .unavailable(reason) = login.observed?.status { details.append(reason) }
        if login.observed?.status == .requiresApproval { details.append("Approve Echo in System Settings → General → Login Items, then Retry.") }
        if let failure = login.failure {
            let action: String
            switch failure.operation {
            case .enable: action = "enable"
            case .disable: action = "disable"
            case .loadPreference: action = "load preference"
            case .persistPreference: action = "save preference"
            case .refresh: action = "check status"
            }
            details.append("Couldn't \(action) — \(failure.reason)")
        }
        loginDetail.stringValue = details.joined(separator: " ")
        retryLoginButton.isHidden = login.failure == nil && login.observed?.status != .requiresApproval
        retryLoginButton.isEnabled = login.pending == nil && !login.isLoadingPreference
    }

    func controlTextDidChange(_ notification: Notification) {
        guard !isRendering else { return }
        var draft = SetupDraft()
        let index = providerControl.selectedSegment
        guard TranscriptionProvider.allCases.indices.contains(index) else { return }
        draft.provider = TranscriptionProvider.allCases[index]
        draft.apiKey = apiKeyField.stringValue
        draft.project = projectField.stringValue
        draft.location = locationField.stringValue
        draft.model = modelField.stringValue
        onDraftEdited?(draft)
    }

    @objc private func savePressed() { onSaveSettings?() }
    @objc private func testPressed() { onTestConnection?() }
    @objc private func microphonePressed() { onRequestMicrophone?() }
    @objc private func accessibilityPressed() { onRequestAccessibility?() }
    @objc private func inputPressed() { onRequestInputMonitoring?() }
    @objc private func refreshPressed() { onRefreshStatus?() }
    @objc private func diagnosticsPressed() { onRunDiagnostics?() }
    @objc private func outputPressed() { onRunOutputTest?() }
    @objc private func privacyPressed() { onOpenPrivacySettings?() }
    @objc private func retryLoginPressed() { onRetryLogin?() }
    @objc private func loginPressed() { onLoginEnabled?(loginSwitch.state == .on) }
    @objc private func advancedPressed() { onAdvancedChanged?(advancedButton.state == .on) }
    @objc private func tabPressed() { onMainTabChanged?(tabSelector.selectedSegment == 1 ? .history : .setup) }
    @objc private func providerPressed() {
        let index = providerControl.selectedSegment
        guard TranscriptionProvider.allCases.indices.contains(index) else { return }
        onSelectProvider?(TranscriptionProvider.allCases[index])
    }

    @objc private func shortcutRecordPressed() {
        isRecordingShortcut ? cancelShortcutCapture() : beginShortcutCapture()
    }

    @objc private func shortcutResetPressed() {
        cancelShortcutCapture()
        captureFailure = nil
        onShortcutReset?()
        refreshShortcutDisplay()
    }

    private func beginShortcutCapture() {
        guard !isRecordingShortcut else { return }
        let source = makeCaptureSource()
        guard source.start(onEvent: { [weak self] input in self?.receiveShortcutCapture(input) }) else {
            // SR4-N07: a failed start stays out of the recording state and reports a typed detail.
            source.stop()
            setShortcutCaptureActive(false)
            captureFailure = .sourceUnavailable
            refreshShortcutDisplay()
            return
        }
        // M1-005: seed from currently held modifiers so their release is not misread as a press.
        let seed = heldModifierState()
        captureSource = source
        captureDraft = ShortcutCaptureDraft(heldModifierKeys: seed.keys,
                                            activeModifiers: seed.flags,
                                            downModifierKeys: Set(seed.keys))
        captureFailure = nil
        captureNotice = nil
        isRecordingShortcut = true
        setShortcutCaptureActive(true)
        refreshShortcutDisplay()
    }

    private func receiveShortcutCapture(_ input: ShortcutCaptureInput) {
        guard isRecordingShortcut else { return }
        switch ShortcutCaptureReducer.apply(input, to: &captureDraft) {
        case .pending:
            captureNotice = nil
            refreshShortcutDisplay()
        case let .captured(shortcut):
            cancelShortcutCapture()
            onShortcutCaptured?(shortcut)
        case .cancelled:
            cancelShortcutCapture()
        case .ignored:
            if input.keyCode == 57 {
                captureNotice = "Caps Lock can't be bound. Press another combination."
            }
            refreshShortcutDisplay()
        }
    }

    private func cancelShortcutCapture() {
        captureSource?.stop()
        captureSource = nil
        captureDraft = ShortcutCaptureDraft()
        captureNotice = nil
        isRecordingShortcut = false
        setShortcutCaptureActive(false)
        refreshShortcutDisplay()
    }

    // Single funnel for the capture gate; every exit path releases it. The delegate wires the
    // callback to `MainPageRuntime.setCaptureActive`.
    private func setShortcutCaptureActive(_ active: Bool) {
        guard isShortcutCaptureActive != active else { return }
        isShortcutCaptureActive = active
        onShortcutCaptureActiveChanged?(active)
    }

    private func refreshShortcutDisplay() {
        guard let lastRenderedState else { return }
        renderShortcut(lastRenderedState)
        window?.contentView?.layoutSubtreeIfNeeded()
    }

    private func renderShortcut(_ state: AppState) {
        shortcutValue.stringValue = state.activeDictationShortcut.displayName
        shortcutRecordButton.title = isRecordingShortcut ? "Cancel" : "Record shortcut"
        shortcutRecordButton.setAccessibilityLabel(isRecordingShortcut ? "Cancel shortcut recording" : "Record shortcut")
        let detail = shortcutDetailText(state)
        shortcutDetail.stringValue = detail
        shortcutDetail.isHidden = detail.isEmpty
    }

    private func shortcutDetailText(_ state: AppState) -> String {
        if isRecordingShortcut {
            var lines = ["Press the combination you want to hold. Escape cancels."]
            let held = captureDraft.heldModifierKeys.map(\.displayName).joined(separator: " + ")
            if !held.isEmpty { lines.append("Held: \(held)") }
            if let captureNotice { lines.append(captureNotice) }
            return lines.joined(separator: "\n")
        }
        if let captureFailure { return captureFailure.rawValue }
        if let failure = state.dictationShortcutFailure {
            switch failure {
            case .invalidExistingConfig:
                return "Couldn't save the shortcut — the existing configuration is unreadable. It was not replaced. Move it aside to recover (docs/SETUP.md §12.1)."
            case .invalidProviderSettings:
                return "Couldn't save the shortcut — the provider settings are invalid."
            case .writeFailed:
                return "Couldn't save the shortcut. Check configuration file access, then retry."
            }
        }
        if case .unreadable = state.savedDictationShortcut {
            return "Saved shortcut couldn't be read; using right Option until you record a new one."
        }
        return ShortcutReservedClassifier.warningText(for: state.activeDictationShortcut) ?? ""
    }

    func windowWillClose(_ notification: Notification) {
        cancelShortcutCapture()
    }

    deinit {
        // Releasing the source runs its own deinit teardown (LocalKeyCaptureSource removes its
        // local monitor); `stop()` is main-actor-isolated and cannot be called from deinit. The
        // capture gate is released on window close, and the delegate retains this controller for
        // the app lifetime.
        captureSource = nil
    }

    private static func liveHeldModifierState() -> (keys: [DictationModifierKey], flags: Set<DictationShortcutModifier>) {
        let flags = DictationShortcutModifier.modifiers(in: NSEvent.modifierFlags)
        let keys = DictationModifierKey.allCases.filter { key in
            let code = CGKeyCode(key.keyCode)
            return CGEventSource.keyState(.hidSystemState, key: code)
                || CGEventSource.keyState(.combinedSessionState, key: code)
        }
        return (DictationModifierKey.normalizedKeys(keys), flags)
    }

    private func setupUI() {
        guard let content = window?.contentView else { return }
        content.identifier = NSUserInterfaceItemIdentifier("setup-page")
        tabSelector.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(tabSelector)
        setupScroll.identifier = NSUserInterfaceItemIdentifier("setup-scroll")
        setupScroll.hasVerticalScroller = true
        setupScroll.drawsBackground = false
        setupScroll.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(setupScroll)
        historyPage.translatesAutoresizingMaskIntoConstraints = false
        historyPage.isHidden = true
        content.addSubview(historyPage)
        historyPage.onCopy = { [weak self] entry in self?.onHistoryCopy?(entry) }
        historyPage.onClear = { [weak self] in self?.onHistoryClear?() }
        NSLayoutConstraint.activate([
            tabSelector.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            tabSelector.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            tabSelector.widthAnchor.constraint(equalToConstant: 300),
            setupScroll.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            setupScroll.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            setupScroll.topAnchor.constraint(equalTo: tabSelector.bottomAnchor, constant: 8),
            setupScroll.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            historyPage.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            historyPage.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            historyPage.topAnchor.constraint(equalTo: setupScroll.topAnchor),
            historyPage.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        let document = SetupDocumentView()
        document.translatesAutoresizingMaskIntoConstraints = false
        setupScroll.documentView = document
        document.widthAnchor.constraint(equalTo: setupScroll.contentView.widthAnchor).isActive = true

        let title = label("Echo")
        title.font = .systemFont(ofSize: 32, weight: .bold)
        title.alignment = .center
        identify(title, "setup-title", "Echo")
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 0
        subtitleLabel.lineBreakMode = .byWordWrapping
        subtitleLabel.alignment = .center
        identify(subtitleLabel, "setup-subtitle", "right Option dictation guidance")
        for field in [bannerLabel, connectionDetail, saveDetail, microphoneDetail, accessibilityDetail,
                      inputDetail, hotkeyDetail, loginDetail, diagnosticsLabel, shortcutDetail] {
            field.preferredMaxLayoutWidth = 528
            field.maximumNumberOfLines = 0
            field.lineBreakMode = .byWordWrapping
        }
        readyHint.preferredMaxLayoutWidth = 560
        runtimeLabel.preferredMaxLayoutWidth = 560
        identify(bannerLabel, "readiness-banner", "Setup readiness")
        bannerLabel.font = .systemFont(ofSize: 15, weight: .medium)
        let banner = inset(bannerLabel, id: "readiness-card", color: .systemOrange.withAlphaComponent(0.16))

        providerControl.segmentCount = TranscriptionProvider.allCases.count
        for (index, provider) in TranscriptionProvider.allCases.enumerated() {
            providerControl.setLabel(provider.displayName, forSegment: index)
        }
        providerControl.trackingMode = .selectOne
        providerControl.segmentDistribution = .fillEqually
        providerControl.target = self
        providerControl.action = #selector(providerPressed)
        identify(providerControl, "provider-selector", "Transcription provider")
        configureField(apiKeyField, "openai-api-key", "OpenAI API key", placeholder: "Paste OpenAI API key")
        apiKeyField.widthAnchor.constraint(equalToConstant: 460).isActive = true
        configureField(projectField, "gemini-project", "Gemini project", placeholder: "GCP project id")
        configureField(locationField, "gemini-location", "Gemini location", placeholder: AppConfig.defaultGeminiLocation)
        configureField(modelField, "gemini-model", "Gemini model", placeholder: AppConfig.defaultGeminiModel)
        identify(connectionLabel, "connection-status", "Provider connection status")
        identify(connectionDetail, "connection-detail", "API check details")
        identify(saveDetail, "save-error", "Settings save error")
        saveDetail.textColor = .systemOrange
        let engine = card("AI engine", "engine-card", [
            horizontal([label("Speech-to-text backend", secondary: true), spacer(), connectionLabel]),
            providerControl, openAIRow, geminiRows,
            horizontal([saveButton, spacer(), testButton]), connectionDetail, saveDetail,
        ])
        let microphone = card("Microphone", "microphone-card", [
            horizontal([label("Microphone"), spacer(), microphoneStatus, microphoneButton]), microphoneDetail,
        ])
        let keyboard = card("Keyboard access", "keyboard-card", [
            horizontal([label("Accessibility"), spacer(), accessibilityStatus, accessibilityButton]),
            accessibilityDetail, separator(),
            horizontal([label("Input Monitoring"), spacer(), inputStatus, inputButton]), inputDetail,
            separator(), hotkeyDetail,
        ])
        identify(microphoneStatus, "microphone-status", "Microphone permission")
        identify(microphoneDetail, "microphone-detail", "Microphone guidance")
        identify(accessibilityStatus, "accessibility-status", "Keyboard output permission")
        identify(accessibilityDetail, "accessibility-detail", "Accessibility and PostEvent guidance")
        identify(inputStatus, "input-monitoring-status", "Input Monitoring permission")
        identify(inputDetail, "input-monitoring-detail", "Input Monitoring guidance")
        identify(hotkeyDetail, "hotkey-status", "Hotkey availability")
        identify(shortcutValue, "shortcut-value", "Current dictation shortcut")
        identify(shortcutDetail, "shortcut-detail", "Dictation shortcut details")
        shortcutDetail.textColor = .systemOrange
        let shortcut = card("Dictation shortcut", "shortcut-card", [
            horizontal([label("Hold to dictate", secondary: true), spacer(), shortcutValue]),
            horizontal([shortcutRecordButton, spacer(), shortcutResetButton]),
            shortcutDetail,
        ])
        identify(loginStatus, "login-status", "Observed login status")
        identify(loginDetail, "login-detail", "Login preference and system status")
        let login = card("Launch at login", "login-card", [
            horizontal([loginSwitch, spacer(), loginStatus, retryLoginButton]), loginDetail,
        ])
        identify(readyHint, "ready-hint", "right Option dictation instruction")
        readyHint.alignment = .center
        readyHint.isSelectable = false
        readyHint.target = nil
        readyHint.action = nil
        identify(runtimeLabel, "runtime-feedback", "Latest dictation outcome")
        identify(advancedContent, "advanced-content", "Advanced diagnostics tools")
        identify(diagnosticsLabel, "diagnostics-detail", "Diagnostics and backend information")
        advancedContent.isHidden = true
        saveDetail.isHidden = true
        shortcutDetail.isHidden = true
        let column = vertical([
            title, subtitleLabel, banner, engine, microphone, keyboard, shortcut, login,
            readyHint, runtimeLabel, advancedButton, advancedContent,
        ], spacing: 18)
        identify(column, "setup-column", "Grouped setup")
        column.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(column)
        NSLayoutConstraint.activate([
            column.widthAnchor.constraint(equalToConstant: 560),
            column.centerXAnchor.constraint(equalTo: document.centerXAnchor),
            column.topAnchor.constraint(equalTo: document.topAnchor, constant: 28),
            column.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -28),
        ])
    }

    private func configureField(_ field: NSTextField, _ id: String, _ name: String, placeholder: String) {
        identify(field, id, name)
        field.placeholderString = placeholder
        field.delegate = self
        field.isEditable = true
        field.isSelectable = true
        field.usesSingleLineMode = true
        field.lineBreakMode = .byClipping
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
    }

    private func setText(_ field: NSTextField, _ value: String) {
        if field.stringValue != value { field.stringValue = value }
    }

    private func identify(_ view: NSView, _ id: String, _ name: String) {
        view.identifier = NSUserInterfaceItemIdentifier(id)
        view.setAccessibilityLabel(name)
    }

    private func label(_ text: String, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.textColor = secondary ? .secondaryLabelColor : .labelColor
        field.maximumNumberOfLines = 0
        field.lineBreakMode = .byWordWrapping
        return field
    }

    private func button(_ title: String, _ id: String, _ action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        identify(button, id, title)
        return button
    }

    private func vertical(_ views: [NSView], alignment: NSLayoutConstraint.Attribute = .leading, spacing: CGFloat = 10) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = alignment
        stack.spacing = spacing
        if alignment == .leading {
            for view in views {
                view.translatesAutoresizingMaskIntoConstraints = false
                view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            }
        }
        return stack
    }

    private func horizontal(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 10
        return stack
    }

    private func spacer() -> NSView {
        let view = NSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }

    private func separator() -> NSView {
        let line = NSBox()
        line.boxType = .separator
        return line
    }

    private func fieldRow(_ title: String, _ field: NSTextField) -> NSView {
        let title = label(title, secondary: true)
        title.widthAnchor.constraint(equalToConstant: 70).isActive = true
        return horizontal([title, field])
    }

    private func card(_ title: String, _ id: String, _ views: [NSView]) -> NSView {
        let heading = label(title)
        heading.font = .systemFont(ofSize: 17, weight: .semibold)
        return inset(vertical([heading] + views), id: id, color: .controlBackgroundColor)
    }

    private func inset(_ view: NSView, id: String, color: NSColor) -> NSView {
        let container = NSView()
        identify(container, id, id.replacingOccurrences(of: "-", with: " "))
        container.wantsLayer = true
        container.layer?.backgroundColor = color.cgColor
        container.layer?.cornerRadius = 12
        container.layer?.borderWidth = 1
        container.layer?.borderColor = NSColor.separatorColor.cgColor
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            view.topAnchor.constraint(equalTo: container.topAnchor, constant: 14),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -14),
        ])
        return container
    }
}

private final class SetupDocumentView: NSView {
    override var isFlipped: Bool { true }
}

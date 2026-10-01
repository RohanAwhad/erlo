import AppKit

@MainActor
final class EchoWindowController: NSWindowController, NSWindowDelegate {
    var onSaveAPIKey: ((String) -> Void)?
    var onRequestMicrophone: (() -> Void)?
    var onRequestAccessibility: (() -> Void)?
    var onRefreshStatus: (() -> Void)?
    var onRunDiagnostics: (() -> Void)?
    var onRunOutputTest: (() -> Void)?
    var onSelectProvider: ((TranscriptionProvider) -> Void)?

    private let providerPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let apiKeyField = NSSecureTextField()
    private let permissionLabel = NSTextField(labelWithString: "Permissions: checking...")
    private let runtimeLabel = NSTextField(labelWithString: "Status: starting...")
    private let diagnosticsLabel = NSTextField(labelWithString: "Diagnostics: not run yet")
    private let editUndoManager = UndoManager()

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 430),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Echo"
        window.center()
        super.init(window: window)
        window.delegate = self
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    /// Backs the Edit menu's Undo/Redo items, which are otherwise disabled
    /// because nothing else vends an undo manager for this window.
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        editUndoManager
    }

    func setAPIKey(_ apiKey: String) {
        apiKeyField.stringValue = apiKey
    }

    func setProvider(_ provider: TranscriptionProvider) {
        if let index = TranscriptionProvider.allCases.firstIndex(of: provider) {
            providerPopUp.selectItem(at: index)
        }
    }

    func update(permissionText: String, runtimeText: String) {
        permissionLabel.stringValue = permissionText
        runtimeLabel.stringValue = runtimeText
    }

    func updateDiagnostics(_ text: String) {
        diagnosticsLabel.stringValue = text
    }

    @objc private func saveAPIKeyPressed() {
        onSaveAPIKey?(apiKeyField.stringValue)
    }

    @objc private func requestMicrophonePressed() {
        onRequestMicrophone?()
    }

    @objc private func requestAccessibilityPressed() {
        onRequestAccessibility?()
    }

    @objc private func refreshPressed() {
        onRefreshStatus?()
    }

    @objc private func runDiagnosticsPressed() {
        onRunDiagnostics?()
    }

    @objc private func runOutputTestPressed() {
        onRunOutputTest?()
    }

    @objc private func openPrivacySettingsPressed() {
        let settingsURL = URL(fileURLWithPath: "/System/Applications/System Settings.app")
        NSWorkspace.shared.open(settingsURL)
    }

    @objc private func providerChanged() {
        let index = providerPopUp.indexOfSelectedItem
        let providers = TranscriptionProvider.allCases
        guard providers.indices.contains(index) else {
            return
        }
        onSelectProvider?(providers[index])
    }

    private func setupUI() {
        guard let contentView = window?.contentView else {
            return
        }

        let titleLabel = NSTextField(labelWithString: "Echo")
        titleLabel.font = NSFont.systemFont(ofSize: 30, weight: .semibold)

        let subtitleLabel = NSTextField(labelWithString: "Hold right option to record. Release to transcribe and paste.")
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 2

        apiKeyField.placeholderString = "Paste OpenAI API key"

        let providerLabel = NSTextField(labelWithString: "Transcription provider:")
        providerPopUp.removeAllItems()
        providerPopUp.addItems(withTitles: TranscriptionProvider.allCases.map(\.displayName))
        providerPopUp.target = self
        providerPopUp.action = #selector(providerChanged)
        let providerRow = NSStackView(views: [providerLabel, providerPopUp])
        providerRow.orientation = .horizontal
        providerRow.spacing = 10
        providerRow.alignment = .centerY

        let saveButton = NSButton(title: "Save API Key", target: self, action: #selector(saveAPIKeyPressed))
        let micButton = NSButton(title: "Request Microphone", target: self, action: #selector(requestMicrophonePressed))
        let accessibilityButton = NSButton(title: "Request Accessibility", target: self, action: #selector(requestAccessibilityPressed))
        let openSettingsButton = NSButton(title: "Open Privacy Settings", target: self, action: #selector(openPrivacySettingsPressed))
        let refreshButton = NSButton(title: "Refresh Status", target: self, action: #selector(refreshPressed))
        let diagnosticsButton = NSButton(title: "Run Diagnostics", target: self, action: #selector(runDiagnosticsPressed))
        let outputTestButton = NSButton(title: "Run Output Test", target: self, action: #selector(runOutputTestPressed))

        let firstRow = NSStackView(views: [saveButton, refreshButton, diagnosticsButton, outputTestButton])
        firstRow.orientation = .horizontal
        firstRow.spacing = 10
        firstRow.alignment = .centerY

        let secondRow = NSStackView(views: [micButton, accessibilityButton, openSettingsButton])
        secondRow.orientation = .horizontal
        secondRow.spacing = 10
        secondRow.alignment = .centerY

        permissionLabel.maximumNumberOfLines = 3
        permissionLabel.lineBreakMode = .byWordWrapping
        runtimeLabel.maximumNumberOfLines = 3
        runtimeLabel.lineBreakMode = .byWordWrapping
        diagnosticsLabel.maximumNumberOfLines = 6
        diagnosticsLabel.lineBreakMode = .byWordWrapping
        diagnosticsLabel.textColor = .secondaryLabelColor

        let stack = NSStackView(views: [
            titleLabel,
            subtitleLabel,
            providerRow,
            apiKeyField,
            firstRow,
            secondRow,
            permissionLabel,
            runtimeLabel,
            diagnosticsLabel,
        ])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
        ])
    }
}

import AppKit
import ApplicationServices
import AVFoundation
import Foundation

@MainActor
final class EchoAppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: GlobalModifierMonitor?
    private var controller: DictationController?
    private var windowController: EchoWindowController?
    private let store = AppStore()
    private lazy var speechHud = SpeechHudController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let windowController = EchoWindowController()
        windowController.onSaveAPIKey = { [weak self] apiKey in
            self?.saveAPIKey(apiKey)
        }
        windowController.onSaveGeminiSettings = { [weak self] project, location, model in
            self?.saveGeminiSettings(project: project, location: location, model: model)
        }
        windowController.onRequestMicrophone = { [weak self] in
            self?.dispatch(.microphonePermissionRequestTapped)
        }
        windowController.onRequestAccessibility = { [weak self] in
            self?.dispatch(.accessibilityPermissionRequestTapped)
        }
        windowController.onRequestInputMonitoring = { [weak self] in
            self?.dispatch(.inputMonitoringPermissionRequestTapped)
        }
        windowController.onOpenServicesSettings = { [weak self] in
            self?.openServicesSettings()
        }
        windowController.onRefreshStatus = { [weak self] in
            self?.refreshState()
        }
        windowController.onRunDiagnostics = { [weak self] in
            self?.dispatch(.diagnosticsRequested)
        }
        windowController.onRunOutputTest = { [weak self] in
            self?.dispatch(.outputTestRequested)
        }
        windowController.onSelectProvider = { [weak self] provider in
            self?.selectProvider(provider)
        }

        self.windowController = windowController

        // First launch with no config: seed credentials from the user's shell
        // profiles so they can start dictating without editing JSON.
        ShellEnvSeed.seedIfConfigMissing()

        // Prefill every field with persisted values -> zshrc/env scan ->
        // defaults, so seeded/edited values show even when the config is not
        // runnable yet or is missing a field an older version defaulted.
        let display = AppConfig.loadForDisplay()
        let scanned = ShellEnvSeed.scanValuesAtDefaultPaths()
        let apiKey = display.flatMap { $0.apiKey.isEmpty ? nil : $0.apiKey }
            ?? ShellEnvSeed.openAIKey(in: scanned)
            ?? ""
        let geminiProject = display.flatMap { $0.geminiProject.isEmpty ? nil : $0.geminiProject }
            ?? ShellEnvSeed.geminiProject(in: scanned)
            ?? ""

        windowController.setAPIKey(apiKey)
        windowController.setProvider(display?.provider ?? .openai)
        windowController.setGeminiSettings(
            project: geminiProject,
            location: display?.geminiLocation ?? AppConfig.defaultGeminiLocation,
            model: display?.geminiModel ?? AppConfig.defaultGeminiModel
        )

        EchoLogger.log(
            "app_prefill provider=\(display?.provider.rawValue ?? "openai") openai_key=\(apiKey.isEmpty ? "none" : "set") gemini_project=\(geminiProject.isEmpty ? "none" : geminiProject)"
        )

        windowController.showWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)

        // Register the "Speak with Echo" Services provider. The NSServices
        // declaration lives in the bundle Info.plist (see scripts/), so the menu
        // item appears only from an installed .app, not from `swift run`.
        NSApplication.shared.servicesProvider = self
        NSUpdateDynamicServices()

        EchoLogger.log("echo launch; log_path=\(EchoLogger.logFileURL.path)")
        dispatch(.diagnosticsUpdated("Diagnostics log: \(EchoLogger.logFileURL.path)"))

        refreshState()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    /// Persists the chosen provider and rebuilds the monitor so the next
    /// dictation uses the new provider's transcriber.
    private func selectProvider(_ provider: TranscriptionProvider) {
        guard AppConfig.save(provider: provider) else {
            EchoLogger.log("provider_save_failed provider=\(provider.rawValue)")
            refreshState(runtimeOverride: "Status: could not save provider selection")
            return
        }

        EchoLogger.log("provider_selected=\(provider.rawValue)")
        stopMonitoring()
        refreshState(runtimeOverride: "Status: provider set to \(provider.displayName)")
    }

    private func saveAPIKey(_ apiKey: String) {
        guard AppConfig.save(apiKey: apiKey) else {
            EchoLogger.log("api_key_save_failed")
            refreshState(runtimeOverride: "Status: API key is required")
            return
        }

        EchoLogger.log("api_key_saved")
        refreshState(runtimeOverride: "Status: API key saved")
    }

    /// Persists the Vertex fields and rebuilds the monitor so the next
    /// dictation uses them (mirrors `selectProvider`).
    private func saveGeminiSettings(project: String, location: String, model: String) {
        guard AppConfig.save(geminiProject: project, geminiLocation: location, geminiModel: model) else {
            EchoLogger.log("gemini_settings_save_failed")
            refreshState(runtimeOverride: "Status: Gemini project id is required")
            return
        }

        EchoLogger.log("gemini_settings_saved project=\(project) location=\(location) model=\(model)")
        stopMonitoring()
        refreshState(runtimeOverride: "Status: Gemini settings saved")
    }

    /// Services entry point ("Speak with Echo"): macOS hands us the current
    /// selection on the pasteboard. Routes the text through the store like any
    /// other event; the empty case is reported, never silent (R9).
    @objc func speakSelection(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString>?
    ) {
        let text = pasteboard.string(forType: .string) ?? ""
        EchoLogger.log("speak_service_invoked chars=\(text.count)")
        dispatch(.speakSelectionRequested(text))
    }

    /// Summarizes then synthesizes the selection in the background, surfacing
    /// progress and any failure in the playback panel. Uses `loadForDisplay()`
    /// so Speak works even when the selected transcription provider is OpenAI;
    /// a missing Gemini project is reported as not-configured (R9, SD-2).
    private func runSpeak(text: String) {
        speechHud.showStatus("Summarizing…")
        let config = AppConfig.loadForDisplay() ?? AppConfig()
        let speak = SpeechFactory.makeSpeak(config: config)

        Task { @MainActor [weak self] in
            let result = await speak(text)
            guard let self else {
                return
            }
            switch result {
            case let .success(url):
                EchoLogger.log("speak_present file=\(url.lastPathComponent)")
                self.speechHud.present(audioURL: url)
            case let .failure(error):
                EchoLogger.log("speak_failed reason=\(error.shortReason)")
                self.speechHud.showStatus("Couldn't speak: \(error.shortReason)")
            }
        }
    }

    private func buildOutputTestReport(token: String) -> OutputTestReport {
        let frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
        let axTrusted = AXIsProcessTrusted()
        let postEventAccess = CGPreflightPostEventAccess()
        let listenEventAccess = CGPreflightListenEventAccess()

        EchoLogger.log("output_test begin token=\(token) frontmost=\(frontmostBundleID) ax=\(axTrusted) post=\(postEventAccess) listen=\(listenEventAccess)")

        let result = TextPaster.pasteAtCursor(token)
        let clipboardMatches = NSPasteboard.general.string(forType: .string) == token

        let lines = [
            "OUTPUT TEST token=\(token)",
            "INFO frontmost=\(frontmostBundleID)",
            "INFO ax_trusted=\(axTrusted)",
            "INFO post_event_access=\(postEventAccess)",
            "INFO listen_event_access=\(listenEventAccess)",
            "INFO method=\(result.method.rawValue)",
            "INFO clipboard_matches=\(clipboardMatches)",
            "TIP if token did not appear at cursor, posting keystrokes is blocked for target app",
        ]

        return OutputTestReport(
            diagnosticsText: lines.joined(separator: "\n"),
            method: result.method.rawValue
        )
    }

    private func buildDiagnosticsReport() -> [String] {
        var lines: [String] = []

        let hasConfig = AppConfig.load() != nil
        lines.append(hasConfig ? "PASS config found" : "FAIL config missing")

        let microphoneStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        let microphoneStatusText: String
        switch microphoneStatus {
        case .authorized:
            microphoneStatusText = "authorized"
        case .notDetermined:
            microphoneStatusText = "not_determined"
        case .denied:
            microphoneStatusText = "denied"
        case .restricted:
            microphoneStatusText = "restricted"
        @unknown default:
            microphoneStatusText = "unknown"
        }
        lines.append("INFO microphone status=\(microphoneStatusText)")

        let accessibilityTrusted = AXIsProcessTrusted()
        lines.append("INFO accessibility trusted=\(accessibilityTrusted)")
        lines.append("INFO post-event access=\(CGPreflightPostEventAccess())")
        lines.append("INFO listen-event access=\(CGPreflightListenEventAccess())")

        let monitorProbe = GlobalModifierMonitor(
            keyCode: rightOptionKeyCode,
            modifierFlag: .maskAlternate,
            onKeyDown: {},
            onKeyUp: {}
        )
        _ = monitorProbe.start()
        let probeBackend = monitorProbe.backendDescription
        let hasEventDrivenBackend = monitorProbe.hasEventDrivenBackend
        monitorProbe.stop()
        lines.append(
            hasEventDrivenBackend
                ? "PASS hotkey monitor start (event-driven backend active)"
                : "WARN hotkey monitor start (poll fallback only; release may lag)"
        )
        lines.append("INFO hotkey backend=\(probeBackend)")

        let recorderProbe = AudioRecorder()
        let didStartRecorder = recorderProbe.start()
        usleep(180_000)
        let recorderURL = recorderProbe.stop()

        if didStartRecorder, let recorderURL {
            let size = (try? FileManager.default.attributesOfItem(atPath: recorderURL.path)[.size] as? NSNumber)?.intValue ?? 0
            lines.append(size > 0 ? "PASS audio capture probe bytes=\(size)" : "FAIL audio capture probe empty")
            try? FileManager.default.removeItem(at: recorderURL)
        } else {
            lines.append("FAIL audio capture probe start")
        }

        lines.append("INFO hotkey events down/up=\(store.state.hotkeyDownCount)/\(store.state.hotkeyUpCount)")
        lines.append("INFO log file=\(EchoLogger.logFileURL.path)")
        lines.append("TIP hold right option for 1s and click Refresh Status")

        return lines
    }

    private func refreshState(runtimeOverride: String? = nil) {
        let effects = store.send(
            .refreshEnvironment(
                config: AppConfig.load(),
                microphonePermission: MicrophonePermission(
                    authorizationStatus: AVCaptureDevice.authorizationStatus(for: .audio)
                ),
                accessibilityTrusted: AXIsProcessTrusted(),
                postEventAccess: CGPreflightPostEventAccess(),
                listenEventAccess: CGPreflightListenEventAccess(),
                isMonitoring: monitor != nil,
                backendDescription: monitor?.backendDescription ?? "none",
                runtimeOverride: runtimeOverride
            )
        )

        apply(effects: effects)
        renderState()

        if let runtimeOverride {
            EchoLogger.log("runtime_override=\(runtimeOverride)")
        }
    }

    private func startMonitoringIfNeeded() -> Bool {
        if monitor != nil {
            return true
        }

        guard let config = store.state.config else {
            return false
        }

        EchoLogger.log("transcriber_provider=\(config.provider.rawValue)")
        let controller = DictationController(
            transcribe: TranscriberFactory.makeTranscribe(config: config),
            providerLabel: config.provider.displayName,
            onStatus: { [weak self] message in
                Task { @MainActor in
                    EchoLogger.log("dictation_status \(message)")
                    self?.dispatch(.runtimeOverrideUpdated(message))
                }
            }
        )
        let monitor = GlobalModifierMonitor(
            keyCode: rightOptionKeyCode,
            modifierFlag: .maskAlternate,
            onKeyDown: { [weak self] in
                Task { @MainActor in
                    guard let self else {
                        return
                    }
                    self.dispatch(.hotkeyDownObserved)
                    EchoLogger.log("hotkey_down count=\(self.store.state.hotkeyDownCount)")
                }
                Task {
                    await controller.handleKeyDown()
                }
            },
            onKeyUp: { [weak self] in
                Task { @MainActor in
                    guard let self else {
                        return
                    }
                    self.dispatch(.hotkeyUpObserved)
                    EchoLogger.log("hotkey_up count=\(self.store.state.hotkeyUpCount)")
                }
                Task {
                    await controller.handleKeyUp()
                }
            }
        )

        guard monitor.start() else {
            EchoLogger.log("monitor_start_failed")
            return false
        }

        EchoLogger.log("monitor_started backend=\(monitor.backendDescription)")

        self.controller = controller
        self.monitor = monitor
        return true
    }

    private func stopMonitoring() {
        monitor?.stop()
        monitor = nil
        controller = nil
    }

    private func dispatch(_ event: AppEvent) {
        let effects = store.send(event)
        apply(effects: effects)
        renderState()
    }

    private func apply(effects: [AppEffect]) {
        for effect in effects {
            switch effect {
            case .startMonitoring:
                let didStart = startMonitoringIfNeeded()
                if !didStart {
                    stopMonitoring()
                }

                _ = store.send(
                    .monitoringUpdated(
                        isMonitoring: monitor != nil,
                        backendDescription: monitor?.backendDescription ?? "none"
                    )
                )
            case .stopMonitoring:
                stopMonitoring()
                _ = store.send(.monitoringUpdated(isMonitoring: false, backendDescription: "none"))
            case .requestMicrophonePermission:
                let status = AVCaptureDevice.authorizationStatus(for: .audio)
                EchoLogger.log("microphone_request status=\(status.rawValue)")
                if status == .notDetermined {
                    AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
                        DispatchQueue.main.async {
                            self?.refreshState()
                        }
                    }
                } else {
                    refreshState()
                }
            case .requestAccessibilityPermission:
                requestAccessibilityPermissions()
            case .requestInputMonitoringPermission:
                requestInputMonitoringPermission()
            case .runDiagnostics:
                let diagnosticsLines = buildDiagnosticsReport()
                EchoLogger.log("diagnostics_run \(diagnosticsLines.joined(separator: " | "))")
                dispatch(.diagnosticsCompleted(diagnosticsLines.joined(separator: "\n")))
            case .prepareOutputTest:
                let delaySeconds: TimeInterval = 2.5
                let token = "echo-output-test-\(Int(Date().timeIntervalSince1970))"
                EchoLogger.log("output_test scheduled token=\(token) delay=\(delaySeconds)")
                dispatch(.outputTestPrepared(token: token, delaySeconds: delaySeconds))
            case let .executeOutputTest(token, delaySeconds):
                DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds) { [weak self] in
                    guard let self else {
                        return
                    }
                    let report = self.buildOutputTestReport(token: token)
                    self.dispatch(.outputTestCompleted(report))
                }
            case let .speakSelection(text):
                runSpeak(text: text)
            }
        }
    }

    /// Requests each permission independently, then opens the System Settings pane
    /// that can actually resolve whatever is still missing.
    ///
    /// macOS silently ignores `CGRequest*Access()` when a TCC record is stale rather
    /// than "not determined" — which is exactly the state after a rebuild. No prompt
    /// appears, so a prompt-only implementation looks like a no-op precisely when the
    /// button is needed most.
    private func requestAccessibilityPermissions() {
        let trustedBefore = AXIsProcessTrusted()
        EchoLogger.log("accessibility_request trusted_before=\(trustedBefore)")

        if !trustedBefore {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }

        let listenGranted = CGRequestListenEventAccess()
        let postGranted = CGRequestPostEventAccess()
        EchoLogger.log("accessibility_request result post=\(postGranted) listen=\(listenGranted)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { [weak self] in
            guard let self else {
                return
            }

            let pane = PermissionGuidance.paneToOpen(
                accessibilityTrusted: AXIsProcessTrusted(),
                postEventAccess: CGPreflightPostEventAccess(),
                listenEventAccess: CGPreflightListenEventAccess()
            )

            EchoLogger.log("accessibility_request unresolved_pane=\(pane?.rawValue ?? "none")")
            self.refreshState(runtimeOverride: PermissionGuidance.statusMessage(for: pane))

            if let pane {
                self.openSystemSettingsPane(pane)
            }
        }
    }

    /// Requests the Input Monitoring (listen event) grant, falling back to the
    /// System Settings pane when macOS silently ignores the request (stale TCC
    /// record rather than "not determined", the usual case after a rebuild).
    private func requestInputMonitoringPermission() {
        let grantedBefore = CGPreflightListenEventAccess()
        EchoLogger.log("input_monitoring_request granted_before=\(grantedBefore)")

        let granted = CGRequestListenEventAccess()
        EchoLogger.log("input_monitoring_request result=\(granted)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { [weak self] in
            guard let self else {
                return
            }

            guard !CGPreflightListenEventAccess() else {
                self.refreshState(runtimeOverride: "Status: Input Monitoring enabled")
                return
            }

            self.refreshState(runtimeOverride: "Status: enable Echo in Input Monitoring, then relaunch Echo")
            self.openSystemSettingsPane(.inputMonitoring)
        }
    }

    private func openSystemSettingsPane(_ pane: PermissionPane) {
        guard let url = pane.settingsURL else {
            EchoLogger.log("open_settings_failed pane=\(pane.rawValue)")
            return
        }

        EchoLogger.log("open_settings pane=\(pane.rawValue)")
        NSWorkspace.shared.open(url)
    }

    /// Opens Keyboard settings so the user can switch on the "Speak with Echo"
    /// Service under Keyboard Shortcuts > Services. macOS exposes no deep link to
    /// that specific sheet, so this lands on the Keyboard pane and the status
    /// line names the final step.
    private func openServicesSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") else {
            return
        }

        EchoLogger.log("open_settings pane=keyboard_services")
        NSWorkspace.shared.open(url)
        refreshState(runtimeOverride: "Status: turn on Speak with Echo in Keyboard Shortcuts > Services")
    }

    private func renderState() {
        windowController?.update(
            permissionText: store.state.permissionText,
            runtimeText: store.state.runtimeText
        )
        windowController?.updateDiagnostics(store.state.diagnosticsText)
    }
}

@main
struct EchoApp {
    @MainActor
    private static let appDelegate = EchoAppDelegate()

    @MainActor
    static func main() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.mainMenu = EchoMainMenu.make()
        NSApplication.shared.delegate = appDelegate
        NSApplication.shared.run()
    }
}

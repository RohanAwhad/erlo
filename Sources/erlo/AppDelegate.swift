import AppKit
import Foundation

@MainActor
struct ErloApplicationIO {
    let showMainWindow: (ErloWindowController) -> Void
    let registerServices: (ErloAppDelegate) -> Void
    let replyToTermination: (Bool) -> Void

    static func live() -> ErloApplicationIO {
        ErloApplicationIO(
            showMainWindow: { controller in
                controller.showWindow(nil)
                controller.window?.makeKeyAndOrderFront(nil)
                NSApplication.shared.activate(ignoringOtherApps: true)
            },
            registerServices: { delegate in
                NSApplication.shared.servicesProvider = delegate
                NSUpdateDynamicServices()
            },
            replyToTermination: { NSApplication.shared.reply(toApplicationShouldTerminate: $0) }
        )
    }
}

@MainActor
final class ErloAppDelegate: NSObject, NSApplicationDelegate {
    let runtime: MainPageRuntime
    let windowController: ErloWindowController
    let recordingHUD: RecordingHudController
    private let application: ErloApplicationIO
    private lazy var speechHud = SpeechHudController()
    private var speechTask: Task<Void, Never>?
    private(set) var launchTask: Task<Void, Never>?
    private(set) var terminationTask: Task<Void, Never>?
    private var didLaunch = false
    private var isTerminating = false

    convenience init(migrationReport: MigrationReport) {
        self.init(runtime: MainPageRuntime(dependencies: .live(migrationReport: migrationReport)),
                  windowController: ErloWindowController(),
                  recordingHUD: RecordingHudController(), application: .live())
    }

    init(runtime: MainPageRuntime, windowController: ErloWindowController,
         recordingHUD: RecordingHudController, application: ErloApplicationIO) {
        self.runtime = runtime
        self.windowController = windowController
        self.recordingHUD = recordingHUD
        self.application = application
        super.init()
        windowController.onDraftEdited = { [weak runtime] in runtime?.edit($0) }
        windowController.onSaveSettings = { [weak runtime] in runtime?.saveSettings() }
        windowController.onLiveTranscriptionChanged = { [weak runtime] in runtime?.setLiveTranscriptionEnabled($0) }
        windowController.onSelectProvider = { [weak runtime] in runtime?.selectProvider($0) }
        windowController.onTestConnection = { [weak runtime] in runtime?.requestConnectionTest() }
        windowController.onRequestMicrophone = { [weak runtime] in runtime?.send(.microphonePermissionRequestTapped) }
        windowController.onRequestAccessibility = { [weak runtime] in runtime?.send(.accessibilityPermissionRequestTapped) }
        windowController.onRequestInputMonitoring = { [weak runtime] in runtime?.send(.inputMonitoringPermissionRequestTapped) }
        windowController.onRefreshStatus = { [weak runtime] in runtime?.requestRefresh() }
        windowController.onRunDiagnostics = { [weak runtime] in runtime?.send(.diagnosticsRequested) }
        windowController.onRunOutputTest = { [weak runtime] in runtime?.send(.outputTestRequested) }
        windowController.onOpenPrivacySettings = { [weak runtime] in runtime?.openPrivacySettings() }
        windowController.onLoginEnabled = { [weak runtime] in runtime?.send(.loginEnabledRequested($0)) }
        windowController.onRetryLogin = { [weak runtime] in runtime?.send(.loginRetryRequested) }
        windowController.onAdvancedChanged = { [weak runtime] in runtime?.send(.advancedChanged($0)) }
        windowController.onMainTabChanged = { [weak runtime] in runtime?.send(.mainTabChanged($0)) }
        windowController.onHistoryCopy = { [weak runtime] in runtime?.send(.historyCopyRequested($0)) }
        windowController.onHistoryClear = { [weak runtime] in runtime?.send(.historyClearRequested) }
        runtime.onRender = { [weak windowController, weak recordingHUD] state in
            windowController?.render(state)
            recordingHUD?.render(state.dictation)
        }
        runtime.onSpeak = { [weak self] in self?.runSpeak(text: $0) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !didLaunch else { return }
        didLaunch = true
        // Keep the registered OS Service/backend; INT-009 removes UI, not INT-010 packaging.
        application.registerServices(self)
        launchTask = Task { [weak self] in
            guard let self else { return }
            await self.runtime.start()
            guard !self.isTerminating else { return }
            // Manual and login launch deliberately present the exact same retained setup window.
            self.application.showMainWindow(self.windowController)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard didLaunch, !isTerminating else { return }
        // Grants happen in System Settings; re-read permissions when the user comes back.
        runtime.requestRefresh()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !isTerminating else { return false }
        // A visible recording HUD must not suppress Dock reopening of the original setup window.
        application.showMainWindow(windowController)
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !isTerminating else { return .terminateLater }
        isTerminating = true
        launchTask?.cancel()
        speechTask?.cancel()
        runtime.beginShutdown()
        terminationTask = Task { [weak self] in
            guard let self else { return }
            await self.runtime.shutdown()
            self.recordingHUD.hide()
            self.application.replyToTermination(true)
        }
        return .terminateLater
    }

    @objc func speakSelection(_ pasteboard: NSPasteboard, userData: String?,
                              error: AutoreleasingUnsafeMutablePointer<NSString>?) {
        let text = pasteboard.string(forType: .string) ?? ""
        ErloLogger.log("speak_service_invoked chars=\(text.count)")
        runtime.send(.speakSelectionRequested(text))
    }

    private func runSpeak(text: String) {
        speechHud.showStatus("Summarizing…")
        let config = AppConfig.loadForDisplay() ?? AppConfig()
        let speak = SpeechFactory.makeSpeak(config: config)
        speechTask = Task { @MainActor [weak self] in
            let result = await speak(text)
            guard let self, !self.isTerminating, !Task.isCancelled else { return }
            switch result {
            case let .success(url):
                ErloLogger.log("speak_present file=\(url.lastPathComponent)")
                self.speechHud.present(audioURL: url)
            case let .failure(error):
                ErloLogger.log("speak_failed reason=\(error.shortReason)")
                self.speechHud.showStatus("Couldn't speak: \(error.shortReason)")
            }
        }
    }
}

@main
struct ErloApp {
    @MainActor
    static func main() {
        // The copy-forward legacy data migration must finish before any Erlo-path read,
        // write, seed, history load or log line. A required copy failure halts startup.
        let migrationReport = LegacyDataMigration.runIfNeeded()
        if migrationReport.hasBlockingFailure {
            NSApplication.shared.setActivationPolicy(.regular)
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = "Erlo could not migrate existing data"
            alert.informativeText = LegacyDataMigration.failureDescription(for: migrationReport, paths: .live)
                ?? "The legacy data migration failed. Existing files were left unchanged."
            alert.addButton(withTitle: "Quit")
            alert.runModal()
            exit(EXIT_FAILURE)
        }
        // Keep the delegate alive for the whole NSApplication.run() call.
        let appDelegate = ErloAppDelegate(migrationReport: migrationReport)
        NSApplication.shared.setActivationPolicy(.regular)
        if let icon = ErloAppIcon.image {
            NSApplication.shared.applicationIconImage = icon
        }
        NSApplication.shared.mainMenu = ErloMainMenu.make()
        NSApplication.shared.delegate = appDelegate
        NSApplication.shared.run()
    }
}

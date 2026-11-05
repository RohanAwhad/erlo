import AppKit
import Foundation

@MainActor
struct EchoApplicationIO {
    let showMainWindow: (EchoWindowController) -> Void
    let registerServices: (EchoAppDelegate) -> Void
    let replyToTermination: (Bool) -> Void

    static func live() -> EchoApplicationIO {
        EchoApplicationIO(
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
final class EchoAppDelegate: NSObject, NSApplicationDelegate {
    let runtime: MainPageRuntime
    let windowController: EchoWindowController
    let recordingHUD: RecordingHudController
    private let application: EchoApplicationIO
    private lazy var speechHud = SpeechHudController()
    private var speechTask: Task<Void, Never>?
    private(set) var launchTask: Task<Void, Never>?
    private(set) var terminationTask: Task<Void, Never>?
    private var didLaunch = false
    private var isTerminating = false

    override convenience init() {
        self.init(runtime: MainPageRuntime(dependencies: .live()), windowController: EchoWindowController(),
                  recordingHUD: RecordingHudController(), application: .live())
    }

    init(runtime: MainPageRuntime, windowController: EchoWindowController,
         recordingHUD: RecordingHudController, application: EchoApplicationIO) {
        self.runtime = runtime
        self.windowController = windowController
        self.recordingHUD = recordingHUD
        self.application = application
        super.init()
        windowController.onDraftEdited = { [weak runtime] in runtime?.edit($0) }
        windowController.onSaveSettings = { [weak runtime] in runtime?.saveSettings() }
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
        windowController.onShortcutCaptured = { [weak runtime] in runtime?.setDictationShortcut($0) }
        windowController.onShortcutReset = { [weak runtime] in runtime?.resetDictationShortcut() }
        windowController.onShortcutCaptureActiveChanged = { [weak runtime] in runtime?.setCaptureActive($0) }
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
        EchoLogger.log("speak_service_invoked chars=\(text.count)")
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
                EchoLogger.log("speak_present file=\(url.lastPathComponent)")
                self.speechHud.present(audioURL: url)
            case let .failure(error):
                EchoLogger.log("speak_failed reason=\(error.shortReason)")
                self.speechHud.showStatus("Couldn't speak: \(error.shortReason)")
            }
        }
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

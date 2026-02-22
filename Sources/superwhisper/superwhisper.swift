import AppKit
import ApplicationServices
import AVFoundation
import Foundation

private let rightOptionKeyCode: Int64 = 61
private let optionFallbackKeyCode: Int64 = 58
private let vKeyCode: CGKeyCode = 9

enum EchoLogger {
    static let logFileURL: URL = {
        let logsDirectory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("logs", isDirectory: true)
        _ = try? FileManager.default.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
        return logsDirectory.appendingPathComponent("echo_diagnostics.log")
    }()

    static func log(_ message: String) {
        let formatter = ISO8601DateFormatter()
        let line = "\(formatter.string(from: Date())) \(message)\n"
        guard let data = line.data(using: .utf8) else {
            return
        }

        if !FileManager.default.fileExists(atPath: logFileURL.path) {
            _ = FileManager.default.createFile(atPath: logFileURL.path, contents: data)
            return
        }

        let handle = try? FileHandle(forWritingTo: logFileURL)
        guard let handle else {
            return
        }

        _ = try? handle.seekToEnd()
        _ = try? handle.write(contentsOf: data)
        _ = try? handle.close()
    }
}

struct AppConfig {
    let apiKey: String
    let model: String
    let endpoint: URL

    private static let defaultModel = "gpt-4o-mini-transcribe"
    private static let defaultEndpoint = "https://api.openai.com/v1/audio/transcriptions"

    static let configFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Echo/config.json")

    static func load() -> AppConfig? {
        let fileData = try? Data(contentsOf: configFileURL)
        guard let fileData else {
            return nil
        }

        let persisted = try? JSONDecoder().decode(PersistedConfig.self, from: fileData)
        guard let persisted else {
            return nil
        }

        guard !persisted.apiKey.isEmpty else {
            return nil
        }

        let model = persisted.model ?? defaultModel
        let endpointString = persisted.endpoint ?? defaultEndpoint

        guard let endpoint = URL(string: endpointString) else {
            return nil
        }

        return AppConfig(apiKey: persisted.apiKey, model: model, endpoint: endpoint)
    }

    static func save(apiKey: String) -> Bool {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            return false
        }

        let persisted = PersistedConfig(
            apiKey: trimmedKey,
            model: defaultModel,
            endpoint: defaultEndpoint
        )

        let directory = configFileURL.deletingLastPathComponent()
        guard (try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)) != nil else {
            return false
        }

        let encoded = try? JSONEncoder().encode(persisted)
        guard let encoded else {
            return false
        }

        return (try? encoded.write(to: configFileURL, options: .atomic)) != nil
    }
}

struct PersistedConfig: Codable {
    let apiKey: String
    let model: String?
    let endpoint: String?

    enum CodingKeys: String, CodingKey {
        case apiKey = "openai_api_key"
        case model = "openai_transcription_model"
        case endpoint = "openai_transcription_endpoint"
    }
}

final class AudioRecorder: @unchecked Sendable {
    private var recorder: AVAudioRecorder?
    private var outputURL: URL?

    func start() -> Bool {
        let fileURL = temporaryRecordingURL()
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]

        guard let recorder = try? AVAudioRecorder(url: fileURL, settings: settings) else {
            return false
        }

        recorder.prepareToRecord()
        guard recorder.record() else {
            return false
        }

        self.recorder = recorder
        self.outputURL = fileURL
        return true
    }

    func stop() -> URL? {
        recorder?.stop()
        recorder = nil
        return outputURL
    }

    private func temporaryRecordingURL() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("echo-\(UUID().uuidString).m4a")
    }
}

struct OpenAITranscriber: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    let config: AppConfig
    let dataLoader: DataLoader

    init(config: AppConfig, session: URLSession = .shared) {
        self.init(config: config) { request in
            try await session.data(for: request)
        }
    }

    init(config: AppConfig, dataLoader: @escaping DataLoader) {
        self.config = config
        self.dataLoader = dataLoader
    }

    func transcribe(audioURL: URL) async -> String? {
        let fileData = try? Data(contentsOf: audioURL)
        guard let fileData else {
            return nil
        }

        var request = URLRequest(url: config.endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = MultipartBody.make(
            boundary: boundary,
            model: config.model,
            fileName: audioURL.lastPathComponent,
            fileData: fileData,
            mimeType: "audio/m4a"
        )

        let responseResult = try? await dataLoader(request)
        guard let responseResult else {
            return nil
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            return nil
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("OpenAI API error (\(httpResponse.statusCode)): \(errorString)")
            }
            return nil
        }

        let decoded = try? JSONDecoder().decode(TranscriptionResponse.self, from: data)
        return decoded?.text
    }
}

struct TranscriptionResponse: Decodable {
    let text: String
}

enum MultipartBody {
    static func make(
        boundary: String,
        model: String,
        fileName: String,
        fileData: Data,
        mimeType: String
    ) -> Data {
        var body = Data()

        body.append(string: "--\(boundary)\r\n")
        body.append(string: "Content-Disposition: form-data; name=\"model\"\r\n\r\n")
        body.append(string: "\(model)\r\n")

        body.append(string: "--\(boundary)\r\n")
        body.append(string: "Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        body.append(string: "Content-Type: \(mimeType)\r\n\r\n")
        body.append(fileData)
        body.append(string: "\r\n")

        body.append(string: "--\(boundary)--\r\n")
        return body
    }
}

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
            backends.append("eventTap")
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.handleNSEvent(event)
        }
        if globalMonitor != nil {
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

enum TextPaster {
    struct OutputResult: Sendable {
        let method: String
        let copiedToClipboard: Bool
    }

    static func pasteAtCursor(_ text: String) -> OutputResult {
        let frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
        EchoLogger.log("text_output frontmost=\(frontmostBundleID)")
        EchoLogger.log("text_output access ax=\(AXIsProcessTrusted()) post=\(CGPreflightPostEventAccess()) listen=\(CGPreflightListenEventAccess())")

        let copiedToClipboard = copyToClipboard(text)
        EchoLogger.log("text_output clipboard=\(copiedToClipboard)")

        if typeAtCursor(text) {
            EchoLogger.log("text_output method=unicode")
            return OutputResult(method: "unicode", copiedToClipboard: copiedToClipboard)
        }

        if pasteWithCommandV() {
            EchoLogger.log("text_output method=cmdv_fallback")
            return OutputResult(method: "cmdv_fallback", copiedToClipboard: copiedToClipboard)
        }

        EchoLogger.log("text_output method=clipboard_only")
        return OutputResult(method: "clipboard_only", copiedToClipboard: copiedToClipboard)
    }

    private static func copyToClipboard(_ text: String) -> Bool {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }

    private static func typeAtCursor(_ text: String) -> Bool {
        guard !text.isEmpty else {
            return false
        }

        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return false
        }

        let utf16 = Array(text.utf16)
        let chunkSize = 120
        var startIndex = 0

        while startIndex < utf16.count {
            let endIndex = min(startIndex + chunkSize, utf16.count)
            let chunk = Array(utf16[startIndex..<endIndex])

            guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                  let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else {
                return false
            }

            keyDown.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
            keyUp.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)

            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)

            startIndex = endIndex
            usleep(1_500)
        }

        return true
    }

    private static func pasteWithCommandV() -> Bool {
        usleep(30_000)

        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return false
        }

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cghidEventTap)

        return true
    }
}

struct DictationDependencies: Sendable {
    let startRecording: @Sendable () -> Bool
    let stopRecording: @Sendable () -> URL?
    let transcribe: @Sendable (URL) async -> String?
    let outputText: @Sendable (String) -> TextPaster.OutputResult
    let now: @Sendable () -> Date
    let byteCount: @Sendable (URL?) -> Int
    let removeFile: @Sendable (URL) -> Void

    static func live(transcriber: OpenAITranscriber) -> DictationDependencies {
        let recorder = AudioRecorder()
        return DictationDependencies(
            startRecording: {
                recorder.start()
            },
            stopRecording: {
                recorder.stop()
            },
            transcribe: { audioURL in
                await transcriber.transcribe(audioURL: audioURL)
            },
            outputText: { text in
                TextPaster.pasteAtCursor(text)
            },
            now: {
                Date()
            },
            byteCount: { audioURL in
                let path = audioURL?.path ?? ""
                return (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue ?? 0
            },
            removeFile: { audioURL in
                try? FileManager.default.removeItem(at: audioURL)
            }
        )
    }
}

actor DictationController {
    private let dependencies: DictationDependencies
    private let onStatus: @Sendable (String) -> Void

    private var state = DictationState()

    init(transcriber: OpenAITranscriber, onStatus: @escaping @Sendable (String) -> Void) {
        dependencies = .live(transcriber: transcriber)
        self.onStatus = onStatus
    }

    init(dependencies: DictationDependencies, onStatus: @escaping @Sendable (String) -> Void) {
        self.dependencies = dependencies
        self.onStatus = onStatus
    }

    func handleKeyDown() {
        switch DictationBehavior.keyDownDecision(for: state.phase) {
        case .busy:
            onStatus("Status: busy - waiting for previous transcription")
        case .startRecording:
            guard dependencies.startRecording() else {
                print("Could not start microphone recording.")
                onStatus("Status: failed to start microphone recording")
                return
            }

            state.phase = .recording
            state.recordingStartTime = dependencies.now()
            print("Recording... (hold right option)")
            onStatus("Status: recording... (right option is active)")
        }
    }

    func handleKeyUp() async {
        guard state.phase == .recording else {
            onStatus("Status: hold right option to record")
            return
        }

        let now = dependencies.now()
        let heldFor = now.timeIntervalSince(state.recordingStartTime ?? now)
        let audioURL = dependencies.stopRecording()
        state.recordingStartTime = nil
        let byteCount = dependencies.byteCount(audioURL)

        let decision = DictationBehavior.keyUpDecision(
            for: .recording,
            heldFor: heldFor,
            audioURL: audioURL,
            byteCount: byteCount
        )

        switch decision {
        case .idlePrompt:
            state.phase = .idle
            onStatus("Status: hold right option to record")
            return
        case .ignoreShortHold:
            if let audioURL {
                dependencies.removeFile(audioURL)
            }
            state.phase = .idle
            print("Ignored: key hold too short.")
            onStatus("Status: hold key slightly longer")
            return
        case .missingAudio:
            state.phase = .idle
            print("Could not read captured audio.")
            onStatus("Status: captured audio missing")
            return
        case let .transcribe(audioURL, byteCount):
            EchoLogger.log("recording_file bytes=\(byteCount)")

            state.phase = .transcribing
            print("Transcribing...")
            onStatus("Status: transcribing... (captured \(byteCount) bytes)")

            let text = await dependencies.transcribe(audioURL)?.trimmingCharacters(in: .whitespacesAndNewlines)
            dependencies.removeFile(audioURL)

            if let text, !text.isEmpty {
                let result = dependencies.outputText(text)
                print("Output transcription with method: \(result.method)")
                if result.copiedToClipboard {
                    onStatus("Status: transcription copied; output via \(result.method)")
                } else {
                    onStatus("Status: output via \(result.method); clipboard write failed")
                }
            } else {
                print("No transcription returned.")
                onStatus("Status: no transcription returned")
            }

            state.phase = .idle
            onStatus("Status: ready - hold right option")
        }
    }
}

@MainActor
final class EchoWindowController: NSWindowController {
    var onSaveAPIKey: ((String) -> Void)?
    var onRequestMicrophone: (() -> Void)?
    var onRequestAccessibility: (() -> Void)?
    var onRefreshStatus: (() -> Void)?
    var onRunDiagnostics: (() -> Void)?
    var onRunOutputTest: (() -> Void)?

    private let apiKeyField = NSSecureTextField()
    private let permissionLabel = NSTextField(labelWithString: "Permissions: checking...")
    private let runtimeLabel = NSTextField(labelWithString: "Status: starting...")
    private let diagnosticsLabel = NSTextField(labelWithString: "Diagnostics: not run yet")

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
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        return nil
    }

    func setAPIKey(_ apiKey: String) {
        apiKeyField.stringValue = apiKey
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

@MainActor
final class EchoAppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: GlobalModifierMonitor?
    private var controller: DictationController?
    private var windowController: EchoWindowController?
    private let store = AppStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let windowController = EchoWindowController()
        windowController.onSaveAPIKey = { [weak self] apiKey in
            self?.saveAPIKey(apiKey)
        }
        windowController.onRequestMicrophone = { [weak self] in
            self?.requestMicrophonePermission()
        }
        windowController.onRequestAccessibility = { [weak self] in
            self?.requestAccessibilityPermission()
        }
        windowController.onRefreshStatus = { [weak self] in
            self?.refreshState()
        }
        windowController.onRunDiagnostics = { [weak self] in
            self?.runDiagnostics()
        }
        windowController.onRunOutputTest = { [weak self] in
            self?.runOutputTest()
        }

        self.windowController = windowController

        if let loaded = AppConfig.load() {
            windowController.setAPIKey(loaded.apiKey)
        }

        windowController.showWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)

        EchoLogger.log("echo launch; log_path=\(EchoLogger.logFileURL.path)")
        _ = store.send(.diagnosticsUpdated("Diagnostics log: \(EchoLogger.logFileURL.path)"))
        windowController.updateDiagnostics(store.state.diagnosticsText)

        refreshState()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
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

    private func requestMicrophonePermission() {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        EchoLogger.log("microphone_request status=\(status.rawValue)")
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { _ in
                DispatchQueue.main.async {
                    self.refreshState()
                }
            }
            return
        }

        refreshState()
    }

    private func requestAccessibilityPermission() {
        EchoLogger.log("accessibility_request trusted_before=\(AXIsProcessTrusted())")
        if !AXIsProcessTrusted() {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }

        _ = CGRequestListenEventAccess()
        _ = CGRequestPostEventAccess()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            self.refreshState()
        }
    }

    private func runOutputTest() {
        let delaySeconds = 2.5
        let token = "echo-output-test-\(Int(Date().timeIntervalSince1970))"
        _ = store.send(.diagnosticsUpdated("OUTPUT TEST scheduled token=\(token)\nINFO switch to target app now; test will run in \(delaySeconds)s"))
        windowController?.updateDiagnostics(store.state.diagnosticsText)
        refreshState(runtimeOverride: "Status: output test scheduled - switch to target app now")

        EchoLogger.log("output_test scheduled token=\(token) delay=\(delaySeconds)")

        DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds) {
            self.executeOutputTest(token: token)
        }
    }

    private func executeOutputTest(token: String) {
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
            "INFO method=\(result.method)",
            "INFO clipboard_matches=\(clipboardMatches)",
            "TIP if token did not appear at cursor, posting keystrokes is blocked for target app",
        ]

        _ = store.send(.diagnosticsUpdated(lines.joined(separator: "\n")))
        windowController?.updateDiagnostics(store.state.diagnosticsText)
        refreshState(runtimeOverride: "Status: output test ran (\(result.method))")
    }

    private func runDiagnostics() {
        let diagnosticsLines = buildDiagnosticsReport()
        let diagnosticsText = diagnosticsLines.joined(separator: "\n")
        _ = store.send(.diagnosticsUpdated(diagnosticsText))
        windowController?.updateDiagnostics(store.state.diagnosticsText)
        EchoLogger.log("diagnostics_run \(diagnosticsLines.joined(separator: " | "))")
        refreshState(runtimeOverride: "Status: diagnostics completed")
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
        let monitorStarted = monitorProbe.start()
        let probeBackend = monitorProbe.backendDescription
        monitorProbe.stop()
        lines.append(monitorStarted ? "PASS hotkey monitor start" : "FAIL hotkey monitor start")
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

        let controller = DictationController(
            transcriber: OpenAITranscriber(config: config),
            onStatus: { [weak self] message in
                Task { @MainActor in
                    EchoLogger.log("dictation_status \(message)")
                    _ = self?.store.send(.runtimeOverrideUpdated(message))
                    self?.renderState()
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
                    _ = self.store.send(.hotkeyDownObserved)
                    EchoLogger.log("hotkey_down count=\(self.store.state.hotkeyDownCount)")
                    self.renderState()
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
                    _ = self.store.send(.hotkeyUpObserved)
                    EchoLogger.log("hotkey_up count=\(self.store.state.hotkeyUpCount)")
                    self.renderState()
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
            }
        }
    }

    private func renderState() {
        windowController?.update(
            permissionText: store.state.permissionText,
            runtimeText: store.state.runtimeText
        )
    }
}

@main
struct EchoApp {
    @MainActor
    private static let appDelegate = EchoAppDelegate()

    @MainActor
    static func main() {
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.delegate = appDelegate
        NSApplication.shared.run()
    }
}

private extension Data {
    mutating func append(string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}

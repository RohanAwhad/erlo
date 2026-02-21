import AppKit
import ApplicationServices
import AVFoundation
import Foundation

private let rightOptionKeyCode: Int64 = 61
private let vKeyCode: CGKeyCode = 9

struct AppConfig {
    let apiKey: String
    let model: String
    let endpoint: URL

    private static let defaultModel = "gpt-4o-mini-transcribe"
    private static let defaultEndpoint = "https://api.openai.com/v1/audio/transcriptions"

    static let configFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/SuperWhisper/config.json")

    static func load() -> AppConfig? {
        let environment = ProcessInfo.processInfo.environment

        if let apiKey = environment["OPENAI_API_KEY"], !apiKey.isEmpty {
            let model = environment["OPENAI_TRANSCRIPTION_MODEL"] ?? defaultModel
            let endpointString = environment["OPENAI_TRANSCRIPTION_ENDPOINT"] ?? defaultEndpoint

            guard let endpoint = URL(string: endpointString) else {
                return nil
            }

            return AppConfig(apiKey: apiKey, model: model, endpoint: endpoint)
        }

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
}

struct PersistedConfig: Decodable {
    let apiKey: String
    let model: String?
    let endpoint: String?

    enum CodingKeys: String, CodingKey {
        case apiKey = "openai_api_key"
        case model = "openai_transcription_model"
        case endpoint = "openai_transcription_endpoint"
    }
}

final class AudioRecorder {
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
            .appendingPathComponent("superwhisper-\(UUID().uuidString).m4a")
    }
}

struct OpenAITranscriber {
    let config: AppConfig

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

        let responseResult = try? await URLSession.shared.data(for: request)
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

final class GlobalModifierMonitor {
    typealias Handler = () -> Void

    private let keyCode: Int64
    private let modifierFlag: CGEventFlags
    private let onKeyDown: Handler
    private let onKeyUp: Handler
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isPressed = false

    init(keyCode: Int64, modifierFlag: CGEventFlags, onKeyDown: @escaping Handler, onKeyUp: @escaping Handler) {
        self.keyCode = keyCode
        self.modifierFlag = modifierFlag
        self.onKeyDown = onKeyDown
        self.onKeyUp = onKeyUp
    }

    func start() -> Bool {
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        let unmanagedSelf = Unmanaged.passUnretained(self)

        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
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
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)

        self.eventTap = eventTap
        runLoopSource = source
        return true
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

        if nowPressed, !isPressed {
            isPressed = true
            onKeyDown()
            return
        }

        if !nowPressed, isPressed {
            isPressed = false
            onKeyUp()
        }
    }
}

enum TextPaster {
    static func pasteAtCursor(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        usleep(30_000)

        guard let source = CGEventSource(stateID: .hidSystemState) else {
            return
        }

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cghidEventTap)
    }
}

actor DictationController {
    private let recorder = AudioRecorder()
    private let transcriber: OpenAITranscriber

    private var isRecording = false
    private var isTranscribing = false
    private var startTime: Date?

    init(transcriber: OpenAITranscriber) {
        self.transcriber = transcriber
    }

    func handleKeyDown() {
        guard !isRecording, !isTranscribing else {
            return
        }

        guard recorder.start() else {
            print("Could not start microphone recording.")
            return
        }

        startTime = Date()
        isRecording = true
        print("Recording... (hold right option)")
    }

    func handleKeyUp() async {
        guard isRecording else {
            return
        }

        isRecording = false
        let heldFor = Date().timeIntervalSince(startTime ?? Date())
        let audioURL = recorder.stop()
        startTime = nil

        guard heldFor >= 0.15 else {
            if let audioURL {
                try? FileManager.default.removeItem(at: audioURL)
            }
            print("Ignored: key hold too short.")
            return
        }

        guard let audioURL else {
            print("Could not read captured audio.")
            return
        }

        isTranscribing = true
        print("Transcribing...")

        let text = await transcriber.transcribe(audioURL: audioURL)?.trimmingCharacters(in: .whitespacesAndNewlines)
        try? FileManager.default.removeItem(at: audioURL)

        await MainActor.run {
            if let text, !text.isEmpty {
                TextPaster.pasteAtCursor(text)
                print("Pasted transcription.")
            } else {
                print("No transcription returned.")
            }
        }

        isTranscribing = false
    }
}

@MainActor
final class SuperWhisperAppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: GlobalModifierMonitor?
    private var controller: DictationController?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBarItem()

        requestMicrophoneAccess()
        let hasAccessibility = requestAccessibilityAccess()

        guard let config = AppConfig.load() else {
            presentBlockingAlert(
                title: "Missing OpenAI API key",
                message: "Set OPENAI_API_KEY before launching, or create config at \(AppConfig.configFileURL.path)."
            )
            return
        }

        if !hasAccessibility {
            presentBlockingAlert(
                title: "Accessibility permission needed",
                message: "Grant Accessibility/Input Monitoring permissions in Privacy & Security, then relaunch the app."
            )
        }

        let controller = DictationController(transcriber: OpenAITranscriber(config: config))
        let monitor = GlobalModifierMonitor(
            keyCode: rightOptionKeyCode,
            modifierFlag: .maskAlternate,
            onKeyDown: {
                Task {
                    await controller.handleKeyDown()
                }
            },
            onKeyUp: {
                Task {
                    await controller.handleKeyUp()
                }
            }
        )

        guard monitor.start() else {
            presentBlockingAlert(
                title: "Global hotkey failed",
                message: "Could not create a global key monitor. Check Input Monitoring permission and relaunch."
            )
            return
        }

        self.controller = controller
        self.monitor = monitor
        print("superwhisper started.")
        print("Hold RIGHT OPTION to record, release to transcribe + paste.")
    }

    private func setupMenuBarItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "SW"

        let menu = NSMenu()
        let label = NSMenuItem(title: "Hold right option to talk", action: nil, keyEquivalent: "")
        label.isEnabled = false
        menu.addItem(label)

        menu.addItem(.separator())

        let openSettingsItem = NSMenuItem(title: "Open Privacy Settings", action: #selector(openPrivacySettings), keyEquivalent: "")
        openSettingsItem.target = self
        menu.addItem(openSettingsItem)

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        self.statusItem = statusItem
    }

    @objc private func openPrivacySettings() {
        let settingsURL = URL(fileURLWithPath: "/System/Applications/System Settings.app")
        NSWorkspace.shared.open(settingsURL)
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    private func presentBlockingAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func requestMicrophoneAccess() {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)

        if status == .authorized {
            return
        }

        if status == .denied || status == .restricted {
            return
        }

        AVCaptureDevice.requestAccess(for: .audio) { _ in }
    }

    private func requestAccessibilityAccess() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}

@main
struct SuperWhisperApp {
    @MainActor
    static func main() {
        let appDelegate = SuperWhisperAppDelegate()
        NSApplication.shared.setActivationPolicy(.accessory)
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

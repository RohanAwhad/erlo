import AppIntents

/// Flow F: the intent foregrounds Echo so the audio session can activate
/// (starting capture from the background is refused by iOS), then the view
/// starts recording as soon as the scene is active.
struct StartRecordingIntent: AppIntent {
    static var title: LocalizedStringResource { "Dictate with Echo" }
    static var description: IntentDescription {
        IntentDescription("Opens Echo and starts recording. Tap Done to transcribe.")
    }
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        RecordingService.shared.requestAutoStart()
        return .result()
    }
}

struct EchoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartRecordingIntent(),
            phrases: ["Dictate with \(.applicationName)"],
            shortTitle: "Dictate",
            systemImageName: "mic.fill"
        )
    }
}

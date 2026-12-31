import AppIntents

/// Flow F: the intent foregrounds Erlo so the audio session can activate
/// (starting capture from the background is refused by iOS), then the view
/// starts recording as soon as the scene is active.
struct StartRecordingIntent: AppIntent {
    static var title: LocalizedStringResource { "Dictate with Erlo" }
    static var description: IntentDescription {
        IntentDescription("Opens Erlo and starts recording. Tap Done to transcribe.")
    }
    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        RecordingService.shared.requestAutoStart()
        return .result()
    }
}

struct ErloShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartRecordingIntent(),
            phrases: ["Dictate with \(.applicationName)"],
            shortTitle: "Dictate",
            systemImageName: "mic.fill"
        )
    }
}

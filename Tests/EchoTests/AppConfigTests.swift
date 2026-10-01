import Foundation
import XCTest

@testable import Echo

final class AppConfigTests: XCTestCase {
    private var tempDir: URL!
    private var configURL: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("echo-config-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        configURL = tempDir.appendingPathComponent("config.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    /// The core clobber regression: saving the API key must not wipe the
    /// provider, model, endpoint, or gemini_* fields.
    func testSaveApiKeyPreservesAllOtherFields() {
        let original = """
        {
          "transcription_provider": "gemini",
          "openai_api_key": "old-key",
          "openai_transcription_model": "custom-model",
          "openai_transcription_endpoint": "https://custom.example/v1/audio",
          "gemini_project": "my-project",
          "gemini_location": "us-central1",
          "gemini_model": "gemini-3.8-flash"
        }
        """
        try! original.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertTrue(AppConfig.save(apiKey: "new-key", to: configURL))

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.apiKey, "new-key")
        XCTAssertEqual(reloaded?.provider, .gemini)
        XCTAssertEqual(reloaded?.model, "custom-model")
        XCTAssertEqual(reloaded?.endpoint.absoluteString, "https://custom.example/v1/audio")
        XCTAssertEqual(reloaded?.geminiProject, "my-project")
        XCTAssertEqual(reloaded?.geminiLocation, "us-central1")
        XCTAssertEqual(reloaded?.geminiModel, "gemini-3.8-flash")
    }

    func testSaveProviderPreservesApiKeyAndFields() {
        let json = #"{"gemini_project":"their-project"}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertTrue(AppConfig.save(apiKey: "key-123", to: configURL))
        XCTAssertTrue(AppConfig.save(provider: .gemini, to: configURL))

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.provider, .gemini)
        XCTAssertEqual(reloaded?.apiKey, "key-123")
        XCTAssertEqual(reloaded?.geminiProject, "their-project")
    }

    func testSaveProviderWorksWithoutAnyApiKey() {
        // A Gemini-only user never enters an OpenAI key; the project comes from
        // first-run env seeding or a hand-edited config.
        let json = #"{"gemini_project":"their-project"}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertTrue(AppConfig.save(provider: .gemini, to: configURL))

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.provider, .gemini)
        XCTAssertEqual(reloaded?.apiKey, "")
        XCTAssertEqual(reloaded?.geminiProject, "their-project")
    }

    func testSaveEmptyApiKeyIsRejected() {
        XCTAssertFalse(AppConfig.save(apiKey: "   ", to: configURL))
    }

    func testSaveGeminiSettingsPreservesOtherFields() {
        let json = #"{"transcription_provider":"gemini","openai_api_key":"key-1","openai_transcription_model":"m","gemini_location":"us-central1"}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertTrue(AppConfig.save(
            geminiProject: "proj-2",
            geminiLocation: "global",
            geminiModel: "gemini-3.8-flash",
            to: configURL
        ))

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.provider, .gemini)
        XCTAssertEqual(reloaded?.apiKey, "key-1")
        XCTAssertEqual(reloaded?.model, "m")
        XCTAssertEqual(reloaded?.geminiProject, "proj-2")
        XCTAssertEqual(reloaded?.geminiLocation, "global")
        XCTAssertEqual(reloaded?.geminiModel, "gemini-3.8-flash")
    }

    func testSaveGeminiSettingsRejectsEmptyProject() {
        XCTAssertFalse(AppConfig.save(
            geminiProject: "   ",
            geminiLocation: "global",
            geminiModel: "",
            to: configURL
        ))
    }

    func testSaveGeminiSettingsEmptyLocationAndModelFallBackToDefaults() {
        let json = #"{"transcription_provider":"gemini","gemini_project":"old-project","gemini_location":"us-central1","gemini_model":"gemini-3.8-flash"}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertTrue(AppConfig.save(
            geminiProject: "new-project",
            geminiLocation: "",
            geminiModel: "",
            to: configURL
        ))

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.geminiProject, "new-project")
        XCTAssertEqual(reloaded?.geminiLocation, "global")
        XCTAssertEqual(reloaded?.geminiModel, "gemini-3.5-flash")
    }

    func testLoadForDisplayReturnsValuesEvenWhenNotReady() {
        // A Gemini config without a project is not runnable, but the window
        // still needs to show the persisted/edited fields.
        let json = #"{"transcription_provider":"gemini"}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertNil(AppConfig.load(from: configURL))

        let display = AppConfig.loadForDisplay(from: configURL)
        XCTAssertEqual(display?.provider, .gemini)
        XCTAssertEqual(display?.geminiProject, "")
        XCTAssertEqual(display?.geminiLocation, "global")
        XCTAssertEqual(display?.geminiModel, "gemini-3.5-flash")
    }

    func testLoadForDisplayIsNilWithoutConfigFile() {
        XCTAssertNil(AppConfig.loadForDisplay(from: configURL))
    }

    func testOpenAIConfigWithoutKeyIsNotReady() {
        // Legacy/empty OpenAI config must still gate monitoring (load -> nil).
        let json = #"{"transcription_provider":"openai","openai_api_key":""}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)
        XCTAssertNil(AppConfig.load(from: configURL))
    }

    func testDefaultProviderIsOpenAIWhenUnspecified() {
        let json = #"{"openai_api_key":"abc"}"#
        try! json.write(to: configURL, atomically: true, encoding: .utf8)
        XCTAssertEqual(AppConfig.load(from: configURL)?.provider, .openai)
    }

    func testReadinessPerProvider() {
        XCTAssertFalse(AppConfig(provider: .openai, apiKey: "").isReady)
        XCTAssertTrue(AppConfig(provider: .openai, apiKey: "k").isReady)
        // Gemini has no baked-in project default, so it needs an explicit one.
        XCTAssertFalse(AppConfig(provider: .gemini, apiKey: "").isReady)
        XCTAssertTrue(AppConfig(provider: .gemini, apiKey: "", geminiProject: "p").isReady)
        XCTAssertFalse(AppConfig(provider: .gemini, apiKey: "", geminiProject: "").isReady)
    }
}

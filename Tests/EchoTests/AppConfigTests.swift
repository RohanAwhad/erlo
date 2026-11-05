import Foundation
import XCTest

@testable import Echo

final class AppConfigTests: XCTestCase {
    private var tempDir: URL!
    private var configURL: URL!

    override func setUp() {
        super.setUp()
        tempDir = try! TestPaths.makeDirectory()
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

    /// Two concurrent read-modify-write saves must not lose each other's fields.
    func testConcurrentSaveWritersPreserveBothFields() async {
        try! #"{"transcription_provider":"openai","openai_api_key":"seed"}"#
            .write(to: configURL, atomically: true, encoding: .utf8)
        let url = configURL!
        async let keySaved = Task.detached {
            AppConfig.save(apiKey: "concurrent-key", to: url)
        }.value
        async let geminiSaved = Task.detached {
            AppConfig.save(
                geminiProject: "concurrent-project", geminiLocation: "us-central1",
                geminiModel: "gemini-3.8-flash", to: url
            )
        }.value
        let keyResult = await keySaved
        let geminiResult = await geminiSaved
        XCTAssertTrue(keyResult)
        XCTAssertTrue(geminiResult)

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.apiKey, "concurrent-key", "the key write must survive the concurrent Gemini write")
        XCTAssertEqual(reloaded?.geminiProject, "concurrent-project", "the Gemini write must survive the concurrent key write")
    }

    func testReadinessPerProvider() {
        XCTAssertFalse(AppConfig(provider: .openai, apiKey: "").isReady)
        XCTAssertTrue(AppConfig(provider: .openai, apiKey: "k").isReady)
        // Gemini has no baked-in project default, so it needs an explicit one.
        XCTAssertFalse(AppConfig(provider: .gemini, apiKey: "").isReady)
        XCTAssertTrue(AppConfig(provider: .gemini, apiKey: "", geminiProject: "p").isReady)
        XCTAssertFalse(AppConfig(provider: .gemini, apiKey: "", geminiProject: "").isReady)
    }

    // MARK: - T-004 dictation shortcut persistence

    private func configObject() -> [String: Any]? {
        guard let data = try? Data(contentsOf: configURL),
              let object = try? JSONSerialization.jsonObject(with: data) else { return nil }
        return object as? [String: Any]
    }

    private func canonicalJSON(_ object: Any) -> String {
        let data = try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    func testAbsentShortcutFieldDefaultsToRightOptionWithoutWriting() throws {
        let json = #"{"transcription_provider":"openai","openai_api_key":"abc","launch_at_login":true}"#
        try json.write(to: configURL, atomically: true, encoding: .utf8)
        let before = try Data(contentsOf: configURL)

        let display = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL))
        XCTAssertEqual(display.dictationShortcut, .default)
        XCTAssertEqual(display.dictationShortcut.effective, .rightOption)
        XCTAssertEqual(AppConfig.load(from: configURL)?.dictationShortcut, .default)
        XCTAssertEqual(try Data(contentsOf: configURL), before, "the load path must not write or migrate")

        let missingURL = tempDir.appendingPathComponent("missing.json")
        XCTAssertNil(AppConfig.loadForDisplay(from: missingURL))
        XCTAssertFalse(FileManager.default.fileExists(atPath: missingURL.path))
    }

    func testShortcutRoundTripsModifierOnlyAndKeyCombination() throws {
        try #"{"openai_api_key":"abc"}"#.write(to: configURL, atomically: true, encoding: .utf8)

        let rightOption = DictationShortcut.rightOption
        XCTAssertEqual(try AppConfig.save(dictationShortcut: rightOption, to: configURL).get().dictationShortcut,
                       .configured(rightOption))
        XCTAssertEqual(AppConfig.loadForDisplay(from: configURL)?.dictationShortcut, .configured(rightOption))
        let rawModifierOnly = try XCTUnwrap(configObject()?["dictation_shortcut"] as? [String: Any])
        XCTAssertEqual(rawModifierOnly["kind"] as? String, "modifier_keys")
        XCTAssertEqual(rawModifierOnly["modifier_keys"] as? [String], ["option_right"])

        let functionOnly = try XCTUnwrap(DictationShortcut.modifierKeys([.function]))
        _ = try AppConfig.save(dictationShortcut: functionOnly, to: configURL).get()
        XCTAssertEqual(AppConfig.loadForDisplay(from: configURL)?.dictationShortcut, .configured(functionOnly))

        let combination = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
        _ = try AppConfig.save(dictationShortcut: combination, to: configURL).get()
        XCTAssertEqual(AppConfig.loadForDisplay(from: configURL)?.dictationShortcut, .configured(combination))
        let rawCombination = try XCTUnwrap(configObject()?["dictation_shortcut"] as? [String: Any])
        XCTAssertEqual(rawCombination["kind"] as? String, "key_combination")
        XCTAssertEqual(rawCombination["key_code"] as? Int, 2)
        XCTAssertEqual(rawCombination["key_label"] as? String, "D")
        XCTAssertEqual(rawCombination["modifiers"] as? [String], ["shift", "command"])

        let functionCombination = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.function], keyCode: 2, keyLabel: "D"))
        _ = try AppConfig.save(dictationShortcut: functionCombination, to: configURL).get()
        XCTAssertEqual(AppConfig.loadForDisplay(from: configURL)?.dictationShortcut,
                       .configured(functionCombination))
    }

    func testShortcutSavePreservesAllSiblingFields() throws {
        let original = """
        {
          "transcription_provider": "gemini",
          "openai_api_key": "old-key",
          "openai_transcription_model": "custom-model",
          "openai_transcription_endpoint": "https://custom.example/v1/audio",
          "gemini_project": "my-project",
          "gemini_location": "us-central1",
          "gemini_model": "gemini-3.8-flash",
          "launch_at_login": true
        }
        """
        try original.write(to: configURL, atomically: true, encoding: .utf8)
        let shortcut = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.control, .option], keyCode: 2, keyLabel: "D"))
        _ = try AppConfig.save(dictationShortcut: shortcut, to: configURL).get()

        let loaded = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL))
        XCTAssertEqual(loaded.provider, .gemini)
        XCTAssertEqual(loaded.apiKey, "old-key")
        XCTAssertEqual(loaded.model, "custom-model")
        XCTAssertEqual(loaded.endpoint.absoluteString, "https://custom.example/v1/audio")
        XCTAssertEqual(loaded.geminiProject, "my-project")
        XCTAssertEqual(loaded.geminiLocation, "us-central1")
        XCTAssertEqual(loaded.geminiModel, "gemini-3.8-flash")
        XCTAssertEqual(loaded.dictationShortcut, .configured(shortcut))
        XCTAssertEqual(try AppConfig.loadLoginPreference(from: configURL).get(), true)
    }

    func testUnusableShortcutFieldIsReportedAndLeftUntouched() throws {
        let variants = [
            #"{"kind":"modifier_keys","modifier_keys":["command"]}"#,
            #"{"kind":"key_combination","modifiers":["option_right"],"key_code":2}"#,
        ]
        for variant in variants {
            let json = "{\"openai_api_key\":\"old-key\",\"dictation_shortcut\":\(variant)}"
            try json.write(to: configURL, atomically: true, encoding: .utf8)
            let before = try XCTUnwrap(configObject()?["dictation_shortcut"] as? [String: Any])

            let loaded = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL))
            XCTAssertEqual(loaded.dictationShortcut, .unreadable, variant)
            XCTAssertEqual(loaded.dictationShortcut.effective, .rightOption, variant)

            XCTAssertTrue(AppConfig.save(apiKey: "new-key", to: configURL), variant)
            let reloaded = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL))
            XCTAssertEqual(reloaded.apiKey, "new-key", variant)
            XCTAssertEqual(reloaded.dictationShortcut, .unreadable,
                           "a sibling save must not silently repair the unusable value: \(variant)")
            XCTAssertEqual(reloaded.dictationShortcut.effective, .rightOption, variant)

            let after = try XCTUnwrap(configObject()?["dictation_shortcut"] as? [String: Any])
            XCTAssertEqual(canonicalJSON(after), canonicalJSON(before),
                           "recognised raw fields are preserved across the read-modify-write: \(variant)")
            let fileText = String(decoding: try Data(contentsOf: configURL), as: UTF8.self)
            XCTAssertFalse(fileText.contains("isValid"), "the runtime verdict must never be written")
        }

        // Non-object value: the lenient decode yields an all-nil model rather than failing the
        // whole file, so a sibling save still lands and rewrites it as `{}` without repairing it.
        try #"{"openai_api_key":"old-key","dictation_shortcut":"right_option"}"#
            .write(to: configURL, atomically: true, encoding: .utf8)
        let nonObjectLoaded = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL),
                                            "a non-object value must not make the config undecodable")
        XCTAssertEqual(nonObjectLoaded.dictationShortcut, .unreadable)
        XCTAssertEqual(nonObjectLoaded.dictationShortcut.effective, .rightOption)
        let nonObjectEffective = nonObjectLoaded.dictationShortcut.effective

        XCTAssertTrue(AppConfig.save(apiKey: "new-key", to: configURL),
                      "a sibling save must still succeed past a non-object value")
        let nonObjectReloaded = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL))
        XCTAssertEqual(nonObjectReloaded.apiKey, "new-key")
        XCTAssertEqual(nonObjectReloaded.dictationShortcut, .unreadable,
                       "normalising the raw value to {} must not repair the unusable field")
        XCTAssertEqual(nonObjectReloaded.dictationShortcut.effective, nonObjectEffective,
                       "the effective binding must be unchanged by the sibling save")
        let rewritten = try XCTUnwrap(configObject()?["dictation_shortcut"] as? [String: Any])
        XCTAssertTrue(rewritten.isEmpty, "the non-object value is rewritten as {} on the next save")
    }

    func testShortcutResetOmitsField() throws {
        try #"{"openai_api_key":"abc"}"#.write(to: configURL, atomically: true, encoding: .utf8)
        let shortcut = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.command], keyCode: 49, keyLabel: "Space"))
        _ = try AppConfig.save(dictationShortcut: shortcut, to: configURL).get()
        XCTAssertNotNil(configObject()?["dictation_shortcut"])

        let reset = try AppConfig.save(dictationShortcut: nil, to: configURL).get()
        XCTAssertEqual(reset.dictationShortcut, .default)
        XCTAssertNil(configObject()?["dictation_shortcut"],
                     "reset removes the key instead of persisting right Option")
        XCTAssertEqual(AppConfig.loadForDisplay(from: configURL)?.dictationShortcut, .default)
        XCTAssertEqual(AppConfig.loadForDisplay(from: configURL)?.dictationShortcut.effective, .rightOption)
    }

    func testConcurrentShortcutAndApiKeyWritersPreserveBoth() async throws {
        try #"{"transcription_provider":"openai","openai_api_key":"seed"}"#
            .write(to: configURL, atomically: true, encoding: .utf8)
        let url = configURL!
        let shortcut = try XCTUnwrap(DictationShortcut.key(
            modifiers: [.command, .shift], keyCode: 2, keyLabel: "D"))
        async let shortcutSaved = Task.detached {
            AppConfig.save(dictationShortcut: shortcut, to: url)
        }.value
        async let keySaved = Task.detached {
            AppConfig.save(apiKey: "concurrent-key", to: url)
        }.value
        let shortcutResult = await shortcutSaved
        let keyResult = await keySaved
        guard case .success = shortcutResult else {
            return XCTFail("the shortcut write must succeed")
        }
        XCTAssertTrue(keyResult)

        let reloaded = try XCTUnwrap(AppConfig.loadForDisplay(from: configURL))
        XCTAssertEqual(reloaded.apiKey, "concurrent-key")
        XCTAssertEqual(reloaded.dictationShortcut, .configured(shortcut),
                       "the shortcut write must survive the concurrent key write")
    }
}

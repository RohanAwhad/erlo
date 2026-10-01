import Foundation
import XCTest

@testable import Echo

final class ShellEnvSeedTests: XCTestCase {
    private var tempDir: URL!
    private var configURL: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("echo-env-seed-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        configURL = tempDir.appendingPathComponent("config.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    private func writeProfile(_ name: String, _ contents: String) -> URL {
        let url = tempDir.appendingPathComponent(name)
        try! contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - parseAssignments

    func testParseAssignmentsHandlesExportsCommentsAndQuotes() {
        let text = """
        # export OPENAI_API_KEY=commented-out
        export OPENAI_API_KEY=sk-plain
        export GOOGLE_CLOUD_PROJECT="quoted-project"
        export VERTEX_LOCATION='single-quoted'
        export WITH_TRAILING_COMMENT=value # not part of the value
        OPENAI_API_KEY=last-wins
        """
        let parsed = ShellEnvSeed.parseAssignments(in: text)

        XCTAssertEqual(parsed["OPENAI_API_KEY"], "last-wins")
        XCTAssertEqual(parsed["GOOGLE_CLOUD_PROJECT"], "quoted-project")
        XCTAssertEqual(parsed["VERTEX_LOCATION"], "single-quoted")
        XCTAssertEqual(parsed["WITH_TRAILING_COMMENT"], "value")
    }

    func testParseAssignmentsSkipsNonAssignments() {
        let text = """
        alias codex="OPENAI_API_KEY=$OTHER codex"
        local MK="$(cat keyfile)"
        if [ -f path.zsh.inc ]; then . path.zsh.inc; fi
        some_function() {
          echo hi
        }
        """
        XCTAssertTrue(ShellEnvSeed.parseAssignments(in: text).isEmpty)
    }

    func testAccessorsPreferHigherPriorityNames() {
        let values = [
            "GCLOUD_PROJECT": "secondary",
            "GOOGLE_CLOUD_PROJECT": "primary",
            "OPENAI_API_KEY": "k",
        ]
        XCTAssertEqual(ShellEnvSeed.geminiProject(in: values), "primary")
        XCTAssertEqual(ShellEnvSeed.openAIKey(in: values), "k")
        XCTAssertNil(ShellEnvSeed.geminiProject(in: [:]))
        XCTAssertNil(ShellEnvSeed.openAIKey(in: [:]))
    }

    // MARK: - seeding

    func testSeedsOpenAIOnly() {
        let profile = writeProfile(".zshrc", "export OPENAI_API_KEY=sk-abc\n")

        let seeded = ShellEnvSeed.seedIfConfigMissing(
            configURL: configURL,
            profileURLs: [profile],
            processEnvironment: [:]
        )

        XCTAssertEqual(seeded?.provider, "openai")
        XCTAssertEqual(seeded?.apiKey, "sk-abc")
        XCTAssertEqual(AppConfig.load(from: configURL)?.apiKey, "sk-abc")
        XCTAssertEqual(AppConfig.load(from: configURL)?.provider, .openai)
    }

    func testSeedsGeminiProjectAndPrefersGemini() {
        let profile = writeProfile(".zshrc", """
        export GOOGLE_CLOUD_PROJECT=my-project
        export GOOGLE_VERTEX_LOCATION=global
        export OPENAI_API_KEY=sk-also-present
        """)

        let seeded = ShellEnvSeed.seedIfConfigMissing(
            configURL: configURL,
            profileURLs: [profile],
            processEnvironment: [:]
        )

        XCTAssertEqual(seeded?.provider, "gemini")
        XCTAssertEqual(seeded?.geminiProject, "my-project")
        XCTAssertEqual(seeded?.geminiLocation, "global")
        XCTAssertEqual(seeded?.apiKey, "sk-also-present")

        let reloaded = AppConfig.load(from: configURL)
        XCTAssertEqual(reloaded?.provider, .gemini)
        XCTAssertEqual(reloaded?.geminiProject, "my-project")
        XCTAssertEqual(reloaded?.geminiLocation, "global")
    }

    func testLaterProfileWinsAndProcessEnvironmentOverridesProfiles() {
        let zshenv = writeProfile(".zshenv", "export OPENAI_API_KEY=sk-early\n")
        let zshrc = writeProfile(".zshrc", "export OPENAI_API_KEY=sk-late\n")

        let fromProfiles = ShellEnvSeed.seedIfConfigMissing(
            configURL: configURL,
            profileURLs: [zshenv, zshrc],
            processEnvironment: [:]
        )
        XCTAssertEqual(fromProfiles?.apiKey, "sk-late")

        try? FileManager.default.removeItem(at: configURL)

        let withProcessEnv = ShellEnvSeed.seedIfConfigMissing(
            configURL: configURL,
            profileURLs: [zshenv, zshrc],
            processEnvironment: ["OPENAI_API_KEY": "sk-process"]
        )
        XCTAssertEqual(withProcessEnv?.apiKey, "sk-process")
    }

    func testSeedsNothingWhenNoCredentialsFound() {
        let profile = writeProfile(".zshrc", "export PATH=/usr/bin:/bin\n")

        let seeded = ShellEnvSeed.seedIfConfigMissing(
            configURL: configURL,
            profileURLs: [profile],
            processEnvironment: [:]
        )

        XCTAssertNil(seeded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: configURL.path))
    }

    func testNeverOverwritesAnExistingConfig() {
        try! #"{"openai_api_key":"existing-key"}"#.write(to: configURL, atomically: true, encoding: .utf8)
        let profile = writeProfile(".zshrc", "export OPENAI_API_KEY=sk-new\n")

        let seeded = ShellEnvSeed.seedIfConfigMissing(
            configURL: configURL,
            profileURLs: [profile],
            processEnvironment: [:]
        )

        XCTAssertNil(seeded)
        XCTAssertEqual(AppConfig.load(from: configURL)?.apiKey, "existing-key")
    }
}

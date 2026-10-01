import Foundation

/// Seeds `config.json` on first launch from the user's shell environment.
///
/// Rationale: someone installing a release build usually already exports their
/// credentials in `~/.zshrc` (e.g. `OPENAI_API_KEY`, `GOOGLE_CLOUD_PROJECT`).
/// Reading those once — only when no config exists — removes the hand-edit-JSON
/// step and never overwrites an existing config.
///
/// Only literal assignments are read (`export NAME=value` / `NAME=value`).
/// Values produced by command substitution (`NAME=$(op read ...)`) are not
/// resolved; put those in `config.json` instead.
enum ShellEnvSeed {
    /// zsh source order for an interactive login shell; later files win.
    static let profileFileNames = [".zshenv", ".zprofile", ".zshrc"]

    /// Candidate env names per config field, in priority order.
    static let openAIKeyNames = ["OPENAI_API_KEY"]
    static let geminiProjectNames = ["GOOGLE_CLOUD_PROJECT", "GCLOUD_PROJECT", "CLOUDSDK_CORE_PROJECT"]
    static let geminiLocationNames = ["GOOGLE_VERTEX_LOCATION", "VERTEX_LOCATION", "GOOGLE_CLOUD_LOCATION"]

    /// Seeds the real config path when the file does not exist yet.
    /// Returns the config written, or nil when nothing was seeded.
    @discardableResult
    static func seedIfConfigMissing() -> PersistedConfig? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let profileURLs = profileFileNames.map { home.appendingPathComponent($0) }

        let result = seedIfConfigMissing(
            configURL: AppConfig.configFileURL,
            profileURLs: profileURLs,
            processEnvironment: ProcessInfo.processInfo.environment
        )

        if let result {
            EchoLogger.log(
                "env_seed provider=\(result.provider ?? "none") openai_key=\(result.apiKey != nil) gemini_project=\(result.geminiProject ?? "none")"
            )
        }

        return result
    }

    /// Path-parameterized core (testable). Reads the profiles in order, merges
    /// the launch environment over them, maps the first matching names to
    /// config fields, and writes the config only when it is missing and at
    /// least one credential was found. Gemini wins when both are present.
    @discardableResult
    static func seedIfConfigMissing(
        configURL: URL,
        profileURLs: [URL],
        processEnvironment: [String: String]
    ) -> PersistedConfig? {
        guard !FileManager.default.fileExists(atPath: configURL.path) else {
            return nil
        }

        let values = scanValues(profileURLs: profileURLs, processEnvironment: processEnvironment)
        let apiKey = openAIKey(in: values)
        let project = geminiProject(in: values)
        guard apiKey != nil || project != nil else {
            return nil
        }

        let persisted = PersistedConfig(
            provider: (project != nil ? TranscriptionProvider.gemini : .openai).rawValue,
            apiKey: apiKey,
            geminiProject: project,
            geminiLocation: firstValue(in: values, names: geminiLocationNames)
        )

        guard AppConfig.write(persisted, to: configURL) else {
            return nil
        }
        return persisted
    }

    /// Reads the default profile paths plus the launch environment, without
    /// writing anything. Used to prefill the settings fields even when a
    /// config already exists (which suppresses seeding).
    static func scanValuesAtDefaultPaths() -> [String: String] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let profileURLs = profileFileNames.map { home.appendingPathComponent($0) }
        return scanValues(profileURLs: profileURLs, processEnvironment: ProcessInfo.processInfo.environment)
    }

    /// Parses the profiles in order (later assignments win) and merges the
    /// launch environment over them: an app launched from a terminal inherits
    /// the live shell's exports, which are closer than what is on disk.
    static func scanValues(profileURLs: [URL], processEnvironment: [String: String]) -> [String: String] {
        var values: [String: String] = [:]
        for url in profileURLs {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else {
                continue
            }
            values.merge(parseAssignments(in: text)) { _, new in new }
        }

        values.merge(processEnvironment) { _, new in new }
        return values
    }

    static func openAIKey(in values: [String: String]) -> String? {
        firstValue(in: values, names: openAIKeyNames)
    }

    static func geminiProject(in values: [String: String]) -> String? {
        firstValue(in: values, names: geminiProjectNames)
    }

    /// Extracts literal `export NAME=value` / `NAME=value` assignments from
    /// shell profile text. Commented lines are ignored, later assignments win,
    /// and matching quotes plus a trailing ` # comment` are stripped.
    static func parseAssignments(in text: String) -> [String: String] {
        var assignments: [String: String] = [:]

        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else {
                continue
            }

            if line.hasPrefix("export ") {
                line = String(line.dropFirst("export ".count)).trimmingCharacters(in: .whitespaces)
            }

            guard let equalsIndex = line.firstIndex(of: "=") else {
                continue
            }

            let name = String(line[..<equalsIndex]).trimmingCharacters(in: .whitespaces)
            guard isEnvironmentName(name) else {
                continue
            }

            let value = unquoting(String(line[line.index(after: equalsIndex)...]).trimmingCharacters(in: .whitespaces))
            guard !value.isEmpty else {
                continue
            }

            assignments[name] = value
        }

        return assignments
    }

    private static func firstValue(in values: [String: String], names: [String]) -> String? {
        for name in names {
            if let value = values[name], !value.isEmpty {
                return value
            }
        }
        return nil
    }

    private static func isEnvironmentName(_ name: String) -> Bool {
        guard let first = name.first, first.isLetter || first == "_" else {
            return false
        }
        return name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
    }

    /// Strips matching surrounding quotes and any trailing ` # comment`, so
    /// `"sk-abc" # personal key` parses to `sk-abc`.
    private static func unquoting(_ value: String) -> String {
        if let quote = value.first, quote == "\"" || quote == "'" {
            if let closing = value.lastIndex(of: quote), closing != value.startIndex {
                return String(value[value.index(after: value.startIndex)..<closing])
            }
            return String(value.dropFirst())
        }

        if let commentStart = value.range(of: " #") {
            return String(value[..<commentStart.lowerBound]).trimmingCharacters(in: .whitespaces)
        }

        return value
    }
}

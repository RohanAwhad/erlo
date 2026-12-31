import CryptoKit
import Foundation
import XCTest

@testable import Erlo

final class BrandingAuditTests: OfflineTestCase {
    static let oldBrandTokens: [String] = [
        "Echo", "ECHO_", "superwhisper", "Superwhisper", "SuperWhisper",
        "com.echo.app", "Application Support/Echo", "echo_diagnostics", "echo-", "echo.",
        "com.rohanawhad.echo", "group.com.rohanawhad.echo", "echo://",
    ]

    static let liveDocs: [String] = [
        "README.md", "INSTALL.md", "UNINSTALL.md", "AGENTS.md",
        "docs/SETUP.md", "docs/troubleshooting-permissions.md", "docs/recording-reliability.md",
        "docs/name-conflict-check.md", "LICENSE", ".gitignore",
    ]

    static let historicalFileHashes: [String: String] = [
        "spec.md": "f0a9c3571bdd40c97cbe7c83e5c853902ee96772e9411166a2ca5571a8fc15ff",
        "docs/amber-ember-hud-spec.md": "ed0fd603a8e33ed6e74750f7ba4a886838fa5b6d96ccc3cfeb76e110fc7b5ec3",
        "docs/clipboard-free-dictation-spec.md": "777a9ae4667e6b83e4e090f03c8fe28e38e24671a483ad5bd4f07501bc9f0a8c",
        "docs/input-monitoring-spec.md": "400349ca1cac68409130541e142f9b862b73ea63e37d7ca6d328b9066c0d873b",
        "docs/live-transcription-hud-spec.md": "7a7ab361181cee7f3410cd86204b796d76b33adff6fd33b3ccf8767869b708af",
        "docs/speak-with-echo-spec.md": "be4e1cf5b38c116b2ecaaa0ba851b7943dbf38fde8fc4819cbe14891806360a8",
        "docs/transcription-history-spec.md": "67b2871176e3cd67b73699bfdb7e9be5de6f5da3cacb2ad3569bfb5886815408",
        "docs/RESEARCH_superwhisper_echo.md": "37ce25a6c548d3a6aa0b043810da91a1d73cc86d771bfd3930f37a7ce9aeeb69",
        "docs/rename-to-erlo-spec.md": "77d063d3bc98b639de5edeadf12fcfd84c527218b2b569e9c41fdcd358184091",
        ".hai/state.yaml": "e3109f8e563341c78fa9dc3eda9a97f94e47af69341d88069d026c0c279b7b01",
        "docs/evidence": "81c2aa7430295731d674c5a4381caa20ddc3fabef3d2304d05e7a1bf39fc387d",
        "docs/ui-drafts": "1f2a993b44b9200be24e1e3a0a404d1db624fe8f6201e81a0022d7e9a53e3d5d",
    ]

    static let historicalDevlogPrefixByteCount = 105835
    static let historicalDevlogPrefixHash = "7469d500160ff498fa376c5d91f52aefde81559e5b890e4dc2dddccad487895a"

    // MARK: - Marker strip (SD-006)

    private static func marker(_ line: String) -> String? {
        var text = line.trimmingCharacters(in: .whitespaces)
        while text.hasPrefix(">") {
            text = String(text.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        if text == "<!-- legacy-identifiers:start -->" || text == "# legacy-identifiers:start" {
            return "start"
        }
        if text == "<!-- legacy-identifiers:end -->" || text == "# legacy-identifiers:end" {
            return "end"
        }
        return nil
    }

    static func stripLegacyRegions(_ text: String) -> String {
        var kept: [String] = []
        var skipping = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if let marker = marker(String(line)) {
                skipping = marker == "start"
                continue
            }
            if !skipping { kept.append(String(line)) }
        }
        return kept.joined(separator: "\n")
    }

    private static func oldBrandViolations(in text: String, path: String) -> [String] {
        var violations: [String] = []
        var skipping = false
        for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            if let marker = marker(String(line)) {
                skipping = marker == "start"
                continue
            }
            guard !skipping else { continue }
            let lineText = String(line)
            for token in oldBrandTokens where lineText.contains(token) {
                violations.append("\(path):\(index + 1): old brand token \(token) outside a marked legacy region")
            }
        }
        return violations
    }

    // MARK: - Discovery and hash helpers

    private func text(_ relativePath: String) throws -> String {
        try String(contentsOf: TestPaths.worktreeRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private static func hex(_ digest: SHA256.Digest) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }

    private func sha256(_ data: Data) -> String { Self.hex(SHA256.hash(data: data)) }

    private func directoryAggregate(_ relativePath: String) throws -> String {
        let base = TestPaths.worktreeRoot.appendingPathComponent(relativePath, isDirectory: true)
        let fileManager = FileManager.default
        let subpaths = try fileManager.subpathsOfDirectory(atPath: base.path)
        var relativePaths: [String] = []
        for subpath in subpaths {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(
                atPath: base.appendingPathComponent(subpath).path, isDirectory: &isDirectory),
                !isDirectory.boolValue else { continue }
            relativePaths.append(relativePath + "/" + subpath)
        }
        var hasher = SHA256()
        for relative in relativePaths.sorted() {
            let url = TestPaths.worktreeRoot.appendingPathComponent(relative)
            hasher.update(data: Data(relative.utf8))
            hasher.update(data: Data([0]))
            hasher.update(data: try Data(contentsOf: url))
            hasher.update(data: Data([0]))
        }
        return Self.hex(hasher.finalize())
    }

    private func auditedFilePaths() throws -> [String] {
        let root = TestPaths.worktreeRoot
        let fileManager = FileManager.default
        var paths: [String] = []

        let sourceRoot = root.appendingPathComponent("Sources/erlo")
        for subpath in try fileManager.subpathsOfDirectory(atPath: sourceRoot.path) where subpath.hasSuffix(".swift") {
            if subpath == "LegacyIdentity.swift" || subpath.hasSuffix("/LegacyIdentity.swift") { continue }
            paths.append("Sources/erlo/" + subpath)
        }
        paths.append("Package.swift")
        paths.append(contentsOf: Self.liveDocs)
        for directory in ["scripts", "ios"] {
            let base = root.appendingPathComponent(directory)
            guard fileManager.fileExists(atPath: base.path) else { continue }
            for subpath in try fileManager.subpathsOfDirectory(atPath: base.path) {
                let absolute = base.appendingPathComponent(subpath)
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: absolute.path, isDirectory: &isDirectory),
                      !isDirectory.boolValue else { continue }
                paths.append(directory + "/" + subpath)
            }
        }
        return Array(Set(paths)).sorted()
    }

    private func readableText(_ relativePath: String) -> String? {
        try? String(contentsOf: TestPaths.worktreeRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    // MARK: - T-011 / G-07 product, scripts, iOS, live docs, .gitignore

    func testNoOldBrandTokenOutsideLegacyIdentityOrMarkedRegions() throws {
        XCTAssertTrue(readableText("Sources/erlo/LegacyIdentity.swift")?.contains("com.echo.app") ?? false)
        let files = try auditedFilePaths()
        XCTAssertGreaterThan(files.count, 40)
        var violations: [String] = []
        for path in files {
            guard let text = readableText(path) else {
                XCTFail("audited file is not UTF-8 text: \(path)")
                continue
            }
            violations.append(contentsOf: Self.oldBrandViolations(in: text, path: path))
        }
        XCTAssertTrue(violations.isEmpty, "old brand tokens outside allowed locations:\n" + violations.joined(separator: "\n"))
    }

    func testMarkerStripCoversBothMarkdownAndShellAndLeavesOtherTextAlone() {
        let markdown = "Erlo\n<!-- legacy-identifiers:start -->\nEcho\n<!-- legacy-identifiers:end -->\nErlo app\n"
        XCTAssertFalse(Self.stripLegacyRegions(markdown).contains("Echo"))
        XCTAssertTrue(Self.stripLegacyRegions(markdown).contains("Erlo app"))
        let shell = "APP=Erlo\n# legacy-identifiers:start\nAPP_BUNDLE_ID=com.echo.app\n# legacy-identifiers:end\necho hi\n"
        let stripped = Self.stripLegacyRegions(shell)
        XCTAssertFalse(stripped.contains("com.echo.app"))
        XCTAssertTrue(stripped.contains("echo hi"))
        XCTAssertEqual(Self.oldBrandViolations(in: "Erlo\nEcho\n", path: "fixture").count, 1)
        XCTAssertTrue(Self.oldBrandViolations(in: markdown, path: "fixture").isEmpty)
    }

    func testHistoricalRecordsArePresentAndUnchanged() throws {
        for (path, expected) in Self.historicalFileHashes.sorted(by: { $0.key < $1.key }) {
            let url = TestPaths.worktreeRoot.appendingPathComponent(path)
            var isDirectory: ObjCBool = false
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), "missing \(path)")
            let actual: String
            if isDirectory.boolValue {
                actual = try directoryAggregate(path)
            } else {
                actual = sha256(try Data(contentsOf: url))
            }
            XCTAssertEqual(actual, expected, "historical record changed: \(path)")
        }
        let devlogs = try Data(contentsOf: TestPaths.worktreeRoot.appendingPathComponent("devlogs.md"))
        XCTAssertGreaterThanOrEqual(devlogs.count, Self.historicalDevlogPrefixByteCount)
        let prefix = devlogs.prefix(Self.historicalDevlogPrefixByteCount)
        XCTAssertEqual(sha256(Data(prefix)), Self.historicalDevlogPrefixHash,
                       "pre-rename devlog bytes must stay untouched")
    }

    // MARK: - T-015 iOS naming

    func testIOSNamingHasNoLegacyTokensAndUsesErloIdentifiers() throws {
        let project = try text("ios/project.yml")
        XCTAssertFalse(project.contains("Echo"))
        XCTAssertTrue(project.contains("PRODUCT_BUNDLE_IDENTIFIER: com.rohanawhad.erlo"))
        XCTAssertTrue(project.contains("PRODUCT_BUNDLE_IDENTIFIER: com.rohanawhad.erlo.keyboard"))
        XCTAssertTrue(project.contains("group.com.rohanawhad.erlo"))
        let secrets = try text("ios/scripts/make_secrets.sh")
        XCTAssertTrue(secrets.contains("Application Support/Erlo/config.json"))
        XCTAssertTrue(secrets.contains("/../Erlo/Secrets.swift"))
        let swiftFiles = try FileManager.default.subpathsOfDirectory(atPath:
            TestPaths.worktreeRoot.appendingPathComponent("ios").path).filter { $0.hasSuffix(".swift") }
        for file in swiftFiles {
            let contents = try String(contentsOf: TestPaths.worktreeRoot.appendingPathComponent("ios").appendingPathComponent(file),
                                      encoding: .utf8)
            XCTAssertTrue(Self.oldBrandViolations(in: contents, path: "ios/" + file).isEmpty, file)
        }
    }

    // MARK: - T-016 live docs

    func testLiveDocsUseOnlyNewRepositoryURLAndRequiredStatements() throws {
        let strippedDocs = try Self.liveDocs.map { (path: $0, text: Self.stripLegacyRegions(try text($0))) }
        let oldURL = "https://github.com/RohanAwhad/superwhisper-clone"
        let newURL = "https://github.com/RohanAwhad/erlo"
        for doc in strippedDocs {
            XCTAssertFalse(doc.text.contains(oldURL), "old repository URL outside a marked legacy region in \(doc.path)")
            for line in doc.text.split(separator: "\n") where line.contains("https://github.com/") {
                XCTAssertTrue(line.contains(newURL), "unexpected repository URL in \(doc.path): \(line)")
            }
        }
        let readme = try text("README.md")
        XCTAssertTrue(readme.contains("https://github.com/RohanAwhad/erlo"))
        XCTAssertTrue(readme.contains("## License"))
        XCTAssertTrue(readme.contains("MIT"))
        XCTAssertTrue(readme.lowercased().contains("independent project"))
        XCTAssertTrue(readme.lowercased().contains("not affiliated"))
        XCTAssertTrue(readme.contains("LICENSE"))
        XCTAssertTrue(readme.contains("name-conflict-check.md"))

        let license = try text("LICENSE")
        XCTAssertTrue(license.contains("MIT License"))
        XCTAssertTrue(license.contains("Permission is hereby granted"))
        XCTAssertTrue(license.contains("Rohan Awhad"))

        let conflict = try text("docs/name-conflict-check.md")
        for required in ["preliminary", "not legal clearance", "ERLOOM", "ERLOVA", "ARLO",
                         "Construcciones Mecanicas Erlo", "RDAP", "2026-12-30", "Erlo"] {
            XCTAssertTrue(conflict.contains(required), "name-conflict record missing \(required)")
        }
        XCTAssertTrue(conflict.lowercased().contains("not legal clearance"))
        let setup = try text("docs/SETUP.md")
        XCTAssertFalse(setup.isEmpty)
        XCTAssertTrue(setup.contains("name-conflict-check.md"))
        XCTAssertTrue(try text("INSTALL.md").contains(".legacy-"))
        XCTAssertTrue(setup.contains("Rollback") || setup.contains("roll back"),
                      "SETUP must document rollback")
    }

    func testGitignoreUsesErloIOSPaths() throws {
        let gitignore = try text(".gitignore")
        XCTAssertTrue(gitignore.contains("ios/Erlo/Secrets.swift"))
        XCTAssertTrue(gitignore.contains("ios/Erlo.xcodeproj/"))
        XCTAssertTrue(gitignore.contains("ios/Erlo/Erlo.entitlements"))
        XCTAssertTrue(gitignore.contains("ios/ErloKeyboard/ErloKeyboard.entitlements"))
        XCTAssertFalse(gitignore.contains("ios/Echo"))
    }
}

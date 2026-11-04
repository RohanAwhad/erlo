import Foundation
import XCTest

/// Executable form of the clipboard invariant (INT-014): it reads repository source text only.
/// Nothing here touches a system pasteboard, the network, the clock or a user directory.
struct AuditedFile: Equatable {
    let path: String
    let text: String
}

/// SD-013 projection: all whitespace removed, and every kept character remembers its 1-based source line.
struct NormalizedFile: Equatable {
    let stripped: String
    let lineOfStrippedIndex: [Int]
}

struct RequiredOccurrence: Equatable {
    let needle: String
    let count: Int
}

enum Containment: Equatable {
    case functionSpan(declaration: String)
    case closureSpan(opener: String)

    var anchor: String {
        switch self {
        case let .functionSpan(declaration): return declaration
        case let .closureSpan(opener): return opener
        }
    }

    /// A closure counts as entered only from inside its own body; a declaration may carry its tokens on the signature lines.
    var requiresStrictlyInsideSpan: Bool {
        switch self {
        case .functionSpan: return false
        case .closureSpan: return true
        }
    }
}

struct AllowedSite: Equatable {
    let siteID: String
    let path: String
    let tokenCounts: [String: Int]
    let requiredOccurrences: [RequiredOccurrence]
    let containment: Containment
    let forbiddenTokens: [String]
}

enum AuditViolationKind: Equatable {
    case forbiddenToken
    case countMismatch(expected: Int, observed: Int)
    case missingRequiredSite
    case missingRequiredContext(String)
    case discoveryFailure
}

struct AuditViolation: Equatable, Error {
    let path: String
    let line: Int
    let token: String
    let kind: AuditViolationKind

    var message: String {
        switch kind {
        case .forbiddenToken:
            return "\(path):\(line) token=\(token) kind=forbiddenToken"
        case let .countMismatch(expected, observed):
            return "\(path):\(line) token=\(token) kind=countMismatch expected=\(expected) observed=\(observed)"
        case .missingRequiredSite:
            return "\(path):\(line) token=\(token) kind=missingRequiredSite"
        case let .missingRequiredContext(context):
            return "\(path):\(line) token=\(token) kind=missingRequiredContext context=\(context)"
        case .discoveryFailure:
            return "\(path):\(line) token=\(token) kind=discoveryFailure"
        }
    }
}

enum Scope: String, CaseIterable {
    case product
    case testTarget

    var relativePath: String {
        switch self {
        case .product: return "Sources/superwhisper"
        case .testTarget: return "Tests/EchoTests"
        }
    }

    var minimumFileCount: Int {
        switch self {
        case .product: return PasteboardAudit.minimumProductSourceFiles
        case .testTarget: return PasteboardAudit.minimumTestSourceFiles
        }
    }
}

/// The audit engine. Discovery is fail closed: a scope that cannot be enumerated returns a violation,
/// never an empty success. Matching is a pure function over strings; nothing outside Foundation file
/// reading is called and nothing is persisted.
enum PasteboardAudit {
    /// Family A, the complete 24-token list of pasteboard API identifiers (§4.4).
    static let familyA: [String] = [
        "NSPasteboard",
        "UIPasteboard",
        "NSGeneralPboard",
        "PboardType",
        "pasteboardItems",
        "changeCount",
        "clearContents(",
        "prepareForNewContents(",
        "releaseGlobally(",
        "addTypes(",
        "declareTypes(",
        "setString(",
        "setData(",
        "setPropertyList(",
        "writeObjects(",
        "string(forType:",
        "data(forType:",
        "propertyList(forType:",
        "availableType(from:",
        "canReadObject(",
        "canReadItem(",
        "readObjects(",
        "pbcopy",
        "pbpaste",
    ]

    /// Family B, the clipboard-mediated paste and dynamic-dispatch vectors (§4.4).
    static let familyB: [String] = [
        "maskCommand",
        "kVK_ANSI_V",
        "osascript",
        "NSAppleScript",
        "dlsym",
        "NSClassFromString",
    ]

    /// Family C, programmatic dispatch of platform text editing (§4.4). Product source only.
    static let familyC: [String] = [
        "NSText.",
        "NSSelectorFromString(",
        "sendAction(",
        "NSApp.sendAction",
        "perform(#selector(NSText.",
    ]

    /// §2.3 scan matrix: family C is product only, so only families A and B are exemption aware.
    static let exemptFamilyScans: [String] = ["A", "B"]

    static let minimumProductSourceFiles = 22
    static let minimumTestSourceFiles = 27

    static let editMenuPath = "Sources/superwhisper/UI/EchoMainMenu.swift"
    static let editMenuTextSelectorCount = 4
    static let editMenuSelectorFactoryCount = 2
    static let editMenuSelectors: [String] = ["undo:", "redo:"]
    static let editMenuTextSelectors: [String] = ["cut", "copy", "paste", "selectAll"]
    static let editingSelectors: [String] = ["paste:", "copy:", "cut:", "selectAll:"]
    static let dispatchTokens: [String] = ["sendAction(", "NSApp.sendAction", "perform(#selector(NSText."]

    static let writeTokens: [String] = [
        "setString(",
        "setData(",
        "setPropertyList(",
        "clearContents(",
        "prepareForNewContents(",
        "writeObjects(",
        "addTypes(",
        "declareTypes(",
    ]

    static let readTokens: [String] = [
        "string(forType:",
        "data(forType:",
        "propertyList(forType:",
        "availableType(from:",
        "canReadObject(",
        "canReadItem(",
        "readObjects(",
        "pasteboardItems",
    ]

    static let selectorFactoryPrefix = "NSSelectorFromString(\""
    static let appKitModuleName = "AppKit"

    /// Exactly the two allowed sites of §4.3, each with the complete 24-entry family-A map, exact
    /// required occurrences, brace-matched containment and the forbidden tokens of the opposite direction.
    static let allowedSites: [AllowedSite] = [
        AllowedSite(
            siteID: "AS-1",
            path: "Sources/superwhisper/AppDelegate.swift",
            tokenCounts: completeTokenCounts(["NSPasteboard": 1, "string(forType:": 1]),
            requiredOccurrences: [
                RequiredOccurrence(needle: "@objc func speakSelection(", count: 1),
            ],
            containment: .functionSpan(declaration: "@objc func speakSelection("),
            forbiddenTokens: writeTokens
        ),
        AllowedSite(
            siteID: "AS-2",
            path: "Sources/superwhisper/MainPageRuntime.swift",
            tokenCounts: completeTokenCounts(["NSPasteboard": 1, "clearContents(": 1, "setString(": 1]),
            requiredOccurrences: [
                RequiredOccurrence(needle: "let copyTextToPasteboard: (String) -> Bool", count: 1),
                RequiredOccurrence(needle: "dependencies.copyTextToPasteboard(", count: 1),
                RequiredOccurrence(needle: "copyTextToPasteboard: { text in", count: 1),
                RequiredOccurrence(needle: "copyTextToPasteboard", count: 3),
            ],
            containment: .closureSpan(opener: "copyTextToPasteboard: { text in"),
            forbiddenTokens: readTokens
        ),
    ]

    /// Complete map with explicit zeros, so a missing entry in an allowed-site table cannot silently pass.
    static func completeTokenCounts(_ observed: [String: Int]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for token in familyA {
            counts[token] = observed[token] ?? 0
        }
        return counts
    }

    static let guardSourcePath: String = URL(fileURLWithPath: #filePath).standardizedFileURL.path

    /// §2.3 single exemption: the guard file is identified from its own source path, never by a hardcoded name.
    static var exemptFilePath: String {
        repoRelativePath(of: guardSourcePath, under: TestPaths.worktreeRoot) ?? ""
    }

    static var exemptFilePaths: Set<String> {
        Set([exemptFilePath].filter { !$0.isEmpty })
    }

    /// Path-canonicalisation robust: both the checkout root and the candidate path are standardized before the
    /// prefix comparison, so a checkout reached through a symlinked prefix still resolves to the same relative path.
    static func repoRelativePath(of absolutePath: String, under root: URL) -> String? {
        let rootPath = root.standardizedFileURL.path
        let candidatePath = URL(fileURLWithPath: absolutePath).standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard candidatePath.hasPrefix(prefix) else { return nil }
        return String(candidatePath.dropFirst(prefix.count))
    }

    // MARK: - Projection and matching

    /// SD-013: whitespace-insensitive projection with an index to original-line map.
    static func normalize(_ text: String) -> NormalizedFile {
        var stripped = String()
        var lineOfStrippedIndex: [Int] = []
        var line = 1
        for character in text {
            if character == "\n" {
                line += 1
                continue
            }
            if character.isWhitespace { continue }
            stripped.append(character)
            lineOfStrippedIndex.append(line)
        }
        return NormalizedFile(stripped: stripped, lineOfStrippedIndex: lineOfStrippedIndex)
    }

    static func whitespaceFree(_ text: String) -> String {
        String(text.filter { !$0.isWhitespace })
    }

    static func occurrenceOffsets(of needle: String, in normalized: NormalizedFile) -> [Int] {
        let search = whitespaceFree(needle)
        let haystack = normalized.stripped
        guard !search.isEmpty, !haystack.isEmpty else { return [] }
        var offsets: [Int] = []
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex,
              let range = haystack.range(of: search, range: searchStart..<haystack.endIndex) {
            offsets.append(haystack.distance(from: haystack.startIndex, to: range.lowerBound))
            searchStart = range.upperBound
        }
        return offsets
    }

    static func occurrenceCount(of needle: String, in normalized: NormalizedFile) -> Int {
        occurrenceOffsets(of: needle, in: normalized).count
    }

    static func occurrenceLines(of needle: String, in normalized: NormalizedFile) -> [Int] {
        occurrenceOffsets(of: needle, in: normalized).map { normalized.lineOfStrippedIndex[$0] }
    }

    static func tokenCounts(in normalized: NormalizedFile, tokens: [String]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for token in tokens {
            counts[token] = occurrenceCount(of: token, in: normalized)
        }
        return counts
    }

    static func familyAOccurrences(in normalized: NormalizedFile) -> [(token: String, line: Int)] {
        var found: [(token: String, line: Int)] = []
        for token in familyA {
            for line in occurrenceLines(of: token, in: normalized) {
                found.append((token: token, line: line))
            }
        }
        return found.sorted { left, right in
            left.line == right.line ? left.token < right.token : left.line < right.line
        }
    }

    /// Brace-matched line span of the single required context. A missing or duplicated anchor returns nil
    /// so the caller fails closed instead of silently accepting an unverifiable span.
    static func containmentSpan(for site: AllowedSite, in normalized: NormalizedFile) -> ClosedRange<Int>? {
        let offsets = occurrenceOffsets(of: site.containment.anchor, in: normalized)
        guard offsets.count == 1, let anchorOffset = offsets.first else { return nil }
        let haystack = normalized.stripped
        let anchorStart = haystack.index(haystack.startIndex, offsetBy: anchorOffset)
        guard let braceRange = haystack.range(of: "{", range: anchorStart..<haystack.endIndex) else { return nil }
        var depth = 1
        var index = haystack.index(after: braceRange.lowerBound)
        while index < haystack.endIndex {
            let character = haystack[index]
            if character == "{" {
                depth += 1
            } else if character == "}" {
                depth -= 1
                if depth == 0 {
                    let closingOffset = haystack.distance(from: haystack.startIndex, to: index)
                    return normalized.lineOfStrippedIndex[anchorOffset]...normalized.lineOfStrippedIndex[closingOffset]
                }
            }
            index = haystack.index(after: index)
        }
        return nil
    }

    static func isContained(_ line: Int, in span: ClosedRange<Int>, site: AllowedSite) -> Bool {
        if site.containment.requiresStrictlyInsideSpan {
            return line > span.lowerBound && line < span.upperBound
        }
        return span.contains(line)
    }

    // MARK: - Classifier

    /// Pure: no I/O, no clock, no environment. Scanned under the §2.3 matrix: the product is never exempt;
    /// in the test target only the exempt guard file is skipped, and only from literal matching (its no-call
    /// rule is asserted separately by the suite itself).
    static func violations(in files: [AuditedFile], scope: Scope, allowedSites: [AllowedSite],
                           exempt: Set<String>) -> [AuditViolation] {
        var violations: [AuditViolation] = []
        for file in files.sorted(by: { $0.path < $1.path }) {
            if scope == .testTarget, exempt.contains(file.path) { continue }
            let normalized = normalize(file.text)
            if scope == .product, let site = allowedSites.first(where: { $0.path == file.path }) {
                violations.append(contentsOf: allowedSiteViolations(for: site, in: normalized))
            } else {
                violations.append(contentsOf: forbiddenTokenViolations(tokens: familyA, path: file.path,
                                                                       normalized: normalized))
            }
            violations.append(contentsOf: forbiddenTokenViolations(tokens: familyB, path: file.path,
                                                                   normalized: normalized))
            if scope == .product {
                violations.append(contentsOf: dispatchViolations(path: file.path, normalized: normalized))
            }
        }
        return violations
    }

    static func allowedSiteViolations(for site: AllowedSite, in normalized: NormalizedFile) -> [AuditViolation] {
        var violations: [AuditViolation] = []
        let observed = tokenCounts(in: normalized, tokens: familyA)
        for token in familyA {
            let expected = site.tokenCounts[token] ?? 0
            let count = observed[token] ?? 0
            if expected != count {
                violations.append(AuditViolation(path: site.path,
                                                 line: occurrenceLines(of: token, in: normalized).first ?? 0,
                                                 token: token,
                                                 kind: .countMismatch(expected: expected, observed: count)))
            }
        }
        for required in site.requiredOccurrences {
            let count = occurrenceCount(of: required.needle, in: normalized)
            if count != required.count {
                violations.append(AuditViolation(path: site.path,
                                                 line: occurrenceLines(of: required.needle, in: normalized).first ?? 0,
                                                 token: whitespaceFree(required.needle),
                                                 kind: .countMismatch(expected: required.count, observed: count)))
            }
        }
        violations.append(contentsOf: forbiddenTokenViolations(tokens: site.forbiddenTokens, path: site.path,
                                                                normalized: normalized))
        if let span = containmentSpan(for: site, in: normalized) {
            for occurrence in familyAOccurrences(in: normalized) {
                if !isContained(occurrence.line, in: span, site: site) {
                    violations.append(AuditViolation(path: site.path, line: occurrence.line, token: occurrence.token,
                                                     kind: .forbiddenToken))
                }
            }
        } else {
            violations.append(AuditViolation(path: site.path, line: 0,
                                             token: whitespaceFree(site.containment.anchor),
                                             kind: .missingRequiredContext("\(site.siteID) containment span")))
        }
        return violations
    }

    static func forbiddenTokenViolations(tokens: [String], path: String,
                                         normalized: NormalizedFile) -> [AuditViolation] {
        var violations: [AuditViolation] = []
        for token in tokens {
            for line in occurrenceLines(of: token, in: normalized) {
                violations.append(AuditViolation(path: path, line: line, token: token, kind: .forbiddenToken))
            }
        }
        return violations
    }

    static func dispatchViolations(path: String, normalized: NormalizedFile) -> [AuditViolation] {
        var violations = forbiddenTokenViolations(tokens: dispatchTokens, path: path, normalized: normalized)
        if path != editMenuPath {
            violations.append(contentsOf: forbiddenTokenViolations(tokens: ["NSText.", "NSSelectorFromString("],
                                                                   path: path, normalized: normalized))
        }
        for selector in editingSelectors {
            violations.append(contentsOf: forbiddenTokenViolations(tokens: [selectorFactoryPrefix + selector],
                                                                   path: path, normalized: normalized))
        }
        return violations
    }

    /// An allowed site whose file is absent from the product scope is a missing required site, never silence.
    static func missingAllowedSites(in files: [AuditedFile], allowedSites: [AllowedSite]) -> [AuditViolation] {
        let paths = Set(files.map(\.path))
        return allowedSites.filter { !paths.contains($0.path) }.map { site in
            AuditViolation(path: site.path, line: 0, token: site.siteID, kind: .missingRequiredSite)
        }
    }

    // MARK: - Discovery

    /// Only file reading, and fail closed: the root and the scope must exist, every file in the scope must
    /// read as UTF-8, and the scope must meet its own floor. Allowed-site presence is not a discovery
    /// condition (§4.2); it is asserted by the allowed-site check.
    static func enumerate(treeRoot: URL, scope: Scope) -> Result<[AuditedFile], AuditViolation> {
        let rootPath = treeRoot.standardizedFileURL.path
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: rootPath, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .failure(AuditViolation(path: "", line: 0, token: rootPath, kind: .discoveryFailure))
        }
        let scopePath = scope.relativePath
        let scopeRoot = treeRoot.appendingPathComponent(scopePath, isDirectory: true)
        guard FileManager.default.fileExists(atPath: scopeRoot.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return .failure(AuditViolation(path: scopePath, line: 0, token: scopePath, kind: .discoveryFailure))
        }
        guard let relativePaths = try? FileManager.default.subpathsOfDirectory(atPath: scopeRoot.path) else {
            return .failure(AuditViolation(path: scopePath, line: 0, token: scopePath, kind: .discoveryFailure))
        }
        var files: [AuditedFile] = []
        for relative in relativePaths.filter({ $0.hasSuffix(".swift") }).sorted() {
            let absolute = scopeRoot.appendingPathComponent(relative)
            guard let text = try? String(contentsOf: absolute, encoding: .utf8) else {
                return .failure(AuditViolation(path: scopePath + "/" + relative, line: 0, token: relative,
                                               kind: .discoveryFailure))
            }
            files.append(AuditedFile(path: scopePath + "/" + relative, text: text))
        }
        guard files.count >= scope.minimumFileCount else {
            return .failure(AuditViolation(path: scopePath, line: 0,
                                           token: "files=\(files.count) floor=\(scope.minimumFileCount)",
                                           kind: .discoveryFailure))
        }
        return .success(files)
    }

    // MARK: - No-call rule support

    /// Mirrors the gate's literal strip: every double-quoted literal is removed while its newlines are kept,
    /// so source line numbers stay valid. An unterminated literal returns the input unchanged, so a stray
    /// quote can never hide following code from the scan; comments are deliberately left intact.
    static func codeWithoutStringLiterals(_ text: String) -> String {
        var result = String()
        var inLiteral = false
        var escaped = false
        for character in text {
            if inLiteral {
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inLiteral = false
                } else if character == "\n" {
                    result.append("\n")
                }
            } else if character == "\"" {
                inLiteral = true
            } else {
                result.append(character)
            }
        }
        return inLiteral ? text : result
    }

    static func importedModules(in code: String) -> [String] {
        let prefix = "import "
        return code.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
            let trimmed = String(line).trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(prefix) else { return nil }
            return String(trimmed.dropFirst(prefix.count))
        }
    }
}

extension Result where Failure == AuditViolation {
    var value: Success? {
        if case let .success(value) = self { return value }
        return nil
    }

    var discoveryViolation: AuditViolation? {
        if case let .failure(violation) = self { return violation }
        return nil
    }
}

/// T-001 … T-008 of the INT-014 contract. The suite is the single exempt file of §2.3: its token tables
/// and fixtures are string literals, and its own no-call rule is asserted by T-008.
final class PasteboardInvariantTests: OfflineTestCase {
    // MARK: - Fixtures

    private func discoveredFiles(_ scope: Scope) throws -> [AuditedFile] {
        let outcome = PasteboardAudit.enumerate(treeRoot: TestPaths.worktreeRoot, scope: scope)
        return try XCTUnwrap(outcome.value,
                             "fail-closed discovery failed for \(scope.relativePath): "
                                 + (outcome.discoveryViolation?.message ?? "no violation"))
    }

    private func makeScopeFixture(_ scope: Scope, fileCount: Int) throws -> URL {
        let treeRoot = try TestPaths.makeDirectory()
        let scopeRoot = treeRoot.appendingPathComponent(scope.relativePath, isDirectory: true)
        try FileManager.default.createDirectory(at: scopeRoot, withIntermediateDirectories: true)
        for index in 0..<fileCount {
            let file = scopeRoot.appendingPathComponent("Fixture\(index).swift")
            try "let fixture\(index) = \(index)\n".write(to: file, atomically: true, encoding: .utf8)
        }
        return treeRoot
    }

    private func copySeamFixture(extraLines: [String] = []) -> AuditedFile {
        let lines = [
            "let copyTextToPasteboard: (String) -> Bool",
            "dependencies.copyTextToPasteboard(entry.text)",
            "copyTextToPasteboard: { text in",
            "    let pasteboard = NSPasteboard.general",
            "    pasteboard.clearContents()",
            "    return pasteboard.setString(text, forType: .string)",
        ] + extraLines + ["}"]
        return AuditedFile(path: PasteboardAudit.allowedSites[1].path, text: lines.joined(separator: "\n") + "\n")
    }

    private func productViolations(in files: [AuditedFile]) -> [AuditViolation] {
        PasteboardAudit.violations(in: files, scope: .product,
                                   allowedSites: PasteboardAudit.allowedSites, exempt: [])
    }

    /// §4.5 failure reporting: every failure names path, line, token and kind, and carries the total violation count.
    private func assertNoViolations(_ violations: [AuditViolation], _ context: String,
                                    file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(violations, [], "\(context): total=\(violations.count) "
                           + violations.map(\.message).joined(separator: " | "), file: file, line: line)
    }

    // MARK: - T-001 allowed sites

    func testAllowedSitesAreExactlyTheTwoEnumeratedSites() throws {
        let product = try discoveredFiles(.product)
        let productPaths = Set(product.map(\.path))
        XCTAssertEqual(PasteboardAudit.familyA.count, 24, "family A is the complete 24-token set")
        XCTAssertEqual(Set(PasteboardAudit.familyA).count, 24, "family-A tokens are unique")
        XCTAssertEqual(PasteboardAudit.allowedSites.map(\.siteID), ["AS-1", "AS-2"],
                       "exactly the two enumerated allowed sites")
        for site in PasteboardAudit.allowedSites {
            XCTAssertTrue(productPaths.contains(site.path), "\(site.siteID) allowed file is discovered: \(site.path)")
            XCTAssertEqual(site.tokenCounts.count, PasteboardAudit.familyA.count,
                           "\(site.siteID) declares the complete family-A map with explicit zeros")
            for token in PasteboardAudit.familyA {
                XCTAssertNotNil(site.tokenCounts[token], "\(site.siteID) declares a count for \(token)")
            }
            let file = try XCTUnwrap(product.first { $0.path == site.path }, "\(site.siteID) file is loaded")
            let normalized = PasteboardAudit.normalize(file.text)
            XCTAssertEqual(PasteboardAudit.tokenCounts(in: normalized, tokens: PasteboardAudit.familyA),
                           site.tokenCounts, "\(site.siteID) observed family-A accounting equals the allowed map")
            for required in site.requiredOccurrences {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: required.needle, in: normalized), required.count,
                               "\(site.siteID) required occurrence \(required.needle)")
            }
            for token in site.forbiddenTokens {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: token, in: normalized), 0,
                               "\(site.siteID) forbids \(token)")
            }
            let span = try XCTUnwrap(PasteboardAudit.containmentSpan(for: site, in: normalized),
                                     "\(site.siteID) containment anchor is unique and brace matched")
            for occurrence in PasteboardAudit.familyAOccurrences(in: normalized) {
                XCTAssertTrue(PasteboardAudit.isContained(occurrence.line, in: span, site: site),
                              "\(site.siteID) \(occurrence.token) at line \(occurrence.line) is outside \(span)")
            }
        }

        let servicesRead = try XCTUnwrap(product.first { $0.path == PasteboardAudit.allowedSites[0].path })
        let servicesNormalized = PasteboardAudit.normalize(servicesRead.text)
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "@objc func speakSelection(", in: servicesNormalized), 1,
                       "exactly one Services selection declaration")
        let declarationLine = try XCTUnwrap(PasteboardAudit.occurrenceLines(of: "@objc func speakSelection(",
                                                                            in: servicesNormalized).first)
        XCTAssertEqual(PasteboardAudit.occurrenceLines(of: "NSPasteboard", in: servicesNormalized), [declarationLine],
                       "the Services framework type appears once, on the declaration parameter line")

        let copySeam = try XCTUnwrap(product.first { $0.path == PasteboardAudit.allowedSites[1].path })
        let seamNormalized = PasteboardAudit.normalize(copySeam.text)
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "copyTextToPasteboard", in: seamNormalized), 3,
                       "declaration, call and closure label")
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "let copyTextToPasteboard: (String) -> Bool",
                                                       in: seamNormalized), 1, "declaration form")
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "dependencies.copyTextToPasteboard(",
                                                       in: seamNormalized), 1, "call form")
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "copyTextToPasteboard: { text in",
                                                       in: seamNormalized), 1, "closure label form")

        assertNoViolations(PasteboardAudit.missingAllowedSites(in: product, allowedSites: PasteboardAudit.allowedSites),
                           "both allowed-site files are present in the product scope")
        assertNoViolations(productViolations(in: product),
                           "the matcher agrees the product is exactly the two allowed sites")
    }

    // MARK: - T-002 product family A

    func testNoUnallowedPasteboardAPISiteExistsInProductSources() throws {
        let product = try discoveredFiles(.product)
        let allowedPaths = Set(PasteboardAudit.allowedSites.map(\.path))
        var inspected = 0
        for file in product where !allowedPaths.contains(file.path) {
            inspected += 1
            let normalized = PasteboardAudit.normalize(file.text)
            let counts = PasteboardAudit.tokenCounts(in: normalized, tokens: PasteboardAudit.familyA)
            for token in PasteboardAudit.familyA {
                XCTAssertEqual(counts[token], 0, "\(file.path) carries family-A token \(token)")
            }
        }
        XCTAssertGreaterThan(inspected, 0, "the product has files outside the allowed sites")
        XCTAssertEqual(inspected, product.count - allowedPaths.count, "every other product file is inspected")

        let planted = AuditedFile(path: "Sources/superwhisper/PlantedSite.swift",
                                  text: "let allowed = true\nlet planted = \"let pb = NSPasteboard.general\"\n")
        let violations = productViolations(in: [planted])
        XCTAssertEqual(violations.count, 1, "a planted site is exactly one violation")
        let violation = try XCTUnwrap(violations.first)
        XCTAssertEqual(violation.path, planted.path)
        XCTAssertEqual(violation.line, 2)
        XCTAssertEqual(violation.token, "NSPasteboard")
        XCTAssertEqual(violation.kind, .forbiddenToken)
        XCTAssertTrue(violation.message.contains("PlantedSite.swift:2 token=NSPasteboard kind=forbiddenToken"),
                      "the violation message carries path, line and token: \(violation.message)")
    }

    // MARK: - T-003 families B and C

    func testNoClipboardMediatedPasteOrDynamicDispatchVectorExists() throws {
        let product = try discoveredFiles(.product)
        let testTarget = try discoveredFiles(.testTarget)
        XCTAssertEqual(PasteboardAudit.exemptFamilyScans, ["A", "B"],
                       "only families A and B are exemption aware; family C is product only")
        for file in product {
            let normalized = PasteboardAudit.normalize(file.text)
            for token in PasteboardAudit.familyB {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: token, in: normalized), 0,
                               "\(file.path) carries family-B vector \(token)")
            }
            for token in PasteboardAudit.dispatchTokens {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: token, in: normalized), 0,
                               "\(file.path) dispatches text editing through \(token)")
            }
            for selector in PasteboardAudit.editingSelectors {
                let needle = PasteboardAudit.selectorFactoryPrefix + selector
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: needle, in: normalized), 0,
                               "\(file.path) resolves an editing selector through \(needle)")
            }
        }
        for file in product where file.path != PasteboardAudit.editMenuPath {
            let normalized = PasteboardAudit.normalize(file.text)
            XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "NSText.", in: normalized), 0,
                           "\(file.path) may not name a platform text type outside the menu")
            XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "NSSelectorFromString(", in: normalized), 0,
                           "\(file.path) may not resolve selectors outside the menu")
        }
        for file in testTarget where file.path != PasteboardAudit.exemptFilePath {
            let normalized = PasteboardAudit.normalize(file.text)
            for token in PasteboardAudit.familyB {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: token, in: normalized), 0,
                               "\(file.path) carries family-B vector \(token)")
            }
        }
        let targetViolations = PasteboardAudit.violations(in: testTarget, scope: .testTarget,
                                                          allowedSites: [], exempt: PasteboardAudit.exemptFilePaths)
        assertNoViolations(targetViolations.filter { PasteboardAudit.familyB.contains($0.token) },
                           "the matcher sees no family-B vector in the test target")
        let dispatchViolations = productViolations(in: product).filter {
            PasteboardAudit.familyB.contains($0.token) || PasteboardAudit.dispatchTokens.contains($0.token)
        }
        assertNoViolations(dispatchViolations, "the matcher sees no paste or dispatch vector in the product")
    }

    // MARK: - T-004 edit menu allowances

    func testEditMenuSelectorsExistOnlyInThePreservedMenuConstruction() throws {
        let product = try discoveredFiles(.product)
        let menu = try XCTUnwrap(product.first { $0.path == PasteboardAudit.editMenuPath },
                                 "the preserved menu construction is discovered")
        let normalized = PasteboardAudit.normalize(menu.text)
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "NSText.", in: normalized),
                       PasteboardAudit.editMenuTextSelectorCount, "exactly four platform text selectors")
        XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "NSSelectorFromString(", in: normalized),
                       PasteboardAudit.editMenuSelectorFactoryCount, "exactly two string-resolved selectors")
        for selector in PasteboardAudit.editMenuSelectors {
            let needle = "NSSelectorFromString(\"\(selector)\")"
            XCTAssertEqual(PasteboardAudit.occurrenceCount(of: needle, in: normalized), 1,
                           "the preserved menu resolves exactly \(selector)")
        }
        for selector in PasteboardAudit.editMenuTextSelectors {
            let needle = "#selector(NSText.\(selector)(_:))"
            XCTAssertEqual(PasteboardAudit.occurrenceCount(of: needle, in: normalized), 1,
                           "the preserved menu binds exactly \(selector)")
        }
        for file in product where file.path != PasteboardAudit.editMenuPath {
            let other = PasteboardAudit.normalize(file.text)
            XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "NSText.", in: other), 0,
                           "\(file.path) may not name a platform text type outside the menu")
            XCTAssertEqual(PasteboardAudit.occurrenceCount(of: "NSSelectorFromString(", in: other), 0,
                           "\(file.path) may not resolve selectors outside the menu")
        }
        for file in product {
            let other = PasteboardAudit.normalize(file.text)
            for token in PasteboardAudit.dispatchTokens {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: token, in: other), 0,
                               "\(file.path) may not dispatch text editing through \(token)")
            }
        }
    }

    // MARK: - T-005 fail-closed discovery

    func testDiscoveryIsFailClosedAndMeetsTheSourceFloor() throws {
        XCTAssertEqual(PasteboardAudit.minimumProductSourceFiles, 22, "the product source floor is 22 (§4.5(1))")
        XCTAssertEqual(PasteboardAudit.minimumTestSourceFiles, 27, "the test-target source floor is 27 (§4.5(1))")
        XCTAssertEqual(Scope.product.minimumFileCount, 22, "the product scope uses the pinned floor")
        XCTAssertEqual(Scope.testTarget.minimumFileCount, 27, "the test-target scope uses the pinned floor")
        for scope in Scope.allCases {
            let outcome = PasteboardAudit.enumerate(treeRoot: TestPaths.worktreeRoot, scope: scope)
            let files = try XCTUnwrap(outcome.value,
                                      "real \(scope.relativePath) discovery failed: "
                                          + (outcome.discoveryViolation?.message ?? "no violation"))
            XCTAssertGreaterThanOrEqual(files.count, scope.minimumFileCount,
                                        "\(scope.relativePath) meets its source floor")
            XCTAssertEqual(files.map(\.path), files.map(\.path).sorted(),
                           "\(scope.relativePath) discovery is deterministic by path")
            for file in files {
                XCTAssertTrue(file.path.hasPrefix(scope.relativePath + "/"),
                              "\(file.path) is scope relative to \(scope.relativePath)")
            }
        }

        let emptyTree = try TestPaths.makeDirectory()
        for scope in Scope.allCases {
            let outcome = PasteboardAudit.enumerate(treeRoot: emptyTree, scope: scope)
            XCTAssertEqual(outcome.discoveryViolation?.kind, AuditViolationKind.discoveryFailure,
                           "a missing \(scope.relativePath) scope fails closed")
        }
        let absentRoot = emptyTree.appendingPathComponent("NoSuchCheckout", isDirectory: true)
        XCTAssertEqual(PasteboardAudit.enumerate(treeRoot: absentRoot, scope: .product).discoveryViolation?.kind,
                       AuditViolationKind.discoveryFailure, "a missing checkout root fails closed")

        for scope in Scope.allCases {
            let belowFloor = try makeScopeFixture(scope, fileCount: scope.minimumFileCount - 1)
            let belowOutcome = PasteboardAudit.enumerate(treeRoot: belowFloor, scope: scope)
            XCTAssertEqual(belowOutcome.discoveryViolation?.kind, AuditViolationKind.discoveryFailure,
                           "\(scope.relativePath) one file below its floor fails closed")
            let atFloor = try makeScopeFixture(scope, fileCount: scope.minimumFileCount)
            let atFloorOutcome = PasteboardAudit.enumerate(treeRoot: atFloor, scope: scope)
            XCTAssertEqual(atFloorOutcome.value?.count, scope.minimumFileCount,
                           "\(scope.relativePath) at its floor enumerates")
        }

        let unreadable = try makeScopeFixture(.product, fileCount: PasteboardAudit.minimumProductSourceFiles)
        let invalidBytes = unreadable.appendingPathComponent(Scope.product.relativePath)
            .appendingPathComponent("InvalidBytes.swift")
        try Data([0xFF, 0xFE, 0xFD]).write(to: invalidBytes)
        let unreadableOutcome = PasteboardAudit.enumerate(treeRoot: unreadable, scope: .product)
        XCTAssertEqual(unreadableOutcome.discoveryViolation?.kind, AuditViolationKind.discoveryFailure,
                       "a file that is not valid UTF-8 fails closed")
        XCTAssertTrue(unreadableOutcome.discoveryViolation?.message.contains("InvalidBytes.swift") ?? false,
                      "the discovery failure names the unreadable file")

        XCTAssertEqual(PasteboardAudit.exemptFilePath, "Tests/EchoTests/PasteboardInvariantTests.swift",
                       "the exemption resolves from this file's own source path")
        XCTAssertEqual(PasteboardAudit.exemptFilePaths, Set([PasteboardAudit.exemptFilePath]),
                       "the exempt set is exactly this file")
        let testTarget = try discoveredFiles(.testTarget)
        XCTAssertEqual(testTarget.filter { $0.path == PasteboardAudit.exemptFilePath }.count, 1,
                       "the audit discovers the guard file inside the audited tree")
    }

    // MARK: - T-006 matcher fixtures

    func testMatcherReportsViolationsAndHonorsCompleteAccounting() throws {
        assertNoViolations(productViolations(in: [copySeamFixture()]), "clean input produces no violation")

        let missingSite = PasteboardAudit.missingAllowedSites(in: [copySeamFixture()],
                                                              allowedSites: PasteboardAudit.allowedSites)
        XCTAssertEqual(missingSite.count, 1, "an absent allowed site is reported, never silent")
        XCTAssertEqual(missingSite.first?.kind, .missingRequiredSite)
        XCTAssertEqual(missingSite.first?.path, PasteboardAudit.allowedSites[0].path)
        XCTAssertEqual(missingSite.first?.message,
                       "Sources/superwhisper/AppDelegate.swift:0 token=AS-1 kind=missingRequiredSite")

        let planted = AuditedFile(path: "Sources/superwhisper/PlantedSite.swift",
                                  text: "let planted = \"let pb = NSPasteboard.general\"\n")
        let plantedViolations = productViolations(in: [planted])
        XCTAssertEqual(plantedViolations.count, 1)
        XCTAssertEqual(plantedViolations.first?.kind, .forbiddenToken)
        XCTAssertEqual(plantedViolations.first?.line, 1)
        XCTAssertEqual(plantedViolations.first?.token, "NSPasteboard")

        let doubled = copySeamFixture(extraLines: [
            "    return pasteboard.setString(text, forType: .string)",
        ])
        let doubledViolations = productViolations(in: [doubled])
        XCTAssertEqual(doubledViolations.count, 1, "a second write in the Copy seam is exactly one count mismatch")
        XCTAssertEqual(doubledViolations.first?.kind, .countMismatch(expected: 1, observed: 2))
        XCTAssertEqual(doubledViolations.first?.token, "setString(")

        let extraWrite = copySeamFixture(extraLines: [
            "    let data = Data()",
            "    pasteboard.setData(data, forType: .string)",
        ])
        XCTAssertEqual(productViolations(in: [extraWrite]).first?.kind, .countMismatch(expected: 0, observed: 1),
                       "a different write method inside the Copy seam fails the declared zeros")
        XCTAssertEqual(productViolations(in: [extraWrite]).first?.token, "setData(")

        let formatterSplitWrite = copySeamFixture(extraLines: [
            "    pasteboard.setData(",
            "        data,",
            "        forType: .string",
            "    )",
        ])
        let splitViolations = productViolations(in: [formatterSplitWrite])
        XCTAssertEqual(splitViolations.count, 1, "a formatter-split write cannot evade the projection")
        XCTAssertEqual(splitViolations.first?.kind, .countMismatch(expected: 0, observed: 1))
        XCTAssertEqual(splitViolations.first?.token, "setData(")
        XCTAssertEqual(splitViolations.first?.line, 7, "the violation reports the original source line")

        let formatterSplitRead = AuditedFile(path: PasteboardAudit.allowedSites[0].path, text: [
            "@objc func speakSelection(_ pasteboard: NSPasteboard, userData: String?,",
            "                          error: AutoreleasingUnsafeMutablePointer<NSString>?) {",
            "    let text = pasteboard.string(forType: .string) ?? \"\"",
            "    let other = pasteboard.string(",
            "        forType: .string",
            "    ) ?? \"\"",
            "}",
        ].joined(separator: "\n") + "\n")
        let splitReadViolations = productViolations(in: [formatterSplitRead])
        XCTAssertEqual(splitReadViolations.count, 1, "a formatter-split read cannot evade the projection")
        XCTAssertEqual(splitReadViolations.first?.kind, .countMismatch(expected: 1, observed: 2))
        XCTAssertEqual(splitReadViolations.first?.token, "string(forType:")

        let noOpWithComment = AuditedFile(path: PasteboardAudit.allowedSites[1].path, text: [
            "let copyTextToPasteboard: (String) -> Bool",
            "dependencies.copyTextToPasteboard(entry.text)",
            "copyTextToPasteboard: { _ in false }",
            "// pasteboard.setString(text, forType: .string)",
            "// pasteboard.clearContents()",
        ].joined(separator: "\n") + "\n")
        let noOpViolations = productViolations(in: [noOpWithComment])
        XCTAssertTrue(noOpViolations.contains { violation in
            if case .missingRequiredContext = violation.kind { return true }
            return false
        }, "a no-op closure whose tokens survive only in a comment fails the required context")
        XCTAssertTrue(noOpViolations.contains { violation in
            violation.token == PasteboardAudit.whitespaceFree("copyTextToPasteboard: { text in")
                && violation.kind == .countMismatch(expected: 1, observed: 0)
        }, "the exact closure label is missing")
        XCTAssertTrue(noOpViolations.contains { violation in
            violation.token == "NSPasteboard" && violation.kind == .countMismatch(expected: 1, observed: 0)
        }, "a removed framework type is an accounting mismatch")

        let lostDeclaration = AuditedFile(path: PasteboardAudit.allowedSites[0].path, text: [
            "let pasteboard: NSPasteboard",
            "let text = pasteboard.string(forType: .string) ?? \"\"",
        ].joined(separator: "\n") + "\n")
        let lostViolations = productViolations(in: [lostDeclaration])
        XCTAssertTrue(lostViolations.contains { violation in
            violation.token == PasteboardAudit.whitespaceFree("@objc func speakSelection(")
                && violation.kind == .countMismatch(expected: 1, observed: 0)
        }, "a removed Services declaration is a count mismatch")
        XCTAssertTrue(lostViolations.contains { violation in
            if case .missingRequiredContext = violation.kind { return true }
            return false
        }, "a removed declaration makes containment unverifiable")
    }

    // MARK: - T-007 prose and real vectors

    func testProseReferencesAndRealVectorsAreClassifiedCorrectly() throws {
        let prose = AuditedFile(path: "Sources/superwhisper/ProseNotes.swift",
                                text: "// Dictation never reads or writes the pasteboard and keeps no snapshot.\n"
                                    + "func noOp() {}\n")
        assertNoViolations(productViolations(in: [prose]),
                           "the English word pasteboard in a comment is not an API site")
        let vector = AuditedFile(path: "Sources/superwhisper/DynamicDispatch.swift",
                                 text: "let selectorName = maskCommand\n")
        let vectorViolations = productViolations(in: [vector])
        XCTAssertEqual(vectorViolations.count, 1, "a family-B vector is exactly one violation")
        XCTAssertEqual(vectorViolations.first?.token, "maskCommand")
        XCTAssertEqual(vectorViolations.first?.line, 1)
        XCTAssertEqual(vectorViolations.first?.kind, .forbiddenToken)
        let stray = AuditedFile(path: "Tests/EchoTests/StrayTokenTests.swift",
                                text: "let fixture = \"NSPasteboard.general\"\n")
        let strayViolations = PasteboardAudit.violations(in: [stray], scope: .testTarget,
                                                         allowedSites: [], exempt: PasteboardAudit.exemptFilePaths)
        XCTAssertEqual(strayViolations.count, 1, "a family-A name in another test file is exactly one violation")
        XCTAssertEqual(strayViolations.first?.token, "NSPasteboard")
        XCTAssertEqual(strayViolations.first?.path, stray.path)
    }

    // MARK: - T-008 test target purity and no-call rule

    func testTestTargetIsPureExceptThisGuardSuite() throws {
        let testTarget = try discoveredFiles(.testTarget)
        XCTAssertGreaterThanOrEqual(testTarget.count, PasteboardAudit.minimumTestSourceFiles,
                                    "at least the source floor of test files is scanned")
        let exempt = PasteboardAudit.exemptFilePath
        XCTAssertEqual(exempt, "Tests/EchoTests/PasteboardInvariantTests.swift",
                       "the exempt file is identified from its own source path")
        XCTAssertEqual(testTarget.filter { $0.path == exempt }.count, 1,
                       "the exempt guard suite is discovered exactly once")
        for file in testTarget where file.path != exempt {
            let normalized = PasteboardAudit.normalize(file.text)
            let counts = PasteboardAudit.tokenCounts(in: normalized, tokens: PasteboardAudit.familyA)
            for token in PasteboardAudit.familyA {
                XCTAssertEqual(counts[token], 0, "\(file.path) names family-A token \(token)")
            }
            for token in PasteboardAudit.familyB {
                XCTAssertEqual(PasteboardAudit.occurrenceCount(of: token, in: normalized), 0,
                               "\(file.path) names family-B token \(token)")
            }
        }
        let unexempted = PasteboardAudit.violations(in: testTarget, scope: .testTarget,
                                                    allowedSites: [], exempt: [])
        XCTAssertGreaterThan(unexempted.count, 0, "the guard file itself must name tokens to be able to match them")
        XCTAssertEqual(Set(unexempted.map(\.path)), Set([exempt]),
                       "no test file other than the guard suite needs the exemption")
        assertNoViolations(PasteboardAudit.violations(in: testTarget, scope: .testTarget,
                                                      allowedSites: [], exempt: PasteboardAudit.exemptFilePaths),
                           "the matcher sees no family-A or family-B token outside the exempt set")

        let ownSource = try String(contentsOf: URL(fileURLWithPath: #filePath), encoding: .utf8)
        XCTAssertEqual(PasteboardAudit.repoRelativePath(of: #filePath, under: TestPaths.worktreeRoot), exempt,
                       "the guard audits the checkout it was compiled from")
        let code = PasteboardAudit.codeWithoutStringLiterals(ownSource)
        XCTAssertEqual(PasteboardAudit.importedModules(in: code), ["Foundation", "XCTest"],
                       "the guard imports only Foundation and XCTest")
        XCTAssertFalse(code.contains(PasteboardAudit.appKitModuleName),
                       "no UI framework may be named as code in this file")
        let normalizedCode = PasteboardAudit.normalize(code)
        for token in PasteboardAudit.familyA + PasteboardAudit.familyB + PasteboardAudit.familyC {
            let lines = PasteboardAudit.occurrenceLines(of: token, in: normalizedCode)
            XCTAssertEqual(lines, [], "the guard uses \(token) as code at lines \(lines)")
        }
    }
}

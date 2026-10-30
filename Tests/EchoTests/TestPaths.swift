import Foundation
import XCTest

@testable import Echo

/// Only fixture paths and the explicit log destination are shared; no live adapters are substituted.
enum TestPaths {
    enum RootFailure: Error, Equatable { case invalidRoot }

    static let worktreeRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let root: URL = try! resolveRoot(configuredPath: ProcessInfo.processInfo.environment["ECHO_TEST_ROOT"]).get()
    static let logURL: URL = root.appendingPathComponent("echo-tests-\(UUID().uuidString).log")

    static func resolveRoot(configuredPath: String?, executionRoot: URL = worktreeRoot,
                            runID: UUID = UUID()) -> Result<URL, RootFailure> {
        guard executionRoot.isFileURL else { return .failure(.invalidRoot) }
        let execution = executionRoot.standardizedFileURL.resolvingSymlinksInPath()
        let logs = execution.appendingPathComponent("logs", isDirectory: true).resolvingSymlinksInPath()
        guard logs.pathComponents.starts(with: execution.pathComponents),
              logs.pathComponents.count > execution.pathComponents.count else { return .failure(.invalidRoot) }
        let candidate: URL
        if let configuredPath {
            guard configuredPath.hasPrefix("/") else { return .failure(.invalidRoot) }
            candidate = URL(fileURLWithPath: configuredPath, isDirectory: true)
        } else {
            candidate = logs.appendingPathComponent("echo-test-runs/\(runID.uuidString)", isDirectory: true)
        }
        let standardized = candidate.standardizedFileURL
        guard standardized.pathComponents.starts(with: logs.pathComponents),
              standardized.pathComponents.count > logs.pathComponents.count else { return .failure(.invalidRoot) }
        var resolved = logs
        // Foundation may leave an existing symlink unresolved when the final leaf does not exist.
        for component in standardized.pathComponents.dropFirst(logs.pathComponents.count) {
            resolved = resolved.appendingPathComponent(component, isDirectory: true).resolvingSymlinksInPath()
            guard resolved.pathComponents.starts(with: logs.pathComponents) else { return .failure(.invalidRoot) }
        }
        guard resolved.pathComponents.count > logs.pathComponents.count else { return .failure(.invalidRoot) }
        return .success(resolved)
    }

    static func makeDirectory() throws -> URL {
        let directory = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func configureLogging() {
        try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        EchoLogger.setDestination(logURL)
    }
}

class OfflineTestCase: XCTestCase {
    override func setUp() {
        super.setUp()
        TestPaths.configureLogging()
    }
}

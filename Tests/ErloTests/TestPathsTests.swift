import Foundation
import XCTest

@testable import Erlo

final class TestPathsTests: OfflineTestCase {
    func testDefaultRootsAreUniqueExecutionTreeLogDescendants() throws {
        let first = try TestPaths.resolveRoot(configuredPath: nil).get()
        let second = try TestPaths.resolveRoot(configuredPath: nil).get()
        let parent = TestPaths.worktreeRoot.appendingPathComponent("logs/erlo-test-runs", isDirectory: true)
            .standardizedFileURL.resolvingSymlinksInPath()
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(first.deletingLastPathComponent(), parent)
        XCTAssertEqual(second.deletingLastPathComponent(), parent)
        let id = UUID()
        XCTAssertEqual(try TestPaths.resolveRoot(configuredPath: nil, runID: id).get().lastPathComponent, id.uuidString)
    }

    func testExplicitRootOwnsActualFixtureAndUniqueLogDestination() throws {
        let configured = TestPaths.root.appendingPathComponent("explicit selection + spaces", isDirectory: true)
        XCTAssertEqual(try TestPaths.resolveRoot(configuredPath: configured.path).get(), configured)
        if let selected = ProcessInfo.processInfo.environment["ERLO_TEST_ROOT"] {
            XCTAssertEqual(TestPaths.root, try TestPaths.resolveRoot(configuredPath: selected).get())
        }
        let directory = try TestPaths.makeDirectory()
        precondition(directory.deletingLastPathComponent() == TestPaths.root)
        defer { try? FileManager.default.removeItem(at: directory) }
        XCTAssertEqual(directory.deletingLastPathComponent(), TestPaths.root)
        XCTAssertEqual(TestPaths.logURL.deletingLastPathComponent(), TestPaths.root)
        XCTAssertTrue(TestPaths.logURL.lastPathComponent.hasPrefix("erlo-tests-"))
        ErloLogger.log("fixture_root_selection_probe")
        let log = try String(contentsOf: TestPaths.logURL, encoding: .utf8)
        XCTAssertTrue(log.contains("fixture_root_selection_probe"))
    }

    func testRootSelectionRejectsRelativeOutsideTraversalAndPrefixEscapes() {
        let worktree = TestPaths.worktreeRoot.path
        for path in ["", "relative/fixtures", "file:///synthetic/fixtures", worktree,
                     worktree + "/logs", worktree + "/Sources/fixtures",
                     worktree + "/logs/../Sources/fixtures", worktree + "/logs-sibling/fixtures",
                     "/synthetic-foreign-fixtures/run"] {
            XCTAssertEqual(TestPaths.resolveRoot(configuredPath: path), .failure(.invalidRoot), path)
        }
        XCTAssertEqual(TestPaths.resolveRoot(configuredPath: nil, executionRoot: URL(string: "https://synthetic.invalid")!), .failure(.invalidRoot))
    }

    func testRootSelectionRejectsSymlinkEscapeWithoutWritingOutsideSelectedRoot() throws {
        let directory = try TestPaths.makeDirectory()
        precondition(directory.deletingLastPathComponent() == TestPaths.root)
        defer { try? FileManager.default.removeItem(at: directory) }
        let link = directory.appendingPathComponent("escape", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: TestPaths.worktreeRoot.appendingPathComponent("Sources", isDirectory: true))
        XCTAssertEqual(TestPaths.resolveRoot(configuredPath: link.appendingPathComponent("fixtures").path), .failure(.invalidRoot))
    }
}

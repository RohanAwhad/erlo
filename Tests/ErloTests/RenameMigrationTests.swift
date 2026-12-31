import Foundation
import XCTest

@testable import Erlo

final class RenameMigrationTests: OfflineTestCase {
    private let configuration = Data(#"{"transcription_provider":"openai","openai_api_key":"sk-fixture"}"#.utf8)
    private let history = Data(#"{"version":1,"entries":[{"id":"00000000-0000-0000-0000-000000000001","recorded_at":"2026-01-01T00:00:00Z","text":"fixture"}]}"#.utf8)
    private let receipt = Data(#"{"provider":"openai","model":"fixture","testedAt":"2026-01-01T00:00:00Z","settingsFingerprint":"fixture"}"#.utf8)
    private let log = Data("2026-01-01 fixture diagnostics line\n".utf8)

    private func makePaths() throws -> (paths: MigrationPaths, root: URL) {
        let root = try TestPaths.makeDirectory()
        let paths = MigrationPaths(
            legacySupportDirectory: root.appendingPathComponent("legacy/Library/Application Support/Echo", isDirectory: true),
            supportDirectory: root.appendingPathComponent("new/Library/Application Support/Erlo", isDirectory: true),
            legacyLogFile: root.appendingPathComponent("legacy/logs/echo_diagnostics.log"),
            logFile: root.appendingPathComponent("new/logs/erlo_diagnostics.log"))
        return (paths, root)
    }

    private func write(_ url: URL, _ data: Data, mode: Int = 0o644) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
    }

    private func read(_ url: URL) throws -> Data { try Data(contentsOf: url) }

    private func mode(_ url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.posixPermissions] as? NSNumber)?.intValue ?? -1
    }

    private func inode(_ url: URL) throws -> UInt64 {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
    }

    private func entries(in directory: URL) -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: directory.path))?.sorted() ?? []
    }

    private func stagingTempEntries(in directory: URL) -> [String] {
        entries(in: directory).filter { $0.contains("erlo-migration") && $0 != ".erlo-migration.lock" }
    }

    private func seedAllLegacy(_ paths: MigrationPaths) throws {
        try write(paths.legacyURL(for: .config), configuration, mode: 0o600)
        try write(paths.legacyURL(for: .history), history, mode: 0o640)
        try write(paths.legacyURL(for: .receipt), receipt)
        try write(paths.legacyLogFile, log)
    }

    // T-001
    func testDefaultPathsUseErloNames() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let config = AppConfig.configFileURL.path
        XCTAssertEqual(config, "\(home)/Library/Application Support/Erlo/config.json")
        XCTAssertEqual(TranscriptionHistoryStore.defaultFileURL.path,
                       "\(home)/Library/Application Support/Erlo/transcription-history.json")
        XCTAssertEqual(ErloLogger.defaultLogFileURL.path, "\(home)/logs/erlo_diagnostics.log")
        XCTAssertEqual(ConnectionReceiptStore.url(alongside: AppConfig.configFileURL).path,
                       "\(home)/Library/Application Support/Erlo/connection-receipt.json")
        XCTAssertEqual(AppConfig.configLockFileURL(for: AppConfig.configFileURL).path,
                       "\(home)/Library/Application Support/Erlo/.config.json.lock")
        for path in [config, TranscriptionHistoryStore.defaultFileURL.path,
                     ErloLogger.defaultLogFileURL.path, ConnectionReceiptStore.url(alongside: AppConfig.configFileURL).path] {
            XCTAssertFalse(path.contains("Application Support/Echo/"), path)
            XCTAssertFalse(path.contains("echo_diagnostics"), path)
        }
    }

    // T-002
    func testCopiesConfigHistoryReceiptAndLogWhenDestinationMissing() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        let legacyLock = paths.legacySupportDirectory.appendingPathComponent(".config.json.lock")
        try write(legacyLock, Data("lock".utf8))
        let legacyInodes = try [.config, .history, .receipt].map { try inode(paths.legacyURL(for: $0)) }

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(report.outcome(for: .config), .copied(file: "config.json", byteCount: configuration.count))
        XCTAssertEqual(report.outcome(for: .history), .copied(file: "transcription-history.json", byteCount: history.count))
        XCTAssertEqual(report.outcome(for: .receipt), .copied(file: "connection-receipt.json", byteCount: receipt.count))
        XCTAssertEqual(report.logOutcome, .copied(file: "erlo_diagnostics.log", byteCount: log.count))
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.destinationURL(for: .history)), history)
        XCTAssertEqual(try read(paths.destinationURL(for: .receipt)), receipt)
        XCTAssertEqual(try read(paths.logFile), log)
        XCTAssertEqual(try mode(paths.destinationURL(for: .config)), 0o600)
        XCTAssertEqual(try mode(paths.destinationURL(for: .history)), 0o640)
        XCTAssertEqual(try mode(paths.destinationURL(for: .receipt)), 0o644)
        XCTAssertEqual(try mode(paths.supportDirectory), 0o700)
        XCTAssertEqual(try [.config, .history, .receipt].map { try inode(paths.legacyURL(for: $0)) }, legacyInodes,
                       "legacy sources keep their inode and content")
        XCTAssertEqual(try read(paths.legacyURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.legacyURL(for: .history)), history)
        XCTAssertEqual(try read(paths.legacyURL(for: .receipt)), receipt)
        XCTAssertEqual(try read(paths.legacyLogFile), log)
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.supportDirectory.appendingPathComponent(".config.json.lock").path),
                       "the config lock is not migrated")
        XCTAssertTrue(stagingTempEntries(in: paths.supportDirectory).isEmpty,
                      "no staging temp file remains")
    }

    // T-003
    func testExistingDestinationWinsWithoutMergeOrOverwrite() throws {
        let (paths, _) = try makePaths()
        try write(paths.legacyURL(for: .config), configuration, mode: 0o600)
        try write(paths.legacyURL(for: .history), history)
        let existing = Data(#"{"new_path":"authoritative"}"#.utf8)
        try write(paths.destinationURL(for: .config), existing, mode: 0o640)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(report.outcome(for: .config), .destinationExists(file: "config.json"))
        XCTAssertEqual(report.outcome(for: .history), .copied(file: "transcription-history.json", byteCount: history.count))
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), existing)
        XCTAssertEqual(try mode(paths.destinationURL(for: .config)), 0o640)
        XCTAssertEqual(try read(paths.legacyURL(for: .config)), configuration)
    }

    func testSecondRunIsNoOp() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        let first = LegacyDataMigration.runIfNeeded(paths: paths)
        XCTAssertFalse(first.hasBlockingFailure)
        let supportEntries = entries(in: paths.supportDirectory)
        let logsEntries = entries(in: paths.logFile.deletingLastPathComponent())
        let destinationBytes = try read(paths.destinationURL(for: .config))

        let second = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(second.hasBlockingFailure)
        XCTAssertEqual(second.outcome(for: .config), .destinationExists(file: "config.json"))
        XCTAssertEqual(second.outcome(for: .history), .destinationExists(file: "transcription-history.json"))
        XCTAssertEqual(second.outcome(for: .receipt), .destinationExists(file: "connection-receipt.json"))
        XCTAssertEqual(second.logOutcome, .destinationExists(file: "erlo_diagnostics.log"))
        XCTAssertEqual(entries(in: paths.supportDirectory), supportEntries)
        XCTAssertEqual(entries(in: paths.logFile.deletingLastPathComponent()), logsEntries)
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), destinationBytes)
        XCTAssertEqual(try read(paths.legacyURL(for: .config)), configuration)
    }

    func testExistingSupportDirectoryPermissionsAreTightened() throws {
        let (paths, _) = try makePaths()
        try write(paths.legacyURL(for: .config), configuration, mode: 0o600)
        try FileManager.default.createDirectory(at: paths.supportDirectory, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: paths.supportDirectory.path)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(try mode(paths.supportDirectory), 0o700)
    }

    func testPeerPublishedDestinationDuringStagingWinsWithoutRollback() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        let peerConfig = Data("peer published config".utf8)
        let hooks = LegacyDataMigration.Hooks(afterStaging: {
            try? peerConfig.write(to: paths.destinationURL(for: .config))
        })

        let report = LegacyDataMigration.runIfNeeded(paths: paths, hooks: hooks)

        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(report.outcome(for: .config), .destinationExists(file: "config.json"))
        XCTAssertEqual(report.outcome(for: .history),
                       .copied(file: "transcription-history.json", byteCount: history.count))
        XCTAssertEqual(report.outcome(for: .receipt),
                       .copied(file: "connection-receipt.json", byteCount: receipt.count))
        XCTAssertEqual(report.logOutcome, .copied(file: "erlo_diagnostics.log", byteCount: log.count))
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), peerConfig)
        XCTAssertTrue(stagingTempEntries(in: paths.supportDirectory).isEmpty)
    }

    func testConcurrentMigrationWaitsOnLockAndDoesNotRollBackPeerPublication() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        let staged = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let secondAtLock = DispatchSemaphore(value: 0)
        let firstDone = DispatchSemaphore(value: 0)
        let secondDone = DispatchSemaphore(value: 0)
        let box = MigrationReportBox()

        DispatchQueue.global(qos: .userInitiated).async {
            let report = LegacyDataMigration.runIfNeeded(paths: paths, hooks: .init(afterStaging: {
                staged.signal()
                _ = release.wait(timeout: .now() + 10)
            }))
            box.set(report, at: 0)
            firstDone.signal()
        }
        guard staged.wait(timeout: .now() + 10) == .success else {
            release.signal()
            return XCTFail("the first migration did not reach its staging seam")
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let report = LegacyDataMigration.runIfNeeded(paths: paths, hooks: .init(beforeLock: {
                secondAtLock.signal()
            }))
            box.set(report, at: 1)
            secondDone.signal()
        }
        guard secondAtLock.wait(timeout: .now() + 10) == .success else {
            release.signal()
            return XCTFail("the second migration did not reach its lock seam")
        }
        XCTAssertEqual(secondDone.wait(timeout: .now() + 0.25), .timedOut,
                       "a concurrent migration must wait for the held migration lock")
        release.signal()
        XCTAssertEqual(firstDone.wait(timeout: .now() + 10), .success)
        XCTAssertEqual(secondDone.wait(timeout: .now() + 10), .success)

        let first = try XCTUnwrap(box.report(at: 0))
        let second = try XCTUnwrap(box.report(at: 1))
        XCTAssertFalse(first.hasBlockingFailure)
        XCTAssertFalse(second.hasBlockingFailure)
        XCTAssertEqual(first.outcome(for: .config), .copied(file: "config.json", byteCount: configuration.count))
        XCTAssertEqual(first.outcome(for: .history),
                       .copied(file: "transcription-history.json", byteCount: history.count))
        XCTAssertEqual(first.outcome(for: .receipt),
                       .copied(file: "connection-receipt.json", byteCount: receipt.count))
        XCTAssertEqual(first.logOutcome, .copied(file: "erlo_diagnostics.log", byteCount: log.count))
        XCTAssertEqual(second.outcome(for: .config), .destinationExists(file: "config.json"))
        XCTAssertEqual(second.outcome(for: .history), .destinationExists(file: "transcription-history.json"))
        XCTAssertEqual(second.outcome(for: .receipt), .destinationExists(file: "connection-receipt.json"))
        XCTAssertEqual(second.logOutcome, .destinationExists(file: "erlo_diagnostics.log"))
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.destinationURL(for: .history)), history)
        XCTAssertEqual(try read(paths.destinationURL(for: .receipt)), receipt)
        XCTAssertEqual(try read(paths.logFile), log)
    }

    // T-004
    func testFreshInstallCreatesNothing() throws {
        let (paths, root) = try makePaths()

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(report.outcome(for: .config), .noLegacy(file: "config.json"))
        XCTAssertEqual(report.outcome(for: .history), .noLegacy(file: "transcription-history.json"))
        XCTAssertEqual(report.outcome(for: .receipt), .noLegacy(file: "connection-receipt.json"))
        XCTAssertEqual(report.logOutcome, .noLegacy(file: "erlo_diagnostics.log"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.legacySupportDirectory.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.supportDirectory.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.logFile.deletingLastPathComponent().path))
        XCTAssertEqual(entries(in: root), [], "a fresh install creates no files or directories")
    }

    // T-005
    func testRequiredCopyFailureRollsBackStagedTransaction() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        try write(paths.destinationURL(for: .receipt), Data("pre-existing receipt".utf8))
        try FileManager.default.createDirectory(at: paths.destinationURL(for: .history), withIntermediateDirectories: true)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertTrue(report.hasBlockingFailure)
        guard case let .failed(file, reason)? = report.outcome(for: .history) else {
            return XCTFail("history must report a failed required copy")
        }
        XCTAssertEqual(file, "transcription-history.json")
        XCTAssertTrue(reason.contains("directory"))
        if case let .failed(file, _)? = report.outcome(for: .config) {
            XCTAssertEqual(file, "config.json", "the staged config copy must be reported failed and rolled back")
        } else {
            return XCTFail("the staged config copy must be reported failed and rolled back")
        }
        XCTAssertEqual(report.outcome(for: .receipt), .destinationExists(file: "connection-receipt.json"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.destinationURL(for: .config).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.logFile.path),
                       "the log copy is not attempted after a required transaction failure")
        XCTAssertEqual(try read(paths.destinationURL(for: .receipt)), Data("pre-existing receipt".utf8))
        XCTAssertEqual(try read(paths.legacyURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.legacyURL(for: .history)), history)
        XCTAssertEqual(try read(paths.legacyURL(for: .receipt)), receipt)
        XCTAssertTrue(stagingTempEntries(in: paths.supportDirectory).isEmpty,
                      "all staged temp files are removed")
        XCTAssertNil(report.logOutcome)
    }

    func testRequiredCopyFailureAtReceiptRollsBackEarlierStagedCopies() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        try FileManager.default.createDirectory(at: paths.destinationURL(for: .receipt), withIntermediateDirectories: true)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertTrue(report.hasBlockingFailure)
        guard case let .failed(file, _)? = report.outcome(for: .receipt) else {
            return XCTFail("the receipt copy must report the directory destination failure")
        }
        XCTAssertEqual(file, "connection-receipt.json")
        for required in [MigrationFile.config, .history] {
            if case let .failed(file, _)? = report.outcome(for: required) {
                XCTAssertEqual(file, required.rawValue)
            } else {
                XCTFail("the staged \(required.rawValue) copy must be reported failed and rolled back")
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: paths.destinationURL(for: required).path),
                           "no earlier staged required destination may be published")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.logFile.path))
        XCTAssertEqual(try read(paths.legacyURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.legacyURL(for: .history)), history)
        XCTAssertEqual(try read(paths.legacyURL(for: .receipt)), receipt)
        XCTAssertTrue(stagingTempEntries(in: paths.supportDirectory).isEmpty)
    }

    func testFailureThenRetryPublishesAllRequired() throws {
        let (paths, _) = try makePaths()
        try seedAllLegacy(paths)
        try FileManager.default.createDirectory(at: paths.destinationURL(for: .history), withIntermediateDirectories: true)
        let first = LegacyDataMigration.runIfNeeded(paths: paths)
        XCTAssertTrue(first.hasBlockingFailure)
        XCTAssertFalse(FileManager.default.fileExists(atPath: paths.destinationURL(for: .config).path))

        try FileManager.default.removeItem(at: paths.destinationURL(for: .history))
        let retry = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(retry.hasBlockingFailure)
        XCTAssertEqual(retry.outcome(for: .config), .copied(file: "config.json", byteCount: configuration.count))
        XCTAssertEqual(retry.outcome(for: .history), .copied(file: "transcription-history.json", byteCount: history.count))
        XCTAssertEqual(retry.outcome(for: .receipt), .copied(file: "connection-receipt.json", byteCount: receipt.count))
        XCTAssertEqual(retry.logOutcome, .copied(file: "erlo_diagnostics.log", byteCount: log.count))
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.destinationURL(for: .history)), history)
        XCTAssertEqual(try read(paths.destinationURL(for: .receipt)), receipt)
        XCTAssertEqual(try read(paths.logFile), log)
    }

    func testLogCopyFailureIsNonBlocking() throws {
        let (paths, _) = try makePaths()
        try write(paths.legacyURL(for: .config), configuration, mode: 0o600)
        try write(paths.legacyLogFile, log)
        try FileManager.default.createDirectory(at: paths.logFile, withIntermediateDirectories: true)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)

        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(report.outcome(for: .config), .copied(file: "config.json", byteCount: configuration.count))
        guard case let .failed(file, reason)? = report.logOutcome else {
            return XCTFail("the log copy failure must be reported")
        }
        XCTAssertEqual(file, "erlo_diagnostics.log")
        XCTAssertFalse(reason.isEmpty)
        XCTAssertEqual(try read(paths.destinationURL(for: .config)), configuration)
        XCTAssertEqual(try read(paths.legacyLogFile), log)
        XCTAssertTrue(FileManager.default.fileExists(atPath: paths.logFile.path))
        let diagnosticLog = (try? String(contentsOf: TestPaths.logURL, encoding: .utf8)) ?? ""
        XCTAssertTrue(diagnosticLog.contains("data_migration_log_copy_failed"))
    }

    // T-006
    func testUnreadableLegacyHistoryIsCopiedAndReportedUnreadable() async throws {
        let (paths, _) = try makePaths()
        let corrupt = Data("{not valid history".utf8)
        try write(paths.legacyURL(for: .history), corrupt)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)
        XCTAssertFalse(report.hasBlockingFailure)
        XCTAssertEqual(try read(paths.destinationURL(for: .history)), corrupt)

        let store = TranscriptionHistoryStore(fileURL: paths.destinationURL(for: .history))
        let snapshot = await store.load()
        XCTAssertEqual(snapshot.condition, .unreadable)
        switch await store.clearAll() {
        case .failure(.unreadableExistingFile): break
        default: XCTFail("unreadable history must fail clear")
        }
        XCTAssertEqual(try read(paths.destinationURL(for: .history)), corrupt,
                       "unreadable history is never overwritten or deleted")
    }

    func testUnreadableLegacyConfigIsNotReplaced() throws {
        let (paths, _) = try makePaths()
        let corrupt = Data("{not valid config".utf8)
        try write(paths.legacyURL(for: .config), corrupt)
        let report = LegacyDataMigration.runIfNeeded(paths: paths)
        XCTAssertFalse(report.hasBlockingFailure)
        let destination = paths.destinationURL(for: .config)
        XCTAssertEqual(try read(destination), corrupt)
        XCTAssertNil(AppConfig.loadForDisplay(from: destination))

        let result = AppConfig.save(draft: SetupDraft(config: AppConfig(apiKey: "new-key-not-written")), to: destination)
        guard case .failure(.invalidExistingConfig) = result else {
            return XCTFail("an unreadable existing config must not be replaced: \(result)")
        }
        XCTAssertEqual(try read(destination), corrupt)
    }

    // T-007
    func testAllConfigFieldsSurviveCopy() throws {
        let (paths, _) = try makePaths()
        let fixture = Data("""
        {
          "transcription_provider": "gemini",
          "openai_api_key": "sk-fixture-not-real",
          "openai_transcription_model": "fixture-model",
          "openai_transcription_endpoint": "https://example.invalid/v1/audio/transcriptions",
          "gemini_project": "fixture-project",
          "gemini_location": "us-central1",
          "gemini_model": "fixture-gemini",
          "launch_at_login": true,
          "live_transcription_enabled": true
        }
        """.utf8)
        try write(paths.legacyURL(for: .config), fixture, mode: 0o600)

        let report = LegacyDataMigration.runIfNeeded(paths: paths)
        XCTAssertFalse(report.hasBlockingFailure)
        let destination = paths.destinationURL(for: .config)
        XCTAssertEqual(try read(destination), fixture)

        let expected = AppConfig(provider: .gemini, apiKey: "sk-fixture-not-real", model: "fixture-model",
                                 endpoint: URL(string: "https://example.invalid/v1/audio/transcriptions")!,
                                 geminiProject: "fixture-project", geminiLocation: "us-central1",
                                 geminiModel: "fixture-gemini", liveTranscriptionEnabled: true)
        XCTAssertEqual(AppConfig.loadForDisplay(from: destination), expected)
        XCTAssertEqual(try AppConfig.loadLoginPreference(from: destination).get(), true)

        let object = try JSONSerialization.jsonObject(with: fixture) as? [String: Any]
        XCTAssertEqual(Set((object ?? [:]).keys), Set([
            "transcription_provider", "openai_api_key", "openai_transcription_model",
            "openai_transcription_endpoint", "gemini_project", "gemini_location", "gemini_model",
            "launch_at_login", "live_transcription_enabled",
        ]))
        let log = (try? String(contentsOf: TestPaths.logURL, encoding: .utf8)) ?? ""
        XCTAssertFalse(log.contains("sk-fixture-not-real"), "migration logging never includes secret values")
    }
}

private final class MigrationReportBox: @unchecked Sendable {
    private let lock = NSLock()
    private var reports: [Int: MigrationReport] = [:]

    func set(_ report: MigrationReport, at index: Int) {
        lock.lock()
        reports[index] = report
        lock.unlock()
    }

    func report(at index: Int) -> MigrationReport? {
        lock.lock()
        defer { lock.unlock() }
        return reports[index]
    }
}

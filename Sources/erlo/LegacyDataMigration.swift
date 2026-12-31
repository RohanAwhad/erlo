import Darwin
import Foundation

/// Injected paths keep the copy-forward legacy migration testable with temp trees.
struct MigrationPaths: Equatable, Sendable {
    let legacySupportDirectory: URL
    let supportDirectory: URL
    let legacyLogFile: URL
    let logFile: URL

    static var live: MigrationPaths {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return MigrationPaths(
            legacySupportDirectory: home.appendingPathComponent(
                "Library/Application Support/\(LegacyIdentity.legacySupportDirectoryName)", isDirectory: true),
            supportDirectory: home.appendingPathComponent(
                "Library/Application Support/\(LegacyIdentity.supportDirectoryName)", isDirectory: true),
            legacyLogFile: home.appendingPathComponent("logs/\(LegacyIdentity.legacyLogFileName)"),
            logFile: home.appendingPathComponent("logs/\(LegacyIdentity.logFileName)")
        )
    }

    func legacyURL(for file: MigrationFile) -> URL {
        legacySupportDirectory.appendingPathComponent(file.rawValue)
    }

    func destinationURL(for file: MigrationFile) -> URL {
        supportDirectory.appendingPathComponent(file.rawValue)
    }
}

enum MigrationFile: String, CaseIterable, Sendable {
    case config = "config.json"
    case history = "transcription-history.json"
    case receipt = "connection-receipt.json"
}

enum MigrationOutcome: Equatable, Sendable {
    case copied(file: String, byteCount: Int)
    case destinationExists(file: String)
    case noLegacy(file: String)
    case failed(file: String, reason: String)

    var file: String {
        switch self {
        case let .copied(file, _), let .destinationExists(file), let .noLegacy(file), let .failed(file, _):
            return file
        }
    }
}

struct MigrationReport: Equatable, Sendable {
    /// Per-file outcomes for the required set, followed by the optional log outcome.
    let outcomes: [MigrationOutcome]

    /// Only a failure of a required file blocks startup. A log-copy failure is non-blocking.
    var hasBlockingFailure: Bool {
        outcomes.contains { outcome in
            guard case let .failed(file, _) = outcome else { return false }
            return MigrationFile(rawValue: file) != nil
        }
    }

    var logOutcome: MigrationOutcome? {
        outcomes.first { $0.file == LegacyIdentity.logFileName }
    }

    var didCopyConfig: Bool {
        outcomes.contains { outcome in
            if case let .copied(file, _) = outcome { return file == MigrationFile.config.rawValue }
            return false
        }
    }

    func outcome(for file: MigrationFile) -> MigrationOutcome? {
        outcomes.first { $0.file == file.rawValue }
    }
}

/// Copy-forward migration from the legacy paths to the Erlo paths.
///
/// The required files are staged in same-directory temp files and published only after
/// every required copy succeeded. Legacy sources are never moved, rewritten or deleted.
/// The diagnostics log copies best-effort only after a successful required publish.
enum LegacyDataMigration {
    private struct StagedCopy {
        let file: MigrationFile
        let temp: URL
        let destination: URL
        let byteCount: Int
    }

    struct Hooks: Sendable {
        /// Test seam called just before the migration lock is acquired.
        let beforeLock: (@Sendable () -> Void)?
        /// Test seam called after every required copy is staged and before publishing,
        /// while the migration lock is held.
        let afterStaging: (@Sendable () -> Void)?

        init(beforeLock: (@Sendable () -> Void)? = nil,
             afterStaging: (@Sendable () -> Void)? = nil) {
            self.beforeLock = beforeLock
            self.afterStaging = afterStaging
        }

        static let none = Hooks()
    }

    @discardableResult
    static func runIfNeeded(paths: MigrationPaths = .live, hooks: Hooks = .none) -> MigrationReport {
        let fileManager = FileManager.default
        let hasLegacyRequiredSource = MigrationFile.allCases.contains {
            fileManager.fileExists(atPath: paths.legacyURL(for: $0).path)
        }
        guard hasLegacyRequiredSource else {
            return runTransaction(paths: paths, hooks: .none, fileManager: fileManager)
        }
        hooks.beforeLock?()
        do {
            try ensureSupportDirectory(paths.supportDirectory, fileManager: fileManager)
        } catch {
            return preparationFailureReport(
                paths: paths, fileManager: fileManager,
                reason: "could not prepare migration directory \(paths.supportDirectory.path): "
                    + error.localizedDescription)
        }
        let lock = MigrationFileLock(url: paths.supportDirectory.appendingPathComponent(".erlo-migration.lock"))
        guard lock.acquire() else {
            return preparationFailureReport(
                paths: paths, fileManager: fileManager,
                reason: "could not acquire migration lock at \(paths.supportDirectory.path)/.erlo-migration.lock")
        }
        defer { lock.release() }
        return runTransaction(paths: paths, hooks: hooks, fileManager: fileManager)
    }

    private static func runTransaction(
        paths: MigrationPaths, hooks: Hooks, fileManager: FileManager
    ) -> MigrationReport {
        var outcomes: [String: MigrationOutcome] = [:]
        var staged: [StagedCopy] = []
        var failedFile: String?
        var failureReason: String?

        for file in MigrationFile.allCases {
            if failedFile != nil {
                outcomes[file.rawValue] = classifyWithoutStaging(file, paths: paths, fileManager: fileManager)
                continue
            }
            let source = paths.legacyURL(for: file)
            let destination = paths.destinationURL(for: file)
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: destination.path, isDirectory: &isDirectory) {
                if isDirectory.boolValue {
                    let reason = "destination path is a directory: \(destination.path)"
                    outcomes[file.rawValue] = .failed(file: file.rawValue, reason: reason)
                    failedFile = file.rawValue
                    failureReason = reason
                } else {
                    outcomes[file.rawValue] = .destinationExists(file: file.rawValue)
                }
                continue
            }
            guard fileManager.fileExists(atPath: source.path) else {
                outcomes[file.rawValue] = .noLegacy(file: file.rawValue)
                continue
            }
            do {
                let isRegular = try source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile ?? false
                guard isRegular else {
                    throw MigrationError("legacy source is not a regular file: \(source.path)")
                }
                var isSupportDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: paths.supportDirectory.path, isDirectory: &isSupportDirectory),
                      isSupportDirectory.boolValue else {
                    throw MigrationError("destination directory is not a directory: \(paths.supportDirectory.path)")
                }
                let temp = paths.supportDirectory.appendingPathComponent(
                    ".\(file.rawValue).erlo-migration-\(UUID().uuidString).tmp")
                try fileManager.copyItem(at: source, to: temp)
                if let permissions = try fileManager.attributesOfItem(atPath: source.path)[.posixPermissions] {
                    try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: temp.path)
                }
                let byteCount = ((try? fileManager.attributesOfItem(atPath: temp.path)[.size]) as? NSNumber)?
                    .intValue ?? 0
                staged.append(StagedCopy(file: file, temp: temp, destination: destination, byteCount: byteCount))
            } catch {
                let reason = "could not stage copy from \(source.path): \(error.localizedDescription)"
                outcomes[file.rawValue] = .failed(file: file.rawValue, reason: reason)
                failedFile = file.rawValue
                failureReason = reason
            }
        }

        if failedFile == nil, let afterStaging = hooks.afterStaging {
            afterStaging()
        }

        if let failedFile {
            for copy in staged { try? fileManager.removeItem(at: copy.temp) }
            for copy in staged {
                outcomes[copy.file.rawValue] = .failed(
                    file: copy.file.rawValue,
                    reason: "required copy transaction rolled back after \(failedFile) failed: \(failureReason ?? "")")
            }
            return MigrationReport(outcomes: orderedRequiredOutcomes(outcomes))
        }

        var published: [StagedCopy] = []
        var publishFailure: String?
        for copy in staged {
            do {
                try fileManager.moveItem(at: copy.temp, to: copy.destination)
                published.append(copy)
            } catch {
                var isDirectory: ObjCBool = false
                if fileManager.fileExists(atPath: copy.destination.path, isDirectory: &isDirectory),
                   !isDirectory.boolValue {
                    // A concurrent writer won this destination after our existence
                    // check. Keep its bytes; this is a peer-win, not a rollback.
                    try? fileManager.removeItem(at: copy.temp)
                    outcomes[copy.file.rawValue] = .destinationExists(file: copy.file.rawValue)
                    continue
                }
                publishFailure = "could not publish \(copy.destination.path): \(error.localizedDescription)"
                outcomes[copy.file.rawValue] = .failed(file: copy.file.rawValue, reason: publishFailure!)
                break
            }
        }

        if let publishFailure {
            for copy in published { try? fileManager.removeItem(at: copy.destination) }
            for copy in staged {
                if fileManager.fileExists(atPath: copy.temp.path) { try? fileManager.removeItem(at: copy.temp) }
            }
            for copy in staged where outcomes[copy.file.rawValue] == nil {
                outcomes[copy.file.rawValue] = .failed(
                    file: copy.file.rawValue,
                    reason: "required copy transaction rolled back: \(publishFailure)")
            }
            for copy in published {
                outcomes[copy.file.rawValue] = .failed(
                    file: copy.file.rawValue,
                    reason: "required copy transaction rolled back: \(publishFailure)")
            }
            return MigrationReport(outcomes: orderedRequiredOutcomes(outcomes))
        }

        for copy in published {
            outcomes[copy.file.rawValue] = .copied(file: copy.file.rawValue, byteCount: copy.byteCount)
        }

        var reportOutcomes = orderedRequiredOutcomes(outcomes)
        let logOutcome = copyLogIfNeeded(paths: paths, fileManager: fileManager)
        reportOutcomes.append(logOutcome)
        if case let .failed(file, reason) = logOutcome {
            ErloLogger.log("data_migration_log_copy_failed file=\(file) reason=\(reason)")
        }
        return MigrationReport(outcomes: reportOutcomes)
    }

    private static func ensureSupportDirectory(_ url: URL, fileManager: FileManager) throws {
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) {
            guard isDirectory.boolValue else {
                throw MigrationError("destination directory is not a directory: \(url.path)")
            }
            try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
            return
        }
        try fileManager.createDirectory(
            at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }

    private static func preparationFailureReport(
        paths: MigrationPaths, fileManager: FileManager, reason: String
    ) -> MigrationReport {
        let outcomes = MigrationFile.allCases.map { file -> MigrationOutcome in
            let destination = paths.destinationURL(for: file)
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: destination.path, isDirectory: &isDirectory) {
                return isDirectory.boolValue
                    ? .failed(file: file.rawValue, reason: reason)
                    : .destinationExists(file: file.rawValue)
            }
            return fileManager.fileExists(atPath: paths.legacyURL(for: file).path)
                ? .failed(file: file.rawValue, reason: reason)
                : .noLegacy(file: file.rawValue)
        }
        return MigrationReport(outcomes: outcomes)
    }

    private final class MigrationFileLock {
        private let url: URL
        private var descriptor: Int32 = -1

        init(url: URL) { self.url = url }

        func acquire() -> Bool {
            let fd = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
            guard fd >= 0 else { return false }
            var result: Int32
            repeat { result = flock(fd, LOCK_EX) } while result == -1 && errno == EINTR
            guard result == 0 else {
                _ = close(fd)
                return false
            }
            descriptor = fd
            return true
        }

        func release() {
            guard descriptor >= 0 else { return }
            _ = flock(descriptor, LOCK_UN)
            _ = close(descriptor)
            descriptor = -1
        }

        deinit { release() }
    }

    /// Builds a local error description naming the failed destination and legacy source.
    static func failureDescription(for report: MigrationReport, paths: MigrationPaths) -> String? {
        var lines: [String] = []
        for outcome in report.outcomes {
            guard case let .failed(file, reason) = outcome, let required = MigrationFile(rawValue: file) else {
                continue
            }
            lines.append(
                "\(required.rawValue): could not copy \(paths.legacyURL(for: required).path) to " +
                "\(paths.destinationURL(for: required).path) (\(reason)).")
        }
        guard !lines.isEmpty else { return nil }
        return "Erlo could not migrate your existing data, so startup was stopped. " +
            "Existing files were left unchanged.\n\n" + lines.joined(separator: "\n") +
            "\n\nFix the problem and reopen Erlo to retry the complete migration."
    }

    private struct MigrationError: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }

    private static func classifyWithoutStaging(
        _ file: MigrationFile, paths: MigrationPaths, fileManager: FileManager
    ) -> MigrationOutcome {
        let destination = paths.destinationURL(for: file)
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: destination.path, isDirectory: &isDirectory) {
            if isDirectory.boolValue {
                return .failed(file: file.rawValue, reason: "destination path is a directory: \(destination.path)")
            }
            return .destinationExists(file: file.rawValue)
        }
        let source = paths.legacyURL(for: file)
        return fileManager.fileExists(atPath: source.path)
            ? .failed(file: file.rawValue, reason: "not processed because an earlier required copy failed")
            : .noLegacy(file: file.rawValue)
    }

    private static func orderedRequiredOutcomes(_ outcomes: [String: MigrationOutcome]) -> [MigrationOutcome] {
        MigrationFile.allCases.compactMap { outcomes[$0.rawValue] }
    }

    private static func copyLogIfNeeded(paths: MigrationPaths, fileManager: FileManager) -> MigrationOutcome {
        let destination = paths.logFile
        let source = paths.legacyLogFile
        let label = LegacyIdentity.logFileName
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: destination.path, isDirectory: &isDirectory) {
            if isDirectory.boolValue {
                return .failed(file: label, reason: "destination path is a directory: \(destination.path)")
            }
            return .destinationExists(file: label)
        }
        guard fileManager.fileExists(atPath: source.path) else {
            return .noLegacy(file: label)
        }
        let temp = destination.deletingLastPathComponent()
            .appendingPathComponent(".\(label).erlo-migration-\(UUID().uuidString).tmp")
        do {
            let isRegular = try source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile ?? false
            guard isRegular else {
                throw MigrationError("legacy log is not a regular file: \(source.path)")
            }
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(),
                                            withIntermediateDirectories: true)
            try fileManager.copyItem(at: source, to: temp)
            if let permissions = try fileManager.attributesOfItem(atPath: source.path)[.posixPermissions] {
                try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: temp.path)
            }
            let byteCount = ((try? fileManager.attributesOfItem(atPath: temp.path)[.size]) as? NSNumber)?
                .intValue ?? 0
            try fileManager.moveItem(at: temp, to: destination)
            return .copied(file: label, byteCount: byteCount)
        } catch {
            try? fileManager.removeItem(at: temp)
            return .failed(file: label,
                           reason: "could not copy \(source.path) to \(destination.path): \(error.localizedDescription)")
        }
    }
}

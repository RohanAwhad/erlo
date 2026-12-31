import Darwin
import Foundation

struct LoginIdentityMigrationOptions: Sendable {
    let legacyPlistURL: URL
    let backupDirectory: URL
    /// The saved `launch_at_login` value, or nil when the config did not set it.
    let storedPreference: Bool?
    /// True only when this launch copied the legacy config into the new path.
    let didMigratePreference: Bool
}

struct LoginIdentityMigrationOutcome: Equatable, Sendable {
    let retiredPreviousAgent: Bool
    let retiredAgentWasEnabled: Bool
    let backupURL: URL?
}

/// App-side handling for an upgrade that did not run the installer: retire a verified
/// previous-name login agent only while its old app bundle still verifies, then register
/// the normal Erlo login item when the captured preference asks for it.
enum LoginIdentityMigration {
    static var liveLegacyPlistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(LegacyIdentity.launchAgentLabel).plist")
    }

    static var liveBackupDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(
                "Library/Application Support/\(LegacyIdentity.supportDirectoryName)/Legacy", isDirectory: true)
    }

    @MainActor
    static func runIfNeeded(
        options: LoginIdentityMigrationOptions,
        currentBundleURL: URL,
        dependencies: LoginAdapterDependencies
    ) -> Result<LoginIdentityMigrationOutcome, LoginFailure> {
        let noChange = LoginIdentityMigrationOutcome(
            retiredPreviousAgent: false, retiredAgentWasEnabled: false, backupURL: nil)

        func failure(_ reason: String) -> Result<LoginIdentityMigrationOutcome, LoginFailure> {
            .failure(LoginFailure(operation: .refresh, reason: reason))
        }
        func verifiedCurrentBundle(_ url: URL) -> Bool {
            guard let info = dependencies.bundleInfo(url) else { return false }
            return ErloLoginBundle.isVerified(info, at: url)
        }
        func verifiedPreviousNameBundle(_ url: URL) -> Bool {
            guard let info = dependencies.bundleInfo(url) else { return false }
            return ErloLoginBundle.isVerifiedPreviousName(info, at: url)
        }

        // A bare SwiftPM executable cannot own login items. Leave login state untouched
        // and let the existing observation report "Available from an installed Erlo app".
        guard verifiedCurrentBundle(currentBundleURL) else { return .success(noChange) }

        let data: Data?
        switch dependencies.readLegacyPlist(options.legacyPlistURL) {
        case .failure(let error):
            return failure(error.reason)
        case .success(let value):
            data = value
        }

        guard let data else {
            if options.didMigratePreference, options.storedPreference == true,
               let registrationFailure = ensureMainAppRegistration(dependencies: dependencies) {
                return failure(registrationFailure.reason)
            }
            return .success(noChange)
        }

        if case .success(let item) = LegacyLoginItem.parse(data, isVerifiedBundle: verifiedPreviousNameBundle) {
            let native = dependencies.legacyStatus(options.legacyPlistURL)
            let wasEnabled: Bool
            switch native {
            case .enabled, .requiresApproval:
                let commandResult = runCommand(LoginCommand.legacyStatus(userID: dependencies.userID),
                                               dependencies: dependencies)
                    .flatMap { LegacyLoginItem.disabledOverride(in: $0) }
                switch commandResult {
                case .failure(let error):
                    return failure(error.reason)
                case .success(let disabledOverride):
                    wasEnabled = !((disabledOverride ?? item.disabled) == true)
                }
            case .notRegistered, .notFound:
                wasEnabled = false
            case .unknown:
                return failure("The previous-name login state could not be determined; the login agent was not changed")
            }

            if wasEnabled {
                let unloadResult = runCommand(
                    .legacySetEnabled(false, plistURL: options.legacyPlistURL), dependencies: dependencies)
                guard case .success = unloadResult else {
                    if case .failure(let error) = unloadResult { return failure(error.reason) }
                    return failure("The previous-name login agent could not be unloaded")
                }
            }

            let backupURL: URL
            do {
                try FileManager.default.createDirectory(
                    at: options.backupDirectory, withIntermediateDirectories: true)
                backupURL = try writeExclusiveBackup(
                    data, for: options.legacyPlistURL, in: options.backupDirectory)
            } catch {
                return failure("Could not back up the previous-name login agent in "
                    + "\(options.backupDirectory.path): " + error.localizedDescription)
            }
            switch dependencies.removeLegacyPlist(options.legacyPlistURL) {
            case .failure(let error):
                return failure(error.reason)
            case .success:
                break
            }

            let desired = options.storedPreference ?? wasEnabled
            if desired {
                let existing = LoginIdentityMigrationOutcome(
                    retiredPreviousAgent: true, retiredAgentWasEnabled: wasEnabled, backupURL: backupURL)
                if let registrationFailure = ensureMainAppRegistration(dependencies: dependencies) {
                    return failure(registrationFailure.reason)
                }
                return .success(existing)
            }
            return .success(LoginIdentityMigrationOutcome(
                retiredPreviousAgent: true, retiredAgentWasEnabled: wasEnabled, backupURL: backupURL))
        }

        // A verified current-name Erlo agent is adopted by the normal observation path.
        // A foreign or unrecognized file stays untouched and keeps its existing conflict report.
        return .success(noChange)
    }

    @MainActor
    private static func runCommand(
        _ command: LoginCommand, dependencies: LoginAdapterDependencies
    ) -> Result<String, LoginSystemFailure> {
        dependencies.runCommand(command).flatMap { reply in
            guard reply.exitCode == 0 else {
                let reason = reply.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
                return .failure(LoginSystemFailure(
                    "launchctl exited \(reply.exitCode)\(reason.isEmpty ? "" : ": \(reason)")"))
            }
            return .success(reply.standardOutput)
        }
    }

    @MainActor
    private static func ensureMainAppRegistration(
        dependencies: LoginAdapterDependencies
    ) -> LoginSystemFailure? {
        switch dependencies.mainAppStatus() {
        case .enabled, .requiresApproval:
            return nil
        case .unknown:
            return LoginSystemFailure(
                "The main-app login state could not be determined; launch at login was not changed")
        case .notRegistered, .notFound:
            if case .failure(let error) = dependencies.registerMainApp() { return error }
            switch dependencies.mainAppStatus() {
            case .enabled, .requiresApproval:
                return nil
            default:
                return LoginSystemFailure("macOS did not confirm launch at login is On")
            }
        }
    }

    /// Creates the original plist backup with O_EXCL; a concurrent migration that
    /// picks the same second gets a suffixed name instead of overwriting this one.
    static func writeExclusiveBackup(
        _ data: Data, for plistURL: URL, in directory: URL, now: Date = Date()
    ) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: now)
        let base = "\(plistURL.lastPathComponent).\(stamp)"
        var suffix = 0
        while true {
            let name = suffix == 0 ? base : "\(base)-\(suffix)"
            let url = directory.appendingPathComponent(name)
            let descriptor = open(url.path, O_CREAT | O_EXCL | O_WRONLY | O_CLOEXEC, 0o600)
            if descriptor >= 0 {
                let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: false)
                do {
                    try handle.write(contentsOf: data)
                    try handle.close()
                    return url
                } catch {
                    try? handle.close()
                    try? FileManager.default.removeItem(at: url)
                    throw error
                }
            }
            if errno == EEXIST {
                suffix += 1
                continue
            }
            let code = errno
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(code),
                          userInfo: [NSLocalizedDescriptionKey: String(cString: strerror(code))])
        }
    }
}

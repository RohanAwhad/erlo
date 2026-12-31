import Foundation
import XCTest

@testable import Erlo

final class LoginIdentityMigrationTests: OfflineTestCase {
    @MainActor
    func testPreviousNameAgentIsUnloadedBackedUpThenErloItemIsRegistered() throws {
        let fixture = try LoginIdentityMigrationFixture.make()
        let original = try LegacyLoginItem(bundleURL: fixture.legacyBundleURL, disabled: false).plistData().get()
        fixture.legacyData = original
        fixture.legacyStatus = .enabled

        let result = LoginIdentityMigration.runIfNeeded(
            options: fixture.options(), currentBundleURL: fixture.currentBundleURL, dependencies: fixture.dependencies)

        let outcome = try result.get()
        XCTAssertTrue(outcome.retiredPreviousAgent)
        XCTAssertTrue(outcome.retiredAgentWasEnabled)
        let backup = try XCTUnwrap(outcome.backupURL)
        XCTAssertEqual(backup.deletingLastPathComponent().standardizedFileURL.path,
                       fixture.backupDirectory.standardizedFileURL.path)
        XCTAssertTrue(backup.lastPathComponent.hasPrefix("com.echo.app.plist."))
        XCTAssertEqual(try Data(contentsOf: backup), original, "the original plist is byte-backed-up")
        XCTAssertNil(fixture.legacyData, "the verified previous-name plist is moved to the backup")
        XCTAssertEqual(fixture.registerCalls, 1)
        XCTAssertEqual(fixture.mainStatus, .enabled)
        XCTAssertEqual(fixture.commands.first, .legacyStatus(userID: 501))
        XCTAssertTrue(fixture.commands.contains(.legacySetEnabled(false, plistURL: fixture.plistURL)))
        XCTAssertTrue(fixture.backupFilesAtUnload.isEmpty, "unload is called before the backup is written")
        XCTAssertTrue(fixture.ledger.contains("unload"))
    }

    @MainActor
    func testDisabledPreviousNameAgentStaysOffWithoutRegistration() throws {
        let fixture = try LoginIdentityMigrationFixture.make()
        fixture.legacyData = try LegacyLoginItem(bundleURL: fixture.legacyBundleURL, disabled: true).plistData().get()
        fixture.legacyStatus = .enabled

        let outcome = try LoginIdentityMigration.runIfNeeded(
            options: fixture.options(), currentBundleURL: fixture.currentBundleURL,
            dependencies: fixture.dependencies).get()

        XCTAssertTrue(outcome.retiredPreviousAgent)
        XCTAssertFalse(outcome.retiredAgentWasEnabled)
        XCTAssertNotNil(outcome.backupURL)
        XCTAssertEqual(fixture.registerCalls, 0)
        XCTAssertFalse(fixture.ledger.contains("unload"))
        XCTAssertEqual(fixture.legacyStatus, .enabled)

        let overrideFixture = try LoginIdentityMigrationFixture.make()
        overrideFixture.legacyData = try LegacyLoginItem(bundleURL: overrideFixture.legacyBundleURL, disabled: false)
            .plistData().get()
        overrideFixture.legacyStatus = .enabled
        overrideFixture.disabledOverride = "disabled services = {\n  \"com.echo.app\" => true\n}"

        let overrideOutcome = try LoginIdentityMigration.runIfNeeded(
            options: overrideFixture.options(), currentBundleURL: overrideFixture.currentBundleURL,
            dependencies: overrideFixture.dependencies).get()

        XCTAssertTrue(overrideOutcome.retiredPreviousAgent)
        XCTAssertFalse(overrideOutcome.retiredAgentWasEnabled,
                       "a durable launchctl disable keeps the old agent off")
        XCTAssertEqual(overrideFixture.registerCalls, 0)
    }

    @MainActor
    func testForeignOrMalformedAgentIsUntouchedAndNeverRegistered() throws {
        let fixture = try LoginIdentityMigrationFixture.make()
        let foreign = try PropertyListSerialization.data(fromPropertyList: [
            "Label": "com.foreign.app",
            "ProgramArguments": ["/usr/bin/open", "/Applications/Foreign.app"],
            "RunAtLoad": true,
            "KeepAlive": false,
        ] as [String: Any], format: .xml, options: 0)
        for data in [Data("not a plist".utf8), foreign] {
            fixture.legacyData = data
            fixture.mainStatus = .notRegistered
            fixture.registerCalls = 0
            let outcome = try LoginIdentityMigration.runIfNeeded(
                options: fixture.options(storedPreference: true, didMigratePreference: true),
                currentBundleURL: fixture.currentBundleURL, dependencies: fixture.dependencies).get()

            XCTAssertFalse(outcome.retiredPreviousAgent)
            XCTAssertEqual(fixture.legacyData, data, "foreign or malformed plist bytes are never modified")
            XCTAssertNil(outcome.backupURL)
            XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.backupDirectory.path))
            XCTAssertEqual(fixture.registerCalls, 0)
            XCTAssertTrue(fixture.commands.isEmpty)
            XCTAssertFalse(fixture.ledger.contains("remove-plist"))
        }
    }

    @MainActor
    func testNativeEnabledIsNotDuplicatedAfterRetirement() throws {
        for nativeStatus in [LoginServiceStatus.enabled, .requiresApproval] {
            let fixture = try LoginIdentityMigrationFixture.make()
            fixture.legacyData = try LegacyLoginItem(bundleURL: fixture.legacyBundleURL, disabled: false)
                .plistData().get()
            fixture.legacyStatus = .enabled
            fixture.mainStatus = nativeStatus

            let outcome = try LoginIdentityMigration.runIfNeeded(
                options: fixture.options(), currentBundleURL: fixture.currentBundleURL,
                dependencies: fixture.dependencies).get()

            XCTAssertTrue(outcome.retiredPreviousAgent)
            XCTAssertTrue(outcome.retiredAgentWasEnabled)
            XCTAssertEqual(fixture.registerCalls, 0, "the already-registered Erlo item is not duplicated")
            XCTAssertEqual(fixture.mainStatus, nativeStatus)
        }
    }

    @MainActor
    func testFailedObservationAndFailedRegistrationReportErrors() throws {
        let readFailureFixture = try LoginIdentityMigrationFixture.make()
        readFailureFixture.readFailure = LoginSystemFailure("Permission denied reading launch agent")
        let readResult = LoginIdentityMigration.runIfNeeded(
            options: readFailureFixture.options(), currentBundleURL: readFailureFixture.currentBundleURL,
            dependencies: readFailureFixture.dependencies)
        guard case let .failure(error) = readResult else {
            return XCTFail("a failed login observation must report an error")
        }
        XCTAssertEqual(error.reason, "Permission denied reading launch agent")

        let registrationFixture = try LoginIdentityMigrationFixture.make()
        registrationFixture.legacyData = try LegacyLoginItem(
            bundleURL: registrationFixture.legacyBundleURL, disabled: false).plistData().get()
        registrationFixture.legacyStatus = .enabled
        registrationFixture.registerFailure = LoginSystemFailure("Registration denied by policy")
        let registrationResult = LoginIdentityMigration.runIfNeeded(
            options: registrationFixture.options(), currentBundleURL: registrationFixture.currentBundleURL,
            dependencies: registrationFixture.dependencies)
        guard case let .failure(registrationError) = registrationResult else {
            return XCTFail("a failed registration must report an error")
        }
        XCTAssertEqual(registrationError.reason, "Registration denied by policy")
    }

    @MainActor
    func testPostInstallStateAdoptsCurrentNameAgentWithoutCheckingMovedBundle() async throws {
        let fixture = try LoginIdentityMigrationFixture.make()
        // Simulate install_app.sh's post-install state: the old app is already at a
        // legacy backup path and the active plist has been retargeted to Erlo.app.
        let movedEchoURL = fixture.legacyBundleURL.deletingLastPathComponent()
            .appendingPathComponent("Echo.app.legacy-20261230-120000")
        try FileManager.default.createDirectory(at: movedEchoURL, withIntermediateDirectories: true)
        fixture.legacyData = try LegacyLoginItem(bundleURL: fixture.currentBundleURL, disabled: false).plistData().get()
        fixture.legacyStatus = .enabled

        let outcome = try LoginIdentityMigration.runIfNeeded(
            options: fixture.options(), currentBundleURL: fixture.currentBundleURL,
            dependencies: fixture.dependencies).get()
        XCTAssertFalse(outcome.retiredPreviousAgent)
        XCTAssertNil(outcome.backupURL)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fixture.backupDirectory.path))

        let adapter = LoginItemAdapter(legacyPlistURL: fixture.plistURL, dependencies: fixture.dependencies)
        let observation = try await adapter.status().get()
        XCTAssertEqual(observation, LoginObservation(status: .enabled, backend: .legacy(fixture.plistURL)))
        XCTAssertFalse(fixture.bundleInfoURLs.contains { $0.path.contains("legacy-") },
                       "the moved previous-name bundle is never verified")
        XCTAssertEqual(fixture.registerCalls, 0)
        XCTAssertEqual(fixture.legacyData?.isEmpty, false, "the current-name agent is adopted without replacement")
    }

    @MainActor
    func testExclusiveBackupDoesNotOverwriteSameSecondBackup() throws {
        let root = try TestPaths.makeDirectory()
        let directory = root.appendingPathComponent("Legacy", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let plistURL = URL(fileURLWithPath: "/tmp/com.echo.app.plist")
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let firstData = Data("first-original".utf8)
        let secondData = Data("second-original".utf8)

        let firstURL = try LoginIdentityMigration.writeExclusiveBackup(
            firstData, for: plistURL, in: directory, now: now)
        let secondURL = try LoginIdentityMigration.writeExclusiveBackup(
            secondData, for: plistURL, in: directory, now: now)

        XCTAssertNotEqual(firstURL, secondURL)
        XCTAssertTrue(firstURL.lastPathComponent.hasPrefix("com.echo.app.plist."))
        XCTAssertEqual(secondURL.lastPathComponent, firstURL.lastPathComponent + "-1")
        XCTAssertEqual(try Data(contentsOf: firstURL), firstData)
        XCTAssertEqual(try Data(contentsOf: secondURL), secondData)
    }

    @MainActor
    func testMigratedPreferenceOnRegistersNormalErloItemWhenNoAgentExists() throws {
        let fixture = try LoginIdentityMigrationFixture.make()
        let outcome = try LoginIdentityMigration.runIfNeeded(
            options: fixture.options(storedPreference: true, didMigratePreference: true),
            currentBundleURL: fixture.currentBundleURL, dependencies: fixture.dependencies).get()
        XCTAssertFalse(outcome.retiredPreviousAgent)
        XCTAssertEqual(fixture.registerCalls, 1)
        XCTAssertEqual(fixture.mainStatus, .enabled)

        let noMigrationFixture = try LoginIdentityMigrationFixture.make()
        _ = try LoginIdentityMigration.runIfNeeded(
            options: noMigrationFixture.options(storedPreference: true, didMigratePreference: false),
            currentBundleURL: noMigrationFixture.currentBundleURL, dependencies: noMigrationFixture.dependencies).get()
        XCTAssertEqual(noMigrationFixture.registerCalls, 0,
                       "a stored preference on a normal launch does not silently register")

        let nativeFixture = try LoginIdentityMigrationFixture.make()
        nativeFixture.mainStatus = .enabled
        _ = try LoginIdentityMigration.runIfNeeded(
            options: nativeFixture.options(storedPreference: true, didMigratePreference: true),
            currentBundleURL: nativeFixture.currentBundleURL, dependencies: nativeFixture.dependencies).get()
        XCTAssertEqual(nativeFixture.registerCalls, 0)
    }
}

@MainActor
private final class LoginIdentityMigrationFixture {
    let root: URL
    let currentBundleURL: URL
    let legacyBundleURL: URL
    let plistURL: URL
    let backupDirectory: URL
    var legacyData: Data?
    var legacyStatus: LoginServiceStatus = .notRegistered
    var mainStatus: LoginServiceStatus = .notRegistered
    var disabledOverride = "disabled services = {\n}"
    var readFailure: LoginSystemFailure?
    var registerFailure: LoginSystemFailure?
    var registerCalls = 0
    var bundleInfoURLs: [URL] = []
    var commands: [LoginCommand] = []
    var ledger: [String] = []
    var backupFilesAtUnload: [String] = []

    static func make() throws -> LoginIdentityMigrationFixture {
        let root = try TestPaths.makeDirectory()
        return LoginIdentityMigrationFixture(root: root)
    }

    private init(root: URL) {
        self.root = root
        currentBundleURL = root.appendingPathComponent("Applications/Erlo.app")
        legacyBundleURL = root.appendingPathComponent("Applications/Echo.app")
        plistURL = root.appendingPathComponent("Library/LaunchAgents/com.echo.app.plist")
        backupDirectory = root.appendingPathComponent("Library/Application Support/Erlo/Legacy")
    }

    func options(storedPreference: Bool? = nil, didMigratePreference: Bool = false) -> LoginIdentityMigrationOptions {
        LoginIdentityMigrationOptions(legacyPlistURL: plistURL, backupDirectory: backupDirectory,
                                      storedPreference: storedPreference,
                                      didMigratePreference: didMigratePreference)
    }

    var dependencies: LoginAdapterDependencies {
        LoginAdapterDependencies(
            currentBundleURL: currentBundleURL,
            userID: 501,
            bundleInfo: { url in
                self.bundleInfoURLs.append(url)
                let candidate = url.resolvingSymlinksInPath().standardizedFileURL
                if candidate == self.currentBundleURL.standardizedFileURL {
                    return LoginBundleInfo(
                        bundleURL: candidate, identifier: "com.echo.app", packageType: "APPL",
                        executableName: "Erlo", executableURL: candidate.appendingPathComponent("Contents/MacOS/Erlo"),
                        isExecutable: true)
                }
                if candidate == self.legacyBundleURL.standardizedFileURL {
                    return LoginBundleInfo(
                        bundleURL: candidate, identifier: "com.echo.app", packageType: "APPL",
                        executableName: "Echo", executableURL: candidate.appendingPathComponent("Contents/MacOS/Echo"),
                        isExecutable: true)
                }
                return nil
            },
            readLegacyPlist: { _ in
                self.ledger.append("read-plist")
                if let failure = self.readFailure { return .failure(failure) }
                return .success(self.legacyData)
            },
            removeLegacyPlist: { _ in
                self.ledger.append("remove-plist")
                self.legacyData = nil
                return .success(())
            },
            mainAppStatus: { self.mainStatus },
            legacyStatus: { _ in self.legacyStatus },
            registerMainApp: {
                self.registerCalls += 1
                self.ledger.append("register")
                if let failure = self.registerFailure { return .failure(failure) }
                self.mainStatus = .enabled
                return .success(())
            },
            unregisterMainApp: {
                self.ledger.append("unregister")
                self.mainStatus = .notRegistered
                return .success(())
            },
            runCommand: { command in
                self.commands.append(command)
                if command.arguments.first == "print-disabled" {
                    return .success(LoginProcessReply(
                        exitCode: 0, standardOutput: self.disabledOverride, standardError: ""))
                }
                if command.arguments.first == "unload" {
                    self.ledger.append("unload")
                    self.backupFilesAtUnload =
                        (try? FileManager.default.contentsOfDirectory(atPath: self.backupDirectory.path)) ?? []
                }
                return .success(LoginProcessReply(exitCode: 0, standardOutput: "", standardError: ""))
            }
        )
    }
}

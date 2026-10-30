import Foundation
import XCTest

@testable import Echo

final class LaunchAtLoginTests: OfflineTestCase {
    private let on = LoginObservation(status: .enabled, backend: .mainApp)
    private let off = LoginObservation(status: .disabled, backend: .mainApp)

    func testMissingPreferenceDefaultsOnceOnlyAfterReadyAndSuccessfulSave() throws {
        var policy = LoginPolicy()
        XCTAssertEqual(policy.loadPreference(.success(nil)), [])
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: false), [])
        let request = try savingRequest(policy.setupReadinessChanged(isComplete: true))
        XCTAssertTrue(request.enabled)
        XCTAssertEqual(policy.desired, true)
        XCTAssertNil(policy.persistedDesired)
        XCTAssertEqual(policy.pending, .saving(request))
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        XCTAssertEqual(policy.refresh(), [])
        XCTAssertEqual(policy.completePersistence(request, result: .success(())), [.reconcile(request)])
        XCTAssertEqual(policy.persistedDesired, true)
        XCTAssertNil(policy.observed)
        XCTAssertEqual(policy.completeOperation(request, result: .success(on)), [])
        XCTAssertEqual(policy.observed, on)
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: false), [])
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        let disable = try savingRequest(policy.requestEnabled(false))
        XCTAssertEqual(policy.completePersistence(disable, result: .success(())), [.reconcile(disable)])
        XCTAssertEqual(policy.completeOperation(disable, result: .success(off)), [])
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: false), [])
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.persistedDesired, false)
    }

    func testReadyBeforePreferenceLoadWaitsAndFailedLoadWithQueuedOffCanRetry() throws {
        var policy = LoginPolicy()
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        XCTAssertNil(policy.pending)
        _ = policy.begin()
        XCTAssertEqual(policy.requestEnabled(false), [])
        let failure = LoginFailure(operation: .loadPreference, reason: "Cannot read existing preferences")
        XCTAssertEqual(policy.loadPreference(.failure(failure)), [])
        XCTAssertNil(policy.pending)
        XCTAssertEqual(policy.retry(), [.loadPreference])
        XCTAssertEqual(policy.retry(), [])
        let off = try savingRequest(policy.loadPreference(.success(nil)))
        XCTAssertFalse(off.enabled)
        XCTAssertTrue(policy.defaultAttempted)
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        XCTAssertEqual(policy.completePersistence(off, result: .success(())), [.reconcile(off)])
    }

    func testReadyBeforeLoadResolvesMissingDefaultButNeverStoredOff() throws {
        var missing = LoginPolicy()
        _ = missing.setupReadinessChanged(isComplete: true)
        let request = try savingRequest(missing.loadPreference(.success(nil)))
        XCTAssertTrue(request.enabled)
        XCTAssertNil(missing.persistedDesired)
        XCTAssertEqual(missing.pending, .saving(request))

        var storedOff = LoginPolicy()
        _ = storedOff.setupReadinessChanged(isComplete: true)
        XCTAssertEqual(storedOff.loadPreference(.success(false)), [])
        XCTAssertEqual(storedOff.desired, false)
        XCTAssertEqual(storedOff.persistedDesired, false)
        XCTAssertNil(storedOff.pending)
    }

    func testFailedDefaultSaveNeverRegistersAndRequiresExplicitRetry() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(nil))
        let request = try savingRequest(policy.setupReadinessChanged(isComplete: true))
        let failure = LoginFailure(operation: .persistPreference, reason: "disk is read-only")
        let effects = policy.completePersistence(request, result: .failure(failure))
        let query = try XCTUnwrap(policy.query)
        XCTAssertEqual(effects, [.query(query)], "Failed persistence can only refresh, never register")
        XCTAssertEqual(policy.failure?.reason, "disk is read-only")
        XCTAssertNil(policy.persistedDesired)
        XCTAssertNil(policy.pending)
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        let retry = try savingRequest(policy.retry())
        XCTAssertNotEqual(request.id, retry.id)
        XCTAssertGreaterThan(retry.revision, request.revision)
        XCTAssertEqual(policy.completePersistence(retry, result: .success(())), [.reconcile(retry)])
    }

    func testQueuedOffPersistenceFailureRefreshesActualStateWithoutPublishingRetiredEnable() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(false))
        let enable = try savingRequest(policy.requestEnabled(true))
        _ = policy.completePersistence(enable, result: .success(()))
        _ = policy.requestEnabled(false)
        let disable = try savingRequest(policy.completeOperation(enable, result: .success(on)))
        XCTAssertNil(policy.observed)
        let failure = LoginFailure(operation: .persistPreference, reason: "cannot save Off")
        let effects = policy.completePersistence(disable, result: .failure(failure))
        let query = try XCTUnwrap(policy.query)
        XCTAssertEqual(effects, [.query(query)])
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.persistedDesired, true)
        _ = policy.completeRefresh(query, result: .success(on))
        XCTAssertEqual(policy.observed, on)
        XCTAssertEqual(policy.failure?.lastObserved, on)
        XCTAssertEqual(policy.failure?.reason, "cannot save Off")
        XCTAssertNil(policy.pending)
    }

    func testExplicitOffBeforeReadyPermanentlySuppressesDefault() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(nil))
        let request = try savingRequest(policy.requestEnabled(false))
        XCTAssertFalse(request.enabled)
        XCTAssertEqual(policy.completePersistence(request, result: .success(())), [.reconcile(request)])
        _ = policy.completeOperation(request, result: .success(off))
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.persistedDesired, false)
    }

    func testOffDuringDefaultSaveSkipsObsoleteEnable() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(nil))
        let enable = try savingRequest(policy.setupReadinessChanged(isComplete: true))
        XCTAssertEqual(policy.requestEnabled(false), [])
        let disable = try savingRequest(policy.completePersistence(enable, result: .success(())))
        XCTAssertFalse(disable.enabled)
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.pending, .saving(disable))
        XCTAssertEqual(policy.completePersistence(enable, result: .success(())), [])
        XCTAssertEqual(policy.completePersistence(disable, result: .success(())), [.reconcile(disable)])
        _ = policy.completeOperation(disable, result: .success(off))
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
    }

    func testOneOutstandingOperationCoalescesLatestRequestAndRejectsOldCompletion() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(false))
        let enable = try savingRequest(policy.requestEnabled(true))
        XCTAssertEqual(policy.completePersistence(enable, result: .success(())), [.reconcile(enable)])
        XCTAssertEqual(policy.requestEnabled(false), [])
        XCTAssertEqual(policy.requestEnabled(true), [])
        XCTAssertEqual(policy.requestEnabled(false), [])
        XCTAssertEqual(policy.requestEnabled(false), [])
        XCTAssertEqual(policy.pending, .reconciling(enable))
        XCTAssertEqual(policy.refresh(), [])
        let disable = try savingRequest(policy.completeOperation(enable, result: .success(on)))
        XCTAssertFalse(disable.enabled)
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.pending, .saving(disable))
        XCTAssertNil(policy.observed, "An obsolete enable completion cannot paint On after a newer Off")
        XCTAssertNil(policy.failure)
        XCTAssertEqual(policy.completePersistence(disable, result: .success(())), [.reconcile(disable)])
        _ = policy.completeOperation(disable, result: .success(off))
        let settled = policy
        XCTAssertEqual(policy.completeOperation(enable, result: .success(on)), [])
        XCTAssertEqual(policy, settled)
        XCTAssertEqual(policy.observed, off)
        XCTAssertEqual(policy.persistedDesired, false)
    }

    func testSupersededFailuresDrainOnlyLatestRequestWithoutPublishingRetiredState() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(nil))
        let first = try savingRequest(policy.requestEnabled(true))
        _ = policy.requestEnabled(false)
        let next = try savingRequest(policy.completePersistence(first, result: .failure(
            LoginFailure(operation: .persistPreference, reason: "old save failed"))))
        XCTAssertFalse(next.enabled)
        XCTAssertNil(policy.failure)
        XCTAssertNil(policy.persistedDesired)
        _ = policy.completePersistence(next, result: .success(()))
        _ = policy.requestEnabled(true)
        let latest = try savingRequest(policy.completeOperation(next, result: .failure(
            LoginFailure(operation: .disable, reason: "old disable failed", lastObserved: off))))
        XCTAssertTrue(latest.enabled)
        XCTAssertNil(policy.failure)
        XCTAssertNil(policy.observed)
        XCTAssertEqual(policy.desired, true)
        XCTAssertEqual(policy.completeOperation(next, result: .success(off)), [])
        XCTAssertEqual(policy.pending, .saving(latest))
    }

    func testStoredPreferenceDoesNotCountermandOSDisableOrApprovalOnRefresh() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(true))
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        for observation in [off, LoginObservation(status: .requiresApproval, backend: .mainApp)] {
            let effects = policy.refresh()
            let request = try XCTUnwrap(policy.query)
            XCTAssertEqual(effects, [.query(request)])
            XCTAssertEqual(policy.refresh(), [])
            XCTAssertEqual(policy.completeRefresh(request, result: .success(observation)), [])
            XCTAssertEqual(policy.observed, observation)
            XCTAssertEqual(policy.desired, true)
            XCTAssertNil(policy.pending)
            XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        }
    }

    func testOldReadOnlyRefreshCannotOverrideNewOffOrNewerQuery() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(true))
        _ = policy.refresh()
        let old = try XCTUnwrap(policy.query)
        let disable = try savingRequest(policy.requestEnabled(false))
        XCTAssertEqual(policy.completeRefresh(old, result: .success(on)), [])
        XCTAssertNil(policy.observed)
        _ = policy.completePersistence(disable, result: .success(()))
        _ = policy.completeOperation(disable, result: .success(off))
        _ = policy.refresh()
        let latest = try XCTUnwrap(policy.query)
        XCTAssertEqual(policy.completeRefresh(old, result: .success(on)), [])
        XCTAssertEqual(policy.query, latest)
        _ = policy.completeRefresh(latest, result: .success(off))
        XCTAssertEqual(policy.observed, off)
        XCTAssertEqual(policy.desired, false)
    }

    func testUnreadablePreferenceBlocksDefaultAndUserChoiceUntilLoadSucceeds() throws {
        var policy = LoginPolicy()
        let startup = policy.begin()
        XCTAssertEqual(startup.first, .loadPreference)
        XCTAssertEqual(policy.begin(), [])
        _ = policy.setupReadinessChanged(isComplete: true)
        let failure = LoginFailure(operation: .loadPreference, reason: "Existing JSON is invalid")
        XCTAssertEqual(policy.loadPreference(.failure(failure)), [])
        XCTAssertEqual(policy.failure?.reason, failure.reason)
        XCTAssertFalse(policy.preferenceLoaded)
        XCTAssertEqual(policy.requestEnabled(false), [])
        XCTAssertNil(policy.pending)
        XCTAssertEqual(policy.loadPreference(.success(true)).count, 1)
        let request = try XCTUnwrap(policy.pending?.request)
        XCTAssertFalse(request.enabled)
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.persistedDesired, true)
    }

    func testFailedUnregisterPreservesSavedOffAndLastObservedOn() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(true))
        let disable = try savingRequest(policy.requestEnabled(false))
        _ = policy.completePersistence(disable, result: .success(()))
        let failure = LoginFailure(operation: .disable, reason: "Operation not permitted", lastObserved: on)
        XCTAssertEqual(policy.completeOperation(disable, result: .failure(failure)), [])
        XCTAssertEqual(policy.desired, false)
        XCTAssertEqual(policy.persistedDesired, false)
        XCTAssertEqual(policy.observed, on)
        XCTAssertEqual(policy.failure, failure)
        XCTAssertEqual(policy.setupReadinessChanged(isComplete: true), [])
        _ = policy.refresh()
        let refresh = try XCTUnwrap(policy.query)
        XCTAssertEqual(policy.completeRefresh(refresh, result: .success(on)), [])
        XCTAssertEqual(policy.observed, on)
        XCTAssertEqual(policy.failure, failure, "A read-only refresh must not hide an unresolved failed disable")
        XCTAssertEqual(policy.desired, false)
        let retry = try savingRequest(policy.retry())
        XCTAssertFalse(retry.enabled)
    }

    func testRefreshFailureRetainsLastObservationAndNonsecretReason() throws {
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(false))
        _ = policy.refresh()
        let first = try XCTUnwrap(policy.query)
        _ = policy.completeRefresh(first, result: .success(on))
        _ = policy.refresh()
        let second = try XCTUnwrap(policy.query)
        let failure = LoginFailure(operation: .refresh, reason: "launch agent is unreadable")
        _ = policy.completeRefresh(second, result: .failure(failure))
        XCTAssertEqual(policy.observed, on)
        XCTAssertEqual(policy.failure?.lastObserved, on)
        XCTAssertEqual(policy.failure?.reason, failure.reason)
    }

    func testOwnedLegacyPlistBuilderRoundTripsEscapedTargetAndRejectsUnsafeEntries() throws {
        let target = URL(fileURLWithPath: "/Applications/Echo & Copy.app")
        let data = try LegacyLoginItem(bundleURL: target, disabled: false).plistData().get()
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("&amp;"))
        let parsed = try LegacyLoginItem.parse(data, isVerifiedBundle: { $0 == target }).get()
        XCTAssertEqual(parsed, LegacyLoginItem(bundleURL: target, disabled: false))
        let decoded = try PropertyListSerialization.propertyList(from: data, format: nil)
        let dictionary = try XCTUnwrap(decoded as? [String: Any])
        XCTAssertEqual(dictionary["Label"] as? String, "com.echo.app")
        XCTAssertEqual(dictionary["ProgramArguments"] as? [String], ["/usr/bin/open", target.path])
        XCTAssertEqual(dictionary["RunAtLoad"] as? Bool, true)
        XCTAssertEqual(dictionary["KeepAlive"] as? Bool, false)

        let changes: [[String: Any]] = [
            ["Label": "com.someone.else"],
            ["ProgramArguments": ["/bin/sh", target.path]],
            ["ProgramArguments": ["/usr/bin/open", target.path, "--args", "unexpected"]],
            ["Program": "/bin/sh"],
            ["RunAtLoad": false],
            ["KeepAlive": true],
            ["Disabled": "not-a-boolean"],
        ]
        for changes in changes {
            let changed = dictionary.merging(changes) { _, new in new }
            let foreign = try PropertyListSerialization.data(fromPropertyList: changed, format: .xml, options: 0)
            XCTAssertThrowsError(try LegacyLoginItem.parse(foreign, isVerifiedBundle: { $0 == target }).get())
        }
        XCTAssertThrowsError(try LegacyLoginItem.parse(data, isVerifiedBundle: { _ in false }).get())
        XCTAssertThrowsError(try LegacyLoginItem.parse(Data("not a plist".utf8), isVerifiedBundle: { _ in true }).get())
    }

    func testBundleIdentityRequiresInstalledAppIdentityAndContainedExecutable() {
        let app = URL(fileURLWithPath: "/Applications/Echo.app")
        XCTAssertTrue(EchoLoginBundle.isVerified(bundleInfo(app), at: app))
        let build = URL(fileURLWithPath: "/project/.build/debug/Echo.app")
        let bare = URL(fileURLWithPath: "/project/.build/debug/Echo")
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(build), at: build))
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(bare), at: bare))
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(app, identifier: "foreign.app"), at: app))
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(app, packageType: "BNDL"), at: app))
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(app, executableName: "Other"), at: app))
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(app, isExecutable: false), at: app))
        XCTAssertFalse(EchoLoginBundle.isVerified(
            bundleInfo(app, executableURL: URL(fileURLWithPath: "/outside/Echo")), at: app
        ))
        XCTAssertFalse(EchoLoginBundle.isVerified(bundleInfo(app), at: URL(fileURLWithPath: "/other/Echo.app")))
    }

    func testLaunchctlBuildersUseFixedExecutableAndSingleLiteralPathArgument() throws {
        let path = URL(fileURLWithPath: "/fixture with spaces/com.echo.app.plist")
        XCTAssertEqual(LoginCommand.legacySetEnabled(true, plistURL: path), LoginCommand(
            executableURL: URL(fileURLWithPath: "/bin/launchctl"), arguments: ["load", "-w", path.path]
        ))
        XCTAssertEqual(LoginCommand.legacySetEnabled(false, plistURL: path).arguments, ["unload", "-w", path.path])
    }

    @MainActor
    func testBarePackageAdapterIsUnavailableWithoutTouchingServiceOrFilesystem() async throws {
        let fake = LoginAdapterFake()
        fake.currentBundleURL = URL(fileURLWithPath: "/project/.build/debug/Echo")
        let adapter = fake.makeAdapter()
        let result = await adapter.status()
        XCTAssertEqual(try result.get(), LoginObservation(
            status: .unavailable("Available from an installed Echo app"), backend: nil
        ))
        let enabled = await adapter.setEnabled(true)
        XCTAssertThrowsError(try enabled.get())
        XCTAssertEqual(fake.ledger, [])
    }

    @MainActor
    func testMainAppAdapterQueriesAndReallyRegistersUnregistersThroughInjectedService() async throws {
        let fake = LoginAdapterFake()
        let adapter = fake.makeAdapter()
        let initial = await adapter.status()
        XCTAssertEqual(try initial.get().status, .disabled)
        let enabled = await adapter.setEnabled(true)
        XCTAssertEqual(try enabled.get().status, .enabled)
        let disabled = await adapter.setEnabled(false)
        XCTAssertEqual(try disabled.get().status, .disabled)
        XCTAssertEqual(fake.ledger.filter { ["register", "unregister"].contains($0) }, ["register", "unregister"])
        XCTAssertTrue(fake.commands.isEmpty)
        XCTAssertGreaterThanOrEqual(fake.ledger.filter { $0 == "main-status" }.count, 5)
    }

    @MainActor
    func testDefaultPersistenceThenRealAdapterAdoptsEnabledLegacyWithoutSecondRegistration() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled
        let adapter = fake.makeAdapter()
        var policy = LoginPolicy()
        _ = policy.loadPreference(.success(nil))
        XCTAssertNil(policy.desired, "OS registration never supplies a persisted preference")
        let request = try savingRequest(policy.setupReadinessChanged(isComplete: true))
        XCTAssertTrue(fake.ledger.isEmpty, "Persistence is a separate effect before any adapter interaction")
        XCTAssertEqual(policy.completePersistence(request, result: .success(())), [.reconcile(request)])
        let result = await adapter.setEnabled(request.enabled)
        XCTAssertEqual(policy.completeOperation(request, result: result), [])
        XCTAssertEqual(policy.persistedDesired, true)
        XCTAssertEqual(policy.observed, LoginObservation(status: .enabled, backend: .legacy(fake.plistURL)))
        XCTAssertTrue(fake.commands.isEmpty)
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testMainAppRefreshObservesExternalDisableAndApprovalWithoutMutating() async throws {
        let fake = LoginAdapterFake()
        let adapter = fake.makeAdapter()
        for status in [LoginServiceStatus.enabled, .notRegistered, .requiresApproval, .notFound] {
            fake.mainStatus = status
            let result = await adapter.status()
            XCTAssertEqual(try result.get().status, status.observation)
        }
        fake.mainStatus = .requiresApproval
        let result = await adapter.setEnabled(true)
        XCTAssertEqual(try result.get().status, .requiresApproval)
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testServiceFailuresRetainNativeReasonAndFreshActualStatus() async throws {
        let fake = LoginAdapterFake()
        fake.enableFailure = LoginSystemFailure("Registration denied by policy")
        let adapter = fake.makeAdapter()
        let enabled = await adapter.setEnabled(true)
        let enableError = try loginFailure(enabled)
        XCTAssertEqual(enableError.operation, .enable)
        XCTAssertEqual(enableError.reason, "Registration denied by policy")
        XCTAssertEqual(enableError.lastObserved?.status, .disabled)
        fake.mainStatus = .enabled
        fake.disableFailure = LoginSystemFailure("Unregister was not permitted")
        let disabled = await adapter.setEnabled(false)
        let disableError = try loginFailure(disabled)
        XCTAssertEqual(disableError.operation, .disable)
        XCTAssertEqual(disableError.reason, "Unregister was not permitted")
        XCTAssertEqual(disableError.lastObserved?.status, .enabled)
    }

    @MainActor
    func testSuccessfulServiceReturnWithoutObservedEnableIsNotFakeSuccess() async throws {
        let fake = LoginAdapterFake()
        fake.updateMainStatus = false
        let result = await fake.makeAdapter().setEnabled(true)
        let error = try loginFailure(result)
        XCTAssertEqual(error.lastObserved?.status, .disabled)
        XCTAssertTrue(error.reason.contains("did not confirm"))
        XCTAssertEqual(fake.ledger.filter { $0 == "register" }.count, 1)
    }

    @MainActor
    func testAlreadyRegisteredMainAppDoesNotRegisterTwiceAndSuccessfulDisableMustBeObserved() async throws {
        let fake = LoginAdapterFake()
        let adapter = fake.makeAdapter()
        for status in [LoginServiceStatus.enabled, .requiresApproval] {
            fake.mainStatus = status
            let result = await adapter.setEnabled(true)
            XCTAssertEqual(try result.get().status, status.observation)
        }
        XCTAssertFalse(fake.ledger.contains("register"))
        fake.mainStatus = .enabled
        fake.updateMainStatus = false
        let result = await adapter.setEnabled(false)
        let failure = try loginFailure(result)
        XCTAssertEqual(failure.operation, .disable)
        XCTAssertEqual(failure.lastObserved?.status, .enabled)
        XCTAssertTrue(failure.reason.contains("did not confirm"))
        XCTAssertEqual(fake.ledger.filter { $0 == "unregister" }.count, 1)
        XCTAssertTrue(fake.commands.isEmpty)
    }

    @MainActor
    func testOwnedLegacyAdapterUsesOnlyAdoptedBackendForEnableAndDurableDisable() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        let original = fake.legacyData
        let adapter = fake.makeAdapter()
        let initial = await adapter.status()
        XCTAssertEqual(try initial.get().status, .disabled, "A plist is not evidence of OS enablement")
        let enabled = await adapter.setEnabled(true)
        XCTAssertEqual(try enabled.get(), LoginObservation(status: .enabled, backend: .legacy(fake.plistURL)))
        let disabled = await adapter.setEnabled(false)
        XCTAssertEqual(try disabled.get().status, .disabled)
        XCTAssertEqual(fake.commands, [
            .legacySetEnabled(true, plistURL: fake.plistURL),
            .legacySetEnabled(false, plistURL: fake.plistURL),
        ])
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
        XCTAssertEqual(fake.legacyData, original, "Adoption does not overwrite or remove the plist")
    }

    @MainActor
    func testLegacyNativeApprovalAndDurableDisabledStateAreBothRequiredAndRefreshIsReadOnly() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: true).plistData().get()
        let original = fake.legacyData
        let adapter = fake.makeAdapter()
        for native in [LoginServiceStatus.requiresApproval, .enabled, .notRegistered, .notFound, .unknown] {
            fake.legacyNativeStatus = native
            let result = await adapter.status()
            let expected: LoginObservedStatus = native == .enabled || native == .requiresApproval ? .disabled : native.observation
            XCTAssertEqual(try result.get(), LoginObservation(status: expected, backend: .legacy(fake.plistURL)))
        }
        fake.launchDisabled = false
        fake.legacyNativeStatus = .requiresApproval
        let needsApproval = await adapter.status()
        XCTAssertEqual(try needsApproval.get().status, .requiresApproval, "An enabled override never grants native approval")
        fake.legacyNativeStatus = .enabled
        let enabled = await adapter.status()
        XCTAssertEqual(try enabled.get().status, .enabled)
        fake.launchDisabled = true
        let disabled = await adapter.status()
        XCTAssertEqual(try disabled.get().status, .disabled, "Native approval never overrides durable Off")
        XCTAssertEqual(fake.legacyData, original)
        XCTAssertTrue(fake.commands.isEmpty, "Refresh must not mutate login state")
        XCTAssertTrue(fake.readCommands.allSatisfy { $0 == .legacyStatus(userID: 501) })
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testLegacyCommandFailureRetainsProcessReasonAndObservedState() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled
        fake.mutationReply = LoginProcessReply(exitCode: 5, standardOutput: "", standardError: "Operation not permitted")
        let result = await fake.makeAdapter().setEnabled(false)
        let error = try loginFailure(result)
        XCTAssertEqual(error.operation, .disable)
        XCTAssertEqual(error.lastObserved?.status, .enabled)
        XCTAssertTrue(error.reason.contains("launchctl exited 5: Operation not permitted"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testLegacyProcessLaunchFailureAndSuccessfulExitWithoutNativeChangeRemainVisible() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.mutationFailure = LoginSystemFailure("Cannot start launchctl")
        let adapter = fake.makeAdapter()
        let launchFailed = await adapter.setEnabled(true)
        XCTAssertEqual(try loginFailure(launchFailed).reason, "Cannot start launchctl")
        XCTAssertEqual(try loginFailure(launchFailed).lastObserved?.status, .disabled)
        fake.mutationFailure = nil
        fake.mutationReply = LoginProcessReply(exitCode: 0, standardOutput: "", standardError: "")
        let notConfirmed = await adapter.setEnabled(true)
        XCTAssertTrue(try loginFailure(notConfirmed).reason.contains("did not confirm"))
        XCTAssertEqual(try loginFailure(notConfirmed).lastObserved?.status, .disabled)
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertEqual(fake.commands, Array(repeating: .legacySetEnabled(true, plistURL: fake.plistURL), count: 2))
    }

    @MainActor
    func testForeignMalformedOrUnverifiedLegacyEntryIsUntouchedAndNoFallbackIsCreated() async throws {
        for data in [Data("foreign file".utf8), try legacyDocument(label: "com.foreign.app"),
                     try legacyDocument(target: "/Applications/Foreign.app"),
                     try legacyDocument(extra: ["Program": "/bin/sh"])] {
            let fake = LoginAdapterFake()
            fake.legacyData = data
            let adapter = fake.makeAdapter()
            let status = await adapter.status()
            guard case .unavailable(let reason) = try status.get().status else {
                XCTFail("A foreign entry must be unavailable"); continue
            }
            XCTAssertTrue(reason.contains("Conflicting launch agent"))
            let enabled = await adapter.setEnabled(true)
            XCTAssertThrowsError(try enabled.get())
            XCTAssertEqual(fake.legacyData, data)
            XCTAssertTrue(fake.commands.isEmpty)
            XCTAssertFalse(fake.ledger.contains("register"))
            XCTAssertFalse(fake.ledger.contains("unregister"))
        }
    }

    @MainActor
    func testExistingMainAppAndLegacyConflictPrefersNativeAndRepairsOnToggle() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .enabled
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled
        let adapter = fake.makeAdapter()

        let observed = try await adapter.status().get()
        XCTAssertEqual(observed.status, .enabled)
        XCTAssertEqual(observed.backend, .mainApp, "the native service must win over the legacy leftover")

        let result = try await adapter.setEnabled(false).get()
        XCTAssertEqual(result.status, .disabled)
        XCTAssertEqual(result.backend, .mainApp)
        XCTAssertEqual(fake.commands, [.legacySetEnabled(false, plistURL: fake.plistURL)], "the loaded owned legacy agent is unloaded once")
        XCTAssertTrue(fake.ledger.contains("remove-plist"))
        XCTAssertTrue(fake.ledger.contains("unregister"))
        XCTAssertNil(fake.legacyData)
    }

    @MainActor
    func testExistingMainAppAndLegacyConflictRemovesUnloadedOwnedAgentWithoutUnloadCommand() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .enabled
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .notRegistered

        let result = try await fake.makeAdapter().setEnabled(false).get()
        XCTAssertEqual(result.status, .disabled)
        XCTAssertEqual(result.backend, .mainApp)
        XCTAssertTrue(fake.commands.isEmpty, "an already-unloaded agent needs no launchctl command")
        XCTAssertTrue(fake.ledger.contains("remove-plist"))
        XCTAssertTrue(fake.ledger.contains("unregister"))
        XCTAssertNil(fake.legacyData)
    }

    @MainActor
    func testDualBackendRepairAfterPriorAdoptionDoesNotStrandTheToggle() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .notRegistered
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled
        let adapter = fake.makeAdapter()

        // This process adopts the owned legacy agent first...
        let adopted = try await adapter.status().get()
        XCTAssertEqual(adopted.backend, .legacy(fake.plistURL))
        // ...then SMAppService.mainApp becomes registered externally.
        fake.mainStatus = .enabled

        let result = try await adapter.setEnabled(false).get()
        XCTAssertEqual(result.status, .disabled)
        XCTAssertEqual(result.backend, .mainApp)
        XCTAssertEqual(fake.commands, [.legacySetEnabled(false, plistURL: fake.plistURL)])
        XCTAssertNil(fake.legacyData, "the deliberate repair must clear the adopted-agent state")
        XCTAssertTrue(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testDualBackendEnableRepairRemovesOwnedAgentWithoutRegisteringDuplicate() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .enabled
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled

        let result = try await fake.makeAdapter().setEnabled(true).get()
        XCTAssertEqual(result.status, .enabled)
        XCTAssertEqual(result.backend, .mainApp)
        XCTAssertEqual(fake.commands, [.legacySetEnabled(false, plistURL: fake.plistURL)])
        XCTAssertFalse(fake.ledger.contains("register"), "already On: repairing the leftover must not re-register")
        XCTAssertNil(fake.legacyData)
    }

    @MainActor
    func testDualBackendRepairFailureLeavesNativeRegistrationUntouched() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .enabled
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled
        fake.mutationReply = LoginProcessReply(exitCode: 3, standardOutput: "", standardError: "Operation not permitted")
        let failure = try loginFailure(await fake.makeAdapter().setEnabled(false))
        XCTAssertTrue(failure.reason.contains("launchctl exited 3"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
        XCTAssertFalse(fake.ledger.contains("remove-plist"))
        XCTAssertNotNil(fake.legacyData)
    }

    @MainActor
    func testDualBackendRepairRemovalFailureSurfacesAndLeavesNativeUntouched() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .enabled
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .notRegistered
        fake.removeFailure = LoginSystemFailure("permission denied removing agent")
        let failure = try loginFailure(await fake.makeAdapter().setEnabled(false))
        XCTAssertTrue(failure.reason.contains("permission denied removing agent"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
        XCTAssertNotNil(fake.legacyData)
    }

    @MainActor
    func testForeignLegacyEntryIsUntouchedEvenWhenMainAppIsRegistered() async throws {
        let fake = LoginAdapterFake()
        fake.mainStatus = .enabled
        fake.legacyData = try legacyDocument(label: "com.foreign.app")
        let original = fake.legacyData

        let status = try await fake.makeAdapter().status().get()
        guard case .unavailable(let reason) = status.status else {
            return XCTFail("a foreign entry must stay unavailable")
        }
        XCTAssertTrue(reason.contains("Conflicting launch agent"))
        let failure = try loginFailure(await fake.makeAdapter().setEnabled(false))
        XCTAssertTrue(failure.reason.contains("Conflicting launch agent"))
        XCTAssertEqual(fake.legacyData, original, "foreign bytes must never be deleted")
        XCTAssertTrue(fake.commands.isEmpty)
        XCTAssertFalse(fake.ledger.contains("remove-plist"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testLegacyPlistSwappedAfterObservationIsNotMutated() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyDataOnLaterReads = try legacyDocument(label: "com.foreign.app")
        let failure = try loginFailure(await fake.makeAdapter().setEnabled(false))
        XCTAssertTrue(failure.reason.contains("not the Echo installer entry"))
        XCTAssertTrue(fake.commands.isEmpty, "a swapped plist must not be handed to launchctl")
    }

    func testSymlinkedInstallPathVerifiesBundleAfterNormalization() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("echo-symlink-\(UUID().uuidString)")
        let real = root.appendingPathComponent("Applications/Echo.app")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = root.appendingPathComponent("Echo Link.app")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        defer { try? FileManager.default.removeItem(at: root) }

        let info = LoginBundleInfo(
            bundleURL: real.resolvingSymlinksInPath(), identifier: "com.echo.app", packageType: "APPL",
            executableName: "Echo", executableURL: real.appendingPathComponent("Contents/MacOS/Echo"), isExecutable: true
        )
        XCTAssertTrue(EchoLoginBundle.isVerified(info, at: link))
    }

    @MainActor
    func testNativeLegacyServiceWithoutOwnedPlistCannotCreateSecondBackend() async throws {
        for status in [LoginServiceStatus.enabled, .requiresApproval, .unknown] {
            let fake = LoginAdapterFake()
            fake.legacyNativeStatus = status
            let result = await fake.makeAdapter().setEnabled(true)
            let error = try loginFailure(result)
            XCTAssertTrue(error.reason.contains("without a verified Echo plist"))
            XCTAssertFalse(fake.ledger.contains("register"))
            XCTAssertFalse(fake.ledger.contains("unregister"))
            XCTAssertTrue(fake.commands.isEmpty)
            XCTAssertNil(fake.legacyData)
        }
    }

    @MainActor
    func testExplicitLegacyOffWritesLaunchdOverrideEvenWhenNativeIsNotRegistered() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        let original = fake.legacyData
        let result = await fake.makeAdapter().setEnabled(false)
        XCTAssertEqual(try result.get().status, .disabled)
        XCTAssertEqual(fake.commands, [.legacySetEnabled(false, plistURL: fake.plistURL)])
        XCTAssertEqual(fake.legacyData, original)
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertFalse(fake.ledger.contains("unregister"))
    }

    @MainActor
    func testMissingPreviouslyAdoptedLegacyNeverCreatesSecondBackend() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        let adapter = fake.makeAdapter()
        _ = await adapter.status()
        fake.legacyData = nil
        let result = await adapter.setEnabled(true)
        XCTAssertTrue(try loginFailure(result).reason.contains("no second login mechanism"))
        XCTAssertFalse(fake.ledger.contains("register"))
    }

    @MainActor
    func testUnreadableLegacyFileAndUnobservableNativeServiceDoNotFallBackToMainApp() async throws {
        let fake = LoginAdapterFake()
        fake.readFailure = LoginSystemFailure("Permission denied reading launch agent")
        let adapter = fake.makeAdapter()
        let unreadable = await adapter.setEnabled(true)
        XCTAssertEqual(try loginFailure(unreadable).reason, "Permission denied reading launch agent")
        fake.readFailure = nil
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .notFound
        let missingService = await adapter.setEnabled(true)
        XCTAssertTrue(try loginFailure(missingService).reason.contains("could not find"))
        XCTAssertFalse(fake.ledger.contains("register"))
        XCTAssertTrue(fake.commands.isEmpty)
    }

    func testDisabledOverrideParserAndReadOnlyCommandAreStrictAndLiteral() throws {
        XCTAssertEqual(LoginCommand.legacyStatus(userID: 501), LoginCommand(executableURL: URL(fileURLWithPath: "/bin/launchctl"), arguments: ["print-disabled", "gui/501"]))
        XCTAssertNil(try LegacyLoginItem.disabledOverride(in: "disabled services = {\n}").get())
        XCTAssertEqual(try LegacyLoginItem.disabledOverride(in: "disabled services = {\n  \"foreign.agent\" => true\n  \"com.echo.app\" => false\n}").get(), false)
        XCTAssertEqual(try LegacyLoginItem.disabledOverride(in: "disabled services = {\n  \"com.echo.app\" => true\n}").get(), true)
        for output in ["", "not found", "disabled services = {\n\"com.echo.app\" => maybe\n}", "disabled services = {\n\"com.echo.app\" => true\n\"com.echo.app\" => false\n}"] {
            XCTAssertThrowsError(try LegacyLoginItem.disabledOverride(in: output).get())
        }
    }

    @MainActor
    func testLegacyDurableOffRemainsOffWhileNativeApprovalStaysEnabled() async throws {
        let fake = LoginAdapterFake()
        fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        fake.legacyNativeStatus = .enabled
        fake.nativeAfterUnload = .enabled
        let adapter = fake.makeAdapter()
        let disabled = await adapter.setEnabled(false)
        XCTAssertEqual(try disabled.get().status, .disabled)
        XCTAssertEqual(fake.legacyNativeStatus, .enabled, "Native approval is independent of durable launchd override")
        XCTAssertEqual(fake.launchDisabled, true)
        let refreshed = await adapter.status()
        XCTAssertEqual(try refreshed.get().status, .disabled)
        let enabled = await adapter.setEnabled(true)
        XCTAssertEqual(try enabled.get().status, .enabled)
        XCTAssertEqual(fake.commands, [.legacySetEnabled(false, plistURL: fake.plistURL), .legacySetEnabled(true, plistURL: fake.plistURL)])
    }

    @MainActor
    func testLegacyReadOnlyQueryFailureNeverClaimsEnabledOrCreatesOtherBackend() async throws {
        for reply in [LoginProcessReply(exitCode: 5, standardOutput: "", standardError: "cannot query disabled services"), LoginProcessReply(exitCode: 0, standardOutput: "malformed output", standardError: "")] {
            let fake = LoginAdapterFake()
            fake.legacyData = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
            fake.legacyNativeStatus = .enabled
            fake.readReply = reply
            let result = await fake.makeAdapter().setEnabled(true)
            XCTAssertEqual(try loginFailure(result).operation, .enable)
            XCTAssertTrue(fake.commands.isEmpty)
            XCTAssertFalse(fake.ledger.contains("register"))
        }
    }

    @MainActor
    func testActualAdapterParsesInjectedExecutionTreeFixtureWithFakeFilesystemBoundary() async throws {
        let directory = try TestPaths.makeDirectory()
        XCTAssertEqual(directory.deletingLastPathComponent().standardizedFileURL, TestPaths.root.standardizedFileURL)
        defer { XCTAssertNoThrow(try FileManager.default.removeItem(at: directory)) }
        let fake = LoginAdapterFake()
        fake.plistURL = directory.appendingPathComponent("com.echo.app.plist")
        let data = try LegacyLoginItem(bundleURL: fake.installedBundleURL, disabled: false).plistData().get()
        try data.write(to: fake.plistURL)
        fake.legacyData = try Data(contentsOf: fake.plistURL)
        fake.legacyNativeStatus = .enabled
        let result = await fake.makeAdapter().status()
        XCTAssertEqual(try result.get().status, .enabled)
        XCTAssertEqual(try Data(contentsOf: fake.plistURL), data)
        XCTAssertTrue(fake.commands.isEmpty)
    }

    private func savingRequest(_ effects: [LoginEffect]) throws -> LoginRequest {
        XCTAssertEqual(effects.count, 1)
        return try XCTUnwrap(effects.compactMap { effect in
            if case .persistPreference(let request) = effect { return request }
            return nil
        }.first)
    }

    private func loginFailure(_ result: Result<LoginObservation, LoginFailure>) throws -> LoginFailure {
        if case .failure(let error) = result { return error }
        XCTFail("Expected a visible typed failure")
        throw LoginSystemFailure("Expected failure was absent")
    }

    private func legacyDocument(
        label: String = "com.echo.app", target: String = "/Applications/Echo.app", extra: [String: Any] = [:]
    ) throws -> Data {
        let document: [String: Any] = [
            "Label": label, "ProgramArguments": ["/usr/bin/open", target], "RunAtLoad": true, "KeepAlive": false,
        ]
        return try PropertyListSerialization.data(
            fromPropertyList: document.merging(extra) { _, new in new }, format: .xml, options: 0
        )
    }
}

private func bundleInfo(
    _ url: URL, identifier: String = "com.echo.app", packageType: String = "APPL",
    executableName: String = "Echo", executableURL: URL? = nil, isExecutable: Bool = true
) -> LoginBundleInfo {
    LoginBundleInfo(
        bundleURL: url, identifier: identifier, packageType: packageType,
        executableName: executableName,
        executableURL: executableURL ?? url.appendingPathComponent("Contents/MacOS/Echo"), isExecutable: isExecutable
    )
}

@MainActor
private final class LoginAdapterFake {
    let installedBundleURL = URL(fileURLWithPath: "/Applications/Echo.app")
    var currentBundleURL = URL(fileURLWithPath: "/Applications/Echo.app")
    var plistURL = URL(fileURLWithPath: "/injected/Library/LaunchAgents/com.echo.app.plist")
    var legacyData: Data?
    var readFailure: LoginSystemFailure?
    var mainStatus: LoginServiceStatus = .notRegistered
    var legacyNativeStatus: LoginServiceStatus = .notRegistered
    var enableFailure: LoginSystemFailure?
    var disableFailure: LoginSystemFailure?
    var mutationReply: LoginProcessReply?
    var mutationFailure: LoginSystemFailure?
    var updateMainStatus = true
    var launchDisabled: Bool?
    var nativeAfterUnload: LoginServiceStatus = .notRegistered
    var readReply: LoginProcessReply?
    var readCommands: [LoginCommand] = []
    var ledger: [String] = []
    var commands: [LoginCommand] = []
    var removeFailure: LoginSystemFailure?
    var legacyDataOnLaterReads: Data?
    private var legacyReadCount = 0

    func makeAdapter() -> LoginItemAdapter {
        LoginItemAdapter(legacyPlistURL: plistURL, dependencies: LoginAdapterDependencies(
            currentBundleURL: currentBundleURL,
            userID: 501,
            bundleInfo: { url in url == self.installedBundleURL ? bundleInfo(url) : nil },
            readLegacyPlist: { url in
                self.ledger.append("read-plist")
                XCTAssertEqual(url, self.plistURL)
                if let error = self.readFailure { return .failure(error) }
                self.legacyReadCount += 1
                if self.legacyReadCount > 1, let swapped = self.legacyDataOnLaterReads { return .success(swapped) }
                return .success(self.legacyData)
            },
            removeLegacyPlist: { url in
                self.ledger.append("remove-plist")
                XCTAssertEqual(url, self.plistURL)
                if let error = self.removeFailure { return .failure(error) }
                self.legacyData = nil
                return .success(())
            },
            mainAppStatus: { self.ledger.append("main-status"); return self.mainStatus },
            legacyStatus: { url in
                self.ledger.append("legacy-status")
                XCTAssertEqual(url, self.plistURL)
                return self.legacyNativeStatus
            },
            registerMainApp: {
                self.ledger.append("register")
                if let error = self.enableFailure { return .failure(error) }
                if self.updateMainStatus { self.mainStatus = .enabled }
                return .success(())
            },
            unregisterMainApp: {
                self.ledger.append("unregister")
                if let error = self.disableFailure { return .failure(error) }
                if self.updateMainStatus { self.mainStatus = .notRegistered }
                return .success(())
            },
            runCommand: { command in
                if command.arguments.first == "print-disabled" {
                    self.readCommands.append(command)
                    if let reply = self.readReply { return .success(reply) }
                    let entry = self.launchDisabled.map { "\"com.echo.app\" => \($0)\n" } ?? ""
                    return .success(LoginProcessReply(exitCode: 0, standardOutput: "disabled services = {\n\(entry)}", standardError: ""))
                }
                self.commands.append(command)
                if let failure = self.mutationFailure { return .failure(failure) }
                if let reply = self.mutationReply { return .success(reply) }
                switch command.arguments.first {
                case "load": self.launchDisabled = false; self.legacyNativeStatus = .enabled
                case "unload": self.launchDisabled = true; self.legacyNativeStatus = self.nativeAfterUnload
                default: return .failure(LoginSystemFailure("Unexpected fake command"))
                }
                return .success(LoginProcessReply(exitCode: 0, standardOutput: "", standardError: ""))
            }
        ))
    }
}

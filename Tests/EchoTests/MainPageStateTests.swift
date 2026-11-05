import Foundation
import XCTest

@testable import Echo

final class MainPageStateTests: OfflineTestCase {
    func testReadinessExhaustiveCapabilityTableDeduplicatesKeyboardOutput() {
        for bits in 0 ..< 128 {
            let enabled = { (bit: Int) in bits & (1 << bit) != 0 }
            let readiness = SetupReadiness(engineConfigured: enabled(0), microphoneGranted: enabled(1),
                accessibilityTrusted: enabled(2), postEventAccess: enabled(3), listenEventAccess: enabled(4),
                isMonitoring: enabled(5), monitoringIsPending: enabled(6))
            var expected: [SetupBlocker] = []
            if !enabled(0) { expected.append(.engine) }
            if !enabled(1) { expected.append(.microphone) }
            if !enabled(2) || !enabled(3) { expected.append(.keyboardOutput) }
            if !enabled(4) { expected.append(.inputMonitoring) }
            if !enabled(5) && !enabled(6) { expected.append(.hotkey) }
            XCTAssertEqual(readiness.blockers, expected, "bits=\(bits)")
            XCTAssertEqual(readiness.remainingSteps, Set(expected).count)
            XCTAssertEqual(readiness.isSetupComplete, expected.isEmpty && !enabled(6))
        }
    }

    func testGuidanceSingularPluralReadyAndPending() {
        let ready = SetupReadiness(engineConfigured: true, microphoneGranted: true, accessibilityTrusted: true,
            postEventAccess: true, listenEventAccess: true, isMonitoring: true, monitoringIsPending: false)
        XCTAssertTrue(ready.guidance.contains("Ready — hold right Option"))
        let one = SetupReadiness(engineConfigured: false, microphoneGranted: true, accessibilityTrusted: true,
            postEventAccess: true, listenEventAccess: true, isMonitoring: true, monitoringIsPending: false)
        XCTAssertEqual(one.guidance, "1 step left")
        let blocked = SetupReadiness(engineConfigured: false, microphoneGranted: false, accessibilityTrusted: false,
            postEventAccess: false, listenEventAccess: false, isMonitoring: false, monitoringIsPending: false)
        XCTAssertEqual(blocked.guidance, "5 steps left")
        let pending = SetupReadiness(engineConfigured: true, microphoneGranted: true, accessibilityTrusted: true,
            postEventAccess: true, listenEventAccess: true, isMonitoring: false, monitoringIsPending: true)
        XCTAssertFalse(pending.isSetupComplete)
        XCTAssertEqual(pending.remainingSteps, 0, "Pending start is checking, not a settled hotkey failure")
        XCTAssertEqual(pending.guidance, "Checking hotkey availability…")
    }

    func testChecklistDoesNotBanExistingMonitoringOrPollClipboardFallback() {
        var state = AppState()
        let effects = AppReducer.reduce(state: &state, event: .refreshEnvironment(config: AppConfig(apiKey: "key"),
            microphonePermission: .granted, accessibilityTrusted: false, postEventAccess: false,
            inputMonitoring: .unknown, isMonitoring: false, backendDescription: "none", runtimeOverride: nil))
        XCTAssertEqual(effects, [.startMonitoring])
        XCTAssertTrue(state.setupReadiness.isChecking)
        XCTAssertFalse(state.setupReadiness.isSetupComplete)
        _ = AppReducer.reduce(state: &state, event: .monitoringUpdated(isMonitoring: false, backendDescription: "none"))
        XCTAssertFalse(state.setupReadiness.isChecking)
        XCTAssertTrue(state.setupReadiness.blockers.contains(.hotkey))
        _ = AppReducer.reduce(state: &state, event: .monitoringUpdated(isMonitoring: true, backendDescription: "poll"))
        XCTAssertEqual(state.hotkeyBackendDescription, "poll")
        XCTAssertFalse(state.setupReadiness.blockers.contains(.hotkey))
        XCTAssertTrue(state.setupReadiness.blockers.contains(.keyboardOutput))
        XCTAssertTrue(state.setupReadiness.blockers.contains(.inputMonitoring))
    }

    func testDraftNormalizationIsExplicitAndFailedSaveKeepsSavedRuntime() {
        var state = AppState()
        let saved = AppConfig(provider: .gemini, apiKey: "sibling", geminiProject: "old")
        _ = AppReducer.reduce(state: &state, event: .providerSettingsSaved(.success(saved)))
        var draft = state.setup.draft
        draft.project = " new-project \n"
        draft.location = "  "
        draft.model = "\n"
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(draft))
        XCTAssertTrue(state.setup.isDirty)
        XCTAssertFalse(state.setup.canTest)
        let normalized = draft.config(preserving: saved, normalize: true)
        XCTAssertEqual(normalized.geminiProject, "new-project")
        XCTAssertEqual(normalized.geminiLocation, "global")
        XCTAssertEqual(normalized.geminiModel, "gemini-3.5-flash")
        XCTAssertEqual(normalized.apiKey, "sibling")
        _ = AppReducer.reduce(state: &state, event: .providerSettingsSaved(.failure(.writeFailed)))
        XCTAssertEqual(state.config, saved)
        XCTAssertEqual(state.setup.saved, saved)
        XCTAssertEqual(state.setup.saveFailure, .writeFailed)
        _ = AppReducer.reduce(state: &state, event: .providerSettingsSaved(.success(normalized)))
        XCTAssertFalse(state.setup.isDirty)
        XCTAssertEqual(state.setup.draft.project, "new-project")
        XCTAssertEqual(state.setup.connection, .untested)
    }

    func testOptionalLoginPreferenceBackwardDecodeAndAllSavesPreserveSiblings() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("config.json")
        XCTAssertNil(try AppConfig.loadLoginPreference(from: url).get())
        XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "original", model: "custom",
            endpoint: "https://custom.test/prefix/audio/transcriptions", geminiProject: "project", geminiLocation: "region",
            geminiModel: "vertex-custom"), to: url))
        XCTAssertNil(try AppConfig.loadLoginPreference(from: url).get())
        try AppConfig.save(launchAtLogin: false, to: url).get()
        XCTAssertTrue(AppConfig.save(apiKey: " changed ", to: url))
        XCTAssertTrue(AppConfig.save(provider: .gemini, to: url))
        XCTAssertTrue(AppConfig.save(geminiProject: "new", geminiLocation: "", geminiModel: "", to: url))
        XCTAssertEqual(try AppConfig.loadLoginPreference(from: url).get(), false)
        let config = try XCTUnwrap(AppConfig.loadForDisplay(from: url))
        XCTAssertEqual(config.apiKey, "changed")
        XCTAssertEqual(config.model, "custom")
        XCTAssertEqual(config.endpoint.absoluteString, "https://custom.test/prefix/audio/transcriptions")
        XCTAssertEqual(config.geminiProject, "new")
        XCTAssertEqual(config.geminiLocation, "global")
        try AppConfig.save(launchAtLogin: true, to: url).get()
        XCTAssertEqual(AppConfig.loadForDisplay(from: url), config)
    }

    func testMalformedExistingConfigIsNeverClobberedAndWriteFailureIsTyped() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("config.json")
        let malformed = Data("not json".utf8)
        try malformed.write(to: url)
        XCTAssertEqual(AppConfig.loadLoginPreference(from: url), .failure(.invalidExistingConfig))
        if case .failure(.invalidExistingConfig) = AppConfig.save(launchAtLogin: true, to: url) {} else { XCTFail("expected read failure") }
        XCTAssertFalse(AppConfig.save(apiKey: "replacement", to: url))
        XCTAssertFalse(AppConfig.save(provider: .gemini, to: url))
        XCTAssertFalse(AppConfig.save(geminiProject: "p", geminiLocation: "", geminiModel: "", to: url))
        XCTAssertEqual(try Data(contentsOf: url), malformed)
        let unavailable = url.appendingPathComponent("child.json")
        if case .failure(.writeFailed) = AppConfig.save(launchAtLogin: false, to: unavailable) {} else { XCTFail("expected write failure") }
    }

    func testTypedDraftSaveNormalizesOnlySelectedProviderAndReportsInvalidInput() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("config.json")
        XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "gemini", apiKey: "keep-key", model: "keep-model", geminiProject: "old", launchAtLogin: false), to: url))
        var draft = SetupDraft(config: AppConfig(provider: .gemini, apiKey: "unsaved-sibling", geminiProject: " new ", geminiLocation: " ", geminiModel: ""))
        let saved = try AppConfig.save(draft: draft, to: url).get()
        XCTAssertEqual(saved.apiKey, "keep-key")
        XCTAssertEqual(saved.model, "keep-model")
        XCTAssertEqual(saved.geminiProject, "new")
        XCTAssertEqual(saved.geminiLocation, "global")
        XCTAssertEqual(saved.geminiModel, "gemini-3.5-flash")
        XCTAssertEqual(try AppConfig.loadLoginPreference(from: url).get(), false)
        draft.project = " \n"
        XCTAssertEqual(AppConfig.save(draft: draft, to: url), .failure(.invalidProviderSettings))
        XCTAssertEqual(AppConfig.loadForDisplay(from: url), saved)
        draft.provider = .openai
        draft.apiKey = " new-key \n"
        let openai = try AppConfig.save(draft: draft, to: url).get()
        XCTAssertEqual(openai.apiKey, "new-key")
        XCTAssertEqual(openai.geminiProject, saved.geminiProject)
        XCTAssertEqual(try AppConfig.loadLoginPreference(from: url).get(), false)
    }

    func testMissingAndEmptyProviderCannotTestOrClaimConnected() {
        var setup = ProviderSetupState()
        XCTAssertFalse(setup.canTest)
        XCTAssertFalse(setup.isConnected)
        setup.observeSaved(AppConfig())
        XCTAssertFalse(setup.canTest)
        XCTAssertNil(setup.beginTest())
        setup.savedSettings(.success(AppConfig(provider: .gemini)))
        XCTAssertFalse(setup.canTest)
    }

    func testBusySaveInvalidatesConnectionImmediatelyButDefersControllerReplacementUntilIdle() {
        var state = AppState()
        let oldConfig = AppConfig(apiKey: "old")
        let newConfig = AppConfig(provider: .gemini, geminiProject: "new-project")
        _ = AppReducer.reduce(state: &state, event: .providerSettingsSaved(.success(oldConfig)))
        let generation = UUID(), session = UUID()
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(generation))
        func update(_ sequence: UInt64, _ phase: DictationPhase) -> DictationUpdate {
            DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: sequence, phase: phase,
                elapsedSeconds: 1, normalizedLevel: nil, engineLabel: oldConfig.engineLabel, outcome: nil)
        }
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(update(1, .recording)))
        _ = AppReducer.reduce(state: &state, event: .providerSettingsSaved(.success(newConfig)))
        XCTAssertEqual(state.config, newConfig)
        XCTAssertEqual(state.setup.connection, .untested)
        XCTAssertTrue(state.needsControllerReconfiguration)
        XCTAssertFalse(state.shouldReconfigureController)
        XCTAssertEqual(state.dictation.controllerGeneration, generation)
        XCTAssertEqual(state.dictation.latest?.engineLabel, oldConfig.engineLabel)
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(update(2, .transcribing)))
        XCTAssertFalse(state.shouldReconfigureController)
        _ = AppReducer.reduce(state: &state, event: .dictationUpdated(update(3, .idle)))
        XCTAssertTrue(state.shouldReconfigureController)
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(UUID()))
        XCTAssertFalse(state.needsControllerReconfiguration)
    }

    func testProjectionRejectsOldGenerationSequenceSessionAndPhaseRegression() {
        let generation = UUID(), session = UUID()
        var projection = DictationProjection()
        projection.replaceController(generation)
        func update(_ sequence: UInt64, _ phase: DictationPhase, sessionID: UUID = session, gen: UUID = generation) -> DictationUpdate {
            DictationUpdate(controllerGeneration: gen, sessionID: sessionID, sequence: sequence, phase: phase,
                elapsedSeconds: 1, normalizedLevel: 0.5, engineLabel: "pinned", outcome: nil)
        }
        projection.accept(update(1, .recording))
        projection.accept(update(2, .transcribing))
        projection.accept(update(3, .recording))
        projection.accept(update(9, .idle, gen: UUID()))
        XCTAssertEqual(projection.latest?.phase, .transcribing)
        let newSession = UUID()
        projection.accept(update(4, .recording, sessionID: newSession))
        projection.accept(update(3, .idle))
        projection.accept(update(2, .transcribing))
        XCTAssertEqual(projection.latest?.sessionID, newSession)
        XCTAssertEqual(projection.latest?.sequence, 4)
        for sequence in 5 ... 80 { projection.accept(update(UInt64(sequence), .recording, sessionID: newSession)) }
        XCTAssertEqual(projection.levels.count, 40)
        projection.accept(update(81, .transcribing, sessionID: newSession))
        projection.accept(update(82, .recording, sessionID: newSession))
        XCTAssertEqual(projection.latest?.sequence, 81)
        projection.accept(update(82, .idle, sessionID: newSession))
        projection.accept(update(83, .recording, sessionID: newSession))
        XCTAssertEqual(projection.latest?.phase, .idle)
        XCTAssertEqual(projection.latest?.sequence, 82)
    }

    func testProviderTestIsAdvisoryButMissingSavedSettingsStillBlocksSetup() {
        var state = AppState()
        state.config = AppConfig(apiKey: "fixture-key")
        state.microphonePermission = .granted
        state.accessibilityTrusted = true
        state.postEventAccess = true
        state.inputMonitoringAccess = .granted
        state.isMonitoring = true
        XCTAssertTrue(state.setupReadiness.isSetupComplete)
        XCTAssertFalse(state.setupReadiness.blockers.contains(.engine))
        state.setup.savedSettings(.success(AppConfig(provider: .gemini, geminiProject: "fixture-project")))
        XCTAssertFalse(state.setup.isConnected, "an untested provider never blocks setup or fakes a check")
        XCTAssertTrue(state.setupReadiness.isSetupComplete)
        state.config = nil
        XCTAssertTrue(state.setupReadiness.blockers.contains(.engine),
                      "missing saved provider settings still block setup")
    }

    func testRestoredReceiptOnlyAppliesToCleanMatchingSavedSettings() {
        let config = AppConfig(provider: .openai, apiKey: "fixture-key")
        let receipt = ConnectionReceipt(provider: .openai, model: config.selectedModel,
                                        testedAt: Date(timeIntervalSince1970: 99))
        var setup = ProviderSetupState()
        setup.observeSaved(config)
        setup.restoreConnection(receipt)
        XCTAssertEqual(setup.connection, .connected(receipt))
        XCTAssertTrue(setup.isConnected)

        var dirty = ProviderSetupState()
        dirty.observeSaved(config)
        var draft = dirty.draft
        draft.apiKey = "changed-fixture-key"
        dirty.edit(draft)
        dirty.restoreConnection(receipt)
        XCTAssertEqual(dirty.connection, .untested, "an edited draft never inherits a stale receipt")
        XCTAssertFalse(dirty.isConnected)

        var mismatched = ProviderSetupState()
        mismatched.observeSaved(config)
        mismatched.restoreConnection(ConnectionReceipt(provider: .gemini, model: "other", testedAt: Date()))
        XCTAssertEqual(mismatched.connection, .untested)
    }

    func testMainTabDefaultsToSetupAndTabEventsEmitNoEffects() {
        var state = AppState()
        XCTAssertEqual(state.selectedMainTab, .setup)
        XCTAssertEqual(state.history, HistoryProjection())
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .mainTabChanged(.history)), [])
        XCTAssertEqual(state.selectedMainTab, .history)
        XCTAssertEqual(state.history.entries, [])
        XCTAssertNil(state.history.statusText)
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .mainTabChanged(.setup)), [])
        XCTAssertEqual(state.selectedMainTab, .setup)
    }

    func testHistoryLoadedCopiesSnapshotProjectionAndClearsStatus() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let entries = [historyEntry("newest", at: 2), historyEntry("older", at: 1)]
        var state = AppState()
        state.history.statusText = "stale status"
        let effects = AppReducer.reduce(state: &state, event: .historyLoaded(
            TranscriptionHistorySnapshot(entries: entries, cap: 7, condition: .readable, fileURL: fileURL)))
        XCTAssertEqual(effects, [])
        XCTAssertEqual(state.history.entries, entries)
        XCTAssertEqual(state.history.cap, 7)
        XCTAssertEqual(state.history.condition, .readable)
        XCTAssertEqual(state.history.fileURL, fileURL)
        XCTAssertNil(state.history.statusText)
        XCTAssertEqual(state.selectedMainTab, .setup)

        let unreadable = AppReducer.reduce(state: &state, event: .historyLoaded(
            TranscriptionHistorySnapshot(entries: [], cap: 7, condition: .unreadable, fileURL: fileURL)))
        XCTAssertEqual(unreadable, [])
        XCTAssertEqual(state.history.condition, .unreadable)
        XCTAssertEqual(state.history.fileURL, fileURL)
        XCTAssertTrue(state.history.entries.isEmpty)
    }

    func testHistorySavedOutcomeInsertsFirstAndIgnoresDuplicateID() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let older = historyEntry("older", at: 1)
        let newest = historyEntry("newest", at: 2)
        let generation = UUID(), session = UUID()
        var state = AppState()
        _ = AppReducer.reduce(state: &state, event: .historyLoaded(
            TranscriptionHistorySnapshot(entries: [older], cap: 2, condition: .readable, fileURL: fileURL)))
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(generation))
        func dictation(_ sequence: UInt64, _ history: HistoryRecordOutcome) -> [AppEffect] {
            AppReducer.reduce(state: &state, event: .dictationUpdated(DictationUpdate(
                controllerGeneration: generation, sessionID: session, sequence: sequence, phase: .idle,
                elapsedSeconds: 1, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .inserted, history: history))))
        }
        XCTAssertEqual(dictation(1, .saved(newest)), [], "the dictation fold performs no I/O and emits no effects")
        XCTAssertEqual(state.history.entries.map(\.text), ["newest", "older"])
        _ = dictation(2, .saved(newest))
        XCTAssertEqual(state.history.entries.map(\.text), ["newest", "older"], "a duplicate id is ignored")
        _ = dictation(3, .saved(historyEntry("third", at: 3)))
        XCTAssertEqual(state.history.entries.map(\.text), ["third", "newest"], "the projection mirrors the store cap")
    }

    func testHistoryRecordFailuresKeepEntriesAndSurfaceStatus() {
        let entry = historyEntry("keep me", at: 1)
        let generation = UUID(), session = UUID()
        var state = AppState()
        state.history.entries = [entry]
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(generation))
        func dictation(_ sequence: UInt64, _ history: HistoryRecordOutcome) -> [AppEffect] {
            AppReducer.reduce(state: &state, event: .dictationUpdated(DictationUpdate(
                controllerGeneration: generation, sessionID: session, sequence: sequence, phase: .idle,
                elapsedSeconds: 1, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .notInserted(.postEventAccessMissing), history: history))))
        }
        XCTAssertEqual(dictation(1, .failed(.writeFailed)), [])
        XCTAssertEqual(state.history.entries, [entry])
        XCTAssertEqual(state.history.condition, .readable)
        XCTAssertEqual(state.history.statusText, HistoryStatusText.saveFailed(.writeFailed))
        _ = dictation(2, .failed(.unreadableExistingFile))
        XCTAssertEqual(state.history.entries, [entry], "a failed save never drops projected entries")
        XCTAssertEqual(state.history.condition, .unreadable)
        XCTAssertEqual(state.history.statusText, HistoryStatusText.saveFailed(.unreadableExistingFile))
    }

    func testDictationStatusCoversEveryTypedInsertionAndHistoryCombination() {
        let savedEntry = historyEntry("saved", at: 1)
        let generation = UUID(), session = UUID()
        func status(insertion: TextPaster.OutputResult, history: HistoryRecordOutcome) -> String? {
            var state = AppState()
            _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(generation))
            _ = AppReducer.reduce(state: &state, event: .dictationUpdated(DictationUpdate(
                controllerGeneration: generation, sessionID: session, sequence: 1, phase: .idle,
                elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: insertion, history: history))))
            return state.dictationStatus
        }

        let insertedSaved = status(insertion: .inserted, history: .saved(savedEntry))
        XCTAssertEqual(insertedSaved, "inserted at the cursor")
        XCTAssertFalse(insertedSaved?.contains("copied") == true)

        let insertedFailed = status(insertion: .inserted, history: .failed(.writeFailed))
        XCTAssertTrue(insertedFailed?.contains("inserted at the cursor") == true)
        XCTAssertTrue(insertedFailed?.contains("history save failed") == true)
        XCTAssertFalse(insertedFailed?.contains("saved") == true)
        XCTAssertFalse(insertedFailed?.contains("copied") == true)

        let missingPostEvent = status(insertion: .notInserted(.postEventAccessMissing), history: .saved(savedEntry))
        XCTAssertTrue(missingPostEvent?.contains("saved to history") == true)
        XCTAssertTrue(missingPostEvent?.contains("Accessibility/PostEvent") == true)
        XCTAssertFalse(missingPostEvent?.contains("copied") == true)

        let failedTyping = status(insertion: .notInserted(.typingFailed), history: .saved(savedEntry))
        XCTAssertTrue(failedTyping?.contains("saved to history") == true)
        XCTAssertTrue(failedTyping?.contains("couldn't type") == true)
        XCTAssertNotEqual(missingPostEvent, failedTyping, "each insertion reason has distinct guidance")

        let combined = status(insertion: .notInserted(.typingFailed), history: .failed(.unreadableExistingFile))
        XCTAssertTrue(combined?.contains("couldn't insert") == true)
        XCTAssertTrue(combined?.contains("typing at the cursor failed") == true)
        XCTAssertTrue(combined?.contains("history save failed") == true)
        XCTAssertTrue(combined?.contains("check the history file and log") == true)
        XCTAssertFalse(combined?.contains("saved to history") == true)
        XCTAssertFalse(combined?.contains("copied") == true)
        XCTAssertEqual(Set([insertedSaved, insertedFailed, missingPostEvent, failedTyping, combined]).count, 5)
    }

    func testHistoryClearAndCopyEventsEmitOnlyTypedEffectsAndStatus() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let entry = historyEntry("copy me", at: 1)
        var state = AppState()
        _ = AppReducer.reduce(state: &state, event: .historyLoaded(
            TranscriptionHistorySnapshot(entries: [entry], cap: 3, condition: .readable, fileURL: fileURL)))

        let clearRequest = AppReducer.reduce(state: &state, event: .historyClearRequested)
        XCTAssertEqual(clearRequest, [.clearHistory])
        XCTAssertEqual(state.history.entries, [entry], "requesting a clear performs no reducer-side change")
        let cleared = AppReducer.reduce(state: &state, event: .historyCleared(.success(()), completedAt: Date(timeIntervalSince1970: 2)))
        XCTAssertEqual(cleared, [])
        XCTAssertTrue(state.history.entries.isEmpty)
        XCTAssertEqual(state.history.condition, .readable)
        XCTAssertEqual(state.history.statusText, HistoryStatusText.cleared)

        let copyRequest = AppReducer.reduce(state: &state, event: .historyCopyRequested(entry))
        XCTAssertEqual(copyRequest, [.copyHistoryText(entry)])
        XCTAssertEqual(state.history.statusText, HistoryStatusText.cleared, "a request alone writes no status")
        let copySuccess = AppReducer.reduce(state: &state, event: .historyCopyCompleted(entry, true))
        XCTAssertEqual(copySuccess, [])
        XCTAssertEqual(state.history.statusText, HistoryStatusText.copySucceeded)
        _ = AppReducer.reduce(state: &state, event: .historyCopyCompleted(entry, false))
        XCTAssertEqual(state.history.statusText, HistoryStatusText.copyFailed)
    }

    func testHistoryClearFailureKeepsEntriesAndSetsTypedStatus() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let entry = historyEntry("keep me", at: 1)
        var state = AppState()
        _ = AppReducer.reduce(state: &state, event: .historyLoaded(
            TranscriptionHistorySnapshot(entries: [entry], cap: 3, condition: .readable, fileURL: fileURL)))
        let writeFailure = AppReducer.reduce(state: &state, event: .historyCleared(.failure(.writeFailed), completedAt: Date(timeIntervalSince1970: 2)))
        XCTAssertEqual(writeFailure, [])
        XCTAssertEqual(state.history.entries, [entry])
        XCTAssertEqual(state.history.condition, .readable)
        XCTAssertEqual(state.history.statusText, HistoryStatusText.clearFailed(.writeFailed))
        _ = AppReducer.reduce(state: &state, event: .historyCleared(.failure(.unreadableExistingFile), completedAt: Date(timeIntervalSince1970: 2)))
        XCTAssertEqual(state.history.entries, [entry])
        XCTAssertEqual(state.history.condition, .unreadable)
        XCTAssertEqual(state.history.statusText, HistoryStatusText.clearFailed(.unreadableExistingFile))
    }

    func testHistoryReducerEventsPerformNoIOAndNeverTouchTheStorePath() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let entry = historyEntry("reducer only", at: 1)
        var state = AppState()
        _ = AppReducer.reduce(state: &state, event: .historyLoaded(
            TranscriptionHistorySnapshot(entries: [entry], cap: 3, condition: .readable, fileURL: fileURL)))
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .mainTabChanged(.history)), [])
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .historyCopyRequested(entry)), [.copyHistoryText(entry)])
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .historyCopyCompleted(entry, true)), [])
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .historyClearRequested), [.clearHistory])
        XCTAssertEqual(AppReducer.reduce(state: &state, event: .historyCleared(.success(()), completedAt: Date(timeIntervalSince1970: 2))), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path), "history events perform no file I/O")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), [])
        XCTAssertEqual(state.history.fileURL, fileURL)
    }

    func testReadyGuidanceAndDictationStatusNameBoundShortcut() throws {
        let custom = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
        var state = AppState()
        state.setup.savedSettings(.success(AppConfig(provider: .openai, apiKey: "fixture-key",
                                                     dictationShortcut: .configured(custom))))
        state.config = AppConfig(provider: .openai, apiKey: "fixture-key", dictationShortcut: .configured(custom))
        state.microphonePermission = .granted
        state.accessibilityTrusted = true
        state.postEventAccess = true
        state.inputMonitoringAccess = .granted
        state.isMonitoring = true
        XCTAssertEqual(state.activeDictationShortcut, custom)
        XCTAssertEqual(state.setupReadiness.guidance,
                       "Ready — hold ⇧⌘D to dictate; release to transcribe and insert")
        XCTAssertEqual(state.dictationStatus, nil)

        let generation = UUID(), session = UUID()
        state.dictation.replaceController(generation)
        state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
            phase: .recording, elapsedSeconds: 1, normalizedLevel: nil, engineLabel: "fixture", outcome: nil))
        XCTAssertEqual(state.dictationStatus, "Recording — release ⇧⌘D to transcribe")
        state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
            phase: .idle, elapsedSeconds: 1, normalizedLevel: nil, engineLabel: "fixture", outcome: .shortHold))
        XCTAssertEqual(state.dictationStatus, "Hold ⇧⌘D slightly longer")
    }

    func testDefaultCopyMatchesBaseExceptDocumentedCaseFix() {
        let readiness = SetupReadiness(engineConfigured: true, microphoneGranted: true,
            accessibilityTrusted: true, postEventAccess: true, listenEventAccess: true,
            isMonitoring: true, monitoringIsPending: false)
        XCTAssertEqual(readiness.guidance, "Ready — hold right Option to dictate; release to transcribe and insert")
        let snapshot = AppRefreshSnapshot(hasConfig: true, microphonePermission: .granted,
            accessibilityTrusted: true, postEventAccess: true, inputMonitoringAccess: .granted,
            hotkeyDownCount: 0, hotkeyUpCount: 0, hotkeyBackendDescription: "eventTap,poll", isMonitoring: true)
        XCTAssertEqual(AppBehavior.runtimeText(for: snapshot, runtimeOverride: nil),
                       "Status: ready - hold right Option",
                       "the idle status line is the base copy with the documented case fix only")

        var state = AppState()
        state.setup.savedSettings(.success(AppConfig(provider: .openai, apiKey: "fixture-key")))
        state.config = AppConfig(provider: .openai, apiKey: "fixture-key")
        state.microphonePermission = .granted
        state.accessibilityTrusted = true
        state.postEventAccess = true
        state.inputMonitoringAccess = .granted
        state.isMonitoring = true
        XCTAssertEqual(state.savedDictationShortcut, .`default`)
        XCTAssertEqual(state.setupReadiness.guidance, readiness.guidance)
        let generation = UUID(), session = UUID()
        state.dictation.replaceController(generation)
        state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
            phase: .recording, elapsedSeconds: 1, normalizedLevel: nil, engineLabel: "fixture", outcome: nil))
        XCTAssertEqual(state.dictationStatus, "Recording — release right Option to transcribe")
        state.dictation.accept(DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 2,
            phase: .idle, elapsedSeconds: 1, normalizedLevel: nil, engineLabel: "fixture", outcome: .shortHold))
        XCTAssertEqual(state.dictationStatus, "Hold right Option slightly longer")
        XCTAssertEqual(HotkeyDiagnostics.text(binding: .rightOption, backend: "eventTap,poll",
            hasEventDrivenBackend: true), "PASS hotkey monitor start (event-driven backend active) · binding: right Option\n"
                + "INFO hotkey backend=eventTap,poll · binding: right Option\n"
                + "TIP hold right Option for 1s and click Refresh Status")
    }

    func testShortcutChangedReducerForcesOneRebuildAndObserversConfig() throws {
        let custom = try XCTUnwrap(DictationShortcut.key(modifiers: [.shift, .command], keyCode: 2, keyLabel: "D"))
        let updated = AppConfig(provider: .gemini, geminiProject: "fixture-project",
                                dictationShortcut: .configured(custom))
        let receipt = ConnectionReceipt(provider: .gemini, model: updated.selectedModel,
                                        testedAt: Date(timeIntervalSince1970: 42))
        var state = AppState()
        let authContext = UUID()
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(
            AppConfig(provider: .gemini, geminiProject: "fixture-project"), authContext: authContext))
        let request = try XCTUnwrap(state.setup.beginTest())
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(request.identity, .success(receipt)))
        XCTAssertTrue(state.setup.isConnected)
        let draftBefore = state.setup.draft
        let configRevision = state.setup.configRevision
        let authRevision = state.setup.authRevision
        // The runtime consumes the observation's rebuild request when it installs the controller.
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(UUID()))
        XCTAssertEqual(state.needsControllerReconfiguration, false)
        state.microphonePermission = .granted
        state.accessibilityTrusted = true
        state.isMonitoring = true

        XCTAssertEqual(AppReducer.reduce(state: &state, event: .dictationShortcutChanged(.success(updated))), [])
        XCTAssertTrue(state.setup.isConnected, "SR4-W01: the Gemini Connected receipt survives a shortcut save")
        XCTAssertEqual(state.setup.connection, .connected(receipt))
        XCTAssertEqual(state.setup.configRevision, configRevision)
        XCTAssertEqual(state.setup.authRevision, authRevision, "the Gemini authContext is not reset")
        XCTAssertEqual(state.setup.draft, draftBefore, "the saved draft is not rewritten")
        XCTAssertEqual(state.activeDictationShortcut, custom)
        XCTAssertTrue(state.needsControllerReconfiguration, "exactly one monitor rebuild is requested")
        XCTAssertNil(state.dictationShortcutFailure)
        XCTAssertEqual(state.runtimeText, "Status: ready - hold ⇧⌘D",
                       "updateDerivedTexts passes the effective binding to the idle status line")

        XCTAssertEqual(AppReducer.reduce(state: &state, event: .dictationShortcutChanged(.failure(.writeFailed))), [])
        XCTAssertEqual(state.dictationShortcutFailure, .writeFailed)
        XCTAssertEqual(state.activeDictationShortcut, custom, "a failed save keeps the observed binding")

        // M2-005/M2R3-001: the reducer leaves the unchanged-binding restart to the runtime, which
        // forces the capture-completion rebuild because the captured chord may still be held.
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(UUID()))
        XCTAssertFalse(state.needsControllerReconfiguration)
        _ = AppReducer.reduce(state: &state, event: .dictationShortcutChanged(.success(updated)))
        XCTAssertFalse(state.needsControllerReconfiguration,
                       "the reducer requests no restart for an unchanged binding")
        XCTAssertEqual(state.activeDictationShortcut, custom)

        // M2-003: a valid hand-edited shortcut observed by a refresh requests the rebuild that
        // keeps the installed monitor from lagging the projection.
        let handEdited = AppConfig(provider: .gemini, geminiProject: "fixture-project",
                                   dictationShortcut: .configured(try XCTUnwrap(
                                       DictationShortcut.key(modifiers: [.control], keyCode: 8, keyLabel: "C"))))
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(handEdited, authContext: authContext))
        XCTAssertTrue(state.needsControllerReconfiguration,
                      "an observed binding change reaches the installed monitor")
        XCTAssertEqual(state.setup.connection, .connected(receipt),
                       "the hand edit keeps the connection receipt")
        _ = AppReducer.reduce(state: &state, event: .dictationControllerChanged(UUID()))

        // The lossless seam also leaves an unsaved draft untouched (SR4-W01's other regression).
        var draft = state.setup.draft
        draft.project = "unsaved-project"
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(draft))
        XCTAssertTrue(state.setup.isDirty)
        _ = AppReducer.reduce(state: &state, event: .dictationShortcutChanged(.success(updated)))
        XCTAssertEqual(state.setup.draft.project, "unsaved-project")
        XCTAssertTrue(state.setup.isDirty)
        XCTAssertEqual(state.activeDictationShortcut, custom)
    }

    private func historyEntry(_ text: String, at seconds: TimeInterval) -> TranscriptionHistoryEntry {
        TranscriptionHistoryEntry(id: UUID(), recordedAt: Date(timeIntervalSince1970: seconds), text: text)
    }
}

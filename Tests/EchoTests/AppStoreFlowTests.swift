import Foundation
import XCTest

@testable import Echo

@MainActor
final class AppStoreFlowTests: XCTestCase {
    func testGivenConfigAndMicGrantedWhenRefreshThenEmitStartMonitoringEffect() {
        let store = AppStore()

        let effects = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                inputMonitoring: .granted,
                isMonitoring: false,
                backendDescription: "none",
                runtimeOverride: nil
            )
        )

        XCTAssertEqual(effects, [.startMonitoring])
    }

    func testGivenMonitoringAndConfigMissingWhenRefreshThenEmitStopMonitoringEffect() {
        let store = AppStore()

        let effects = store.send(
            .refreshEnvironment(
                config: nil,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                inputMonitoring: .granted,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: nil
            )
        )

        XCTAssertEqual(effects, [.stopMonitoring])
    }

    func testGivenReadyEnvironmentWhenMonitoringUpdatedThenRuntimeShowsReady() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                inputMonitoring: .granted,
                isMonitoring: false,
                backendDescription: "none",
                runtimeOverride: nil
            )
        )

        let effects = store.send(.monitoringUpdated(isMonitoring: true, backendDescription: "eventTap,poll"))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.runtimeText, "Status: ready - hold right Option")
    }

    func testGivenRuntimeOverrideWhenRefreshThenOverrideWins() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                inputMonitoring: .granted,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: "Status: transcribing..."
            )
        )

        XCTAssertEqual(store.state.runtimeText, "Status: transcribing...")
    }

    func testGivenRuntimeOverrideEventWhenSentThenTextUpdatesWithoutEffects() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                inputMonitoring: .granted,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: nil
            )
        )

        let effects = store.send(.runtimeOverrideUpdated("Status: transcribing..."))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.runtimeText, "Status: transcribing...")
    }

    func testGivenHotkeyEventsWhenObservedThenCountsAndFallbackTextUpdate() {
        let store = AppStore()

        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: false,
                postEventAccess: false,
                inputMonitoring: .unknown,
                isMonitoring: true,
                backendDescription: "poll",
                runtimeOverride: nil
            )
        )

        _ = store.send(.hotkeyDownObserved)
        _ = store.send(.hotkeyUpObserved)

        XCTAssertEqual(store.state.hotkeyDownCount, 1)
        XCTAssertEqual(store.state.hotkeyUpCount, 1)
        XCTAssertTrue(store.state.permissionText.contains("fallback active"))
        XCTAssertTrue(store.state.permissionText.contains("events down/up: 1/1"))
    }

    func testGivenMicrophoneRequestEventWhenSentThenEmitPermissionEffect() {
        let store = AppStore()

        let effects = store.send(.microphonePermissionRequestTapped)

        XCTAssertEqual(effects, [.requestMicrophonePermission])
    }

    func testGivenAccessibilityRequestEventWhenSentThenEmitPermissionEffect() {
        let store = AppStore()

        let effects = store.send(.accessibilityPermissionRequestTapped)

        XCTAssertEqual(effects, [.requestAccessibilityPermission])
    }

    func testGivenInputMonitoringRequestEventWhenSentThenEmitPermissionEffect() {
        let store = AppStore()

        let effects = store.send(.inputMonitoringPermissionRequestTapped)

        XCTAssertEqual(effects, [.requestInputMonitoringPermission])
    }

    /// T-009: the tri-state is stored transiently, the reducer stays pure (no new effect) and the
    /// readiness blocker follows the derived Boolean, not a separately stored flag.
    func testInputMonitoringRefreshStoresTriStateAndEmitsNoNewEffect() {
        let tapStore = AppStore()
        XCTAssertEqual(tapStore.send(.inputMonitoringPermissionRequestTapped), [.requestInputMonitoringPermission])

        for access in [InputMonitoringAccess.unknown, .denied, .granted] {
            let store = AppStore()
            let effects = store.send(
                .refreshEnvironment(
                    config: nil,
                    microphonePermission: .denied,
                    accessibilityTrusted: false,
                    postEventAccess: false,
                    inputMonitoring: access,
                    isMonitoring: false,
                    backendDescription: "none",
                    runtimeOverride: nil
                )
            )

            XCTAssertEqual(store.state.inputMonitoringAccess, access)
            XCTAssertEqual(store.state.listenEventAccess, access == .granted)
            XCTAssertEqual(store.state.setupReadiness.blockers.contains(.inputMonitoring), access != .granted)
            XCTAssertEqual(effects, [], "a refresh emits no new effect and persists nothing")
            XCTAssertEqual(store.state.permissionText.contains("input monitoring granted"), access == .granted)
        }
    }

    func testGivenDiagnosticsRequestedWhenSentThenEmitRunDiagnosticsEffect() {
        let store = AppStore()

        let effects = store.send(.diagnosticsRequested)

        XCTAssertEqual(effects, [.runDiagnostics])
    }

    func testGivenDiagnosticsCompletedWhenSentThenUpdateDiagnosticsAndRuntime() {
        let store = seededReadyStore()

        let effects = store.send(.diagnosticsCompleted("PASS diagnostics"))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.diagnosticsText, "PASS diagnostics")
        XCTAssertEqual(store.state.runtimeText, "Status: diagnostics completed")
    }

    func testGivenOutputTestRequestedWhenSentThenEmitPrepareEffect() {
        let store = AppStore()

        let effects = store.send(.outputTestRequested)

        XCTAssertEqual(effects, [.prepareOutputTest])
    }

    func testGivenOutputTestPreparedWhenSentThenUpdateStateAndEmitExecuteEffect() {
        let store = seededReadyStore()

        let effects = store.send(.outputTestPrepared(token: "echo-output-test-42", delaySeconds: 2.5))

        XCTAssertEqual(
            effects,
            [.executeOutputTest(token: "echo-output-test-42", delaySeconds: 2.5)]
        )
        XCTAssertEqual(store.state.runtimeText, "Status: output test scheduled - switch to target app now")
        XCTAssertTrue(store.state.diagnosticsText.contains("OUTPUT TEST scheduled token=echo-output-test-42"))
    }

    func testGivenOutputTestCompletedWhenSentThenUpdateDiagnosticsAndRuntime() {
        let store = seededReadyStore()
        let report = OutputTestReport(
            diagnosticsText: "OUTPUT TEST token=echo-output-test-42\nINFO method=unicode",
            method: "unicode"
        )

        let effects = store.send(.outputTestCompleted(report))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.diagnosticsText, report.diagnosticsText)
        XCTAssertEqual(store.state.runtimeText, "Status: output test ran (unicode)")
    }

    func testGivenNonEmptySelectionWhenSpeakRequestedThenEmitSpeakEffect() {
        let store = AppStore()

        let effects = store.send(.speakSelectionRequested("  Summarize this passage.  "))

        XCTAssertEqual(effects, [.speakSelection(text: "Summarize this passage.")])
    }

    func testGivenEmptySelectionWhenSpeakRequestedThenNoEffectAndStatusShown() {
        let store = seededReadyStore()

        let effects = store.send(.speakSelectionRequested("   \n "))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.runtimeText, "Status: nothing selected to speak")
    }

    func testGivenMainTabChangedWhenSentThenTabUpdatesWithoutEffects() {
        let store = AppStore()
        XCTAssertEqual(store.state.selectedMainTab, .setup)

        let effects = store.send(.mainTabChanged(.history))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.selectedMainTab, .history)
        XCTAssertEqual(store.state.runtimeText, "Status: starting...", "switching tabs changes no other state")
    }

    func testGivenHistoryLoadedWhenSentThenProjectionPopulatesWithoutEffects() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let store = AppStore()
        let entry = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 5), text: "loaded")

        let effects = store.send(.historyLoaded(
            TranscriptionHistorySnapshot(entries: [entry], cap: 4, condition: .readable, fileURL: fileURL)))

        XCTAssertEqual(effects, [])
        XCTAssertEqual(store.state.history.entries, [entry])
        XCTAssertEqual(store.state.history.cap, 4)
        XCTAssertEqual(store.state.history.condition, .readable)
        XCTAssertEqual(store.state.history.fileURL, fileURL)
        XCTAssertNil(store.state.history.statusText)

        // A real unreadable snapshot always carries no entries; keep that invariant explicit.
        let unreadableEffects = store.send(.historyLoaded(
            TranscriptionHistorySnapshot(entries: [], cap: 4, condition: .unreadable, fileURL: fileURL)))
        XCTAssertEqual(unreadableEffects, [])
        XCTAssertTrue(store.state.history.entries.isEmpty)
        XCTAssertEqual(store.state.history.condition, .unreadable)
        XCTAssertNil(store.state.history.statusText)
    }

    func testGivenHistoryClearRequestedWhenSentThenEmitsClearHistoryEffect() {
        let store = AppStore()

        let effects = store.send(.historyClearRequested)

        XCTAssertEqual(effects, [.clearHistory])
        XCTAssertTrue(store.state.history.entries.isEmpty)
    }

    func testGivenHistoryClearedWhenSentThenEntriesClearOrFailuresKeepThem() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("transcription-history.json")
        let entry = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 5), text: "kept")
        let store = AppStore()
        _ = store.send(.historyLoaded(
            TranscriptionHistorySnapshot(entries: [entry], cap: 4, condition: .readable, fileURL: fileURL)))

        let cleared = store.send(.historyCleared(.success(()), completedAt: Date(timeIntervalSince1970: 6)))
        XCTAssertEqual(cleared, [])
        XCTAssertTrue(store.state.history.entries.isEmpty)
        XCTAssertEqual(store.state.history.condition, .readable)
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.cleared)

        _ = store.send(.historyLoaded(
            TranscriptionHistorySnapshot(entries: [entry], cap: 4, condition: .readable, fileURL: fileURL)))
        let failed = store.send(.historyCleared(.failure(.writeFailed), completedAt: Date(timeIntervalSince1970: 6)))
        XCTAssertEqual(failed, [])
        XCTAssertEqual(store.state.history.entries, [entry])
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.clearFailed(.writeFailed))

        _ = store.send(.historyCleared(.failure(.unreadableExistingFile), completedAt: Date(timeIntervalSince1970: 6)))
        XCTAssertEqual(store.state.history.entries, [entry])
        XCTAssertEqual(store.state.history.condition, .unreadable)
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.clearFailed(.unreadableExistingFile))
    }

    func testGivenHistoryCopyEventsWhenSentThenExactTextEffectAndCompletionStatus() {
        let store = AppStore()
        let entry = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 5), text: "copy exactly this")

        let request = store.send(.historyCopyRequested(entry))
        XCTAssertEqual(request, [.copyHistoryText(entry)])
        XCTAssertNil(store.state.history.statusText, "the request alone writes no status")

        let success = store.send(.historyCopyCompleted(entry, true))
        XCTAssertEqual(success, [])
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.copySucceeded)

        _ = store.send(.historyCopyCompleted(entry, false))
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.copyFailed)
    }

    func testGivenDictationUpdatedWhenSentThenHistoryOutcomeFoldsWithoutEffects() {
        let store = AppStore()
        let generation = UUID(), session = UUID()
        let older = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 1), text: "older")
        let newest = TranscriptionHistoryEntry(recordedAt: Date(timeIntervalSince1970: 2), text: "newest")
        _ = store.send(.historyLoaded(TranscriptionHistorySnapshot(entries: [older], cap: 4,
            condition: .readable, fileURL: URL(fileURLWithPath: "/synthetic/transcription-history.json"))))
        _ = store.send(.dictationControllerChanged(generation))
        func update(_ sequence: UInt64, _ history: HistoryRecordOutcome) -> DictationUpdate {
            DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: sequence,
                phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .inserted, history: history))
        }

        let saved = store.send(.dictationUpdated(update(1, .saved(newest))))
        XCTAssertEqual(saved, [])
        XCTAssertEqual(store.state.history.entries.map(\.text), ["newest", "older"])
        XCTAssertEqual(store.state.dictationStatus, "inserted at the cursor")

        _ = store.send(.dictationUpdated(update(2, .saved(newest))))
        XCTAssertEqual(store.state.history.entries.map(\.text), ["newest", "older"],
                       "a duplicate entry id is idempotent")

        _ = store.send(.dictationUpdated(update(3, .failed(.writeFailed))))
        XCTAssertEqual(store.state.history.entries.map(\.text), ["newest", "older"])
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.saveFailed(.writeFailed))
        XCTAssertEqual(store.state.dictationStatus,
                       "inserted at the cursor, but the history save failed — the history file could not be written")

        _ = store.send(.dictationUpdated(update(4, .failed(.unreadableExistingFile))))
        XCTAssertEqual(store.state.history.condition, .unreadable)
        XCTAssertEqual(store.state.history.entries.map(\.text), ["newest", "older"])
    }

    // MARK: - M3-001 Clear/terminal ordering regressions

    func testLateTerminalForPreClearSaveCannotResurrectClearedHistoryOrDisagreeWithStore() async throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let historyStore = TranscriptionHistoryStore(
            fileURL: directory.appendingPathComponent("transcription-history.json"))
        let generation = UUID(), session = UUID()
        guard case let .success(savedBeforeClear) = await historyStore.append(
            text: "saved before clear", recordedAt: Date(timeIntervalSince1970: 10)) else {
            return XCTFail("seeding the real store failed")
        }

        let store = AppStore()
        _ = store.send(.historyLoaded(await historyStore.load()))
        _ = store.send(.dictationControllerChanged(generation))
        func update(_ sequence: UInt64, _ history: HistoryRecordOutcome) -> DictationUpdate {
            DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: sequence,
                phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .inserted, history: history))
        }

        // Save committed before Clear; its terminal is accepted before the Clear.
        XCTAssertEqual(store.send(.dictationUpdated(update(1, .saved(savedBeforeClear)))), [])
        XCTAssertEqual(store.state.history.entries.map(\.text), ["saved before clear"])

        let clearResult = await historyStore.clearAll()
        XCTAssertEqual(store.send(.historyCleared(clearResult,
            completedAt: Date(timeIntervalSince1970: 11))), [])
        let afterClear = await historyStore.load()
        XCTAssertTrue(afterClear.entries.isEmpty)
        XCTAssertTrue(store.state.history.entries.isEmpty)
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.cleared)

        // The same pre-Clear save delivered late must not repopulate the cleared list.
        XCTAssertEqual(store.send(.dictationUpdated(update(2, .saved(savedBeforeClear)))), [])
        XCTAssertEqual(store.state.dictation.latest?.sequence, 2,
                       "the late terminal is accepted by the dictation projection")
        XCTAssertTrue(store.state.history.entries.isEmpty, "a pre-clear save cannot be resurrected after the clear")
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.cleared,
                       "the clear status is not replaced by a phantom save")
        XCTAssertEqual(store.send(.dictationUpdated(update(3, .saved(savedBeforeClear)))), [])
        XCTAssertEqual(store.state.dictation.latest?.sequence, 3)
        XCTAssertTrue(store.state.history.entries.isEmpty, "a late terminal is not projected twice")
        let afterLateTerminal = await historyStore.load()
        XCTAssertEqual(store.state.history.entries, afterLateTerminal.entries,
                       "the live projection agrees with the authoritative store")
        XCTAssertTrue(afterLateTerminal.entries.isEmpty)
    }

    func testSaveAfterSuccessfulClearAppearsAndPreClearTerminalIsRemovedByTheClear() {
        let store = AppStore()
        let generation = UUID(), session = UUID()
        _ = store.send(.dictationControllerChanged(generation))
        func update(_ sequence: UInt64, _ entry: TranscriptionHistoryEntry) -> DictationUpdate {
            DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: sequence,
                phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
                outcome: .output(insertion: .notInserted(.postEventAccessMissing), history: .saved(entry)))
        }
        let savedBeforeClear = TranscriptionHistoryEntry(
            recordedAt: Date(timeIntervalSince1970: 10), text: "saved before clear")
        let savedAfterClear = TranscriptionHistoryEntry(
            recordedAt: Date(timeIntervalSince1970: 21), text: "saved after clear")

        _ = store.send(.dictationUpdated(update(1, savedBeforeClear)))
        XCTAssertEqual(store.state.history.entries.map(\.text), ["saved before clear"])
        _ = store.send(.historyCleared(.success(()), completedAt: Date(timeIntervalSince1970: 20)))
        XCTAssertTrue(store.state.history.entries.isEmpty, "the clear removes the already-accepted terminal")

        // A save initiated after the Clear completes is projected as newest-first.
        _ = store.send(.dictationUpdated(update(2, savedAfterClear)))
        XCTAssertEqual(store.state.history.entries.map(\.text), ["saved after clear"])
        XCTAssertEqual(store.state.dictationStatus,
                       "saved to history — grant Accessibility/PostEvent access to insert at the cursor")
    }

    func testPostClearSaveAcceptedBeforeClearCompletionSurvivesTheClear() {
        let store = AppStore()
        let generation = UUID(), session = UUID()
        _ = store.send(.dictationControllerChanged(generation))
        let savedAfterClear = TranscriptionHistoryEntry(
            recordedAt: Date(timeIntervalSince1970: 21), text: "saved after clear")
        let update = DictationUpdate(controllerGeneration: generation, sessionID: session, sequence: 1,
            phase: .idle, elapsedSeconds: 0, normalizedLevel: nil, engineLabel: "pinned",
            outcome: .output(insertion: .inserted, history: .saved(savedAfterClear)))

        // Inverse delivery: the post-Clear save's terminal is accepted first, then the
        // clear completion arrives. The save is after the clear marker, so the store
        // retains it and the projection must keep it.
        _ = store.send(.dictationUpdated(update))
        XCTAssertEqual(store.state.history.entries.map(\.text), ["saved after clear"])
        _ = store.send(.historyCleared(.success(()), completedAt: Date(timeIntervalSince1970: 20)))
        XCTAssertEqual(store.state.history.entries.map(\.text), ["saved after clear"],
                       "a save initiated after the clear completion survives the clear")
        XCTAssertEqual(store.state.history.statusText, HistoryStatusText.cleared)
    }

    private func seededReadyStore() -> AppStore {
        let store = AppStore()
        _ = store.send(
            .refreshEnvironment(
                config: testConfig,
                microphonePermission: .granted,
                accessibilityTrusted: true,
                postEventAccess: true,
                inputMonitoring: .granted,
                isMonitoring: true,
                backendDescription: "eventTap,poll",
                runtimeOverride: nil
            )
        )
        return store
    }

    private var testConfig: AppConfig {
        AppConfig(
            apiKey: "test-api-key",
            model: "test-model",
            endpoint: URL(string: "https://example.test/v1/audio/transcriptions")!
        )
    }
}

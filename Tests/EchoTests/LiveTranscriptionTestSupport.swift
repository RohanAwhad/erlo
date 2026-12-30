import Foundation
import XCTest

@testable import Echo

/// Polls the condition while allowing the actor/async work to make progress.
func liveWaitUntil(
    _ condition: @escaping @Sendable () -> Bool,
    _ message: String = "condition",
    timeout: TimeInterval = 3,
    file: StaticString = #filePath,
    line: UInt = #line
) async {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        if Date() >= deadline {
            XCTFail("timed out waiting for \(message)", file: file, line: line)
            return
        }
        try? await Task.sleep(for: .milliseconds(5))
    }
}

final class Deferred: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var isOpen = false

    func wait() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            if isOpen {
                lock.unlock()
                continuation.resume()
                return
            }
            self.continuation = continuation
            lock.unlock()
        }
    }

    func open() {
        lock.lock()
        isOpen = true
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()
        continuation?.resume()
    }
}

final class ManualTickSleep: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [CheckedContinuation<Void, Never>] = []
    private var intervals: [TimeInterval] = []

    var intervalsRecorded: [TimeInterval] {
        lock.lock()
        defer { lock.unlock() }
        return intervals
    }

    var pendingCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return pending.count
    }

    func sleep(_ seconds: TimeInterval) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            intervals.append(seconds)
            pending.append(continuation)
            lock.unlock()
        }
    }

    func releaseNext() {
        lock.lock()
        let continuation = pending.isEmpty ? nil : pending.removeFirst()
        lock.unlock()
        continuation?.resume()
    }

    func releaseAll() {
        lock.lock()
        let all = pending
        pending = []
        lock.unlock()
        all.forEach { $0.resume() }
    }
}

/// Offline controller/store harness for the live-transcription suites.
final class LiveHarness: @unchecked Sendable {
    enum SnapshotMode {
        case copy
        case fail
    }

    struct UpsertCall: Equatable {
        let id: UUID
        let text: String
        let recordedAt: Date
        let epoch: UInt64
    }

    struct FinalCall: Equatable {
        let draftID: UUID?
        let text: String
        let recordedAt: Date
    }

    let directory: URL
    let audioURL: URL
    let historyStore: TranscriptionHistoryStore
    let tickSleep = ManualTickSleep()

    private let lock = NSLock()
    private var _startResult = true
    private var _byteCount = 1024
    private var _date = Date(timeIntervalSince1970: 100)
    private var _monotonic: TimeInterval = 0
    private var _snapshotMode: SnapshotMode = .copy
    private var _transcribeQueue: [Result<String, TranscriptionError>] = []
    private var _transcribeSuspends = false
    private var _pendingTranscriptions: [(URL, CheckedContinuation<Result<String, TranscriptionError>, Never>)] = []
    private var _transcribedURLs: [URL] = []
    private var _snapshotURLs: [URL] = []
    private var _removedFiles: [URL] = []
    private var _outputTexts: [String] = []
    private var _updates: [DictationUpdate] = []
    private var _statuses: [String] = []
    private var _upserts: [UpsertCall] = []
    private var _removals: [UUID] = []
    private var _finalCalls: [FinalCall] = []
    private var _retryDelays: [TimeInterval] = []
    private var _retryFraction = 0.0
    private var _retrySleepSuspends = false
    private var _pendingRetrySleeps: [CheckedContinuation<Void, Never>] = []
    private var _retrySleepCancelled = false
    private var _useTickSleep = false
    private var _tickContinuation: AsyncStream<Void>.Continuation?
    private var _epochOverride: UInt64?
    private var _upsertGate: Deferred?
    private var _preUpsertGate: Deferred?
    private var _epochGate: Deferred?
    private var _removeGate: Deferred?
    private var _finalGate: Deferred?
    private var _failUpsert: HistoryStoreFailure?
    private var _failRemove: HistoryStoreFailure?
    private var _attemptTimeout: TimeInterval = 5
    private var _transcribeCancelsOnTaskCancellation = false
    private var _cancelledTranscriptionURLs: [URL] = []

    init() throws {
        directory = try TestPaths.makeDirectory()
        audioURL = directory.appendingPathComponent("recording.m4a")
        historyStore = TranscriptionHistoryStore(fileURL: directory.appendingPathComponent("transcription-history.json"))
        try Data("initial-audio-bytes".utf8).write(to: audioURL)
    }

    func cleanup() {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: knobs

    var startResult: Bool {
        get { locked { _startResult } }
        set { locked { _startResult = newValue } }
    }

    var byteCount: Int {
        get { locked { _byteCount } }
        set { locked { _byteCount = newValue } }
    }

    var date: Date {
        get { locked { _date } }
        set { locked { _date = newValue } }
    }

    var monotonic: TimeInterval {
        get { locked { _monotonic } }
        set { locked { _monotonic = newValue } }
    }

    var snapshotMode: SnapshotMode {
        get { locked { _snapshotMode } }
        set { locked { _snapshotMode = newValue } }
    }

    var transcribeQueue: [Result<String, TranscriptionError>] {
        get { locked { _transcribeQueue } }
        set { locked { _transcribeQueue = newValue } }
    }

    var transcribeSuspends: Bool {
        get { locked { _transcribeSuspends } }
        set { locked { _transcribeSuspends = newValue } }
    }

    var retryFraction: Double {
        get { locked { _retryFraction } }
        set { locked { _retryFraction = newValue } }
    }

    var retrySleepSuspends: Bool {
        get { locked { _retrySleepSuspends } }
        set { locked { _retrySleepSuspends = newValue } }
    }

    var useTickSleep: Bool {
        get { locked { _useTickSleep } }
        set { locked { _useTickSleep = newValue } }
    }

    var epochOverride: UInt64? {
        get { locked { _epochOverride } }
        set { locked { _epochOverride = newValue } }
    }

    var failUpsert: HistoryStoreFailure? {
        get { locked { _failUpsert } }
        set { locked { _failUpsert = newValue } }
    }

    var failRemove: HistoryStoreFailure? {
        get { locked { _failRemove } }
        set { locked { _failRemove = newValue } }
    }

    var transcribeCancelsOnTaskCancellation: Bool {
        get { locked { _transcribeCancelsOnTaskCancellation } }
        set { locked { _transcribeCancelsOnTaskCancellation = newValue } }
    }

    var attemptTimeout: TimeInterval {
        get { locked { _attemptTimeout } }
        set { locked { _attemptTimeout = newValue } }
    }

    // MARK: recorded calls

    var transcribedURLs: [URL] { locked { _transcribedURLs } }
    var snapshotURLs: [URL] { locked { _snapshotURLs } }
    var removedFiles: [URL] { locked { _removedFiles } }
    var outputTexts: [String] { locked { _outputTexts } }
    var updates: [DictationUpdate] { locked { _updates } }
    var statuses: [String] { locked { _statuses } }
    var upserts: [UpsertCall] { locked { _upserts } }
    var removals: [UUID] { locked { _removals } }
    var finalCalls: [FinalCall] { locked { _finalCalls } }
    var retryDelays: [TimeInterval] { locked { _retryDelays } }
    var pendingTranscriptionCount: Int { locked { _pendingTranscriptions.count } }
    var pendingRetrySleepCount: Int { locked { _pendingRetrySleeps.count } }
    var retrySleepCancelled: Bool { locked { _retrySleepCancelled } }
    var cancelledTranscriptionURLs: [URL] { locked { _cancelledTranscriptionURLs } }

    var previewUpdates: [DictationUpdate] { updates.filter { $0.preview != nil } }

    func clearCalls() {
        locked {
            _transcribedURLs = []
            _snapshotURLs = []
            _removedFiles = []
            _outputTexts = []
            _updates = []
            _statuses = []
            _upserts = []
            _removals = []
            _finalCalls = []
            _retryDelays = []
            _retrySleepCancelled = false
            _cancelledTranscriptionURLs = []
        }
    }

    func writeAudio(_ data: Data) {
        try? data.write(to: audioURL)
    }

    func armUpsertGate() -> Deferred {
        let gate = Deferred()
        locked { _upsertGate = gate }
        return gate
    }

    func armPreUpsertGate() -> Deferred {
        let gate = Deferred()
        locked { _preUpsertGate = gate }
        return gate
    }

    func armEpochGate() -> Deferred {
        let gate = Deferred()
        locked { _epochGate = gate }
        return gate
    }

    func armRemoveGate() -> Deferred {
        let gate = Deferred()
        locked { _removeGate = gate }
        return gate
    }

    func armFinalGate() -> Deferred {
        let gate = Deferred()
        locked { _finalGate = gate }
        return gate
    }

    // MARK: async controls

    func waitForTranscriptions(_ count: Int) async {
        await liveWaitUntil({ self.transcribedURLs.count >= count }, "transcribe calls >= \(count)")
    }

    func waitForPendingTranscriptions(_ count: Int = 1) async {
        await liveWaitUntil({ self.pendingTranscriptionCount >= count }, "pending transcribe >= \(count)")
    }

    func completeTranscription(
        at index: Int = 0,
        with result: Result<String, TranscriptionError>
    ) {
        let continuation: CheckedContinuation<Result<String, TranscriptionError>, Never>?
        continuation = locked {
            guard index < _pendingTranscriptions.count else { return nil }
            return _pendingTranscriptions.remove(at: index).1
        }
        continuation?.resume(returning: result)
    }

    func completeAllPending(with result: Result<String, TranscriptionError>) {
        let pending = locked { () -> [CheckedContinuation<Result<String, TranscriptionError>, Never>] in
            let all = _pendingTranscriptions.map(\.1)
            _pendingTranscriptions = []
            return all
        }
        pending.forEach { $0.resume(returning: result) }
    }

    func waitForPendingRetrySleep(_ count: Int = 1) async {
        await liveWaitUntil({ self.pendingRetrySleepCount >= count }, "pending retry sleep >= \(count)")
    }

    func releaseRetrySleeps() {
        let pending = locked { () -> [CheckedContinuation<Void, Never>] in
            let all = _pendingRetrySleeps
            _pendingRetrySleeps = []
            return all
        }
        pending.forEach { $0.resume() }
    }

    func yieldTick() {
        let continuation = locked { _tickContinuation }
        continuation?.yield()
    }

    func finishTicks() {
        let continuation = locked { _tickContinuation }
        continuation?.finish()
    }

    /// Makes every recorded preview update visible to a projection.
    func projection(for controller: DictationController) -> DictationProjection {
        var projection = DictationProjection()
        projection.replaceController(controller.controllerGeneration)
        for update in updates { projection.accept(update) }
        return projection
    }

    // MARK: dependency seams

    func dependencies() -> DictationDependencies {
        let store = historyStore
        return DictationDependencies(
            startRecording: { [self] in locked { _startResult } },
            stopRecording: { [self] in audioURL },
            transcribe: { [self] url in await performTranscribe(url) },
            outputText: { [self] text in
                locked { _outputTexts.append(text) }
                return .inserted
            },
            recordTranscript: { _, _ in .failure(.writeFailed) },
            now: { [self] in locked { _date } },
            byteCount: { [self] _ in locked { _byteCount } },
            removeFile: { [self] url in
                locked { _removedFiles.append(url) }
                try? FileManager.default.removeItem(at: url)
            },
            averagePower: { nil },
            meterTicks: { AsyncStream { $0.finish() } },
            monotonicTime: { [self] in locked { _monotonic } },
            currentAudioURL: { [self] in audioURL },
            previewTicks: { [self] in makeTickStream() },
            snapshotAudio: { [self] url in await performSnapshot(url) },
            currentClearEpoch: { [self] in
                let gate = locked { () -> Deferred? in
                    let gate = _epochGate
                    _epochGate = nil
                    return gate
                }
                if let gate { await gate.wait() }
                if let override = locked({ _epochOverride }) { return override }
                return await store.currentClearEpoch()
            },
            currentClearEpochSnapshot: { [self] in
                if let override = locked({ _epochOverride }) { return override }
                return store.clearEpochSnapshot
            },
            previewDraftUpsert: { [self] id, text, date, epoch in
                await performUpsert(id: id, text: text, recordedAt: date, epoch: epoch)
            },
            previewDraftRemove: { [self] id in
                await performRemove(id)
            },
            finalTranscript: { [self] draftID, text, date, liveness in
                locked { _finalCalls.append(FinalCall(draftID: draftID, text: text, recordedAt: date)) }
                let gate = locked { () -> Deferred? in
                    let gate = _finalGate
                    _finalGate = nil
                    return gate
                }
                if let gate { await gate.wait() }
                return await store.append(
                    text: text,
                    recordedAt: date,
                    replacingDraftID: draftID,
                    sessionLiveness: liveness
                )
            },
            retryJitter: { [self] in locked { _retryFraction } },
            retrySleep: { [self] delay in await performRetrySleep(delay) },
            attemptTimeout: locked { _attemptTimeout }
        )
    }

    func makeController(
        engineLabel: String = "Fixture engine",
        liveTranscriptionEnabled: Bool = true,
        onUpdate: (@Sendable (DictationUpdate) -> Void)? = nil
    ) -> DictationController {
        DictationController(
            dependencies: dependencies(),
            engineLabel: engineLabel,
            liveTranscriptionEnabled: liveTranscriptionEnabled,
            onUpdate: { [self] update in
                locked { _updates.append(update) }
                onUpdate?(update)
            },
            onStatus: { [self] status in
                locked { _statuses.append(status) }
            }
        )
    }

    // MARK: internals

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    private func makeTickStream() -> AsyncStream<Void> {
        let useSleep = locked { _useTickSleep }
        if useSleep {
            let sleep = tickSleep
            return DictationDependencies.previewTickStream(sleep: { seconds in await sleep.sleep(seconds) })
        }
        return AsyncStream { continuation in
            locked { _tickContinuation = continuation }
        }
    }

    private func performTranscribe(_ url: URL) async -> Result<String, TranscriptionError> {
        let immediate: Result<String, TranscriptionError>? = locked {
            _transcribedURLs.append(url)
            guard !_transcribeSuspends, !_transcribeQueue.isEmpty else { return nil }
            return _transcribeQueue.removeFirst()
        }
        if let immediate { return immediate }
        let suspends = locked { _transcribeSuspends }
        if !suspends { return .success("") }
        let cancels = locked { _transcribeCancelsOnTaskCancellation }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Result<String, TranscriptionError>, Never>) in
                let resumeCancelled = locked { () -> Bool in
                    if Task.isCancelled, cancels {
                        _cancelledTranscriptionURLs.append(url)
                        return true
                    }
                    _pendingTranscriptions.append((url, continuation))
                    return false
                }
                if resumeCancelled {
                    continuation.resume(returning: .failure(.transportUnavailable))
                }
            }
        } onCancel: {
            guard cancels else { return }
            let continuation: CheckedContinuation<Result<String, TranscriptionError>, Never>? = locked {
                guard let index = _pendingTranscriptions.firstIndex(where: { $0.0 == url }) else { return nil }
                _cancelledTranscriptionURLs.append(url)
                return _pendingTranscriptions.remove(at: index).1
            }
            continuation?.resume(returning: .failure(.transportUnavailable))
        }
    }

    private func performSnapshot(_ url: URL) async -> URL? {
        let mode = locked { _snapshotMode }
        guard mode == .copy else { return nil }
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        let destination = directory.appendingPathComponent("snapshot-\(UUID().uuidString).m4a")
        guard (try? data.write(to: destination, options: .atomic)) != nil else { return nil }
        locked { _snapshotURLs.append(destination) }
        return destination
    }

    private func performUpsert(
        id: UUID,
        text: String,
        recordedAt: Date,
        epoch: UInt64
    ) async -> HistoryDraftResult {
        let (fail, gate, preGate) = locked { () -> (HistoryStoreFailure?, Deferred?, Deferred?) in
            _upserts.append(UpsertCall(id: id, text: text, recordedAt: recordedAt, epoch: epoch))
            let gate = _upsertGate
            _upsertGate = nil
            let preGate = _preUpsertGate
            _preUpsertGate = nil
            return (_failUpsert, gate, preGate)
        }
        if let fail { return .failed(fail) }
        if let preGate { await preGate.wait() }
        let result = await historyStore.upsertPreviewDraft(
            id: id, text: text, recordedAt: recordedAt, sessionClearEpoch: epoch
        )
        if let gate { await gate.wait() }
        return result
    }

    private func performRemove(_ id: UUID) async -> Result<Void, HistoryStoreFailure> {
        let fail = locked { () -> HistoryStoreFailure? in
            _removals.append(id)
            return _failRemove
        }
        let result: Result<Void, HistoryStoreFailure>
        if let fail {
            result = .failure(fail)
        } else {
            result = await historyStore.removePreviewDraft(id: id)
        }
        let gate = locked { () -> Deferred? in
            let gate = _removeGate
            _removeGate = nil
            return gate
        }
        if let gate { await gate.wait() }
        return result
    }

    private func performRetrySleep(_ delay: TimeInterval) async {
        let suspends = locked { () -> Bool in
            _retryDelays.append(delay)
            return _retrySleepSuspends
        }
        guard suspends else { return }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                let alreadyCancelled = locked { _retrySleepCancelled }
                if alreadyCancelled {
                    continuation.resume()
                } else {
                    locked { _pendingRetrySleeps.append(continuation) }
                }
            }
        } onCancel: {
            let pending = self.locked { () -> [CheckedContinuation<Void, Never>] in
                self._retrySleepCancelled = true
                let all = self._pendingRetrySleeps
                self._pendingRetrySleeps = []
                return all
            }
            pending.forEach { $0.resume() }
        }
    }
}

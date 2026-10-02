import AppKit
import Foundation
import XCTest

@testable import Echo

/// Offline tests for Speak with Echo: the backend seam, the playback controller, the
/// coordinator and the Services handler. Every network path and every playback path is
/// driven through injected closures (or the fake player), so nothing here opens a
/// socket, reads ADC or needs a window server.
final class SpeakWithEchoTests: XCTestCase {
    private static let summaryURL = "https://aiplatform.googleapis.com/v1/projects/proj/locations/global"
        + "/publishers/google/models/gemini-3.5-flash:generateContent"
    private static let synthesisURL = "https://aiplatform.googleapis.com/v1/projects/proj/locations/global"
        + "/publishers/google/models/gemini-3.8-flash-tts:generateContent"

    private func makeSummarizer(
        tokenProvider: @escaping @Sendable () async throws -> String = { "test-token" },
        dataLoader: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) -> VertexTextSummarizer {
        VertexTextSummarizer(
            project: "proj",
            location: "global",
            tokenProvider: tokenProvider,
            dataLoader: dataLoader
        )
    }

    private func makeSynthesizer(
        tokenProvider: @escaping @Sendable () async throws -> String = { "test-token" },
        dataLoader: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) -> VertexSpeechSynthesizer {
        VertexSpeechSynthesizer(
            project: "proj",
            location: "global",
            tokenProvider: tokenProvider,
            dataLoader: dataLoader
        )
    }

    private static func ok(_ json: String) -> (Data, URLResponse) {
        reply(statusCode: 200, json)
    }

    private static func reply(statusCode: Int, _ json: String) -> (Data, URLResponse) {
        let response = HTTPURLResponse(
            url: URL(string: "https://aiplatform.googleapis.com")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: nil
        )!
        return (Data(json.utf8), response)
    }

    // MARK: selection and pre-flight

    func testSelectionValidateTrimsAndAccepts() {
        XCTAssertEqual(try? SpeakWithEchoSelection.validate("  hi\n").get(), "hi")
    }

    func testSelectionValidateRejectsEmptyAndWhitespace() {
        XCTAssertEqual(SpeakWithEchoSelection.validate(""), .failure(.emptySelection))
        XCTAssertEqual(SpeakWithEchoSelection.validate(" \n\t"), .failure(.emptySelection))
    }

    func testSelectionValidateRejectsOverlongAtBoundary() {
        let atBoundary = String(repeating: "a", count: SpeakWithEchoSelection.maximumCharacters)
        XCTAssertEqual(try? SpeakWithEchoSelection.validate(atBoundary).get(), atBoundary)

        let overBoundary = atBoundary + "a"
        XCTAssertEqual(
            SpeakWithEchoSelection.validate(overBoundary),
            .failure(.selectionTooLong(characterCount: SpeakWithEchoSelection.maximumCharacters + 1))
        )
    }

    func testPreflightRejectsMissingConfig() {
        XCTAssertEqual(
            SpeakWithEchoPreflight.check(config: nil, selection: "hi", isBusy: false),
            .failure(.notConfigured)
        )
    }

    func testPreflightRejectsEmptyProject() {
        XCTAssertEqual(
            SpeakWithEchoPreflight.check(config: AppConfig(geminiProject: ""), selection: "hi", isBusy: false),
            .failure(.notConfigured)
        )
    }

    func testPreflightRejectsWhenBusy() {
        XCTAssertEqual(
            SpeakWithEchoPreflight.check(config: AppConfig(geminiProject: "proj"), selection: "hi", isBusy: true),
            .failure(.busy)
        )
    }

    func testPreflightAcceptsAndCarriesProjectAndLocation() {
        XCTAssertEqual(
            SpeakWithEchoPreflight.check(config: AppConfig(geminiProject: "proj"), selection: "  hi\n", isBusy: false),
            .success(SpeakRequest(selection: "hi", project: "proj", location: "global"))
        )

        let elsewhere = AppConfig(geminiProject: "proj", geminiLocation: "us-central1")
        XCTAssertEqual(
            try? SpeakWithEchoPreflight.check(config: elsewhere, selection: "hi", isBusy: false).get(),
            SpeakRequest(selection: "hi", project: "proj", location: "us-central1")
        )
    }

    // MARK: prompt and endpoints

    func testSummaryPromptEncodesExecutiveSummaryContract() {
        let prompt = SpeakWithEchoPrompt.summarize
        XCTAssertTrue(prompt.contains("executive summary"))
        XCTAssertTrue(prompt.contains("one third"))
        XCTAssertTrue(prompt.contains("Output only the summary"))

        // The prompt is written with hard wraps, so compare on one line.
        let oneLine = prompt.replacingOccurrences(of: "\n", with: " ")
        for constraint in [
            "read aloud",
            "no headings",
            "no bullet points",
            "no markdown",
            "no preamble",
            "no closing remarks",
        ] {
            XCTAssertTrue(oneLine.contains(constraint), "prompt is missing: \(constraint)")
        }

        // No verbatim-reading mode may exist, not even as a prompt variant.
        XCTAssertFalse(prompt.lowercased().contains("verbatim"))
        XCTAssertFalse(prompt.lowercased().contains("as-is"))
    }

    func testEndpointsUseAiplatformHostForBothModels() {
        let summary = SpeakWithEchoEndpoints.generateContent(
            project: "proj",
            location: "global",
            model: VertexTextSummarizer.model
        )
        XCTAssertEqual(summary.absoluteString, Self.summaryURL)
        XCTAssertEqual(summary.host, "aiplatform.googleapis.com")

        let synthesis = SpeakWithEchoEndpoints.generateContent(
            project: "proj",
            location: "global",
            model: VertexSpeechSynthesizer.model
        )
        XCTAssertEqual(synthesis.absoluteString, Self.synthesisURL)
        XCTAssertEqual(synthesis.host, "aiplatform.googleapis.com")
    }

    // MARK: summary payload

    func testSummaryRequestBodyCarriesPromptAndSelection() throws {
        let body = VertexTextSummarizer.requestBody(text: "the selection")
        let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

        let contents = try XCTUnwrap(root["contents"] as? [[String: Any]])
        XCTAssertEqual(contents.count, 1)
        XCTAssertEqual(contents[0]["role"] as? String, "user")
        let parts = try XCTUnwrap(contents[0]["parts"] as? [[String: Any]])
        XCTAssertEqual(parts.count, 1)
        let text = try XCTUnwrap(parts[0]["text"] as? String)
        XCTAssertTrue(text.contains(SpeakWithEchoPrompt.summarize))
        XCTAssertTrue(text.contains("the selection"))
        XCTAssertNil(parts[0]["inlineData"])

        let generation = try XCTUnwrap(root["generationConfig"] as? [String: Any])
        XCTAssertEqual(generation["temperature"] as? Int, 0)
        XCTAssertEqual(generation["maxOutputTokens"] as? Int, 65536)
        let thinking = try XCTUnwrap(generation["thinkingConfig"] as? [String: Any])
        XCTAssertEqual(thinking["thinkingBudget"] as? Int, 0)
    }

    // MARK: summary flow

    func testSummarySuccessReturnsTrimmedText() async {
        let summarizer = makeSummarizer { request in
            XCTAssertEqual(request.url?.absoluteString, Self.summaryURL)
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            return Self.ok(#"{"candidates":[{"content":{"parts":[{"text":"  summary  "}]}}]}"#)
        }

        let result = await summarizer.summarize("a long selection")
        XCTAssertEqual(try? result.get(), "summary")
    }

    func testSummaryAuthMissingADCMapsToActionableApiFailure() async {
        let summarizer = makeSummarizer(
            tokenProvider: { throw VertexTokenProvider.VertexAuthError.adcMissing }
        ) { _ in
            XCTFail("must not reach the network when auth fails")
            return Self.ok("{}")
        }

        let result = await summarizer.summarize("a long selection")
        guard case let .failure(.api(statusCode, reason)) = result else {
            return XCTFail("expected an api failure, got \(result)")
        }
        XCTAssertEqual(statusCode, 401)
        XCTAssertTrue(reason.contains("ADC missing"))
    }

    func testSummaryNon2xxMapsToApiFailureWithGoogleReason() async {
        let summarizer = makeSummarizer { _ in
            Self.reply(statusCode: 403, #"{"error":{"status":"PERMISSION_DENIED"}}"#)
        }

        let result = await summarizer.summarize("a long selection")
        XCTAssertEqual(result, .failure(.api(statusCode: 403, reason: "PERMISSION_DENIED")))
    }

    func testSummaryTransportErrorMapsToTransportUnavailable() async {
        let summarizer = makeSummarizer { _ in throw URLError(.notConnectedToInternet) }
        let result = await summarizer.summarize("a long selection")
        XCTAssertEqual(result, .failure(.transportUnavailable))
    }

    func testSummaryMalformedBodyMapsToMalformedResponse() async {
        for body in ["{}", #"{"candidates":[]}"#] {
            let summarizer = makeSummarizer { _ in Self.ok(body) }
            let result = await summarizer.summarize("a long selection")
            XCTAssertEqual(result, .failure(.malformedResponse), "body: \(body)")
        }
    }

    func testSummaryEmptyTextMapsToEmptySummary() async {
        let summarizer = makeSummarizer { _ in
            Self.ok(#"{"candidates":[{"content":{"parts":[{"text":"   "}]}}]}"#)
        }

        let result = await summarizer.summarize("a long selection")
        XCTAssertEqual(result, .failure(.emptySummary))
    }

    // MARK: synthesis payload

    func testSynthesisRequestBodyHasAudioModalityAndFixedVoice() throws {
        let body = VertexSpeechSynthesizer.requestBody(text: "say this", voiceName: VertexSpeechSynthesizer.voiceName)
        let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])

        let contents = try XCTUnwrap(root["contents"] as? [[String: Any]])
        XCTAssertEqual(contents.count, 1)
        let parts = try XCTUnwrap(contents[0]["parts"] as? [[String: Any]])
        XCTAssertEqual(parts.count, 1)
        XCTAssertEqual(parts[0]["text"] as? String, "say this")

        let generation = try XCTUnwrap(root["generationConfig"] as? [String: Any])
        XCTAssertEqual(generation["responseModalities"] as? [String], ["AUDIO"])
        XCTAssertNil(generation["temperature"])
        XCTAssertNil(generation["thinkingConfig"])

        let speech = try XCTUnwrap(generation["speechConfig"] as? [String: Any])
        let voice = try XCTUnwrap(speech["voiceConfig"] as? [String: Any])
        let prebuilt = try XCTUnwrap(voice["prebuiltVoiceConfig"] as? [String: Any])
        XCTAssertEqual(prebuilt["voiceName"] as? String, "Kore")
        XCTAssertEqual(prebuilt["voiceName"] as? String, VertexSpeechSynthesizer.voiceName)
    }

    func testSynthesisExtractAudioDecodesInlineWavPart() throws {
        let wav = Data("RIFF....WAVEfmt ".utf8)
        let json = #"{"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"audio/wav","data":"\#(wav.base64EncodedString())"}}]}}]}"#

        let audio = try XCTUnwrap(VertexSpeechSynthesizer.extractAudio(from: Data(json.utf8)))
        XCTAssertEqual(audio.mimeType, "audio/wav")
        XCTAssertEqual(audio.bytes, wav)
        XCTAssertEqual(audio.bytes.prefix(4), Data("RIFF".utf8))
    }

    func testSynthesisExtractAudioReturnsNilWithoutAudioPart() {
        let json = #"{"candidates":[{"content":{"parts":[{"text":"not audio"}]}}]}"#
        XCTAssertNil(VertexSpeechSynthesizer.extractAudio(from: Data(json.utf8)))
    }

    func testSynthesisExtractAudioReturnsNilForUndecodableBase64() {
        let json = #"{"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"audio/wav","data":"not base64!!"}}]}}]}"#
        XCTAssertNil(VertexSpeechSynthesizer.extractAudio(from: Data(json.utf8)))
    }

    // MARK: synthesis flow

    func testSynthesisNon2xxAndTransportMapToFailures() async {
        let rateLimited = makeSynthesizer { request in
            XCTAssertEqual(request.url?.absoluteString, Self.synthesisURL)
            XCTAssertEqual(request.timeoutInterval, VertexSpeechSynthesizer.requestTimeout)
            return Self.reply(statusCode: 429, #"{"error":{"status":"RESOURCE_EXHAUSTED"}}"#)
        }

        let rejected = await rateLimited.synthesize("a summary")
        XCTAssertEqual(rejected, .failure(.api(statusCode: 429, reason: "RESOURCE_EXHAUSTED")))

        let offline = makeSynthesizer { _ in throw URLError(.notConnectedToInternet) }
        let unreachable = await offline.synthesize("a summary")
        XCTAssertEqual(unreachable, .failure(.transportUnavailable))
    }

    // MARK: synthesis success

    func testSynthesisSuccessReturnsDecodedAudio() async {
        let wav = Data("RIFF....WAVEfmt ".utf8)
        let json = #"{"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"audio/wav","data":"\#(wav.base64EncodedString())"}}]}}]}"#

        let synthesizer = makeSynthesizer { request in
            XCTAssertEqual(request.url?.absoluteString, Self.synthesisURL)
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            // The TTS body carries exactly the summary, and no text model fields.
            let body = try XCTUnwrap(request.httpBody)
            let root = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
            let contents = try XCTUnwrap(root["contents"] as? [[String: Any]])
            let parts = try XCTUnwrap(contents.first?["parts"] as? [[String: Any]])
            XCTAssertEqual(parts.first?["text"] as? String, "a summary")
            return Self.ok(json)
        }

        let result = await synthesizer.synthesize("a summary")
        XCTAssertEqual(try? result.get(), wav)
    }

    // MARK: coordinator

    @MainActor
    func testCoordinatorRunsSummaryThenSynthesisThenPlay() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()
        let playbackActive = SpeakFlag(false)
        let presenter = SpeakAudioPresenter()
        let audio = Data("RIFF....WAVEfmt ".utf8)

        let coordinator = makeCoordinator(
            presenter: presenter,
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { text in
                XCTAssertEqual(text, "the selection")
                return .success("summary")
            },
            synthesize: { text in
                XCTAssertEqual(text, "summary")
                return .success(audio)
            },
            play: { bytes in
                XCTAssertEqual(bytes, audio)
                playbackActive.isSet = true
                return .started
            },
            isPlaybackActive: { playbackActive.isSet }
        )

        guard case let .success(request) = coordinator.start(selection: "the selection") else {
            return XCTFail("the run must be accepted synchronously")
        }
        XCTAssertEqual(request, SpeakRequest(selection: "the selection", project: "proj", location: "global"))

        await waitForCalls(3, in: calls)
        await waitForStatus("Status: speaking (Pause, Back 10s, Forward 10s, Close)", in: statuses)
        XCTAssertEqual(calls.recorded, ["summarize", "synthesize", "play"])
        XCTAssertTrue(statuses.contains("Status: summarizing selection"))
        XCTAssertTrue(statuses.contains("Status: generating speech"))
        XCTAssertTrue(statuses.contains("Status: speaking (Pause, Back 10s, Forward 10s, Close)"))

        // The busy window outlives play-start: only the presentation hook ends it.
        XCTAssertTrue(coordinator.busy())
        presenter.onPlaybackEnded?()
        XCTAssertTrue(coordinator.busy(), "playback is still active, so the run is still busy")
        playbackActive.isSet = false
        XCTAssertFalse(coordinator.busy())
    }

    @MainActor
    func testCoordinatorDoesNotSynthesizeWhenSummaryFails() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in .failure(.api(statusCode: 403, reason: "PERMISSION_DENIED")) },
            synthesize: { _ in
                XCTFail("must not synthesise after a failed summary")
                return .success(Data())
            },
            play: { _ in
                XCTFail("must not play after a failed summary")
                return .started
            }
        )

        guard case .success = coordinator.start(selection: "the selection") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: logs)

        XCTAssertEqual(calls.recorded, ["summarize"])
        XCTAssertTrue(statuses.contains("PERMISSION_DENIED"))
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
        XCTAssertFalse(coordinator.busy())
    }

    @MainActor
    func testCoordinatorDoesNotPlayWhenSynthesisFails() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in .success("summary") },
            synthesize: { _ in .failure(.transportUnavailable) },
            play: { _ in
                XCTFail("must not play after a failed synthesis")
                return .started
            }
        )

        guard case .success = coordinator.start(selection: "the selection") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: logs)

        XCTAssertEqual(calls.recorded, ["summarize", "synthesize"])
        XCTAssertTrue(statuses.contains(SpeakWithEchoError.transportUnavailable.shortReason))
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
        XCTAssertFalse(coordinator.busy())
    }

    @MainActor
    func testCoordinatorReportsUndecodableAudio() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("not audio".utf8)) },
            play: { _ in .undecodableAudio }
        )

        guard case .success = coordinator.start(selection: "the selection") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: logs)

        let reason = SpeakWithEchoError.audioUndecodable.shortReason
        XCTAssertEqual(calls.count(withPrefix: "play"), 1)
        XCTAssertEqual(statuses.count(withPrefix: "Status: speak with echo failed"), 1)
        XCTAssertTrue(statuses.contains(reason))
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
        XCTAssertTrue(logs.contains(reason))
        XCTAssertFalse(statuses.contains(SpeakWithEchoError.playbackUnavailable.shortReason))
        XCTAssertFalse(coordinator.busy())
    }

    @MainActor
    func testCoordinatorReportsOutputUnavailableDistinctly() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in .outputUnavailable }
        )

        guard case .success = coordinator.start(selection: "the selection") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: logs)

        let reason = SpeakWithEchoError.playbackUnavailable.shortReason
        XCTAssertEqual(statuses.count(withPrefix: "Status: speak with echo failed"), 1)
        XCTAssertTrue(statuses.contains(reason))
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
        XCTAssertTrue(logs.contains(reason))
        XCTAssertFalse(statuses.contains(SpeakWithEchoError.audioUndecodable.shortReason))
        XCTAssertFalse(coordinator.busy())
    }

    @MainActor
    func testCoordinatorRejectsEmptySelectionWithoutAnyCall() {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in
                XCTFail("must not summarise an empty selection")
                return .success("summary")
            },
            synthesize: { _ in
                XCTFail("must not synthesise an empty selection")
                return .success(Data())
            },
            play: { _ in
                XCTFail("must not play an empty selection")
                return .started
            }
        )

        let result = coordinator.start(selection: " \n\t")
        XCTAssertEqual(result, .failure(.emptySelection))
        XCTAssertEqual(calls.recorded, [])
        XCTAssertEqual(statuses.count(withPrefix: "Status: speak with echo failed"), 1)
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
        XCTAssertTrue(statuses.contains(SpeakWithEchoError.emptySelection.shortReason))
        XCTAssertFalse(coordinator.busy())
    }

    @MainActor
    func testCoordinatorSendsShortSelectionThroughTheSamePath() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let selection = "Echo should read this sentence aloud unchanged."

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: SpeakCallLog(),
            summarize: { text in
                XCTAssertEqual(text, selection)
                return .success(selection)
            },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in .started }
        )

        guard case let .success(request) = coordinator.start(selection: selection) else {
            return XCTFail("a short selection takes the identical path")
        }
        XCTAssertEqual(request.selection, selection)

        await waitForCalls(3, in: calls)
        await waitForStatus("Status: speaking (Pause, Back 10s, Forward 10s, Close)", in: statuses)
        XCTAssertEqual(calls.recorded, ["summarize", "synthesize", "play"])
    }

    @MainActor
    func testCoordinatorRejectsSecondStartWhileBusy() async {
        let calls = SpeakCallLog()
        let gate = SpeakGate()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: SpeakCallLog(),
            logs: SpeakCallLog(),
            summarize: { _ in
                await gate.wait()
                return .success("summary")
            },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in .started }
        )

        guard case .success = coordinator.start(selection: "first") else {
            return XCTFail("the first run must be accepted")
        }
        await waitForCalls(1, in: calls)   // the run is now parked inside `summarize`

        XCTAssertTrue(coordinator.busy())
        XCTAssertEqual(coordinator.start(selection: "second"), .failure(.busy))
        XCTAssertEqual(calls.recorded, ["summarize"])
        XCTAssertTrue(coordinator.busy(), "a rejected second invocation must not unblock the first run")

        gate.open()
        await waitForCalls(3, in: calls)
        XCTAssertEqual(calls.recorded, ["summarize", "synthesize", "play"])
    }

    @MainActor
    func testCoordinatorRejectsSecondStartWhilePlaybackIsActive() async {
        let calls = SpeakCallLog()
        let playbackActive = SpeakFlag(false)
        let presenter = SpeakAudioPresenter()

        let coordinator = makeCoordinator(
            presenter: presenter,
            calls: calls,
            statuses: SpeakCallLog(),
            logs: SpeakCallLog(),
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in
                playbackActive.isSet = true
                return .started
            },
            isPlaybackActive: { playbackActive.isSet }
        )

        guard case .success = coordinator.start(selection: "first") else {
            return XCTFail("the first run must be accepted")
        }
        await waitForCalls(3, in: calls)

        XCTAssertEqual(coordinator.start(selection: "second"), .failure(.busy))
        XCTAssertEqual(calls.recorded, ["summarize", "synthesize", "play"])
        XCTAssertFalse(presenter.isPlaying, "no second player may be created")
        XCTAssertTrue(playbackActive.isSet, "the first playback was never interrupted")
    }

    @MainActor
    func testCoordinatorClearsBusyWhenPlaybackEnds() async {
        let calls = SpeakCallLog()
        let playbackActive = SpeakFlag(false)
        let presenter = SpeakAudioPresenter()

        let coordinator = makeCoordinator(
            presenter: presenter,
            calls: calls,
            statuses: SpeakCallLog(),
            logs: SpeakCallLog(),
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in
                playbackActive.isSet = true
                return .started
            },
            isPlaybackActive: { playbackActive.isSet }
        )

        guard case .success = coordinator.start(selection: "first") else {
            return XCTFail("the first run must be accepted")
        }
        await waitForCalls(3, in: calls)
        XCTAssertEqual(coordinator.start(selection: "second"), .failure(.busy))

        // The hook the coordinator installed at accept time is what ends the window.
        XCTAssertNotNil(presenter.onPlaybackEnded)
        presenter.onPlaybackEnded?()
        playbackActive.isSet = false

        guard case .success = coordinator.start(selection: "third") else {
            return XCTFail("the run must be accepted once playback reported the end")
        }
    }

    @MainActor
    func testCoordinatorClearsBusyAfterFailure() async {
        // (a) the summary stage fails
        let summaryLogs = SpeakCallLog()
        let summaryCalls = SpeakCallLog()
        let summaryCoordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: summaryCalls,
            statuses: SpeakCallLog(),
            logs: summaryLogs,
            summarize: { _ in .failure(.transportUnavailable) },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in .started }
        )
        guard case .success = summaryCoordinator.start(selection: "first") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: summaryLogs)
        XCTAssertFalse(summaryCoordinator.busy())
        guard case .success = summaryCoordinator.start(selection: "again") else {
            return XCTFail("the busy flag must not survive a failed summary stage")
        }

        // (b) playback reports undecodable audio
        let undecodableLogs = SpeakCallLog()
        let undecodableCoordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: SpeakCallLog(),
            statuses: SpeakCallLog(),
            logs: undecodableLogs,
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("not audio".utf8)) },
            play: { _ in .undecodableAudio }
        )
        guard case .success = undecodableCoordinator.start(selection: "first") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: undecodableLogs)
        XCTAssertFalse(undecodableCoordinator.busy())
        guard case .success = undecodableCoordinator.start(selection: "again") else {
            return XCTFail("the busy flag must not survive an undecodable-audio failure")
        }

        // (c) playback reports no usable output device
        let unavailableLogs = SpeakCallLog()
        let unavailableCoordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: SpeakCallLog(),
            statuses: SpeakCallLog(),
            logs: unavailableLogs,
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in .outputUnavailable }
        )
        guard case .success = unavailableCoordinator.start(selection: "first") else {
            return XCTFail("the run must be accepted")
        }
        await waitForFailure(in: unavailableLogs)
        XCTAssertFalse(unavailableCoordinator.busy())
        guard case .success = unavailableCoordinator.start(selection: "again") else {
            return XCTFail("the busy flag must not survive an output-unavailable failure")
        }
    }

    @MainActor
    func testBusyStaysSetWhenTheCompletionHookFiresDuringPlayback() async {
        let calls = SpeakCallLog()
        let playbackActive = SpeakFlag(false)
        let presenter = SpeakAudioPresenter()

        let coordinator = makeCoordinator(
            presenter: presenter,
            calls: calls,
            statuses: SpeakCallLog(),
            logs: SpeakCallLog(),
            summarize: { _ in .success("summary") },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in
                playbackActive.isSet = true
                return .started
            },
            isPlaybackActive: { playbackActive.isSet }
        )

        guard case .success = coordinator.start(selection: "first") else {
            return XCTFail("the run must be accepted")
        }
        await waitFor("playback to report itself active") { playbackActive.isSet }

        // A premature or duplicate completion must not unblock the run while audio plays:
        // the `|| isPlaybackActive()` term is load-bearing.
        coordinator.playbackDidEnd()
        XCTAssertTrue(coordinator.busy())
        XCTAssertEqual(coordinator.start(selection: "second"), .failure(.busy))

        playbackActive.isSet = false
        guard case .success = coordinator.start(selection: "third") else {
            return XCTFail("the run must be accepted once playback is really over")
        }
    }

    @MainActor
    func testStatusesNeverContainSelectionOrSummaryText() async {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()

        let coordinator = makeCoordinator(
            presenter: SpeakAudioPresenter(),
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in .success("SENTINELSUMMARY") },
            synthesize: { _ in .success(Data("RIFF".utf8)) },
            play: { _ in .started }
        )

        guard case .success = coordinator.start(selection: "SENTINELSELECTION") else {
            return XCTFail("the run must be accepted")
        }
        await waitForCalls(3, in: calls)
        await waitForStatus("Status: speaking (Pause, Back 10s, Forward 10s, Close)", in: statuses)

        for line in statuses.recorded + logs.recorded {
            XCTAssertFalse(line.contains("SENTINELSELECTION"), "leaked the selection: \(line)")
            XCTAssertFalse(line.contains("SENTINELSUMMARY"), "leaked the summary: \(line)")
        }
    }

    // MARK: playback controller

    func testPlaybackSeekArithmeticIsExactAndClamped() {
        let rows: [(current: TimeInterval, delta: TimeInterval, duration: TimeInterval, target: TimeInterval, reachedEnd: Bool)] = [
            (0, 10, 60, 10, false),
            (55, 10, 60, 60, true),
            (60, 10, 60, 60, true),
            (5, -10, 60, 0, false),
            (0, -10, 60, 0, false),
            (0, -10, 0, 0, true),
        ]

        for row in rows {
            let result = SpeakPlaybackPosition.seek(current: row.current, delta: row.delta, duration: row.duration)
            let label = "current=\(row.current) delta=\(row.delta) duration=\(row.duration)"
            XCTAssertEqual(result.target, row.target, label)
            XCTAssertEqual(result.reachedEnd, row.reachedEnd, label)
        }

        XCTAssertEqual(SpeakPlaybackPosition.skipInterval, 10)
    }

    @MainActor
    func testPlaybackPauseThenResumeKeepsPosition() {
        let player = FakeSpeakAudioPlayer()
        player.currentTime = 12
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.togglePauseResume()
        XCTAssertEqual(player.pauseCount, 1)
        XCTAssertFalse(player.isPlaying)
        let position = player.currentTime

        controller.togglePauseResume()
        XCTAssertEqual(player.playCount, 1)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.currentTime, position)
        XCTAssertTrue(endSignals.recorded.isEmpty)
    }

    @MainActor
    func testPlaybackPauseResumeTitleFollowsState() {
        let player = FakeSpeakAudioPlayer()
        let controller = makeController(player: player, endSignals: SpeakCallLog())

        XCTAssertEqual(controller.pauseResumeTitle, "Pause")
        controller.togglePauseResume()
        XCTAssertEqual(controller.pauseResumeTitle, "Resume")
        controller.togglePauseResume()
        XCTAssertEqual(controller.pauseResumeTitle, "Pause")
    }

    @MainActor
    func testPlaybackBackwardSeekDoesNotChangePlayPauseState() {
        let player = FakeSpeakAudioPlayer()
        player.currentTime = 30
        player.isPlaying = false
        let controller = makeController(player: player, endSignals: SpeakCallLog())

        controller.skipBackward(by: SpeakPlaybackPosition.skipInterval)
        XCTAssertEqual(player.currentTime, 20)
        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(player.playCount, 0)
        XCTAssertEqual(player.pauseCount, 0)

        controller.skipBackward(by: SpeakPlaybackPosition.skipInterval)
        XCTAssertEqual(player.currentTime, 10)

        player.isPlaying = true
        controller.skipBackward(by: SpeakPlaybackPosition.skipInterval)
        XCTAssertEqual(player.currentTime, 0)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.pauseCount, 0)
    }

    @MainActor
    func testPlaybackForwardSeekAtTheEndWhilePlayingEndsTheTrack() {
        let player = FakeSpeakAudioPlayer()
        player.currentTime = 55
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.skipForward(by: SpeakPlaybackPosition.skipInterval)

        XCTAssertEqual(player.currentTime, 60)
        XCTAssertEqual(player.stopCount, 1)
        XCTAssertEqual(endSignals.recorded.count, 1)
        XCTAssertTrue(controller.didEnd)
    }

    @MainActor
    func testPlaybackForwardSeekAtTheEndWhilePausedKeepsPlayerPaused() {
        let player = FakeSpeakAudioPlayer()
        player.currentTime = 55
        player.isPlaying = false
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.skipForward(by: SpeakPlaybackPosition.skipInterval)

        XCTAssertEqual(player.currentTime, 60)
        XCTAssertEqual(player.stopCount, 0)
        XCTAssertTrue(endSignals.recorded.isEmpty)
        XCTAssertFalse(player.isPlaying)
        XCTAssertFalse(controller.didEnd)
    }

    @MainActor
    func testPlaybackForwardSeekShortOfTheEndKeepsState() {
        let player = FakeSpeakAudioPlayer()
        player.currentTime = 10
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.skipForward(by: SpeakPlaybackPosition.skipInterval)

        XCTAssertEqual(player.currentTime, 20)
        XCTAssertTrue(endSignals.recorded.isEmpty)
        XCTAssertTrue(player.isPlaying)
        XCTAssertEqual(player.stopCount, 0)
    }

    @MainActor
    func testPlaybackResumeAtTheEndEndsInsteadOfRestarting() {
        let player = FakeSpeakAudioPlayer()
        player.currentTime = 60
        player.isPlaying = false
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.togglePauseResume()

        XCTAssertEqual(player.playCount, 0, "play() at the end would restart the whole track")
        XCTAssertEqual(endSignals.recorded.count, 1)
        XCTAssertTrue(controller.didEnd)
    }

    @MainActor
    func testPlaybackEndOfTrackIsOneShot() {
        let player = FakeSpeakAudioPlayer()
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.handlePlaybackFinished()
        controller.handlePlaybackFinished()
        XCTAssertEqual(endSignals.recorded.count, 1)

        // Every later route is inert, whichever one ended the track first.
        controller.close()
        controller.skipForward(by: SpeakPlaybackPosition.skipInterval)
        controller.skipBackward(by: SpeakPlaybackPosition.skipInterval)
        player.isPlaying = true
        controller.togglePauseResume()

        XCTAssertEqual(endSignals.recorded.count, 1)
        XCTAssertEqual(player.stopCount, 1)
        XCTAssertEqual(player.playCount, 0)
        XCTAssertEqual(player.pauseCount, 0)
    }

    @MainActor
    func testPlaybackNaturalFinishFiresEndOfTrack() {
        let player = FakeSpeakAudioPlayer()
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.handlePlaybackFinished()

        XCTAssertEqual(endSignals.recorded.count, 1)
        XCTAssertTrue(controller.didEnd)
    }

    @MainActor
    func testPlaybackCloseStopsPlayerAndEndsTheTrack() {
        let player = FakeSpeakAudioPlayer()
        let endSignals = SpeakCallLog()
        let controller = makeController(player: player, endSignals: endSignals)

        controller.close()

        XCTAssertEqual(player.stopCount, 1)
        XCTAssertFalse(player.isPlaying)
        XCTAssertEqual(endSignals.recorded.count, 1)
        XCTAssertEqual(player.playCount, 0)
    }

    // MARK: panel and layout

    func testPanelConfigurationIsNonActivatingAndFloating() {
        let configuration = SpeakPanelConfiguration.controlsPanel

        XCTAssertTrue(configuration.styleMask.contains(.nonactivatingPanel))
        XCTAssertFalse(configuration.styleMask.contains(.closable))
        XCTAssertFalse(configuration.styleMask.contains(.resizable))
        XCTAssertEqual(configuration.level, .floating)
        XCTAssertTrue(configuration.isFloatingPanel)
        XCTAssertFalse(configuration.hidesOnDeactivate)
        XCTAssertTrue(configuration.becomesKeyOnlyIfNeeded)
        XCTAssertEqual(configuration.collectionBehavior, [.canJoinAllSpaces, .fullScreenAuxiliary])
    }

    func testControlsLayoutExposesExactlyFourControlsAndNoText() {
        XCTAssertEqual(
            SpeakControlsLayout.titles(pauseResumeTitle: "Pause"),
            ["Pause", "Back 10s", "Forward 10s", "Close"]
        )
        XCTAssertEqual(
            SpeakControlsLayout.titles(pauseResumeTitle: "Resume"),
            ["Resume", "Back 10s", "Forward 10s", "Close"]
        )
    }

    // MARK: service handler

    @MainActor
    func testAppDelegateImplementsServiceSelector() {
        let delegate = EchoAppDelegate()
        XCTAssertTrue(
            delegate.responds(to: NSSelectorFromString("\(SpeakWithEchoService.messageName):userData:error:"))
        )
    }

    @MainActor
    func testRegisterServicesProviderSetsNSAppServicesProvider() {
        // In a plain XCTest process `NSApp` is nil until `NSApplication.shared` is touched,
        // and assigning through a nil `NSApp` traps.
        _ = NSApplication.shared
        XCTAssertNotNil(NSApp)

        let delegate = EchoAppDelegate()
        delegate.registerServicesProvider()

        XCTAssertTrue((NSApp.servicesProvider as AnyObject?) === delegate)
    }

    @MainActor
    func testServiceHandlerReportsEmptySelectionThroughErrorOutParameter() {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()
        let presenter = SpeakAudioPresenter()
        let coordinator = makeCoordinator(
            presenter: presenter,
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in
                XCTFail("must not summarise a rejected selection")
                return .success("summary")
            },
            synthesize: { _ in
                XCTFail("must not synthesise a rejected selection")
                return .success(Data())
            },
            play: { _ in
                XCTFail("must not play a rejected selection")
                return .started
            }
        )
        let delegate = EchoAppDelegate(speakCoordinator: coordinator, presenter: presenter)

        let pasteboard = NSPasteboard(name: NSPasteboard.Name("EchoTests.emptySelection"))
        pasteboard.clearContents()
        pasteboard.setString("", forType: .string)

        var err: NSString?
        delegate.speakWithEcho(pasteboard, userData: "", error: &err)

        XCTAssertEqual(err as String?, SpeakWithEchoError.emptySelection.shortReason)
        XCTAssertEqual(calls.recorded, [])
        XCTAssertEqual(statuses.count(withPrefix: "Status: speak with echo failed"), 1)
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
        XCTAssertTrue(statuses.contains(SpeakWithEchoError.emptySelection.shortReason))
        XCTAssertTrue(logs.contains(SpeakWithEchoError.emptySelection.shortReason))
    }

    @MainActor
    func testServiceHandlerReportsOversizeSelectionThroughErrorOutParameter() {
        let calls = SpeakCallLog()
        let statuses = SpeakCallLog()
        let logs = SpeakCallLog()
        let presenter = SpeakAudioPresenter()
        let coordinator = makeCoordinator(
            presenter: presenter,
            calls: calls,
            statuses: statuses,
            logs: logs,
            summarize: { _ in
                XCTFail("must not summarise a rejected selection")
                return .success("summary")
            },
            synthesize: { _ in
                XCTFail("must not synthesise a rejected selection")
                return .success(Data())
            },
            play: { _ in
                XCTFail("must not play a rejected selection")
                return .started
            }
        )
        let delegate = EchoAppDelegate(speakCoordinator: coordinator, presenter: presenter)

        let overBoundary = SpeakWithEchoSelection.maximumCharacters + 1
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("EchoTests.oversizeSelection"))
        pasteboard.clearContents()
        pasteboard.setString(String(repeating: "a", count: overBoundary), forType: .string)

        var err: NSString?
        delegate.speakWithEcho(pasteboard, userData: "", error: &err)

        let message = err as String?
        XCTAssertEqual(
            message,
            SpeakWithEchoError.selectionTooLong(characterCount: overBoundary).shortReason
        )
        XCTAssertTrue(message?.contains("\(overBoundary)") == true, "the message must name the length")
        XCTAssertTrue(
            message?.contains("\(SpeakWithEchoSelection.maximumCharacters)") == true,
            "the message must name the limit"
        )
        XCTAssertEqual(calls.recorded, [])
        XCTAssertEqual(statuses.count(withPrefix: "Status: speak with echo failed"), 1)
        XCTAssertEqual(logs.count(withPrefix: "speak_with_echo_failed"), 1)
    }

    // MARK: service contract

    func testServiceConstantsMatchPlistContract() {
        XCTAssertEqual(SpeakWithEchoService.menuName, "Speak with Echo")
        XCTAssertEqual(SpeakWithEchoService.messageName, "speakWithEcho")
    }

    // MARK: helpers

    /// Builds a coordinator whose three stages are the injected closures, and whose
    /// status/log channels record instead of writing the diagnostics log.
    @MainActor
    private func makeCoordinator(
        presenter: SpeakAudioPresenter,
        calls: SpeakCallLog,
        statuses: SpeakCallLog,
        logs: SpeakCallLog,
        config: AppConfig? = AppConfig(geminiProject: "proj"),
        summarize: @escaping @Sendable (String) async -> Result<String, SpeakWithEchoError>,
        synthesize: @escaping @Sendable (String) async -> Result<Data, SpeakWithEchoError>,
        play: @escaping @Sendable (Data) async -> SpeakPlaybackStart,
        isPlaybackActive: (() -> Bool)? = nil
    ) -> SpeakWithEchoCoordinator {
        SpeakWithEchoCoordinator(
            presenter: presenter,
            onStatus: { statuses.record($0) },
            log: { logs.record($0) },
            loadConfig: { config },
            makeDependencies: { _, _ in
                SpeakWithEchoDependencies(
                    summarize: { text in
                        calls.record("summarize")
                        return await summarize(text)
                    },
                    synthesize: { text in
                        calls.record("synthesize")
                        return await synthesize(text)
                    },
                    play: { data in
                        calls.record("play")
                        return await play(data)
                    }
                )
            },
            isPlaybackActive: isPlaybackActive
        )
    }

    @MainActor
    private func makeController(player: FakeSpeakAudioPlayer, endSignals: SpeakCallLog) -> SpeakPlaybackController {
        SpeakPlaybackController(player: player) { endSignals.record("end") }
    }

    /// The run is detached, so a test waits for the injected closures to report progress
    /// rather than assuming a scheduling hop.
    @MainActor
    private func waitFor(_ description: String, _ condition: () -> Bool) async {
        for _ in 0 ..< 10_000 {
            if condition() {
                return
            }
            await Task.yield()
        }

        XCTFail("timed out waiting for \(description)")
    }

    @MainActor
    private func waitForCalls(_ count: Int, in calls: SpeakCallLog) async {
        await waitFor("\(count) injected call(s)") { calls.recorded.count >= count }
    }

    @MainActor
    private func waitForFailure(in logs: SpeakCallLog) async {
        await waitFor("the failure line") { logs.count(withPrefix: "speak_with_echo_failed") >= 1 }
    }

    @MainActor
    private func waitForStatus(_ status: String, in statuses: SpeakCallLog) async {
        await waitFor("the status \(status)") { statuses.contains(status) }
    }
}

/// Lock-guarded recorder: the injected dependency closures are `@Sendable` and run off
/// the main actor, so a test cannot record through plain mutable state.
private final class SpeakCallLog: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String] = []

    func record(_ entry: String) {
        lock.lock()
        defer { lock.unlock() }
        entries.append(entry)
    }

    var recorded: [String] {
        lock.lock()
        defer { lock.unlock() }
        return entries
    }

    func contains(_ needle: String) -> Bool {
        recorded.contains { $0.contains(needle) }
    }

    func count(withPrefix prefix: String) -> Int {
        recorded.filter { $0.hasPrefix(prefix) }.count
    }
}

/// A switchable flag for the injected `isPlaybackActive` seam.
private final class SpeakFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Bool

    init(_ value: Bool) {
        self.value = value
    }

    var isSet: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return value
        }
        set {
            lock.lock()
            value = newValue
            lock.unlock()
        }
    }
}

/// One-shot async gate: the injected stage parks inside it until the test opens it, so
/// "a second invocation while the first is still in flight" is a real window.
private final class SpeakGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var isOpen = false

    func wait() async {
        await withCheckedContinuation { continuation in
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
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume()
    }
}

/// The fake player. A main-actor fake must declare the isolated conformance, or the
/// witness cannot satisfy the protocol's nonisolated requirements.
@MainActor
private final class FakeSpeakAudioPlayer: @MainActor SpeakAudioPlaying {
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 60
    var isPlaying: Bool = true

    private(set) var playCount = 0
    private(set) var pauseCount = 0
    private(set) var stopCount = 0

    func play() -> Bool {
        playCount += 1
        isPlaying = true
        return true
    }

    func pause() {
        pauseCount += 1
        isPlaying = false
    }

    func stop() {
        stopCount += 1
        isPlaying = false
    }
}

import Foundation
import XCTest

@testable import Erlo

final class SpeechServiceTests: OfflineTestCase {
    private static func ok(_ json: String) -> (Data, URLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://aiplatform.googleapis.com")!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data(json.utf8), response)
    }

    private static func status(_ code: Int, _ json: String) -> (Data, URLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://aiplatform.googleapis.com")!, statusCode: code, httpVersion: nil, headerFields: nil)!
        return (Data(json.utf8), response)
    }

    private func summarizer(
        tokenProvider: @escaping @Sendable () async throws -> String = { "test-token" },
        dataLoader: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) -> VertexSummarizer {
        VertexSummarizer(project: "proj", location: "global", tokenProvider: tokenProvider, dataLoader: dataLoader)
    }

    private func synthesizer(
        voice: String? = VertexSpeechSynthesizer.defaultVoice,
        tokenProvider: @escaping @Sendable () async throws -> String = { "test-token" },
        dataLoader: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) -> VertexSpeechSynthesizer {
        VertexSpeechSynthesizer(project: "proj", location: "global", voice: voice, tokenProvider: tokenProvider, dataLoader: dataLoader)
    }

    private static func audioJSON(mime: String = "audio/wav", bytes: Data = Data("RIFFfakewav".utf8)) -> String {
        #"{"candidates":[{"content":{"parts":[{"inlineData":{"mimeType":"\#(mime)","data":"\#(bytes.base64EncodedString())"}}]}}]}"#
    }

    // MARK: SpeakError

    func testSpeakErrorShortReasons() {
        XCTAssertEqual(SpeakError.emptySelection.shortReason, "nothing selected")
        XCTAssertEqual(SpeakError.notConfigured("set project").shortReason, "set project")
        XCTAssertEqual(SpeakError.transportUnavailable.shortReason, "network request failed")
        XCTAssertEqual(SpeakError.api(statusCode: 403, reason: "PERMISSION_DENIED").shortReason, "PERMISSION_DENIED")
        XCTAssertEqual(SpeakError.api(statusCode: 500, reason: "").shortReason, "HTTP 500")
        XCTAssertEqual(SpeakError.malformedResponse.shortReason, "unreadable API response")
        XCTAssertEqual(SpeakError.audioWriteFailed.shortReason, "could not save speech audio")
    }

    func testAuthErrorMapsToActionableApiError() {
        XCTAssertEqual(
            SpeakError.map(authError: VertexTokenProvider.VertexAuthError.malformedTokenResponse),
            .malformedResponse
        )
        guard case let .api(statusCode, reason) = SpeakError.map(authError: VertexTokenProvider.VertexAuthError.adcMissing) else {
            return XCTFail("expected api failure")
        }
        XCTAssertEqual(statusCode, 401)
        XCTAssertTrue(reason.contains("ADC missing"))
    }

    // MARK: summary model is pinned (DEC-025)

    func testSummarizerConfigInitPinsSummaryModelIgnoringTranscriptionModel() {
        let config = AppConfig(
            provider: .gemini,
            geminiProject: "proj",
            geminiLocation: "global",
            geminiModel: "gemini-3.8-flash" // the user's transcription model, must NOT be used for summary
        )
        let summarizer = VertexSummarizer(config: config)
        XCTAssertEqual(summarizer.model, "gemini-3.5-flash")
        XCTAssertEqual(summarizer.project, "proj")
    }

    // MARK: summarizer request body

    func testSummarizerRequestBodyHasPromptTextAndThinkingBudgetZero() throws {
        let body = VertexSummarizer.requestBody(text: "hello world")
        let root = try JSONSerialization.jsonObject(with: body) as! [String: Any]
        let gen = root["generationConfig"] as! [String: Any]
        let thinking = gen["thinkingConfig"] as! [String: Any]
        XCTAssertEqual(thinking["thinkingBudget"] as? Int, 0)

        let text = (((root["contents"] as! [[String: Any]])[0]["parts"] as! [[String: Any]])[0]["text"] as! String)
        XCTAssertTrue(text.contains("executive summary"))
        XCTAssertTrue(text.contains("one third"))
        XCTAssertTrue(text.hasSuffix("hello world"))
    }

    // MARK: summarize flow

    func testSummarizeSuccessReturnsTrimmedSummaryAndTargetsSummaryModel() async {
        let summarizer = summarizer { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://aiplatform.googleapis.com/v1/projects/proj/locations/global/publishers/google/models/gemini-3.5-flash:generateContent"
            )
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            return Self.ok(#"{"candidates":[{"content":{"parts":[{"text":"  the gist  "}]}}]}"#)
        }

        let result = await summarizer.summarize(text: "a long passage of text")
        XCTAssertEqual(try? result.get(), "the gist")
    }

    func testSummarizeEmptyTextReturnsEmptySelectionWithoutNetwork() async {
        let summarizer = summarizer { _ in
            XCTFail("must not reach the network for empty text")
            return Self.ok("{}")
        }
        let result = await summarizer.summarize(text: "   ")
        XCTAssertEqual(result, .failure(.emptySelection))
    }

    func testSummarizeApiErrorMapsToApiFailure() async {
        let summarizer = summarizer { _ in
            Self.status(429, #"{"error":{"code":429,"status":"RESOURCE_EXHAUSTED"}}"#)
        }
        let result = await summarizer.summarize(text: "text")
        XCTAssertEqual(result, .failure(.api(statusCode: 429, reason: "RESOURCE_EXHAUSTED")))
    }

    func testSummarizeAuthFailureMapsToApiError() async {
        let summarizer = summarizer(
            tokenProvider: { throw VertexTokenProvider.VertexAuthError.adcMissing }
        ) { _ in
            XCTFail("must not reach the network when auth fails")
            return Self.ok("{}")
        }
        let result = await summarizer.summarize(text: "text")
        guard case let .failure(.api(statusCode, _)) = result else {
            return XCTFail("expected api failure, got \(result)")
        }
        XCTAssertEqual(statusCode, 401)
    }

    func testSummarizeTransportErrorMapsToTransportUnavailable() async {
        let summarizer = summarizer { _ in throw URLError(.notConnectedToInternet) }
        let result = await summarizer.summarize(text: "text")
        XCTAssertEqual(result, .failure(.transportUnavailable))
    }

    func testSummarizeEmptyCandidateMapsToMalformed() async {
        let summarizer = summarizer { _ in Self.ok(#"{"candidates":[]}"#) }
        let result = await summarizer.summarize(text: "text")
        XCTAssertEqual(result, .failure(.malformedResponse))
    }

    // MARK: synthesizer

    func testSynthesizerConfigInitUsesTtsModelAndDefaultVoice() {
        let config = AppConfig(provider: .gemini, geminiProject: "proj", geminiLocation: "global")
        let synth = VertexSpeechSynthesizer(config: config)
        XCTAssertEqual(synth.model, "gemini-3.8-flash-tts")
        XCTAssertEqual(synth.voice, "Kore")
    }

    func testSynthesizerRequestBodyHasAudioModalityAndVoice() throws {
        let body = VertexSpeechSynthesizer.requestBody(text: "say this", voice: "Kore")
        let root = try JSONSerialization.jsonObject(with: body) as! [String: Any]
        let gen = root["generationConfig"] as! [String: Any]
        XCTAssertEqual(gen["responseModalities"] as? [String], ["AUDIO"])
        let speech = gen["speechConfig"] as! [String: Any]
        let voiceConfig = speech["voiceConfig"] as! [String: Any]
        let prebuilt = voiceConfig["prebuiltVoiceConfig"] as! [String: Any]
        XCTAssertEqual(prebuilt["voiceName"] as? String, "Kore")

        let text = (((root["contents"] as! [[String: Any]])[0]["parts"] as! [[String: Any]])[0]["text"] as! String)
        XCTAssertEqual(text, "say this")
    }

    func testSynthesizerRequestBodyOmitsSpeechConfigWhenVoiceNil() throws {
        let body = VertexSpeechSynthesizer.requestBody(text: "hi", voice: nil)
        let root = try JSONSerialization.jsonObject(with: body) as! [String: Any]
        let gen = root["generationConfig"] as! [String: Any]
        XCTAssertNil(gen["speechConfig"])
        XCTAssertEqual(gen["responseModalities"] as? [String], ["AUDIO"])
    }

    func testExtractAudioDecodesInlineAudioPart() {
        let bytes = Data([0x52, 0x49, 0x46, 0x46, 0x01, 0x02])
        let json = Self.audioJSON(bytes: bytes)
        XCTAssertEqual(VertexSpeechSynthesizer.extractAudio(from: Data(json.utf8)), bytes)
    }

    func testExtractAudioReturnsNilWhenNoAudioPart() {
        let json = #"{"candidates":[{"content":{"parts":[{"text":"not audio"}]}}]}"#
        XCTAssertNil(VertexSpeechSynthesizer.extractAudio(from: Data(json.utf8)))
    }

    func testSynthesizeSuccessReturnsAudioBytesAndTargetsTtsModel() async {
        let bytes = Data("RIFFwav-bytes".utf8)
        let synth = synthesizer { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://aiplatform.googleapis.com/v1/projects/proj/locations/global/publishers/google/models/gemini-3.8-flash-tts:generateContent"
            )
            return Self.ok(Self.audioJSON(bytes: bytes))
        }
        let result = await synth.synthesize(text: "the gist")
        XCTAssertEqual(try? result.get(), bytes)
    }

    func testSynthesizeMissingAudioMapsToMalformed() async {
        let synth = synthesizer { _ in Self.ok(#"{"candidates":[{"content":{"parts":[{"text":"no audio"}]}}]}"#) }
        let result = await synth.synthesize(text: "the gist")
        XCTAssertEqual(result, .failure(.malformedResponse))
    }

    // MARK: pipeline

    func testPipelineNotConfiguredWhenProjectEmptyWithoutNetwork() async {
        let summarizer = summarizer { _ in
            XCTFail("must not summarize when no project is configured")
            return Self.ok("{}")
        }
        let synth = synthesizer { _ in Self.ok("{}") }
        let pipeline = SpeechPipeline(summarizer: summarizer, synthesizer: synth, hasProject: false)
        let result = await pipeline.speak(text: "hello")
        guard case .failure(.notConfigured) = result else {
            return XCTFail("expected notConfigured, got \(result)")
        }
    }

    func testPipelineEmptyTextReturnsEmptySelection() async {
        let summarizer = summarizer { _ in Self.ok("{}") }
        let synth = synthesizer { _ in Self.ok("{}") }
        let pipeline = SpeechPipeline(summarizer: summarizer, synthesizer: synth, hasProject: true)
        let result = await pipeline.speak(text: " \n ")
        XCTAssertEqual(result, .failure(.emptySelection))
    }

    func testPipelineSuccessWritesWavFileAndReturnsURL() async throws {
        let bytes = Data("RIFFcomplete-wav".utf8)
        let summarizer = summarizer { _ in Self.ok(#"{"candidates":[{"content":{"parts":[{"text":"gist"}]}}]}"#) }
        let synth = synthesizer { _ in Self.ok(Self.audioJSON(bytes: bytes)) }
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let pipeline = SpeechPipeline(summarizer: summarizer, synthesizer: synth, hasProject: true, temporaryDirectory: directory)

        let result = await pipeline.speak(text: "a long passage")
        let url = try XCTUnwrap(try? result.get())
        XCTAssertEqual(url.pathExtension, "wav")
        XCTAssertEqual(try Data(contentsOf: url), bytes)
        try? FileManager.default.removeItem(at: url)
    }

    func testPipelineSummarizeFailureShortCircuitsSynthesis() async {
        let summarizer = summarizer { _ in Self.status(403, #"{"error":{"status":"PERMISSION_DENIED"}}"#) }
        let synth = synthesizer { _ in
            XCTFail("synthesis must not run when summary fails")
            return Self.ok("{}")
        }
        let pipeline = SpeechPipeline(summarizer: summarizer, synthesizer: synth, hasProject: true)
        let result = await pipeline.speak(text: "a long passage")
        XCTAssertEqual(result, .failure(.api(statusCode: 403, reason: "PERMISSION_DENIED")))
    }
}

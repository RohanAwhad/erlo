import Foundation
import XCTest

@testable import Echo

/// Offline tests for the Speak with Echo backend seam. Every network path is
/// driven through injected `TokenProvider`/`DataLoader` closures, so nothing here
/// opens a socket or reads ADC.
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

    // MARK: service contract

    func testServiceConstantsMatchPlistContract() {
        XCTAssertEqual(SpeakWithEchoService.menuName, "Speak with Echo")
        XCTAssertEqual(SpeakWithEchoService.messageName, "speakWithEcho")
    }
}

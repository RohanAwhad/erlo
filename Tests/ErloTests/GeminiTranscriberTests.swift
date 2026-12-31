import Foundation
import XCTest

@testable import Erlo

final class GeminiTranscriberTests: OfflineTestCase {
    private var audioURL: URL!

    override func setUp() {
        super.setUp()
        audioURL = try! TestPaths.makeDirectory()
            .appendingPathComponent("erlo-gemini-\(UUID().uuidString).m4a")
        try? Data("fake-audio".utf8).write(to: audioURL)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: audioURL.deletingLastPathComponent())
        super.tearDown()
    }

    private func make(
        tokenProvider: @escaping @Sendable () async throws -> String = { "test-token" },
        dataLoader: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) -> VertexGeminiTranscriber {
        VertexGeminiTranscriber(
            project: "proj",
            location: "global",
            model: "gemini-2.5-flash",
            tokenProvider: tokenProvider,
            dataLoader: dataLoader
        )
    }

    private static func ok(_ json: String) -> (Data, URLResponse) {
        let response = HTTPURLResponse(url: URL(string: "https://aiplatform.googleapis.com")!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data(json.utf8), response)
    }

    // MARK: pure parsing

    func testExtractTextJoinsTextPartsAndIgnoresNonText() {
        let json = #"{"candidates":[{"content":{"parts":[{"text":"hello "},{"thoughtSignature":"abc"},{"text":"world"}]}}]}"#
        XCTAssertEqual(VertexGeminiTranscriber.extractText(from: Data(json.utf8)), "hello world")
    }

    func testExtractTextReturnsNilWhenNoCandidates() {
        let json = #"{"candidates":[]}"#
        XCTAssertNil(VertexGeminiTranscriber.extractText(from: Data(json.utf8)))
    }

    func testFailureReasonPrefersStatus() {
        let json = #"{"error":{"code":403,"message":"denied","status":"PERMISSION_DENIED"}}"#
        XCTAssertEqual(VertexGeminiTranscriber.failureReason(statusCode: 403, body: Data(json.utf8)), "PERMISSION_DENIED")
    }

    func testFailureReasonFallsBackToMessageThenStatusCode() {
        let onlyMessage = #"{"error":{"message":"boom"}}"#
        XCTAssertEqual(VertexGeminiTranscriber.failureReason(statusCode: 500, body: Data(onlyMessage.utf8)), "boom")
        XCTAssertEqual(VertexGeminiTranscriber.failureReason(statusCode: 500, body: Data("not json".utf8)), "HTTP 500")
    }

    func testRequestBodyHasInlineAudioPromptAndThinkingBudgetZero() throws {
        let body = VertexGeminiTranscriber.requestBody(mimeType: "audio/mp4", audioData: Data("abc".utf8))
        let root = try JSONSerialization.jsonObject(with: body) as! [String: Any]
        let gen = root["generationConfig"] as! [String: Any]
        let thinking = gen["thinkingConfig"] as! [String: Any]
        XCTAssertEqual(thinking["thinkingBudget"] as? Int, 0)

        let parts = ((root["contents"] as! [[String: Any]])[0]["parts"] as! [[String: Any]])
        let inline = parts[0]["inlineData"] as! [String: Any]
        XCTAssertEqual(inline["mimeType"] as? String, "audio/mp4")
        XCTAssertEqual(inline["data"] as? String, Data("abc".utf8).base64EncodedString())
        XCTAssertEqual(parts[1]["text"] as? String, VertexGeminiTranscriber.prompt)
    }

    // MARK: transcribe flow

    func testSuccessReturnsTextAndBuildsCorrectRequest() async {
        let transcriber = make { request in
            XCTAssertEqual(
                request.url?.absoluteString,
                "https://aiplatform.googleapis.com/v1/projects/proj/locations/global/publishers/google/models/gemini-2.5-flash:generateContent"
            )
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            return Self.ok(#"{"candidates":[{"content":{"parts":[{"text":"  transcribed words  "}]}}]}"#)
        }

        let result = await transcriber.transcribe(audioURL: audioURL)
        XCTAssertEqual(try? result.get(), "transcribed words")
    }

    func testApiErrorMapsToApiFailureWithStatus() async {
        let transcriber = make { _ in
            let response = HTTPURLResponse(url: URL(string: "https://aiplatform.googleapis.com")!, statusCode: 403, httpVersion: nil, headerFields: nil)!
            return (Data(#"{"error":{"code":403,"status":"PERMISSION_DENIED"}}"#.utf8), response)
        }

        let result = await transcriber.transcribe(audioURL: audioURL)
        XCTAssertEqual(result, .failure(.api(statusCode: 403, reason: "PERMISSION_DENIED")))
    }

    func testAuthFailureMapsToActionableApiError() async {
        let transcriber = make(
            tokenProvider: { throw VertexTokenProvider.VertexAuthError.adcMissing }
        ) { _ in
            XCTFail("must not reach the network when auth fails")
            return Self.ok("{}")
        }

        let result = await transcriber.transcribe(audioURL: audioURL)
        guard case let .failure(.api(statusCode, reason)) = result else {
            return XCTFail("expected api failure, got \(result)")
        }
        XCTAssertEqual(statusCode, 401)
        XCTAssertTrue(reason.contains("ADC missing"))
    }

    func testTransportErrorMapsToTransportUnavailable() async {
        let transcriber = make { _ in throw URLError(.notConnectedToInternet) }
        let result = await transcriber.transcribe(audioURL: audioURL)
        XCTAssertEqual(result, .failure(.transportUnavailable))
    }

    func testMissingAudioReturnsAudioUnreadable() async {
        let missing = TestPaths.root.appendingPathComponent("erlo-missing-\(UUID().uuidString).m4a")
        let transcriber = make { _ in
            XCTFail("must not reach the network when audio is unreadable")
            return Self.ok("{}")
        }

        let result = await transcriber.transcribe(audioURL: missing)
        XCTAssertEqual(result, .failure(.audioUnreadable))
    }
}

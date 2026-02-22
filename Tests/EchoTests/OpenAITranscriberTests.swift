import Foundation
import XCTest

@testable import Echo

final class OpenAITranscriberTests: XCTestCase {
    func testGivenSuccessFixtureWhenTranscribeThenReturnsDecodedText() async {
        let successData = fixtureData(named: "transcription_success.json")
        let audioURL = makeAudioFixtureFile()
        defer {
            try? FileManager.default.removeItem(at: audioURL)
        }

        let transcriber = OpenAITranscriber(config: testConfig) { request in
            XCTAssertEqual(request.url?.absoluteString, "https://example.test/v1/audio/transcriptions")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-api-key")

            let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
            XCTAssertTrue(contentType.contains("multipart/form-data; boundary="))

            let bodyText = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
            XCTAssertTrue(bodyText.contains("Content-Disposition: form-data; name=\"model\""))
            XCTAssertTrue(bodyText.contains("test-model"))
            XCTAssertTrue(bodyText.contains("name=\"file\"; filename=\"\(audioURL.lastPathComponent)\""))

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (successData, response)
        }

        let text = await transcriber.transcribe(audioURL: audioURL)
        XCTAssertEqual(text, "fixture transcript")
    }

    func testGivenNon2xxFixtureWhenTranscribeThenReturnsNil() async {
        let errorData = fixtureData(named: "transcription_error.json")
        let audioURL = makeAudioFixtureFile()
        defer {
            try? FileManager.default.removeItem(at: audioURL)
        }

        let transcriber = OpenAITranscriber(config: testConfig) { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 401,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            return (errorData, response)
        }

        let text = await transcriber.transcribe(audioURL: audioURL)
        XCTAssertNil(text)
    }

    private var testConfig: AppConfig {
        AppConfig(
            apiKey: "test-api-key",
            model: "test-model",
            endpoint: URL(string: "https://example.test/v1/audio/transcriptions")!
        )
    }

    private func makeAudioFixtureFile() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("echo-test-\(UUID().uuidString).m4a")
        try? Data("fixture-audio-data".utf8).write(to: url)
        return url
    }

    private func fixtureData(named fileName: String) -> Data {
        let name = fileName.replacingOccurrences(of: ".json", with: "")
        let url = Bundle.module.url(forResource: fileName, withExtension: nil)
            ?? Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")

        guard let url else {
            XCTFail("Missing fixture: \(fileName)")
            return Data()
        }

        guard let data = try? Data(contentsOf: url) else {
            XCTFail("Could not read fixture: \(fileName)")
            return Data()
        }

        return data
    }
}

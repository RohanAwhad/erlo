import Foundation
import XCTest

@testable import Echo

private final class CallCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    func increment() {
        lock.lock(); value += 1; lock.unlock()
    }

    var count: Int {
        lock.lock(); defer { lock.unlock() }; return value
    }
}

final class VertexAuthTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("echo-adc-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    private func writeADC(_ json: String) -> URL {
        let url = tempDir.appendingPathComponent("adc.json")
        try! json.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func tokenResponse(_ token: String, expiresIn: Int) -> (Data, URLResponse) {
        let body = Data(#"{"access_token":"\#(token)","expires_in":\#(expiresIn),"token_type":"Bearer"}"#.utf8)
        let response = HTTPURLResponse(url: URL(string: "https://oauth2.googleapis.com/token")!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (body, response)
    }

    private let validADC = #"{"client_id":"cid","client_secret":"secret","refresh_token":"rtok","type":"authorized_user"}"#

    func testRefreshReturnsTokenAndSendsRefreshGrant() async throws {
        let adc = writeADC(validADC)
        let provider = VertexTokenProvider(adcURL: adc) { request in
            let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
            XCTAssertTrue(body.contains("grant_type=refresh_token"))
            XCTAssertTrue(body.contains("refresh_token=rtok"))
            XCTAssertTrue(body.contains("client_id=cid"))
            XCTAssertEqual(request.url?.absoluteString, "https://oauth2.googleapis.com/token")
            return Self.tokenResponse("access-xyz", expiresIn: 3600)
        }

        let token = try await provider.accessToken()
        XCTAssertEqual(token, "access-xyz")
    }

    func testTokenIsCachedUntilNearExpiry() async throws {
        let adc = writeADC(validADC)
        let counter = CallCounter()
        let provider = VertexTokenProvider(adcURL: adc) { _ in
            counter.increment()
            return Self.tokenResponse("tok", expiresIn: 3600)
        }

        let base = Date(timeIntervalSince1970: 1_000_000)
        _ = try await provider.accessToken(now: base)
        _ = try await provider.accessToken(now: base.addingTimeInterval(10))
        XCTAssertEqual(counter.count, 1, "second call within expiry must use the cached token")

        _ = try await provider.accessToken(now: base.addingTimeInterval(3600))
        XCTAssertEqual(counter.count, 2, "call past expiry must refresh")
    }

    func testMissingADCThrowsAdcMissing() async {
        let provider = VertexTokenProvider(adcURL: tempDir.appendingPathComponent("nope.json")) { _ in
            XCTFail("must not reach the network when ADC is missing")
            return Self.tokenResponse("x", expiresIn: 1)
        }

        await assertThrows(provider) { error in
            XCTAssertEqual(error, .adcMissing)
        }
    }

    func testUnsupportedCredentialTypeThrows() async {
        let adc = writeADC(#"{"client_id":"c","client_secret":"s","refresh_token":"r","type":"service_account"}"#)
        let provider = VertexTokenProvider(adcURL: adc) { _ in
            XCTFail("must not refresh an unsupported credential type")
            return Self.tokenResponse("x", expiresIn: 1)
        }

        await assertThrows(provider) { error in
            XCTAssertEqual(error, .unsupportedCredentialType("service_account"))
        }
    }

    func testRefreshFailureSurfacesReason() async {
        let adc = writeADC(validADC)
        let provider = VertexTokenProvider(adcURL: adc) { _ in
            let body = Data(#"{"error":"invalid_grant","error_description":"expired"}"#.utf8)
            let response = HTTPURLResponse(url: URL(string: "https://oauth2.googleapis.com/token")!, statusCode: 400, httpVersion: nil, headerFields: nil)!
            return (body, response)
        }

        await assertThrows(provider) { error in
            XCTAssertEqual(error, .refreshFailed(statusCode: 400, reason: "invalid_grant"))
        }
    }

    private func assertThrows(
        _ provider: VertexTokenProvider,
        _ check: (VertexTokenProvider.VertexAuthError) -> Void,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            _ = try await provider.accessToken()
            XCTFail("expected an error", file: file, line: line)
        } catch let error as VertexTokenProvider.VertexAuthError {
            check(error)
        } catch {
            XCTFail("unexpected error type: \(error)", file: file, line: line)
        }
    }
}

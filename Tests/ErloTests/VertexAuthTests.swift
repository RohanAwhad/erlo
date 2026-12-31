import Foundation
import XCTest

@testable import Erlo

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
        tempDir = try! TestPaths.makeDirectory()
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

    func testConnectionRefreshUsesRealFormEncoderAndFiniteTimeout() async {
        let adc = writeADC(#"{"client_id":"c+id","client_secret":"s&secret","refresh_token":"r=tok","type":"authorized_user"}"#)
        let provider = VertexTokenProvider(adcURL: adc, http: { request in
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.url?.absoluteString, "https://oauth2.googleapis.com/token")
            XCTAssertEqual(request.timeoutInterval, 15)
            let body = String(decoding: request.httpBody ?? Data(), as: UTF8.self)
            XCTAssertTrue(body.contains("client_id=c%2Bid"))
            XCTAssertTrue(body.contains("client_secret=s%26secret"))
            XCTAssertTrue(body.contains("refresh_token=r%3Dtok"))
            XCTAssertTrue(body.contains("grant_type=refresh_token"))
            return .success(ProbeHTTPReply(data: Data(#"{"access_token":"safe-token","expires_in":3600}"#.utf8), statusCode: 200))
        })
        let result = await provider.connectionToken()
        XCTAssertEqual(result, .success("safe-token"))
    }

    func testADCContentChangeInvalidatesOpaqueContextAndTokenCache() async throws {
        let adc = writeADC(validADC)
        let counter = CallCounter()
        let provider = VertexTokenProvider(adcURL: adc, http: { _ in
            counter.increment()
            return .success(ProbeHTTPReply(data: Data(#"{"access_token":"token","expires_in":3600}"#.utf8), statusCode: 200))
        })
        let firstContext = await provider.credentialContext()
        let base = Date(timeIntervalSince1970: 1_000_000)
        _ = await provider.connectionToken(now: base)
        _ = await provider.connectionToken(now: base.addingTimeInterval(5))
        XCTAssertEqual(counter.count, 1)
        try validADC.replacingOccurrences(of: "rtok", with: "changed-refresh").write(to: adc, atomically: true, encoding: .utf8)
        let secondContext = await provider.credentialContext()
        XCTAssertNotEqual(firstContext, secondContext)
        _ = await provider.connectionToken(now: base.addingTimeInterval(10))
        XCTAssertEqual(counter.count, 2)
        try FileManager.default.removeItem(at: adc)
        let missing = await provider.connectionToken()
        XCTAssertEqual(missing, .failure(.adcMissing))
        XCTAssertEqual(counter.count, 2)
    }

    func testADCChangeDuringRefreshCannotBlessOldCredentialToken() async {
        let adc = writeADC(validADC)
        let changed = validADC.replacingOccurrences(of: "rtok", with: "replacement")
        let provider = VertexTokenProvider(adcURL: adc, http: { _ in
            try! Data(changed.utf8).write(to: adc, options: .atomic)
            return .success(ProbeHTTPReply(data: Data(#"{"access_token":"old-context-token","expires_in":3600}"#.utf8), statusCode: 200))
        })
        let result = await provider.connectionToken()
        XCTAssertEqual(result, .failure(.authContextChanged))
        let fresh = await provider.connectionToken()
        XCTAssertEqual(fresh, .success("old-context-token"), "second request was made against the changed ADC context")
    }

    func testRealShapedUnsupportedADCTypesAreRejectedBeforeAuthorizedUserFieldsOrRefresh() async {
        let cases = [
            ("service_account", #"{"type":"service_account","project_id":"synthetic-project","private_key_id":"synthetic-id","private_key":"not-a-real-private-key","client_email":"fixture@synthetic.invalid","client_id":"123","token_uri":"https://oauth2.googleapis.com/token"}"#),
            ("external_account", #"{"type":"external_account","audience":"//iam.googleapis.com/projects/123/locations/global/workloadIdentityPools/fixture/providers/fixture","subject_token_type":"urn:ietf:params:oauth:token-type:jwt","token_url":"https://sts.googleapis.com/v1/token","credential_source":{"file":"/synthetic/do-not-read"}}"#),
        ]
        for (type, json) in cases {
            let adc = writeADC(json)
            let counter = CallCounter()
            let provider = VertexTokenProvider(adcURL: adc, http: { _ in
                counter.increment()
                XCTFail("unsupported ADC must not refresh or access an external credential source")
                return .failure(.transport)
            })
            let result = await provider.connectionToken()
            XCTAssertEqual(result, .failure(.adcUnsupported), type)
            await assertThrows(provider) { error in
                XCTAssertEqual(error, .unsupportedCredentialType(type))
            }
            XCTAssertEqual(counter.count, 0)
        }
    }

    func testConnectionADCErrorMatrixNeverTouchesNetwork() async throws {
        for (contents, failure) in [("bad json", ConnectionFailure.adcUnreadable),
            (#"{"client_id":"c","client_secret":"s","refresh_token":"r","type":"service_account"}"#, .adcUnsupported),
            (#"{"client_id":"","client_secret":"s","refresh_token":"r","type":"authorized_user"}"#, .adcUnreadable),
            (#"{"type":"authorized_user","client_id":"c"}"#, .adcUnreadable),
            (#"{"type":"authorized_user","client_id":"c","client_secret":"s"}"#, .adcUnreadable),
            (#"{"type":"authorized_user","client_id":"c","refresh_token":"r"}"#, .adcUnreadable),
            (#"{"client_id":"c","client_secret":"s","refresh_token":"r"}"#, .adcUnreadable),
            (#"{"type":123}"#, .adcUnreadable)] {
            let adc = writeADC(contents)
            let provider = VertexTokenProvider(adcURL: adc, http: { _ in XCTFail("no refresh for invalid ADC"); return .failure(.transport) })
            let result = await provider.connectionToken()
            XCTAssertEqual(result, .failure(failure))
        }
        let provider = VertexTokenProvider(adcURL: tempDir.appendingPathComponent("absent.json"), http: { _ in XCTFail("missing ADC"); return .failure(.transport) })
        let result = await provider.connectionToken()
        XCTAssertEqual(result, .failure(.adcMissing))
    }

    func testConnectionTokenFailuresAreTypedAndSanitized() async {
        let adc = writeADC(validADC)
        let cases: [(Result<ProbeHTTPReply, ConnectionFailure>, ConnectionFailure)] = [
            (.failure(.timeout), .timeout), (.failure(.transport), .transport),
            (.success(ProbeHTTPReply(data: Data(), statusCode: nil)), .nonHTTP),
            (.success(ProbeHTTPReply(data: Data(#"{"error":"invalid_grant","error_description":"private-refresh-token"}"#.utf8), statusCode: 400)), .tokenRefresh(statusCode: 400, code: "invalid_grant")),
            (.success(ProbeHTTPReply(data: Data(#"{"error":"private-token"}"#.utf8), statusCode: 403)), .tokenRefresh(statusCode: 403, code: nil)),
            (.success(ProbeHTTPReply(data: Data(#"{"access_token":"","expires_in":3600}"#.utf8), statusCode: 200)), .tokenRefresh(statusCode: nil, code: nil)),
            (.success(ProbeHTTPReply(data: Data(#"{"access_token":"x","expires_in":0}"#.utf8), statusCode: 200)), .tokenRefresh(statusCode: nil, code: nil)),
            (.success(ProbeHTTPReply(data: Data("bad json".utf8), statusCode: 200)), .tokenRefresh(statusCode: nil, code: nil)),
        ]
        for (reply, failure) in cases {
            let provider = VertexTokenProvider(adcURL: adc, http: { _ in reply })
            let result = await provider.connectionToken()
            XCTAssertEqual(result, .failure(failure))
            XCTAssertFalse(String(describing: result).contains("private"))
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

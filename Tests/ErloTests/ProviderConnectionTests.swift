import Foundation
import XCTest
import os

@testable import Erlo

private final class ProbeURLProtocol: URLProtocol {
    static let reply = OSAllocatedUnfairLock<Result<ProbeHTTPReply, URLError>>(initialState: .failure(URLError(.notConnectedToInternet)))
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        switch Self.reply.withLock({ $0 }) {
        case let .failure(error): client?.urlProtocol(self, didFailWithError: error)
        case let .success(reply):
            let response: URLResponse = reply.statusCode.flatMap {
                HTTPURLResponse(url: request.url!, statusCode: $0, httpVersion: nil, headerFields: nil)
            } ?? URLResponse(url: request.url!, mimeType: nil, expectedContentLength: reply.data.count, textEncodingName: nil)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: reply.data)
            client?.urlProtocolDidFinishLoading(self)
        }
    }
    override func stopLoading() {}
}

final class ProviderConnectionTests: OfflineTestCase {
    private static let instant = Date(timeIntervalSince1970: 42)
    private static let noToken: ProbeToken = { XCTFail("OpenAI must not request ADC"); return .failure(.adcMissing) }

    private func request(_ config: AppConfig) -> ConnectionRequest {
        ConnectionRequest(identity: ConnectionIdentity(requestID: UUID(), configRevision: 1, authRevision: 1), config: config)
    }
    private static func reply(_ json: String, status: Int? = 200) -> Result<ProbeHTTPReply, ConnectionFailure> {
        .success(ProbeHTTPReply(data: Data(json.utf8), statusCode: status))
    }

    func testOpenAIMetadataRequestUsesSavedModelAuthAndRealParser() async {
        let config = AppConfig(apiKey: "synthetic-key")
        let calls = OSAllocatedUnfairLock(initialState: 0)
        let result = await ProviderConnection.validate(request(config), http: { request in
            XCTAssertEqual(calls.withLock { $0 += 1; return $0 }, 1, "exactly one metadata request")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/models/gpt-4o-mini-transcribe")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer synthetic-key")
            XCTAssertEqual(request.timeoutInterval, 15)
            XCTAssertNil(request.httpBody)
            return Self.reply(#"{"id":"gpt-4o-mini-transcribe"}"#)
        }, token: Self.noToken, now: { Self.instant })
        XCTAssertEqual(result, .success(ConnectionReceipt(provider: .openai, model: config.model, testedAt: Self.instant)))
        XCTAssertEqual(calls.withLock { $0 }, 1)
    }

    func testCustomOpenAIBasePortAndEscapedModelNeverFallBackToDefaultHost() throws {
        let config = AppConfig(apiKey: "k", model: "family/model+v1", endpoint: URL(string: "https://custom.test:8443/proxy/v2/audio/transcriptions")!)
        let built = try ProviderConnection.buildRequest(config: config).get()
        XCTAssertEqual(built.url?.absoluteString, "https://custom.test:8443/proxy/v2/models/family%2Fmodel%2Bv1")
        for endpoint in ["https://custom.test/v1/audio", "file:///v1/audio/transcriptions", "https://u:p@custom.test/v1/audio/transcriptions", "https://custom.test/v1/audio/transcriptions?q=x", "https://custom.test/v1/audio/transcriptions#fragment", "https://custom.test/../audio/transcriptions"] {
            let config = AppConfig(apiKey: "k", endpoint: URL(string: endpoint)!)
            XCTAssertEqual(ProviderConnection.buildRequest(config: config), .failure(.unsupportedEndpoint), endpoint)
        }
    }

    func testPersistedMalformedOrUnderivableEndpointNeverCallsHTTPOrToken() async throws {
        let directory = try TestPaths.makeDirectory()
        precondition(directory.deletingLastPathComponent() == TestPaths.root)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("config.json")
        let calls = OSAllocatedUnfairLock(initialState: (http: 0, token: 0))
        for endpoint in ["https://[", "", "relative-endpoint", "https://custom.invalid/proxy/transcribe", "https://custom.invalid/v1/audio/transcriptions?other=1"] {
            XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "synthetic-key", endpoint: endpoint), to: url))
            let config = try XCTUnwrap(AppConfig.loadForDisplay(from: url))
            XCTAssertEqual(AppConfig.load(from: url), config, "legacy runnable loading is preserved")
            if endpoint == "https://[" {
                XCTAssertEqual(config.endpoint.absoluteString, AppConfig.defaultEndpoint, "legacy dictation fallback is unchanged")
                XCTAssertEqual(config.malformedEndpointOverride, endpoint)
            }
            let result = await ProviderConnection.validate(request(config), http: { _ in
                calls.withLock { $0.http += 1 }
                XCTFail("invalid saved endpoint must not send credentials anywhere")
                return .failure(.transport)
            }, token: {
                calls.withLock { $0.token += 1 }
                XCTFail("invalid OpenAI endpoint must not request ADC")
                return .failure(.adcMissing)
            })
            XCTAssertEqual(result, .failure(.unsupportedEndpoint), endpoint)
            var setup = ProviderSetupState()
            setup.observeSaved(config)
            XCTAssertFalse(setup.isDirty, "draft copying must preserve endpoint provenance")
            XCTAssertFalse(setup.canTest)
            XCTAssertNil(setup.beginTest())
            let saved = try AppConfig.save(draft: setup.draft, to: url).get()
            XCTAssertTrue(saved.hasSameConnectionSettings(as: config))
            XCTAssertEqual(ProviderConnection.buildRequest(config: saved), .failure(.unsupportedEndpoint))
        }
        XCTAssertEqual(calls.withLock { $0.http }, 0)
        XCTAssertEqual(calls.withLock { $0.token }, 0)
    }

    func testPersistedAbsentOrValidCustomEndpointUsesOnlyItsIntendedBase() async throws {
        let directory = try TestPaths.makeDirectory()
        precondition(directory.deletingLastPathComponent() == TestPaths.root)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("config.json")
        let cases: [(String?, String)] = [
            (nil, "https://api.openai.com/v1/models/gpt-4o-mini-transcribe"),
            (AppConfig.defaultEndpoint, "https://api.openai.com/v1/models/gpt-4o-mini-transcribe"),
            ("https://custom.invalid:8443/proxy/v2/audio/transcriptions", "https://custom.invalid:8443/proxy/v2/models/gpt-4o-mini-transcribe"),
        ]
        for (endpoint, expected) in cases {
            XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "synthetic-key", endpoint: endpoint), to: url))
            let config = try XCTUnwrap(AppConfig.loadForDisplay(from: url))
            let calls = OSAllocatedUnfairLock(initialState: 0)
            let result = await ProviderConnection.validate(request(config), http: { request in
                calls.withLock { $0 += 1 }
                XCTAssertEqual(request.url?.absoluteString, expected)
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer synthetic-key")
                return Self.reply(#"{"id":"gpt-4o-mini-transcribe"}"#)
            }, token: Self.noToken, now: { Self.instant })
            XCTAssertEqual(result, .success(ConnectionReceipt(provider: .openai, model: config.model, testedAt: Self.instant)))
            XCTAssertEqual(calls.withLock { $0 }, 1)
        }
    }

    func testMalformedPersistedEndpointInvalidatesReceiptDespiteEqualLegacyFallbackURL() async throws {
        let directory = try TestPaths.makeDirectory()
        precondition(directory.deletingLastPathComponent() == TestPaths.root)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("config.json")
        for endpoint in [nil, Optional(AppConfig.defaultEndpoint)] {
            XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "synthetic-key", endpoint: endpoint), to: url))
            let valid = try XCTUnwrap(AppConfig.loadForDisplay(from: url))
            var setup = ProviderSetupState()
            setup.observeSaved(valid)
            let active = try XCTUnwrap(setup.beginTest())
            let checked = await ProviderConnection.validate(active, http: { _ in Self.reply(#"{"id":"gpt-4o-mini-transcribe"}"#) }, token: Self.noToken)
            setup.completeTest(active.identity, result: checked)
            XCTAssertTrue(setup.isConnected)
            XCTAssertTrue(AppConfig.write(PersistedConfig(provider: "openai", apiKey: "synthetic-key", endpoint: "https://["), to: url))
            let malformed = try XCTUnwrap(AppConfig.loadForDisplay(from: url))
            XCTAssertEqual(malformed.endpoint, valid.endpoint)
            XCTAssertFalse(malformed.hasSameConnectionSettings(as: valid))
            setup.observeSaved(malformed)
            XCTAssertGreaterThan(setup.configRevision, active.identity.configRevision)
            XCTAssertEqual(setup.connection, .untested)
            XCTAssertFalse(setup.isConnected)
            XCTAssertFalse(setup.isDirty)
            XCTAssertFalse(setup.canTest)
            setup.completeTest(active.identity, result: checked)
            setup.completeTest(active.identity, result: .failure(.timeout))
            XCTAssertEqual(setup.connection, .untested, "retired default-host result cannot bless malformed override")
        }
    }

    func testOpenAIRejectsEmptyKeyAndUnsafeModelBeforeHTTPOrAuth() async {
        for config in [AppConfig(apiKey: " \n"), AppConfig(apiKey: "k\nInjected"), AppConfig(apiKey: "k", model: ".."), AppConfig(apiKey: "k", model: "m?x=y"), AppConfig(apiKey: "k", model: "a/../b")] {
            let result = await ProviderConnection.validate(request(config), http: { _ in XCTFail("must not call HTTP"); return Self.reply("{}") }, token: Self.noToken)
            XCTAssertEqual(result, .failure(.invalidConfiguration))
        }
    }

    func testOpenAIMalformedOrMismatchedSuccessNeverConnects() async {
        for json in ["not JSON", "{}", #"{"id":""}"#, #"{"id":"different"}"#, #"{"id":123}"#] {
            let result = await ProviderConnection.validate(request(AppConfig(apiKey: "k")), http: { _ in Self.reply(json) }, token: Self.noToken)
            XCTAssertEqual(result, .failure(.malformedSuccess))
        }
        let result = await ProviderConnection.validate(request(AppConfig(apiKey: "k")), http: { _ in Self.reply("{}", status: nil) }, token: Self.noToken)
        XCTAssertEqual(result, .failure(.nonHTTP))
    }

    func testHTTPFailuresKeepStatusAndAllowlistedCodeButNeverSecretBody() async {
        for status in [401, 403, 429, 500, 503] {
            let result = await ProviderConnection.validate(request(AppConfig(apiKey: "synthetic-key")), http: { _ in
                Self.reply(#"{"error":{"code":"invalid_api_key","message":"secret-refresh-token"}}"#, status: status)
            }, token: Self.noToken)
            XCTAssertEqual(result, .failure(.rejected(statusCode: status, code: "invalid_api_key")))
        }
        let result = await ProviderConnection.validate(request(AppConfig(apiKey: "k")), http: { _ in
            Self.reply(#"{"error":{"code":"sk-secret","type":"refresh-token-secret","message":"secret"}}"#, status: 403)
        }, token: Self.noToken)
        XCTAssertEqual(result, .failure(.rejected(statusCode: 403, code: nil)))
        XCTAssertFalse(String(describing: result).contains("secret"))
    }

    func testProductionCallbackTransportClassifiesErrorsWithoutNetwork() async {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ProbeURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let http = ProviderConnection.liveHTTP(session: session)
        for (code, expected) in [(URLError.Code.timedOut, ConnectionFailure.timeout), (.notConnectedToInternet, .transport)] {
            ProbeURLProtocol.reply.withLock { $0 = .failure(URLError(code)) }
            let result = await ProviderConnection.validate(request(AppConfig(apiKey: "k")), http: http, token: Self.noToken)
            XCTAssertEqual(result, .failure(expected))
        }
        ProbeURLProtocol.reply.withLock { $0 = .success(ProbeHTTPReply(data: Data("{}".utf8), statusCode: nil)) }
        let result = await ProviderConnection.validate(request(AppConfig(apiKey: "k")), http: http, token: Self.noToken)
        XCTAssertEqual(result, .failure(.nonHTTP))
        let live = ProviderConnection.liveSession()
        XCTAssertEqual(live.configuration.timeoutIntervalForRequest, 15)
        XCTAssertEqual(live.configuration.timeoutIntervalForResource, 15)
        live.invalidateAndCancel()
    }

    func testVertexCountTokensRequestIsScopedTextOnlyAndRequiresAPIResponse() async throws {
        let config = AppConfig(provider: .gemini, geminiProject: "fixture-project", geminiLocation: "us-central1", geminiModel: "gemini-3.5-flash")
        let calls = OSAllocatedUnfairLock(initialState: (http: 0, token: 0))
        let result = await ProviderConnection.validate(request(config), http: { request in
            XCTAssertEqual(calls.withLock { $0.http += 1; return $0.http }, 1)
            XCTAssertEqual(request.url?.absoluteString, "https://aiplatform.googleapis.com/v1/projects/fixture-project/locations/us-central1/publishers/google/models/gemini-3.5-flash:countTokens")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer fixture-token")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            XCTAssertEqual(request.timeoutInterval, 15)
            let expected = Data(#"{"contents":[{"role":"user","parts":[{"text":"Erlo connection check."}]}]}"#.utf8)
            XCTAssertEqual(request.httpBody, expected)
            return Self.reply(#"{"totalTokens":5}"#)
        }, token: {
            XCTAssertEqual(calls.withLock { $0.token += 1; return $0.token }, 1)
            return .success("fixture-token")
        }, now: { Self.instant })
        XCTAssertEqual(result, .success(ConnectionReceipt(provider: .gemini, model: "gemini-3.5-flash", testedAt: Self.instant)))
        XCTAssertEqual(calls.withLock { $0.http }, 1)
        XCTAssertEqual(calls.withLock { $0.token }, 1)
        let rejected = await ProviderConnection.validate(request(config), http: { _ in Self.reply(#"{"error":{"code":403,"status":"PERMISSION_DENIED","message":"private"}}"#, status: 403) }, token: { .success("valid-token") })
        XCTAssertEqual(rejected, .failure(.rejected(statusCode: 403, code: "PERMISSION_DENIED")))
    }

    func testVertexRejectsIdentifierInjectionBeforeAuthOrHTTP() async {
        for field in 0 ..< 3 {
            for value in ["", " ", "..", "a/b", "a?key=x", "a#b", "%2f", "a\nb"] {
                let config = AppConfig(provider: .gemini, geminiProject: field == 0 ? value : "p", geminiLocation: field == 1 ? value : "global", geminiModel: field == 2 ? value : "model")
                let result = await ProviderConnection.validate(request(config), http: { _ in XCTFail("HTTP not expected"); return Self.reply("{}") }, token: { XCTFail("auth not expected"); return .success("x") })
                XCTAssertEqual(result, .failure(.invalidConfiguration))
            }
        }
    }

    func testVertexTokenFailureAndEmptyTokenCannotCallAPI() async {
        let config = AppConfig(provider: .gemini, geminiProject: "p")
        for failure in [ConnectionFailure.adcMissing, .adcUnreadable, .adcUnsupported, .tokenRefresh(statusCode: 400, code: "invalid_grant"), .timeout, .transport] {
            let result = await ProviderConnection.validate(request(config), http: { _ in XCTFail("API not expected"); return Self.reply("{}") }, token: { .failure(failure) })
            XCTAssertEqual(result, .failure(failure))
        }
        for value in ["", " \n", "token\nheader"] {
            let result = await ProviderConnection.validate(request(config), http: { _ in XCTFail("API not expected"); return Self.reply("{}") }, token: { .success(value) })
            XCTAssertEqual(result, .failure(.emptyToken))
        }
    }

    func testVertexPositiveIntegerOnlyAndAPIErrorMatrix() async {
        let config = AppConfig(provider: .gemini, geminiProject: "p")
        for json in ["{}", "not json", #"{"totalTokens":0}"#, #"{"totalTokens":-1}"#, #"{"totalTokens":1.5}"#, #"{"totalTokens":"5"}"#, #"{"totalTokens":true}"#] {
            let result = await ProviderConnection.validate(request(config), http: { _ in Self.reply(json) }, token: { .success("t") })
            XCTAssertEqual(result, .failure(.malformedSuccess))
        }
        for status in [401, 403, 429, 500] {
            let result = await ProviderConnection.validate(request(config), http: { _ in Self.reply("{}", status: status) }, token: { .success("t") })
            XCTAssertEqual(result, .failure(.rejected(statusCode: status, code: nil)))
        }
    }

    func testStoreRevisionIdentityRejectsEditedRevertedAndOutOfOrderResults() throws {
        var state = AppState()
        let config = AppConfig(apiKey: "saved")
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(config, authContext: nil))
        _ = AppReducer.reduce(state: &state, event: .connectionTestRequested(UUID()))
        guard case let .testing(old) = state.setup.connection else { return XCTFail("request missing") }
        _ = AppReducer.reduce(state: &state, event: .connectionTestRequested(UUID()))
        XCTAssertEqual(state.setup.connection, .testing(old), "repeat Test is deduplicated")
        var draft = state.setup.draft
        draft.apiKey = "edited"
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(draft))
        draft.apiKey = "saved"
        _ = AppReducer.reduce(state: &state, event: .setupDraftEdited(draft))
        XCTAssertFalse(state.setup.isDirty)
        _ = AppReducer.reduce(state: &state, event: .connectionTestRequested(UUID()))
        guard case let .testing(new) = state.setup.connection else { return XCTFail("new request missing") }
        XCTAssertNotEqual(old.configRevision, new.configRevision)
        let receipt = ConnectionReceipt(provider: .openai, model: config.model, testedAt: Self.instant)
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(new, .success(receipt)))
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(old, .failure(.transport)))
        _ = AppReducer.reduce(state: &state, event: .connectionTestCompleted(old, .success(receipt)))
        XCTAssertTrue(state.setup.isConnected)
        XCTAssertEqual(state.setup.connection, .connected(receipt))
        XCTAssertEqual(AppState().setup.connection, .untested, "receipt is transient across launch")
    }

    func testSavedProviderAndADCChangesInvalidateButSiblingAndDiagnosticsDoNot() throws {
        var state = AppState()
        let config = AppConfig(provider: .gemini, apiKey: "sibling", geminiProject: "p")
        let context = UUID()
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(config, authContext: context))
        let first = try XCTUnwrap(state.setup.beginTest())
        let receipt = ConnectionReceipt(provider: .gemini, model: config.geminiModel, testedAt: Self.instant)
        state.setup.completeTest(first.identity, result: .success(receipt))
        _ = AppReducer.reduce(state: &state, event: .diagnosticsUpdated("changed"))
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(AppConfig(provider: .gemini, apiKey: "new sibling", geminiProject: "p"), authContext: context))
        XCTAssertTrue(state.setup.isConnected)
        _ = AppReducer.reduce(state: &state, event: .savedSettingsObserved(config, authContext: UUID()))
        XCTAssertFalse(state.setup.isConnected)
        XCTAssertGreaterThan(state.setup.authRevision, first.identity.authRevision)
        state.setup.completeTest(first.identity, result: .success(receipt))
        XCTAssertEqual(state.setup.connection, .untested)
        let second = try XCTUnwrap(state.setup.beginTest())
        state.setup.completeTest(second.identity, result: .failure(.timeout))
        XCTAssertEqual(state.setup.connection, .failed(.timeout))
        XCTAssertNotNil(state.setup.beginTest(), "explicit Retry allowed after failure")
        state.setup.savedSettings(.success(AppConfig(apiKey: "openai")))
        XCTAssertEqual(state.setup.connection, .untested)
        XCTAssertFalse(state.setup.isConnected)
    }

    func testPersistedReceiptStoreRoundTripsOnlyForMatchingSettingsAndADC() throws {
        let directory = try TestPaths.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let configURL = directory.appendingPathComponent("config.json")
        let adcURL = directory.appendingPathComponent("adc.json")
        try Data(#"{"refresh_token":"first"}"#.utf8).write(to: adcURL)

        let openAI = AppConfig(provider: .openai, apiKey: "fixture-key")
        let openAIReceipt = ConnectionReceipt(provider: .openai, model: openAI.selectedModel, testedAt: Self.instant)
        XCTAssertTrue(ConnectionReceiptStore.save(openAIReceipt, for: openAI, configURL: configURL, adcURL: adcURL))
        XCTAssertEqual(ConnectionReceiptStore.load(matching: openAI, configURL: configURL, adcURL: adcURL), openAIReceipt)
        XCTAssertNil(ConnectionReceiptStore.load(matching: AppConfig(provider: .openai, apiKey: "other-key"),
            configURL: configURL, adcURL: adcURL), "editing the key invalidates the receipt")
        XCTAssertNil(ConnectionReceiptStore.load(matching: AppConfig(provider: .openai, apiKey: "fixture-key", model: "other-model"),
            configURL: configURL, adcURL: adcURL), "editing the model invalidates the receipt")

        let gemini = AppConfig(provider: .gemini, apiKey: "fixture-key", geminiProject: "fixture-project")
        let geminiReceipt = ConnectionReceipt(provider: .gemini, model: gemini.selectedModel, testedAt: Self.instant)
        XCTAssertTrue(ConnectionReceiptStore.save(geminiReceipt, for: gemini, configURL: configURL, adcURL: adcURL))
        XCTAssertEqual(ConnectionReceiptStore.load(matching: gemini, configURL: configURL, adcURL: adcURL), geminiReceipt)
        try Data(#"{"refresh_token":"second"}"#.utf8).write(to: adcURL)
        XCTAssertNil(ConnectionReceiptStore.load(matching: gemini, configURL: configURL, adcURL: adcURL),
                     "changed ADC invalidates a persisted Vertex check")
        XCTAssertNil(ConnectionReceiptStore.load(matching: gemini,
            configURL: directory.appendingPathComponent("missing/config.json"), adcURL: adcURL))
    }
}

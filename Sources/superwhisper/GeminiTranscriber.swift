import Foundation

/// Transcribes audio via Gemini on Vertex AI (`generateContent` with inline
/// base64 audio), conforming to the same seam as `OpenAITranscriber`:
/// `(URL) async -> Result<String, TranscriptionError>`.
///
/// Host is always `aiplatform.googleapis.com` — the `{location}-aiplatform`
/// form 404s for the `global` location where Gemini 3.x lives.
struct VertexGeminiTranscriber: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)
    typealias TokenProvider = @Sendable () async throws -> String

    let project: String
    let location: String
    let model: String
    let tokenProvider: TokenProvider
    let dataLoader: DataLoader

    /// Terse, dictation-specific prompt: a single verbatim block with no
    /// paragraph breaks or placeholders, safe to type straight into an editor.
    /// Deliberately different from the batch-file prompt in gemini_transcriber.
    static let prompt = """
    Transcribe this audio verbatim in the original language. \
    Output only the transcription text as a single block: no commentary, \
    no timestamps, no speaker labels, no markdown, and no paragraph breaks. \
    If something is unclear, transcribe your best guess rather than inserting placeholders.
    """

    private static let mimeBySuffix: [String: String] = [
        "m4a": "audio/mp4",
        "mp4": "audio/mp4",
        "mp3": "audio/mp3",
        "wav": "audio/wav",
        "flac": "audio/flac",
        "ogg": "audio/ogg",
        "aac": "audio/aac",
        "aiff": "audio/aiff",
    ]

    init(config: AppConfig, auth: VertexTokenProvider = VertexTokenProvider(), session: URLSession = .shared) {
        self.project = config.geminiProject
        self.location = config.geminiLocation
        self.model = config.geminiModel
        self.tokenProvider = { try await auth.accessToken() }
        self.dataLoader = { request in try await session.data(for: request) }
    }

    init(
        project: String,
        location: String,
        model: String,
        tokenProvider: @escaping TokenProvider,
        dataLoader: @escaping DataLoader
    ) {
        self.project = project
        self.location = location
        self.model = model
        self.tokenProvider = tokenProvider
        self.dataLoader = dataLoader
    }

    func transcribe(audioURL: URL) async -> Result<String, TranscriptionError> {
        guard let fileData = try? Data(contentsOf: audioURL) else {
            EchoLogger.log("transcription_failed provider=gemini stage=file_read file=\(audioURL.lastPathComponent)")
            return .failure(.audioUnreadable)
        }

        let mime = Self.mimeBySuffix[audioURL.pathExtension.lowercased()] ?? "audio/mp4"

        let token: String
        do {
            token = try await tokenProvider()
        } catch {
            let mapped = Self.map(authError: error)
            EchoLogger.log("transcription_failed provider=gemini stage=auth reason=\(mapped.shortReason)")
            return .failure(mapped)
        }

        var request = URLRequest(url: endpointURL())
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.requestBody(mimeType: mime, audioData: fileData)

        let responseResult: (Data, URLResponse)
        do {
            responseResult = try await dataLoader(request)
        } catch {
            EchoLogger.log("transcription_failed provider=gemini stage=transport error=\(error.localizedDescription)")
            return .failure(.transportUnavailable)
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            EchoLogger.log("transcription_failed provider=gemini stage=response_not_http")
            return .failure(.malformedResponse)
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            let reason = Self.failureReason(statusCode: httpResponse.statusCode, body: data)
            let flattenedBody = body.replacingOccurrences(of: "\n", with: " ")
            print("Gemini API error (\(httpResponse.statusCode)): \(body)")
            EchoLogger.log("transcription_failed provider=gemini stage=api status=\(httpResponse.statusCode) reason=\(reason) body=\(flattenedBody)")
            return .failure(.api(statusCode: httpResponse.statusCode, reason: reason))
        }

        guard let text = Self.extractText(from: data), !text.isEmpty else {
            EchoLogger.log("transcription_failed provider=gemini stage=decode status=\(httpResponse.statusCode)")
            return .failure(.malformedResponse)
        }

        return .success(text)
    }

    private func endpointURL() -> URL {
        URL(string:
            "https://aiplatform.googleapis.com/v1/projects/\(project)"
            + "/locations/\(location)/publishers/google/models/\(model):generateContent"
        )!
    }

    static func requestBody(mimeType: String, audioData: Data) -> Data {
        let payload: [String: Any] = [
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["inlineData": ["mimeType": mimeType, "data": audioData.base64EncodedString()]],
                        ["text": prompt],
                    ],
                ],
            ],
            "generationConfig": [
                "temperature": 0,
                "maxOutputTokens": 65536,
                "thinkingConfig": ["thinkingBudget": 0],
            ],
        ]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }

    /// Joins the text parts of the first candidate, ignoring non-text parts
    /// (e.g. `thoughtSignature`), and trims surrounding whitespace.
    static func extractText(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]]
        else {
            return nil
        }

        let text = parts.compactMap { $0["text"] as? String }.joined()
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Prefers Google's `error.status` (e.g. `PERMISSION_DENIED`,
    /// `RESOURCE_EXHAUSTED`) over the numeric code.
    static func failureReason(statusCode: Int, body: Data) -> String {
        guard let root = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let error = root["error"] as? [String: Any]
        else {
            return "HTTP \(statusCode)"
        }

        if let status = error["status"] as? String, !status.isEmpty {
            return status
        }
        if let message = error["message"] as? String, !message.isEmpty {
            return message
        }
        return "HTTP \(statusCode)"
    }

    static func map(authError: Error) -> TranscriptionError {
        guard let authError = authError as? VertexTokenProvider.VertexAuthError else {
            return .transportUnavailable
        }

        switch authError {
        case .adcMissing:
            return .api(statusCode: 401, reason: "gemini auth: ADC missing (run: gcloud auth application-default login)")
        case .adcUnreadable:
            return .api(statusCode: 401, reason: "gemini auth: ADC unreadable")
        case let .unsupportedCredentialType(type):
            return .api(statusCode: 401, reason: "gemini auth: unsupported ADC type \(type)")
        case let .refreshFailed(statusCode, reason):
            return .api(statusCode: statusCode, reason: "gemini auth: \(reason)")
        case .malformedTokenResponse, .nonHTTP:
            return .malformedResponse
        case .transportUnavailable, .timeout, .credentialContextChanged:
            return .transportUnavailable
        }
    }
}

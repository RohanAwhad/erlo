import Foundation

struct AppConfig {
    let apiKey: String
    let model: String
    let endpoint: URL

    private static let defaultModel = "gpt-4o-mini-transcribe"
    private static let defaultEndpoint = "https://api.openai.com/v1/audio/transcriptions"

    static let configFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Echo/config.json")

    static func load() -> AppConfig? {
        let fileData = try? Data(contentsOf: configFileURL)
        guard let fileData else {
            return nil
        }

        let persisted = try? JSONDecoder().decode(PersistedConfig.self, from: fileData)
        guard let persisted else {
            return nil
        }

        guard !persisted.apiKey.isEmpty else {
            return nil
        }

        let model = persisted.model ?? defaultModel
        let endpointString = persisted.endpoint ?? defaultEndpoint

        guard let endpoint = URL(string: endpointString) else {
            return nil
        }

        return AppConfig(apiKey: persisted.apiKey, model: model, endpoint: endpoint)
    }

    static func save(apiKey: String) -> Bool {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            return false
        }

        let persisted = PersistedConfig(
            apiKey: trimmedKey,
            model: defaultModel,
            endpoint: defaultEndpoint
        )

        let directory = configFileURL.deletingLastPathComponent()
        guard (try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)) != nil else {
            return false
        }

        let encoded = try? JSONEncoder().encode(persisted)
        guard let encoded else {
            return false
        }

        return (try? encoded.write(to: configFileURL, options: .atomic)) != nil
    }
}

struct PersistedConfig: Codable {
    let apiKey: String
    let model: String?
    let endpoint: String?

    enum CodingKeys: String, CodingKey {
        case apiKey = "openai_api_key"
        case model = "openai_transcription_model"
        case endpoint = "openai_transcription_endpoint"
    }
}

struct OpenAITranscriber: Sendable {
    typealias DataLoader = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    let config: AppConfig
    let dataLoader: DataLoader

    init(config: AppConfig, session: URLSession = .shared) {
        self.init(config: config) { request in
            try await session.data(for: request)
        }
    }

    init(config: AppConfig, dataLoader: @escaping DataLoader) {
        self.config = config
        self.dataLoader = dataLoader
    }

    func transcribe(audioURL: URL) async -> String? {
        let fileData = try? Data(contentsOf: audioURL)
        guard let fileData else {
            return nil
        }

        var request = URLRequest(url: config.endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = MultipartBody.make(
            boundary: boundary,
            model: config.model,
            fileName: audioURL.lastPathComponent,
            fileData: fileData,
            mimeType: "audio/m4a"
        )

        let responseResult = try? await dataLoader(request)
        guard let responseResult else {
            return nil
        }

        let (data, response) = responseResult
        guard let httpResponse = response as? HTTPURLResponse else {
            return nil
        }

        guard (200 ... 299).contains(httpResponse.statusCode) else {
            if let errorString = String(data: data, encoding: .utf8) {
                print("OpenAI API error (\(httpResponse.statusCode)): \(errorString)")
            }
            return nil
        }

        let decoded = try? JSONDecoder().decode(TranscriptionResponse.self, from: data)
        return decoded?.text
    }
}

struct TranscriptionResponse: Decodable {
    let text: String
}

enum MultipartBody {
    static func make(
        boundary: String,
        model: String,
        fileName: String,
        fileData: Data,
        mimeType: String
    ) -> Data {
        var body = Data()

        body.append(string: "--\(boundary)\r\n")
        body.append(string: "Content-Disposition: form-data; name=\"model\"\r\n\r\n")
        body.append(string: "\(model)\r\n")

        body.append(string: "--\(boundary)\r\n")
        body.append(string: "Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        body.append(string: "Content-Type: \(mimeType)\r\n\r\n")
        body.append(fileData)
        body.append(string: "\r\n")

        body.append(string: "--\(boundary)--\r\n")
        return body
    }
}

private extension Data {
    mutating func append(string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}

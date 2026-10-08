import Foundation

enum TranscriptionFailure: Error {
    case unreadable
    case transport(String)
    case api(Int, String)
    case malformed

    var message: String {
        switch self {
        case .unreadable: return "audio unreadable"
        case .transport(let detail): return "network: \(detail)"
        case .api(let status, let body): return "HTTP \(status): \(body)"
        case .malformed: return "unreadable response"
        }
    }
}

/// Deliberately mirrors `OpenAITranscriber` in the macOS target. The macOS copy
/// is entangled with `AppConfig`/`EchoLogger`/`TranscriberFactory`, and pulling
/// those into a shared target would mean touching a shipped app — so per the
/// reuse-first rule this small piece is rewritten locally instead. The EchoCore
/// extraction replaces it later.
enum TranscriptionClient {
    static func transcribe(audioURL: URL) async -> Result<String, TranscriptionFailure> {
        guard let fileData = try? Data(contentsOf: audioURL) else {
            return .failure(.unreadable)
        }

        var request = URLRequest(url: URL(string: Secrets.transcriptionEndpoint)!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(Secrets.openAIAPIKey)", forHTTPHeaderField: "Authorization")

        let boundary = "Boundary-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = multipartBody(
            boundary: boundary,
            model: Secrets.transcriptionModel,
            fileName: audioURL.lastPathComponent,
            fileData: fileData
        )

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            return .failure(.transport(error.localizedDescription))
        }

        guard let http = response as? HTTPURLResponse else {
            return .failure(.malformed)
        }

        guard (200 ... 299).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            return .failure(.api(http.statusCode, String(body.prefix(200))))
        }

        guard let decoded = try? JSONDecoder().decode(TranscriptionResponse.self, from: data) else {
            return .failure(.malformed)
        }

        return .success(decoded.text)
    }

    private struct TranscriptionResponse: Decodable {
        let text: String
    }

    private static func multipartBody(
        boundary: String,
        model: String,
        fileName: String,
        fileData: Data
    ) -> Data {
        var body = Data()
        func add(_ string: String) {
            body.append(Data(string.utf8))
        }

        add("--\(boundary)\r\n")
        add("Content-Disposition: form-data; name=\"model\"\r\n\r\n")
        add("\(model)\r\n")

        add("--\(boundary)\r\n")
        add("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        add("Content-Type: audio/m4a\r\n\r\n")
        body.append(fileData)
        add("\r\n")

        add("--\(boundary)--\r\n")
        return body
    }
}

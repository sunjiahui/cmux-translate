public import Foundation

/// Translates terminal text through an OpenAI-compatible chat-completions API.
public actor OpenAICompatibleTranslationProvider {
    private let baseURL: URL
    private let model: String
    private let apiKey: String
    private let httpClient: TerminalTranslationHTTPClient

    /// Creates a provider for one configured endpoint.
    ///
    /// - Parameters:
    ///   - baseURL: The API root, usually ending in `/v1`.
    ///   - model: The model identifier.
    ///   - apiKey: The bearer token.
    ///   - httpClient: The injected HTTP client.
    public init(
        baseURL: URL,
        model: String,
        apiKey: String,
        httpClient: TerminalTranslationHTTPClient = TerminalTranslationHTTPClient()
    ) {
        self.baseURL = baseURL
        self.model = model
        self.apiKey = apiKey
        self.httpClient = httpClient
    }

    /// Translates one bounded request.
    public func translate(
        _ request: TerminalTranslationRequest
    ) async throws -> TerminalTranslationResult {
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TerminalTranslationError.missingAPIKey
        }
        let normalizedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedModel.isEmpty,
              TerminalTranslationEndpointPolicy().allows(baseURL) else {
            throw TerminalTranslationError.invalidConfiguration
        }
        let systemPrompt = request.sourceLanguage.isAutomatic
            ? "Translate the user text to \(request.targetLanguage.identifier). Detect the source language automatically. Return only the translated text, preserving line breaks and code-like punctuation."
            : "Translate the user text from \(request.sourceLanguage.identifier) to \(request.targetLanguage.identifier). Return only the translated text, preserving line breaks and code-like punctuation."
        let body = RequestBody(
            model: normalizedModel,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: request.text),
            ],
            temperature: 0
        )

        var urlRequest = URLRequest(
            url: baseURL.appending(path: "chat/completions")
        )
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.timeoutInterval = 20
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await httpClient.data(for: urlRequest)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw TerminalTranslationError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw TerminalTranslationError.httpStatus(httpResponse.statusCode)
        }
        guard let decoded = try? JSONDecoder().decode(ResponseBody.self, from: data),
              let translated = decoded.choices.first?.message.content
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !translated.isEmpty else {
            throw TerminalTranslationError.invalidResponse
        }
        return TerminalTranslationResult(
            sourceText: request.text,
            translatedText: translated,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            engine: .openAICompatible
        )
    }

    private struct RequestBody: Encodable {
        let model: String
        let messages: [Message]
        let temperature: Double
    }

    private struct Message: Codable {
        let role: String
        let content: String
    }

    private struct ResponseBody: Decodable {
        let choices: [Choice]
    }

    private struct Choice: Decodable {
        let message: Message
    }
}

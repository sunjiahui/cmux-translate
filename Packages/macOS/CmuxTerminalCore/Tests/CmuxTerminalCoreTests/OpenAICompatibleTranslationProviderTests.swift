import Foundation
import Testing
@testable import CmuxTerminalCore

@Suite("OpenAI compatible translation provider")
struct OpenAICompatibleTranslationProviderTests {
    @Test("Sends a bounded translation request and decodes translated text")
    func translates() async throws {
        let client = TerminalTranslationHTTPClient { request in
            #expect(request.url?.absoluteString == "https://example.test/v1/chat/completions")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret")
            let body = try #require(request.httpBody)
            let object = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
            #expect(object["model"] as? String == "translator")
            #expect((object["messages"] as? [[String: Any]])?.last?["content"] as? String == "hello")
            let response = HTTPURLResponse(
                url: try #require(request.url),
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )
            return (
                Data(#"{"choices":[{"message":{"role":"assistant","content":"你好"}}]}"#.utf8),
                try #require(response)
            )
        }
        let provider = OpenAICompatibleTranslationProvider(
            baseURL: try #require(URL(string: "https://example.test/v1")),
            model: "translator",
            apiKey: "secret",
            httpClient: client
        )

        let result = try await provider.translate(.init(
            text: "hello",
            sourceLanguage: .init("en"),
            targetLanguage: .init("zh-Hans"),
            source: .hover
        ))

        #expect(result.translatedText == "你好")
        #expect(result.engine == .openAICompatible)
    }

    @Test("Rejects a missing API key before making a request")
    func missingAPIKey() async throws {
        let client = TerminalTranslationHTTPClient { _ in
            Issue.record("HTTP must not run without an API key")
            throw CancellationError()
        }
        let provider = OpenAICompatibleTranslationProvider(
            baseURL: try #require(URL(string: "https://example.test/v1")),
            model: "translator",
            apiKey: " ",
            httpClient: client
        )

        await #expect(throws: TerminalTranslationError.missingAPIKey) {
            try await provider.translate(.init(
                text: "hello",
                sourceLanguage: .automatic,
                targetLanguage: .init("ja"),
                source: .selection
            ))
        }
    }

    @Test("Rejects cleartext endpoints except for loopback development")
    func cleartextEndpointPolicy() async throws {
        let client = TerminalTranslationHTTPClient { _ in
            Issue.record("HTTP must not run for a remote cleartext endpoint")
            throw CancellationError()
        }
        let provider = OpenAICompatibleTranslationProvider(
            baseURL: try #require(URL(string: "http://example.test/v1")),
            model: "translator",
            apiKey: "secret",
            httpClient: client
        )

        await #expect(throws: TerminalTranslationError.invalidConfiguration) {
            try await provider.translate(.init(
                text: "hello",
                sourceLanguage: .automatic,
                targetLanguage: .init("ja"),
                source: .hover
            ))
        }
    }

    @Test("Rejects redirects to a different host or cleartext transport")
    func redirectPolicy() throws {
        let delegate = TerminalTranslationRedirectDelegate(
            originalURL: try #require(URL(string: "https://api.example.test/v1/chat/completions"))
        )

        #expect(delegate.permittedRedirect(for: URLRequest(
            url: try #require(URL(string: "https://api.example.test/v1/chat/completions/new"))
        )) != nil)
        #expect(delegate.permittedRedirect(for: URLRequest(
            url: try #require(URL(string: "https://api.example.test:443/v1/chat/completions"))
        )) != nil)
        #expect(delegate.permittedRedirect(for: URLRequest(
            url: try #require(URL(string: "http://api.example.test/v1/chat/completions"))
        )) == nil)
        #expect(delegate.permittedRedirect(for: URLRequest(
            url: try #require(URL(string: "https://other.example.test/v1/chat/completions"))
        )) == nil)
    }
}

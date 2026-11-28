public import Foundation

/// Injects the HTTP boundary used by terminal translation backends.
public struct TerminalTranslationHTTPClient: Sendable {
    private let sendRequest: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// Creates a client backed by `sendRequest`.
    /// - Parameter sendRequest: The asynchronous HTTP operation.
    public init(
        sendRequest: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)
    ) {
        self.sendRequest = sendRequest
    }

    /// Creates a client backed by a `URLSession`.
    /// - Parameter session: The session used to send requests.
    public init() {
        let endpointPolicy = TerminalTranslationEndpointPolicy()
        self.sendRequest = { request in
            guard let url = request.url, endpointPolicy.allows(url) else {
                throw TerminalTranslationError.invalidConfiguration
            }
            let delegate = TerminalTranslationRedirectDelegate(originalURL: url)
            let session = URLSession(
                configuration: .default,
                delegate: delegate,
                delegateQueue: nil
            )
            defer { session.invalidateAndCancel() }
            return try await session.data(for: request)
        }
    }

    /// Sends one HTTP request.
    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await sendRequest(request)
    }
}

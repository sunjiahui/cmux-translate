import Foundation

/// Rejects redirects that could move translation data to another host or port.
///
/// All properties are immutable after initialization, so Foundation may invoke
/// its delegate methods on an arbitrary URL-loading queue.
final class TerminalTranslationRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let originalURL: URL
    private let endpointPolicy = TerminalTranslationEndpointPolicy()

    init(originalURL: URL) {
        self.originalURL = originalURL
    }

    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(permittedRedirect(for: request))
    }

    nonisolated func permittedRedirect(for request: URLRequest) -> URLRequest? {
        guard let url = request.url,
              endpointPolicy.allows(url),
              sameOrigin(originalURL, url) else {
            return nil
        }
        return request
    }

    private nonisolated func sameOrigin(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.scheme?.lowercased() == rhs.scheme?.lowercased()
            && lhs.host?.lowercased() == rhs.host?.lowercased()
            && effectivePort(lhs) == effectivePort(rhs)
    }

    private nonisolated func effectivePort(_ url: URL) -> Int? {
        if let port = url.port {
            return port
        }
        switch url.scheme?.lowercased() {
        case "http":
            return 80
        case "https":
            return 443
        default:
            return nil
        }
    }
}

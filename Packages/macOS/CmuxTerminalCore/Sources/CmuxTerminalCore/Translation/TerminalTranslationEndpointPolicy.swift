public import Foundation

/// Defines transports allowed to carry terminal translation credentials and text.
public struct TerminalTranslationEndpointPolicy: Sendable {
    public init() {}

    /// Whether `url` is HTTPS or an HTTP loopback development endpoint.
    public func allows(_ url: URL) -> Bool {
        if url.scheme?.lowercased() == "https" {
            return url.host != nil
        }
        guard url.scheme?.lowercased() == "http",
              let host = url.host?.lowercased() else {
            return false
        }
        return ["localhost", "127.0.0.1", "::1"].contains(host)
    }
}

public import Foundation

/// A failure exposed to the terminal translation UI.
public enum TerminalTranslationError: Error, Equatable, Sendable {
    /// The source text was empty or exceeded by the request policy.
    case invalidText
    /// The selected backend is unavailable on this Mac.
    case engineUnavailable
    /// The OpenAI-compatible endpoint has no API key.
    case missingAPIKey
    /// The endpoint or model setting is invalid.
    case invalidConfiguration
    /// The endpoint returned a non-success HTTP status.
    case httpStatus(Int)
    /// The endpoint response did not contain translated text.
    case invalidResponse
    /// macOS Translation needs a language pack that is not installed.
    case systemLanguageNotInstalled
    /// macOS Translation could not identify the source language.
    case systemLanguageUnidentifiable
    /// macOS Translation does not support the configured language pair.
    case systemLanguagePairUnsupported
    /// The system translation session was cancelled.
    case cancelled
}

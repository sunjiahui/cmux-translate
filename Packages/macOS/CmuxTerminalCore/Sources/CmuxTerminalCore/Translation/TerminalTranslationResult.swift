/// The result of translating terminal text.
public struct TerminalTranslationResult: Equatable, Sendable {
    /// The original terminal text.
    public let sourceText: String
    /// The translated text.
    public let translatedText: String
    /// The detected or configured source language.
    public let sourceLanguage: TerminalTranslationLanguage
    /// The configured target language.
    public let targetLanguage: TerminalTranslationLanguage
    /// The backend that produced the result.
    public let engine: TerminalTranslationEngine

    /// Creates a terminal translation result.
    public init(
        sourceText: String,
        translatedText: String,
        sourceLanguage: TerminalTranslationLanguage,
        targetLanguage: TerminalTranslationLanguage,
        engine: TerminalTranslationEngine
    ) {
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.engine = engine
    }
}

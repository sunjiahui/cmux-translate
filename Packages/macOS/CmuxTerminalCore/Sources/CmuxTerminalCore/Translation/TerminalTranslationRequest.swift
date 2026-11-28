/// A bounded request to translate terminal text.
public struct TerminalTranslationRequest: Equatable, Sendable {
    /// The text to translate.
    public let text: String
    /// The configured source language, or ``TerminalTranslationLanguage/automatic``.
    public let sourceLanguage: TerminalTranslationLanguage
    /// The configured target language.
    public let targetLanguage: TerminalTranslationLanguage
    /// The terminal interaction that initiated the request.
    public let source: TerminalTranslationSource

    /// Creates a terminal translation request.
    /// - Parameters:
    ///   - text: The bounded source text.
    ///   - sourceLanguage: The source language, or automatic detection.
    ///   - targetLanguage: The target language.
    ///   - source: The initiating terminal interaction.
    public init(
        text: String,
        sourceLanguage: TerminalTranslationLanguage,
        targetLanguage: TerminalTranslationLanguage,
        source: TerminalTranslationSource
    ) {
        self.text = text
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.source = source
    }
}

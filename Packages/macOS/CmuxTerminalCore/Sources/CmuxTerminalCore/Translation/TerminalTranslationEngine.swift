/// A translation backend available for terminal text.
public enum TerminalTranslationEngine: String, CaseIterable, Sendable {
    /// Uses macOS Translation on supported system versions.
    case system
    /// Uses an OpenAI-compatible chat-completions endpoint.
    case openAICompatible = "openAICompatible"
}

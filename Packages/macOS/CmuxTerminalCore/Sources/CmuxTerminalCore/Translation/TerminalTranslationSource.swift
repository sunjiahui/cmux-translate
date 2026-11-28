/// Describes the terminal interaction that requested a translation.
public enum TerminalTranslationSource: String, Sendable {
    /// A word under a stationary pointer.
    case hover
    /// The user's terminal text selection.
    case selection
    /// A rectangular region dragged over the terminal, screenshot style.
    case region
}

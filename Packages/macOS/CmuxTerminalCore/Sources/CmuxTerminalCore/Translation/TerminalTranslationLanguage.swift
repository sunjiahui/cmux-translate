/// A configured language for terminal translation.
public struct TerminalTranslationLanguage: Equatable, Hashable, Sendable {
    /// A BCP 47 language identifier, such as `en` or `zh-Hans`.
    public let identifier: String

    /// Creates a language from a BCP 47 identifier.
    /// - Parameter identifier: The language identifier.
    public init(_ identifier: String) {
        self.identifier = identifier
    }

    /// Represents automatic source-language detection.
    public static let automatic = TerminalTranslationLanguage("auto")

    /// Whether the source language should be detected automatically.
    public var isAutomatic: Bool {
        identifier == Self.automatic.identifier
    }
}

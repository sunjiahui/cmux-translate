import Foundation

/// Bounds and normalizes terminal text before it reaches a translation backend.
public struct TerminalTranslationRequestPolicy: Sendable {
    /// Maximum UTF-8 bytes sent by one hover or selection request.
    public static let maximumBytes = 16_384

    public init() {}

    /// Normalizes terminal whitespace and enforces the byte limit.
    ///
    /// - Parameter text: Raw terminal text.
    /// - Returns: A non-empty bounded string, or `nil` when the text is empty or
    ///   consists only of control characters and whitespace.
    public func normalizedText(_ text: String) -> String? {
        let scalarText = String(text.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) || $0 == "\n" || $0 == "\t" })
        let trimmed = scalarText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.contains(where: { $0.isLetter || $0.isNumber }) else {
            return nil
        }

        let normalized = trimmed
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\t", with: " ")

        guard let end = normalized.utf8.index(
            normalized.utf8.startIndex,
            offsetBy: min(normalized.utf8.count, Self.maximumBytes),
            limitedBy: normalized.utf8.endIndex
        ) else {
            return nil
        }
        var bounded = String(decoding: normalized.utf8[..<end], as: UTF8.self)
        while bounded.last == "\u{FFFD}", bounded.utf8.count > 0 {
            bounded.removeLast()
        }
        return bounded.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

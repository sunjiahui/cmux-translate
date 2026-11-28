import CmuxTerminalCore

/// Supplies live settings and translation results to one terminal coordinator.
@MainActor
protocol TerminalTranslationRequestRouting: AnyObject {
    var configuration: TerminalTranslationConfiguration { get }

    func translate(
        _ request: TerminalTranslationRequest
    ) async throws -> TerminalTranslationResult
}

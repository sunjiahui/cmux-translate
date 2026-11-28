import CmuxSettings
import CmuxTerminalCore
import Foundation

/// A snapshot of all terminal translation settings used by one request.
struct TerminalTranslationConfiguration: Equatable, Sendable {
    let enabled: Bool
    let hoverEnabled: Bool
    let selectionEnabled: Bool
    let hoverDelayMilliseconds: Int
    let sourceLanguage: TerminalTranslationLanguage
    let targetLanguage: TerminalTranslationLanguage
    let engine: TerminalTranslationEngine
    let openAIBaseURL: String
    let openAIModel: String

    @MainActor
    static func current(catalog: SettingCatalog = SettingCatalog()) -> Self {
        let terminal = catalog.terminal
        return TerminalTranslationConfiguration(
            enabled: terminal.translationEnabled.value(in: .standard),
            hoverEnabled: terminal.translationHoverEnabled.value(in: .standard),
            selectionEnabled: terminal.translationSelectionEnabled.value(in: .standard),
            hoverDelayMilliseconds: min(
                3000,
                max(200, terminal.translationHoverDelayMilliseconds.value(in: .standard))
            ),
            sourceLanguage: TerminalTranslationLanguage(
                terminal.translationSourceLanguage.value(in: .standard)
            ),
            targetLanguage: TerminalTranslationLanguage(
                terminal.translationTargetLanguage.value(in: .standard)
            ),
            engine: TerminalTranslationEngine(
                rawValue: terminal.translationEngine.value(in: .standard)
            ) ?? .system,
            openAIBaseURL: terminal.translationOpenAIBaseURL.value(in: .standard),
            openAIModel: terminal.translationOpenAIModel.value(in: .standard)
        )
    }
}

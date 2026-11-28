import CmuxSettings
import CmuxTerminalCore
import Foundation

/// Composes translation backends from the app's settings and secret stores.
@MainActor
final class TerminalTranslationRuntime {
    private let catalog: SettingCatalog
    private let secretStore: SecretFileStore

    init(catalog: SettingCatalog, secretStore: SecretFileStore) {
        self.catalog = catalog
        self.secretStore = secretStore
    }

    var configuration: TerminalTranslationConfiguration {
        TerminalTranslationConfiguration.current(catalog: catalog)
    }

    func translate(
        _ request: TerminalTranslationRequest
    ) async throws -> TerminalTranslationResult {
        let configuration = configuration
        guard configuration.engine == .openAICompatible else {
            throw TerminalTranslationError.engineUnavailable
        }
        guard let baseURL = URL(string: configuration.openAIBaseURL) else {
            throw TerminalTranslationError.invalidConfiguration
        }
        let apiKey = try await secretStore.value(
            for: catalog.terminal.translationOpenAIAPIKey
        )
        let provider = OpenAICompatibleTranslationProvider(
            baseURL: baseURL,
            model: configuration.openAIModel,
            apiKey: apiKey
        )
        return try await provider.translate(request)
    }
}

extension TerminalTranslationRuntime: TerminalTranslationRequestRouting {}

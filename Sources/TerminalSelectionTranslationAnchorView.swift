#if canImport(Translation)
import CmuxTerminalCore
import SwiftUI
import Translation

/// Invisible SwiftUI host that obtains a macOS Translation session.
@available(macOS 15.0, *)
@MainActor
struct TerminalSelectionTranslationAnchorView: View {
    let request: TerminalTranslationRequest
    let bridge: TerminalSystemTranslationBridge

    var body: some View {
        Color.clear
            .translationTask(configuration) { @Sendable [request, bridge] session in
                await Self.drain(session, request: request, bridge: bridge)
            }
    }

    private var configuration: TranslationSession.Configuration {
        TranslationSession.Configuration(
            source: request.sourceLanguage.isAutomatic
                ? nil
                : Locale.Language(identifier: request.sourceLanguage.identifier),
            target: Locale.Language(identifier: request.targetLanguage.identifier)
        )
    }

    nonisolated private static func drain(
        _ session: TranslationSession,
        request: TerminalTranslationRequest,
        bridge: TerminalSystemTranslationBridge
    ) async {
        do {
            let response = try await session.translate(request.text)
            let result = TerminalTranslationResult(
                sourceText: response.sourceText,
                translatedText: response.targetText,
                sourceLanguage: TerminalTranslationLanguage(
                    response.sourceLanguage.minimalIdentifier
                ),
                targetLanguage: TerminalTranslationLanguage(
                    response.targetLanguage.minimalIdentifier
                ),
                engine: .system
            )
            await bridge.finish(.success(result))
        } catch {
            await bridge.finish(.failure(.invalidResponse))
        }
    }
}

@available(macOS 15.0, *)
@MainActor
final class TerminalSystemTranslationBridge {
    private let completion:
        @MainActor (Result<TerminalTranslationResult, TerminalTranslationError>) -> Void

    init(
        completion: @escaping
            @MainActor (Result<TerminalTranslationResult, TerminalTranslationError>) -> Void
    ) {
        self.completion = completion
    }

    func finish(
        _ result: Result<TerminalTranslationResult, TerminalTranslationError>
    ) {
        completion(result)
    }
}
#endif

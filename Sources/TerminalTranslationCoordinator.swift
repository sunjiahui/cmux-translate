import CmuxTerminalCore
import Foundation
import Observation

/// Owns one terminal surface's translation request state.
@MainActor
@Observable
final class TerminalTranslationCoordinator {
    typealias SystemCancellation = @MainActor () -> Void
    typealias SystemTranslator = @MainActor (
        TerminalTranslationRequest,
        CGRect,
        @escaping @MainActor (Result<TerminalTranslationResult, Error>) -> Void
    ) -> SystemCancellation?
    typealias Delay = @MainActor (Int) async throws -> Void

    private(set) var sourceText = ""
    private(set) var translatedText = ""
    private(set) var errorMessage: String?
    private(set) var isLoading = false
    private(set) var isPresented = false
    private(set) var anchorRect = CGRect.zero
    private(set) var activeSource: TerminalTranslationSource?

    private let runtime: any TerminalTranslationRequestRouting
    private let systemTranslator: SystemTranslator
    private let delay: Delay
    private let onPresent: @MainActor (TerminalTranslationCoordinator, CGRect) -> Void
    private let requestPolicy = TerminalTranslationRequestPolicy()
    private var requestTask: Task<Void, Never>?
    private var cancelSystemTranslation: SystemCancellation?
    private var requestSerial: UInt = 0
    private var cache: [CacheKey: TerminalTranslationResult] = [:]
    private var hoveredRequestKey: CacheKey?

    init(
        runtime: any TerminalTranslationRequestRouting,
        systemTranslator: @escaping SystemTranslator,
        onPresent: @escaping @MainActor (TerminalTranslationCoordinator, CGRect) -> Void,
        delay: @escaping Delay = { milliseconds in
            try await Task.sleep(for: .milliseconds(milliseconds))
        }
    ) {
        self.runtime = runtime
        self.systemTranslator = systemTranslator
        self.onPresent = onPresent
        self.delay = delay
    }

    func requestHover(text: String, anchorRect: CGRect) {
        let configuration = runtime.configuration
        guard configuration.enabled,
              configuration.hoverEnabled else {
            dismiss()
            return
        }
        guard let normalized = requestPolicy.normalizedText(text) else {
            dismiss()
            return
        }
        let key = CacheKey(
            request: .init(
                text: normalized,
                sourceLanguage: configuration.sourceLanguage,
                targetLanguage: configuration.targetLanguage,
                source: .hover
            ),
            configuration: configuration
        )
        guard key != hoveredRequestKey else { return }
        hoveredRequestKey = key
        start(
            text: normalized,
            source: .hover,
            anchorRect: anchorRect,
            delayMilliseconds: configuration.hoverDelayMilliseconds
        )
    }

    func requestSelection(text: String, anchorRect: CGRect) -> Bool {
        let configuration = runtime.configuration
        guard configuration.enabled,
              configuration.selectionEnabled,
              let normalized = requestPolicy.normalizedText(text) else {
            return false
        }
        hoveredRequestKey = nil
        start(
            text: normalized,
            source: .selection,
            anchorRect: anchorRect,
            delayMilliseconds: 0
        )
        return true
    }

    func dismiss() {
        hoveredRequestKey = nil
        requestSerial &+= 1
        requestTask?.cancel()
        requestTask = nil
        cancelSystemTranslation?()
        cancelSystemTranslation = nil
        isLoading = false
        isPresented = false
        activeSource = nil
        sourceText = ""
        translatedText = ""
        errorMessage = nil
    }

    private func start(
        text: String,
        source: TerminalTranslationSource,
        anchorRect: CGRect,
        delayMilliseconds: Int
    ) {
        requestSerial &+= 1
        let serial = requestSerial
        requestTask?.cancel()
        cancelSystemTranslation?()
        cancelSystemTranslation = nil

        let configuration = runtime.configuration
        let request = TerminalTranslationRequest(
            text: text,
            sourceLanguage: configuration.sourceLanguage,
            targetLanguage: configuration.targetLanguage,
            source: source
        )
        self.anchorRect = anchorRect
        activeSource = source
        self.sourceText = text
        translatedText = ""
        errorMessage = nil
        isLoading = false
        isPresented = false

        let key = CacheKey(request: request, configuration: configuration)
        requestTask = Task { [weak self] in
            guard let self else { return }
            do {
                if delayMilliseconds > 0 {
                    try await delay(delayMilliseconds)
                }
                try Task.checkCancellation()
                if let cached = cache[key] {
                    requestTask = nil
                    translatedText = cached.translatedText
                    isPresented = true
                    onPresent(self, anchorRect)
                    return
                }
                isLoading = true
                isPresented = true
                onPresent(self, anchorRect)
                if configuration.engine == .system {
                    cancelSystemTranslation = systemTranslator(
                        request,
                        anchorRect
                    ) { [weak self] result in
                        self?.finish(result, serial: serial, key: key)
                    }
                } else {
                    let result = try await runtime.translate(request)
                    finish(.success(result), serial: serial, key: key)
                }
            } catch {
                finish(.failure(error), serial: serial, key: key)
            }
        }
    }

    private func finish(
        _ result: Result<TerminalTranslationResult, Error>,
        serial: UInt,
        key: CacheKey
    ) {
        guard serial == requestSerial else { return }
        requestTask = nil
        cancelSystemTranslation = nil
        isLoading = false
        switch result {
        case .success(let value):
            cache[key] = value
            if cache.count > 32, let oldest = cache.keys.first {
                cache.removeValue(forKey: oldest)
            }
            translatedText = value.translatedText
        case .failure(let error):
            if error is CancellationError { return }
            errorMessage = Self.errorDescription(error)
        }
    }

    private static func errorDescription(_ error: Error) -> String {
        switch error as? TerminalTranslationError {
        case .missingAPIKey:
            return String(localized: "terminalTranslation.error.missingAPIKey", defaultValue: "Set an API key in Settings > Terminal > Translation.")
        case .invalidConfiguration:
            return String(localized: "terminalTranslation.error.configuration", defaultValue: "Check the API base URL and model in Settings.")
        case .engineUnavailable:
            return String(localized: "terminalTranslation.error.unavailable", defaultValue: "macOS Translation requires macOS 15 or newer. Choose the OpenAI-compatible engine instead.")
        case .httpStatus:
            return String(localized: "terminalTranslation.error.httpStatus", defaultValue: "The translation API rejected the request.")
        case .invalidResponse, .invalidText, nil:
            return String(localized: "terminalTranslation.error.generic", defaultValue: "Translation failed. Check the translation engine settings and try again.")
        }
    }

    private struct CacheKey: Hashable {
        let text: String
        let sourceLanguage: String
        let targetLanguage: String
        let engine: TerminalTranslationEngine
        let openAIBaseURL: String
        let openAIModel: String

        init(
            request: TerminalTranslationRequest,
            configuration: TerminalTranslationConfiguration
        ) {
            text = request.text
            sourceLanguage = request.sourceLanguage.identifier
            targetLanguage = request.targetLanguage.identifier
            engine = configuration.engine
            openAIBaseURL = configuration.openAIBaseURL
            openAIModel = configuration.openAIModel
        }
    }
}

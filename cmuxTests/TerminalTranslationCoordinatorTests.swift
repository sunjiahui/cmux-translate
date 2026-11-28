import CmuxTerminalCore
import Foundation
import Testing
#if canImport(cmux_DEV)
@testable import cmux_DEV
#elseif canImport(cmux)
@testable import cmux
#endif

@MainActor
@Suite("Terminal translation coordination")
struct TerminalTranslationCoordinatorTests {
    @Test("Hover translation remains hidden until its delay completes")
    func hoverDelayDefersPresentation() async {
        let gate = TerminalTranslationDelayGate()
        let runtime = TerminalTranslationTestRuntime(
            configuration: TerminalTranslationConfiguration(
                enabled: true,
                hoverEnabled: true,
                selectionEnabled: true,
                hoverDelayMilliseconds: 500,
                sourceLanguage: .automatic,
                targetLanguage: .init("zh-Hans"),
                engine: .openAICompatible,
                openAIBaseURL: "https://example.test/v1",
                openAIModel: "translator"
            )
        )
        let (presentations, presentationContinuation) = AsyncStream<Void>.makeStream()
        let coordinator = TerminalTranslationCoordinator(
            runtime: runtime,
            systemTranslator: { _, _, _ in nil },
            onPresent: { _, _ in presentationContinuation.yield(()) },
            delay: { _ in await gate.wait() }
        )

        coordinator.requestHover(
            text: "hello",
            anchorRect: CGRect(x: 10, y: 20, width: 2, height: 18)
        )

        #expect(!coordinator.isPresented)
        #expect(!coordinator.isLoading)

        await gate.release()
        var iterator = presentations.makeAsyncIterator()
        _ = await iterator.next()

        #expect(coordinator.isPresented)
        presentationContinuation.finish()
    }
}

@MainActor
private final class TerminalTranslationTestRuntime: TerminalTranslationRequestRouting {
    let configuration: TerminalTranslationConfiguration

    init(configuration: TerminalTranslationConfiguration) {
        self.configuration = configuration
    }

    func translate(
        _ request: TerminalTranslationRequest
    ) async throws -> TerminalTranslationResult {
        TerminalTranslationResult(
            sourceText: request.text,
            translatedText: "translated",
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            engine: .openAICompatible
        )
    }
}

private actor TerminalTranslationDelayGate {
    private var isReleased = false
    private var continuations: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isReleased { return }
        await withCheckedContinuation { continuations.append($0) }
    }

    func release() {
        guard !isReleased else { return }
        isReleased = true
        let pending = continuations
        continuations.removeAll()
        pending.forEach { $0.resume() }
    }
}

import Foundation
import Testing
@testable import CmuxTerminalCore

@Suite("Terminal translation request policy")
struct TerminalTranslationRequestPolicyTests {
    @Test("Normalizes whitespace and removes terminal controls")
    func normalizesText() {
        let policy = TerminalTranslationRequestPolicy()

        #expect(policy.normalizedText("\u{0}  hello\u{7}\r\nworld  ") == "hello\nworld")
        #expect(policy.normalizedText("\t \n") == nil)
        #expect(policy.normalizedText("│─╭╮") == nil)
    }

    @Test("Bounds UTF-8 without splitting multibyte text")
    func boundsUTF8() {
        let policy = TerminalTranslationRequestPolicy()
        let text = String(repeating: "界", count: TerminalTranslationRequestPolicy.maximumBytes)
        let normalized = policy.normalizedText(text)

        #expect(normalized != nil)
        #expect(normalized?.utf8.count ?? 0 <= TerminalTranslationRequestPolicy.maximumBytes)
        #expect(normalized?.last != "\u{FFFD}")
    }
}

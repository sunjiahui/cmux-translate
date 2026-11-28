import AppKit
import SwiftUI

/// Displays the current hover or selection translation.
@MainActor
struct TerminalTranslationPopoverView: View {
    @Bindable var coordinator: TerminalTranslationCoordinator
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(coordinator.sourceText)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .lineLimit(3)

            Divider()

            if coordinator.isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(String(localized: "terminalTranslation.loading", defaultValue: "Translating…"))
                }
            } else if let errorMessage = coordinator.errorMessage {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(coordinator.translatedText)
                    .font(.system(size: 13))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(coordinator.translatedText, forType: .string)
                } label: {
                    Label(
                        String(localized: "terminalTranslation.copy", defaultValue: "Copy Translation"),
                        systemImage: "doc.on.doc"
                    )
                }
                .buttonStyle(.borderless)
                .disabled(coordinator.translatedText.isEmpty)

                Spacer()

                Button(String(localized: "terminalTranslation.close", defaultValue: "Close")) {
                    coordinator.dismiss()
                    onClose()
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(12)
        .frame(minWidth: 260, idealWidth: 340, maxWidth: 420)
    }
}

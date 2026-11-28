import AppKit
import SwiftUI

/// Displays the current hover, selection or region translation.
@MainActor
struct TerminalTranslationPopoverView: View {
    @Bindable var coordinator: TerminalTranslationCoordinator
    let onClose: () -> Void

    private var isCompact: Bool {
        coordinator.activeSource == .hover
    }

    private var width: CGFloat {
        guard !isCompact else { return 340 }
        // Match the dragged region so the result reads at the same width.
        let available = (NSScreen.main?.visibleFrame.width ?? 1_200) - 48
        return min(max(480, coordinator.sourceRegionWidth + 32), max(480, available))
    }

    private var sourceLineLimit: Int? {
        isCompact ? 3 : 6
    }

    private var textWidth: CGFloat {
        max(120, width - 48)
    }

    private var translationFontSize: CGFloat {
        isCompact ? 13 : 13.5
    }

    private var translationScrolls: Bool {
        measuredTranslationHeight > 340
    }

    private var measuredTranslationHeight: CGFloat {
        measure(
            coordinator.translatedText,
            font: .systemFont(ofSize: translationFontSize),
            width: textWidth
        ) + 24
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            content
            Divider()
                .opacity(0.6)
            footer
        }
        .padding(14)
        .frame(width: width)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "character.bubble")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(String(localized: "terminalTranslation.translation", defaultValue: "Translation"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 16, height: 16)
                    .background(Circle().fill(Color.primary.opacity(0.055)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(String(localized: "terminalTranslation.close", defaultValue: "Close"))
        }
    }

    @ViewBuilder
    private var content: some View {
        if coordinator.isLoading {
            HStack(spacing: 9) {
                ProgressView()
                    .controlSize(.small)
                Text(String(localized: "terminalTranslation.loading", defaultValue: "Translating…"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
        } else if let errorMessage = coordinator.errorMessage {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                Text(errorMessage)
                    .font(.system(size: 12.5))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.orange.opacity(0.08))
            )
        } else {
            VStack(alignment: .leading, spacing: 8) {
                sourceBlock
                translationBlock
            }
        }
    }

    private var sourceBlock: some View {
        Text(coordinator.sourceText)
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(.secondary)
            .lineLimit(sourceLineLimit)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
    }

    @ViewBuilder
    private var translationBlock: some View {
        if isCompact {
            translationText
                .fixedSize(horizontal: false, vertical: true)
        } else if translationScrolls {
            ScrollView(.vertical) {
                translationText
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
            .frame(height: 340)
            .background(translationBackground)
        } else {
            translationText
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(translationBackground)
        }
    }

    private var translationBackground: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.primary.opacity(0.035))
    }

    private var translationText: some View {
        Text(coordinator.translatedText)
            .font(.system(size: translationFontSize))
            .lineSpacing(3)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                copy(coordinator.translatedText)
            } label: {
                Label(
                    String(localized: "terminalTranslation.copy", defaultValue: "Copy Translation"),
                    systemImage: "doc.on.doc"
                )
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(coordinator.translatedText.isEmpty)

            Button {
                copy(coordinator.sourceText)
            } label: {
                Label(
                    String(localized: "terminalTranslation.copySource", defaultValue: "Copy Source"),
                    systemImage: "text.quote"
                )
            }
            .buttonStyle(.borderless)
            .controlSize(.small)
            .foregroundStyle(.secondary)
            .disabled(coordinator.sourceText.isEmpty)

            Spacer()
        }
    }

    private func measure(_ text: String, font: NSFont, width: CGFloat) -> CGFloat {
        guard !text.isEmpty, width > 0 else { return 0 }
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let rect = attributed.boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        return ceil(rect.height)
    }

    private func close() {
        coordinator.dismiss()
        onClose()
    }

    private func copy(_ text: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

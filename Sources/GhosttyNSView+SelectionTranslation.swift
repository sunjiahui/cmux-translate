import AppKit
import CmuxTerminalCore
import GhosttyKit
import SwiftUI

extension GhosttyNSView {
    func addTranslateSelectionMenuItem(to menu: NSMenu, surface: ghostty_surface_t) {
        guard let settingsRuntime = AppDelegate.shared?.settingsRuntime else {
            return
        }
        let configuration = TerminalTranslationConfiguration.current(
            catalog: settingsRuntime.catalog
        )
        guard configuration.enabled,
              configuration.selectionEnabled,
              let selectionText = readSelectionSnapshot(surface: surface)?.string,
              !selectionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        let translateItem = menu.addItem(
            withTitle: String(localized: "terminalContextMenu.translateSelection", defaultValue: "Translate Selection"),
            action: #selector(translateCurrentSelection(_:)),
            keyEquivalent: ""
        )
        translateItem.target = self
        translateItem.image = NSImage(systemSymbolName: "translate", accessibilityDescription: nil)
    }

    @objc func translateCurrentSelection(_ sender: Any?) {
        guard let snapshot = readSelectionSnapshot(),
              let coordinator = ensureTerminalTranslationCoordinator() else {
            NSSound.beep()
            return
        }
        let anchorHeight: CGFloat = 22
        let anchorRect = NSRect(
            x: min(max(0, snapshot.topLeft.x), bounds.width - 1),
            y: min(max(0, bounds.height - snapshot.topLeft.y - anchorHeight), bounds.height - 1),
            width: 2,
            height: anchorHeight
        )
        guard coordinator.requestSelection(
            text: snapshot.string,
            anchorRect: anchorRect
        ) else {
            NSSound.beep()
            return
        }
    }

    func updateTerminalTranslationHover(
        at point: NSPoint,
        surface: ghostty_surface_t
    ) {
        guard let settingsRuntime = AppDelegate.shared?.settingsRuntime else {
            dismissTerminalTranslationHover()
            return
        }
        let configuration = TerminalTranslationConfiguration.current(
            catalog: settingsRuntime.catalog
        )
        guard configuration.enabled else {
            dismissTerminalTranslationHover()
            return
        }
        guard configuration.hoverEnabled,
              !ghostty_surface_has_selection(surface) else {
            dismissHoveredTerminalTranslationOnly()
            return
        }
        guard !passwordInputIsActive,
              let text = hoveredTranslationText(surface: surface),
              let coordinator = ensureTerminalTranslationCoordinator() else {
            dismissHoveredTerminalTranslationOnly()
            return
        }
        let anchorRect = NSRect(
            x: min(max(0, point.x), bounds.width - 1),
            y: min(max(0, point.y), bounds.height - 1),
            width: 1,
            height: 18
        )
        coordinator.requestHover(text: text, anchorRect: anchorRect)
    }

    func dismissTerminalTranslationHover() {
        terminalTranslationCoordinator?.dismiss()
        terminalTranslationPopover?.close()
        terminalTranslationPopover = nil
        selectionTranslationHostView?.removeFromSuperview()
        selectionTranslationHostView = nil
    }

    private func dismissHoveredTerminalTranslationOnly() {
        guard terminalTranslationCoordinator?.activeSource == .hover else {
            return
        }
        dismissTerminalTranslationHover()
    }

    func handleTerminalTranslationMouseExit() {
        guard terminalTranslationPopover?.isShown != true,
              terminalTranslationCoordinator?.activeSource == .hover else {
            return
        }
        dismissTerminalTranslationHover()
    }

    private var passwordInputIsActive: Bool {
        terminalSurface?.hostedView.passwordInputIndicatorView.state.isActive == true
    }

    private func hoveredTranslationText(surface: ghostty_surface_t) -> String? {
        var text = ghostty_text_s()
        guard ghostty_surface_quicklook_word(surface, &text) else { return nil }
        defer { ghostty_surface_free_text(surface, &text) }
        guard text.text_len > 0, let bytes = text.text else { return nil }
        return String(decoding: Data(bytes: bytes, count: Int(text.text_len)), as: UTF8.self)
    }

    private func ensureTerminalTranslationCoordinator() -> TerminalTranslationCoordinator? {
        if let terminalTranslationCoordinator {
            return terminalTranslationCoordinator
        }
        guard let settingsRuntime = AppDelegate.shared?.settingsRuntime else {
            return nil
        }
        let runtime = TerminalTranslationRuntime(
            catalog: settingsRuntime.catalog,
            secretStore: settingsRuntime.secretStore
        )
        let coordinator = TerminalTranslationCoordinator(
            runtime: runtime,
            systemTranslator: { [weak self] request, anchor, completion in
                self?.runSystemTranslation(request, anchorRect: anchor, completion: completion)
            },
            onPresent: { [weak self] coordinator, anchorRect in
                self?.showTerminalTranslationPopover(
                    for: coordinator,
                    anchorRect: anchorRect
                )
            }
        )
        terminalTranslationCoordinator = coordinator
        return coordinator
    }

    private func showTerminalTranslationPopover(
        for coordinator: TerminalTranslationCoordinator,
        anchorRect: CGRect
    ) {
        let popover = terminalTranslationPopover ?? {
            let created = NSPopover()
            created.behavior = .transient
            created.animates = true
            created.delegate = self
            return created
        }()
        terminalTranslationPopover = popover
        if popover.isShown {
            popover.positioningRect = anchorRect
            return
        }
        popover.contentViewController = NSHostingController(rootView:
            TerminalTranslationPopoverView(
                coordinator: coordinator,
                onClose: { [weak self] in
                    self?.terminalTranslationPopover?.close()
                }
            )
        )
        popover.show(
            relativeTo: anchorRect,
            of: self,
            preferredEdge: .maxY
        )
    }

    private func runSystemTranslation(
        _ request: TerminalTranslationRequest,
        anchorRect: CGRect,
        completion: @escaping @MainActor (Result<TerminalTranslationResult, Error>) -> Void
    ) -> TerminalTranslationCoordinator.SystemCancellation? {
        #if canImport(Translation)
        guard #available(macOS 15.0, *) else {
            completion(.failure(TerminalTranslationError.engineUnavailable))
            return nil
        }
        selectionTranslationHostView?.removeFromSuperview()
        weak var hostReference: NSView?
        let bridge = TerminalSystemTranslationBridge(
            completion: { [weak self] result in
                hostReference?.removeFromSuperview()
                if self?.selectionTranslationHostView === hostReference {
                    self?.selectionTranslationHostView = nil
                }
                completion(result.mapError { $0 as Error })
            }
        )
        let host = NSHostingView(rootView: TerminalSelectionTranslationAnchorView(
            request: request,
            bridge: bridge
        ))
        hostReference = host
        host.frame = NSRect(origin: anchorRect.origin, size: NSSize(width: 1, height: 1))
        addSubview(host)
        selectionTranslationHostView = host
        return { [weak self, weak host] in
            host?.removeFromSuperview()
            if self?.selectionTranslationHostView === host {
                self?.selectionTranslationHostView = nil
            }
        }

        #else
        completion(.failure(TerminalTranslationError.engineUnavailable))
        return nil
        #endif
    }
}

extension GhosttyNSView: NSPopoverDelegate {
    func popoverDidClose(_ notification: Notification) {
        guard let closed = notification.object as? NSPopover,
              closed === terminalTranslationPopover else {
            return
        }
        terminalTranslationPopover = nil
        terminalTranslationCoordinator?.dismiss()
        selectionTranslationHostView?.removeFromSuperview()
        selectionTranslationHostView = nil
    }
}

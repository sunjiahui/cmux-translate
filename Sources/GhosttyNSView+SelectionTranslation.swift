import AppKit
import CmuxTerminalCore
import GhosttyKit
import SwiftUI

/// Translucent marquee drawn while the user selects a region to translate.
@MainActor
private final class TerminalTranslationRegionOverlayView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.16).cgColor
        layer?.borderColor = NSColor.controlAccentColor.cgColor
        layer?.borderWidth = 1
        layer?.cornerRadius = 2
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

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
        surface: ghostty_surface_t,
        modifiers: NSEvent.ModifierFlags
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
        guard terminalTranslationRegionStart == nil else {
            dismissHoveredTerminalTranslationOnly()
            return
        }
        // Word translation is explicit: hold ⇧⌥ so ordinary pointer movement
        // never sends terminal text to a translation engine.
        guard modifiers.intersection(.deviceIndependentFlagsMask).contains([.option, .shift]) else {
            dismissHoveredTerminalTranslationOnly()
            return
        }
        // Ignore pointer positions outside the terminal pane, such as the
        // sidebar, toolbar and menu bar.
        guard bounds.contains(point) else {
            dismissHoveredTerminalTranslationOnly()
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
        if let popover = terminalTranslationPopover {
            popover.animates = false
            terminalTranslationPopoverPendingProgrammaticClose = popover
            popover.close()
        }
        terminalTranslationPopover = nil
        selectionTranslationHostView?.removeFromSuperview()
        selectionTranslationHostView = nil
    }

    private func dismissHoveredTerminalTranslationOnly() {
        guard terminalTranslationCoordinator?.isSystemTranslationInFlight != true,
              terminalTranslationCoordinator?.activeSource == .hover else {
            return
        }
        dismissTerminalTranslationHover()
    }

    func handleTerminalTranslationMouseExit() {
        guard terminalTranslationCoordinator?.isSystemTranslationInFlight != true,
              terminalTranslationPopover?.isShown != true,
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
            },
            onDismiss: { [weak self] in
                self?.closeTerminalTranslationPopoverProgrammatically()
            }
        )
        terminalTranslationCoordinator = coordinator
        return coordinator
    }

    private func closeTerminalTranslationPopoverProgrammatically() {
        guard let popover = terminalTranslationPopover else { return }
        // A transient popover can defer didClose indefinitely while its anchor
        // view is detaching, so close without animation and remember the exact
        // popover that this close belongs to.
        popover.animates = false
        terminalTranslationPopoverPendingProgrammaticClose = popover
        popover.close()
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
            if terminalTranslationPopoverPendingProgrammaticClose === popover {
                // A new request is replacing this popover; do not let the
                // closing animation swallow the re-present.
                popover.animates = false
                popover.close()
            } else {
                popover.positioningRect = anchorRect
                return
            }
        }
        popover.contentViewController = NSHostingController(rootView:
            TerminalTranslationPopoverView(coordinator: coordinator)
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

    // MARK: - Region translation (screenshot-style drag)

    /// Starts a screenshot-style region selection when the translation gesture
    /// is pressed. Returns `true` when the event was consumed.
    func beginTerminalTranslationRegionSelection(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard event.type == .leftMouseDown,
              flags.contains([.option, .shift]),
              let settingsRuntime = AppDelegate.shared?.settingsRuntime else {
            return false
        }
        let configuration = TerminalTranslationConfiguration.current(
            catalog: settingsRuntime.catalog
        )
        let point = convert(event.locationInWindow, from: nil)
        guard configuration.enabled,
              let surface = terminalTranslationSurface,
              bounds.contains(point),
              !passwordInputIsActive,
              terminalTranslationGridGeometry(surface: surface) != nil else {
            return false
        }

        dismissTerminalTranslationHover()
        cancelTerminalPointerGestureForTranslation()
        terminalTranslationRegionStart = point
        installTerminalTranslationRegionOverlay()
        updateTerminalTranslationRegionOverlay(
            to: terminalTranslationRegionRect(from: point, to: point)
        )
        window?.makeFirstResponder(self)
        if !terminalTranslationRegionCursorPushed {
            NSCursor.crosshair.push()
            terminalTranslationRegionCursorPushed = true
        }
        return true
    }

    /// Updates the marquee during a region drag. Returns `true` when consumed.
    func updateTerminalTranslationRegionSelection(with event: NSEvent) -> Bool {
        guard let start = terminalTranslationRegionStart else { return false }
        let point = terminalTranslationRegionClampedPoint(
            convert(event.locationInWindow, from: nil)
        )
        updateTerminalTranslationRegionOverlay(
            to: terminalTranslationRegionRect(from: start, to: point)
        )
        return true
    }

    /// Finishes the marquee, extracts the covered terminal text and translates
    /// it. Returns `true` when the event was consumed.
    func finishTerminalTranslationRegionSelection(with event: NSEvent) -> Bool {
        guard let start = terminalTranslationRegionStart else { return false }
        let point = terminalTranslationRegionClampedPoint(
            convert(event.locationInWindow, from: nil)
        )
        let rect = terminalTranslationRegionRect(from: start, to: point)
        endTerminalTranslationRegionSelection()

        guard let surface = terminalTranslationSurface,
              let text = terminalTranslationRegionText(in: rect, surface: surface),
              let coordinator = ensureTerminalTranslationCoordinator() else {
            NSSound.beep()
            return true
        }
        if !coordinator.requestRegion(
            text: text,
            anchorRect: rect,
            sourceWidth: rect.width
        ) {
            NSSound.beep()
        }
        return true
    }

    /// Cancels an in-progress marquee with Escape. Returns `true` when consumed.
    func cancelTerminalTranslationRegionSelectionIfNeeded(with event: NSEvent) -> Bool {
        guard terminalTranslationRegionStart != nil, event.keyCode == 53 else {
            return false
        }
        endTerminalTranslationRegionSelection()
        return true
    }

    private func installTerminalTranslationRegionOverlay() {
        terminalTranslationRegionOverlay?.removeFromSuperview()
        let overlay = TerminalTranslationRegionOverlayView(frame: .zero)
        addSubview(overlay)
        terminalTranslationRegionOverlay = overlay
    }

    private func updateTerminalTranslationRegionOverlay(to rect: NSRect) {
        terminalTranslationRegionOverlay?.frame = rect
    }

    func endTerminalTranslationRegionSelection() {
        terminalTranslationRegionStart = nil
        terminalTranslationRegionOverlay?.removeFromSuperview()
        terminalTranslationRegionOverlay = nil
        if terminalTranslationRegionCursorPushed {
            NSCursor.pop()
            terminalTranslationRegionCursorPushed = false
        }
    }

    private func terminalTranslationRegionClampedPoint(_ point: NSPoint) -> NSPoint {
        NSPoint(
            x: min(max(0, point.x), bounds.width),
            y: min(max(0, point.y), bounds.height)
        )
    }

    private func terminalTranslationRegionRect(from start: NSPoint, to end: NSPoint) -> NSRect {
        NSRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }

    private struct TerminalTranslationGridGeometry {
        let gridRect: NSRect
        let cellWidth: CGFloat
        let cellHeight: CGFloat
        let columns: Int
        let rows: Int
    }

    private func terminalTranslationGridGeometry(
        surface: ghostty_surface_t
    ) -> TerminalTranslationGridGeometry? {
        var metrics = ghostty_surface_grid_metrics_s()
        guard ghostty_surface_grid_metrics(surface, &metrics),
              metrics.columns > 0,
              metrics.rows > 0,
              metrics.cell_width.isFinite, metrics.cell_width > 0,
              metrics.cell_height.isFinite, metrics.cell_height > 0,
              metrics.padding_left.isFinite, metrics.padding_top.isFinite else {
            return nil
        }
        let cellWidth = CGFloat(metrics.cell_width)
        let cellHeight = CGFloat(metrics.cell_height)
        let gridRect = NSRect(
            x: CGFloat(metrics.padding_left),
            y: bounds.height - CGFloat(metrics.padding_top) - CGFloat(metrics.rows) * cellHeight,
            width: CGFloat(metrics.columns) * cellWidth,
            height: CGFloat(metrics.rows) * cellHeight
        )
        return TerminalTranslationGridGeometry(
            gridRect: gridRect,
            cellWidth: cellWidth,
            cellHeight: cellHeight,
            columns: Int(metrics.columns),
            rows: Int(metrics.rows)
        )
    }

    private func terminalTranslationRegionText(
        in rect: NSRect,
        surface: ghostty_surface_t
    ) -> String? {
        guard let geometry = terminalTranslationGridGeometry(surface: surface),
              let range = TerminalTranslationRegionGeometry.cellRange(
                for: rect,
                gridRect: geometry.gridRect,
                cellWidth: geometry.cellWidth,
                cellHeight: geometry.cellHeight,
                columns: geometry.columns,
                rows: geometry.rows
              ) else {
            return nil
        }

        var selection = ghostty_selection_s()
        selection.top_left.tag = GHOSTTY_POINT_VIEWPORT
        selection.top_left.coord = GHOSTTY_POINT_COORD_EXACT
        selection.top_left.x = UInt32(range.startColumn)
        selection.top_left.y = UInt32(range.startRow)
        selection.bottom_right.tag = GHOSTTY_POINT_VIEWPORT
        selection.bottom_right.coord = GHOSTTY_POINT_COORD_EXACT
        selection.bottom_right.x = UInt32(range.endColumn)
        selection.bottom_right.y = UInt32(range.endRow)
        selection.rectangle = true

        var text = ghostty_text_s()
        guard ghostty_surface_read_text(surface, selection, &text) else { return nil }
        defer { ghostty_surface_free_text(surface, &text) }
        guard text.text_len > 0, let bytes = text.text else { return nil }
        let raw = String(decoding: Data(bytes: bytes, count: Int(text.text_len)), as: UTF8.self)
        let trimmedLines = raw
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> String in
                var value = String(line)
                while value.last == " " || value.last == "\t" {
                    value.removeLast()
                }
                return value
            }
        let joined = trimmedLines
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? nil : joined
    }
}

extension GhosttyNSView: NSPopoverDelegate {
    func popoverDidClose(_ notification: Notification) {
        guard let closed = notification.object as? NSPopover else { return }
        // An orphaned close (we already nil'd or replaced the property) must
        // still consume its own pending marker so the flag cannot leak.
        if let pending = terminalTranslationPopoverPendingProgrammaticClose,
           pending === closed {
            terminalTranslationPopoverPendingProgrammaticClose = nil
            if terminalTranslationPopover === closed {
                terminalTranslationPopover = nil
            }
            return
        }
        guard closed === terminalTranslationPopover else {
            return
        }
        terminalTranslationPopover = nil
        guard terminalTranslationCoordinator?.isSystemTranslationInFlight != true else {
            return
        }
        terminalTranslationCoordinator?.dismiss()
        selectionTranslationHostView?.removeFromSuperview()
        selectionTranslationHostView = nil
    }
}

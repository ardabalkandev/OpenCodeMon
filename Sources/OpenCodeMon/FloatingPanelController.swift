import AppKit
import SwiftUI

@MainActor
final class FloatingPanelController {

    private var panel: NSPanel?
    private let store: UsageStore
    private static let frameAutosaveName = "OpenCodeMonFloatingPanel"

    init(store: UsageStore) {
        self.store = store
        store.floatingCompactChange = { [weak self] compact in
            self?.setCompact(compact)
        }
    }

    var isVisible: Bool { panel?.isVisible ?? false }

    func setVisible(_ visible: Bool) {
        if visible { show() } else { hide() }
    }

    private func show() {
        if panel == nil { panel = makePanel() }
        guard let panel else { return }
        panel.orderFrontRegardless()
    }

    private func hide() {
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let compact = store.floatingCompact
        let contentSize = Self.contentSize(compact: compact)

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true

        let hosting = NSHostingView(rootView: FloatingWidgetView(store: store))
        hosting.frame = NSRect(origin: .zero, size: contentSize)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        let doubleClick = NSClickGestureRecognizer(target: self, action: #selector(handleDoubleClick))
        doubleClick.numberOfClicksRequired = 2
        hosting.addGestureRecognizer(doubleClick)

        panel.setFrameAutosaveName(Self.frameAutosaveName)
        reconcileSize(panel, compact: compact)
        if panel.frame.origin == .zero {
            positionDefault(panel)
        }

        return panel
    }

    @objc private func handleDoubleClick() {
        store.floatingCompact.toggle()
    }

    private func setCompact(_ compact: Bool) {
        guard let panel else { return }
        let target = Self.contentSize(compact: compact)
        let old = panel.frame
        var frame = NSRect(
            x: old.minX,
            y: old.maxY - target.height,
            width: target.width,
            height: target.height
        )
        frame = Self.clamp(frame, to: panel.screen ?? NSScreen.main)
        panel.setFrame(frame, display: true, animate: true)
    }

    private func reconcileSize(_ panel: NSPanel, compact: Bool) {
        let target = Self.contentSize(compact: compact)
        let f = panel.frame
        guard f.size != target else { return }
        let frame = NSRect(x: f.minX, y: f.maxY - target.height, width: target.width, height: target.height)
        panel.setFrame(frame, display: false)
    }

    private static func contentSize(compact: Bool) -> NSSize {
        let size = compact ? FloatingWidgetView.miniContentSize : FloatingWidgetView.largeContentSize
        return NSSize(width: size.width, height: size.height)
    }

    private static func clamp(_ frame: NSRect, to screen: NSScreen?) -> NSRect {
        guard let visible = screen?.visibleFrame else { return frame }
        var f = frame
        f.origin.x = min(max(f.origin.x, visible.minX), visible.maxX - f.width)
        f.origin.y = min(max(f.origin.y, visible.minY), visible.maxY - f.height)
        return f
    }

    private func positionDefault(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let x = visible.maxX - panel.frame.width - 24
        let y = visible.maxY - panel.frame.height - 24
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

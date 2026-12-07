import AppKit
import SwiftUI

/// Borderless floating panel that can take keyboard focus (for the prompt field).
final class FloatingPanel: NSPanel {
    var onEscape: (() -> Void)?
    init(contentRect: NSRect) {
        super.init(contentRect: contentRect,
                   styleMask: [.borderless, .nonactivatingPanel, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        animationBehavior = .utilityWindow
        minSize = NSSize(width: 380, height: 480)
    }
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    let panel: FloatingPanel
    let state: AppState
    private let settings = AppSettings.shared

    init(state: AppState) {
        self.state = state
        let saved = UserDefaults.standard.string(forKey: "panelSize").map(NSSizeFromString)
        let size = (saved?.width ?? 0) >= 380 ? saved! : NSSize(width: 460, height: 760)
        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size))
        super.init()
        let host = NSHostingView(rootView: RootView().environmentObject(state).environmentObject(state.agent).environmentObject(AppSettings.shared))
        host.sizingOptions = []
        panel.contentView = host
        panel.delegate = self
        panel.onEscape = { [weak self] in self?.hide() }
    }

    var isVisible: Bool { panel.isVisible }

    func toggle() { isVisible && panel.isKeyWindow ? hide() : show() }

    func show(tab: PanelTab? = nil) {
        if let tab { state.tab = tab }
        if !panel.isVisible { position() }
        panel.alphaValue = 0
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            panel.animator().alphaValue = 1
        }
        state.agent.warmUp()
        state.focusToken = UUID()
    }

    func hide() {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in self?.panel.orderOut(nil); self?.panel.alphaValue = 1 }
        })
    }

    private func position() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let vf = screen.visibleFrame
        var size = panel.frame.size
        size.height = min(size.height, vf.height - 24)
        let x: CGFloat
        switch settings.panelPosition {
        case .right: x = vf.maxX - size.width - 12
        case .left: x = vf.minX + 12
        case .center: x = vf.midX - size.width / 2
        }
        let y = settings.panelPosition == .center ? vf.midY - size.height / 2 : vf.maxY - size.height - 12
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }

    func windowDidResize(_ notification: Notification) {
        UserDefaults.standard.set(NSStringFromSize(panel.frame.size), forKey: "panelSize")
    }

    func windowDidResignKey(_ notification: Notification) {
        if settings.hideOnFocusLoss && !state.agent.items.contains(where: { $0.approval?.state == .pending }) { hide() }
    }
}

// MARK: - Floating orb widget

final class OrbPanel: NSPanel {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 64, height: 64),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
    }
    override var canBecomeKey: Bool { false }
}

@MainActor
final class OrbController: NSObject, NSWindowDelegate {
    let panel = OrbPanel()
    init(state: AppState, onToggle: @escaping () -> Void, onCapture: @escaping () -> Void) {
        super.init()
        panel.contentView = NSHostingView(rootView: OrbView(onToggle: onToggle, onCapture: onCapture).environmentObject(state).environmentObject(state.agent))
        panel.delegate = self
        if let s = UserDefaults.standard.string(forKey: "orbOrigin") {
            panel.setFrameOrigin(NSPointFromString(s))
        } else if let vf = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: vf.maxX - 84, y: vf.minY + 120))
        }
    }
    func setVisible(_ v: Bool) { v ? panel.orderFrontRegardless() : panel.orderOut(nil) }
    func windowDidMove(_ notification: Notification) {
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: "orbOrigin")
    }
}

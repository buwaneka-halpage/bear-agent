import AppKit
import SwiftUI

enum PanelTab: String, CaseIterable, Identifiable {
    case agent, capture, notes, organize, settings
    var id: String { rawValue }
    var label: String {
        switch self {
        case .agent: "Agent"
        case .capture: "Capture"
        case .notes: "Notes"
        case .organize: "Organize"
        case .settings: "Settings"
        }
    }
    var symbol: String {
        switch self {
        case .agent: "sparkles"
        case .capture: "square.and.pencil"
        case .notes: "doc.text.magnifyingglass"
        case .organize: "square.grid.2x2"
        case .settings: "gearshape"
        }
    }
}

/// Shared UI state for the panel.
@MainActor
final class AppState: ObservableObject {
    @Published var tab: PanelTab = .agent
    @Published var focusToken = UUID()
    @Published var pendingPrompt: String?            // prefilled into the agent composer
    @Published var pendingContext: [AttachedContext] = []
    @Published var toast: String?
    @Published var pendingFiles: [StagedFile] = []
    let agent = ClaudeAgent()
    weak var delegate: AppDelegate?

    /// Sends a prompt to the agent and switches to its tab.
    func ask(_ prompt: String, context: [AttachedContext] = [], files: [StagedFile] = [], autoSend: Bool = true) {
        tab = .agent
        if autoSend {
            agent.send(prompt, context: context.map { ($0.label, $0.body) }, files: files)
        } else {
            pendingPrompt = prompt
            pendingContext = context
            pendingFiles = files
        }
    }

    /// Hides the panel, lets the user select a screen region or window, then brings the panel back.
    func screenshot() async -> StagedFile? {
        delegate?.panel.hide()
        try? await Task.sleep(for: .milliseconds(300))
        let f = await Media.screenshot()
        delegate?.panel.show()
        return f
    }

    func flash(_ message: String) {
        toast = message
        Task { try? await Task.sleep(for: .seconds(2.2)); if toast == message { toast = nil } }
    }
}

struct AttachedContext: Identifiable, Hashable {
    let id = UUID()
    let label: String
    let body: String
    let symbol: String
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let state = AppState()
    var panel: PanelController!
    var orb: OrbController!
    var statusItem: NSStatusItem!
    var hotKey: HotKey?
    let settings = AppSettings.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        state.delegate = self
        panel = PanelController(state: state)
        orb = OrbController(state: state, onToggle: { [weak self] in self?.panel.toggle() },
                            onCapture: { [weak self] in self?.panel.show(tab: .capture) })
        orb.setVisible(settings.showOrb)
        setupStatusItem()
        registerHotKey()
        NotificationCenter.default.addObserver(forName: .hotKeyChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.registerHotKey() }
        }
        NotificationCenter.default.addObserver(forName: .orbVisibilityChanged, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.orb.setVisible(self?.settings.showOrb ?? true) }
        }
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
        if !BearCLI.isInstalled { state.flash("Bear 2.8+ not found in /Applications") }
        Media.cleanup()
        if !UserDefaults.standard.bool(forKey: "launchedBefore") {
            UserDefaults.standard.set(true, forKey: "launchedBefore")
            panel.show()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        state.agent.saveCurrent()
        state.agent.stop()
    }

    // MARK: Status item (menu bar widget)

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            b.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Bear Agent")
            b.image?.isTemplate = true
            b.target = self
            b.action = #selector(statusClicked(_:))
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            let menu = buildMenu()
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            panel.toggle()
        }
    }

    private func buildMenu() -> NSMenu {
        let m = NSMenu()
        func item(_ title: String, _ symbol: String, _ key: String = "", _ action: @escaping () -> Void) {
            let i = ClosureMenuItem(title: title, keyEquivalent: key, action: action)
            i.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            m.addItem(i)
        }
        item("Open Agent  \(settings.hotKeyPreset.label)", "sparkles") { [weak self] in self?.panel.show(tab: .agent) }
        item("Quick Capture", "square.and.pencil") { [weak self] in self?.panel.show(tab: .capture) }
        item("Browse Notes", "doc.text.magnifyingglass") { [weak self] in self?.panel.show(tab: .notes) }
        item("Organize", "square.grid.2x2") { [weak self] in self?.panel.show(tab: .organize) }
        m.addItem(.separator())
        item("Ask about Bear selection", "selection.pin.in.out") { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                if let sel = await BearCLI.selection(), let id = sel.id {
                    let text = (sel.selectionText ?? "").isEmpty ? ((try? await BearCLI.content(id)) ?? "") : sel.selectionText!
                    self.state.pendingContext = [AttachedContext(label: sel.title ?? "Selection", body: text, symbol: "selection.pin.in.out")]
                }
                self.panel.show(tab: .agent)
            }
        }
        item("Today's daily note", "calendar") {
            Task {
                if let n = await BearCLI.findByTitle(BearCLI.todayTitle()) { BearCLI.open(n.id) }
                else if let n = try? await BearCLI.create(title: BearCLI.todayTitle(), content: "## Log\n\n## Tasks\n\n## Notes\n", tags: [AppSettings.shared.dailyTag], ifNotExists: true) { BearCLI.open(n.id) }
            }
        }
        m.addItem(.separator())
        let orbItem = ClosureMenuItem(title: "Show Floating Widget", keyEquivalent: "") { [weak self] in self?.settings.showOrb.toggle() }
        orbItem.state = settings.showOrb ? .on : .off
        m.addItem(orbItem)
        item("Settings…", "gearshape", ",") { [weak self] in self?.panel.show(tab: .settings) }
        m.addItem(.separator())
        item("Quit Bear Agent", "power", "q") { NSApp.terminate(nil) }
        return m
    }

    // MARK: Hotkey

    func registerHotKey() {
        hotKey = nil
        let p = settings.hotKeyPreset
        hotKey = HotKey(keyCode: p.keyCode, modifiers: p.modifiers) { [weak self] in
            Task { @MainActor in self?.panel.toggle() }
        }
    }

    // MARK: URL scheme  bearagent://toggle | show | capture | notes | organize | ask?q=… | capture?text=…

    @objc func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue, let url = URLComponents(string: s) else { return }
        let host = url.host ?? ""
        let q = Dictionary((url.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        switch host {
        case "toggle": panel.toggle()
        case "capture":
            if let t = q["text"], !t.isEmpty {
                Task { _ = try? await BearCLI.appendToDaily(t, tag: settings.dailyTag); state.flash("Added to daily note") }
            } else { panel.show(tab: .capture) }
        case "new":
            state.agent.newChat(); panel.show(tab: .agent)
            if let prompt = q["q"], !prompt.isEmpty { state.ask(prompt) }
        case "notes": panel.show(tab: .notes)
        case "organize": panel.show(tab: .organize)
        case "ask":
            panel.show(tab: .agent)
            if let prompt = q["q"], !prompt.isEmpty { state.ask(prompt) }
        default: panel.show()
        }
    }
}

final class ClosureMenuItem: NSMenuItem {
    private let closure: () -> Void
    init(title: String, keyEquivalent: String, action: @escaping () -> Void) {
        closure = action
        super.init(title: title, action: #selector(fire), keyEquivalent: keyEquivalent)
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { closure() }
}

@main
enum Main {
    static func main() {
        let args = CommandLine.arguments
        if args.count >= 3, args[1] == "mcp-attachments" { AttachmentMCPServer.run(stagingDir: args[2]) }
        let app = NSApplication.shared
        let delegate = MainActor.assumeIsolated { AppDelegate() }
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

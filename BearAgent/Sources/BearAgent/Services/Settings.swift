import Foundation
import SwiftUI
import ServiceManagement

enum ApprovalPolicy: String, CaseIterable, Identifiable {
    case readOnly, ask, autoEdit, fullAuto
    var id: String { rawValue }
    var label: String {
        switch self {
        case .readOnly: "Read-only"
        case .ask: "Ask before changes"
        case .autoEdit: "Auto-approve edits"
        case .fullAuto: "Full auto"
        }
    }
    var detail: String {
        switch self {
        case .readOnly: "The agent can search and read, never change notes."
        case .ask: "Every create, edit or tag change shows an approval card."
        case .autoEdit: "Creates and edits run straight away; trash, archive and tag deletes still ask."
        case .fullAuto: "Everything runs without asking. Use with care."
        }
    }
}

enum PanelPosition: String, CaseIterable, Identifiable {
    case right, center, left
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

struct HotKeyPreset: Identifiable, Hashable {
    let id: String
    let label: String
    let keyCode: UInt32
    let modifiers: UInt32   // Carbon modifier flags

    static let all: [HotKeyPreset] = [
        .init(id: "optCmdB", label: "⌥⌘B", keyCode: 11, modifiers: 0x0800 | 0x0100),
        .init(id: "ctrlOptSpace", label: "⌃⌥Space", keyCode: 49, modifiers: 0x1000 | 0x0800),
        .init(id: "optSpace", label: "⌥Space", keyCode: 49, modifiers: 0x0800),
        .init(id: "ctrlCmdN", label: "⌃⌘N", keyCode: 45, modifiers: 0x1000 | 0x0100),
        .init(id: "hyperB", label: "⌃⌥⇧⌘B", keyCode: 11, modifiers: 0x1000 | 0x0800 | 0x0200 | 0x0100),
        .init(id: "none", label: "Off", keyCode: 0, modifiers: 0),
    ]
}

struct ModelOption: Identifiable, Hashable {
    let id: String
    let label: String
    let detail: String
    static let all: [ModelOption] = [
        .init(id: "sonnet", label: "Sonnet", detail: "Fast and capable — best default"),
        .init(id: "opus", label: "Opus", detail: "Deepest reasoning for big reorganizations"),
        .init(id: "haiku", label: "Haiku", detail: "Quickest and cheapest"),
    ]
}

/// App-wide preferences backed by UserDefaults.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    private let d = UserDefaults.standard

    @Published var model: String { didSet { d.set(model, forKey: "model") } }
    @Published var approval: ApprovalPolicy { didSet { d.set(approval.rawValue, forKey: "approval") } }
    @Published var webResearch: Bool { didSet { d.set(webResearch, forKey: "webResearch") } }
    @Published var onlyTags: String { didSet { d.set(onlyTags, forKey: "onlyTags") } }
    @Published var excludeTags: String { didSet { d.set(excludeTags, forKey: "excludeTags") } }
    @Published var hotKey: String { didSet { d.set(hotKey, forKey: "hotKey"); NotificationCenter.default.post(name: .hotKeyChanged, object: nil) } }
    @Published var showOrb: Bool { didSet { d.set(showOrb, forKey: "showOrb"); NotificationCenter.default.post(name: .orbVisibilityChanged, object: nil) } }
    @Published var panelPosition: PanelPosition { didSet { d.set(panelPosition.rawValue, forKey: "panelPosition") } }
    @Published var hideOnFocusLoss: Bool { didSet { d.set(hideOnFocusLoss, forKey: "hideOnFocusLoss") } }
    @Published var dailyTag: String { didSet { d.set(dailyTag, forKey: "dailyTag") } }
    @Published var defaultCaptureTags: String { didSet { d.set(defaultCaptureTags, forKey: "defaultCaptureTags") } }
    @Published var customInstructions: String { didSet { d.set(customInstructions, forKey: "customInstructions") } }
    @Published var claudePath: String { didSet { d.set(claudePath, forKey: "claudePath") } }
    @Published var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != oldValue else { return }
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch { NSLog("Launch at login failed: \(error)") }
        }
    }

    private init() {
        model = d.string(forKey: "model") ?? "sonnet"
        approval = ApprovalPolicy(rawValue: d.string(forKey: "approval") ?? "") ?? .ask
        webResearch = d.object(forKey: "webResearch") as? Bool ?? true
        onlyTags = d.string(forKey: "onlyTags") ?? ""
        excludeTags = d.string(forKey: "excludeTags") ?? ""
        hotKey = d.string(forKey: "hotKey") ?? "optCmdB"
        showOrb = d.object(forKey: "showOrb") as? Bool ?? true
        panelPosition = PanelPosition(rawValue: d.string(forKey: "panelPosition") ?? "") ?? .right
        hideOnFocusLoss = d.object(forKey: "hideOnFocusLoss") as? Bool ?? false
        dailyTag = d.string(forKey: "dailyTag") ?? "journal/daily"
        defaultCaptureTags = d.string(forKey: "defaultCaptureTags") ?? ""
        customInstructions = d.string(forKey: "customInstructions") ?? ""
        claudePath = d.string(forKey: "claudePath") ?? ""
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    var hotKeyPreset: HotKeyPreset { HotKeyPreset.all.first { $0.id == hotKey } ?? HotKeyPreset.all[0] }

    /// Settings that require restarting the agent process when changed.
    var agentSignature: String { [model, onlyTags, excludeTags, String(webResearch), customInstructions].joined(separator: "|") }
}

extension Notification.Name {
    static let hotKeyChanged = Notification.Name("BearAgent.hotKeyChanged")
    static let orbVisibilityChanged = Notification.Name("BearAgent.orbVisibilityChanged")
    static let notesChanged = Notification.Name("BearAgent.notesChanged")
}

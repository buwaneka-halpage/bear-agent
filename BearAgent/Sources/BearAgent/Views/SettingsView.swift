import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var agent: ClaudeAgent
    @EnvironmentObject var state: AppState
    @State private var claudeFound: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                group("Agent") {
                    row("Model") {
                        Picker("", selection: $settings.model) { ForEach(ModelOption.all) { Text($0.label).tag($0.id) } }
                            .labelsHidden().fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Approvals").font(.system(size: 12.5, weight: .medium))
                        ForEach(ApprovalPolicy.allCases) { p in
                            Button { settings.approval = p } label: {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: settings.approval == p ? "largecircle.fill.circle" : "circle")
                                        .foregroundStyle(settings.approval == p ? Theme.accent : .secondary)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(p.label).font(.system(size: 12.5, weight: .medium))
                                        Text(p.detail).font(.system(size: 11)).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }
                    Toggle("Allow web research (WebSearch, WebFetch)", isOn: $settings.webResearch)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Custom instructions").font(.system(size: 12.5, weight: .medium))
                        TextEditor(text: $settings.customInstructions)
                            .font(.system(size: 12)).frame(height: 70).scrollContentBackground(.hidden)
                            .padding(4).background(RoundedRectangle(cornerRadius: 8).fill(Theme.card))
                        Text("e.g. “Write in British English. Meeting notes go under #work/meetings.”").font(.system(size: 10.5)).foregroundStyle(.tertiary)
                    }
                }

                group("Privacy scope") {
                    row("Only tags") { TextField("all notes", text: $settings.onlyTags).textFieldStyle(.roundedBorder).frame(width: 180) }
                    row("Exclude tags") { TextField("e.g. private, journal", text: $settings.excludeTags).textFieldStyle(.roundedBorder).frame(width: 180) }
                    Text("Enforced by Bear's MCP server: the agent can't see or touch notes outside this scope. Locked notes are never readable.")
                        .font(.system(size: 10.5)).foregroundStyle(.secondary)
                }

                group("Panel & widget") {
                    row("Global hotkey") {
                        Picker("", selection: $settings.hotKey) { ForEach(HotKeyPreset.all) { Text($0.label).tag($0.id) } }.labelsHidden().fixedSize()
                    }
                    row("Panel position") {
                        Picker("", selection: $settings.panelPosition) { ForEach(PanelPosition.allCases) { Text($0.label).tag($0) } }
                            .pickerStyle(.segmented).labelsHidden().fixedSize()
                    }
                    Toggle("Show floating widget (orb)", isOn: $settings.showOrb)
                    Toggle("Hide panel when it loses focus", isOn: $settings.hideOnFocusLoss)
                    Toggle("Launch at login", isOn: $settings.launchAtLogin)
                }

                group("Capture") {
                    row("Daily note tag") { TextField("journal/daily", text: $settings.dailyTag).textFieldStyle(.roundedBorder).frame(width: 180) }
                    row("Default tags") { TextField("none", text: $settings.defaultCaptureTags).textFieldStyle(.roundedBorder).frame(width: 180) }
                }

                group("Connections") {
                    status("Bear CLI", ok: BearCLI.isInstalled, detail: BearCLI.isInstalled ? BearCLI.path : "Install Bear 2.8 or later")
                    status("Claude Code", ok: claudeFound != nil, detail: claudeFound ?? "Not found — set a path below")
                    row("claude path") { TextField("auto-detect", text: $settings.claudePath).textFieldStyle(.roundedBorder).frame(width: 200) }
                    HStack {
                        Button("Restart agent") { agent.stop(); try? agent.start(); state.flash("Agent restarted") }.buttonStyle(.glass)
                        Button("Open data folder") { NSWorkspace.shared.open(ClaudeAgent.supportDir) }.buttonStyle(.glass)
                    }
                }

                group("Shortcuts & automation") {
                    VStack(alignment: .leading, spacing: 4) {
                        shortcut("\(settings.hotKeyPreset.label)", "Toggle panel from anywhere")
                        shortcut("⌘1–4", "Switch tabs")
                        shortcut("⌘N", "New chat")
                        shortcut("⌘.", "Stop the agent")
                        shortcut("⌘↩", "Save capture / approve")
                        shortcut("Esc", "Hide panel")
                    }
                    Text("URL scheme for Shortcuts, Raycast, Alfred or a Stream Deck:").font(.system(size: 11)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(["bearagent://toggle", "bearagent://capture", "bearagent://capture?text=Buy%20milk", "bearagent://ask?q=Plan%20my%20day", "bearagent://notes", "bearagent://organize"], id: \.self) { u in
                            Text(u).font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                        }
                    }
                }
                Text("Bear Agent · uses Bear's official bearcli MCP server and your Claude Code login").font(.system(size: 10)).foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
            }
            .padding(14)
        }
        .task { claudeFound = ClaudeAgent.resolveClaude(settings.claudePath) }
    }

    private func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title)
            VStack(alignment: .leading, spacing: 10) { content() }.card(12)
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ control: () -> C) -> some View {
        HStack { Text(label).font(.system(size: 12.5)); Spacer(); control() }
    }

    private func status(_ name: String, ok: Bool, detail: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(ok ? .green : .red)
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(.system(size: 12.5, weight: .medium))
                Text(detail).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
        }
    }

    private func shortcut(_ keys: String, _ what: String) -> some View {
        HStack {
            Text(keys).font(.system(size: 11, weight: .semibold, design: .rounded))
                .padding(.horizontal, 6).padding(.vertical, 2).background(RoundedRectangle(cornerRadius: 5).fill(Theme.cardStrong))
            Text(what).font(.system(size: 11.5)).foregroundStyle(.secondary)
        }
    }
}

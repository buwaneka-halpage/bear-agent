import SwiftUI

struct RootView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var agent: ClaudeAgent
    @Namespace private var tabNS

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            ZStack {
                switch state.tab {
                case .agent: AgentView()
                case .capture: CaptureView()
                case .notes: NotesView()
                case .organize: OrganizeView()
                case .settings: SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
        }
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: 22))
        }
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.ultraThickMaterial).opacity(0.55)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.12)))
        .overlay(alignment: .bottom) {
            if let t = state.toast {
                Text(t)
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .glassEffect(.regular.tint(Theme.accent.opacity(0.25)), in: .capsule)
                    .padding(.bottom, 90)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: state.toast)
        .animation(.easeInOut(duration: 0.15), value: state.tab)
        .background(KeyboardShortcuts())
    }

    private var header: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(Theme.accent.gradient).frame(width: 24, height: 24)
                Image(systemName: "pawprint.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            }
            .overlay(alignment: .bottomTrailing) {
                Circle().fill(agent.busy ? Color.orange : (agent.running ? Color.green : Color.gray))
                    .frame(width: 7, height: 7).overlay(Circle().stroke(.background, lineWidth: 1.5)).offset(x: 1, y: 1)
            }
            .help(agent.busy ? "Working…" : (agent.running ? "Agent ready" : "Agent idle"))

            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 2) {
                    ForEach([PanelTab.agent, .capture, .notes, .organize]) { t in
                        Button {
                            state.tab = t
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: t.symbol).font(.system(size: 11, weight: .semibold))
                                if state.tab == t { Text(t.label).font(.system(size: 12, weight: .semibold)) }
                            }
                            .padding(.horizontal, state.tab == t ? 10 : 8).padding(.vertical, 6)
                            .foregroundStyle(state.tab == t ? Color.white : Color.primary.opacity(0.75))
                            .background {
                                if state.tab == t {
                                    Capsule().fill(Theme.accent.gradient).matchedGeometryEffect(id: "tab", in: tabNS)
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .help("\(t.label)  ⌘\(tabIndex(t))")
                    }
                }
                .padding(3)
                .glassEffect(.regular, in: .capsule)
            }
            .animation(.spring(duration: 0.28), value: state.tab)

            Spacer(minLength: 4)
            IconButton(symbol: "gearshape", help: "Settings  ⌘,") { state.tab = state.tab == .settings ? .agent : .settings }
            IconButton(symbol: "xmark", help: "Hide  Esc") { state.delegate?.panel.hide() }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
    }

    private func tabIndex(_ t: PanelTab) -> Int { (PanelTab.allCases.firstIndex(of: t) ?? 0) + 1 }
}

/// Invisible buttons that provide ⌘1–4, ⌘N, ⌘, shortcuts inside the panel.
private struct KeyboardShortcuts: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var agent: ClaudeAgent
    var body: some View {
        ZStack {
            ForEach(Array([PanelTab.agent, .capture, .notes, .organize].enumerated()), id: \.offset) { i, t in
                Button("") { state.tab = t }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
            }
            Button("") { state.tab = .settings }.keyboardShortcut(",", modifiers: .command)
            Button("") { state.tab = .agent; agent.newChat() }.keyboardShortcut("n", modifiers: .command)
            Button("") { agent.interrupt() }.keyboardShortcut(".", modifiers: .command)
        }
        .opacity(0).frame(width: 0, height: 0).allowsHitTesting(false)
    }
}

// MARK: - Orb widget

struct OrbView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var agent: ClaudeAgent
    let onToggle: () -> Void
    let onCapture: () -> Void
    @State private var hover = false
    @State private var spin = false

    private var pending: Bool { agent.items.contains { $0.approval?.state == .pending } }

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.accent.gradient)
                .frame(width: hover ? 50 : 46, height: hover ? 50 : 46)
                .glassEffect(.regular.tint(Theme.accent.opacity(0.6)).interactive(), in: .circle)
                .shadow(color: Theme.accent.opacity(0.45), radius: hover ? 12 : 7, y: 3)
            Image(systemName: agent.busy ? "sparkles" : "pawprint.fill")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(.white)
                .symbolEffect(.pulse, isActive: agent.busy)
            if agent.busy {
                Circle()
                    .trim(from: 0, to: 0.3)
                    .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .frame(width: 54, height: 54)
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: spin)
                    .onAppear { spin = true }
                    .onDisappear { spin = false }
            }
            if pending {
                Circle().fill(Color.orange).frame(width: 14, height: 14)
                    .overlay(Text("!").font(.system(size: 9, weight: .black)).foregroundStyle(.white))
                    .offset(x: 18, y: -18)
            }
        }
        .frame(width: 64, height: 64)
        .contentShape(Circle())
        .onHover { h in withAnimation(.spring(duration: 0.25)) { hover = h } }
        .onTapGesture { onToggle() }
        .help("Bear Agent — click to toggle, right-click for more")
        .contextMenu {
            Button("Toggle Panel", systemImage: "sidebar.right") { onToggle() }
            Button("Quick Capture", systemImage: "square.and.pencil") { onCapture() }
            Button("New Chat", systemImage: "plus.bubble") { agent.newChat(); state.delegate?.panel.show(tab: .agent) }
            Divider()
            Button("Hide Widget", systemImage: "eye.slash") { AppSettings.shared.showOrb = false }
        }
    }
}

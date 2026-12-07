import SwiftUI
import UniformTypeIdentifiers

struct SlashCommand: Identifiable {
    let id: String
    let symbol: String
    let hint: String
    let template: String   // {x} replaced by the text after the command

    static let all: [SlashCommand] = [
        .init(id: "daily", symbol: "calendar", hint: "Add to today's daily note",
              template: "Add this to today's daily note (create it if needed; tasks go under ## Tasks, everything else as a timestamped entry under ## Log): {x}"),
        .init(id: "meeting", symbol: "person.3", hint: "Turn raw notes into a meeting note",
              template: "Turn these raw notes into a well-structured meeting note (attendees, agenda, notes, decisions, action items as tasks). Tag it #meetings. Raw notes:\n{x}"),
        .init(id: "note", symbol: "square.and.pencil", hint: "Create a polished note from text",
              template: "Create a well-structured Bear note from the following. Pick a clear title and 1–3 fitting existing tags:\n{x}"),
        .init(id: "research", symbol: "globe", hint: "Research a topic and write a note",
              template: "Research this topic on the web and create a thorough, well-structured Bear note with key points, details and a Sources section of links: {x}"),
        .init(id: "ask", symbol: "questionmark.bubble", hint: "Answer from my notes only",
              template: "Answer using only what's in my Bear notes, citing note titles as [[wikilinks]]. If the notes don't say, tell me. Question: {x}"),
        .init(id: "find", symbol: "magnifyingglass", hint: "Find notes about something",
              template: "Find my notes about: {x}. List the best matches with a one-line summary each."),
        .init(id: "summarize", symbol: "text.redaction", hint: "Summarize notes on a topic",
              template: "Search my notes about \"{x}\", read the most relevant ones and give me a concise synthesized summary with the key points and open questions."),
        .init(id: "todos", symbol: "checklist", hint: "Review open tasks",
              template: "Review all my notes with open tasks (@todo). Group the open tasks by project/note, flag anything that looks overdue or stale, and suggest the top 3 to do next. {x}"),
        .init(id: "plan", symbol: "sun.max", hint: "Plan my day",
              template: "Plan my day: look at today's and yesterday's daily notes and my open todos, then write a short focused plan for today into today's daily note under ## Tasks (as tasks). {x}"),
        .init(id: "weekly", symbol: "calendar.badge.clock", hint: "Weekly review note",
              template: "Do a weekly review of notes modified in the last 7 days: themes, decisions, progress, open tasks. Save it as a new note 'Weekly review — <ISO week>' tagged journal/weekly, linking source notes. {x}"),
        .init(id: "organize", symbol: "tray.full", hint: "Tag untagged notes",
              template: "Look at my untagged notes (@untagged, up to 25). Propose tags for each (reuse existing tags), show me a compact table, then apply them. {x}"),
        .init(id: "tags", symbol: "number", hint: "Clean up my tags",
              template: "Review my tag list for duplicates, near-duplicates, inconsistent casing or nesting. Propose a cleanup plan as a table (old → new) and wait for my go-ahead before renaming anything. {x}"),
        .init(id: "link", symbol: "link", hint: "Connect related notes",
              template: "Find notes related to \"{x}\" and add a '## Related' section with [[wikilinks]] between the most related ones."),
        .init(id: "outline", symbol: "list.bullet.indent", hint: "Create an outline / plan note",
              template: "Create a structured outline note for: {x}"),
        .init(id: "rewrite", symbol: "wand.and.stars", hint: "Improve a note's writing",
              template: "Find the note \"{x}\", improve its clarity, structure and formatting without changing its meaning, and update it section by section. Keep title, tags and attachments."),
    ]

    func prompt(_ rest: String) -> String { template.replacingOccurrences(of: "{x}", with: rest) }
}

struct AgentView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var agent: ClaudeAgent
    @EnvironmentObject var settings: AppSettings
    @State private var draft = ""
    @State private var composerHeight: CGFloat = 34
    @State private var context: [AttachedContext] = []
    @State private var showHistory = false
    @State private var sentHistory: [String] = UserDefaults.standard.stringArray(forKey: "promptHistory") ?? []
    @State private var slashIndex = 0
    @State private var files: [StagedFile] = []
    @State private var dropping = false

    private var slashMatches: [SlashCommand] {
        guard draft.hasPrefix("/"), !draft.contains(" "), !draft.contains("\n") else { return [] }
        let q = draft.dropFirst().lowercased()
        return SlashCommand.all.filter { q.isEmpty || $0.id.hasPrefix(q) }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            messages
            composer
        }
        .onAppear(perform: takePending)
        .onChange(of: state.pendingPrompt) { takePending() }
        .onChange(of: state.pendingContext) { takePending() }
        .onChange(of: state.pendingFiles) { takePending() }
        .onDrop(of: [.fileURL, .image], isTargeted: $dropping) { providers in
            Task { files += await Media.stage(providers: providers); state.focusToken = UUID() }
            return true
        }
        .overlay { DropHighlight(active: dropping, label: "Drop to send to the agent") }
    }

    private func takePending() {
        if let p = state.pendingPrompt { draft = p; state.pendingPrompt = nil; state.focusToken = UUID() }
        if !state.pendingContext.isEmpty { context += state.pendingContext; state.pendingContext = []; state.focusToken = UUID() }
        if !state.pendingFiles.isEmpty { files += state.pendingFiles; state.pendingFiles = []; state.focusToken = UUID() }
    }

    // MARK: Toolbar

    private var toolbar: some View {
        HStack(spacing: 6) {
            Button { showHistory.toggle() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 11.5, weight: .semibold))
                    Text(currentTitle).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(Capsule().fill(Theme.card))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showHistory, arrowEdge: .bottom) { HistoryPopover(close: { showHistory = false }) }

            Spacer()
            Menu {
                ForEach(ModelOption.all) { m in
                    Button { settings.model = m.id } label: {
                        if settings.model == m.id { Label("\(m.label) — \(m.detail)", systemImage: "checkmark") } else { Text("\(m.label) — \(m.detail)") }
                    }
                }
            } label: {
                Label(ModelOption.all.first { $0.id == settings.model }?.label ?? settings.model, systemImage: "cpu")
                    .font(.system(size: 11, weight: .medium))
            }
            .menuStyle(.borderlessButton).fixedSize()
            .help("Model")

            Menu {
                ForEach(ApprovalPolicy.allCases) { p in
                    Button { settings.approval = p } label: {
                        if settings.approval == p { Label(p.label, systemImage: "checkmark") } else { Text(p.label) }
                    }
                }
            } label: {
                Image(systemName: policySymbol).font(.system(size: 11, weight: .medium))
            }
            .menuStyle(.borderlessButton).fixedSize()
            .help("Approvals: \(settings.approval.label)")

            IconButton(symbol: "square.and.pencil", help: "New chat  ⌘N") { agent.newChat(); context = [] }
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
    }

    private var policySymbol: String {
        switch settings.approval {
        case .readOnly: "lock"
        case .ask: "hand.raised"
        case .autoEdit: "checkmark.shield"
        case .fullAuto: "bolt"
        }
    }

    private var currentTitle: String {
        if let u = agent.items.first(where: { $0.kind == .user }) { return String((u.text.isEmpty ? (u.context.first ?? "Chat") : u.text).prefix(32)) }
        return "New chat"
    }

    // MARK: Messages

    private var messages: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if agent.items.isEmpty {
                        WelcomeView(run: run,
                                    upload: { files += Media.pickFiles(); state.focusToken = UUID() },
                                    screenshot: { Task { if let f = await state.screenshot() { files.append(f) } } })
                    }
                    ForEach(agent.items) { item in
                        ChatRow(item: item).id(item.id)
                    }
                    if agent.busy && showThinking {
                        HStack(spacing: 8) { TypingDots(); Text(agent.thinking ? "Thinking…" : "Working…").font(.system(size: 11.5)).foregroundStyle(.secondary) }
                            .padding(.leading, 4).id("typing")
                    }
                    if !agent.busy, agent.lastCost > 0, !agent.items.isEmpty {
                        Text(String(format: "%.1fs · $%.3f this turn · $%.3f chat", agent.lastDuration, agent.lastCost, agent.sessionCost))
                            .font(.system(size: 10)).foregroundStyle(.tertiary).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    Color.clear.frame(height: 4).id("bottom")
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
            }
            .scrollIndicators(.automatic)
            .onChange(of: agent.items.count) { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("bottom", anchor: .bottom) } }
            .onChange(of: agent.items.last?.text) { proxy.scrollTo("bottom", anchor: .bottom) }
            .onChange(of: agent.busy) { withAnimation { proxy.scrollTo("bottom", anchor: .bottom) } }
        }
    }

    private var showThinking: Bool {
        guard let last = agent.items.last else { return true }
        if last.kind == .assistant && !last.text.isEmpty { return false }
        if last.kind == .approval && last.approval?.state == .pending { return false }
        return true
    }

    // MARK: Composer

    private var composer: some View {
        VStack(spacing: 6) {
            if !slashMatches.isEmpty { slashMenu }
            FileTray(files: $files, compact: true).frame(maxWidth: .infinity, alignment: .leading)
            if !context.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(context) { c in
                            HStack(spacing: 4) {
                                Image(systemName: c.symbol).font(.system(size: 10))
                                Text(c.label).lineLimit(1).font(.system(size: 11, weight: .medium))
                                Button { context.removeAll { $0.id == c.id } } label: { Image(systemName: "xmark").font(.system(size: 8, weight: .bold)) }.buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Theme.accentSoft))
                            .foregroundStyle(Theme.accent)
                        }
                    }
                }
            }
            HStack(alignment: .bottom, spacing: 6) {
                Menu {
                    Button("Upload files…", systemImage: "paperclip") { files += Media.pickFiles(); state.focusToken = UUID() }
                    Button("Take screenshot", systemImage: "camera.viewfinder") {
                        Task { if let f = await state.screenshot() { files.append(f) } }
                    }
                    Button("Paste image / file", systemImage: "doc.on.clipboard") {
                        let pasted = Media.stage(from: .general)
                        if pasted.isEmpty { state.flash("No image or file on the clipboard") } else { files += pasted }
                    }
                    Divider()
                    Button("Bear selection / open note", systemImage: "selection.pin.in.out") { attachSelection() }
                    Button("Today's daily note", systemImage: "calendar") { attachDaily() }
                    Divider()
                    Menu("Insert command", systemImage: "command") {
                        ForEach(SlashCommand.all) { c in Button("/\(c.id) — \(c.hint)") { draft = "/\(c.id) "; state.focusToken = UUID() } }
                    }
                } label: {
                    Image(systemName: "plus").font(.system(size: 13, weight: .semibold)).frame(width: 26, height: 26)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .help("Attach context or insert a command")

                ComposerTextView(text: $draft, placeholder: files.isEmpty ? "Ask, capture, drop files, or / for commands…" : "What should I do with \(files.count == 1 ? "this file" : "these files")?",
                                 focusToken: state.focusToken, onSubmit: submit, onArrowUp: recallLast,
                                 onFiles: { files += $0 }, height: $composerHeight)
                    .frame(height: composerHeight)

                if agent.busy {
                    Button { agent.interrupt() } label: {
                        Image(systemName: "stop.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 28, height: 28).background(Circle().fill(Color.primary.opacity(0.7)))
                    }.buttonStyle(.plain).help("Stop  ⌘.")
                } else {
                    Button(action: submit) {
                        Image(systemName: "arrow.up").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(canSend ? AnyShapeStyle(Theme.accent.gradient) : AnyShapeStyle(Color.secondary.opacity(0.35))))
                    }.buttonStyle(.plain).disabled(!canSend).help("Send  ↩")
                }
            }
            .padding(6)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
            HStack {
                Text("↩ send · ⇧↩ newline · ⌘V images · / commands").font(.system(size: 9.5)).foregroundStyle(.tertiary)
                Spacer()
                if settings.webResearch { Label("Web", systemImage: "globe").font(.system(size: 9.5)).foregroundStyle(.tertiary) }
            }
            .padding(.horizontal, 6)
        }
        .padding(.horizontal, 12).padding(.bottom, 10).padding(.top, 4)
    }

    private var slashMenu: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(slashMatches.prefix(7).enumerated()), id: \.element.id) { i, c in
                Button { draft = "/\(c.id) "; state.focusToken = UUID() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: c.symbol).frame(width: 16).foregroundStyle(Theme.accent)
                        Text("/\(c.id)").font(.system(size: 12, weight: .semibold, design: .monospaced))
                        Text(c.hint).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(i == 0 ? Theme.accentSoft : .clear))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
        .padding(5)
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
    }

    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !context.isEmpty || !files.isEmpty }

    private func submit() {
        // complete a bare "/cmd" from the menu first
        if let first = slashMatches.first, !draft.contains(" ") { draft = "/\(first.id) "; return }
        guard canSend, !agent.busy else { return }
        var text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("/") {
            let parts = text.dropFirst().split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            if let name = parts.first, let cmd = SlashCommand.all.first(where: { $0.id == name.lowercased() }) {
                text = cmd.prompt(parts.count > 1 ? String(parts[1]) : "")
            }
        }
        sentHistory.removeAll { $0 == draft }
        sentHistory.insert(draft, at: 0)
        sentHistory = Array(sentHistory.prefix(50))
        UserDefaults.standard.set(sentHistory, forKey: "promptHistory")
        agent.send(text, context: context.map { ($0.label, $0.body) }, files: files)
        draft = ""; context = []; files = []
    }

    private func run(_ prompt: String) { agent.send(prompt, context: context.map { ($0.label, $0.body) }, files: files); context = []; files = [] }

    private func recallLast() -> Bool {
        guard let last = sentHistory.first else { return false }
        draft = last; return true
    }

    private func attachSelection() {
        Task {
            guard let sel = await BearCLI.selection(), let id = sel.id else { state.flash("Nothing open in Bear"); return }
            let selected = sel.selectionText ?? ""
            let body = selected.isEmpty ? ((try? await BearCLI.content(id)) ?? "") : selected
            let label = selected.isEmpty ? (sel.title ?? "Note") : "Selection in \(sel.title ?? "note")"
            context.append(AttachedContext(label: label, body: "Bear note id: \(id)\n\n" + body, symbol: selected.isEmpty ? "doc.text" : "selection.pin.in.out"))
            state.focusToken = UUID()
        }
    }

    private func attachDaily() {
        Task {
            guard let n = await BearCLI.findByTitle(BearCLI.todayTitle()), let c = try? await BearCLI.content(n.id) else { state.flash("No daily note yet today"); return }
            context.append(AttachedContext(label: n.title, body: "Bear note id: \(n.id)\n\n" + c, symbol: "calendar"))
        }
    }
}

// MARK: - Welcome / quick actions

private struct WelcomeView: View {
    let run: (String) -> Void
    let upload: () -> Void
    let screenshot: () -> Void
    @EnvironmentObject var state: AppState
    private let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting).font(.system(size: 20, weight: .bold))
                Text("I can write, find, summarize and organize your Bear notes. Ask anything, paste raw text, or start with an action.")
                    .font(.system(size: 12.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
            LazyVGrid(columns: cols, spacing: 8) {
                ActionCard(symbol: "sun.max.fill", title: "Plan my day", subtitle: "Daily note + top tasks from open todos", tint: .orange) {
                    run(SlashCommand.all.first { $0.id == "plan" }!.prompt(""))
                }
                ActionCard(symbol: "checklist", title: "Review todos", subtitle: "Everything still open, grouped", tint: .green) {
                    run(SlashCommand.all.first { $0.id == "todos" }!.prompt(""))
                }
                ActionCard(symbol: "calendar.badge.clock", title: "Weekly review", subtitle: "Themes, decisions & open loops", tint: .blue) {
                    run(SlashCommand.all.first { $0.id == "weekly" }!.prompt(""))
                }
                ActionCard(symbol: "tray.full.fill", title: "Organize inbox", subtitle: "Tag untagged notes", tint: .purple) {
                    run(SlashCommand.all.first { $0.id == "organize" }!.prompt(""))
                }
                ActionCard(symbol: "person.3.fill", title: "Meeting notes", subtitle: "Paste raw notes → structured", tint: .teal) {
                    state.pendingPrompt = "/meeting "
                }
                ActionCard(symbol: "globe", title: "Research a topic", subtitle: "Web research → a sourced note", tint: Theme.accent) {
                    state.pendingPrompt = "/research "
                }
                ActionCard(symbol: "photo.on.rectangle.angled", title: "Photo → note", subtitle: "Whiteboard, slide, receipt, PDF… transcribed & attached", tint: .pink, action: upload)
                ActionCard(symbol: "camera.viewfinder", title: "Screenshot → note", subtitle: "Grab part of the screen and capture it", tint: .indigo, action: screenshot)
            }
            VStack(alignment: .leading, spacing: 6) {
                SectionHeader(title: "Try asking")
                ForEach(["What did I write about last week?", "Summarize my notes tagged #work", "Create a reading list note for learning Rust"], id: \.self) { s in
                    Button { run(s) } label: {
                        HStack { Image(systemName: "arrow.turn.down.right").foregroundStyle(.tertiary); Text(s).foregroundStyle(.primary); Spacer() }
                            .font(.system(size: 12)).padding(.vertical, 3).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
        .padding(.bottom, 6)
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Good morning" : (h < 18 ? "Good afternoon" : "Good evening")
    }
}

// MARK: - Rows

private struct ChatRow: View {
    let item: ChatItem
    var body: some View {
        switch item.kind {
        case .user: UserBubble(item: item)
        case .assistant: AssistantBubble(item: item)
        case .tool: ToolRow(item: item)
        case .approval: ApprovalCard(item: item)
        case .error:
            Label { Text(item.text).font(.system(size: 12)).textSelection(.enabled) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                .frame(maxWidth: .infinity, alignment: .leading).card(10, fill: Color.orange.opacity(0.08))
        case .info:
            Text(item.text).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
        }
    }
}

private struct UserBubble: View {
    let item: ChatItem
    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            if let paths = item.files, !paths.isEmpty {
                HStack(spacing: 5) {
                    ForEach(paths, id: \.self) { p in
                        FileThumb(file: StagedFile(url: URL(fileURLWithPath: p), name: AttachmentMCPServer.originalName(URL(fileURLWithPath: p).lastPathComponent)), size: 72)
                    }
                }
            }
            if !item.context.isEmpty {
                HStack(spacing: 4) {
                    ForEach(item.context, id: \.self) { c in Chip(text: c, symbol: "paperclip") }
                }
            }
            if !item.text.isEmpty {
                Text(item.text)
                    .font(.system(size: 13))
                    .textSelection(.enabled)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.accent.opacity(0.16)))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.leading, 40)
    }
}

private struct AssistantBubble: View {
    let item: ChatItem
    @EnvironmentObject var state: AppState
    @State private var hover = false
    var body: some View {
        if !item.text.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                MarkdownView(text: item.text)
                HStack(spacing: 2) {
                    IconButton(symbol: "doc.on.doc", help: "Copy", size: 11) { copyToPasteboard(item.text); state.flash("Copied") }
                    IconButton(symbol: "square.and.arrow.down", help: "Save as a Bear note", size: 11) {
                        Task {
                            if let n = try? await BearCLI.create(title: nil, content: item.text, tags: []) { state.flash("Saved “\(n.title)”") }
                        }
                    }
                    IconButton(symbol: "calendar.badge.plus", help: "Append to today's daily note", size: 11) {
                        Task {
                            _ = try? await BearCLI.appendToDaily(item.text, tag: AppSettings.shared.dailyTag)
                            state.flash("Added to daily note")
                        }
                    }
                }
                .opacity(hover ? 1 : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onHover { hover = $0 }
        }
    }
}

private struct ToolRow: View {
    let item: ChatItem
    @State private var expanded = false
    var body: some View {
        if let t = item.tool {
            VStack(alignment: .leading, spacing: 6) {
                Button { withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() } } label: {
                    HStack(spacing: 7) {
                        Image(systemName: BearTools.symbol(t.name)).font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isWrite ? Theme.accent : .secondary).frame(width: 16)
                        Text(t.status == .running ? BearTools.progressLabel(t.name) : BearTools.label(t.name)).font(.system(size: 11.5, weight: .semibold))
                        Text(item.text).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
                        Spacer(minLength: 4)
                        statusIcon(t.status)
                        Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(expanded ? 90 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if !t.notes.isEmpty && isWrite {
                    HStack(spacing: 5) {
                        ForEach(t.notes.prefix(3)) { n in
                            Chip(text: n.title.isEmpty ? "Untitled" : n.title, symbol: "arrow.up.forward.app") { BearCLI.open(n.id) }
                        }
                    }
                }
                if expanded {
                    VStack(alignment: .leading, spacing: 6) {
                        if !t.input.isEmpty && t.input != "{\n\n}" { codeBox("Input", t.input) }
                        if !t.result.isEmpty { codeBox("Result", prettify(t.result)) }
                        if !t.notes.isEmpty && !isWrite {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 5) {
                                    ForEach(t.notes.prefix(12)) { n in Chip(text: n.title.isEmpty ? "Untitled" : n.title, symbol: "arrow.up.forward.app") { BearCLI.open(n.id) } }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
        }
    }

    private var isWrite: Bool { !BearTools.readOnly.contains(BearTools.short(item.tool?.name ?? "")) }

    @ViewBuilder private func statusIcon(_ s: ToolCall.Status) -> some View {
        switch s {
        case .running: Spinner(size: 10)
        case .done: Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.green)
        case .failed: Image(systemName: "exclamationmark.circle.fill").font(.system(size: 10)).foregroundStyle(.orange)
        case .denied: Image(systemName: "hand.raised.fill").font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }

    private func codeBox(_ title: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased()).font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary)
            ScrollView { Text(s.prefix(4000)).font(.system(size: 10.5, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                .frame(maxHeight: 160)
                .padding(7).background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.05)))
        }
    }

    private func prettify(_ s: String) -> String {
        guard let o = try? JSONSerialization.jsonObject(with: Data(s.utf8)),
              let d = try? JSONSerialization.data(withJSONObject: o, options: [.prettyPrinted, .sortedKeys]) else { return s }
        return String(data: d, encoding: .utf8) ?? s
    }
}

private struct ApprovalCard: View {
    let item: ChatItem
    @EnvironmentObject var agent: ClaudeAgent

    var body: some View {
        if let a = item.approval {
            let input = (try? JSONSerialization.jsonObject(with: Data(a.input.utf8))) as? [String: Any] ?? [:]
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: a.destructive ? "exclamationmark.triangle.fill" : BearTools.symbol(a.toolName))
                        .foregroundStyle(a.destructive ? .orange : Theme.accent)
                    Text(title(a)).font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    if a.state != .pending {
                        Label(a.state == .allowed ? "Allowed" : "Declined", systemImage: a.state == .allowed ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(a.state == .allowed ? .green : .secondary)
                    }
                }
                let summary = BearTools.summary(a.toolName, input: input)
                if !summary.isEmpty { Text(summary).font(.system(size: 11.5)).foregroundStyle(.secondary) }
                if a.state == .pending, let preview = preview(input) {
                    ScrollView {
                        MarkdownView(text: preview, compact: true).padding(8)
                    }
                    .frame(maxHeight: 200)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
                }
                if a.state == .pending {
                    HStack(spacing: 6) {
                        Button("Decline") { agent.respond(to: item.id, allow: false) }
                            .buttonStyle(.glass).controlSize(.small)
                        Spacer()
                        Button("Always allow") { agent.respond(to: item.id, allow: true, always: true) }
                            .buttonStyle(.glass).controlSize(.small)
                            .help("Allow \(BearTools.label(a.toolName).lowercased()) for the rest of this chat")
                        Button(a.destructive ? "Allow" : "Approve") { agent.respond(to: item.id, allow: true) }
                            .buttonStyle(.glassProminent).tint(a.destructive ? .orange : Theme.accent).controlSize(.small)
                            .keyboardShortcut(.return, modifiers: .command)
                    }
                }
            }
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill((a.destructive ? Color.orange : Theme.accent).opacity(a.state == .pending ? 0.10 : 0.04)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder((a.destructive ? Color.orange : Theme.accent).opacity(a.state == .pending ? 0.45 : 0.15)))
        }
    }

    private func title(_ a: Approval) -> String {
        let verb: String = switch BearTools.short(a.toolName) {
        case "create_note": "Create a note?"
        case "append_to_note": "Add to a note?"
        case "edit_note": "Edit a note?"
        case "overwrite_note": "Rewrite a note?"
        case "trash_note": "Move a note to trash?"
        case "archive_note": "Archive a note?"
        case "add_tags": "Add tags?"
        case "remove_tags": "Remove tags?"
        case "rename_tag": "Rename a tag everywhere?"
        case "delete_tag": "Delete a tag from all notes?"
        case "add_pins": "Pin a note?"
        case "remove_pins": "Unpin a note?"
        case "restore_note": "Restore a note?"
        case "add_attachment_from_url": "Attach a file?"
        case "delete_attachment": "Delete an attachment?"
        default: "Allow \(BearTools.label(a.toolName).lowercased())?"
        }
        return verb
    }

    private func preview(_ input: [String: Any]) -> String? {
        if let c = input["content"] as? String, !c.isEmpty {
            if let t = input["title"] as? String, !t.isEmpty, !c.hasPrefix("# ") { return "# \(t)\n\n\(c)" }
            return c
        }
        if let edits = input["edits"] as? [[String: Any]] {
            return edits.map { e in
                let find = e["find"] as? String ?? ""
                if let r = e["replace"] as? String { return "~~\(find.prefix(200))~~\n→ \(r.prefix(400))" }
                if let r = e["insertAfter"] as? String ?? e["insert_after"] as? String { return "after “\(find.prefix(80))”:\n\(r.prefix(400))" }
                if let r = e["insertBefore"] as? String ?? e["insert_before"] as? String { return "before “\(find.prefix(80))”:\n\(r.prefix(400))" }
                return "delete: ~~\(find.prefix(300))~~"
            }.joined(separator: "\n\n---\n\n")
        }
        return nil
    }
}

// MARK: - History

private struct HistoryPopover: View {
    @EnvironmentObject var agent: ClaudeAgent
    let close: () -> Void
    @State private var query = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Conversations").font(.headline)
                Spacer()
                Button { agent.newChat(); close() } label: { Label("New", systemImage: "plus") }.buttonStyle(.glass).controlSize(.small)
            }
            TextField("Search", text: $query).textFieldStyle(.roundedBorder)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    let list = agent.history.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }
                    if list.isEmpty { Text("No conversations yet").foregroundStyle(.secondary).font(.callout).padding(.vertical, 10) }
                    ForEach(list) { c in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(c.title).font(.system(size: 12.5, weight: c.id == agent.sessionId ? .semibold : .regular)).lineLimit(1)
                                Text(c.updated.relative).font(.system(size: 10.5)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            IconButton(symbol: "trash", help: "Delete", size: 10.5) { agent.deleteConversation(c) }
                        }
                        .padding(.horizontal, 6).padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(c.id == agent.sessionId ? Theme.accentSoft : .clear))
                        .contentShape(Rectangle())
                        .onTapGesture { agent.resume(c); close() }
                    }
                }
            }
            .frame(height: 280)
        }
        .padding(12)
        .frame(width: 320)
    }
}

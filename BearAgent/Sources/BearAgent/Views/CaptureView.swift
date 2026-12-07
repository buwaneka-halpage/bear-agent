import SwiftUI
import UniformTypeIdentifiers

struct NoteTemplate: Identifiable {
    let id: String
    let symbol: String
    let title: String
    let body: String
    let tags: String

    static func all() -> [NoteTemplate] {
        let d = DateFormatter(); d.dateFormat = "yyyy-MM-dd"
        let today = d.string(from: Date())
        return [
            .init(id: "blank", symbol: "doc", title: "", body: "", tags: ""),
            .init(id: "meeting", symbol: "person.3", title: "Meeting — \(today)",
                  body: "## Attendees\n- \n\n## Agenda\n- \n\n## Notes\n\n## Decisions\n- \n\n## Action items\n- [ ] ", tags: "meetings"),
            .init(id: "idea", symbol: "lightbulb", title: "Idea: ",
                  body: "> [!TIP] The one-liner\n> \n\n## Why it matters\n\n## How it could work\n\n## Next steps\n- [ ] ", tags: "ideas"),
            .init(id: "journal", symbol: "book", title: "Journal — \(today)",
                  body: "## Grateful for\n- \n\n## What happened\n\n## What I learned\n\n## Tomorrow\n- [ ] ", tags: "journal"),
            .init(id: "todo", symbol: "checklist", title: "Todo — ",
                  body: "- [ ] \n- [ ] \n- [ ] ", tags: "todo"),
            .init(id: "book", symbol: "books.vertical", title: "Book: ",
                  body: "**Author:** \n**Status:** reading\n\n## Key ideas\n- \n\n## Quotes\n> \n\n## My takeaways\n", tags: "reading"),
            .init(id: "research", symbol: "magnifyingglass", title: "Research: ",
                  body: "## Question\n\n## Findings\n- \n\n## Sources\n- \n\n## Open questions\n- ", tags: "research"),
            .init(id: "project", symbol: "folder", title: "Project: ",
                  body: "## Goal\n\n## Milestones\n- [ ] \n\n## Resources\n- \n\n## Log\n", tags: "projects"),
        ]
    }
}

struct CaptureView: View {
    enum Target: String, CaseIterable { case newNote = "New note", daily = "Daily note", existing = "Existing note" }

    @EnvironmentObject var state: AppState
    @EnvironmentObject var settings: AppSettings
    @AppStorage("draft.title") private var title = ""
    @AppStorage("draft.body") private var bodyText = ""
    @AppStorage("draft.tags") private var tagsText = ""
    @State private var target: Target = .newNote
    @State private var allTags: [String] = []
    @State private var appendTarget: BearNote?
    @State private var noteQuery = ""
    @State private var noteResults: [BearNote] = []
    @State private var saving = false
    @State private var lastSaved: BearNote?
    @State private var files: [StagedFile] = []
    @State private var dropping = false
    @State private var editorFocus = UUID()
    @FocusState private var focus: Field?
    enum Field { case title, body, tags }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Picker("", selection: $target) {
                    ForEach(Target.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()

                switch target {
                case .newNote: newNoteFields
                case .daily: dailyHeader
                case .existing: existingPicker
                }

                editor

                attachmentBar

                if target == .newNote { tagField }

                actions

                if let n = lastSaved {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        Text("Saved “\(n.displayTitle)”").font(.system(size: 12)).lineLimit(1)
                        Spacer()
                        Button("Open in Bear") { BearCLI.open(n.id) }.buttonStyle(.glass).controlSize(.small)
                    }
                    .card(8, fill: Color.green.opacity(0.07))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .padding(14)
        }
        .task { allTags = (try? await BearCLI.tags()) ?? []; if tagsText.isEmpty { tagsText = settings.defaultCaptureTags } }
        .onAppear { if target == .newNote && title.isEmpty { focus = .title } else { editorFocus = UUID() } }
        .animation(.easeInOut(duration: 0.2), value: lastSaved)
        .onDrop(of: [.fileURL, .image], isTargeted: $dropping) { providers in
            Task { files += await Media.stage(providers: providers) }
            return true
        }
        .overlay { DropHighlight(active: dropping, label: "Drop to attach to this note") }
    }

    // MARK: Sections

    private var newNoteFields: some View {
        HStack(spacing: 6) {
            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 20, weight: .bold))
                .focused($focus, equals: .title)
                .onSubmit { editorFocus = UUID() }
            Menu {
                ForEach(NoteTemplate.all()) { t in
                    Button { apply(t) } label: { Label(t.id == "blank" ? "Blank" : t.id.capitalized, systemImage: t.symbol) }
                }
            } label: {
                Label("Template", systemImage: "rectangle.stack").font(.system(size: 11.5, weight: .medium))
            }
            .menuStyle(.borderlessButton).fixedSize()
        }
    }

    private var dailyHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar").foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 1) {
                Text(BearCLI.todayTitle()).font(.system(size: 14, weight: .semibold))
                Text("Text goes to ## Log with a timestamp; lines starting “- [ ]” go to ## Tasks.").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            IconButton(symbol: "arrow.up.forward.app", help: "Open today's note in Bear") {
                Task {
                    if let n = await BearCLI.findByTitle(BearCLI.todayTitle()) { BearCLI.open(n.id) } else { state.flash("No daily note yet — capture something first") }
                }
            }
        }
        .card(10)
    }

    private var existingPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let n = appendTarget {
                HStack {
                    Image(systemName: "doc.text").foregroundStyle(Theme.accent)
                    Text(n.displayTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Button("Change") { appendTarget = nil }.buttonStyle(.glass).controlSize(.small)
                }.card(9)
            } else {
                TextField("Search for a note to append to…", text: $noteQuery)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: noteQuery) { searchNotes() }
                ForEach(noteResults.prefix(6)) { n in
                    Button { appendTarget = n; editorFocus = UUID() } label: {
                        HStack { Text(n.displayTitle).lineLimit(1); Spacer(); Text(n.modifiedDate?.relative ?? "").foregroundStyle(.tertiary) }
                            .font(.system(size: 12)).padding(.vertical, 4).padding(.horizontal, 6).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
        .task { searchNotes() }
    }

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            if bodyText.isEmpty {
                Text(target == .daily ? "What's on your mind? Paste or drop images too." : "Write in Markdown… #tags, - [ ] tasks, [[links]]. Paste or drop images & files.")
                    .font(.system(size: 13.5)).foregroundStyle(.tertiary).padding(.top, 8).padding(.leading, 11)
                    .allowsHitTesting(false)
            }
            MarkdownEditor(text: $bodyText, placeholder: "", focusToken: editorFocus, onFiles: { files += $0 })
        }
        .frame(minHeight: target == .daily ? 160 : 260)
        .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.hairline))
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 2) {
                formatButton("checklist", "- [ ] ")
                formatButton("list.bullet", "- ")
                formatButton("textformat.size", "## ")
                formatButton("highlighter", "====")
                Text("\(bodyText.split { $0.isWhitespace }.count) words").font(.system(size: 10)).foregroundStyle(.tertiary).padding(.leading, 4)
            }
            .padding(6)
        }
    }

    private func formatButton(_ sym: String, _ insert: String) -> some View {
        IconButton(symbol: sym, help: "Insert \(insert.trimmingCharacters(in: .whitespaces))", size: 11) {
            if !bodyText.isEmpty && !bodyText.hasSuffix("\n") && insert != "====" { bodyText += "\n" }
            bodyText += insert
            editorFocus = UUID()
        }
    }

    private var attachmentBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button { files += Media.pickFiles() } label: { Label("Add files", systemImage: "paperclip") }
                    .buttonStyle(.glass).controlSize(.small)
                Button { Task { if let f = await state.screenshot() { files.append(f) } } } label: { Label("Screenshot", systemImage: "camera.viewfinder") }
                    .buttonStyle(.glass).controlSize(.small)
                Button {
                    let pasted = Media.stage(from: .general)
                    if pasted.isEmpty { state.flash("No image or file on the clipboard") } else { files += pasted }
                } label: { Label("Paste", systemImage: "doc.on.clipboard") }
                    .buttonStyle(.glass).controlSize(.small)
                    .keyboardShortcut("v", modifiers: [.command, .shift])
                    .help("Paste an image or file  ⇧⌘V")
                Spacer()
                if !files.isEmpty {
                    Text("\(files.count) attachment\(files.count == 1 ? "" : "s")").font(.system(size: 10.5)).foregroundStyle(.secondary)
                }
            }
            FileTray(files: $files)
        }
    }

    private var tagField: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "number").foregroundStyle(.secondary)
                TextField("tags, comma separated", text: $tagsText).textFieldStyle(.plain).font(.system(size: 12.5)).focused($focus, equals: .tags)
            }
            .card(8)
            let current = Set(parsedTags)
            let typed = tagsText.split(separator: ",").last.map { $0.trimmingCharacters(in: .whitespaces).lowercased() } ?? ""
            let suggestions = allTags.filter { !current.contains($0) && (typed.isEmpty || $0.lowercased().hasPrefix(typed)) }.prefix(10)
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(Array(suggestions), id: \.self) { t in
                            Chip(text: "#" + t) { addTag(t, replacingPartial: !typed.isEmpty && !current.contains(typed)) }
                        }
                    }
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button(role: .destructive) { clear() } label: { Image(systemName: "trash") }
                .buttonStyle(.glass).help("Clear draft").disabled(bodyText.isEmpty && title.isEmpty)
            Spacer()
            Button { aiPolish() } label: { Label("AI polish & save", systemImage: "sparkles") }
                .buttonStyle(.glass)
                .disabled(isEmpty)
                .help("Let the agent structure and title this, pick tags, then save it")
            Button { save() } label: {
                HStack(spacing: 5) {
                    if saving { Spinner() }
                    Text(target == .newNote ? "Save to Bear" : (target == .daily ? "Add to daily" : "Append"))
                }
            }
            .buttonStyle(.glassProminent).tint(Theme.accent)
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(isEmpty || saving || (target == .existing && appendTarget == nil))
            .help("⌘↩")
        }
    }

    // MARK: Logic

    private var isEmpty: Bool { bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && title.trimmingCharacters(in: .whitespaces).isEmpty && files.isEmpty }
    private var parsedTags: [String] { tagsText.split(separator: ",").map { BearCLI.stripHash($0.trimmingCharacters(in: .whitespaces)) }.filter { !$0.isEmpty } }

    private func addTag(_ t: String, replacingPartial: Bool) {
        var parts = tagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if replacingPartial, !parts.isEmpty { parts.removeLast() }
        parts.append(t)
        tagsText = parts.joined(separator: ", ") + ", "
    }

    private func apply(_ t: NoteTemplate) {
        title = t.title
        bodyText = t.body
        if !t.tags.isEmpty { tagsText = t.tags }
        if t.title.hasSuffix(": ") || t.title.hasSuffix("— ") { focus = .title } else { editorFocus = UUID() }
    }

    private func searchNotes() {
        let q = noteQuery
        Task {
            let r = q.isEmpty ? (try? await BearCLI.list(limit: 8)) : (try? await BearCLI.search(q, limit: 8))
            if q == noteQuery { noteResults = r ?? [] }
        }
    }

    private func save() {
        saving = true
        Task {
            defer { saving = false }
            do {
                let text = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
                let note: BearNote
                switch target {
                case .newNote:
                    var t = title.trimmingCharacters(in: .whitespaces)
                    if t.isEmpty && text.isEmpty { t = files.first.map { ($0.name as NSString).deletingPathExtension } ?? "Attachment" }
                    note = try await BearCLI.create(title: t, content: bodyText, tags: parsedTags)
                case .daily:
                    note = try await BearCLI.appendToDaily(text.isEmpty ? "Attached \(files.map(\.name).joined(separator: ", "))" : text, tag: settings.dailyTag)
                case .existing:
                    guard let n = appendTarget else { return }
                    if !text.isEmpty { try await BearCLI.append(id: n.id, content: bodyText) }
                    note = n
                }
                var failed: [String] = []
                for f in files {
                    do { try await BearCLI.addAttachment(id: note.id, file: f.url, filename: f.name) } catch { failed.append(f.name) }
                }
                lastSaved = note
                if failed.isEmpty {
                    state.flash(target == .newNote ? "Saved to Bear" : (target == .daily ? "Added to daily note" : "Appended to “\(note.displayTitle)”"))
                } else {
                    state.flash("Saved, but couldn't attach \(failed.joined(separator: ", "))")
                }
                title = ""; bodyText = ""; tagsText = settings.defaultCaptureTags; files = []
            } catch {
                state.flash("Couldn't save: \(error.localizedDescription)")
            }
        }
    }

    private func aiPolish() {
        var prompt: String
        switch target {
        case .newNote:
            prompt = "Polish this draft into a well-structured Bear note (fix typos, add headings/bullets/tasks where they help, keep my voice and all facts), choose a clear title"
            prompt += title.isEmpty ? "" : " (my working title: \"\(title)\")"
            prompt += parsedTags.isEmpty ? " and 1–3 fitting existing tags" : " and tag it \(parsedTags.map { "#\($0)" }.joined(separator: " "))"
            prompt += ", then create it."
        case .daily:
            prompt = "Clean up this text and add it to today's daily note (tasks under ## Tasks, the rest as a timestamped entry under ## Log)."
        case .existing:
            prompt = "Clean up this text and append it to the note \"\(appendTarget?.title ?? "")\" (id \(appendTarget?.id ?? "?")) in the most fitting section."
        }
        if !files.isEmpty { prompt += " Use the uploaded files as source material and attach all of them to the note." }
        let ctx = bodyText.isEmpty ? [] : [AttachedContext(label: title.isEmpty ? "Draft" : title, body: bodyText, symbol: "square.and.pencil")]
        state.ask(prompt, context: ctx, files: files)
        title = ""; bodyText = ""; tagsText = settings.defaultCaptureTags; files = []
    }

    private func clear() { title = ""; bodyText = ""; tagsText = settings.defaultCaptureTags; lastSaved = nil; files = [] }
}

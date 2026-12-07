import SwiftUI
import UniformTypeIdentifiers

enum NoteFilter: String, CaseIterable, Identifiable {
    case all, today, week, todos, pinned, untagged, archive, trash
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: "All"
        case .today: "Today"
        case .week: "7 days"
        case .todos: "Todos"
        case .pinned: "Pinned"
        case .untagged: "Untagged"
        case .archive: "Archive"
        case .trash: "Trash"
        }
    }
    var symbol: String {
        switch self {
        case .all: "tray"
        case .today: "sun.max"
        case .week: "calendar"
        case .todos: "checklist"
        case .pinned: "pin"
        case .untagged: "tag.slash"
        case .archive: "archivebox"
        case .trash: "trash"
        }
    }
    var query: String {
        switch self {
        case .today: "@today"
        case .week: "@last7days"
        case .todos: "@todo"
        case .pinned: "@pinned"
        case .untagged: "@untagged"
        default: ""
        }
    }
    var location: String {
        switch self {
        case .archive: "archive"
        case .trash: "trash"
        default: "notes"
        }
    }
}

@MainActor
final class NotesModel: ObservableObject {
    @Published var notes: [BearNote] = []
    @Published var query = ""
    @Published var filter: NoteFilter = .all
    @Published var tag: String?
    @Published var loading = false
    @Published var error: String?
    @Published var tags: [String] = []
    private var task: Task<Void, Never>?

    func reload(debounce: Bool = false) {
        task?.cancel()
        let q = [filter.query, tag.map { "#\($0.contains(" ") ? $0 + "#" : $0)" } ?? "", query].filter { !$0.isEmpty }.joined(separator: " ")
        let loc = filter.location
        task = Task {
            if debounce { try? await Task.sleep(for: .milliseconds(220)) }
            if Task.isCancelled { return }
            loading = true
            defer { loading = false }
            do {
                let r = q.isEmpty ? try await BearCLI.list(location: loc, limit: 300) : try await BearCLI.search(q, location: loc, limit: 300)
                if !Task.isCancelled { notes = r; error = nil }
            } catch { if !Task.isCancelled { self.error = error.localizedDescription; notes = [] } }
        }
        Task { tags = (try? await BearCLI.tags()) ?? tags }
    }
}

struct NotesView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var model = NotesModel()
    @State private var selected: BearNote?

    var body: some View {
        ZStack {
            if let n = selected {
                NoteDetail(note: n, close: { withAnimation(.spring(duration: 0.25)) { selected = nil } })
                    .transition(.move(edge: .trailing))
            } else {
                list.transition(.move(edge: .leading))
            }
        }
        .onAppear { if model.notes.isEmpty { model.reload() } }
        .onReceive(NotificationCenter.default.publisher(for: .notesChanged)) { _ in model.reload() }
        .onReceive(NotificationCenter.default.publisher(for: .browseTag)) { n in
            model.tag = n.object as? String; model.filter = .all; selected = nil; model.reload()
        }
    }

    private var list: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search — try @todo #work \"exact phrase\"", text: $model.query)
                    .textFieldStyle(.plain).font(.system(size: 13))
                    .onChange(of: model.query) { model.reload(debounce: true) }
                if model.loading { Spinner() }
                if !model.query.isEmpty { IconButton(symbol: "xmark.circle.fill", size: 11) { model.query = "" } }
                Menu {
                    Button("Ask the agent about these results", systemImage: "sparkles") { askAboutResults() }
                    Button("Summarize these notes into a new note", systemImage: "doc.badge.plus") { summarizeResults() }
                } label: { Image(systemName: "sparkles").foregroundStyle(Theme.accent) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .disabled(model.notes.isEmpty)
                .help("AI actions on results")
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .glassEffect(.regular, in: .rect(cornerRadius: 12))
            .padding(.horizontal, 12)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(NoteFilter.allCases) { f in
                        Chip(text: f.label, symbol: f.symbol, selected: model.filter == f) { model.filter = f; model.reload() }
                    }
                    Menu {
                        Button("Any tag") { model.tag = nil; model.reload() }
                        Divider()
                        ForEach(model.tags, id: \.self) { t in Button("#\(t)") { model.tag = t; model.reload() } }
                    } label: {
                        Chip(text: model.tag.map { "#\($0)" } ?? "Tag", symbol: "number", selected: model.tag != nil)
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }
                .padding(.horizontal, 12)
            }

            HStack {
                Text("\(model.notes.count) note\(model.notes.count == 1 ? "" : "s")").font(.system(size: 10.5)).foregroundStyle(.secondary)
                Spacer()
            }.padding(.horizontal, 16)

            if let e = model.error {
                EmptyState(symbol: "exclamationmark.triangle", title: "Search failed", message: e)
            } else if model.notes.isEmpty && !model.loading {
                EmptyState(symbol: "doc.text.magnifyingglass", title: "No notes", message: "Nothing matches. Try another search or filter.")
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(model.notes) { n in
                            NoteRow(note: n)
                                .onTapGesture { withAnimation(.spring(duration: 0.25)) { selected = n } }
                                .contextMenu { NoteMenu(note: n) }
                        }
                    }
                    .padding(.horizontal, 10).padding(.bottom, 10)
                }
            }
        }
        .padding(.top, 8)
    }

    private func askAboutResults() {
        let titles = model.notes.prefix(30).map { "- \($0.displayTitle) (id \($0.id))" }.joined(separator: "\n")
        state.ask("", context: [AttachedContext(label: "\(min(30, model.notes.count)) search results", body: "Notes from my search:\n" + titles, symbol: "list.bullet")], autoSend: false)
    }

    private func summarizeResults() {
        let titles = model.notes.prefix(20).map { "- \($0.displayTitle) (id \($0.id))" }.joined(separator: "\n")
        state.ask("Read these notes and create a new synthesis note that summarizes them, linking each source with [[wikilinks]].",
                  context: [AttachedContext(label: "\(min(20, model.notes.count)) notes", body: titles, symbol: "list.bullet")])
    }
}

extension Notification.Name { static let browseTag = Notification.Name("BearAgent.browseTag") }

private struct NoteRow: View {
    let note: BearNote
    @State private var hover = false
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: note.isLocked ? "lock.fill" : (note.todos ?? 0) > 0 ? "checklist" : "doc.text")
                .font(.system(size: 12)).foregroundStyle(note.isLocked ? .secondary : Theme.accent.opacity(0.85))
                .frame(width: 16).padding(.top, 2)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(note.displayTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    if note.isPinned { Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(.orange) }
                    Spacer(minLength: 4)
                    Text(note.modifiedDate?.relative ?? "").font(.system(size: 10.5)).foregroundStyle(.tertiary)
                }
                HStack(spacing: 4) {
                    ForEach(note.cleanTags.prefix(3), id: \.self) { TagPill(tag: $0) }
                    if let t = note.todos, let d = note.done, t + d > 0 {
                        Label("\(d)/\(t + d)", systemImage: "checkmark.circle").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                    if let a = note.attachments, !a.isEmpty {
                        Label("\(a.count)", systemImage: "paperclip").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(hover ? Theme.cardStrong : Theme.card))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
    }
}

/// Shared actions for a note (used in context menus and the detail toolbar).
struct NoteMenu: View {
    let note: BearNote
    @EnvironmentObject var state: AppState
    var body: some View {
        Button("Open in Bear", systemImage: "arrow.up.forward.app") { BearCLI.open(note.id) }
        Button("Ask about this note", systemImage: "bubble.left.and.text.bubble.right") { attach(autoSend: false, prompt: "") }
        if note.location == "notes" && !note.isLocked {
            Button("Attach file…", systemImage: "paperclip") {
                let picked = Media.pickFiles()
                Task {
                    for f in picked { try? await BearCLI.addAttachment(id: note.id, file: f.url, filename: f.name) }
                    if !picked.isEmpty { state.flash("Attached \(picked.count) file\(picked.count == 1 ? "" : "s")") }
                }
            }
        }
        Menu("AI actions", systemImage: "sparkles") {
            ForEach(NoteAIAction.all, id: \.title) { a in
                Button(a.title, systemImage: a.symbol) { attach(autoSend: true, prompt: a.prompt(note)) }
            }
        }
        Divider()
        if note.location == "notes" {
            Button(note.isPinned ? "Unpin" : "Pin", systemImage: note.isPinned ? "pin.slash" : "pin") {
                Task { try? await (note.isPinned ? BearCLI.unpin(note.id) : BearCLI.pin(note.id)) }
            }
            Button("Archive", systemImage: "archivebox") { Task { try? await BearCLI.archive(note.id); state.flash("Archived") } }
            Button("Move to Trash", systemImage: "trash", role: .destructive) { Task { try? await BearCLI.trash(note.id); state.flash("Moved to trash") } }
        } else {
            Button("Restore", systemImage: "arrow.uturn.backward") { Task { try? await BearCLI.restore(note.id); state.flash("Restored") } }
        }
        Button("Copy note ID", systemImage: "number") { copyToPasteboard(note.id) }
    }

    private func attach(autoSend: Bool, prompt: String) {
        Task {
            let body = note.isLocked ? "(locked note)" : ((try? await BearCLI.content(note.id)) ?? "")
            state.ask(prompt, context: [AttachedContext(label: note.displayTitle, body: "Bear note id: \(note.id)\n\n" + body, symbol: "doc.text")], autoSend: autoSend)
        }
    }
}

struct NoteAIAction {
    let title: String
    let symbol: String
    let template: String
    func prompt(_ n: BearNote) -> String { template.replacingOccurrences(of: "{title}", with: n.displayTitle) }

    static let all: [NoteAIAction] = [
        .init(title: "Summarize", symbol: "text.redaction", template: "Summarize the attached note “{title}” in 5 bullets max. Don't modify it."),
        .init(title: "Add TL;DR to the top", symbol: "text.insert", template: "Add a short TL;DR callout (> [!NOTE]) right below the title of “{title}”."),
        .init(title: "Extract action items", symbol: "checklist", template: "Extract the action items from “{title}” and append them as a ## Action items task list to the note (skip ones already there)."),
        .init(title: "Suggest & add tags", symbol: "number", template: "Suggest 1–3 fitting tags for “{title}” (prefer my existing tags) and add them."),
        .init(title: "Improve writing", symbol: "wand.and.stars", template: "Improve the clarity, structure and formatting of “{title}” without changing its meaning. Edit section by section, keep title, tags and attachments."),
        .init(title: "Continue writing", symbol: "text.append", template: "Continue writing “{title}” in the same voice: add the next logical section(s) at the end."),
        .init(title: "Find related notes", symbol: "link", template: "Find notes related to “{title}” and list them with a reason each. Ask before adding links."),
        .init(title: "Turn into flashcards", symbol: "rectangle.on.rectangle", template: "Create a new note 'Flashcards — {title}' with Q/A flashcards covering the key ideas of the attached note, tagged study."),
        .init(title: "Translate to English", symbol: "character.bubble", template: "Translate “{title}” to English as a new note titled '{title} (EN)'."),
    ]
}

private struct NoteDetail: View {
    let note: BearNote
    let close: () -> Void
    @EnvironmentObject var state: AppState
    @State private var content = ""
    @State private var loading = true
    @State private var attachments: [String] = []
    @State private var dropping = false
    @State private var reloadToken = UUID()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                IconButton(symbol: "chevron.left", help: "Back") { close() }
                Text(note.displayTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer()
                IconButton(symbol: "arrow.up.forward.app", help: "Open in Bear") { BearCLI.open(note.id) }
                if !note.isLocked && note.location == "notes" {
                    IconButton(symbol: "paperclip", help: "Attach files (or drop them here)") { attachFiles(Media.pickFiles()) }
                }
                IconButton(symbol: "bubble.left.and.text.bubble.right", help: "Ask about this note") {
                    state.ask("", context: [AttachedContext(label: note.displayTitle, body: "Bear note id: \(note.id)\n\n" + content, symbol: "doc.text")], autoSend: false)
                }
                Menu { NoteMenu(note: note) } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            Divider().opacity(0.5)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        ForEach(note.cleanTags, id: \.self) { TagPill(tag: $0) }
                        Spacer()
                        if let d = note.modifiedDate { Text("Edited \(d.relative)").font(.system(size: 10.5)).foregroundStyle(.tertiary) }
                    }
                    if loading { ProgressView().frame(maxWidth: .infinity).padding(30) }
                    else if note.isLocked { EmptyState(symbol: "lock", title: "Locked note", message: "Encrypted notes can't be read outside Bear.") }
                    else {
                        MarkdownView(text: content).environment(\.attachmentNoteId, note.id)
                        let unembedded = attachments.filter { a in !content.contains(a) && !content.contains(a.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? a) }
                        if !attachments.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                SectionHeader(title: "Attachments · \(attachments.count)")
                                ForEach(attachments, id: \.self) { a in AttachmentRow(noteId: note.id, filename: a, embedded: !unembedded.contains(a)) }
                            }
                            .padding(.top, 6)
                        }
                    }
                }
                .padding(14)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(NoteAIAction.all.prefix(6), id: \.title) { a in
                        Chip(text: a.title, symbol: a.symbol) {
                            state.ask(a.prompt(note), context: [AttachedContext(label: note.displayTitle, body: "Bear note id: \(note.id)\n\n" + content, symbol: "doc.text")])
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
            .glassEffect(.regular, in: .rect(cornerRadius: 14))
            .padding(.horizontal, 10).padding(.bottom, 10)
        }
        .task(id: "\(note.id)\(reloadToken)") {
            if content.isEmpty { loading = true }
            content = note.isLocked ? "" : ((try? await BearCLI.content(note.id)) ?? "Couldn't load this note.")
            attachments = note.isLocked ? [] : await BearCLI.attachments(note.id)
            loading = false
        }
        .onDrop(of: [.fileURL, .image], isTargeted: $dropping) { providers in
            guard !note.isLocked, note.location == "notes" else { return false }
            Task { attachFiles(await Media.stage(providers: providers)) }
            return true
        }
        .overlay { DropHighlight(active: dropping, label: "Drop to attach to “\(note.displayTitle)”") }
    }

    private func attachFiles(_ files: [StagedFile]) {
        guard !files.isEmpty else { return }
        Task {
            var ok = 0
            for f in files { if (try? await BearCLI.addAttachment(id: note.id, file: f.url, filename: f.name)) != nil { ok += 1 } }
            state.flash(ok == files.count ? "Attached \(ok) file\(ok == 1 ? "" : "s")" : "Attached \(ok) of \(files.count)")
            reloadToken = UUID()
        }
    }
}

private struct AttachmentRow: View {
    let noteId: String
    let filename: String
    let embedded: Bool
    @State private var url: URL?
    @State private var hover = false
    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let url, let img = ThumbnailCache.shared.image(for: url, maxSide: 40) {
                    Image(nsImage: img).resizable().aspectRatio(contentMode: .fill).frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                } else {
                    Image(systemName: "doc").frame(width: 32, height: 32).background(RoundedRectangle(cornerRadius: 6).fill(Theme.cardStrong))
                }
            }
            Text(filename).font(.system(size: 12)).lineLimit(1)
            Spacer()
            if hover, let url {
                IconButton(symbol: "folder", help: "Show in Finder", size: 11) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                IconButton(symbol: "arrow.up.forward.square", help: "Open", size: 11) { NSWorkspace.shared.open(url) }
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 8).fill(hover ? Theme.cardStrong : Theme.card))
        .onHover { hover = $0 }
        .onTapGesture(count: 2) { if let url { NSWorkspace.shared.open(url) } }
        .task { url = await ThumbnailCache.shared.attachmentFile(noteId: noteId, filename: filename) }
    }
}

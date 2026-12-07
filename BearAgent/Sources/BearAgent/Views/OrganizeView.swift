import SwiftUI

struct TagStat: Identifiable, Hashable {
    var id: String { tag }
    let tag: String
    var count: Int
    var depth: Int { tag.filter { $0 == "/" }.count }
    var leaf: String { tag.split(separator: "/").last.map(String.init) ?? tag }
}

@MainActor
final class OrganizeModel: ObservableObject {
    @Published var tags: [TagStat] = []
    @Published var total = 0
    @Published var todos = 0
    @Published var untagged: [BearNote] = []
    @Published var today = 0
    @Published var loading = false

    func reload() {
        loading = true
        Task {
            async let all = BearCLI.totalCount()
            async let td = BearCLI.count(query: "@todo")
            async let tdy = BearCLI.count(query: "@today")
            async let un = (try? BearCLI.search("@untagged", limit: 50)) ?? []
            let names = (try? await BearCLI.tags()) ?? []
            var stats: [TagStat] = []
            await withTaskGroup(of: TagStat.self) { g in
                for n in names { g.addTask { TagStat(tag: n, count: await BearCLI.countTag(n)) } }
                for await s in g { stats.append(s) }
            }
            tags = stats.sorted { $0.tag.localizedCaseInsensitiveCompare($1.tag) == .orderedAscending }
            total = await all; todos = await td; today = await tdy; untagged = await un
            loading = false
        }
    }
}

struct OrganizeView: View {
    @EnvironmentObject var state: AppState
    @StateObject private var model = OrganizeModel()
    @State private var renaming: TagStat?
    @State private var newName = ""
    @State private var deleting: TagStat?
    @State private var tagFilter = ""
    private let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                stats
                workflows
                tagsSection
                inbox
            }
            .padding(14)
        }
        .onAppear { model.reload() }
        .onReceive(NotificationCenter.default.publisher(for: .notesChanged)) { _ in model.reload() }
        .sheet(item: $renaming) { t in renameSheet(t) }
        .alert("Delete #\(deleting?.tag ?? "")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Delete tag", role: .destructive) {
                if let t = deleting { Task { do { try await BearCLI.deleteTag(t.tag); state.flash("Deleted #\(t.tag)") } catch { state.flash(error.localizedDescription) } } }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("The tag (and its nested tags) is removed from \(deleting?.count ?? 0) note(s). The notes themselves stay.")
        }
    }

    private var stats: some View {
        HStack(spacing: 8) {
            stat("\(model.total)", "Notes", "doc.text", .blue) { state.tab = .notes }
            stat("\(model.tags.count)", "Tags", "number", Theme.accent) {}
            stat("\(model.todos)", "With todos", "checklist", .green) { state.ask(SlashCommand.all.first { $0.id == "todos" }!.prompt("")) }
            stat("\(model.untagged.count)", "Untagged", "tag.slash", .purple) {}
        }
        .overlay(alignment: .topTrailing) { if model.loading { Spinner().offset(x: 4, y: -8) } }
    }

    private func stat(_ value: String, _ label: String, _ sym: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: sym).font(.system(size: 11, weight: .semibold)).foregroundStyle(tint)
                Text(value).font(.system(size: 19, weight: .bold).monospacedDigit())
                Text(label).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(9)
        }.buttonStyle(.plain)
    }

    private var workflows: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "AI workflows")
            LazyVGrid(columns: cols, spacing: 8) {
                ActionCard(symbol: "tray.full.fill", title: "Tag the inbox", subtitle: "Suggest and apply tags for untagged notes", tint: .purple) {
                    state.ask(SlashCommand.all.first { $0.id == "organize" }!.prompt(""))
                }
                ActionCard(symbol: "number", title: "Clean up tags", subtitle: "Find duplicates & messy nesting", tint: Theme.accent) {
                    state.ask(SlashCommand.all.first { $0.id == "tags" }!.prompt(""))
                }
                ActionCard(symbol: "doc.on.doc.fill", title: "Find duplicates", subtitle: "Notes that overlap or repeat", tint: .orange) {
                    state.ask("Find notes in my library that look like duplicates or heavily overlap (similar titles or content). List pairs with a recommendation (merge / keep both). Don't change anything yet.")
                }
                ActionCard(symbol: "list.bullet.rectangle.fill", title: "Build an index", subtitle: "A map-of-content note by tag", tint: .blue) {
                    state.ask("Create (or update, if it exists) a note titled 'Index' that is a map of content: for each top-level tag a section listing its notes as [[wikilinks]] with a few words each. Pin it.")
                }
                ActionCard(symbol: "archivebox.fill", title: "Stale notes", subtitle: "Suggest what to archive", tint: .gray) {
                    state.ask("Find notes not modified in the last 90 days that look finished or obsolete (completed tasks, old meeting notes, empty drafts). Suggest which to archive in a table; archive only after I confirm.")
                }
                ActionCard(symbol: "point.3.connected.trianglepath.dotted", title: "Link my notes", subtitle: "Add [[links]] between related notes", tint: .teal) {
                    state.ask("Look at my 20 most recently modified notes and find strongly related pairs. Propose [[wikilinks]] to add (as a '## Related' section) and add them once I agree.")
                }
            }
        }
    }

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Tags", trailing: AnyView(
                TextField("Filter", text: $tagFilter).textFieldStyle(.roundedBorder).controlSize(.small).frame(width: 120)
            ))
            let list = model.tags.filter { tagFilter.isEmpty || $0.tag.localizedCaseInsensitiveContains(tagFilter) }
            if list.isEmpty && !model.loading {
                Text("No tags yet.").font(.callout).foregroundStyle(.secondary)
            }
            VStack(spacing: 1) {
                ForEach(list) { t in TagRow(stat: t, rename: { renaming = t; newName = t.tag }, delete: { deleting = t }) }
            }
            .card(4)
        }
    }

    private var inbox: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "Inbox · untagged")
            if model.untagged.isEmpty {
                Label("Every note has a tag. Nice.", systemImage: "checkmark.seal").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(model.untagged.prefix(15)) { n in
                HStack {
                    Text(n.displayTitle).font(.system(size: 12.5)).lineLimit(1)
                    Spacer()
                    Menu {
                        ForEach(model.tags.prefix(30)) { t in
                            Button("#\(t.tag)") { Task { try? await BearCLI.addTags(n.id, [t.tag]); state.flash("Tagged #\(t.tag)") } }
                        }
                        Divider()
                        Button("Let AI suggest", systemImage: "sparkles") {
                            state.ask("Suggest 1–3 tags for the note “\(n.displayTitle)” (id \(n.id)), preferring my existing tags, and add them.")
                        }
                    } label: { Label("Tag", systemImage: "number").font(.system(size: 11)) }
                    .menuStyle(.borderlessButton).fixedSize()
                    IconButton(symbol: "arrow.up.forward.app", help: "Open", size: 11) { BearCLI.open(n.id) }
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.card))
            }
        }
    }

    private func renameSheet(_ t: TagStat) -> some View {
        let exists = model.tags.contains { $0.tag.caseInsensitiveCompare(newName) == .orderedSame && $0.tag != t.tag }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Rename #\(t.tag)").font(.headline)
            TextField("New name", text: $newName).textFieldStyle(.roundedBorder)
            if exists { Label("#\(newName) exists — notes will be merged into it. This can't be undone.", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange) }
            Text("Applies to \(t.count) note(s) and nested tags.").font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { renaming = nil }
                Button(exists ? "Merge" : "Rename") {
                    let target = BearCLI.stripHash(newName.trimmingCharacters(in: .whitespaces))
                    Task {
                        do { try await BearCLI.renameTag(t.tag, target, merge: exists); state.flash("Renamed to #\(target)") }
                        catch { state.flash(error.localizedDescription) }
                    }
                    renaming = nil
                }
                .buttonStyle(.borderedProminent).tint(exists ? .orange : Theme.accent)
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty || newName == t.tag)
            }
        }
        .padding(18).frame(width: 340)
    }
}

private struct TagRow: View {
    let stat: TagStat
    let rename: () -> Void
    let delete: () -> Void
    @EnvironmentObject var state: AppState
    @State private var hover = false
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: stat.depth > 0 ? "arrow.turn.down.right" : "number")
                .font(.system(size: 10, weight: .semibold)).foregroundStyle(stat.depth > 0 ? Color.secondary.opacity(0.6) : Theme.accent)
            Text(stat.depth > 0 ? stat.leaf : stat.tag).font(.system(size: 12.5, weight: stat.depth == 0 ? .medium : .regular))
            Spacer()
            if hover {
                IconButton(symbol: "sparkles", help: "Summarize this tag", size: 10.5) {
                    state.ask("Give me an overview of everything tagged #\(stat.tag): main themes, key facts, open tasks.")
                }
                IconButton(symbol: "pencil", help: "Rename or merge", size: 10.5, action: rename)
                IconButton(symbol: "trash", help: "Delete tag", tint: .red, size: 10.5, action: delete)
            }
            Text("\(stat.count)").font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                .padding(.horizontal, 6).padding(.vertical, 1).background(Capsule().fill(Theme.card))
        }
        .padding(.leading, CGFloat(stat.depth) * 16 + 6).padding(.trailing, 6).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7).fill(hover ? Theme.cardStrong : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture {
            state.tab = .notes
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { NotificationCenter.default.post(name: .browseTag, object: stat.tag) }
        }
        .contextMenu {
            Button("Browse notes", systemImage: "doc.text.magnifyingglass") {
                state.tab = .notes
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { NotificationCenter.default.post(name: .browseTag, object: stat.tag) }
            }
            Button("Rename / merge…", systemImage: "pencil", action: rename)
            Button("Delete tag…", systemImage: "trash", role: .destructive, action: delete)
        }
    }
}

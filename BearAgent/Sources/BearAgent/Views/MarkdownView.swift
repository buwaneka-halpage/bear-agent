import SwiftUI

/// Lightweight renderer for Bear-flavoured Markdown.
struct MarkdownView: View {
    let text: String
    var compact = false
    var onToggleTask: ((Int) -> Void)? = nil

    var body: some View {
        let blocks = MarkdownParser.parse(text)
        VStack(alignment: .leading, spacing: compact ? 5 : 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, b in
                BlockView(block: b, compact: compact)
            }
        }
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum MDBlock {
    case heading(Int, String)
    case paragraph(String)
    case bullet(indent: Int, String)
    case numbered(indent: Int, String, String)
    case task(indent: Int, done: Bool, String)
    case quote(String)
    case callout(kind: String, String)
    case code(lang: String, String)
    case table([[String]])
    case rule
    case image(String)
    case file(String)
}

enum MarkdownParser {
    static func parse(_ text: String) -> [MDBlock] {
        var out: [MDBlock] = []
        let lines = text.components(separatedBy: "\n")
        var i = 0
        var para: [String] = []
        func flush() { if !para.isEmpty { out.append(.paragraph(para.joined(separator: "\n"))); para = [] } }
        // skip YAML front matter
        if lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") { i = end + 1 }
        while i < lines.count {
            let raw = lines[i].replacing(/<!--.*?-->/, with: "")
            let line = raw.trimmingCharacters(in: .whitespaces)
            let indent = (raw.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }) / 2
            if line.hasPrefix("```") {
                flush()
                let lang = String(line.dropFirst(3))
                var code: [String] = []
                i += 1
                while i < lines.count, !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") { code.append(lines[i]); i += 1 }
                out.append(.code(lang: lang, code.joined(separator: "\n")))
                i += 1; continue
            }
            if line.isEmpty { flush(); i += 1; continue }
            if let m = line.firstMatch(of: /^(#{1,6})\s+(.*)$/) { flush(); out.append(.heading(m.1.count, String(m.2))); i += 1; continue }
            if line == "---" || line == "***" || line == "___" { flush(); out.append(.rule); i += 1; continue }
            if let m = line.firstMatch(of: /^!\[[^\]]*\]\(([^)]+)\)/) { flush(); out.append(.image(String(m.1))); i += 1; continue }
            if let m = line.wholeMatch(of: /\[[^\]]*\]\(([^):]+)\)/) { flush(); out.append(.file(String(m.1))); i += 1; continue }
            if let m = line.firstMatch(of: /^[-*+]\s+\[( |x|X)\]\s*(.*)$/) {
                flush(); out.append(.task(indent: indent, done: m.1 != " ", String(m.2))); i += 1; continue
            }
            if let m = line.firstMatch(of: /^[-*+]\s+(.*)$/) { flush(); out.append(.bullet(indent: indent, String(m.1))); i += 1; continue }
            if let m = line.firstMatch(of: /^(\d+)[.)]\s+(.*)$/) { flush(); out.append(.numbered(indent: indent, String(m.1), String(m.2))); i += 1; continue }
            if line.hasPrefix(">") {
                flush()
                var q: [String] = []
                while i < lines.count, lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
                    q.append(String(lines[i].trimmingCharacters(in: .whitespaces).dropFirst()).trimmingCharacters(in: .whitespaces))
                    i += 1
                }
                if let first = q.first, let m = first.firstMatch(of: /^\[!(\w+)\]\s*(.*)$/) {
                    let rest = ([String(m.2)].filter { !$0.isEmpty } + q.dropFirst()).joined(separator: "\n")
                    out.append(.callout(kind: m.1.uppercased(), rest))
                } else { out.append(.quote(q.joined(separator: "\n"))) }
                continue
            }
            if line.hasPrefix("|") && line.hasSuffix("|") {
                flush()
                var rows: [[String]] = []
                while i < lines.count {
                    let l = lines[i].trimmingCharacters(in: .whitespaces)
                    guard l.hasPrefix("|") && l.hasSuffix("|") else { break }
                    let cells = l.dropFirst().dropLast().split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
                    if !cells.allSatisfy({ $0.allSatisfy { "-:".contains($0) } && !$0.isEmpty }) { rows.append(cells) }
                    i += 1
                }
                out.append(.table(rows)); continue
            }
            para.append(line); i += 1
        }
        flush()
        return out
    }

    /// Inline markdown with Bear extras: ==highlight==, #tags, [[wikilinks]].
    static func inline(_ s: String) -> AttributedString {
        var src = s
        // [[Title|alias]] / [[Title]] → link to Bear
        src = src.replacing(/\[\[([^\]|]+)(?:\|([^\]]+))?\]\]/) { m in
            let title = String(m.1)
            let label = m.2.map(String.init) ?? title
            let enc = title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? title
            return "[\(label)](bear://x-callback-url/open-note?title=\(enc))"
        }
        var attr = (try? AttributedString(markdown: src, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(src)
        // ==highlight== (with optional colour emoji)
        while let r = attr.range(of: "==") {
            let after = attr[r.upperBound...]
            guard let end = after.range(of: "==") else { break }
            var inner = AttributedString(attr[r.upperBound..<end.lowerBound])
            for e in ["🔴", "🔵", "🟢", "🟡", "🟣"] { if let er = inner.range(of: e) { inner.removeSubrange(er) } }
            inner.backgroundColor = Color.yellow.opacity(0.35)
            attr.replaceSubrange(r.lowerBound..<end.upperBound, with: inner)
        }
        // #tags
        let plain = String(attr.characters)
        for m in plain.matches(of: /(^|\s)(#[\p{L}\p{N}_\/-]+#?)/) {
            let r = m.2.startIndex..<m.2.endIndex
            let lower = plain.distance(from: plain.startIndex, to: r.lowerBound)
            let len = plain.distance(from: r.lowerBound, to: r.upperBound)
            let a = attr.characters.index(attr.startIndex, offsetBy: lower)
            let b = attr.characters.index(a, offsetBy: len)
            attr[a..<b].foregroundColor = Theme.accent
        }
        return attr
    }
}

private struct BlockView: View {
    let block: MDBlock
    let compact: Bool
    var body: some View {
        switch block {
        case .heading(let level, let t):
            Text(MarkdownParser.inline(t))
                .font(.system(size: [0, compact ? 16 : 19, compact ? 14.5 : 16, 13.5, 13, 12.5, 12][min(level, 6)], weight: level <= 2 ? .bold : .semibold))
                .padding(.top, level <= 2 ? 4 : 2)
        case .paragraph(let t):
            Text(MarkdownParser.inline(t)).font(.system(size: 13)).lineSpacing(2.5).fixedSize(horizontal: false, vertical: true)
        case .bullet(let ind, let t):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(ind == 0 ? "•" : "◦").foregroundStyle(Theme.accent).font(.system(size: 13, weight: .bold))
                Text(MarkdownParser.inline(t)).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            }.padding(.leading, CGFloat(ind) * 14)
        case .numbered(let ind, let n, let t):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(n).").foregroundStyle(.secondary).font(.system(size: 12.5, weight: .medium).monospacedDigit())
                Text(MarkdownParser.inline(t)).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
            }.padding(.leading, CGFloat(ind) * 14)
        case .task(let ind, let done, let t):
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(done ? Theme.accent : .secondary).font(.system(size: 12.5))
                Text(MarkdownParser.inline(t)).font(.system(size: 13)).strikethrough(done).foregroundStyle(done ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
            }.padding(.leading, CGFloat(ind) * 14)
        case .quote(let t):
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 1.5).fill(Theme.accent.opacity(0.6)).frame(width: 3)
                Text(MarkdownParser.inline(t)).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        case .callout(let kind, let t):
            let (sym, color): (String, Color) = switch kind {
            case "TIP": ("lightbulb.fill", .green)
            case "IMPORTANT": ("exclamationmark.bubble.fill", .purple)
            case "WARNING": ("exclamationmark.triangle.fill", .orange)
            case "CAUTION": ("xmark.octagon.fill", .red)
            default: ("info.circle.fill", .blue)
            }
            VStack(alignment: .leading, spacing: 4) {
                Label(kind.capitalized, systemImage: sym).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(color)
                if !t.isEmpty { Text(MarkdownParser.inline(t)).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(color.opacity(0.09)))
            .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 1.5).fill(color).frame(width: 3).padding(.vertical, 6) }
        case .code(_, let code):
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code).font(.system(size: 11.5, design: .monospaced)).padding(10)
            }
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.06)))
        case .table(let rows):
            ScrollView(.horizontal, showsIndicators: false) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { ri, row in
                        GridRow {
                            ForEach(Array(row.enumerated()), id: \.offset) { _, c in
                                Text(MarkdownParser.inline(c)).font(.system(size: 12, weight: ri == 0 ? .semibold : .regular))
                            }
                        }
                        if ri == 0 { Divider() }
                    }
                }.padding(10)
            }
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.card))
        case .rule:
            Divider().padding(.vertical, 4)
        case .image(let name):
            AttachmentImage(filename: name.removingPercentEncoding ?? name)
        case .file(let name):
            AttachmentFileChip(filename: name.removingPercentEncoding ?? name)
        }
    }
}

// MARK: - Attachments inside rendered notes

private struct AttachmentNoteIdKey: EnvironmentKey { static let defaultValue: String? = nil }
extension EnvironmentValues {
    /// The Bear note whose attachments `![](file)` embeds refer to.
    var attachmentNoteId: String? {
        get { self[AttachmentNoteIdKey.self] }
        set { self[AttachmentNoteIdKey.self] = newValue }
    }
}

struct AttachmentImage: View {
    let filename: String
    @Environment(\.attachmentNoteId) private var noteId
    @State private var image: NSImage?
    @State private var url: URL?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: 360, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onTapGesture(count: 2) { if let url { NSWorkspace.shared.open(url) } }
                    .help("\(filename) — double-click to open")
                    .contextMenu {
                        Button("Open", systemImage: "arrow.up.forward.square") { if let url { NSWorkspace.shared.open(url) } }
                        Button("Show in Finder", systemImage: "folder") { if let url { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
                        Button("Copy image", systemImage: "doc.on.doc") {
                            NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([image])
                        }
                    }
            } else {
                Label(filename, systemImage: failed ? "photo.badge.exclamationmark" : "photo")
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: noteId == nil || failed ? 0 : 80, alignment: .leading)
            }
        }
        .task(id: "\(noteId ?? "")/\(filename)") {
            guard let noteId else { return }
            guard let u = await ThumbnailCache.shared.attachmentFile(noteId: noteId, filename: filename) else { failed = true; return }
            url = u
            if let img = ThumbnailCache.shared.image(for: u, maxSide: 900) { image = img } else { failed = true }
        }
    }
}

struct AttachmentFileChip: View {
    let filename: String
    @Environment(\.attachmentNoteId) private var noteId
    @State private var opening = false
    var body: some View {
        Button {
            guard let noteId else { return }
            opening = true
            Task {
                if let u = await ThumbnailCache.shared.attachmentFile(noteId: noteId, filename: filename) { NSWorkspace.shared.open(u) }
                opening = false
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: filename.lowercased().hasSuffix(".pdf") ? "doc.richtext" : "doc").foregroundStyle(Theme.accent)
                Text(filename).font(.system(size: 12, weight: .medium)).lineLimit(1)
                if opening { Spinner(size: 10) } else { Image(systemName: "arrow.up.forward.square").font(.system(size: 10)).foregroundStyle(.tertiary) }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.hairline))
        }
        .buttonStyle(.plain)
        .disabled(noteId == nil)
        .help(noteId == nil ? filename : "Open \(filename)")
    }
}

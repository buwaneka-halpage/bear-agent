import SwiftUI
import AppKit

enum Theme {
    static let accent = Color(red: 0.87, green: 0.30, blue: 0.25)       // Bear red
    static let accentSoft = Color(red: 0.87, green: 0.30, blue: 0.25).opacity(0.14)
    static let card = Color.primary.opacity(0.05)
    static let cardStrong = Color.primary.opacity(0.08)
    static let hairline = Color.primary.opacity(0.08)
    static let radius: CGFloat = 12
}

extension View {
    func card(_ padding: CGFloat = 12, fill: Color = Theme.card) -> some View {
        self.padding(padding)
            .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.hairline))
    }
}

struct Chip: View {
    let text: String
    var symbol: String? = nil
    var selected = false
    var tint: Color = Theme.accent
    var action: (() -> Void)? = nil
    var body: some View {
        let label = HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)) }
            Text(text).lineLimit(1)
        }
        .font(.system(size: 11.5, weight: .medium))
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Capsule().fill(selected ? tint.opacity(0.9) : Theme.card))
        .overlay(Capsule().strokeBorder(selected ? .clear : Theme.hairline))
        .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.85))
        if let action { Button(action: action) { label }.buttonStyle(.plain) } else { label }
    }
}

struct TagPill: View {
    let tag: String
    var body: some View {
        Text("#" + tag)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(Theme.accentSoft))
    }
}

struct IconButton: View {
    let symbol: String
    var help: String = ""
    var tint: Color = .primary
    var size: CGFloat = 13
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(tint.opacity(hover ? 1 : 0.75))
                .frame(width: 26, height: 26)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(hover ? Theme.cardStrong : .clear))
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: AnyView? = nil
    var body: some View {
        HStack {
            Text(title.uppercased()).font(.system(size: 10.5, weight: .semibold)).tracking(0.6).foregroundStyle(.secondary)
            Spacer()
            trailing
        }
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 28, weight: .light)).foregroundStyle(.tertiary)
            Text(title).font(.headline)
            Text(message).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(30)
    }
}

struct ActionCard: View {
    let symbol: String
    let title: String
    let subtitle: String
    var tint: Color = Theme.accent
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint.opacity(0.13)))
                Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.primary)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .card(10, fill: hover ? Theme.cardStrong : Theme.card)
            .scaleEffect(hover ? 1.015 : 1)
            .animation(.spring(duration: 0.2), value: hover)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct Spinner: View {
    var size: CGFloat = 12
    var body: some View { ProgressView().controlSize(.mini).frame(width: size, height: size) }
}

struct TypingDots: View {
    @State private var phase = 0.0
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { i in
                Circle().fill(Theme.accent).frame(width: 5, height: 5)
                    .opacity(0.3 + 0.7 * max(0, sin(phase + Double(i) * 0.9)))
            }
        }
        .onAppear { withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { phase = .pi * 2 } }
    }
}

extension Date {
    var relative: String {
        let f = RelativeDateTimeFormatter(); f.unitsStyle = .abbreviated
        return f.localizedString(for: self, relativeTo: Date())
    }
}

func copyToPasteboard(_ s: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(s, forType: .string)
}

/// Multi-line text input that sends on Return and inserts a newline on Shift-Return.
struct ComposerTextView: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var focusToken: UUID
    var onSubmit: () -> Void
    var onArrowUp: (() -> Bool)? = nil
    var onFiles: (([StagedFile]) -> Void)? = nil
    @Binding var height: CGFloat

    func makeNSView(context: Context) -> NSScrollView {
        let tv = SubmitTextView()
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.font = .systemFont(ofSize: 13.5)
        tv.drawsBackground = false
        tv.textContainerInset = NSSize(width: 2, height: 6)
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.allowsUndo = true
        tv.placeholder = placeholder
        tv.onSubmit = onSubmit
        tv.onArrowUp = onArrowUp
        tv.onFiles = onFiles
        tv.textContainer?.widthTracksTextView = true
        tv.isVerticallyResizable = true
        tv.autoresizingMask = [.width]
        let sv = NSScrollView()
        sv.documentView = tv
        sv.hasVerticalScroller = true
        sv.drawsBackground = false
        sv.autohidesScrollers = true
        return sv
    }

    func updateNSView(_ sv: NSScrollView, context: Context) {
        guard let tv = sv.documentView as? SubmitTextView else { return }
        if tv.string != text { tv.string = text; context.coordinator.recalc(tv) }
        tv.onSubmit = onSubmit
        tv.onArrowUp = onArrowUp
        tv.onFiles = onFiles
        tv.placeholder = placeholder
        if context.coordinator.lastFocus != focusToken {
            context.coordinator.lastFocus = focusToken
            DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ComposerTextView
        var lastFocus: UUID?
        init(_ p: ComposerTextView) { parent = p }
        func textDidChange(_ n: Notification) {
            guard let tv = n.object as? NSTextView else { return }
            parent.text = tv.string
            recalc(tv)
        }
        func recalc(_ tv: NSTextView) {
            guard let lm = tv.layoutManager, let tc = tv.textContainer else { return }
            lm.ensureLayout(for: tc)
            let h = min(max(lm.usedRect(for: tc).height + 14, 34), 180)
            if abs(h - parent.height) > 0.5 { DispatchQueue.main.async { self.parent.height = h } }
        }
    }
}

final class SubmitTextView: NSTextView {
    var onSubmit: (() -> Void)?
    var onArrowUp: (() -> Bool)?
    var onFiles: (([StagedFile]) -> Void)?
    var submitsOnReturn = true

    // Paste: files or images become uploads instead of text.
    override func paste(_ sender: Any?) {
        let pb = NSPasteboard.general
        if let onFiles, Media.pasteboardHasFiles(pb) {
            let files = Media.stage(from: pb)
            if !files.isEmpty { onFiles(files); return }
        }
        super.paste(sender)
    }

    // Drop: Finder files / dragged images become uploads.
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let pb = sender.draggingPasteboard
        if let onFiles, Media.pasteboardHasFiles(pb) {
            let files = Media.stage(from: pb)
            if !files.isEmpty { onFiles(files); return true }
        }
        return super.performDragOperation(sender)
    }
    var placeholder = "" { didSet { needsDisplay = true } }
    override func keyDown(with event: NSEvent) {
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        if submitsOnReturn && isReturn && !event.modifierFlags.contains(.shift) && !hasMarkedText() { onSubmit?(); return }
        if event.keyCode == 126, string.isEmpty, onArrowUp?() == true { return }
        super.keyDown(with: event)
    }
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if string.isEmpty {
            let attrs: [NSAttributedString.Key: Any] = [.font: font ?? .systemFont(ofSize: 13.5), .foregroundColor: NSColor.placeholderTextColor]
            (placeholder as NSString).draw(at: NSPoint(x: textContainerInset.width + 5, y: textContainerInset.height), withAttributes: attrs)
        }
    }
    override func didChangeText() { super.didChangeText(); needsDisplay = true }
}

/// Multi-line Markdown editor (for Capture) that accepts pasted/dropped files.
struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    var focusToken: UUID
    var onFiles: ([StagedFile]) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let tv = SubmitTextView()
        tv.submitsOnReturn = false
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.font = .systemFont(ofSize: 13.5)
        tv.drawsBackground = false
        tv.textContainerInset = NSSize(width: 6, height: 8)
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.allowsUndo = true
        tv.placeholder = placeholder
        tv.onFiles = onFiles
        tv.textContainer?.widthTracksTextView = true
        tv.isVerticallyResizable = true
        tv.autoresizingMask = [.width]
        let sv = NSScrollView()
        sv.documentView = tv
        sv.hasVerticalScroller = true
        sv.drawsBackground = false
        sv.autohidesScrollers = true
        return sv
    }

    func updateNSView(_ sv: NSScrollView, context: Context) {
        guard let tv = sv.documentView as? SubmitTextView else { return }
        if tv.string != text { tv.string = text }
        tv.placeholder = placeholder
        tv.onFiles = onFiles
        if context.coordinator.lastFocus != focusToken {
            context.coordinator.lastFocus = focusToken
            DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MarkdownEditor
        var lastFocus: UUID?
        init(_ p: MarkdownEditor) { parent = p }
        func textDidChange(_ n: Notification) {
            if let tv = n.object as? NSTextView { parent.text = tv.string }
        }
    }
}

/// Horizontal strip of uploaded files with thumbnails and remove buttons.
struct FileTray: View {
    @Binding var files: [StagedFile]
    var compact = false
    var body: some View {
        if !files.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(files) { f in
                        FileThumb(file: f, size: compact ? 44 : 64)
                            .overlay(alignment: .topTrailing) {
                                Button { files.removeAll { $0.id == f.id } } label: {
                                    Image(systemName: "xmark.circle.fill").font(.system(size: 13))
                                        .symbolRenderingMode(.palette).foregroundStyle(.white, .black.opacity(0.6))
                                }.buttonStyle(.plain).offset(x: 4, y: -4)
                            }
                    }
                }
                .padding(.top, 5).padding(.trailing, 5)
            }
        }
    }
}

struct FileThumb: View {
    let file: StagedFile
    var size: CGFloat = 64
    var body: some View {
        Group {
            if file.isImage, let img = ThumbnailCache.shared.image(for: file.url, maxSide: size) {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            } else {
                VStack(spacing: 3) {
                    Image(systemName: file.symbol).font(.system(size: size * 0.28)).foregroundStyle(Theme.accent)
                    Text(file.name).font(.system(size: 8.5)).lineLimit(2).multilineTextAlignment(.center)
                    Text(file.sizeLabel).font(.system(size: 7.5)).foregroundStyle(.secondary)
                }
                .padding(4)
                .frame(width: size * 1.25, height: size)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.cardStrong))
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.hairline))
        .help("\(file.name) · \(file.sizeLabel)")
        .onTapGesture(count: 2) { NSWorkspace.shared.open(file.url) }
    }
}

/// Drop target overlay shown while files are dragged over a view.
struct DropHighlight: View {
    let active: Bool
    var label = "Drop files to upload"
    var body: some View {
        if active {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.accent.opacity(0.08)))
                .overlay(Label(label, systemImage: "arrow.down.doc.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.accent))
                .padding(6)
                .allowsHitTesting(false)
        }
    }
}

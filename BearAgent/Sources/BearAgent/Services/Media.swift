import AppKit
import UniformTypeIdentifiers

/// A file the user dropped, pasted, picked or screenshotted, copied into the staging folder.
struct StagedFile: Identifiable, Hashable {
    let id = UUID()
    let url: URL            // staging copy
    let name: String        // original filename (used when attaching to Bear)

    var stagedName: String { url.lastPathComponent }
    var type: UTType? { UTType(filenameExtension: url.pathExtension.lowercased()) }
    var isImage: Bool { type?.conforms(to: .image) ?? false }
    var isPDF: Bool { type?.conforms(to: .pdf) ?? false }
    var isText: Bool { (type?.conforms(to: .text) ?? false) || ["md", "markdown", "txt", "csv", "json", "yaml", "yml"].contains(url.pathExtension.lowercased()) }
    var size: Int { (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 }
    var sizeLabel: String { ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file) }
    var symbol: String {
        if isImage { return "photo" }
        if isPDF { return "doc.richtext" }
        if type?.conforms(to: .audio) ?? false { return "waveform" }
        if type?.conforms(to: .movie) ?? false { return "film" }
        if isText { return "doc.plaintext" }
        return "doc"
    }
    var kindLabel: String { isImage ? "image" : isPDF ? "PDF" : isText ? "text" : (type?.localizedDescription ?? "file") }
}

enum Media {
    static let stagingDir: URL = {
        let u = ClaudeAgent.supportDir.appendingPathComponent("staging")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    static let maxFileBytes = 100 * 1024 * 1024

    // MARK: Staging

    static func stage(url: URL) throws -> StagedFile {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if size > maxFileBytes { throw BearError(message: "\(url.lastPathComponent) is larger than 100 MB") }
        let name = url.lastPathComponent
        let dest = stagingDir.appendingPathComponent("\(UUID().uuidString.prefix(6))-\(name)")
        try FileManager.default.copyItem(at: url, to: dest)
        return StagedFile(url: dest, name: name)
    }

    static func stage(data: Data, name: String) throws -> StagedFile {
        let dest = stagingDir.appendingPathComponent("\(UUID().uuidString.prefix(6))-\(name)")
        try data.write(to: dest)
        return StagedFile(url: dest, name: name)
    }

    static func timestampName(_ prefix: String, ext: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "\(prefix) \(f.string(from: Date())).\(ext)"
    }

    /// Reads file URLs or raw image data from a pasteboard.
    static func stage(from pb: NSPasteboard) -> [StagedFile] {
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            return urls.compactMap { try? stage(url: $0) }
        }
        if let data = pb.data(forType: .png) { return [try? stage(data: data, name: timestampName("Pasted image", ext: "png"))].compactMap { $0 } }
        if let img = NSImage(pasteboard: pb), let png = pngData(img) {
            return [try? stage(data: png, name: timestampName("Pasted image", ext: "png"))].compactMap { $0 }
        }
        return []
    }

    static func pasteboardHasFiles(_ pb: NSPasteboard) -> Bool {
        if pb.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) { return true }
        return pb.availableType(from: [.png, .tiff]) != nil && pb.string(forType: .string) == nil
    }

    /// Loads drag-and-drop item providers (Finder files, images from browsers…).
    static func stage(providers: [NSItemProvider]) async -> [StagedFile] {
        var out: [StagedFile] = []
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                let url: URL? = await withCheckedContinuation { c in
                    _ = p.loadObject(ofClass: URL.self) { u, _ in c.resume(returning: u) }
                }
                if let url, let f = try? stage(url: url) { out.append(f) }
            } else if p.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                let data: Data? = await withCheckedContinuation { c in
                    p.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { d, _ in c.resume(returning: d) }
                }
                if let data, let img = NSImage(data: data), let png = pngData(img),
                   let f = try? stage(data: png, name: p.suggestedName.map { $0 + ".png" } ?? timestampName("Image", ext: "png")) { out.append(f) }
            }
        }
        return out
    }

    @MainActor
    static func pickFiles() -> [StagedFile] {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.title = "Add files"
        panel.prompt = "Add"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return [] }
        return panel.urls.compactMap { try? stage(url: $0) }
    }

    /// Interactive region/window screenshot via the system `screencapture` tool.
    static func screenshot() async -> StagedFile? {
        let name = timestampName("Screenshot", ext: "png")
        let dest = stagingDir.appendingPathComponent("\(UUID().uuidString.prefix(6))-\(name)")
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-i", "-o", "-x", dest.path]
            p.terminationHandler = { _ in c.resume() }
            do { try p.run() } catch { c.resume() }
        }
        return FileManager.default.fileExists(atPath: dest.path) ? StagedFile(url: dest, name: name) : nil
    }

    static func cleanup() {
        let fm = FileManager.default
        let cutoff = Date().addingTimeInterval(-3 * 86400)
        for u in (try? fm.contentsOfDirectory(at: stagingDir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            if let d = try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, d < cutoff { try? fm.removeItem(at: u) }
        }
    }

    // MARK: Encoding for Claude

    static func pngData(_ img: NSImage) -> Data? {
        guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    /// Downscales to ≤1568 px on the long side and re-encodes as JPEG, the sweet spot for Claude vision.
    static func visionJPEG(_ url: URL, maxSide: CGFloat = 1568) -> Data? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxSide,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])
    }

    /// Content blocks for the files: images and PDFs Claude can see, text files inlined.
    static func contentBlocks(for files: [StagedFile]) -> (blocks: [[String: Any]], notes: [String]) {
        var blocks: [[String: Any]] = []
        var notes: [String] = []
        for f in files {
            if f.isImage, let jpg = visionJPEG(f.url) {
                blocks.append(["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": jpg.base64EncodedString()]])
            } else if f.isPDF, f.size < 30 * 1024 * 1024, let d = try? Data(contentsOf: f.url) {
                blocks.append(["type": "document", "title": f.name,
                               "source": ["type": "base64", "media_type": "application/pdf", "data": d.base64EncodedString()]])
            } else if f.isText, let s = try? String(contentsOf: f.url, encoding: .utf8) {
                blocks.append(["type": "text", "text": "<file name=\"\(f.name)\">\n\(s.prefix(60000))\n</file>"])
            } else {
                notes.append("\(f.name) can't be viewed (\(f.kindLabel)), but it can still be attached to a note.")
            }
        }
        return (blocks, notes)
    }
}

// MARK: - Thumbnails

@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSString, NSImage>()

    func image(for url: URL, maxSide: CGFloat = 240) -> NSImage? {
        let key = "\(url.path)#\(Int(maxSide))" as NSString
        if let c = cache.object(forKey: key) { return c }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                     kCGImageSourceThumbnailMaxPixelSize: maxSide * 2,
                                                                     kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary)
        else { return nil }
        let img = NSImage(cgImage: cg, size: .zero)
        cache.setObject(img, forKey: key)
        return img
    }

    /// Bear attachment → cached temp file (so it can be thumbnailed or opened).
    private var attachmentFiles: [String: URL] = [:]
    func attachmentFile(noteId: String, filename: String) async -> URL? {
        let key = noteId + "/" + filename
        if let u = attachmentFiles[key], FileManager.default.fileExists(atPath: u.path) { return u }
        guard let data = try? await BearCLI.attachmentData(id: noteId, filename: filename) else { return nil }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("BearAgent/\(noteId)")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent(filename)
        try? data.write(to: u)
        attachmentFiles[key] = u
        return u
    }
}

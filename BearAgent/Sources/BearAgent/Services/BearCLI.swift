import Foundation
import AppKit

struct BearNote: Codable, Identifiable, Hashable {
    let id: String
    var title: String
    var locked: String?
    var tags: [String]?
    var length: Int?
    var created: String?
    var modified: String?
    var pins: [String]?
    var location: String?
    var todos: Int?
    var done: Int?
    var attachments: [String]?
    var matches: Int?

    var displayTitle: String { title.isEmpty ? "Untitled" : title }
    var isLocked: Bool { locked == "yes" }
    var isPinned: Bool { !(pins ?? []).isEmpty }
    var cleanTags: [String] { (tags ?? []).map(BearCLI.stripHash) }
    var modifiedDate: Date? { modified.flatMap { BearCLI.iso.date(from: $0) } }
    var createdDate: Date? { created.flatMap { BearCLI.iso.date(from: $0) } }
}

struct BearSelection: Codable {
    let id: String?
    let title: String?
    let selectionText: String?
}

struct BearError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Thin async wrapper around Bear's official command line tool.
enum BearCLI {
    static let path = "/Applications/Bear.app/Contents/MacOS/bearcli"
    static var isInstalled: Bool { FileManager.default.isExecutableFile(atPath: path) }
    static let iso: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; return f }()
    static let listFields = "id,title,locked,tags,length,created,modified,pins,location,todos,done,attachments"

    static func stripHash(_ tag: String) -> String {
        var t = tag.trimmingCharacters(in: .whitespaces)
        if t.hasPrefix("#") { t.removeFirst() }
        if t.hasSuffix("#") { t.removeLast() }
        return t
    }

    @discardableResult
    static func run(_ args: [String], stdin: String? = nil, stdinFile: URL? = nil) async throws -> Data {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: path)
                p.arguments = args
                let out = Pipe(), err = Pipe()
                p.standardOutput = out
                p.standardError = err
                let inPipe = Pipe()
                if let stdinFile {
                    do { p.standardInput = try FileHandle(forReadingFrom: stdinFile) } catch { cont.resume(throwing: error); return }
                } else { p.standardInput = inPipe }
                do { try p.run() } catch { cont.resume(throwing: error); return }
                if stdinFile == nil {
                    if let stdin { inPipe.fileHandleForWriting.write(stdin.data(using: .utf8) ?? Data()) }
                    try? inPipe.fileHandleForWriting.close()
                }
                let data = out.fileHandleForReading.readDataToEndOfFile()
                let errData = err.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                if p.terminationStatus != 0 {
                    var msg = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if msg.isEmpty, let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let e = o["error"] as? [String: Any], let m = e["message"] as? String { msg = m }
                    cont.resume(throwing: BearError(message: msg.isEmpty ? "bearcli exited with \(p.terminationStatus)" : msg))
                } else {
                    cont.resume(returning: data)
                }
            }
        }
    }

    static func decode<T: Decodable>(_ type: T.Type, _ args: [String]) async throws -> T {
        let data = try await run(args)
        if data.isEmpty, let empty = [] as? T { return empty }
        return try JSONDecoder().decode(T.self, from: data)
    }

    // MARK: Reads

    static func list(location: String = "notes", tag: String? = nil, limit: Int = 200, sort: String = "pinned,modified") async throws -> [BearNote] {
        var a = ["list", "--format", "json", "--fields", listFields, "-n", String(limit), "-l", location, "-s", sort]
        if let tag { a += ["--tag", tag] }
        return try await decode([BearNote].self, a)
    }

    static func search(_ query: String, location: String = "notes", limit: Int = 200) async throws -> [BearNote] {
        try await decode([BearNote].self, ["search", "--query", query, "--format", "json", "--fields", listFields + ",matches", "-n", String(limit), "-l", location])
    }

    static func count(query: String) async -> Int {
        guard let d = try? await run(["search", "--query", query, "--count"]) else { return 0 }
        return Int(String(data: d, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0
    }

    static func totalCount() async -> Int {
        guard let d = try? await run(["list", "--count"]) else { return 0 }
        return Int(String(data: d, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0
    }

    static func countTag(_ tag: String) async -> Int {
        guard let d = try? await run(["list", "--tag", tag, "--count"]) else { return 0 }
        return Int(String(data: d, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 0
    }

    static func content(_ id: String) async throws -> String {
        struct C: Decodable { let content: String }
        return try await decode(C.self, ["cat", id, "--format", "json"]).content
    }

    static func tags() async throws -> [String] {
        struct T: Decodable { let tag: String }
        return try await decode([T].self, ["tags", "list", "--format", "json"]).map { stripHash($0.tag) }
    }

    static func selection() async -> BearSelection? {
        try? await decode(BearSelection.self, ["app", "get-selection", "--format", "json"])
    }

    static func findByTitle(_ title: String) async -> BearNote? {
        try? await decode(BearNote.self, ["show", "--title", title, "--format", "json", "--fields", listFields])
    }

    // MARK: Writes

    @discardableResult
    static func create(title: String?, content: String, tags: [String], ifNotExists: Bool = false) async throws -> BearNote {
        var a = ["create"]
        if let title, !title.isEmpty { a.append(title) }
        if !tags.isEmpty { a += ["--tags", tags.joined(separator: ",")] }
        if ifNotExists { a.append("--if-not-exists") }
        a += ["--format", "json", "--fields", listFields]
        let data = try await run(a, stdin: content)
        notifyChanged()
        return try JSONDecoder().decode(BearNote.self, from: data)
    }

    static func append(id: String, content: String, section: String? = nil, position: String = "end") async throws {
        var a = ["append", id, "--position", position]
        if let section { a += ["--section", section] }
        try await run(a, stdin: content)
        notifyChanged()
    }

    static func trash(_ id: String) async throws { try await run(["trash", id]); notifyChanged() }
    static func archive(_ id: String) async throws { try await run(["archive", id]); notifyChanged() }
    static func restore(_ id: String) async throws { try await run(["restore", id]); notifyChanged() }
    static func pin(_ id: String) async throws { try await run(["pin", "add", id, "global"]); notifyChanged() }
    static func unpin(_ id: String) async throws { try await run(["pin", "remove", id, "global"]); notifyChanged() }
    static func addTags(_ id: String, _ tags: [String]) async throws { try await run(["tags", "add", id] + tags); notifyChanged() }
    static func removeTags(_ id: String, _ tags: [String]) async throws { try await run(["tags", "remove", id] + tags); notifyChanged() }
    static func renameTag(_ old: String, _ new: String, merge: Bool) async throws {
        try await run(["tags", "rename", old, new] + (merge ? ["--force"] : [])); notifyChanged()
    }
    static func deleteTag(_ tag: String) async throws { try await run(["tags", "delete", tag]); notifyChanged() }

    // MARK: Attachments

    static func attachments(_ id: String) async -> [String] {
        struct A: Decodable { let filename: String }
        return ((try? await decode([A].self, ["attachments", "list", id, "--format", "json"])) ?? []).map(\.filename)
    }

    static func attachmentData(id: String, filename: String) async throws -> Data {
        try await run(["attachments", "save", id, "--filename", filename])
    }

    static func addAttachment(id: String, file: URL, filename: String) async throws {
        try await run(["attachments", "add", id, "--filename", filename], stdinFile: file)
        notifyChanged()
    }

    static func open(_ id: String) {
        Task { _ = try? await run(["app", "open", id]) }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Bear.app"))
    }

    static func notifyChanged() {
        DispatchQueue.main.async { NotificationCenter.default.post(name: .notesChanged, object: nil) }
    }

    // MARK: Daily note

    static func todayTitle(_ date: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return "Daily — \(f.string(from: date))"
    }

    /// Appends a timestamped entry to today's daily note, creating it if needed.
    @discardableResult
    static func appendToDaily(_ text: String, tag: String) async throws -> BearNote {
        let title = todayTitle()
        let skeleton = "## Log\n\n## Tasks\n\n## Notes\n"
        let note = try await create(title: title, content: skeleton, tags: tag.isEmpty ? [] : [tag], ifNotExists: true)
        let t = DateFormatter(); t.dateFormat = "HH:mm"
        let isTask = text.hasPrefix("- [ ]")
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        let entry: String
        if isTask { entry = text }
        else if lines.count == 1 { entry = "- \(t.string(from: Date())) \(text)" }
        else { entry = "- \(t.string(from: Date())) " + lines[0] + "\n" + lines.dropFirst().map { "  " + $0 }.joined(separator: "\n") }
        do {
            try await append(id: note.id, content: entry, section: isTask ? "## Tasks" : "## Log")
        } catch {
            try await append(id: note.id, content: entry)  // section missing → append to end
        }
        return note
    }
}

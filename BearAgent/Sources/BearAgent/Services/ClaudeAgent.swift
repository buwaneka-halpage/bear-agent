import Foundation
import SwiftUI

// MARK: - Chat model

struct NoteRef: Codable, Hashable, Identifiable {
    let id: String
    let title: String
}

struct ToolCall: Codable, Hashable {
    enum Status: String, Codable { case running, done, failed, denied }
    var toolId: String
    var name: String
    var input: String = ""
    var status: Status = .running
    var result: String = ""
    var notes: [NoteRef] = []
}

struct Approval: Codable, Hashable {
    enum State: String, Codable { case pending, allowed, denied }
    var requestId: String
    var toolName: String
    var input: String
    var destructive: Bool
    var state: State = .pending
}

struct ChatItem: Identifiable, Codable, Hashable {
    enum Kind: String, Codable { case user, assistant, tool, approval, error, info }
    var id = UUID()
    var kind: Kind
    var text: String = ""
    var context: [String] = []
    var tool: ToolCall?
    var approval: Approval?
    var files: [String]? = nil       // staged file paths shown as thumbnails
    var date = Date()
}

struct Conversation: Codable, Identifiable {
    var id: String          // Claude session id
    var title: String
    var updated: Date
    var items: [ChatItem]
}

// MARK: - Tool metadata

enum BearTools {
    static let readOnly: Set<String> = ["get_note", "read_note_content", "read_note_outline", "list_notes", "search_notes",
                                        "search_in_note", "list_tags", "list_pins", "list_attachments", "app_get_selection",
                                        "app_open_note", "WebSearch", "WebFetch", "list_staged_files"]
    static let destructive: Set<String> = ["overwrite_note", "edit_note", "remove_pins", "archive_note", "trash_note",
                                           "remove_tags", "rename_tag", "delete_tag", "delete_attachment"]
    /// Destructive in MCP terms but routine edits — auto-approved by "auto edit".
    static let routineEdits: Set<String> = ["edit_note", "overwrite_note", "remove_tags", "remove_pins"]

    static func short(_ name: String) -> String {
        for p in ["mcp__bear__", "mcp__bearagent__"] where name.hasPrefix(p) { return String(name.dropFirst(p.count)) }
        return name
    }

    static func label(_ name: String) -> String {
        switch short(name) {
        case "search_notes": "Searched notes"
        case "list_notes": "Listed notes"
        case "get_note": "Looked up note"
        case "read_note_content": "Read note"
        case "read_note_outline": "Read outline"
        case "search_in_note": "Searched inside note"
        case "create_note": "Created note"
        case "append_to_note": "Added to note"
        case "edit_note": "Edited note"
        case "overwrite_note": "Rewrote note"
        case "list_tags": "Listed tags"
        case "add_tags": "Added tags"
        case "remove_tags": "Removed tags"
        case "rename_tag": "Renamed tag"
        case "delete_tag": "Deleted tag"
        case "list_pins": "Listed pins"
        case "add_pins": "Pinned note"
        case "remove_pins": "Unpinned note"
        case "archive_note": "Archived note"
        case "trash_note": "Moved to trash"
        case "restore_note": "Restored note"
        case "list_attachments": "Listed attachments"
        case "add_attachment_from_url", "attach_file": "Attached file"
        case "list_staged_files": "Checked uploads"
        case "delete_attachment": "Deleted attachment"
        case "app_open_note": "Opened in Bear"
        case "app_get_selection": "Read Bear selection"
        case "WebSearch": "Searched the web"
        case "WebFetch": "Read web page"
        case let s: s.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    /// Present-tense label while a tool is still running or awaiting approval.
    static func progressLabel(_ name: String) -> String {
        let past = label(name)
        let map = ["Searched": "Searching", "Listed": "Listing", "Looked up": "Looking up", "Read": "Reading", "Created": "Creating",
                   "Added": "Adding", "Edited": "Editing", "Rewrote": "Rewriting", "Removed": "Removing", "Renamed": "Renaming",
                   "Deleted": "Deleting", "Pinned": "Pinning", "Unpinned": "Unpinning", "Archived": "Archiving", "Moved": "Moving",
                   "Restored": "Restoring", "Attached": "Attaching", "Opened": "Opening"]
        for (k, v) in map where past.hasPrefix(k + " ") { return v + past.dropFirst(k.count) + "…" }
        return past
    }

    static func symbol(_ name: String) -> String {
        switch short(name) {
        case "search_notes", "search_in_note": "magnifyingglass"
        case "list_notes", "list_pins", "list_attachments": "list.bullet"
        case "get_note", "read_note_content", "read_note_outline": "doc.text"
        case "create_note": "square.and.pencil"
        case "append_to_note": "text.append"
        case "edit_note", "overwrite_note": "pencil.line"
        case "list_tags", "add_tags", "remove_tags", "rename_tag", "delete_tag": "number"
        case "add_pins", "remove_pins": "pin"
        case "archive_note": "archivebox"
        case "trash_note": "trash"
        case "restore_note": "arrow.uturn.backward"
        case "add_attachment_from_url", "delete_attachment", "attach_file", "list_staged_files": "paperclip"
        case "app_open_note": "arrow.up.forward.app"
        case "app_get_selection": "selection.pin.in.out"
        case "WebSearch": "globe"
        case "WebFetch": "safari"
        default: "wrench.and.screwdriver"
        }
    }

    /// One-line human summary of a tool's input.
    static func summary(_ name: String, input: [String: Any]) -> String {
        var bits: [String] = []
        for key in ["query", "title", "tag", "old", "new", "address", "string", "url", "filename", "file"] {
            if let v = input[key] as? String, !v.isEmpty { bits.append(key == "query" ? "“\(v)”" : v) }
        }
        if let tags = input["tags"] as? [String], !tags.isEmpty { bits.append(tags.map { "#\($0)" }.joined(separator: " ")) }
        if let edits = input["edits"] as? [Any] { bits.append("\(edits.count) edit\(edits.count == 1 ? "" : "s")") }
        if bits.isEmpty, let id = input["id"] as? String { bits.append(String(id.prefix(8))) }
        return bits.joined(separator: " · ")
    }
}

// MARK: - Agent

@MainActor
final class ClaudeAgent: ObservableObject {
    @Published var items: [ChatItem] = []
    @Published var busy = false
    @Published var thinking = false
    @Published var running = false
    @Published var sessionId: String?
    @Published var lastCost: Double = 0
    @Published var sessionCost: Double = 0
    @Published var lastDuration: Double = 0
    @Published var history: [Conversation] = []
    @Published var startupError: String?

    private var process: Process?
    private var stdinHandle: FileHandle?
    private var buffer = Data()
    private var stderrTail = ""
    private var streamedTextKeys: [String: UUID] = [:]   // "msgId:index" -> item id
    private var streamedMessages: Set<String> = []
    private var currentMessageId = ""
    private var alwaysAllow: Set<String> = []
    private var launchedSignature = ""
    private let settings = AppSettings.shared

    nonisolated static let supportDir: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("BearAgent")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    private var workspace: URL { Self.supportDir.appendingPathComponent("workspace") }
    private var historyDir: URL { Self.supportDir.appendingPathComponent("history") }

    init() { loadHistory() }

    // MARK: Lifecycle

    func warmUp() { if !running { try? start() } }

    func start() throws {
        stop()
        startupError = nil
        guard let claude = Self.resolveClaude(settings.claudePath) else {
            startupError = "Couldn't find the `claude` command. Install Claude Code (claude.ai/code) or set its path in Settings."
            throw BearError(message: startupError!)
        }
        try FileManager.default.createDirectory(at: workspace, withIntermediateDirectories: true)
        let mcpURL = Self.supportDir.appendingPathComponent("mcp.json")
        var mcpArgs = ["mcp-server"]
        if !settings.onlyTags.trimmingCharacters(in: .whitespaces).isEmpty { mcpArgs += ["--only-tags", settings.onlyTags] }
        if !settings.excludeTags.trimmingCharacters(in: .whitespaces).isEmpty { mcpArgs += ["--exclude-tags", settings.excludeTags] }
        var servers: [String: Any] = ["bear": ["command": BearCLI.path, "args": mcpArgs]]
        if let exe = Bundle.main.executablePath {
            servers["bearagent"] = ["command": exe, "args": ["mcp-attachments", Media.stagingDir.path]]
        }
        let mcp: [String: Any] = ["mcpServers": servers]
        try JSONSerialization.data(withJSONObject: mcp, options: .prettyPrinted).write(to: mcpURL)

        var args = ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                    "--include-partial-messages", "--mcp-config", mcpURL.path, "--strict-mcp-config",
                    "--setting-sources", "project", "--model", settings.model,
                    "--tools", settings.webResearch ? "WebSearch,WebFetch" : "",
                    "--permission-prompt-tool", "stdio",
                    "--append-system-prompt", Self.systemPrompt(settings)]
        if let sessionId { args += ["--resume", sessionId] }

        let p = Process()
        p.executableURL = URL(fileURLWithPath: claude)
        p.arguments = args
        p.currentDirectoryURL = workspace
        var env = ProcessInfo.processInfo.environment
        for k in env.keys where k.hasPrefix("CLAUDE_CODE_") || k == "CLAUDECODE" { env.removeValue(forKey: k) }
        let home = NSHomeDirectory()
        env["PATH"] = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:" + (env["PATH"] ?? "")
        p.environment = env

        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        p.standardInput = inPipe; p.standardOutput = outPipe; p.standardError = errPipe
        outPipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            guard !d.isEmpty else { h.readabilityHandler = nil; return }
            Task { @MainActor in self?.ingest(d) }
        }
        errPipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let d = h.availableData
            guard !d.isEmpty, let s = String(data: d, encoding: .utf8) else { h.readabilityHandler = nil; return }
            Task { @MainActor in self?.stderrTail = String(((self?.stderrTail ?? "") + s).suffix(2000)) }
        }
        p.terminationHandler = { [weak self] proc in
            Task { @MainActor in self?.processEnded(proc) }
        }
        try p.run()
        process = p
        stdinHandle = inPipe.fileHandleForWriting
        running = true
        launchedSignature = settings.agentSignature
        write(["type": "control_request", "request_id": UUID().uuidString, "request": ["subtype": "initialize"]])
    }

    func stop() {
        guard let p = process else { return }
        p.terminationHandler = nil
        (p.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
        (p.standardError as? Pipe)?.fileHandleForReading.readabilityHandler = nil
        if p.isRunning { p.terminate() }
        process = nil; stdinHandle = nil; running = false; busy = false; thinking = false
        buffer = Data()
    }

    private func processEnded(_ p: Process) {
        guard p === process else { return }
        let wasBusy = busy
        process = nil; stdinHandle = nil; running = false; busy = false; thinking = false
        if wasBusy || p.terminationStatus != 0 {
            let tail = stderrTail.trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty || wasBusy {
                append(.init(kind: .error, text: tail.isEmpty ? "The agent stopped unexpectedly." : "Agent stopped: \(tail.suffix(600))"))
            }
        }
        stderrTail = ""
        markPendingApprovalsDenied()
    }

    // MARK: Sending

    func send(_ text: String, context: [(label: String, body: String)] = [], files: [StagedFile] = []) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !context.isEmpty || !files.isEmpty else { return }
        if running && launchedSignature != settings.agentSignature { stop() }   // settings changed → relaunch, keep session
        if !running {
            do { try start() } catch {
                append(.init(kind: .error, text: startupError ?? error.localizedDescription)); return
            }
        }
        let now = DateFormatter(); now.dateFormat = "EEE yyyy-MM-dd HH:mm"
        var full = "[local time \(now.string(from: Date()))]\n"
        for c in context { full += "<context source=\"\(c.label)\">\n\(c.body.prefix(16000))\n</context>\n\n" }
        var content: Any = ""
        if files.isEmpty {
            full += trimmed.isEmpty ? "Use the context above." : trimmed
            content = full
        } else {
            let (blocks, notes) = Media.contentBlocks(for: files)
            var list = "Uploaded files (attach them to notes with mcp__bearagent__attach_file, using `file`):\n"
            for f in files { list += "- file: `\(f.stagedName)` — \(f.name) (\(f.kindLabel), \(f.sizeLabel))\n" }
            for n in notes { list += "- note: \(n)\n" }
            full += list + "\n" + (trimmed.isEmpty ? "Turn these uploads into a well-structured Bear note (describe/transcribe what's in them, title it well, tag it) and attach the original files to it." : trimmed)
            content = blocks + [["type": "text", "text": full]]
        }
        var item = ChatItem(kind: .user, text: trimmed, context: context.map(\.label))
        if !files.isEmpty { item.files = files.map(\.url.path) }
        append(item)
        busy = true
        write(["type": "user", "message": ["role": "user", "content": content]])
        saveCurrent()
    }

    func interrupt() {
        guard busy else { return }
        write(["type": "control_request", "request_id": UUID().uuidString, "request": ["subtype": "interrupt"]])
        markPendingApprovalsDenied()
    }

    func newChat() {
        saveCurrent()
        stop()
        items = []; sessionId = nil; sessionCost = 0; lastCost = 0; alwaysAllow = []
        streamedTextKeys = [:]; streamedMessages = []
        try? start()
    }

    func resume(_ c: Conversation) {
        saveCurrent()
        stop()
        items = c.items.map { var i = $0; if i.approval?.state == .pending { i.approval?.state = .denied }; return i }
        sessionId = c.id; sessionCost = 0; alwaysAllow = []
        try? start()
    }

    func deleteConversation(_ c: Conversation) {
        try? FileManager.default.removeItem(at: historyDir.appendingPathComponent("\(c.id).json"))
        history.removeAll { $0.id == c.id }
    }

    // MARK: Approvals

    func respond(to itemId: UUID, allow: Bool, always: Bool = false) {
        guard let idx = items.firstIndex(where: { $0.id == itemId }), var a = items[idx].approval, a.state == .pending else { return }
        a.state = allow ? .allowed : .denied
        items[idx].approval = a
        if always && allow { alwaysAllow.insert(a.toolName) }
        sendPermission(requestId: a.requestId, allow: allow, input: a.input)
    }

    private func sendPermission(requestId: String, allow: Bool, input: String) {
        let inputObj = (try? JSONSerialization.jsonObject(with: Data(input.utf8))) ?? [String: Any]()
        let response: [String: Any] = allow
            ? ["behavior": "allow", "updatedInput": inputObj]
            : ["behavior": "deny", "message": "The user declined this action. Don't retry it; ask what they'd like instead."]
        write(["type": "control_response", "response": ["subtype": "success", "request_id": requestId, "response": response]])
    }

    private func markPendingApprovalsDenied() {
        for i in items.indices where items[i].approval?.state == .pending { items[i].approval?.state = .denied }
    }

    private func decide(_ tool: String) -> Bool? {   // true allow, false deny, nil ask
        let s = BearTools.short(tool)
        if BearTools.readOnly.contains(s) { return true }
        if alwaysAllow.contains(tool) { return true }
        switch settings.approval {
        case .readOnly: return false
        case .ask: return nil
        case .autoEdit: return (!BearTools.destructive.contains(s) || BearTools.routineEdits.contains(s)) ? true : nil
        case .fullAuto: return true
        }
    }

    // MARK: Stream parsing

    private func write(_ obj: [String: Any]) {
        guard let h = stdinHandle, var d = try? JSONSerialization.data(withJSONObject: obj) else { return }
        d.append(0x0A)
        do { try h.write(contentsOf: d) } catch { NSLog("write failed: \(error)") }
    }

    private func ingest(_ data: Data) {
        buffer.append(data)
        while let nl = buffer.firstIndex(of: 0x0A) {
            let line = buffer.subdata(in: buffer.startIndex..<nl)
            buffer.removeSubrange(buffer.startIndex...nl)
            guard !line.isEmpty, let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            handle(obj)
        }
    }

    private func handle(_ o: [String: Any]) {
        switch o["type"] as? String {
        case "system":
            if o["subtype"] as? String == "init", let sid = o["session_id"] as? String { sessionId = sid }
        case "stream_event":
            if let e = o["event"] as? [String: Any], o["parent_tool_use_id"] is NSNull || o["parent_tool_use_id"] == nil { handleEvent(e) }
        case "assistant":
            guard let m = o["message"] as? [String: Any], let blocks = m["content"] as? [[String: Any]] else { return }
            let mid = m["id"] as? String ?? ""
            for b in blocks {
                switch b["type"] as? String {
                case "text":
                    if !streamedMessages.contains(mid), let t = b["text"] as? String, !t.isEmpty { append(.init(kind: .assistant, text: t)) }
                case "tool_use":
                    upsertTool(id: b["id"] as? String ?? "", name: b["name"] as? String ?? "", input: b["input"] as? [String: Any])
                default: break
                }
            }
        case "user":
            guard let m = o["message"] as? [String: Any], let blocks = m["content"] as? [[String: Any]] else { return }
            for b in blocks where b["type"] as? String == "tool_result" {
                finishTool(id: b["tool_use_id"] as? String ?? "", content: b["content"], isError: b["is_error"] as? Bool ?? false)
            }
        case "control_request":
            guard let req = o["request"] as? [String: Any], let rid = o["request_id"] as? String else { return }
            if req["subtype"] as? String == "can_use_tool" {
                let tool = req["tool_name"] as? String ?? ""
                let input = req["input"] as? [String: Any] ?? [:]
                let inputStr = String(data: (try? JSONSerialization.data(withJSONObject: input, options: [.prettyPrinted, .sortedKeys])) ?? Data(), encoding: .utf8) ?? "{}"
                if let allow = decide(tool) {
                    sendPermission(requestId: rid, allow: allow, input: inputStr)
                    if !allow { markTool(name: tool, status: .denied) }
                } else {
                    let destructive = BearTools.destructive.contains(BearTools.short(tool))
                    append(.init(kind: .approval, approval: Approval(requestId: rid, toolName: tool, input: inputStr, destructive: destructive)))
                    NSSound(named: "Tink")?.play()
                }
            } else {
                write(["type": "control_response", "response": ["subtype": "error", "request_id": rid, "error": "unsupported"]])
            }
        case "result":
            busy = false; thinking = false
            lastCost = o["total_cost_usd"] as? Double ?? 0
            sessionCost += lastCost
            lastDuration = (o["duration_ms"] as? Double ?? 0) / 1000
            if o["subtype"] as? String != "success" || (o["is_error"] as? Bool ?? false) {
                let msg = (o["result"] as? String) ?? (o["errors"] as? [String])?.joined(separator: "\n") ?? "The request failed."
                if !(o["subtype"] as? String == "error_during_execution" && msg.isEmpty) {
                    append(.init(kind: .error, text: msg.isEmpty ? "Stopped." : msg))
                }
            }
            for i in items.indices where items[i].tool?.status == .running { items[i].tool?.status = .done }
            streamedTextKeys = [:]
            saveCurrent()
        default: break
        }
    }

    private func handleEvent(_ e: [String: Any]) {
        switch e["type"] as? String {
        case "message_start":
            currentMessageId = (e["message"] as? [String: Any])?["id"] as? String ?? UUID().uuidString
        case "content_block_start":
            let idx = e["index"] as? Int ?? 0
            let block = e["content_block"] as? [String: Any] ?? [:]
            switch block["type"] as? String {
            case "thinking", "redacted_thinking": thinking = true
            case "tool_use":
                thinking = false
                upsertTool(id: block["id"] as? String ?? "", name: block["name"] as? String ?? "", input: nil)
            case "text":
                thinking = false
                let item = ChatItem(kind: .assistant, text: "")
                streamedTextKeys["\(currentMessageId):\(idx)"] = item.id
                streamedMessages.insert(currentMessageId)
                append(item)
            default: break
            }
        case "content_block_delta":
            let idx = e["index"] as? Int ?? 0
            guard let delta = e["delta"] as? [String: Any], delta["type"] as? String == "text_delta",
                  let t = delta["text"] as? String,
                  let iid = streamedTextKeys["\(currentMessageId):\(idx)"],
                  let i = items.lastIndex(where: { $0.id == iid }) else { return }
            items[i].text += t
        default: break
        }
    }

    private func upsertTool(id: String, name: String, input: [String: Any]?) {
        let inputStr = input.map { String(data: (try? JSONSerialization.data(withJSONObject: $0, options: [.prettyPrinted, .sortedKeys])) ?? Data(), encoding: .utf8) ?? "" }
        if let i = items.lastIndex(where: { $0.tool?.toolId == id }) {
            if let inputStr { items[i].tool?.input = inputStr; items[i].text = BearTools.summary(name, input: input ?? [:]) }
        } else {
            var item = ChatItem(kind: .tool, tool: ToolCall(toolId: id, name: name, input: inputStr ?? ""))
            item.text = BearTools.summary(name, input: input ?? [:])
            append(item)
        }
    }

    private func markTool(name: String, status: ToolCall.Status) {
        if let i = items.lastIndex(where: { $0.tool?.name == name && $0.tool?.status == .running }) { items[i].tool?.status = status }
    }

    private func finishTool(id: String, content: Any?, isError: Bool) {
        guard let i = items.lastIndex(where: { $0.tool?.toolId == id }) else { return }
        var text = ""
        if let s = content as? String { text = s }
        else if let arr = content as? [[String: Any]] { text = arr.compactMap { $0["text"] as? String }.joined(separator: "\n") }
        if items[i].tool?.status != .denied { items[i].tool?.status = isError ? .failed : .done }
        items[i].tool?.result = String(text.prefix(20000))
        items[i].tool?.notes = Self.extractNotes(text)
        let name = BearTools.short(items[i].tool?.name ?? "")
        if !isError && !BearTools.readOnly.contains(name) { BearCLI.notifyChanged() }
    }

    /// Pulls note ids + titles out of a Bear MCP tool result.
    static func extractNotes(_ text: String) -> [NoteRef] {
        guard let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else { return [] }
        var out: [NoteRef] = []
        func visit(_ v: Any) {
            if let d = v as? [String: Any] {
                if let id = d["id"] as? String, let t = d["title"] as? String { out.append(.init(id: id, title: t)) }
                for (_, x) in d where x is [Any] || x is [String: Any] { visit(x) }
            } else if let a = v as? [Any] { a.forEach(visit) }
        }
        visit(obj)
        var seen = Set<String>()
        return out.filter { seen.insert($0.id).inserted }
    }

    private func append(_ item: ChatItem) { items.append(item) }

    // MARK: History

    private func loadHistory() {
        try? FileManager.default.createDirectory(at: historyDir, withIntermediateDirectories: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: historyDir, includingPropertiesForKeys: nil)) ?? []
        let dec = JSONDecoder()
        history = files.compactMap { try? dec.decode(Conversation.self, from: Data(contentsOf: $0)) }.sorted { $0.updated > $1.updated }
    }

    func saveCurrent() {
        guard let sid = sessionId, let first = items.first(where: { $0.kind == .user }) else { return }
        let title = String(first.text.isEmpty ? (first.context.first ?? "Conversation") : first.text).prefix(80)
        let c = Conversation(id: sid, title: String(title), updated: Date(), items: items)
        if let d = try? JSONEncoder().encode(c) { try? d.write(to: historyDir.appendingPathComponent("\(sid).json")) }
        history.removeAll { $0.id == sid }
        history.insert(c, at: 0)
    }

    // MARK: Helpers

    static func resolveClaude(_ configured: String) -> String? {
        let fm = FileManager.default
        if !configured.isEmpty, fm.isExecutableFile(atPath: (configured as NSString).expandingTildeInPath) {
            return (configured as NSString).expandingTildeInPath
        }
        let home = NSHomeDirectory()
        for c in ["\(home)/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude", "\(home)/.claude/local/claude"]
        where fm.isExecutableFile(atPath: c) { return c }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-lc", "command -v claude"]
        let out = Pipe(); p.standardOutput = out
        try? p.run(); p.waitUntilExit()
        let s = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return s.isEmpty ? nil : s
    }

    static func skillText() -> String {
        let candidates = [Bundle.main.url(forResource: "SKILL", withExtension: "md", subdirectory: "skills/bear-notes"),
                          URL(fileURLWithPath: NSHomeDirectory() + "/.claude/skills/bear-notes/SKILL.md")]
        for case let u? in candidates {
            if let s = try? String(contentsOf: u, encoding: .utf8) {
                // drop YAML front matter
                if s.hasPrefix("---"), let r = s.range(of: "\n---", range: s.index(s.startIndex, offsetBy: 3)..<s.endIndex) {
                    return String(s[r.upperBound...])
                }
                return s
            }
        }
        return ""
    }

    static func systemPrompt(_ s: AppSettings) -> String {
        let df = DateFormatter(); df.dateFormat = "EEEE, d MMMM yyyy, HH:mm"
        var p = """
        You are Bear Agent, an AI note-taking assistant living in a compact side panel next to the user's Bear notes app on macOS.
        Current local time: \(df.string(from: Date())) (\(TimeZone.current.identifier)). Today's daily note title: "\(BearCLI.todayTitle())", daily tag: #\(s.dailyTag).

        How to work:
        - You act on the user's Bear library only through the mcp__bear__* tools. You have no shell or file access.
        - Be concise: the panel is narrow. Use short paragraphs, bullets and small tables. No preamble.
        - When you create or change notes, end with a one-line recap naming each note's title.
        - If a request is ambiguous but low-risk (creating a note), just do it sensibly. For anything destructive, confirm first in text.
        - The panel shows an approval card for writes; if the user declines, don't retry — ask what they'd prefer.
        - When the user pastes raw text with little instruction, turn it into a well-structured Bear note with a good title and 1–3 fitting existing tags.
        - When asked to "generate" notes on a topic\(s.webResearch ? ", you may use WebSearch/WebFetch to research and cite sources as links in the note" : ""), write genuinely useful, well-structured notes.
        - Context the user attached appears inside <context> tags in their message.
        - The user can upload images, PDFs, audio and other files. You can see images and PDFs directly. Text files arrive inline in <file> tags.
          When you create a note from uploads, attach the originals with mcp__bearagent__attach_file (the note id comes from create_note), then use edit_note to move each embed to where it belongs if that helps. For whiteboards, screenshots, receipts and handwriting, transcribe the content faithfully.

        Bear notes skill (follow it):
        \(skillText())
        """
        let ci = s.customInstructions.trimmingCharacters(in: .whitespacesAndNewlines)
        if !ci.isEmpty { p += "\n\nUser's custom instructions:\n\(ci)" }
        return p
    }
}

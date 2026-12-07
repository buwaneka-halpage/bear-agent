import Foundation

/// A minimal stdio MCP server, run as `BearAgent mcp-attachments <stagingDir>`.
/// Gives the agent one capability the Bear MCP lacks: attaching files the user dropped into the panel.
enum AttachmentMCPServer {
    static func run(stagingDir: String) -> Never {
        let staging = URL(fileURLWithPath: stagingDir)
        setvbuf(stdout, nil, _IOLBF, 0)
        while let line = readLine(strippingNewline: true) {
            guard let data = line.data(using: .utf8),
                  let msg = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let method = msg["method"] as? String else { continue }
            let id = msg["id"]
            guard id != nil else { continue }   // notifications need no reply
            let params = msg["params"] as? [String: Any] ?? [:]
            switch method {
            case "initialize":
                reply(id, ["protocolVersion": params["protocolVersion"] as? String ?? "2025-06-18",
                           "capabilities": ["tools": [String: Any]()],
                           "serverInfo": ["name": "bearagent", "version": "1.0.0"]])
            case "ping":
                reply(id, [String: Any]())
            case "tools/list":
                reply(id, ["tools": tools])
            case "tools/call":
                let name = params["name"] as? String ?? ""
                let args = params["arguments"] as? [String: Any] ?? [:]
                let (text, isError) = call(name, args, staging: staging)
                reply(id, ["content": [["type": "text", "text": text]], "isError": isError])
            default:
                write(["jsonrpc": "2.0", "id": id!, "error": ["code": -32601, "message": "Method not found: \(method)"]])
            }
        }
        exit(0)
    }

    static let tools: [[String: Any]] = [
        ["name": "list_staged_files",
         "description": "List files the user uploaded to the Bear Agent panel in this session (images, PDFs, audio, documents). Use the returned `file` value with attach_file.",
         "inputSchema": ["type": "object", "properties": [String: Any]()],
         "annotations": ["readOnlyHint": true]],
        ["name": "attach_file",
         "description": "Attach a file the user uploaded to the panel to a Bear note. Bear appends a markdown link/embed for it at the end of the note; move it afterwards with edit_note if it belongs elsewhere.",
         "inputSchema": ["type": "object",
                         "properties": ["id": ["type": "string", "description": "Bear note id"],
                                        "file": ["type": "string", "description": "Staged file name from list_staged_files or the user's message"],
                                        "filename": ["type": "string", "description": "Optional filename to store in Bear (defaults to the original name)"]],
                         "required": ["id", "file"]],
         "annotations": ["readOnlyHint": false, "destructiveHint": false]],
    ]

    static func call(_ name: String, _ args: [String: Any], staging: URL) -> (String, Bool) {
        switch name {
        case "list_staged_files":
            let files = ((try? FileManager.default.contentsOfDirectory(at: staging, includingPropertiesForKeys: [.fileSizeKey])) ?? [])
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
                .map { u -> [String: Any] in
                    ["file": u.lastPathComponent, "originalName": originalName(u.lastPathComponent),
                     "size": (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0]
                }
            return (json(["files": files]), false)
        case "attach_file":
            guard let id = args["id"] as? String, let file = args["file"] as? String else { return ("id and file are required", true) }
            let url = staging.appendingPathComponent((file as NSString).lastPathComponent)
            guard FileManager.default.fileExists(atPath: url.path) else { return ("No staged file named \(file). Call list_staged_files.", true) }
            let target = (args["filename"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? originalName(url.lastPathComponent)
            let p = Process()
            p.executableURL = URL(fileURLWithPath: BearCLI.path)
            p.arguments = ["attachments", "add", id, "--filename", target]
            let err = Pipe()
            p.standardError = err
            p.standardOutput = Pipe()
            do { p.standardInput = try FileHandle(forReadingFrom: url); try p.run() } catch { return ("Failed: \(error.localizedDescription)", true) }
            p.waitUntilExit()
            if p.terminationStatus != 0 {
                let msg = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                return ("bearcli failed: \(msg)", true)
            }
            return (json(["attached": target, "note": ["id": id, "title": noteTitle(id)]]), false)
        default:
            return ("Unknown tool \(name)", true)
        }
    }

    static func originalName(_ staged: String) -> String {
        // staged names look like "ab12cd-photo.jpg"
        if staged.count > 7, staged[staged.index(staged.startIndex, offsetBy: 6)] == "-" { return String(staged.dropFirst(7)) }
        return staged
    }

    static func noteTitle(_ id: String) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: BearCLI.path)
        p.arguments = ["show", id, "--format", "json", "--fields", "title"]
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        try? p.run(); p.waitUntilExit()
        let d = out.fileHandleForReading.readDataToEndOfFile()
        return ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any])?["title"] as? String ?? ""
    }

    static func json(_ o: Any) -> String {
        String(data: (try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys])) ?? Data(), encoding: .utf8) ?? "{}"
    }

    static func reply(_ id: Any?, _ result: Any) { write(["jsonrpc": "2.0", "id": id ?? NSNull(), "result": result]) }

    static func write(_ o: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: o) else { return }
        FileHandle.standardOutput.write(d + Data([0x0A]))
    }
}

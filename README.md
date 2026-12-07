<div align="center">

<img src="docs/media/icon.png" width="96" alt="Bear Agent icon">

# Bear Agent

**A floating AI panel for the [Bear](https://bear.app) notes app on macOS.**
Ask in plain words and it writes, finds and organizes your notes, and it asks before it changes anything.

[![Build](https://github.com/buwaneka-halpage/bear-agent/actions/workflows/build.yml/badge.svg)](https://github.com/buwaneka-halpage/bear-agent/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-d9463b.svg)](LICENSE)
![macOS 26](https://img.shields.io/badge/macOS-26%2B-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)

</div>

## Watch the 2-minute tour

[![Bear Agent explainer video: click to play](docs/media/cover.jpg)](https://github.com/buwaneka-halpage/bear-agent/releases/download/v0.1.0/bear-agent-explainer.mp4)

<sub>Click the image to play the video (MP4, 2 min 12 s, narrated, with captions).</sub>

## What it does

| | |
|---|---|
| **Agent** | Chat about your notes. Answers stream in, and each search or read shows as a small step card. Slash commands (`/daily /meeting /note /research /ask /find /summarize /todos /plan /weekly /organize /tags /link /outline /rewrite`) and one-click quick actions start common jobs. |
| **Media** | Drop in photos, PDFs and other files, paste an image (⌘V) or take a screenshot. Claude reads images and PDFs, writes the note, and attaches the original file. |
| **Capture** | Fast Markdown writing without AI: templates, tag autocomplete, and save to a new note, today's daily note or a note you already have. The draft autosaves. |
| **Notes** | Search with Bear's own syntax (`@todo`, `#tag`, …), smart filters, a preview with images, pin / archive / trash / restore, and AI actions on each note. |
| **Organize** | Library stats, a tag tree with rename / merge / delete, the untagged inbox, and one-click cleanup jobs (tag the inbox, duplicates, index note, stale notes, linking). |

### Open it from anywhere

| Widget | How |
|---|---|
| Menu bar paw | Click to toggle. Right-click for the quick menu. |
| Floating button | Click to toggle, drag anywhere, right-click for actions. It spins while the agent works and shows **!** when an approval is waiting. |
| Hotkey | **⌥⌘B** by default (Settings → Global hotkey). |
| Links | `bearagent://toggle`, `bearagent://new?q=…`, `bearagent://ask?q=…`, `bearagent://capture?text=…`, `bearagent://notes`, `bearagent://organize`. Use them from Shortcuts, Raycast, Alfred or a Stream Deck. |

## Requirements

- macOS 26 (Tahoe) or later
- [Bear](https://bear.app) 2.8 or later in `/Applications` (it ships the official `bearcli` tool and MCP server)
- [Claude Code](https://docs.claude.com/en/docs/claude-code) installed and logged in (`claude` on your `PATH`)
- Xcode command line tools with Swift 6 (`xcode-select --install`)

## Install

```sh
git clone https://github.com/buwaneka-halpage/bear-agent.git
cd bear-agent
./scripts/setup-claude.sh      # puts bearcli on PATH, adds Bear's MCP server to Claude Code, installs the bear-notes skill
./scripts/build-app.sh --open  # builds and installs ~/Applications/Bear Agent.app, then opens it
```

To update, `git pull` and run `./scripts/build-app.sh --open` again.

The first time you take a screenshot, macOS asks you to give Bear Agent Screen Recording permission.

## How it works

```
Bear Agent.app (SwiftUI panel)
   │  claude -p --input-format stream-json --output-format stream-json
   ▼
Claude Code (your login) ──MCP──▶ bearcli mcp-server   (Bear's official tool: notes, tags, pins, attachments)
                         └─MCP──▶ Bear Agent attach_file (attaches the files you dropped in)
```

- The app runs Claude Code headless and streams its output into the panel.
- Every tool call that changes your library goes through the app first, so it can show a preview card and wait for you.
- Quick browsing (Notes and Organize tabs) calls `bearcli` directly, without AI.
- The [`bear-notes` skill](skills/bear-notes/SKILL.md) teaches Claude Bear's Markdown, search syntax and safe editing rules. You can also use it in Claude Code on its own.

## Safety and privacy

- **Approval policy** (Settings): Read only, Ask before changes (the default), Auto-approve edits, or Full auto.
- **Privacy scope**: "Only tags" / "Exclude tags" limits which notes the agent can see. Bear's MCP server enforces it.
- Locked notes are never readable. Overwrites use Bear's hash guard, so a note that changed in the meantime isn't clobbered.
- **What leaves your Mac**: the notes and files the agent reads in a conversation are sent to Anthropic through your Claude Code login, as with any Claude Code session. Nothing is sent anywhere else. Browsing in the Notes and Organize tabs stays local.
- Chat history and settings live in `~/Library/Application Support/BearAgent`. Uploads are staged in `…/BearAgent/staging` and removed after 3 days. Max 100 MB per file, and images are downscaled to 1568 px before they're sent.

## Project layout

```
BearAgent/                     SwiftUI app (Swift package)
  Sources/BearAgent/App         app delegate, menu bar, hotkey, panel and floating-button windows
  Sources/BearAgent/Services    bearcli wrapper, Claude Code agent (stream-json), media, attach_file MCP server, settings
  Sources/BearAgent/Views       Agent, Capture, Notes, Organize, Settings, Markdown renderer
  Support/make-icon.swift       draws the app icon at build time
skills/bear-notes/SKILL.md     the agent skill (copied to ~/.claude/skills by setup)
scripts/                       setup-claude.sh, build-app.sh
docs/PLAN.md                   research notes and design plan
docs/video/                    source of the explainer video (explainroo script + scenes)
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). To report a security problem, see [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE)

---

<sub>Bear Agent is an unofficial, community project. It is not affiliated with or endorsed by Shiny Frog. Bear is a trademark of Shiny Frog Ltd. Claude and Claude Code are trademarks of Anthropic.</sub>

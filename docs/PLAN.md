# Bear Agent — plan

An AI note-taking panel for Bear on macOS, toggled from a menu-bar widget, a floating
desktop orb, a global hotkey or a URL (`bearagent://toggle`).

## 1. Research summary (Dec 2026)

| Option | Kind | Verdict |
|---|---|---|
| **Official `bearcli` + `bearcli mcp-server`** (ships in Bear.app ≥ 2.8, here 3.0.7) | CLI + stdio MCP, by Shiny Frog | **Chosen.** 25 MCP tools, section addressing, hash-guarded overwrite, readOnly/destructive hints, tag scoping (`--only-tags/--exclude-tags`), JSON output everywhere, no token. |
| zmainen/bear-mcp, johnskish/bear-mcp-server, vasylenko/bear-notes-mcp, maxim-ist/mcp-bear, jakubadamw (Rust), jakeswenson (read-only), ruanodendaal (embeddings), akseyh | Community MCPs | Read SQLite directly, write via x-callback-url. Superseded by the official server. |
| BIRSAx2/bear-cli (Rust), michel-tricot/bearcli (Py), 360ammar/bear-cub (npm), n0sc/bear-cli (Go), cub | Community CLIs | Superseded; michel-tricot's name clashes with the official `bearcli`. |
| Skills: openclaw `bear-notes` (grizzly), laulauland/dotfiles, dstokes/dotfiles, eanair/agent-skills | SKILL.md | All target the old SQLite/x-callback path. We write a new `bear-notes` skill for the official CLI/MCP, borrowing their good rules (no bulk dumps, read before write). |

## 2. Architecture

```
Menu bar item ─┐
Floating orb ──┼─► BearAgent.app (SwiftUI, LSUIElement)
⌥⌘B hotkey ────┤      │
bearagent:// ──┘      ├─ Panel (NSPanel, Liquid Glass): Agent · Capture · Notes · Organize · Settings
                      ├─ BearCLI  ── direct, no-AI ops ──► /Applications/Bear.app/…/bearcli (JSON)
                      └─ ClaudeAgent ── `claude -p` stream-json (persistent process per chat)
                                          ├─ --mcp-config → bearcli mcp-server [scope tags]
                                          ├─ workspace/.claude/skills/bear-notes/SKILL.md + CLAUDE.md
                                          └─ permission prompts answered by the panel (approve/deny cards)
```

* Uses the user's existing Claude Code login (no API key handling).
* Agent workspace: `~/Library/Application Support/BearAgent/workspace`, loaded with
  `--setting-sources project` so global hooks/plugins don't slow it down.

## 3. Features

**Agent tab** – streaming chat, markdown rendering, tool-call cards (what was read/changed, with
“Open in Bear”), approve/deny cards for writes (red for destructive), quick-action chips,
slash commands (`/daily /meeting /summarize /organize /todos /weekly /tag /find`), context chips
(attach current Bear selection or a note), model picker, stop, conversation history with resume,
cost/latency footer, optional web research (WebSearch/WebFetch).

**Capture tab** – fast markdown editor, templates (meeting, idea, journal, todo, book, research),
tag field with autocomplete, save directly to Bear, append to today’s daily note,
“AI polish & save”, append to an existing note, autosaved draft.

**Notes tab** – Bear-syntax search, smart filters (Today, Todos, Pinned, Untagged, Archive, Trash),
tag filter, live preview, pin/archive/trash/restore/open, per-note AI actions
(summarize, extract tasks, suggest tags, rewrite, continue writing, ask about note).

**Organize tab** – tag tree with counts, rename/merge/delete, inbox of untagged notes,
open-todo dashboard, one-click AI workflows (auto-tag inbox, tag cleanup, find duplicates,
weekly review, build an index note).

**Settings** – hotkey, model, approval policy (read-only / ask / auto-edit / full-auto),
scope tags, web research, orb visibility, panel position, launch at login, daily-note format.

## 4. Setup also done for Claude Code itself
* `bearcli` symlinked into `~/.local/bin`.
* Bear MCP registered user-wide: `claude mcp add -s user bear -- bearcli mcp-server`.
* `bear-notes` skill installed into `~/.claude/skills/`.

## 5. Later / optional
* Native WidgetKit desktop widget (needs an Xcode project + signing team); `bearagent://` URLs already
  let Shortcuts, Raycast, Stream Deck or a Shortcuts widget trigger the panel.
* Voice capture (Speech framework), scheduled daily digests.

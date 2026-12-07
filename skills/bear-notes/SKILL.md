---
name: bear-notes
description: Read, write, search and organize notes in the Bear app (macOS) through Bear's official MCP server (mcp__bear__* tools) or the bundled `bearcli` command. Use whenever the user mentions Bear, their notes, a daily note or journal, meeting notes, capturing an idea, tagging or organizing notes, note todos, or asks to summarize, find, rewrite, merge or clean up notes.
---

# Bear notes

Bear is a Markdown notes app. It stores notes in a local SQLite database and syncs through iCloud
(CloudKit). Since Bear 2.8, Bear ships an official CLI and MCP server:

- MCP: `mcp__bear__*` tools (preferred when available)
- CLI: `/Applications/Bear.app/Contents/MacOS/bearcli` (also on PATH as `bearcli`). Run
  `bearcli help <command>` for exact flags. Add `--format json` to any read.

Everything runs locally. Encrypted (locked) notes are listed but cannot be read or changed.

## Tool map

| Goal | MCP tool | CLI |
|---|---|---|
| Search with Bear syntax | `search_notes` | `bearcli search "<q>" --format json` |
| List by tag/location | `list_notes` | `bearcli list --tag work -n 20` |
| Note metadata | `get_note` | `bearcli show <id> --fields all` |
| Read content | `read_note_content` (optionally `address`) | `bearcli cat <id> [--section "## X"]` |
| Section map | `read_note_outline` | `bearcli outline <id>` |
| Find text in one note | `search_in_note` | `bearcli search-in <id> --string "x"` |
| Create | `create_note` (`title`, `content`, `tags`, `ifNotExists`) | `bearcli create "T" -c "…" --tags a,b` |
| Add text | `append_to_note` (`position`, `address`) | `bearcli append <id> -c "…" [--section]` |
| Targeted edit | `edit_note` (`edits[]` find/replace/insert/delete) | `bearcli edit <id> --find … --replace …` |
| Replace note/section | `overwrite_note` (needs `baseHash` from a read) | `bearcli overwrite <id> --base <hash>` |
| Tags | `list_tags`, `add_tags`, `remove_tags`, `rename_tag`, `delete_tag` | `bearcli tags …` |
| Pins | `list_pins`, `add_pins`, `remove_pins` | `bearcli pin …` |
| Archive / trash / restore | `archive_note`, `trash_note`, `restore_note` | `bearcli archive|trash|restore <id>` |
| Attachments | `list_attachments`, `add_attachment_from_url`, `delete_attachment` | `bearcli attachments …` |
| Open in Bear UI | `app_open_note` | `bearcli app open <id>` |
| What the user selected in Bear | `app_get_selection` | `bearcli app get-selection` |

## Search syntax (search_notes `query`)

`word`, `"exact phrase"`, `a or b`, `-exclude`, `#tag` (with children), `!#tag` (exact),
`#*/tag` (subtags), `@today`, `@yesterday`, `@last7days`, `@date(2026-12-01)`, `@date(>2026-11-01)`,
`@ctoday`, `@created7days`, `@todo` (open tasks), `@done`, `@task`, `@tagged`, `@untagged`,
`@title` (match titles only), `@pinned`, `@images`, `@files`, `@attachments`, `@code`,
`@locked`, `@empty`, `@untitled`, `@wikilinks`, `@backlinks`, `@ocr`. Combine freely:
`"@last7days @todo #work"`.

## Bear Markdown

CommonMark plus: `==highlight==`, `==🟢colored==` (🔴🔵🟢🟡🟣), `~underline~`, `~~strike~~`,
`#tag`, `#multi word tag#`, `#nested/tag`, `[[Note Title]]` and `[[Title|alias]]` wikilinks,
`- [ ]` / `- [x]` tasks, GFM tables (pipes at both ends), callouts `> [!NOTE]` (TIP, IMPORTANT,
WARNING, CAUTION), `$math$`, `$$ … $$`, YAML front matter on line 1. No setext headings, no
indented code blocks, no lazy continuation lines. Don't hard-wrap paragraphs: Bear soft-wraps.

## Rules

1. **Don't dump the library.** Search narrowly and use `limit`. Read only the notes you need.
2. **Read before you change.** Read a note (or the section) first. `overwrite_note` needs the
   `baseHash` from that read. If the hash is stale, re-read; don't retry blindly.
3. **Make the smallest change.** Prefer `append_to_note` → `edit_note` → section `overwrite_note`
   (`address`) → whole-note overwrite. A whole-note overwrite must keep the `# Title`, the tags
   and every attachment link, or they are lost.
4. **Tags go in `tags`,** not as hashtags pasted into the body, unless the user asks for inline tags.
   Use lowercase nested tags (`work/meetings`, `journal/daily`). Reuse existing tags from
   `list_tags` before inventing new ones.
5. **Destructive actions need an explicit request.** Trash, archive, delete_tag, rename_tag
   with `force` (merge), removing attachments: only when the user asked. Never empty or bulk-trash.
6. **Avoid duplicates.** Use `ifNotExists: true` for well-known titles (daily notes, indexes).
7. **Link notes** with `[[Title]]` when you reference another note.
8. **Report back** with each note's title and id, so the user can open it.

## Note conventions

- Title: one `# H1` line (pass it as `title`; Bear writes it). Short and specific.
- Daily note: title `Daily — YYYY-MM-DD`, tag `journal/daily`, sections `## Log`, `## Tasks`,
  `## Notes`. Append timestamped bullets `- HH:MM text` to `## Log`.
- Meeting note: `## Attendees`, `## Agenda`, `## Notes`, `## Decisions`, `## Action items`
  (tasks with owners), tag `meetings`.
- Summaries: a TL;DR callout `> [!NOTE]` at the top, then sections.
- Action items are always `- [ ]` tasks so they show up in `@todo`.

## Workflows

- **Capture**: create a note with a clear title, structure the content, suggest 1–3 existing tags.
- **Daily log**: `create_note` with `ifNotExists: true` for today's daily note, then
  `append_to_note` with `address: "## Log"`.
- **Summarize / ask about notes**: `search_notes` → `read_note_content` for the top hits →
  answer with citations by note title. Offer to save the answer as a new note.
- **Organize the inbox**: `search_notes "@untagged"` (limit 20) → read titles/first lines →
  propose tags in a table → apply with `add_tags` after the user agrees (or when told to go ahead).
- **Tag cleanup**: `list_tags` → find near-duplicates (case, plural, spelling) → propose
  `rename_tag` merges → apply only after confirmation.
- **Todos review**: `search_notes "@todo"` → read the open `- [ ]` lines → group by note/project.
- **Weekly review**: `search_notes "@last7days"` → summarize themes, decisions, open tasks →
  create `Weekly review — YYYY-Www` tagged `journal/weekly`, linking source notes with `[[…]]`.
- **Refactor a long note**: `read_note_outline` → edit section by section with `address`.

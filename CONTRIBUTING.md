# Contributing to Bear Agent

Thanks for helping out. Bug reports, ideas and pull requests are all welcome.

## Set up

1. Install the [requirements](README.md#requirements): macOS 26, Bear 2.8+, Claude Code, Xcode command line tools.
2. Clone the repo and run `./scripts/setup-claude.sh` once.
3. Build and run with `./scripts/build-app.sh --open`. For a quick compile check, run `swift build` in `BearAgent/`.

## Guidelines

- Keep pull requests small and focused on one change. Describe what you changed and how you tested it.
- Match the existing style: SwiftUI views in `Views/`, process and data code in `Services/`.
- Anything that changes the user's notes must go through the approval flow in `ClaudeAgent.swift`.
  Don't add tools that write to Bear without a preview.
- Use Bear's official `bearcli` / MCP server. Don't read or write Bear's SQLite database directly.
- Never commit real note content, screenshots of private notes, API keys or tokens.
- If you change the `bear-notes` skill, run `./scripts/setup-claude.sh` again to copy it into `~/.claude/skills`.

## Reporting bugs

Open an issue with the bug template. Include your macOS, Bear and Claude Code versions (`claude --version`),
the steps to reproduce, and what you expected. Remove any private note content from logs first.

## The explainer video

The video in the README is built with [explainroo](https://www.npmjs.com/package/explainroo) from the sources in
`docs/video/` (`script.md` for the narration, `scenes.js` for the visuals). To rebuild it:

```sh
npx --yes explainroo voice docs/video
npx --yes explainroo render docs/video
```

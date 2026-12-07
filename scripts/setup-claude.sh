#!/bin/zsh
# Wires Bear's official CLI + MCP server and the bear-notes skill into Claude Code.
set -euo pipefail
ROOT="${0:A:h:h}"
BEARCLI=/Applications/Bear.app/Contents/MacOS/bearcli
[[ -x $BEARCLI ]] || { echo "Bear ≥ 2.8 not found at /Applications/Bear.app"; exit 1; }

mkdir -p ~/.local/bin ~/.claude/skills
ln -sf "$BEARCLI" ~/.local/bin/bearcli
echo "✓ bearcli → ~/.local/bin/bearcli ($($BEARCLI --version))"

# Copy (not symlink): a link into ~/Documents makes macOS ask every app that reads skills for Documents access.
rm -rf ~/.claude/skills/bear-notes && cp -R "$ROOT/skills/bear-notes" ~/.claude/skills/bear-notes
echo "✓ skill bear-notes copied to ~/.claude/skills/bear-notes (re-run after editing skills/)"

if claude mcp get bear >/dev/null 2>&1; then
  echo "✓ MCP server 'bear' already registered"
else
  claude mcp add --scope user bear -- "$BEARCLI" mcp-server
  echo "✓ MCP server 'bear' registered (user scope)"
fi

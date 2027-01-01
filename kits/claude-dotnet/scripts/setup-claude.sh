#!/bin/bash
# Claude Code settings: the kit's status line, and Opus as the default model.
# The workload writes settings.json in its own install hook, which runs before
# this one. A model chosen with `--kit-arg model=...` is already there and kept.
set -euo pipefail

settings="$HOME/.claude/settings.json"
[ -s "$settings" ] || echo '{}' > "$settings"
updated=$(jq '.statusLine = {
  type: "command",
  command: "/opt/claude-dotnet/statusline.sh",
  refreshInterval: 60
} | .model //= "opus"' "$settings")
printf '%s\n' "$updated" > "$settings"

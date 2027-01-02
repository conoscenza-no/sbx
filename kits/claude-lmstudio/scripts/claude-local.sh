#!/bin/bash
# Start Claude Code on the local model. Takes the same arguments as `claude`.
set -euo pipefail

export CLAUDE_CONFIG_DIR="$HOME/.claude-local"
url=$(jq -r .env.ANTHROPIC_BASE_URL "$CLAUDE_CONFIG_DIR/settings.json")
token=$(jq -r .env.ANTHROPIC_AUTH_TOKEN "$CLAUDE_CONFIG_DIR/settings.json")

if ! curl -fsS -m 5 -o /dev/null -H "Authorization: Bearer $token" "$url/v1/models"; then
  echo "LM Studio is not responding at $url. On the host, run: lms server start" >&2
  exit 1
fi
exec claude "$@"

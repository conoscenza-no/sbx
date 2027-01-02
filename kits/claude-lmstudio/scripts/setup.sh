#!/bin/bash
# Create ~/.claude-local, a Claude config folder that uses LM Studio. With
# --default=true, point the normal ~/.claude at LM Studio as well.
# Can be run again to change the model or context length.
# Usage: setup.sh --model=<id> --context=<tokens> [--port=1234] [--default=true|false]
set -euo pipefail

model="" context="" port=1234 default=false
for arg in "$@"; do
  case "$arg" in
    --model=*) model=${arg#*=} ;;
    --context=*) context=${arg#*=} ;;
    --port=*) port=${arg#*=} ;;
    --default=true | --default=false) default=${arg#*=} ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done
[[ -n $model && $context =~ ^[0-9]+$ && $port =~ ^[0-9]+$ ]] \
  || { echo "usage: setup.sh --model=<id> --context=<tokens> [--port=1234] [--default=true|false]" >&2; exit 2; }

# Claude Code's own prompt and tools take about 20K.
(( context >= 32768 )) || { echo "the context length must be at least 32768" >&2; exit 2; }
# Claude Code sets room aside for the longest reply. Its default doesn't fit in
# a small context ("Prompt is too long").
output=$(( context / 4 < 32000 ? context / 4 : 32000 ))

main="$HOME/.claude"
local_dir="$HOME/.claude-local"
mkdir -p "$main" "$local_dir"
[ -s "$main/settings.json" ] || echo '{}' > "$main/settings.json"

# Start from the normal settings and first-run state, so permissions, hooks,
# the status line and MCP servers are the same.
[ -s "$local_dir/settings.json" ] || cp "$main/settings.json" "$local_dir/settings.json"
if [ ! -e "$local_dir/.claude.json" ] && [ -e "$HOME/.claude.json" ]; then
  cp "$HOME/.claude.json" "$local_dir/.claude.json"
fi
# Share instructions and skills. They may be written later; that's fine.
for name in CLAUDE.md kits-agent-context skills; do
  [ -e "$local_dir/$name" ] || ln -sfn "$main/$name" "$local_dir/$name"
done

use_lmstudio() { # <settings file>
  local updated
  # Every model alias is mapped, so background tasks and subagents stay local.
  # Without the context length, Claude Code assumes 1M for unknown models.
  # LM Studio ignores the token unless it is set to require one.
  updated=$(jq --arg model "$model" --arg context "$context" \
    --arg output "$output" \
    --arg url "http://host.docker.internal:$port" '
    del(.apiKeyHelper)
    | .model = $model
    | .env = ((.env // {}) + {
        ANTHROPIC_BASE_URL: $url,
        ANTHROPIC_AUTH_TOKEN: (.env.ANTHROPIC_AUTH_TOKEN // "lmstudio"),
        ANTHROPIC_API_KEY: "",
        ANTHROPIC_DEFAULT_HAIKU_MODEL: $model,
        ANTHROPIC_DEFAULT_SONNET_MODEL: $model,
        ANTHROPIC_DEFAULT_OPUS_MODEL: $model,
        CLAUDE_CODE_SUBAGENT_MODEL: $model,
        CLAUDE_CODE_MAX_CONTEXT_TOKENS: $context,
        CLAUDE_CODE_MAX_OUTPUT_TOKENS: $output,
        CLAUDE_CODE_ATTRIBUTION_HEADER: "0",
        CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC: "1"
      })' "$1")
  printf '%s\n' "$updated" > "$1"
}

use_lmstudio "$local_dir/settings.json"
if [ "$default" = true ]; then
  use_lmstudio "$main/settings.json"
fi

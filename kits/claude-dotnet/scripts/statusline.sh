#!/bin/bash
# Status line modeled on the oh-my-posh "tonybaloney" theme used in ~/.zshrc

input=$(cat)

# The Claude workload's own status line prints nothing but feeds the Docker
# Sandboxes desktop app. Keep doing that, without delaying this one.
if [ -x /usr/local/bin/sbx-claude-hook ]; then
  printf '%s' "$input" | /usr/local/bin/sbx-claude-hook claude-status >/dev/null 2>&1 &
fi
dir=$(printf '%s' "$input" | jq -r '.workspace.current_dir // .cwd // empty')
[ -n "$dir" ] || dir=$PWD

# Nerd Font glyphs as UTF-8 bytes (macOS bash 3.2 has no \u escapes)
lead=$'\xee\x82\xb6'
sep=$'\xee\x82\xb0'
folder_icon=$'\xee\x97\xbf'
stash_icon=$'\xee\xad\x8b'
python_icon=$'\xee\x88\xb5'
root_icon=$'\xef\x83\xa7'
branch_icon=$'\xee\x82\xa0'
commit_icon=$'\xef\x90\x97'

# Theme colors: #18354c and #ffc107
dark_bg=$'\033[48;2;24;53;76m'
dark_fg=$'\033[38;2;24;53;76m'
gold_bg=$'\033[48;2;255;193;7m'
gold_fg=$'\033[38;2;255;193;7m'
reset=$'\033[0m'

# Path (folder style)
if [ "$dir" = "$HOME" ]; then
  folder="~"
else
  folder=$(basename "$dir")
fi
out="${dark_fg}${lead}${dark_bg}${gold_fg} ${folder_icon} ${folder} "

# Git (read-only commands, no optional locks)
g() { git --no-optional-locks -C "$dir" "$@" 2>/dev/null; }

if [ "$(g rev-parse --is-inside-work-tree)" = "true" ]; then
  if branch=$(g symbolic-ref --quiet --short HEAD); then
    head="${branch_icon} ${branch}"
  else
    head="${commit_icon} $(g rev-parse --short HEAD)"
  fi

  upstream=""
  remote=$(g rev-parse --abbrev-ref '@{upstream}') && remote=${remote%%/*}
  url=$(g remote get-url "${remote:-origin}")
  case "$url" in
    "") ;;
    *github*) upstream=$'\xef\x90\x88 ' ;;
    *gitlab*) upstream=$'\xef\x8a\x96 ' ;;
    *bitbucket*) upstream=$'\xef\x85\xb1 ' ;;
    *dev.azure*|*visualstudio*) upstream=$'\xee\xaf\xa8 ' ;;
    *) upstream=$'\xee\x97\xbb ' ;;
  esac

  stash=$(g rev-list --walk-reflogs --count refs/stash)
  stash_text=""
  [ "${stash:-0}" -gt 0 ] && stash_text=" ${stash_icon} ${stash}"

  out="${out}${sep} ${upstream}${head}${stash_text} "
fi

last_fg=$dark_fg

# Python (only in Python folders or with an active virtualenv)
is_python=""
[ -n "$VIRTUAL_ENV" ] && is_python=1
for f in "$dir"/*.py "$dir"/*.ipynb "$dir"/pyproject.toml "$dir"/requirements.txt "$dir"/Pipfile "$dir"/.python-version; do
  [ -e "$f" ] && { is_python=1; break; }
done

if [ -n "$is_python" ]; then
  version=$( (cd "$dir" && { python3 --version || python --version; }) 2>/dev/null | awk '{print $2}')
  venv=""
  [ -n "$VIRTUAL_ENV" ] && venv="$(basename "$VIRTUAL_ENV") "
  out="${out}${gold_bg}${last_fg}${sep}${dark_fg} ${python_icon} ${venv}${version} "
  last_fg=$gold_fg
fi

# Root
if [ "$(id -u)" -eq 0 ]; then
  out="${out}${gold_bg}${last_fg}${sep}${dark_fg} ${root_icon} "
  last_fg=$gold_fg
fi

printf '%s\n' "${out}${reset}${last_fg}${sep}${reset}"

# Second line: model, then usage bars for context, session (5h) and week.
# Usage limits are only sent for Claude subscriptions, after the first reply;
# a bar without data is left out.
green_fg=$'\033[38;2;80;180;100m'
red_fg=$'\033[38;2;230;80;80m'
dim_fg=$'\033[38;2;120;130;140m'

bar() { # <label> <percent used>
  [ -n "$2" ] || return 0
  local pct=$2 width=10 filled color full="" empty="" i
  [ "$pct" -gt 100 ] && pct=100
  filled=$(( (pct * width + 50) / 100 ))
  if [ "$pct" -ge 80 ]; then color=$red_fg
  elif [ "$pct" -ge 50 ]; then color=$gold_fg
  else color=$green_fg; fi
  for ((i = 0; i < width; i++)); do
    if [ "$i" -lt "$filled" ]; then full="${full}█"; else empty="${empty}░"; fi
  done
  printf '  %s %s%s%s%s%s %s%%' "$1" "$color" "$full" "$dim_fg" "$empty" "$reset" "$2"
}

time_left() { # <epoch seconds>, shown as 3d11h, 1h59m or 12m
  [ -n "$1" ] || return 0
  local left=$(( $1 - $(date +%s) )) text
  [ "$left" -gt 0 ] || return 0
  if [ "$left" -ge 86400 ]; then text="$((left / 86400))d$((left % 86400 / 3600))h"
  elif [ "$left" -ge 3600 ]; then text="$((left / 3600))h$((left % 3600 / 60))m"
  elif [ "$left" -ge 60 ]; then text="$((left / 60))m"
  else text="<1m"; fi
  printf ' %s(%s)%s' "$dim_fg" "$text" "$reset"
}

{
  IFS= read -r model
  IFS= read -r ctx
  IFS= read -r session
  IFS= read -r week
  IFS= read -r session_reset
  IFS= read -r week_reset
} < <(printf '%s' "$input" | jq -r '
  def pct: if type == "number" then round else "" end;
  (.model.display_name // ""),
  (.context_window.used_percentage | pct),
  (.rate_limits.five_hour.used_percentage | pct),
  (.rate_limits.seven_day.used_percentage | pct),
  (.rate_limits.five_hour.resets_at | pct),
  (.rate_limits.seven_day.resets_at | pct)')

printf ' %s%s%s' "$gold_fg" "$model" "$reset"
bar context "$ctx"
bar session "$session"
time_left "$session_reset"
bar week "$week"
time_left "$week_reset"

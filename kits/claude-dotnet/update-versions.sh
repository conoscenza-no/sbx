#!/usr/bin/env bash
# Move the pinned defaults in claude-dotnet.yaml to the latest stable releases.
# Needs curl and jq. Set GITHUB_TOKEN if GitHub rate-limits you.
set -euo pipefail
cd "$(dirname "$0")"
kit=claude-dotnet.yaml

github_latest() {
  curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
    "https://api.github.com/repos/$1/releases/latest" | jq -r .tag_name
}
npm_latest() { curl -fsSL "https://registry.npmjs.org/$1/latest" | jq -r .version; }

set_version() {
  local arg=$1 new=$2 old
  [[ $new =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "$arg: unexpected version '$new'" >&2; exit 1; }
  old=$(awk -v a="  $arg:" '$0==a{f=1;next} f&&/default:/{gsub(/[" ]|default:/,"");print;exit}' "$kit")
  [[ -n $old ]] || { echo "$arg: not found in $kit" >&2; exit 1; }
  if [[ $old == "$new" ]]; then
    printf '%-22s %s (current)\n' "$arg" "$old"
    return
  fi
  awk -v a="  $arg:" -v n="$new" \
    '$0==a{f=1} f&&/default:/{sub(/"[^"]*"/,"\"" n "\"");f=0} {print}' "$kit" > "$kit.tmp"
  mv "$kit.tmp" "$kit"
  printf '%-22s %s -> %s\n' "$arg" "$old" "$new"
}

# Assign first: a failed lookup then stops the script.
# Skips preview and release-candidate channels.
releases=$(curl -fsSL https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json)
newest() { # <field> <extra filter>
  jq -r "[.\"releases-index\"[] | select((.\"support-phase\"==\"active\" or .\"support-phase\"==\"maintenance\") and $2)]
         | max_by(.\"channel-version\" | split(\".\") | map(tonumber)) | .\"$1\"" <<<"$releases"
}
dotnet=$(newest latest-sdk true)
dotnet_lts=$(newest latest-release '."release-type"=="lts"')
aspire=$(github_latest microsoft/aspire)
azure=$(github_latest Azure/azure-cli)
gh=$(github_latest cli/cli)
node=$(curl -fsSL https://nodejs.org/dist/index.json | jq -r '[.[] | select(.lts)][0].version')
playwright=$(npm_latest playwright)
playwright_cli=$(npm_latest @playwright/cli)

set_version dotnetSdkVersion "$dotnet"
set_version dotnetLtsRuntimeVersion "$dotnet_lts"
set_version aspireVersion "${aspire#v}"
set_version azureCliVersion "${azure#azure-cli-}"
set_version ghVersion "${gh#v}"
set_version nodeVersion "${node#v}"
set_version playwrightVersion "$playwright"
set_version playwrightCliVersion "$playwright_cli"

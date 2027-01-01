#!/usr/bin/env bash
# Move the pinned T3 Code version in t3-server.yaml, and its hashes in
# SHA256SUMS, to the latest stable release. Needs curl and jq. Set GITHUB_TOKEN
# if GitHub rate-limits you.
set -euo pipefail
cd "$(dirname "$0")"
kit=t3-server.yaml

new=$(curl -fsSL ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \
  https://api.github.com/repos/pingdotgg/t3code/releases/latest | jq -r .tag_name)
new=${new#v}
[[ $new =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "unexpected version '$new'" >&2; exit 1; }
old=$(awk '/^  t3Version:/{f=1;next} f&&/default:/{gsub(/[" ]|default:/,"");print;exit}' "$kit")
[[ -n $old ]] || { echo "t3Version not found in $kit" >&2; exit 1; }
if [[ $old == "$new" ]]; then
  echo "t3Version $old (current)"
  exit
fi
sums=$(curl -fsSL "https://github.com/pingdotgg/t3code/releases/download/v$new/SHA256SUMS")
for arch in arm64 x64; do
  file="t3-$new-linux-$arch.tar.gz"
  awk -v f="$file" '{sub(/^\*/,"",$2)} $2==f && $1~/^[0-9a-f]+$/ && length($1)==64 {print $1 "  " f; n++} END{exit n!=1}' \
    <<<"$sums" || { echo "no hash for $file in the release" >&2; exit 1; }
done > SHA256SUMS.tmp
awk -v n="$new" '/^  t3Version:/{f=1} f&&/default:/{sub(/"[^"]*"/,"\"" n "\"");f=0} {print}' \
  "$kit" > "$kit.tmp"
mv "$kit.tmp" "$kit"
mv SHA256SUMS.tmp SHA256SUMS
echo "t3Version $old -> $new"

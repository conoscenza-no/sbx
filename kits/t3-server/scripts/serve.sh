#!/bin/bash
# Run the T3 Code server, restarting it if it crashes. Started on every boot.
set -uo pipefail

export HOME="${HOME:-/home/agent}"
export T3CODE_TELEMETRY_ENABLED=false

mkdir -p "$HOME/.t3"
# The server prints a pairing token, so keep the log private and start it
# afresh on each boot.
umask 077
exec >"$HOME/.t3/server.log" 2>&1
umask 022

workspace="${WORKSPACE_DIR:-$HOME/workspace}"
cd "$workspace" || exit 1

while :; do
  # All interfaces: published ports don't arrive on the sandbox's loopback.
  # Not `t3 serve`: it ignores the flag that adds the workspace as a project.
  t3 --no-browser --auto-bootstrap-project-from-cwd \
    --host 0.0.0.0 --port 3773 "$workspace"
  echo "t3 exited with status $?; restarting in 3 seconds"
  sleep 3
done

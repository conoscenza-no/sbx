#!/bin/bash
# Print a one-time link that signs a browser on the host in to the server.
# `t3 pair` would print the sandbox's own address, which the host can't reach.
# Usage: t3-pair [host port, default 3773]
set -euo pipefail
# T3 reads this as a single directory and prints a harmless warning.
unset SSL_CERT_DIR

port="${1:-3773}"
[[ $port =~ ^[0-9]+$ ]] || { echo "usage: t3-pair [host port]" >&2; exit 2; }

for _ in {1..60}; do
  if curl -fsS --noproxy '*' -o /dev/null http://127.0.0.1:3773/.well-known/t3/environment 2>/dev/null; then
    exec t3 auth pairing create --ttl 15m --label "t3-pair" --base-url "http://localhost:$port"
  fi
  sleep 1
done
echo "The T3 Code server is not responding. See ~/.t3/server.log" >&2
exit 1

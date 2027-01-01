#!/bin/bash
# Chromium ignores the system CA bundle and reads a per-user NSS database.
# Add the sandbox proxy's CA and the ASP.NET Core development certificate.
# Never fails sandbox creation: without trust only HTTPS pages are affected.
set -uo pipefail

export HOME="${HOME:-/home/agent}"
proxy_ca=/usr/local/share/ca-certificates/proxy-ca.crt
nssdb="$HOME/.pki/nssdb"

mkdir -p "$nssdb"
[ -f "$nssdb/cert9.db" ] || certutil -d "sql:$nssdb" -N --empty-password

if [ -f "$proxy_ca" ]; then
  certutil -d "sql:$nssdb" -D -n sandbox-proxy-ca 2>/dev/null
  certutil -d "sql:$nssdb" -A -t "C,," -n sandbox-proxy-ca -i "$proxy_ca" \
    || echo "warning: could not trust the sandbox proxy CA" >&2
fi

if ! dotnet dev-certs https --check --trust >/dev/null 2>&1; then
  dotnet dev-certs https --trust \
    || echo "warning: could not fully trust the .NET development certificate" >&2
fi
exit 0

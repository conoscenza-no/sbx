# syntax=docker/dockerfile:1
FROM scratch
COPY --chmod=0755 scripts/setup.sh /opt/claude-lmstudio/setup.sh
COPY --chmod=0755 scripts/claude-local.sh /usr/local/bin/claude-local

# syntax=docker/dockerfile:1
# The `verify` stage starts the server on the real Claude workload, so a
# broken release fails the build.

ARG WORKLOAD=docker.io/sbx/claude:latest

FROM debian:trixie-slim AS fetch
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
SHELL ["/bin/bash", "-euxo", "pipefail", "-c"]
WORKDIR /dl
ARG TARGETARCH
ARG T3_VERSION
# Checked against hashes kept in this repository, so a release that is replaced
# later fails the build.
COPY SHA256SUMS ./
RUN case "$TARGETARCH" in amd64) a=x64 ;; arm64) a=arm64 ;; *) exit 1 ;; esac; \
    file="t3-${T3_VERSION}-linux-${a}.tar.gz"; \
    base="https://github.com/pingdotgg/t3code/releases/download/v${T3_VERSION}"; \
    curl -fsSLO "$base/$file"; \
    sum="$(grep -F "  $file" SHA256SUMS)" || { echo "no hash for $file in SHA256SUMS" >&2; exit 1; }; \
    sha256sum -c - <<<"$sum"; \
    mkdir -p /out/opt/t3 /out/usr/local/bin; \
    tar -xzf "$file" -C /out/opt/t3 --strip-components=1 --no-same-owner; \
    ln -s /opt/t3/t3 /out/usr/local/bin/t3; \
    ln -s /opt/t3-server/t3-pair.sh /out/usr/local/bin/t3-pair

FROM scratch AS overlay
COPY --from=fetch /out /
COPY --chmod=0755 scripts/ /opt/t3-server/

FROM ${WORKLOAD} AS verify
COPY --from=overlay / /
ARG T3_VERSION
ENV BASH_ENV=
USER agent
SHELL ["/bin/bash", "-euxo", "pipefail", "-c"]
RUN t3 --version | grep -F "$T3_VERSION"; \
    /opt/t3-server/serve.sh & \
    t3-pair | grep -F 'http://localhost:3773/pair#token='; \
    curl -fsS http://127.0.0.1:3773/ | grep -qi '<html'; \
    touch /tmp/ok

# FROM scratch, not FROM overlay: a mixin ships only what its last stage adds
# to the image it starts from.
FROM scratch
COPY --from=overlay / /
# Only here to make the build depend on `verify`.
COPY --from=verify --chown=0:0 /tmp/ok /opt/t3-server/verified

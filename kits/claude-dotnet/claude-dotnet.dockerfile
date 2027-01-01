# syntax=docker/dockerfile:1
# Each tool is staged under /out in its own (parallel) stage. The `verify`
# stage lays the result over the real Claude workload and runs every tool, so
# a broken overlay fails the build.

ARG WORKLOAD=docker.io/sbx/claude:latest

FROM debian:trixie-slim AS fetch
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl jq xz-utils \
 && rm -rf /var/lib/apt/lists/*
SHELL ["/bin/bash", "-euxo", "pipefail", "-c"]
WORKDIR /dl
ARG TARGETARCH

# --- .NET SDK and LTS runtime, checked against the hashes in Microsoft's release metadata
FROM fetch AS dotnet
ARG DOTNET_SDK_VERSION
RUN case "$TARGETARCH" in amd64) rid=linux-x64 ;; arm64) rid=linux-arm64 ;; *) exit 1 ;; esac; \
    channel="${DOTNET_SDK_VERSION%.*}"; \
    curl -fsSL "https://builds.dotnet.microsoft.com/dotnet/release-metadata/${channel}/releases.json" -o r.json; \
    file="$(jq -ce --arg v "$DOTNET_SDK_VERSION" --arg r "$rid" \
      '[.releases[].sdks[] | select(.version==$v) | .files[] | select(.rid==$r and (.name|endswith(".tar.gz")))][0]' r.json)"; \
    curl -fsSL "$(jq -r .url <<<"$file")" -o sdk.tgz; \
    echo "$(jq -r .hash <<<"$file")  sdk.tgz" | sha512sum -c -; \
    mkdir -p /out/opt/dotnet /out/usr/local/bin; \
    tar -xzf sdk.tgz -C /out/opt/dotnet --no-same-owner; \
    ln -s /opt/dotnet/dotnet /out/usr/local/bin/dotnet
ARG DOTNET_LTS_RUNTIME_VERSION
# Extracted without the muxer, which must stay the newest one.
RUN case "$TARGETARCH" in amd64) rid=linux-x64 ;; arm64) rid=linux-arm64 ;; *) exit 1 ;; esac; \
    channel="${DOTNET_LTS_RUNTIME_VERSION%.*}"; \
    curl -fsSL "https://builds.dotnet.microsoft.com/dotnet/release-metadata/${channel}/releases.json" -o lts.json; \
    file="$(jq -ce --arg v "$DOTNET_LTS_RUNTIME_VERSION" --arg r "$rid" \
      '[.releases[] | select(."release-version"==$v) | ."aspnetcore-runtime".files[] | select(.rid==$r and (.name|test("^aspnetcore-runtime-linux-[a-z0-9]+\\.tar\\.gz$")))][0]' lts.json)"; \
    curl -fsSL "$(jq -r .url <<<"$file")" -o lts.tgz; \
    echo "$(jq -r .hash <<<"$file")  lts.tgz" | sha512sum -c -; \
    tar -xzf lts.tgz -C /out/opt/dotnet --no-same-owner --skip-old-files
# Agent-owned, so it can add runtimes and workloads.
RUN chown -R 1000:1000 /out/opt/dotnet

# --- Aspire CLI. On first use it unpacks its dashboard and orchestrator into
# the parent of its own folder, so that must be a place the agent can write to.
FROM fetch AS aspire
ARG ASPIRE_VERSION
RUN case "$TARGETARCH" in amd64) rid=linux-x64 ;; arm64) rid=linux-arm64 ;; *) exit 1 ;; esac; \
    base="https://github.com/microsoft/aspire/releases/download/v${ASPIRE_VERSION}/aspire-cli-${rid}-${ASPIRE_VERSION}.tar.gz"; \
    curl -fsSL "$base" -o a.tgz; \
    echo "$(curl -fsSL "$base.sha512" | awk '{print $1}')  a.tgz" | sha512sum -c -; \
    mkdir -p /out/opt/aspire/bin /out/usr/local/bin; \
    tar -xzf a.tgz -C /out/opt/aspire/bin --no-same-owner; \
    ln -s /opt/aspire/bin/aspire /out/usr/local/bin/aspire; \
    chown -R 1000:1000 /out/opt/aspire

# --- GitHub CLI
FROM fetch AS gh
ARG GH_VERSION
RUN name="gh_${GH_VERSION}_linux_${TARGETARCH}"; \
    base="https://github.com/cli/cli/releases/download/v${GH_VERSION}"; \
    curl -fsSLO "$base/$name.tar.gz"; \
    curl -fsSL "$base/gh_${GH_VERSION}_checksums.txt" | grep " $name.tar.gz\$" | sha256sum -c -; \
    mkdir -p /out/usr/local/bin; \
    tar -xzf "$name.tar.gz" -C /out/usr/local/bin --strip-components=2 --no-same-owner "$name/bin/gh"

# --- Azure CLI. Microsoft's package carries its own Python under /opt/az.
# Its launcher finds that Python relative to itself, so it stays in /usr/bin.
# There is no trixie build; bookworm's links against sonames trixie also has.
FROM fetch AS azure
ARG AZURE_CLI_VERSION
RUN repo=https://packages.microsoft.com/repos/azure-cli; \
    curl -fsSL "$repo/dists/bookworm/main/binary-${TARGETARCH}/Packages" -o Packages; \
    read -r path sha < <(awk -v v="${AZURE_CLI_VERSION}-1~bookworm" \
      'BEGIN{RS="";FS="\n"}{d=0;f="";s="";for(i=1;i<=NF;i++){if($i=="Version: " v)d=1;if($i~/^Filename: /)f=substr($i,11);if($i~/^SHA256: /)s=substr($i,9)}if(d){print f,s;exit}}' Packages); \
    curl -fsSL "$repo/$path" -o az.deb; \
    echo "$sha  az.deb" | sha256sum -c -; \
    dpkg-deb -x az.deb x; \
    mkdir -p /out/opt /out/usr/bin; \
    mv x/opt/az /out/opt/az; \
    install -m 0755 x/usr/bin/az /out/usr/bin/az; \
    chown -R 0:0 /out

# --- Node.js
FROM fetch AS node
ARG NODE_VERSION
RUN case "$TARGETARCH" in amd64) a=x64 ;; arm64) a=arm64 ;; *) exit 1 ;; esac; \
    name="node-v${NODE_VERSION}-linux-${a}.tar.xz"; \
    curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/$name"; \
    curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/SHASUMS256.txt" | grep " $name\$" | sha256sum -c -; \
    mkdir -p /out/opt/node /out/usr/local/bin; \
    tar -xJf "$name" -C /out/opt/node --strip-components=1 --no-same-owner; \
    for b in node npm npx; do ln -s "/opt/node/bin/$b" "/out/usr/local/bin/$b"; done

# --- Playwright, Chromium and the system libraries the workload lacks.
# Built on the workload itself: everything apt adds that was not there before
# is copied. dpkg's database is left alone, since a layer would replace it.
FROM ${WORKLOAD} AS browser
USER root
SHELL ["/bin/bash", "-euxo", "pipefail", "-c"]
ENV BASH_ENV= NPM_CONFIG_PREFIX=/opt/node
COPY --from=node /out /
ARG PLAYWRIGHT_VERSION
ARG PLAYWRIGHT_CLI_VERSION
RUN find /usr /etc ! -type d | sort > /tmp/before; \
    apt-get update; \
    apt-get install -y --no-install-recommends libatomic1 libnss3-tools \
      "$(apt-cache pkgnames libicu | grep -E '^libicu[0-9]+$' | sort -V | tail -1)"
RUN npm install --prefix /opt/playwright --no-fund --no-audit --cache /tmp/npm \
      "playwright@${PLAYWRIGHT_VERSION}" "@playwright/cli@${PLAYWRIGHT_CLI_VERSION}"; \
    chown -R 0:0 /opt/playwright
RUN /opt/playwright/node_modules/.bin/playwright install-deps chromium; \
    fc-cache -f; \
    find /usr /etc/fonts ! -type d | sort > /tmp/after; \
    comm -13 /tmp/before /tmp/after \
      | grep -vE '^/usr/(share/(doc|man|info|lintian|bug|locale)|local)/' > /tmp/new; \
    mkdir -p /out; \
    tar -cf - -T /tmp/new | tar -xf - -C /out
RUN PLAYWRIGHT_BROWSERS_PATH=/out/opt/ms-playwright \
      /opt/playwright/node_modules/.bin/playwright install chromium; \
    mkdir -p /out/usr/local/bin /out/opt/claude-dotnet/skills; \
    cp -a /opt/playwright /out/opt/playwright; \
    chrome="$(cd /out && find opt/ms-playwright -path '*chromium-*' -type f -name chrome)"; \
    test -n "$chrome"; \
    ln -s "/$chrome" /out/usr/local/bin/chromium; \
    for b in playwright playwright-cli; do \
      ln -s "/opt/playwright/node_modules/.bin/$b" "/out/usr/local/bin/$b"; done; \
    skill="$(find /opt/playwright/node_modules/@playwright/cli /opt/playwright/node_modules/playwright-core -name SKILL.md -path '*playwright-cli*' | head -1)"; \
    cp -r "$(dirname "$skill")" /out/opt/claude-dotnet/skills/playwright-cli; \
    chown -R 1000:1000 /out/opt/ms-playwright

# --- Everything together
FROM scratch AS overlay
COPY --from=dotnet /out /
COPY --from=aspire /out /
COPY --from=gh /out /
COPY --from=azure /out /
COPY --from=node /out /
COPY --from=browser /out /
COPY --chmod=0755 scripts/ /opt/claude-dotnet/

FROM ${WORKLOAD} AS verify
COPY --from=overlay / /
ENV BASH_ENV= DOTNET_ROOT=/opt/dotnet PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright \
    DOTNET_NOLOGO=1 DOTNET_CLI_TELEMETRY_OPTOUT=1 ASPIRE_CLI_TELEMETRY_OPTOUT=true
USER agent
SHELL ["/bin/bash", "-euxo", "pipefail", "-c"]
ARG DOTNET_SDK_VERSION
ARG DOTNET_LTS_RUNTIME_VERSION
ARG ASPIRE_VERSION
ARG AZURE_CLI_VERSION
ARG GH_VERSION
ARG NODE_VERSION
ARG PLAYWRIGHT_VERSION
ARG PLAYWRIGHT_CLI_VERSION
RUN { echo "dotnet $(dotnet --version)"; \
      dotnet --list-runtimes | awk '{print "runtime", $1, $2}'; \
      echo "aspire $(aspire --version)"; \
      echo "az $(az version --query '"azure-cli"' -o tsv)"; \
      echo "gh $(gh --version | awk 'NR==1{print $3}')"; \
      echo "node $(node --version)"; \
      echo "playwright $(playwright --version)"; \
      echo "playwright-cli $(playwright-cli --version)"; \
      echo "chromium $(chromium --version)"; } | tee /tmp/versions.txt; \
    for v in "dotnet $DOTNET_SDK_VERSION" "Microsoft.AspNetCore.App ${DOTNET_LTS_RUNTIME_VERSION%.*}." "aspire $ASPIRE_VERSION" "az $AZURE_CLI_VERSION" \
             "gh $GH_VERSION" "node v$NODE_VERSION" "playwright Version $PLAYWRIGHT_VERSION"; do \
      grep -qF "$v" /tmp/versions.txt; done; \
    playwright screenshot 'data:text/html,<h1>ok</h1>' /tmp/ok.png; \
    test -s /tmp/ok.png; \
    timeout 60 aspire setup

# FROM scratch, not FROM overlay: a mixin ships only what its last stage adds
# to the image it starts from.
FROM scratch
COPY --from=overlay / /
COPY --from=verify --chown=0:0 /tmp/versions.txt /opt/claude-dotnet/versions.txt
ENV DOTNET_ROOT=/opt/dotnet \
    DOTNET_NOLOGO=1 \
    DOTNET_CLI_TELEMETRY_OPTOUT=1 \
    ASPIRE_CLI_TELEMETRY_OPTOUT=true \
    PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright \
    PLAYWRIGHT_MCP_EXECUTABLE_PATH=/usr/local/bin/chromium \
    SSL_CERT_DIR=/home/agent/.aspnet/dev-certs/trust:/etc/ssl/certs \
    PATH=/home/agent/.dotnet/tools

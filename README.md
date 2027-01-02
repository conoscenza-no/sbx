# sbx

Kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`),
which run AI coding agents in isolated environments.

## Kits

| Kit | For | What it adds |
|---|---|---|
| [claude-dotnet](kits/claude-dotnet/README.md) | Claude Code | .NET SDK, Aspire, Azure CLI, GitHub CLI, and Playwright with headless Chromium |
| [t3-server](kits/t3-server/README.md) | Claude Code, alone or with claude-dotnet | A background [T3 Code](https://github.com/pingdotgg/t3code) server you open in a browser on the host; no shared folder needed |
| [claude-lmstudio](kits/claude-lmstudio/README.md) | Claude Code, alone or with the other kits | Runs Claude Code on a local model in [LM Studio](https://lmstudio.ai) on the host |

## Use a kit

### From GitHub

`sbx` only accepts kits from Docker's own sources by default. Allow this
repository once:

```sh
sbx settings set kit.allowedSources \
  '["docker.io/","dhi.io/","git+https://github.com/conoscenza-no/sbx.git"]'
```

This replaces the whole list, so include any other sources you already allow
(`sbx settings get kit.allowedSources` shows them).

Then start a sandbox from your project folder. This uses the latest commit on
`main`:

```sh
sbx run claude --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-dotnet"
```

Or, for a local model in LM Studio (see
[claude-lmstudio](kits/claude-lmstudio/README.md) for preparing it):

```sh
sbx run claude --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-lmstudio"
```

To stay on a version you have reviewed, add its commit hash:
`...sbx.git#ref=<hash>&dir=kits/claude-dotnet`.

### From a local clone

This needs no settings change, and lets you edit the kit:

```sh
git clone https://github.com/conoscenza-no/sbx.git ~/Sourcecode/sbx
cd <your-project>
sbx run claude --kit ~/Sourcecode/sbx/kits/claude-dotnet
```

### Combine kits

Repeat `--kit` to use several. This starts a background sandbox with the .NET
tools that you use from a browser; see [t3-server](kits/t3-server/README.md):

```sh
sbx create claude --name t3 -p 3773:3773 \
  --kit ~/Sourcecode/sbx/kits/claude-dotnet \
  --kit ~/Sourcecode/sbx/kits/t3-server
```

Or straight from GitHub, after [allowing this repository](#from-github):

```sh
sbx create claude --name t3 -p 3773:3773 \
  --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-dotnet" \
  --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/t3-server"
```

Each kit's README covers its options, sign-in and network access.

## License

[MIT](LICENSE). The tools a kit installs have their own licenses.

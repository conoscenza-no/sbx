# sbx

Kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`),
which run AI coding agents in isolated environments.

## Kits

| Kit | For | What it adds |
|---|---|---|
| [claude-dotnet](kits/claude-dotnet/README.md) | Claude Code | .NET SDK, Aspire, Azure CLI, GitHub CLI, and Playwright with headless Chromium |

## Use a kit

### From GitHub

`sbx` only accepts kits from Docker's own sources by default. Allow this
organization once:

```sh
sbx settings set kit.allowedSources \
  '["docker.io/","dhi.io/","git+https://github.com/conoscenza-no/"]'
```

This replaces the whole list, so include any other sources you already allow
(`sbx settings get kit.allowedSources` shows them).

Then start a sandbox from your project folder:

```sh
sbx run claude --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-dotnet"
```

### From a local clone

This needs no settings change, and lets you edit the kit:

```sh
git clone https://github.com/conoscenza-no/sbx.git ~/Sourcecode/sbx
cd <your-project>
sbx run claude --kit ~/Sourcecode/sbx/kits/claude-dotnet
```

Each kit's README covers its options, sign-in and network access.

## License

[MIT](LICENSE). The tools a kit installs have their own licenses.

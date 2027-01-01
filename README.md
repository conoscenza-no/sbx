# sbx

Kits for [Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) (`sbx`),
which run AI coding agents in isolated environments.

## Kits

| Kit | For | What it adds |
|---|---|---|
| [claude-dotnet](kits/claude-dotnet/README.md) | Claude Code | .NET SDK, Aspire, Azure CLI, GitHub CLI, and Playwright with headless Chromium |

## Use a kit

Clone this repository, then start a sandbox from your project folder with the
path to the kit:

```sh
git clone https://github.com/conoscenza-no/sbx.git ~/Sourcecode/sbx
cd <your-project>
sbx run claude --kit ~/Sourcecode/sbx/kits/claude-dotnet
```

Each kit's README covers its options, sign-in and network access.

## License

[MIT](LICENSE). The tools a kit installs have their own licenses.

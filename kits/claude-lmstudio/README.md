# claude-lmstudio

A Docker Sandboxes (`sbx`) v3 mixin for the built-in `claude` agent. It runs
Claude Code on a local model served by [LM Studio](https://lmstudio.ai) on your
machine, either instead of Claude's own models or next to them.

Anthropic doesn't support Claude Code with other models. Expect weaker results
than with Claude, especially on larger tasks.

## Prepare LM Studio

On the host, with a recent version of LM Studio:

```sh
lms get qwen/qwen4-35b-a3b@q4_k_m --gguf
lms load qwen/qwen4-35b-a3b --context-length 65536
lms server start --port 1234
```

The default model, [Qwen4-35B-A3B](https://lmstudio.ai/models/qwen4), was chosen
for a Mac with 48 GB of memory, as a balance of coding quality and speed. The
4-bit file is about 36 GB. If memory runs short, close other large apps or pick a
smaller model.

To use another model, pick one that supports tool calling and set `localModel`
(see [Options](#options)). [Muse Glimmer 1.5](https://lmstudio.ai/models/muse-glimmer-1.5)
(`meta/muse-glimmer-1.5`, 17 GB) reports better coding scores, but is probably
much slower.

The context length must be at least 32768: Claude Code's own prompt and tools
take about 20K. Prefer 65536 or more. The kit limits replies to a quarter of the
context, and replies that are too short can cut off tool calls.

## Start

### Local model only

From your project folder:

```sh
sbx run claude --kit ~/Sourcecode/sbx/kits/claude-lmstudio
```

### Next to Claude's own models

With `makeDefault=false`, `claude` is left as it is and `claude-local` uses the
local model:

```sh
sbx create claude --name both --kit ~/Sourcecode/sbx/kits/claude-lmstudio \
  --kit-arg makeDefault=false
sbx exec -it both claude-local
```

### With T3 Code

This lets you choose per thread. See [t3-server](../t3-server/README.md) for
signing in:

```sh
sbx create claude --name t3 -p 3773:3773 \
  --kit ~/Sourcecode/sbx/kits/claude-dotnet \
  --kit ~/Sourcecode/sbx/kits/t3-server \
  --kit ~/Sourcecode/sbx/kits/claude-lmstudio --kit-arg makeDefault=false
```

Then, once per sandbox, in **Settings → Providers**:

1. Choose **Add provider**, pick Claude, and name it, for example "Claude (local)".
2. Set **Config folder** to `~/.claude-local`. No environment variables are needed.
3. Under **Models**, add `qwen/qwen4-35b-a3b` as a custom model.

Pick that model next to the message box to use it in a thread. The local
provider also lists Claude's models, but LM Studio doesn't have those.

Moving a thread from the local provider to the normal one sends its history to
Anthropic.

## Options

Set these with `--kit-arg <name>=<value>` when creating the sandbox:

| Name | Default | |
|---|---|---|
| `localModel` | `qwen/qwen4-35b-a3b` | Model ID, as shown by `lms ls` |
| `contextLength` | `65536` | The context length the model is loaded with |
| `port` | `1234` | LM Studio's port on the host |
| `makeDefault` | `true` | `false` keeps `claude` on Claude's own models |

To change the model or context length later, run the setup again. Include
`--port` if you changed it, and `--default=true` unless the sandbox was created
with `makeDefault=false`:

```sh
sbx exec <name> /opt/claude-lmstudio/setup.sh \
  --model=openai/gpt-oss-20b --context=65536 --default=true
```

## Good to know

- **Privacy:** prompts and code go to LM Studio, and telemetry is turned off. The
  sandbox can still reach Anthropic and other allowed hosts.
- **Access to the host:** the sandbox can use everything LM Studio's server
  offers on that port, but no other port on your machine.
- **Shared setup:** `~/.claude-local` starts as a copy of the normal settings, and
  shares skills and `CLAUDE.md` with them. Conversations are separate.
- **claude.ai connectors** don't work with the local model.
- **LM Studio with Require Authentication:** replace `lmstudio` as the
  `ANTHROPIC_AUTH_TOKEN` in `~/.claude-local/settings.json`, and in
  `~/.claude/settings.json` if the local model is the default. The agent can read
  it there.

## Troubleshooting

Check the connection from the sandbox; this should list your models:

```sh
sbx exec <name> curl -s http://host.docker.internal:1234/v1/models
```

- **No connection:** check `lms server status` on the host, and `sbx policy log
  <name>` for blocked requests.
- **"Prompt is too long", or the model forgets its instructions:** load the model
  with a longer context, and set the same `contextLength`.
- **Errors about unknown fields or beta headers:** add
  `"CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS": "1"` to `env` in the settings file.

## Files

- `claude-lmstudio.yaml`: options and network access
- `claude-lmstudio.dockerfile`: adds the two scripts
- `scripts/setup.sh`: writes the Claude settings; run when the sandbox is created
- `scripts/claude-local.sh`: the `claude-local` command

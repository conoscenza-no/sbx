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
lms load qwen/qwen4-35b-a3b --context-length 131072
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

Use a context length of 131072 if memory allows; the minimum is 32768. For the
default model, LM Studio estimates that it takes only 1.3 GB more memory than
65536. Claude Code needs the space:

- Its instructions and tools take about 25K, and it keeps about 30K free for
  replies and for compacting.
- LM Studio (seen in 0.4.32) includes cached tokens in `input_tokens` and also
  reports them separately. Claude Code adds the two, so it sees the context as up
  to twice as full as it is and compacts early. With 131072, expect that at about
  50-60K actual tokens; with 65536, after almost every step.

## Start

The GitHub commands need this repository to be
[allowed as a kit source](../../README.md#from-github) once.

### Local model only

From your project folder:

```sh
# from GitHub
sbx run claude --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-lmstudio"

# from a local clone
sbx run claude --kit ~/Sourcecode/sbx/kits/claude-lmstudio
```

### Next to Claude's own models

With `makeDefault=false`, `claude` is left as it is and `claude-local` uses the
local model:

```sh
# from GitHub
sbx create claude --name both --kit-arg makeDefault=false \
  --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-lmstudio"

# from a local clone
sbx create claude --name both --kit-arg makeDefault=false \
  --kit ~/Sourcecode/sbx/kits/claude-lmstudio
```

Then start the local model:

```sh
sbx exec -it both claude-local
```

### With T3 Code

This lets you choose per thread. See [t3-server](../t3-server/README.md) for
signing in:

```sh
# from GitHub
sbx create claude --name t3 -p 3773:3773 --kit-arg makeDefault=false \
  --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-dotnet" \
  --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/t3-server" \
  --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-lmstudio"

# from a local clone
sbx create claude --name t3 -p 3773:3773 --kit-arg makeDefault=false \
  --kit ~/Sourcecode/sbx/kits/claude-dotnet \
  --kit ~/Sourcecode/sbx/kits/t3-server \
  --kit ~/Sourcecode/sbx/kits/claude-lmstudio
```

Then add the local model as a second Claude provider, once per sandbox:

1. Go to **Settings → Providers → Add provider** and choose Claude, even if it's
   marked **Added**.
2. Name it, for example "Claude (local)".
3. Set **Config folder** to `~/.claude-local`. If you don't see the field, look
   under **Advanced**. No environment variables are needed.
4. Save. Skip the Claude sign-in if T3 offers it.

The provider should show as ready, with a custom API endpoint. T3 finds
`qwen/qwen4-35b-a3b` by itself; if it's missing, add it in the provider's
**Models** section.

To use it in a thread, pick that model next to the message box. T3 also lists
Claude's models under the local provider, but LM Studio doesn't have them. Hide
them in the **Models** section to avoid picking one by mistake. To use the local
model for new threads by default, go to **Settings → Threads**.

Moving a thread from the local provider to the normal one sends its history to
Anthropic.

## Check which model is used

Don't ask the model: Claude Code's instructions can make it say it's Claude.

To watch requests arrive, run this on the host while you send a message:

```sh
lms log stream
```

To see which model wrote each earlier reply, use the command below.
`~/.claude-local` is the local setup and `~/.claude` the normal one, which is
also local unless you set `makeDefault=false`. Times are in UTC, and
`<synthetic>` marks messages from Claude Code itself, such as errors.

```sh
sbx exec <name> bash -c 'for d in ~/.claude ~/.claude-local; do echo "== $d"
find $d/projects -name "*.jsonl" 2>/dev/null | xargs -r cat |
jq -r "select(.type==\"assistant\")|.timestamp[0:16]+\" \"+.message.model" | sort | uniq -c | tail; done'
```

## Options

Set these with `--kit-arg <name>=<value>` when creating the sandbox:

| Name | Default | |
|---|---|---|
| `localModel` | `qwen/qwen4-35b-a3b` | Model ID, as shown by `lms ls` |
| `contextLength` | `131072` | The context length the model is loaded with |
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
  sandbox can still reach Anthropic and other allowed hosts. To block Anthropic in
  a sandbox that only uses the local model:

  ```sh
  sbx policy deny network --sandbox <name> api.anthropic.com:443
  ```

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
- **The conversation is compacted often:** use a longer context. Load the model
  again with a higher `--context-length`, run the setup again with the same value
  (see [Options](#options)), and start a new conversation.
- **"Prompt is too long", or the model forgets its instructions:** load the model
  with a longer context, and set the same `contextLength`.
- **Errors about unknown fields or beta headers:** add
  `"CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS": "1"` to `env` in the settings file.

## Files

- `claude-lmstudio.yaml`: options and network access
- `claude-lmstudio.dockerfile`: adds the two scripts
- `scripts/setup.sh`: writes the Claude settings; run when the sandbox is created
- `scripts/claude-local.sh`: the `claude-local` command

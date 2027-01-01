# t3-server

A Docker Sandboxes (`sbx`) v3 mixin for the built-in `claude` agent. It runs a
[T3 Code](https://github.com/pingdotgg/t3code) server in the background, so you
can work with Claude from a browser on your own machine, with no terminal
attached and no shared folder.

It works on its own, or together with
[claude-dotnet](../claude-dotnet/README.md) for the .NET, Aspire and Azure tools.

## Start

```sh
sbx create claude --name t3 -p 3773:3773 \
  --kit ~/Sourcecode/sbx/kits/claude-dotnet \
  --kit ~/Sourcecode/sbx/kits/t3-server
```

`sbx create` without a path shares no folder, and the sandbox keeps running
after the command returns. Don't use `sbx run` here: it shares the current
folder.

Then get a sign-in link and open it in your browser:

```sh
sbx exec t3 t3-pair
```

The link works once and expires after 15 minutes.

The sandbox's empty `/home/agent/workspace` is already added as a project. Ask
Claude to clone a repository there, or add a project in T3. Choose the model
next to the message box.

### From GitHub

You can start it without cloning this repository. Allow this repository as a
kit source once. This replaces the whole list, so include any other sources that
`sbx settings get kit.allowedSources` shows:

```sh
sbx settings set kit.allowedSources \
  '["docker.io/","dhi.io/","git+https://github.com/conoscenza-no/sbx.git"]'
```

Then create the sandbox and get a sign-in link. Replace `<commit>` with the full
hash of a [commit](https://github.com/conoscenza-no/sbx/commits/main) you have
looked at; without `ref` you get whatever is on `main` at the time:

```sh
sbx create claude --name t3 -p 3773:3773 \
  --kit "git+https://github.com/conoscenza-no/sbx.git#ref=<commit>&dir=kits/claude-dotnet" \
  --kit "git+https://github.com/conoscenza-no/sbx.git#ref=<commit>&dir=kits/t3-server"
sbx exec t3 t3-pair
```

Leave out the `claude-dotnet` line to run T3 on its own.

### Come back later

Open <http://localhost:3773> in the same browser. You can close it at any time;
the server and any running work continue.

If the page doesn't load, the sandbox has probably stopped, for example because
you restarted your computer. Start it again:

```sh
sbx ls
sbx run -d --name t3
```

Run `sbx exec t3 t3-pair` for a new link if you:

- use another browser or a private window, or clear the browser's site data
- haven't opened T3 for 30 days
- recreate the sandbox

Use `localhost`, not `127.0.0.1`: the browser treats them as different sites, so
the sign-in doesn't carry over.

### Private GitHub repositories

This needs the claude-dotnet kit and a GitHub token stored on the host. See
[GitHub personal access token](../claude-dotnet/README.md#github-personal-access-token)
for how to create one and store it.

In T3, clone with the `https://` address, not SSH. If T3 suggests
`gh auth setup-git` or an SSH key, the token is missing or has no access to the
repository. Don't use your SSH key instead: it can usually reach far more than
the token. See
[Turn off SSH agent forwarding](../claude-dotnet/README.md#turn-off-ssh-agent-forwarding).

### More than one

Give each sandbox its own host port, and pass that port to `t3-pair`:

```sh
sbx create claude --name t3-other -p 3774:3773 --kit ... --kit ...
sbx exec t3-other t3-pair 3774
```

Without `-p`, `sbx` picks a free port that can change on every start;
`sbx port ls <name>` shows it.

## Get work out

The files exist only in the sandbox, and removing it deletes them. Have Claude
push to GitHub (see [Private GitHub repositories](#private-github-repositories)),
or copy files out:

```sh
sbx cp t3:/home/agent/workspace/my-app ./my-app
```

Commits use your git name and email, which the kit asks `sbx` to copy into the
sandbox.

To open a web app that Claude started, publish its port. The app must listen on
`0.0.0.0`:

```sh
sbx port publish t3 5000:5000
```

## Stop, start and remove

```sh
sbx stop t3             # threads and files are kept
sbx run -d --name t3    # start it again in the background
sbx rm t3               # delete it and everything in it
```

The sandbox doesn't start by itself after you restart your computer. The kit
asks for that, but `sbx` 0.57 doesn't support it yet.

## Security

- The port is published on `127.0.0.1` only, and the server requires pairing.
  Traffic is plain HTTP, so don't publish it on other addresses.
- Anyone with a pairing link can run commands in the sandbox. Keep it private.
- Turn off `sbx`'s SSH agent forwarding, which is on by default. Otherwise Claude
  can use the SSH keys in your host's agent. See
  [how](../claude-dotnet/README.md#turn-off-ssh-agent-forwarding).
- Claude runs without permission prompts inside the sandbox, as in other `sbx`
  sessions.

## Troubleshooting

```sh
sbx exec t3 cat /home/agent/.t3/server.log
```

The log contains a pairing link; remove it before sharing. The server restarts
by itself if it crashes.

## Update

`./update-versions.sh` moves the pinned T3 Code version and its hashes to the
newest stable release (needs `curl` and `jq`). A version without a hash in
`SHA256SUMS`, such as one set with `--kit-arg t3Version=...`, won't build.

New sandboxes pick up the change; existing ones keep theirs. Update this way
rather than from within T3, where the program files are read-only.

## Files

- `t3-server.yaml`: version, port, and what the server may see
- `SHA256SUMS`: the expected hashes of the T3 Code downloads
- `t3-server.dockerfile`: downloads T3 Code, checks its hash, and starts it once
  on the real Claude image
- `scripts/serve.sh`: runs the server; started on every boot
- `scripts/t3-pair.sh`: prints the sign-in link

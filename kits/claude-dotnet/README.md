# claude-dotnet

A Docker Sandboxes (`sbx`) v3 mixin for the built-in `claude` agent.

| Tool | Notes |
|---|---|
| .NET SDK | Latest stable, plus the current LTS ASP.NET Core runtime (Aspire's C# templates target it) |
| Aspire CLI, Azure CLI, GitHub CLI | Latest stable |
| Node.js LTS, `playwright`, `playwright-cli`, headless `chromium` | For verifying UI changes |

It also gives Claude instructions for running and checking its own work, adds
the Playwright CLI skill, and makes Chromium trust the sandbox proxy and the
ASP.NET Core development certificate, so `https://localhost` just works.

## Start a sandbox

| Mode | The agent works on | Use it when |
|---|---|---|
| [Shared folder](#shared-folder-default) | Your actual files | You want to follow along in your editor |
| [Clone](#clone) | Its own copy of your git repository | You want to review commits before they reach your files |
| [No local folder](#no-local-folder) | An empty folder in the sandbox | The code is on GitHub, or you're just trying something |

The first start builds the kit, which takes a minute or two; later sandboxes
reuse the build. Use the kit's full path; `--kit .` is rejected.

### Shared folder (default)

Run it from your project folder:

```sh
sbx run claude --kit ~/Sourcecode/sbx/kits/claude-dotnet
```

Changes show up in your folder immediately, including deletions. To share
another folder, put its path after `claude`. To add a read-only folder:

```sh
sbx run claude . ~/Sourcecode/shared-docs:ro --kit ~/Sourcecode/sbx/kits/claude-dotnet
```

### Clone

Run it from a git repository:

```sh
sbx run claude --clone --name my-feature --kit ~/Sourcecode/sbx/kits/claude-dotnet
```

The agent gets a private clone, so your files stay untouched. The clone holds
only committed work: commit anything the agent needs first. Ask the agent to
commit its changes, then fetch and review them from your repository:

```sh
git fetch sandbox-my-feature
git log --all --oneline
git diff main sandbox-my-feature/main    # use the agent's branch name
git merge sandbox-my-feature/main
```

Fetch before removing the sandbox: unfetched commits are deleted with it.
Removing it also removes the `sandbox-my-feature` remote, but branches you
fetched can still be recovered:

```sh
git branch my-feature refs/sandboxes/my-feature/main
```

### No local folder

`sbx run` shares the current folder when no path is given, so create the sandbox
first and then open it:

```sh
sbx create claude --name scratch --kit ~/Sourcecode/sbx/kits/claude-dotnet
sbx run --name scratch
```

The agent works in `/home/agent/workspace`. Have it push to GitHub, or copy files
out yourself before removing the sandbox:

```sh
sbx cp scratch:/home/agent/workspace/my-app ./my-app
```

### Reopen, stop and remove

```sh
sbx ls                       # list sandboxes
sbx run --name <name>        # reopen one
sbx stop <name>              # stop it, keeping its contents
sbx rm <name>                # delete it and everything stored only inside it
```

### Choose a model

Claude starts with the latest Opus model. To use another one, add for example
`--kit-arg model=sonnet` when creating the sandbox, or type `/model` in Claude.

## Update to the latest versions

Versions are pinned in `claude-dotnet.yaml`. To move them all to the newest
stable releases (needs `curl` and `jq`):

```sh
./update-versions.sh
```

New sandboxes pick up the change; existing ones keep what they were created
with. To override one version, use e.g. `--kit-arg ghVersion=2.108.0`.

## Sign in

- **GitHub:** store a token on the host once with `sbx secret set github`, and
  approve the kit's request when creating the sandbox. The sandbox only sees a
  placeholder.
- **Azure:** use a service principal limited to one resource group, as described
  below. `sbx secret` can't hold its password, so the sign-in is stored inside
  the sandbox, where the agent can read it.

### Azure service principal

You need to be Owner or User Access Administrator on the subscription, and
allowed to register apps in the tenant. Steps 1 and 2 can be run in
[Azure Cloud Shell](https://shell.azure.com).

1. Create a resource group for the agent to work in. Keep production resources
   out of it:

   ```sh
   az group create --name claude-dev --location westeurope
   ```

2. Create the service principal, and save the `appId`, `password` and `tenant`
   it prints. The password is only shown once:

   ```sh
   az ad sp create-for-rbac --name claude-sandbox --role Contributor \
     --scopes "$(az group show --name claude-dev --query id -o tsv)"
   ```

   Use `--role Reader` if the agent only needs to look at resources.
   `Contributor` can change and delete everything in the group and read many
   service keys, but can't assign roles, which some Aspire deployments need.

3. Sign in from your own terminal, not the Claude chat, so the password stays
   out of the conversation. It prompts for the password:

   ```sh
   sbx exec -it <sandbox-name> az login --service-principal \
     --username <appId> --tenant <tenant>
   ```

   Repeat this step for each new sandbox.

The password is valid for a year by default. To replace it with one that
expires sooner:

```sh
az ad app credential reset --id <appId> --end-date <YYYY-MM-DD>
```

To remove the account:

```sh
az ad sp delete --id <appId>
az ad app delete --id <appId>
```

## Network

The kit allows NuGet, npm, GitHub, Microsoft's container registry, Docker Hub,
Playwright downloads, and Azure sign-in, Resource Manager, Graph and monitoring
queries. Azure data services (storage, Key Vault, ...) are not included. Allow
the ones you use:

```sh
sbx policy allow network --sandbox <name> myvault.vault.azure.net:443
sbx policy log <name>    # shows what was blocked
```

### Azure logs and metrics

The agent can read Azure Monitor metrics and query Log Analytics and
Application Insights. `Reader` or `Contributor` covers monitoring resources in
the service principal's own resource group. Application Insights often stores
its data in a Log Analytics workspace in another group; if so, grant access to
that workspace:

```sh
az role assignment create --assignee <appId> --role "Log Analytics Reader" \
  --scope <workspace-resource-id>
```

Logs can contain personal data or secrets, and whatever the agent queries
becomes part of its conversation. Be careful with production logs.

## Files

- `claude-dotnet.yaml`: versions, permissions and agent instructions
- `claude-dotnet.dockerfile`: how the tools are built; it runs each one against
  the real Claude image and fails if something is broken
- `scripts/setup-trust.sh`: certificate trust, run in the sandbox
- `scripts/statusline.sh`: Claude Code status line (folder, git, model, context
  and usage limits). It's a copy of `~/.claude/statusline-command.sh`, so later
  changes there need copying here
- `scripts/setup-claude.sh`: turns on the status line and sets the default model

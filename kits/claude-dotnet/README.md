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

The examples use a local clone. To run the kit straight from GitHub,
[allow this repository](../../README.md#from-github) once, and replace the path
after `--kit` with the address:

```sh
sbx run claude --kit "git+https://github.com/conoscenza-no/sbx.git#dir=kits/claude-dotnet"
```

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

To work from a browser instead of the terminal, and keep the sandbox running in
the background, add the [t3-server](../t3-server/README.md) kit.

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

- **GitHub:** store a personal access token on the host, as described below. The
  sandbox only sees a placeholder.
- **Azure:** use a service principal limited to one resource group, as described
  below. `sbx secret` can't hold its password, so the sign-in is stored inside
  the sandbox, where the agent can read it.

### GitHub personal access token

The token is used by both `gh` and `git`. Use a fine-grained one, so the agent
can only reach the repositories you choose.

1. Open <https://github.com/settings/personal-access-tokens/new>, and give the
   token a name and an expiration date.

2. Under **Resource owner**, pick the account or organization that owns the
   repositories. A token covers only one owner, and an organization may have to
   approve it before it works.

3. Under **Repository access**, choose **Only select repositories** and pick the
   ones the agent needs.

4. Under **Repository permissions**, add:

   | Permission | Access | Needed for |
   |---|---|---|
   | Contents | Read and write | Cloning and pushing |
   | Pull requests | Read and write | Opening pull requests |
   | Issues, Actions | As needed | Working with issues, reading workflow runs |
   | Workflows | Read and write | Changing files in `.github/workflows` |

   Only Contents is required. Use read-only access if the agent shouldn't push.

   Leave out Workflows unless the agent really needs it. Whoever can push a
   changed workflow can usually read the repository's Actions secrets. Even
   without it, the agent can change scripts that existing workflows run.
   Protect the main branch, and keep deployment secrets in
   [environments](https://docs.github.com/actions/deployment/targeting-different-environments/using-environments-for-deployment)
   that require approval.

5. Generate the token and copy it. It starts with `github_pat_` and is only
   shown once.

6. Store it from your own terminal, not the Claude chat, and paste it when
   asked:

   ```sh
   sbx secret set github                     # for all sandboxes
   sbx secret set github --sandbox <name>    # or only an existing one
   ```

   It also reaches sandboxes that are already running.

7. Check that it works:

   ```sh
   sbx secret ls
   sbx exec <name> gh repo view <owner>/<repo>
   sbx exec <name> git ls-remote https://github.com/<owner>/<repo>.git
   ```

Clone with `https://` addresses, not SSH. `gh auth
login` and `gh auth setup-git` are not needed.

To replace an expired token, run `sbx secret set github` again. For
repositories with different owners, store a separate token per sandbox with
`--sandbox`.

If you already use `gh` on the host, you can use its sign-in instead. This gives
the agent the same access as your own `gh`, usually every repository you can
reach:

```sh
sbx secret set github --command 'gh auth token'
```

If git says `could not read Username for 'https://github.com'`, the token is
missing, expired or has no access to that repository. Sandboxes created before
git sign-in was fixed in this kit may also need to be recreated.

### Turn off SSH agent forwarding

`sbx` lets sandboxes use the keys in your host's SSH agent by default. The keys
themselves stay on the host, but the agent can sign in with them, and its network
access includes GitHub's SSH server. A key registered with GitHub then reaches
every repository you can, whatever the token allows. Turn it off on the host, for
all sandboxes:

```sh
sbx settings set ssh.agentForwardingEnabled false
```

Check an existing sandbox; it should not list any keys:

```sh
sbx exec <name> ssh-add -l
```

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

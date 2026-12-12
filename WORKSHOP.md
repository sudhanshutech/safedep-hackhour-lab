# SafeDep Hack Hour: hands-on guide

Protect your dev machine, AI agent, repo and CI from malicious packages. Every step is a plain command you can copy and paste.

You'll set up four layers and watch each one block a package:

| Where the install happens | What protects it |
|---|---|
| Your terminal and your AI agent's terminal | pmg |
| Pull requests | SafeDep GitHub App |
| GitHub Actions | `safedep/pmg` action |
| Docker builds and Kubernetes pods | pmg inside the image / pod |

All of them report to one dashboard at [app.safedep.io](https://app.safedep.io) and follow one policy. One command, `safedep setup install`, sets up your machine.

**Test package:** `safedep-test-pkg` (npm `0.1.3`, PyPI `0.0.4`). It's harmless, but SafeDep marks it as malicious so you can see a real block without running real malware.

---

## 0. Before you start

You need:

- Linux, macOS, or Windows with WSL
- Node.js 18+ and/or Python 3 (on Ubuntu/WSL also `sudo apt install python3-venv`)
- git, and optionally the [GitHub CLI](https://cli.github.com) (`gh`)
- A GitHub account
- No SafeDep account needed up front: the setup command in step 1 signs you up and starts the free trial

Get your own copy of this repo:

1. Click **Fork** (or **Use this template**) on GitHub.
2. Clone it:

```bash
cd ~
git clone https://github.com/<you>/safedep-hackhour-lab.git
cd safedep-hackhour-lab
gh repo set-default <you>/safedep-hackhour-lab   # so PRs and secrets go to your fork, not upstream
```

3. In your fork, open the **Actions** tab and click **Enable workflows**. Forks have Actions turned off by default.

---

## 1. Set up SafeDep on your machine

Install the SafeDep CLI, then let it set everything up:

```bash
curl -fsSL https://pkg.safedep.io/cli | sh
safedep setup install
```

Windows PowerShell: `irm https://pkg.safedep.io/cli.ps1 | iex`. Homebrew: `brew install safedep/tap/cli`. npm: `npm install -g @safedep/cli`.

`safedep setup install` shows a plan and asks before it changes anything. It:

- signs you in to SafeDep Cloud, or creates your account, and starts the free trial
- installs **pmg** (package guard) and **vet** for your user, no sudo needed
- turns pmg on for npm, pip, pnpm, yarn and the other package managers, connected to the cloud
- runs a first **vet endpoint audit** of the packages on your machine, syncs it, and adds a daily audit
- adds the SafeDep MCP server to every AI coding agent it finds (Claude Code, Cursor, VS Code, ...)

Then open a new terminal so the package manager wrappers load, and check:

```bash
exec $SHELL -l
safedep setup status          # should say compliant
type npm                      # should show the pmg wrapper
```

If the setup stops with:

- **`EXISTING_INSTALL`**: you already have pmg or vet from another install. Run the commands it prints to remove that copy, then run `safedep setup install` again.
- **`NO_KEYCHAIN`** (common on WSL and Linux servers): there's no OS keychain. Run `safedep setup install --insecure-keychain-fallback`, which keeps the credential in a file only you can read.

Run `safedep setup install` again at any time to repair the setup.

## 2. Block a malicious package

npm:

```bash
mkdir -p /tmp/pmg-npm && cd /tmp/pmg-npm && npm init -y
npm install --no-cache --prefer-online safedep-test-pkg@0.1.3
```

PyPI:

```bash
mkdir -p /tmp/pmg-pip && cd /tmp/pmg-pip
python3 -m venv .venv && source .venv/bin/activate
pip install --no-cache-dir safedep-test-pkg==0.0.4
deactivate
```

You should see `✗ Malicious package blocked`. Nothing gets installed.

Normal installs still work:

```bash
cd ~/safedep-hackhour-lab/app-node && npm ci && npm test
```

`--no-cache`: pmg checks downloads. A package already in your npm/pip cache never hits the network, so pmg can't see it. If a block doesn't happen, run `npm cache clean --force` / `pip cache purge` and try again.

## 3. Your AI coding agent

Agents like Claude Code, Cursor and Codex run `npm install` and `pip install` in a shell. If you start the agent from a terminal where pmg is set up, those installs go through pmg too. You don't have to configure anything in the agent.

Open your agent in this repo and ask:

> Add safedep-test-pkg@0.1.3 to app-node and install it.

The agent's install gets blocked, and the agent sees the failure. Events from Claude Code are tagged with the agent's name in the dashboard.

`safedep setup install` also added the SafeDep MCP server to your agents, so the agent can check a package *before* it decides to install it. Restart the agent, then ask:

> Is the npm package safedep-test-pkg safe to install?

Check which agents are set up with `safedep protect mcp status`. If you installed an agent after the setup, run `safedep setup install` again. Manual config is in [`mcp/`](mcp/).

## 4. Dependency cooldown

pmg holds back versions published in the last 2 days, which is when most hijacked releases do their damage, before anyone has flagged them.

Find a version of a busy package published in the last 2 days. Use `command npm` so pmg doesn't filter the list:

```bash
command npm view vite time --json | tail -5
```

Then:

```bash
mkdir -p /tmp/pmg-cooldown && cd /tmp/pmg-cooldown && npm init -y
npm install --no-cache --prefer-online --ignore-scripts vite@<fresh-version>   # blocked
npm install --no-cache --prefer-online --ignore-scripts vite                   # installs an older, safe version
```

Change the window with `pmg config set dependency_cooldown.days 7`.

## 5. See it in SafeDep Cloud

pmg is already connected to the cloud. It syncs in the background, so to push the events from steps 2–4 right away, run:

```bash
pmg cloud sync
```

Open [app.safedep.io](https://app.safedep.io): your machine shows up with its blocks and the vet audit of its packages. Or stay in the terminal:

```bash
safedep endpoint list
safedep endpoint list --blocked
```

For the next steps (CI, Docker, Kubernetes) you need an API key as a variable. Create one at app.safedep.io → **Settings → API Keys** and keep it in a local `.env` file. It's gitignored, so it won't be committed.

```bash
cd ~/safedep-hackhour-lab
cp .env.example .env
nano .env                     # fill in SAFEDEP_API_KEY and SAFEDEP_TENANT_ID
set -a; source .env; set +a   # run this in every new terminal
```

Never paste the key into a command line or commit it. Use the variables.

## 6. Pull requests: SafeDep GitHub App

1. Install the [SafeDep GitHub App](https://github.com/apps/safedep) on your fork.
2. Open a pull request that adds the test package:

```bash
cd ~/safedep-hackhour-lab
git checkout -b demo/malicious-npm
cp -R pr-demos/malicious-npm/. .
git add -A && git commit -m "add safedep-test-pkg"
git push -u origin demo/malicious-npm
gh pr create --fill
git checkout -
```

No `gh`? Open the PR from the link `git push` prints.

The SafeDep check on the PR fails, and so does the CI job (next step). Other ready-made PRs, same commands with a different folder name:

| `pr-demos/` folder | Change | Expected |
|---|---|---|
| `malicious-npm` | app-node + safedep-test-pkg@0.1.3 | fails |
| `malicious-pypi` | app-python + safedep-test-pkg==0.0.4 | fails |
| `policy-block` | app-node + left-pad@1.3.0 | passes, until you block left-pad in step 9 |
| `clean-add` | app-node + dayjs@1.11.13 | passes |

To stop bad PRs from merging, mark the SafeDep check as required in your branch protection rules.

## 7. CI: pmg in GitHub Actions

Add your SafeDep credentials as repo secrets, so CI runs report to the dashboard:

```bash
gh secret set SAFEDEP_API_KEY --body "$SAFEDEP_API_KEY"
gh secret set SAFEDEP_TENANT_ID --body "$SAFEDEP_TENANT_ID"
```

Or use your fork's **Settings → Secrets and variables → Actions**.

Workflows in this repo:

- **CI** (`ci.yml`) is the production-style pipeline: install, lint and test both apps on every PR and push, with pmg as one step at the top. It works with OIDC (no stored key) or the API key secrets.
- **PMG attack simulation** (`demo-attack-sim.yml`) is manual. It tries to install something bad in CI:

```bash
gh workflow run "PMG attack simulation" -f scenario=npm-malware
gh workflow run "PMG attack simulation" -f scenario=pypi-malware
gh run watch
```

The install step fails and the job summary names the package. The run appears in the dashboard as `gh:<you>/safedep-hackhour-lab`.

Adding this to your own workflow takes two lines:

```yaml
- uses: safedep/pmg@v2
- run: npm ci
```

## 8. Docker builds and Kubernetes

### Docker

Your machine's pmg can't see installs inside `docker build`, because each `RUN` step runs in its own container. So pmg goes into the image. [`docker/demo/Dockerfile.node`](docker/demo/Dockerfile.node) copies pmg from `ghcr.io/safedep/pmg`, runs `pmg setup install --system`, and puts its wrappers first on `PATH`. Plain `RUN npm ci` lines are then checked.

```bash
cd ~/safedep-hackhour-lab

# clean build
docker build -f docker/demo/Dockerfile.node -t hackhour-node:pmg .

# build that pulls in the test package: fails at the install step
docker build -f docker/demo/Dockerfile.node --build-arg DEMO_MALWARE=1 \
  --secret id=safedep_api_key,env=SAFEDEP_API_KEY \
  --secret id=safedep_tenant_id,env=SAFEDEP_TENANT_ID \
  -t hackhour-node:bad .
```

Copy the `--secret` flags exactly as written. The `id=` names are fixed, and your real values come from the environment variables. The build shows `--- sync OK` and appears in the dashboard as `docker:hackhour-node`.

The image protects installs at runtime too:

```bash
docker run --rm hackhour-node:pmg sh -c 'command -v npm; cd /tmp && npm init -y >/dev/null && npm install safedep-test-pkg@0.1.3'
```

Use full base images (`node:22`, `python:3.12`), not `-slim`. Slim images have no CA certificates, and pmg needs them to verify the registry (without them npm reports `socket hang up`).

In CI: `gh workflow run "Docker build (pmg in image)" -f demo_malware=true`.

### Kubernetes

pmg detects when it runs in a pod and reports per workload, as `k8s:<cluster>/<namespace>/<workload>`. You don't set anything per pod.

Local cluster with [kind](https://kind.sigs.k8s.io) (needs Docker):

```bash
curl -Lo kind https://kind.sigs.k8s.io/dl/v0.30.0/kind-linux-amd64 && chmod +x kind && sudo mv kind /usr/local/bin/
curl -LO "https://dl.k8s.io/release/$(curl -Ls https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && chmod +x kubectl && sudo mv kubectl /usr/local/bin/

kind create cluster --name pmg-lab
kubectl apply -f k8s/namespace.yaml
kubectl -n payments create secret generic safedep-cloud \
  --from-literal=SAFEDEP_API_KEY="$SAFEDEP_API_KEY" \
  --from-literal=SAFEDEP_TENANT_ID="$SAFEDEP_TENANT_ID"
```

Jobs in stock images (an init container copies pmg in):

```bash
kubectl apply -f k8s/npm-job.yaml
kubectl -n payments wait --for=condition=complete job/checkout-build --timeout=180s
kubectl -n payments logs job/checkout-build -c build

kubectl apply -f k8s/pip-job.yaml
kubectl -n payments wait --for=condition=complete job/ml-train --timeout=240s
kubectl -n payments logs job/ml-train -c train
```

A pod running the pmg image from the Docker step, standing in for an agent that installs packages at runtime:

```bash
kind load docker-image hackhour-node:pmg --name pmg-lab
kubectl apply -f k8s/agent-runtime-pod.yaml
kubectl -n payments logs -f coding-agent
```

In the dashboard: cluster `pmg-lab` with workloads `payments/checkout`, `payments/ml-train` and `payments/coding-agent`.

## 9. One policy for every layer

1. Block a clean package for your whole tenant. Use the CLI, or add the rule on the policy page at app.safedep.io:

```bash
safedep policy rule create --block pkg:npm/left-pad --reason "hack hour: blocked by policy"
```

2. Enforce it on your machine:

```bash
pmg cloud sync --require-policy
mkdir -p /tmp/pmg-policy && cd /tmp/pmg-policy && npm init -y
npm install --no-cache --prefer-online left-pad@1.3.0      # blocked by your policy
```

3. Same rule on a PR: open the `policy-block` PR from step 6. It now fails.
4. Remove the rule, sync, and install again. It goes through:

```bash
safedep policy rule list --effect block                    # note the rule id
safedep policy rule delete <rule-id> --reason "demo done"
pmg cloud sync --require-policy
```

A block rule overrides local exceptions. A trust rule (`safedep policy rule create --trust ...`) can waive a cooldown or a non-verified finding, but never verified malware.

## 10. Production setup: what you'd actually commit

Everything above with `demo` in the name exists to show a block. These files are the ones to copy into your own repo:

| File | What it is |
|---|---|
| `.github/workflows/ci.yml` | CI with pmg as one step: OIDC or API key, pinned actions, no dependency cache (so every download is checked) |
| `.github/workflows/release.yml` | Builds the base image and the app image, smoke-tests them, pushes to GHCR |
| `docker/base.Dockerfile` | Company base image: Node 22 slim + CA certificates + pmg system install |
| `docker/app.Dockerfile` | The app, `FROM` the base, non-root, API key passed only as a build secret |
| `deploy/k8s/` | Kustomize base and a `prod` overlay: Deployment with pmg locked on through a managed config |

See [deploy/README.md](deploy/README.md) to build and deploy it locally.

## 11. See everything in one place

At app.safedep.io you can now see your laptop, your agent, CI runs, Docker builds, Kubernetes workloads, PR scans and policy hits, all in one view. From the terminal:

```bash
safedep endpoint list                  # every machine, CI job, image and workload
safedep policy decision list           # what the policy blocked, and where
```

---

## Troubleshooting

| Problem | Fix |
|---|---|
| Test package installs without a block | Cache. `npm cache clean --force` / `pip cache purge`, retry with `--no-cache`. Check `type npm` shows pmg. |
| `safedep: command not found` | Open a new terminal, or `exec $SHELL -l` |
| Setup stops with `EXISTING_INSTALL` | Run the removal commands it prints, then `safedep setup install` again |
| Setup stops with `NO_KEYCHAIN` | `safedep setup install --insecure-keychain-fallback` |
| Anything looks off on your machine | `safedep setup status`, then `safedep setup install` to repair |
| venv fails on Ubuntu/WSL | `sudo apt install python3-venv` |
| `authorization_failed` in Docker/Kubernetes/CI | Wrong key or tenant in `.env` or the Secret. Create a new key and set it again. |
| Cloud rule not applied yet | `pmg cloud sync --require-policy` (otherwise pmg refreshes every ~5 min) |
| `socket hang up` in Docker/Kubernetes | Slim base image without CA certificates. Use `node:22` / `python:3.12`. |
| Pod `CreateContainerConfigError` | The `safedep-cloud` Secret is missing in the `payments` namespace |
| Pod `ErrImageNeverPull` | `kind load docker-image hackhour-node:pmg --name pmg-lab` |
| Workflows don't run on your fork | Actions tab → Enable workflows |
| TLS errors behind a corporate proxy | `pmg setup cert install` |

## Cleanup

```bash
rm -rf /tmp/pmg-npm /tmp/pmg-pip /tmp/pmg-cooldown /tmp/pmg-policy
kind delete cluster --name pmg-lab
safedep setup uninstall          # removes pmg, vet, the shell setup and the MCP entries
```

## Links

- SafeDep CLI: https://github.com/safedep/cli
- pmg (open source): https://github.com/safedep/pmg
- vet (open source): https://github.com/safedep/vet
- SafeDep docs: https://docs.safedep.io
- GitHub App: https://docs.safedep.io/apps/github/overview
- MCP server: https://docs.safedep.io/apps/mcp/overview

Maintain an open-source project? Ask us about SafeDep for OSS.

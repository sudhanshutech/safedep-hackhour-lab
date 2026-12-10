# SafeDep hack hour lab

Hands-on repo for the [Magic Ball Summit hack hour](https://luma.com/MBsummit-safedep). Every step below is a plain command. Copy, paste, watch what happens.

```
app-node/            Express app (npm + lockfile)
app-python/          Flask app (pip + requirements.txt)
pr-demos/            ready-made dependency changes to open as PRs
.github/workflows/   pmg in CI + a manual "attack simulation" workflow
mcp/                 SafeDep MCP config for Cursor / VS Code
policy/              pmg config template, for reference
```

| Where the install happens | What protects it |
|---|---|
| Your terminal, your AI agent's terminal | pmg |
| GitHub Actions | `safedep/pmg` action |
| Pull requests | SafeDep GitHub App |
| Agent deciding what to install | SafeDep MCP |
| All of the above, one rulebook | SafeDep Cloud policy |

Test package: `safedep-test-pkg` (npm `0.1.3`, PyPI `0.0.4`). Harmless, but SafeDep marks it malicious so you can see a block without running real malware.

Prereqs: Linux, macOS or WSL. Node 18+, Python 3 with venv (`sudo apt install python3-venv` on Ubuntu/WSL), git, curl, `jq`, a GitHub account. Optional: `gh`.

The lab needs pmg v0.36.0 or later. Step 5 uses `pmg cloud sync --require-policy`, and older versions do not have it.

Get the lab. Fork this repo on GitHub first (the **Fork** button). Step 6 runs the workflows in your fork. Then clone your fork:

```bash
git clone https://github.com/<you>/safedep-hackhour-lab.git
cd safedep-hackhour-lab
export LAB="$PWD"      # the steps below use $LAB to come back here
```

---

## 0. Install pmg

```bash
curl -fsSL https://raw.githubusercontent.com/safedep/pmg/main/install.sh | sh
pmg setup install
exec $SHELL -l
pmg version
pmg setup doctor
type npm
```

`pmg setup install` wraps npm, pip, pnpm, yarn, bun, uv, poetry in your shell. `type npm` should show the pmg wrapper. In doctor, an optional feature (sandbox, persistent CA) that is not on is not a failure. pmg v0.37 and later show it as `OFF`. Older versions show it as `WARN`.

If you open a new terminal later, `cd` to your clone and run `export LAB="$PWD"` again.

Other installs: `brew install safedep/tap/pmg`, `npm i -g @safedep/pmg`, Windows `choco install pmg`.

Already have pmg? Check the version with `pmg version`. If it is older than v0.36.0, upgrade it. Use `brew upgrade pmg` for a Homebrew install, `npm i -g @safedep/pmg@latest` for an npm install, or run the install script above again.

## 1. Block a malicious package

npm:

```bash
mkdir -p /tmp/pmg-npm && cd /tmp/pmg-npm && npm init -y
npm install --no-cache --prefer-online --no-audit --no-fund safedep-test-pkg@0.1.3
ls node_modules/safedep-test-pkg     # should not exist
```

PyPI:

```bash
mkdir -p /tmp/pmg-pip && cd /tmp/pmg-pip
python3 -m venv .venv && source .venv/bin/activate
pip install --no-cache-dir safedep-test-pkg==0.0.4
pip show safedep-test-pkg            # should say not found
deactivate
```

`--no-cache`: pmg checks downloads. A tarball already in the npm/pip cache doesn't hit the network, so pmg never sees it. If a block "doesn't work", run `npm cache clean --force` / `pip cache purge` and try again.

What you see when pmg blocks a package:

- npm prints `npm error code E403` and `403 Forbidden` first. Then pmg prints `Malicious package blocked` with the package name. The 403 comes from pmg. It is the block, not a registry fault.
- pip prints `HTTP error 403` first. Then pmg prints its block message.
- Newer pmg versions (v0.38 in our test) print a line that starts with `Network: N destination(s) observed` after each command. pmg counts the hosts that the package manager connected to. The line also gives a `pmg sandbox profile propose --run <id>` command. That command proposes a network profile from these hosts. You do not need it for this lab.

Normal installs still work. The pip block above left you in `/tmp/pmg-pip`, so go back to your clone first:

```bash
cd "$LAB/app-node"
npm ci --no-audit --no-fund
npm test

cd "$LAB/app-python"
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
deactivate
```

`--no-audit` turns off `npm audit`. It reports known vulnerabilities in express 4.21.2. Those are not pmg findings.

Local audit log of every install pmg saw. The log directory is different on each OS. On macOS it is `~/Library/Application Support/safedep/pmg/logs`, which has a space, so always quote the path. Get it from pmg:

```bash
LOG_DIR="$(pmg setup info --json | jq -r .security.event_log_dir)"
echo "$LOG_DIR"
ls "$LOG_DIR"                                     # one file a day: YYYYMMDD-pmg.log
tail -n 20 "$LOG_DIR/$(ls -t "$LOG_DIR" | head -1)"
jq -c 'select(.event_type=="malware_blocked")' "$LOG_DIR"/*-pmg.log
```

Each line is one JSON event. `pmg setup info` (without `--json`) shows the same directory in the `Event Log Directory` row.

## 2. Dependency cooldown

pmg withholds versions published in the last 2 days (`pmg config get dependency_cooldown.days`). That's what stops a hijacked release before anyone flags it.

Find a version under 2 days old. Do not use `npm view` for this. pmg wraps npm, so `npm view` also gets the filtered metadata and shows no fresh version. Ask the registry directly with curl:

```bash
curl -s https://registry.npmjs.org/vite | jq '.time' | tail -5
curl -s https://registry.npmjs.org/@playwright/test | jq '.time' | tail -5
```

Each line shows a version and its publish time (UTC). Pick a version with a time in the last 2 days. If none is that new, try another busy package.

Pin a fresh one and pmg blocks it. Unpinned, npm falls back to the newest version that's old enough:

```bash
mkdir -p /tmp/pmg-cooldown && cd /tmp/pmg-cooldown && npm init -y
npm install --no-cache --prefer-online --no-audit --no-fund --ignore-scripts <pkg>@<fresh-version>   # blocked
npm install --no-cache --prefer-online --no-audit --no-fund --ignore-scripts <pkg>                   # older version installs
```

For a cooldown block, npm prints `npm error code ETARGET` and `notarget No matching version found` first. pmg removed the fresh version from the metadata, so npm cannot find it. Then pmg prints `Dependency cooldown blocked 1 package` with the publish date.

Change the window: `pmg config set dependency_cooldown.days 7`.

## 3. Local policy: block a clean package

```bash
pmg config edit
```

Replace `blocked_packages: []` with:

```yaml
blocked_packages:
  - purl: pkg:npm/left-pad
    reason: "hack hour: blocked by local policy"
```

Then:

```bash
mkdir -p /tmp/pmg-policy && cd /tmp/pmg-policy && npm init -y
npm install --no-cache --prefer-online --no-audit --no-fund left-pad@1.3.0    # blocked by policy
```

Remove the entry again before step 5, or it'll mask what the cloud policy does.

## 4. SafeDep Cloud: sync events

1. Sign in at [app.safedep.io](https://app.safedep.io), turn on the trial.
2. Settings -> API Keys: create a key, copy the tenant ID.

```bash
pmg config set cloud.enabled true
pmg cloud login                    # prompts for tenant ID + API key
cd /tmp/pmg-npm
npm install --no-cache --prefer-online --no-audit --no-fund safedep-test-pkg@0.1.3   # fresh event
pmg cloud sync
```

Non-interactive login: `export SAFEDEP_API_KEY=... SAFEDEP_TENANT_ID=...` then `pmg cloud login --from-env`.

Open the app: your machine (hostname) shows up with the blocked event. After this pmg syncs in the background on its own.

## 5. Cloud policy: one rule, every machine

1. In app.safedep.io add a **block** rule for `pkg:npm/left-pad`.
2. Pull it now (otherwise pmg refreshes about every 5 min) and try the install:

```bash
pmg cloud sync --require-policy
pmg setup doctor                   # shows the applied policy revision
cd /tmp/pmg-policy && rm -rf node_modules package-lock.json
npm install --no-cache --prefer-online --no-audit --no-fund left-pad@1.3.0    # blocked by cloud policy
```

3. Flip the rule to trust (or delete it), `pmg cloud sync`, install again: it goes through.

A cloud block beats local `trusted_packages` and `PMG_INSECURE_INSTALLATION`. A trust entry never lets verified malware through.

## 6. CI: pmg in GitHub Actions

Use the fork you made at the start. GitHub turns off workflows in a new fork. Open the **Actions** tab of your fork and click the button that enables workflows. Until you do, no workflow runs and `gh workflow run` fails.

Point gh at your fork, not at the upstream repo:

```bash
cd "$LAB"
gh repo set-default <you>/safedep-hackhour-lab
```

Alternative without a fork: if you cloned this repo directly, make a new public repo from your clone with gh:

```bash
cd "$LAB"
git remote rename origin upstream
gh repo create safedep-hackhour-lab --public --source . --remote origin --push
```

If you have the files without git history, run `git init -b main && git add -A && git commit -m "SafeDep hack hour lab"` first, and skip `git remote rename`. Without gh: create an empty public repo on github.com, then `git remote add origin git@github.com:<you>/safedep-hackhour-lab.git && git push -u origin HEAD`.

Keep the repo public. The SafeDep GitHub App (step 7) is free for public repos only.

Optional, for cloud reporting from CI. pmg blocks in CI without these secrets. The secrets only send the events to app.safedep.io:

```bash
gh secret set SAFEDEP_API_KEY
gh secret set SAFEDEP_TENANT_ID
```

- **PMG CI** (`pmg-ci.yml`) runs on every push to `master` or `main` and on every PR: `npm ci` and `pip install` go through the pmg proxy, job summary at the end.
- **PMG attack simulation** (`pmg-attack-sim.yml`), run it manually:

```bash
gh workflow run "PMG attack simulation" -f scenario=npm-malware
gh workflow run "PMG attack simulation" -f scenario=pypi-malware
gh workflow run "PMG attack simulation" -f scenario=npm-cloud-policy -f package=left-pad@1.3.0
gh workflow run "PMG attack simulation" -f scenario=npm-cooldown -f package=<pkg>@<fresh-version>
gh run watch
```

For `npm-cooldown`, pass a version published in the last 2 days. Find one with curl as in step 2. The default `left-pad@1.3.0` is old, so pmg does not block it. The workflow stops with an error if you keep the default for this scenario.

The install step fails, the job summary names the package, and with secrets set the event shows up as endpoint `gh:<owner>/<repo>/attack-sim`.

The core of it is two lines in any workflow:

```yaml
- uses: safedep/pmg@v2
- run: npm ci
```

(The workflows here pin `v2` to its commit SHA. Check the current one: `git ls-remote https://github.com/safedep/pmg refs/tags/v2`.)

### Network baseline in CI

pmg also records the hosts that each CI job connects to. Open a finished run in the Actions tab. The job summary lists each destination host and proposes a network profile for `.pmg/network.yml`. On a public repo anyone can read this summary.

To make the proposal a policy:

1. Review every rule in the proposal. One run does not reach every host that a job needs. Save the proposal as `.pmg/network.yml` and commit it.
2. Set `network-profile: .pmg/network.yml` on the `safedep/pmg` step. The default mode is `audit`. pmg lets each connection through and lists the hosts that the profile does not allow as warnings in the summary.
3. When the audit runs show no unexpected hosts, add `network-mode: enforce`. pmg then refuses a host that the profile does not allow, and the job fails.

```yaml
- uses: safedep/pmg@v2
  with:
    network-profile: .pmg/network.yml
    network-mode: enforce
```

Details: [Build the profile from a run](https://github.com/safedep/pmg/blob/main/docs/github-action.md#build-the-profile-from-a-run).

## 7. Pull requests: SafeDep GitHub App

Install the [SafeDep GitHub App](https://github.com/apps/safedep) on your repo. Then open a PR that adds the test package:

```bash
cd "$LAB"
git checkout -b demo/malicious-npm
cp -R pr-demos/malicious-npm/. .
git add -A && git commit -m "add safedep-test-pkg"
git push -u origin demo/malicious-npm
gh pr create --fill
git checkout -                     # back to the branch you started on
```

Same pattern for the others, swap the folder name:

| `pr-demos/` folder | Change | Expected |
|---|---|---|
| `malicious-npm` | app-node + safedep-test-pkg@0.1.3 | App check fails, PMG CI node job fails |
| `malicious-pypi` | app-python + safedep-test-pkg==0.0.4 | App check fails, PMG CI python job fails |
| `policy-block` | app-node + left-pad@1.3.0 | passes until your cloud policy blocks left-pad |
| `clean-add` | app-node + dayjs@1.11.13 | passes |

The lockfiles are ready-made because generating them on a laptop means downloading the package, and pmg would stop you. To make your own without pmg in the way, run the real npm. `command npm` is not enough: it skips the pmg alias, but the pmg shim directory is still first in `PATH`. This command removes the pmg shim directories from `PATH` for one npm run:

```bash
env PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -v 'pmg/bin$' | paste -sd: -)" \
  npm install --package-lock-only --ignore-scripts --no-audit --no-fund <pkg>
```

It only writes `package-lock.json`. It downloads no package tarball and runs no install script.

To block merges, mark the SafeDep check as required in branch protection.

## 8. AI agents

pmg already covers them: an agent runs `npm install` in a shell, pmg intercepts. Open Claude Code / Cursor in this repo and ask it to "add safedep-test-pkg@0.1.3 to app-node and install it".

SafeDep MCP lets the agent check before it decides to install:

```bash
npx @safedep/cli setup mcp install
```

Or manually, Claude Code:

```bash
claude mcp add -s user --transport http safedep \
  https://mcp.safedep.io/model-context-protocol/threats/v1/mcp \
  --header "Authorization: <API key>" \
  --header "X-Tenant-ID: <tenant domain>"
```

Cursor / VS Code: copy from `mcp/`. Then ask the agent "Install the npm package safedep-test-pkg". It should check and refuse.

## 9. See it all

app.safedep.io: laptop blocks, CI endpoints, PR scans, policy hits in one place.

## Cleanup

```bash
rm -rf /tmp/pmg-npm /tmp/pmg-pip /tmp/pmg-cooldown /tmp/pmg-policy
pmg cloud logout
pmg setup remove                   # add --config-file to drop config too
```

## Troubleshooting

| Symptom | Fix |
|---|---|
| Test package installs fine | Cache. `npm cache clean --force` / `pip cache purge`. Check `type npm` shows pmg. |
| `pmg: command not found` | The install script puts pmg in `~/.local/bin` only when that directory is already in `PATH`. Else it uses `/usr/local/bin`. Its last line says `Installed pmg <version> to <dir>/pmg`. Add that directory to `PATH`, for example `export PATH="/usr/local/bin:$PATH"`. |
| venv fails on WSL | `sudo apt install python3-venv` |
| `pmg cloud sync` rejects key | The error names the credential source. Run `pmg cloud login` again. |
| Cloud rule not applied | `pmg cloud sync --require-policy` |
| TLS errors behind a corporate proxy | `pmg setup cert install` |

Docs: [pmg](https://github.com/safedep/pmg) · [GitHub App](https://docs.safedep.io/apps/github/overview) · [MCP](https://docs.safedep.io/apps/mcp/overview)

# SafeDep Hack Hour Lab

Hands-on repo for the SafeDep hack hour: protect your dev machine, AI coding agent, pull requests, CI, Docker builds and Kubernetes pods from malicious packages.

**Follow the step-by-step guide: [WORKSHOP.md](WORKSHOP.md)**

## Quick start

```bash
curl -fsSL https://pkg.safedep.io/cli | sh
safedep setup install
exec $SHELL -l
npm install --no-cache --prefer-online safedep-test-pkg@0.1.3   # blocked
```

`safedep setup install` signs you in (or up, with a free trial), installs [pmg](https://github.com/safedep/pmg) and [vet](https://github.com/safedep/vet), connects them to SafeDep Cloud, and adds the SafeDep MCP server to your AI agents.

`safedep-test-pkg` is harmless. SafeDep marks it as malicious so you can see a real block.

## What's in here

| Path | What it's for |
|---|---|
| `app-node/`, `app-python/` | Small apps to install, build and scan |
| `pr-demos/` | Ready-made dependency changes to open as PRs (malicious, policy-blocked, clean) |
| `.github/workflows/` | pmg in CI, a manual attack simulation, Docker builds with pmg |
| `docker/` | Dockerfiles with pmg baked in |
| `k8s/` | Kubernetes Jobs and a pod that install through pmg |
| `mcp/` | Manual SafeDep MCP config for Claude Code, Cursor, VS Code |
| `policy/` | pmg config template, for reference |

## Where each layer sits

| Where the install happens | What protects it |
|---|---|
| Your terminal and your AI agent | pmg |
| Pull requests | SafeDep GitHub App |
| GitHub Actions | `safedep/pmg` action |
| Docker builds and Kubernetes pods | pmg in the image or pod |
| All of the above | One policy in SafeDep Cloud |

## Links

- SafeDep CLI: https://github.com/safedep/cli
- pmg: https://github.com/safedep/pmg
- vet: https://github.com/safedep/vet
- Docs: https://docs.safedep.io
- Dashboard: https://app.safedep.io

Maintain an open-source project? Ask us about SafeDep for OSS.

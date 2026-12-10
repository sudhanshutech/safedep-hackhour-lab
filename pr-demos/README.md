# PR payloads

Ready-made dependency changes. On a new branch: `cp -R pr-demos/<name>/. .`, commit, push, open a PR (README step 7).
`malicious-*` intentionally reference `safedep-test-pkg` (harmless, flagged by SafeDep for testing).
They only live here as payloads; nothing in app-node/ or app-python/ on main depends on them.

| Payload | Changes | Expected |
|---|---|---|
| malicious-npm | app-node: + safedep-test-pkg@0.1.3 | GitHub App check fails, PMG CI node job fails |
| malicious-pypi | app-python: + safedep-test-pkg==0.0.4 | GitHub App check fails, PMG CI python job fails |
| policy-block | app-node: + left-pad@1.3.0 | passes, until you add a block rule for pkg:npm/left-pad in SafeDep Cloud |
| clean-add | app-node: + dayjs@1.11.13 | passes |

Regenerate a lockfile (no pmg in the way, metadata only). `command npm` is not enough, because the pmg shim directory is still first in `PATH`. Remove the pmg shim directories from `PATH` for one npm run:

```bash
env PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -v 'pmg/bin$' | paste -sd: -)" \
  npm install --package-lock-only --ignore-scripts --no-audit --no-fund --save-exact <pkg>
```

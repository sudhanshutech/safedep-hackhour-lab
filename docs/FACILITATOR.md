# Facilitator run sheet (60 min)

Maps the hack hour flow to README steps. Times are a budget, not a script.

| Min | Flow step | What you do | README |
|---|---|---|---|
| 0-5 | 1. What we do and why | Recent hits (Shai-Hulud, litellm 1.82.8, telnyx). Install = arbitrary code exec. | README table "Where the install happens / What protects it" (top of the README) |
| 5-10 | 2. Threat protection flow | Threat intel -> cooldown -> sandbox (opt-in) -> audit log. Malicious vs suspicious vs cooldown. | README 1 + 2 on your screen |
| 10-15 | 3. Walkthrough | Fresh terminal: install, doctor, block, events. | README 0, 1, audit log |
| 15-25 | 4. Hands-on setup | Everyone: install pmg, sign in to app.safedep.io, trial on. Bring-your-own-repo folks run `npm install` in their repo. | README 0, 1 |
| 25-30 | 5. Flag + sync to cloud | Login, sync, find the event in the app. | README 4 |
| 30-40 | 6. CI + GitHub App | Push repo, install app, open bad PR, run attack sim. Start PRs early, Actions take a minute. | README 6, 7 |
| 40-47 | 7. Policy | Block rule for left-pad in the app, enforce locally, then on a PR. | README 5, 7 (`policy-block`) |
| 47-52 | 8. MCP (optional) | Only if the room is ahead. | README 8 |
| 52-55 | 9. Review in app | Laptop + CI + PR results in one view. | app.safedep.io |
| 55-60 | 10. Feedback | OSS maintainers -> SafeDep for OSS. Others -> event discount (TBC). | |

## Before the session

- [ ] Walk README 0-5 on a clean WSL/Linux and a Mac. Note anything that fails.
- [ ] Confirm `safedep-test-pkg@0.1.3` / `==0.0.4` still flagged (README step 1).
- [ ] Keep this repo public so attendees can fork it (README "Get the lab" and step 6). Remind them to enable workflows in the Actions tab of the fork.
- [ ] Pre-create the trial flow and check how long activation takes; if slow, hand out a shared demo tenant.
- [ ] Conference wifi: pre-warm nothing. Cached tarballs bypass pmg, so attendees need network. Have a hotspot.
- [ ] Confirm the team-plan discount / OSS offer and a redemption link.
- [ ] Check the policy page name/path in the app UI matches what README step 5 says.

## Common room problems

- Windows without WSL: pmg works in PowerShell (MSI or `choco install pmg`). Same commands, except the venv/`/tmp` bits.
- Corporate laptops with MITM proxies: pmg injects its own CA per run; if installs fail on TLS, `pmg setup cert install`.
- "It didn't block": almost always the npm/pip cache. `npm cache clean --force`.

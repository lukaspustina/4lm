# Spec: daemon update fixes — stop/start race, omlx reinstall Python, daemon network docs

Status: Done
Created: 2026-12-21
Finished: 2026-12-21

## Goal

`sudo 4lm stop && sudo 4lm start` and `4lm stop backend && 4lm start backend` leave the backend
loaded even when launchd keeps listing the booted-out job for a while, because both stop paths
return only once launchd no longer lists the job; the omlx reinstall in `install.sh` never passes
`--python` together with `--force`, reuses the existing venv when its Python matches the pinned
one and recreates it on the pinned Python only when it differs; `docs/setup.md` names the daemon
account's outbound HTTPS needs and the alternative pipx venv location. The loop command of
`specs/features/daemon-update-fixes/bug.md` exits 0.

## Non-goals

- `restart` (daemon `bin/4lm:2592`, GUI `service_restart` `bin/4lm:422`) is unchanged: it kickstarts a loaded job and never boots it out, so it has no bootout race.
- `autostart disable` (`bin/4lm:2083`) keeps its unawaited bootout: nothing in that command starts the job afterwards.
- The `requirements.txt` packages keep `pipx install --python … --force` (`install.sh:339`, `bin/4lm:931`): the intent scopes the reinstall fix to `install_omlx`.
- `start` gains no handling for a job that is being removed: the fix waits in `stop`.

## Context and constraints

- Bash scripts start with `set -euo pipefail`; `just lint` runs the pinned `$HOME/.local/bin/shellcheck` 0.12.0 and `shfmt -i 2 -ci -d`. The test contract is `just harness-verify` (lint, syntax, plist-lint, yaml-lint, bats).
- Daemon stop is `daemon_dispatch` `stop)` (`bin/4lm:2584-2590`), running as root; it may call only `launchctl` on `system/com.4lm.backend`, never read the account's files (`CLAUDE.md`, Daemon mode).
- GUI stop is `service_stop` (`bin/4lm:411-420`), used by `cmd_stop` (`bin/4lm:1976`, callers `|| rc=1`) and `cmd_uninstall` (`bin/4lm:1911-1912`, under `set -e`). Its target is `${LAUNCHD_DOMAIN}/<label>`; `is_loaded` (`bin/4lm:149`) is the existing listing probe.
- Wall-clock poll budgets follow the `BACKEND_POLL_SECS` pattern (`bin/4lm:49`: a `readonly` default that tests override via env).
- `install_omlx` (`install.sh:377-386`) and its callers (`install.sh:390-404`); the omlx venv sits under `pipx environment --value PIPX_LOCAL_VENVS`, the pattern `omlx_installed_commit` (`install.sh:353`) already reads, and its Python shows as `<venvs>/omlx/lib/python<X.Y>`. `PIPX_PYTHON` is the pinned interpreter (`install.sh:303-306`).
- pipx 1.19.2 ignores `--python` under `--force` and reuses the venv (`pipx/commands/install.py:724`); `pipx reinstall` reuses the original spec, so it cannot move omlx to a new `OMLX_GIT_REF`.
- The native-kernel build env `OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1` applies when `metal_works` (`install.sh:379-381`).
- Test seams: `tests/test_daemon_cli.bats` (root `stop`/`start` with `id`/`sudo` stubs), the `launchctl` stub `tests/helpers/launchctl` (stateless today), `tests/test_install_idempotent.bats` (its own `pipx` and `python3.12` stubs; reinstall tests at `:145`, `:158`, `:214` assert `--force`).
- `docs/setup.md` "Running as a system daemon", Prerequisites at `docs/setup.md:302-313`. Public repo: generic wording only, no host names, account names or personal setup.

## Requirements

1. The loop command under `## Loop` in `specs/features/daemon-update-fixes/bug.md` (the `bash <<'LOOP' … LOOP` block), run from the repository root, exits 0 and prints only `PASS` lines: `PASS 1a daemon stop+start`, `PASS 1b GUI stop+start`, `PASS 2 (3.12 venv) …`, `PASS 2 (3.11 venv) …`, `PASS 3 docs/setup.md`. Today it exits 1 with seven `FAIL` lines.
2. Daemon `sudo 4lm stop` returns only once `launchctl print system/com.4lm.backend` fails, polling within a bounded wall-clock wait; when the bound passes with the job still listed it exits non-zero with a message that names the job and says to retry `sudo 4lm stop`.
3. GUI `service_stop` returns only once `is_loaded <label>` fails, within the same bound; when the bound passes it prints a warning naming the label and returns 1 (so `4lm stop` exits non-zero and `4lm uninstall` stops before removing anything further).
4. The stop wait bound is 60 s, polled every 0.5 s, overridable for tests through an env variable in the `BACKEND_POLL_SECS` pattern.
5. When omlx must be reinstalled (other commit, unreadable commit, or missing native kernels with a working Metal Toolchain) and the venv's `lib/python<X.Y>` matches the major.minor of `PIPX_PYTHON` or cannot be read, `install.sh` runs exactly one `pipx install --force <spec>` without `--python` and no `pipx uninstall omlx`.
6. Only when the venv's `lib/python<X.Y>` is read and differs from `PIPX_PYTHON`'s major.minor, `install.sh` runs `pipx uninstall omlx` and then `pipx install --python "${PIPX_PYTHON}" <spec>` without `--force`.
7. No `pipx install` of omlx combines `--python` with `--force`; both reinstall paths and the first install carry `OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1` when `metal_works`, and none when it does not.
8. `docs/setup.md`, daemon Prerequisites, states that the daemon account needs outbound HTTPS to `github.com`, `pypi.org` and `files.pythonhosted.org` for install and update, why (an application firewall that prompts per user cannot prompt a hidden account, and the install then hangs in `git fetch` until it times out), and that its pipx venvs may live under `~/Library/Application Support/pipx/venvs`; generic wording only.
9. `just harness-verify` passes, with the bats reinstall tests in `tests/test_install_idempotent.bats` asserting the calls of requirements 5 to 7 instead of today's `--force` with `--python`.

## Phases

## Phase 1 — Stop waits for launchd, omlx reinstall honours the pinned Python, daemon network docs

**Depends on:** none
**Requirements:** 1, 2, 3, 4, 5, 6, 7, 8, 9

Builds the bounded wait into both stop paths of `bin/4lm`, the venv-Python check and the two
reinstall paths into `install.sh` §9b, and the prerequisite lines into `docs/setup.md`. The seams:
a stateful `launchctl` stub (a booted-out job stays listed for a few `print` calls) in the bats
suite for `4lm stop`/`start` in both domains, the `pipx`/`python3.12` stubs of
`tests/test_install_idempotent.bats` extended with the venv's `lib/python<X.Y>`, and a docs check.
Demonstrable through the bug's loop command and `just harness-verify`.

### Test Scenarios

GIVEN a daemon install whose job launchd keeps listing for three `print` calls after `bootout` WHEN root runs `4lm stop` and then `4lm start` THEN both exit 0 and the launchctl log ends with `bootstrap system <daemon plist>`, not a failed `kickstart`.
GIVEN a daemon job that stays listed past the stop bound WHEN root runs `4lm stop` THEN it exits non-zero and its output names `system/com.4lm.backend` and `sudo 4lm stop`.
GIVEN a GUI install whose backend job stays listed for three `print` calls after `bootout` WHEN `4lm stop backend` then `4lm start backend` run THEN the job is bootstrapped again and loaded afterwards.
GIVEN a GUI job that stays listed past the stop bound WHEN `4lm stop backend` runs THEN it exits non-zero with a warning naming `com.4lm.backend`.
GIVEN omlx installed at another commit in a venv with `lib/python3.12` and `PIPX_PYTHON` 3.12 WHEN `install.sh` runs THEN pipx sees exactly `install --force <omlx spec at OMLX_GIT_REF>` and no `uninstall omlx`, and install.sh exits 0.
GIVEN the same with a venv on `lib/python3.11` WHEN `install.sh` runs THEN pipx sees `uninstall omlx` followed by `install --python <PIPX_PYTHON> <omlx spec>`, never `--force` with `--python`.
GIVEN a working Metal Toolchain WHEN either reinstall path runs THEN the omlx install carries `kernel=1 nocache=1`.
GIVEN `docs/setup.md` WHEN the daemon Prerequisites are read THEN they name `github.com`, `pypi.org`, `files.pythonhosted.org` and `~/Library/Application Support/pipx/venvs`.

## Decision log

- H2 refuted: `kickstart -k` on a loaded system job succeeds; the failure needs the preceding stop (loop with `stop` removed passed 1a).
- H3 refuted: `_prepare` as the account succeeds before the failing kickstart; the error is the kickstart's.
- `pipx reinstall --python` rejected as the omlx fix: it reinstalls the original spec, so it would not move omlx to a new `OMLX_GIT_REF`.
- Unconditional `pipx uninstall omlx` before install rejected (operator, grant daemon-update-fixes/grant-1, 2026-12-21): a failed install must leave the working omlx in place.
- The fix waits in `stop` rather than making `start` handle a job being removed: one place per domain, and `stop` returning means stopped.
- Wait bound 60 s polled every 0.5 s, env-overridable for tests like `BACKEND_POLL_SECS`; launchd took up to ~20 s to drop a ~100 GiB omlx job on a real host, so 30 s left too little margin (operator, 2026-12-21)
- On bound expiry daemon stop exits non-zero and GUI `service_stop` returns 1 instead of reporting stopped (agent default, confirmed by operator, 2026-12-21)
- An unreadable venv Python takes the `--force` path, never the uninstall path, so a failed install keeps the listed omlx (agent default, confirmed by operator, 2026-12-21)
- Non-goal "`restart` unchanged": names no defect, restart kickstarts and never boots out (agent default, confirmed by operator, 2026-12-21)
- Non-goal "`autostart disable` keeps its unawaited bootout": names no defect, nothing starts the job afterwards in that command (agent default, confirmed by operator, 2026-12-21)
- Non-goal "`requirements.txt` packages keep `--python … --force`": names no defect, the intent scopes the reinstall fix to `install_omlx` (agent default, confirmed by operator, 2026-12-21)
- Non-goal "`start` gains no handling for a job being removed": names no defect, the wait in `stop` removes the race (agent default, confirmed by operator, 2026-12-21)

- Revised through grant daemon-update-fixes/grant-3: wait bound 60 s, every other agent default confirmed (operator via coord-4lm, 2026-12-21)
- Ready without operator halt under intent grant daemon-update-fixes/grant-2: no trigger held (spec reader, 2026-12-21)

## Open decisions

None.

## Out of scope

- The reported failure, loop, hypotheses and root cause: `specs/features/daemon-update-fixes/bug.md`.

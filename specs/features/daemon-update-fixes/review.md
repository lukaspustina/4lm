## a75d761..408a5da

### Reader

COUNTS blockers=0 majors=0 minors=1
LENSES Engineering, Testing
MINOR | tests/test_daemon_update_fixes_c4.bats:14 | The 0.5 s poll-interval check cannot fail: it greps the whole of bin/4lm for `sleep 0.5`, which also appears at other sites. | Change `sleep 0.5` in `wait_unlisted` (bin/4lm:157) to `sleep 5`. The test still passes because of `sleep 0.5` at bin/4lm:333 and bin/4lm:415 (the service_start readiness poll).

```quote tests/test_daemon_update_fixes_c4.bats:14
  run grep -E 'sleep 0\.5' "${BIN}"
```

```quote bin/4lm:415
      sleep 0.5
```

Traced and found sound:
- `wait_unlisted` (bin/4lm:153-160): the bound check under `set -e`, its `&&` list and its return codes.
- `service_stop` returning 1. In `cmd_stop`, `backend` exits non-zero through `set -e` and `all` collects the failure through `|| rc=1`. `cmd_uninstall` aborts before removing `~/.local/bin/4lm`.
- Daemon `stop` dying with the job name and the retry hint.
- `reinstall_omlx` and `omlx_venv_python` (install.sh) for 3.12/3.11 venvs and for an unreadable venv Python. `PIPX_PYTHON` is always `python3.12` or `python3.11`, so `${PIPX_PYTHON#python}` gives X.Y.
- The first install still passes `--python`. The kernel env is carried on all three paths.
- The stateful launchctl stub and its reset in setup.bash.
### Spec reader

COUNTS blockers=0 majors=0 minors=0
REQUIREMENTS met=9 partial=0 missed=0 contradicted=0

I checked requirements 1 to 9 of Phase 1 against the code at 408a5da and found no divergence. Rules 1 and 2 report nothing, because `specs/features/daemon-update-fixes/bug.md` exists (Rule 3).

The traces:
- Daemon `stop`: `daemon_dispatch` `stop)` calls `launchctl bootout`, then `wait_unlisted "${job}"`, which loops on `launchctl print` every 0.5 s. Once `STOP_WAIT_SECS` (default 60, overridable through env) runs out, it dies with "system/com.4lm.backend still listed after 60s — retry: sudo 4lm stop".
- GUI `service_stop`: it waits the same way. When the bound runs out it warns with the label and returns 1. Under `set -e`, that ends `cmd_uninstall` before it removes `~/.local/bin/4lm`.
- omlx reinstall (`reinstall_omlx`): `PIPX_PYTHON` is always `python3.12` or `python3.11`, so `${PIPX_PYTHON#python}` gives its major.minor.
  - Venv on `lib/python3.12` with `PIPX_PYTHON` `python3.12`: one `install --force <spec>`.
  - Venv on `lib/python3.11`: `uninstall omlx`, then `install --python python3.12 <spec>`.
  - Venv Python unreadable (pipx environment fails, or the glob matches nothing): empty string, so `--force`.
  - The kernel env is on every call when `metal_works`.
- `docs/setup.md`: the daemon Prerequisites name the three hosts, the firewall reason, the `git fetch` hang and `~/Library/Application Support/pipx/venvs`.
- Tests: the reinstall tests in `tests/test_install_idempotent.bats` now assert `^install --force`, no `--python` and no `uninstall omlx`. All 48 tests in the feature bats files, `test_install_idempotent.bats` and `test_daemon_cli.bats` pass.

### Findings


### Minors

M1 | tests/test_daemon_update_fixes_c4.bats:14 | The 0.5 s poll-interval check cannot fail: it greps the whole of bin/4lm for `sleep 0.5`, which also appears at other sites. | deferred daemon-update-fixes/review-1

### Summary

- Before refutation: 0/0/1 (blockers/majors/minors); after refutation: 0/0/1. No BLOCKER or MAJOR, so no refuter ran.
- verified 0, held 0.
- Reader: 0/0/1 after refutation. Spec reader: 0/0/0, `REQUIREMENTS met=9 partial=0 missed=0 contradicted=0`.
- Roll call: no principles declared.

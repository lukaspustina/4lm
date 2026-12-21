# Report: daemon-update-fixes

## Phase 1 — Stop waits for launchd, omlx reinstall honours the pinned Python, daemon network docs

### Criteria

| id | criterion | status | test file |
|---|---|---|---|
| C1 | Req 1: the bug.md `## Loop` command exits 0 and prints only PASS lines (1a, 1b, 2 ×2, 3) | green | tests/test_daemon_update_fixes_c1.bats |
| C2 | Req 2: daemon `sudo 4lm stop` polls `launchctl print system/com.4lm.backend` until it fails, bounded; past the bound exits non-zero naming the job and `sudo 4lm stop` | green | tests/test_daemon_update_fixes_c2.bats |
| C3 | Req 3: GUI `service_stop` waits until `is_loaded <label>` fails within the bound; past it warns naming the label and returns 1 | green | tests/test_daemon_update_fixes_c3.bats |
| C4 | Req 4: stop wait bound 60 s, polled every 0.5 s, overridable through an env variable in the `BACKEND_POLL_SECS` pattern | green | tests/test_daemon_update_fixes_c4.bats |
| C5 | Req 5: reinstall with venv `lib/python<X.Y>` matching `PIPX_PYTHON` (or unreadable) runs exactly one `pipx install --force <spec>` without `--python`, no `pipx uninstall omlx` | green | tests/test_daemon_update_fixes_c5.bats |
| C6 | Req 6: venv minor differs from `PIPX_PYTHON` → `pipx uninstall omlx` then `pipx install --python "${PIPX_PYTHON}" <spec>` without `--force` | green | tests/test_daemon_update_fixes_c6.bats |
| C7 | Req 7: no omlx `pipx install` combines `--python` with `--force`; all install paths carry `OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1` iff `metal_works` | green | tests/test_daemon_update_fixes_c7.bats |
| C8 | Req 8: `docs/setup.md` daemon Prerequisites name outbound HTTPS to github.com, pypi.org, files.pythonhosted.org, the why, and `~/Library/Application Support/pipx/venvs` | green | tests/test_daemon_update_fixes_c8.bats |
| C9 | Req 9: `just harness-verify` passes; bats reinstall tests assert req 5–7 calls instead of `--force` with `--python` | green | tests/test_install_idempotent.bats |
| C10 | Scenario: daemon job listed 3 `print` calls after bootout → `4lm stop` then `4lm start` exit 0, log ends with `bootstrap system <daemon plist>` | green | tests/test_daemon_update_fixes_c10.bats |
| C11 | Scenario: daemon job listed past the bound → `4lm stop` exits non-zero naming `system/com.4lm.backend` and `sudo 4lm stop` | green | tests/test_daemon_update_fixes_c11.bats |
| C12 | Scenario: GUI backend listed 3 `print` calls after bootout → `4lm stop backend`/`start backend` bootstraps again and is loaded | green | tests/test_daemon_update_fixes_c12.bats |
| C13 | Scenario: GUI job listed past the bound → `4lm stop backend` exits non-zero with a warning naming `com.4lm.backend` | green | tests/test_daemon_update_fixes_c13.bats |
| C14 | Scenario: other commit, venv `lib/python3.12`, `PIPX_PYTHON` 3.12 → pipx sees exactly `install --force <spec at OMLX_GIT_REF>`, no uninstall, exit 0 | green | tests/test_daemon_update_fixes_c14.bats |
| C15 | Scenario: venv `lib/python3.11` → `uninstall omlx` then `install --python <PIPX_PYTHON> <spec>`, never `--force` with `--python` | green | tests/test_daemon_update_fixes_c15.bats |
| C16 | Scenario: working Metal Toolchain → either reinstall path carries `kernel=1 nocache=1` | green | tests/test_daemon_update_fixes_c16.bats |
| C17 | Scenario: `docs/setup.md` daemon Prerequisites name github.com, pypi.org, files.pythonhosted.org, `~/Library/Application Support/pipx/venvs` | green | tests/test_daemon_update_fixes_c17.bats |

### Runs

| group | coder runs | green by | tokens | seconds |
|---|---|---|---|---|
| G1 (C2 C3 C4 C10 C11 C12 C13) | 1 + 2 | opus | 55031 | 190 |
| G2 (C5 C6 C7 C14 C15 C16) | 2 | sonnet | 32258 | 956 |
| G3 (C8 C17) | 1 | sonnet | 17745 | 14 |
| G4 (C1 C9) | 0 (no code; verified by the full contract) | — | 0 | 0 |

Notes: the C12 test errored on a missing runtime fixture (not the missing behaviour) once G1 landed; it went back to its writer once and was fixed. The C3 test's env var was renamed `STOP_POLL_SECS` → `STOP_WAIT_SECS` before the test commit to match the other tests. `tests/test_daemon_cli.bats` "root stop boots out the system job" opts into the stub's `LAUNCHCTL_DROP_ON_BOOTOUT=1` (plan G1 step 6).

### Reader

none: review reads this range

### Behavioural verification

```
$ bash <the bug.md ## Loop block>
PASS 1a daemon stop+start
PASS 1b GUI stop+start
PASS 2 (3.12 venv) install --force git+https://github.com/jundot/omlx.git@70b48f6a02321430db2276d0fd7d0454724db2a0
PASS 2 (3.11 venv) uninstall omlx;install --python python3.12 git+https://github.com/jundot/omlx.git@70b48f6a02321430db2276d0fd7d0454724db2a0
PASS 3 docs/setup.md
exit 0
$ just harness-verify
1..374, no `not ok`; exit 0
```

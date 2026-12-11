# Report: shellcheck-012

## Phase 1 — Fix the SC2337 races

### Criteria

| id | criterion | status | test file |
|---|---|---|---|
| C1 | Req 1: each of the nine SC2337 sites captures the upstream output first and greps a here-string, the capture's exit status in the condition; `bin/4lm:1718` becomes `grep -qF "${_path}" <<<"${_ollama_list}"`; script-level sites use `_`-prefixed per-site variables; `tests/test_hf_is_cached.bats:69,75,82` stay green | green | tests/test_sc2337_c1_shape.bats |
| C2 | Req 2: captures inside functions (`bin/4lm:150`, `268`) are declared `local` on their own line before the assignment | green | tests/test_c2_local_capture_split.bats |
| C3 | Req 3: shellcheck 0.12.0 (absolute path) over the `scripts` list reports no SC2337 | green | tests/c3_sc2337.bats |
| C4 | GIVEN stub `launchctl` prints `state = running`, exits 0 WHEN `is_running` THEN returns 0 | already_implemented | tests/test_c4_is_running.bats |
| C5 | GIVEN stub `launchctl` prints `state = running`, exits 1 WHEN `is_running` THEN non-zero | already_implemented | tests/test_is_running_c5.bats |
| C6 | GIVEN stub `launchctl` prints `state = waiting`, exits 0 WHEN `is_running` THEN non-zero | already_implemented | tests/test_is_running_c6.bats |
| C7 | GIVEN snapshot dir with one file WHEN `hf_is_cached` THEN passes | already_implemented | tests/test_hf_is_cached_c7.bats |
| C8 | GIVEN empty snapshot dir WHEN `hf_is_cached` THEN returns 1 | already_implemented | tests/test_hf_is_cached_c8_empty_snapshot.bats |
| C9 | GIVEN stub `find` prints a path and exits 1 WHEN `hf_is_cached` THEN returns 1 | already_implemented | tests/test_hf_is_cached_c9.bats |
| C10 | GIVEN stub `pipx list --short` prints `huggingface-hub 1.0.0`, exits 0 WHEN `install.sh` reaches the `:386` check THEN prints the installed message | already_implemented | tests/test_install_c10_hf_inject.bats |
| C11 | GIVEN stub `pipx` prints `huggingface-hub 1.0.0`, exits 1 WHEN the same check THEN not-installed branch | already_implemented | tests/test_install_c11_pipx_list_fails.bats |
| C12 | GIVEN stub `pipx` prints `open-webui-extra 1.0` WHEN the `^open-webui ` check THEN no match | already_implemented | tests/test_c12_pipx_prefix_match.bats |
| C13 | GIVEN `_ollama_list` with/without the model path WHEN the `bin/4lm:1718` check THEN matches / does not match | already_implemented | tests/test_c13_doctor_models_cached_ollama.bats |
| C14 | GIVEN shellcheck 0.12.0 WHEN over the `scripts` list THEN no SC2337 line | green | tests/test_shellcheck_sc2337_c14.bats |

### Runs

| group | coder runs | green by | tokens | seconds |
|---|---|---|---|---|
| G1 | 1 | sonnet | 21564 | 51 |

Note: `tests/test_install_c10_hf_inject.bats` failed once in the pre-fix group run under load and passed on every rerun; consistent with the SIGPIPE race SC2337 names, which this phase removes.

### Reader

`specs/features/shellcheck-012/reader.p1.md`: BLOCKER 0, AMENDMENT 0, DEFERRED 0, NIT 0.

### Behavioural verification

```
$ /opt/homebrew/bin/shellcheck bin/4lm bin/4lm-backend-start.sh bin/4lm-webui-start.sh install.sh uninstall.sh tests/lint-profiles.sh; echo rc=$?
rc=0
$ PATH=<stub launchctl: prints "state = running", exits 1> bash -c 'source bin/4lm; is_running com.4lm.backend'; echo rc=$?
rc=1
```

## Phase 2 — Pin shellcheck 0.12.0 for lint and CI

### Criteria

| id | criterion | status | test file |
|---|---|---|---|
| C1 | Req 4: `just shellcheck-setup` installs 0.12.0 to `$HOME/.local/bin/shellcheck` from the darwin.aarch64 tarball, sha256-verified, mismatch leaves target unchanged, idempotent on 0.12.0, creates the dir, `shellcheck_url` overridable, sha256 not | green | tests/test_shellcheck_setup_c1.bats |
| C2 | Req 5: `harness-setup` runs `shellcheck-setup` instead of `uv tool install shellcheck-py==0.11.0.1`; no tracked file outside `specs/` names `shellcheck-py` or `0.11.0.1` | green | tests/test_harness_setup_shellcheck_c2.bats |
| C3 | Req 6: `just lint` runs `$HOME/.local/bin/shellcheck`; missing/wrong version exits non-zero before shellcheck/shfmt with `shellcheck 0.12.0 required at <path> (found: <version or none>): run just shellcheck-setup` | green | tests/test_lint_pinned_shellcheck_c3.bats |
| C4 | Req 7: both CI matrix legs run `just shellcheck-setup` after `brew bundle`, before `just check`, no `if:` | green | tests/test_ci_shellcheck_setup_c4.bats |
| C5 | Req 8: install/pin doc lines (`README.md:121`, `docs/setup.md:9`, `docs/internals.md:21`) name 0.12.0 and `just shellcheck-setup`; mention-only lines unchanged | green | tests/test_docs_shellcheck_pin_c5.bats |
| C6 | GIVEN `$HOME/.local/bin/shellcheck` reports 0.12.0 WHEN `just lint` over clean scripts THEN exit 0 | green | tests/test_lint_c6_pinned_ok.bats |
| C7 | GIVEN it reports 0.11.0 WHEN `just lint` THEN non-zero and the `(found: 0.11.0)` message | green | tests/test_lint_c7_wrong_version.bats |
| C8 | GIVEN no `$HOME/.local/bin/shellcheck`, 0.12.0 on PATH WHEN `just lint` THEN non-zero and `(found: none)` | green | tests/test_lint_c8_missing_binary.bats |
| C9 | GIVEN a tarball with mismatching sha256 WHEN `just shellcheck-setup` THEN non-zero and target unchanged | green | tests/test_shellcheck_setup_c9_sha_mismatch.bats |
| C10 | GIVEN target already reports 0.12.0 WHEN `just shellcheck-setup` THEN downloads nothing, exit 0 | green | tests/test_shellcheck_setup_c10_idempotent.bats |
| C11 | GIVEN the tree WHEN grepping tracked files outside `specs/` for `shellcheck-py` and `0.11.0.1` THEN nothing matches | green | tests/test_no_shellcheck_py_c11.bats |
| C12 | GIVEN `.github/workflows/ci.yml` WHEN read THEN a `just shellcheck-setup` step precedes `just check`, outside any matrix condition | green | tests/test_ci_shellcheck_order_c12.bats |

### Runs

| group | coder runs | green by | tokens | seconds |
|---|---|---|---|---|
| G1 (justfile: C1, C2, C3, C6–C11) | 1 | sonnet | 21195 | 25 |
| G2 (ci.yml: C4, C12) | 1 | sonnet | 13667 | 11 |
| G3 (docs: C5) | 3 | sonnet | 16886 | 29 |

Test changes before G1 (commit 8189ca8, `Harness-Test-Change`): the C2 and C11 tests named the retired PyPI package literally, so C11 matched them; needles built from pieces, assertions unchanged.

### Reader

none: review reads this range

### Behavioural verification

```
$ ~/.local/bin/shellcheck --version | sed -n 2p     # before: uv shellcheck-py symlink
version: 0.11.0
$ just shellcheck-setup; echo rc=$?
Uninstalled 1 executable: shellcheck
rc=0
$ ~/.local/bin/shellcheck --version | sed -n 2p
version: 0.12.0
$ just shellcheck-setup; echo rc=$?                 # idempotent, no download
rc=0
$ just lint; echo rc=$?
"$HOME/.local/bin/shellcheck" bin/4lm bin/4lm-backend-start.sh bin/4lm-webui-start.sh install.sh uninstall.sh tests/lint-profiles.sh
shfmt -i 2 -ci -d bin/4lm bin/4lm-backend-start.sh bin/4lm-webui-start.sh install.sh uninstall.sh tests/lint-profiles.sh
rc=0
```

### Checks to build

- `local <var>=$(<cmd>)` (command substitution, not arithmetic) in the `scripts` list masks the command's exit status, and `.shellcheckrc` disables SC2155: a bats test in `tests/` that greps the `scripts` list for `local [A-Za-z_]+=\$\([^(]` and fails on a match.

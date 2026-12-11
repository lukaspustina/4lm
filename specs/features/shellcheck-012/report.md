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

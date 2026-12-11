# Spec: shellcheck 0.12 clean and pinned

Status: Done
Created: 2026-12-11
Finished: 2026-12-11

## Goal

`just lint` runs shellcheck 0.12.0 from a pinned, checksum-verified install at
`$HOME/.local/bin/shellcheck`, refuses any other version, and passes with no SC2337 finding over the
`scripts` list; the nine grep-in-pipefail sites keep their behaviour, including that a failing
upstream command makes the condition false; CI installs the same pin before `just check`.

## Non-goals

- Other shellcheck findings: only SC2337 is fixed; no unrelated lint cleanup.
- The harness v1.5.0 repin: follows this block, separately.
- The shfmt and bats pins in `harness-setup` stay unchanged.
- `Brewfile` keeps `brew "shellcheck"`: `harness.toml:16` requires `shellcheck` on PATH and `tests/test_brewfile_split.bats:179` runs it from PATH; `just lint` no longer uses it.
- `tests/test_brewfile_split.bats:179` ("shellcheck on bin/4lm is clean") keeps calling `shellcheck` from PATH.
- Platforms other than Apple Silicon: the pin installs the `darwin.aarch64` release only.

## Context and constraints

- All three scripts run `set -euo pipefail` (`bin/4lm:13`, `install.sh:34`, `uninstall.sh:17`; `CLAUDE.md`).
- The nine SC2337 sites under shellcheck 0.12.0, each using only grep's exit status:
  - `bin/4lm:150` `is_running`: `launchctl print … 2>/dev/null | grep -q "state = running"`, the function's return value (callers `bin/4lm:496`, `499`, `939`, `1509`, `1514`).
  - `bin/4lm:268` `hf_is_cached`: `find "${snap_dir}" -mindepth 1 -print -quit 2>/dev/null | grep -q . || return 1`; find can print and still exit non-zero, which today makes the check fail.
  - `bin/4lm:1718`: `if echo "${_ollama_list}" | grep -qF "${_path}"`; echo cannot fail.
  - `install.sh:113`, `316`, `335`, `386`, `uninstall.sh:117`, `125`: `pipx list --short 2>/dev/null | grep -q[E] …` as an `if` condition (`install.sh:113` as the last `||` arm inside a subshell; `install.sh:335` and `uninstall.sh:117` inside loops). A `pipx list` that fails part-way makes the condition false today.
- `just lint` (`justfile:45-47`) runs a bare `shellcheck {{scripts}}` from PATH, then `shfmt -i 2 -ci -d`; `scripts` is `justfile:13`. `check` → `harness-verify` (`justfile:25`, `31`) = `lint syntax plist-lint yaml-lint test`; the contract is `just harness-verify`.
- `harness-setup` (`justfile:163-173`) pins `uv tool install shellcheck-py==0.11.0.1` (`justfile:166`); the comment `justfile:158-160` names shellcheck-py. On this machine `/opt/homebrew/bin/shellcheck` (0.12.0) shadows the uv-installed 0.11.0.1.
- No shellcheck-py release ships 0.12: the newest on PyPI is `0.11.0.1`.
- The upstream release `https://github.com/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.darwin.aarch64.tar.xz` has sha256 `4ea9ce683eb2a3350fb87940161b0c2c15e5d98dff3f410860401c9c9664c11a` and holds `shellcheck-v0.12.0/shellcheck`.
- CI (`.github/workflows/ci.yml`) runs on `macos-latest` (`:16`), matrix `install_mode: [default, backend-only]` (`:23`), installs tools only through `brew bundle` (`:30-35`) and runs `just check` (`:48-49`); it never runs `harness-setup`.
- Docs that name shellcheck: `README.md:121`, `305`, `313`, `319`; `docs/setup.md:9`; `docs/internals.md:16`, `21`.
- `.shellcheckrc` disables SC2155, so `local out=$(cmd)` would mask the exit status without a warning.

## Requirements

1. Each of the nine SC2337 sites captures the upstream command's output first and feeds grep through a here-string, with the capture's exit status in the condition: `out=$(cmd 2>/dev/null) && grep -q … <<<"$out"` (at `bin/4lm:268`: `out=$(find …) || return 1; [[ -n $out ]] || return 1`), so a failing upstream command still makes the condition false and a succeeding one gives the same result as today. `bin/4lm:1718` becomes `grep -qF "${_path}" <<<"${_ollama_list}"`, without `--`, so a `_path` starting with `-` behaves as today. Script-level sites use a per-site variable named with a leading underscore (e.g. `_pipx_out`), assigned inside the condition list. The existing tests `tests/test_hf_is_cached.bats:69`, `75`, `82` stay green.
2. A capture inside a function (`bin/4lm:150`, `268`) is declared `local` on its own line before the assignment, never `local out=$(…)`.
3. shellcheck 0.12.0 over the `scripts` list reports no SC2337 finding; Phase 1 checks this with a 0.12.0 binary named by absolute path, never by PATH order.
4. `just shellcheck-setup` installs shellcheck 0.12.0 to `$HOME/.local/bin/shellcheck` from the `darwin.aarch64` v0.12.0 release tarball, verified against sha256 `4ea9ce683eb2a3350fb87940161b0c2c15e5d98dff3f410860401c9c9664c11a`; on a checksum mismatch it exits non-zero and leaves `$HOME/.local/bin/shellcheck` unchanged; when `$HOME/.local/bin/shellcheck --version` already reports `0.12.0` it downloads nothing and exits 0; it creates `$HOME/.local/bin` when missing; it needs only `curl`, `shasum -a 256` and `tar -xJf`. Order: download to a temporary directory, verify the checksum, then remove a uv-installed `shellcheck-py` tool (skipped without error when `uv` is absent or the tool is not installed), then move the binary into place from a temporary file in `$HOME/.local/bin`. The release URL is a just variable `shellcheck_url`, so a test passes `just shellcheck_url=file://… shellcheck-setup`; the sha256 is never overridable. The installed check matches the `--version` line `version: 0.12.0` exactly (`grep -Fx`).
5. `just harness-setup` runs `shellcheck-setup` in place of `uv tool install shellcheck-py==0.11.0.1`; after the change no tracked file outside `specs/` names `shellcheck-py` or `0.11.0.1`.
6. `just lint` runs `$HOME/.local/bin/shellcheck`, never `shellcheck` from PATH; when that file is missing or its `--version` does not report `0.12.0`, `just lint` exits non-zero before running shellcheck or shfmt and prints `shellcheck 0.12.0 required at <path> (found: <version or none>): run just shellcheck-setup`; `none` covers a missing, non-executable or unparseable binary. The version line is matched exactly as in 4.
7. Both CI matrix legs run `just shellcheck-setup` in a step after `brew bundle` and before `just check`, with no `if:`.
8. Every doc line that says how shellcheck is installed or pinned (`README.md:121`, `docs/setup.md:9`, `docs/internals.md:21`) names version 0.12.0 and `just shellcheck-setup`; lines that only mention the tool (`README.md:305`, `313`, `319`, `docs/internals.md:16`) stay unchanged.

## Phases

## Phase 1 — Fix the SC2337 races

**Depends on:** none
**Requirements:** 1, 2, 3

Rewrite the nine sites in `bin/4lm`, `install.sh` and `uninstall.sh`; from a stubbed upstream command
to the function's or script's observable result, the behaviour matches today's pipefail semantics.

### Test Scenarios

GIVEN a stub `launchctl` that prints `state = running` and exits 0 WHEN `is_running <svc>` runs THEN it returns 0.
GIVEN a per-test stub `launchctl` on PATH that prints `state = running` and exits 1 WHEN `is_running <svc>` runs THEN it returns non-zero.
GIVEN a stub `launchctl` that prints `state = waiting` and exits 0 WHEN `is_running <svc>` runs THEN it returns non-zero.
GIVEN a snapshot directory with one file WHEN `hf_is_cached` checks it THEN the check passes.
GIVEN an empty snapshot directory WHEN `hf_is_cached` checks it THEN it returns 1.
GIVEN a stub `find` that prints a path and exits 1 WHEN `hf_is_cached` checks THEN it returns 1.
GIVEN a stub `pipx` whose `list --short` prints `huggingface-hub 1.0.0` and exits 0 WHEN `install.sh` runs with stubs on PATH up to the `install.sh:386` check THEN it prints that branch's installed message.
GIVEN a stub `pipx` that prints `huggingface-hub 1.0.0` and exits 1 WHEN the same check runs THEN it takes the not-installed branch.
GIVEN a stub `pipx` that prints `open-webui-extra 1.0` WHEN the `^open-webui ` check runs THEN it does not match.
GIVEN `_ollama_list` holding a line with the model path WHEN the `bin/4lm:1718` check runs THEN it matches; GIVEN `_ollama_list` without it THEN it does not match.
GIVEN shellcheck 0.12.0 WHEN it runs over the `scripts` list THEN no line reports SC2337.

## Phase 2 — Pin shellcheck 0.12.0 for lint and CI

**Depends on:** Phase 1
**Requirements:** 4, 5, 6, 7, 8

Add `just shellcheck-setup`, wire it into `harness-setup` and CI, make `just lint` use and verify the
pinned binary, and update the docs; from `just shellcheck-setup` to `just lint` exiting 0.

### Test Scenarios

GIVEN `$HOME/.local/bin/shellcheck` reporting `version: 0.12.0` WHEN `just lint` runs over clean scripts THEN it exits 0.
GIVEN `$HOME/.local/bin/shellcheck` reporting `version: 0.11.0` WHEN `just lint` runs THEN it exits non-zero and prints `shellcheck 0.12.0 required at <path> (found: 0.11.0): run just shellcheck-setup`.
GIVEN no `$HOME/.local/bin/shellcheck` and a shellcheck 0.12.0 on PATH WHEN `just lint` runs THEN it exits non-zero and prints `(found: none)`.
GIVEN a downloaded tarball whose sha256 does not match WHEN `just shellcheck-setup` runs THEN it exits non-zero and `$HOME/.local/bin/shellcheck` is unchanged.
GIVEN `$HOME/.local/bin/shellcheck` already reporting 0.12.0 WHEN `just shellcheck-setup` runs THEN it downloads nothing and exits 0.
GIVEN the tree WHEN grepping tracked files outside `specs/` for `shellcheck-py` and `0.11.0.1` THEN nothing matches.
GIVEN `.github/workflows/ci.yml` WHEN read THEN a `just shellcheck-setup` step precedes `just check`, outside any matrix condition.

## Decision log

- Intent approved with both open-question recommendations, CI installs the pinned shellcheck and `just lint` uses the installed binary regardless of PATH (operator, 2026-12-11).
- Upstream release binary with sha256 over shellcheck-py through uv: no shellcheck-py release ships 0.12 (newest `0.11.0.1`), so the intent's "shellcheck-py release that ships 0.12" and "through uv" cannot hold; the release tarball keeps the pin exact (agent default, confirmed by operator, 2026-12-11)
- Capture then here-string over `< <(cmd)`: a process substitution drops the upstream exit status, so a part-failed `pipx list` or `find` would start matching where today it does not (agent default, confirmed by operator, 2026-12-11)
- Recipe name `shellcheck-setup` over inlining into `harness-setup`: CI needs the shellcheck pin without go and the bats clone (agent default, confirmed by operator, 2026-12-11)
- `just lint` refuses a version mismatch over warning: a warning is how the 0.11 pin drifted unnoticed (agent default, confirmed by operator, 2026-12-11)
- `darwin.aarch64` only over a per-arch table: 4lm targets Apple Silicon and CI's `macos-latest` is arm64 (agent default, confirmed by operator, 2026-12-11)
- `Brewfile` keeps `brew "shellcheck"` over dropping it: `harness.toml:16` requires `shellcheck` on PATH and `tests/test_brewfile_split.bats:179` runs it; `just lint` no longer reads PATH (agent default, confirmed by operator, 2026-12-11)
- Reading MAJOR spec.md:18 fixed: the Brewfile Non-goal's reason now cites `harness.toml:16` and `tests/test_brewfile_split.bats:179` in place of two tests that do not assert the line (agent default, confirmed by operator, 2026-12-11)
- Reading MAJOR spec.md:40 fixed: `bin/4lm:1718` keeps grep without `--`, so behaviour stays unchanged for a `-`-prefixed path; the scenario asserting the new behaviour is dropped (agent default, confirmed by operator, 2026-12-11)
- Dry-run points taken as recommended: `find` capture shape at `bin/4lm:268`; `_`-prefixed per-site variables at script level; Req 2 limited to the two function sites; per-test stubs for `launchctl`, `find`, `pipx`; `install.sh` checks tested through a stubbed-PATH run; Phase 1 verified with an absolute-path 0.12.0 binary; checksum before uv-tool removal and an atomic move; uv removal skipped when absent; `curl`/`shasum`/`tar -xJf` only; exact `version: 0.12.0` match; `mkdir -p`; `shellcheck_url` just variable for tests; `none` for unparseable binaries; guard before shellcheck and shfmt; CI step after `brew bundle` without `if:`; docs limited to the three install lines (agent default, confirmed by operator, 2026-12-11)
- Fixes before the pin (Phase 1, then Phase 2): Phase 2's lint scenario needs clean scripts (agent default, confirmed by operator, 2026-12-11)
- Approved through grant shellcheck-012/grant-2: "approve and confirm all" (operator via speed, 2026-12-11) to "approve specs/features/shellcheck-012/spec.md as Ready for Implementation, or revise it"

## Open decisions

None.

## Out of scope

- The harness v1.5.0 repin: a separate block after this one.
- `harness.toml:16` `required = ["shellcheck", …]`: harness's own presence check, unchanged.

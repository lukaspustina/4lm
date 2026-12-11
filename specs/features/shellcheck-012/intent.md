# Intent: shellcheck-012

Required, and approved before the spec: it agrees the problem, the outcome and the scope first.

## Problem

`just lint` fails locally under shellcheck 0.12 with SC2337 (in pipefail mode the exit code of
`grep -q`/`-m`/`-L` at the end of a pipe races against the upstream writer's SIGPIPE): 9 sites
today, 3 in `bin/4lm`, 4 in `install.sh`, 2 in `uninstall.sh`. These are real races, not false
alarms: a pipe can report failure when grep matched early. The drift went unnoticed because
`just harness-setup` pins `shellcheck-py==0.11.0.1` into `~/.local/bin`, but Homebrew's
shellcheck 0.12 comes first on PATH, and CI installs the unpinned Homebrew shellcheck from the
`Brewfile`, so the pin never applied anywhere it mattered. It blocks the repin of 4lm to harness
v1.5.0.

## Outcome

`just lint` (and `just check`) passes under shellcheck 0.12 with zero SC2337 findings, and the
pinned version in `just harness-setup` is the shellcheck-py release that ships shellcheck 0.12,
so local and CI run the same major/minor version. Check: `shellcheck --version` reports 0.12.x
and `just lint` exits 0; a grep for the old pin `0.11.0.1` finds nothing.

## Scope

- Fix every SC2337 site
    Replace each flagged pipe into `grep -q`/`-m`/`-L` with a here-string or `< <(cmd)`,
    behaviour unchanged (same match, same exit status, same output) in `bin/4lm`, `install.sh`,
    `uninstall.sh`.
- Raise the shellcheck pin to 0.12
    `just harness-setup` installs the shellcheck-py release that ships 0.12.
- Align every place naming the version
    CI workflows, `Brewfile`, docs: local and CI run the same shellcheck version.

## Non-goals

- Other shellcheck findings
    Only SC2337 and whatever 0.12 newly flags; no unrelated lint cleanup.
- The harness v1.5.0 repin
    Follows this block, separately.
- Changing shfmt or bats pins
    Untouched in `harness-setup`.

## Decisions taken

- Target shellcheck 0.12 and pin it, rather than staying on 0.11 (operator, 2026-12-11)
- Fix the races in code, not suppress SC2337: the races are real (operator, 2026-12-11)

## Open questions

- How CI gets the pinned version: Homebrew's `shellcheck` formula has no version pin. Recommendation: CI runs `just harness-setup` (or the same `uv tool install shellcheck-py==<pin>`) and puts `~/.local/bin` first on PATH, dropping `shellcheck` from the `Brewfile` only if nothing else needs it.
- Local PATH order: Homebrew's shellcheck still shadows `~/.local/bin`. Recommendation: `just lint` calls the shellcheck uv installed (or fails on a version mismatch), so the pin applies regardless of PATH.

## Affected users and systems

The 4lm maintainer running `just lint`/`just check` locally, and the GitHub Actions CI job
(`.github/workflows/ci.yml`, both install modes). Runtime behaviour of `bin/4lm`, `install.sh` and
`uninstall.sh` is unchanged for end users.

## Constraints

- Scripts keep `set -euo pipefail` (`CLAUDE.md`).
- Every fix works in both shapes (`just ci-default` + `just ci-backend-only`).
- Blocks the harness v1.5.0 repin: keep the change small.

## Task

Operator decision 2026-12-11: make 4lm green under shellcheck 0.12 and pin 0.12. Today just lint fails locally with 10 SC2337 warnings (In pipefail mode, the exit code of grep -q/-m/-L is subject to a race): 3 in bin/4lm, 4 in install.sh, 2 in uninstall.sh, plus one more (run just lint to list them). These are real races, not false alarms. Cause of the drift: harness-setup pins shellcheck-py==0.11.0.1 via uv into ~/.local/bin, but Homebrew's shellcheck 0.12 comes first on PATH, so the pin never applied locally.
Do: (1) replace each flagged pipe into grep -q/-m/-L with a here-string or '< <(cmd)', keeping behaviour; (2) raise the pin in harness-setup to the shellcheck-py release that ships shellcheck 0.12, and check every other place that names the shellcheck version (CI workflows, docs) so local and CI run the same version. This blocks the repin of 4lm to harness v1.5.0 (which follows this block, separately).
Write the intent yourself in the template shape and halt for intent approval; the coordinator shows it to the operator. Never open an AskUserQuestion dialog. Halt and report to speed at every gate.

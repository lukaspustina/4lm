## a5e47f9..fa92d51

### Reader

```
COUNTS blockers=0 majors=0 minors=1
LENSES Engineering, Security, Testing
MINOR | tests/test_shellcheck_setup_c1.bats:46 | The test "overriding a sha variable is refused and nothing is installed" cannot fail: its URL points at a nonexistent file, so the recipe exits non-zero and installs nothing whether or not a sha variable exists and is honoured. | Add `shellcheck_sha256 := "4ea9…"` to the justfile and use it in the recipe: `just shellcheck_sha256=0000 shellcheck_url=file://…/none.tar.xz shellcheck-setup` is now accepted, `/usr/bin/curl` fails on the missing file, status is non-zero and `~/.local/bin/shellcheck` is absent, so both assertions still pass (test 3 at line 38 does catch that case).
```

````quote tests/test_shellcheck_setup_c1.bats:46
@test "overriding a sha variable is refused and nothing is installed" {
````

The other code was traced and found sound:

- The nine SC2337 rewrites in `bin/4lm`, `install.sh` and `uninstall.sh`. With `set -euo pipefail`, a failing upstream command still makes each condition false, and a succeeding one gives the old result.
- `shellcheck-setup` checks the checksum before it removes the uv tool, then moves the binary into place in one step; its idempotent exit is correct.
- `_require-shellcheck` prints the `found: <version|none>` message and refuses before shellcheck or shfmt runs.
- The CI step order, and `harness-setup` calling the new recipe.
### Spec reader

COUNTS blockers=0 majors=0 minors=0
REQUIREMENTS met=8 partial=0 missed=0 contradicted=0

I traced all eight requirements of Phases 1 and 2 through the range. Every one of the nine SC2337 sites captures the upstream output and greps a here-string. `/opt/homebrew/bin/shellcheck` 0.12.0 reports 0 SC2337 findings over the `scripts` list, and `tests/test_hf_is_cached.bats` is unchanged and green. In `shellcheck-setup` the order is download, sha256 check, extract, uv removal, then the atomic move; a mismatch exits non-zero, and when 0.12.0 is already installed the recipe exits 0. `_require-shellcheck` prints the `(found: 0.11.0)` and `(found: none)` messages before shellcheck or shfmt runs. The CI step sits between `brew bundle` and `just check` with no `if:`. The three install doc entries name 0.12.0 and `just shellcheck-setup`. No tracked file outside `specs/` names `shellcheck-py` or `0.11.0.1`, and both phases have a boundary scenario (`install.sh` output, `just lint` exit and message).

### Findings


### Minors

M1 | tests/test_shellcheck_setup_c1.bats:46 | The test "overriding a sha variable is refused and nothing is installed" cannot fail: its URL points at a nonexistent file, so the recipe exits non-zero and installs nothing whether or not a sha variable exists and is honoured. | deferred shellcheck-012/review-1

### Summary

- Before refutation: 0 blockers / 0 majors / 1 minor; after refutation: 0 / 0 / 1 (no BLOCKER or MAJOR, refuter not spawned).
- Reader: 0/0/1. Spec reader: 0/0/0, REQUIREMENTS met=8 partial=0 missed=0 contradicted=0.
- verified 0 / held 0.
- Roll call: no principles declared.

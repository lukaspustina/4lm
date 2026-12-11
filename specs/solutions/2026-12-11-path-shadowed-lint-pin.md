---
class: environment-decides-the-outcome
repeat-of: none
---
# A pinned lint tool resolved from PATH binds nothing

**What failed.** `harness-setup` pinned `shellcheck-py==0.11.0.1` through `uv tool install`, and `just lint` ran a bare `shellcheck` from PATH. On the workstation `/opt/homebrew/bin/shellcheck` (0.12.0) shadowed the uv-installed 0.11, so `just lint` failed with SC2337 locally while CI, installing only through `brew bundle`, ran whatever Homebrew shipped. The pin decided nothing; PATH order did.
**What worked.** Install the exact release by checksum to an absolute path (`just shellcheck-setup` → `$HOME/.local/bin/shellcheck`, sha256-verified upstream tarball), have `just lint` call that path and refuse unless `--version` prints exactly `version: 0.12.0` (`_require-shellcheck`), and run `just shellcheck-setup` in CI before `just check`.
**How to notice next time.** A lint result differs between machines with the same commit, or `command -v <tool>` points somewhere other than the pin's install location.

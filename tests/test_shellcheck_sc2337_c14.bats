#!/usr/bin/env bats
#
# C14: shellcheck 0.12.0 over the justfile `scripts` list reports no SC2337.
# The binary is named by absolute path, never by PATH order.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "shellcheck 0.12.0 reports no SC2337 over the justfile scripts list" {
  local sc="" cand
  for cand in /opt/homebrew/bin/shellcheck "${HOME}/.local/bin/shellcheck"; do
    if [ -x "$cand" ] && "$cand" --version 2>/dev/null | grep -qx 'version: 0.12.0'; then
      sc="$cand"
      break
    fi
  done
  [ -n "$sc" ] || {
    echo "no shellcheck 0.12.0 at /opt/homebrew/bin or \$HOME/.local/bin" >&2
    return 1
  }

  local scripts
  scripts="$(sed -n 's/^scripts[[:space:]]*:=[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "${REPO_ROOT}/justfile")"
  [ -n "$scripts" ]

  cd "${REPO_ROOT}"
  # shellcheck disable=SC2086
  run "$sc" $scripts
  ! grep -q 'SC2337' <<<"$output"
}

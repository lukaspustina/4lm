#!/usr/bin/env bats
#
# C7: `just lint` refuses a $HOME/.local/bin/shellcheck that reports 0.11.0,
# exits non-zero and names the required version, the path and the setup recipe.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "just lint fails with the version message when shellcheck reports 0.11.0" {
  mkdir -p "${HOME}/.local/bin"
  cat >"${HOME}/.local/bin/shellcheck" <<'STUB'
#!/bin/sh
printf 'ShellCheck - shell script analysis tool\nversion: 0.11.0\n'
STUB
  chmod +x "${HOME}/.local/bin/shellcheck"

  run --separate-stderr just --justfile "${REPO_ROOT}/justfile" --working-directory "${REPO_ROOT}" lint
  [ "$status" -ne 0 ]
  local expected="shellcheck 0.12.0 required at ${HOME}/.local/bin/shellcheck (found: 0.11.0): run just shellcheck-setup"
  [[ "$output" == *"$expected"* || "$stderr" == *"$expected"* ]]
}

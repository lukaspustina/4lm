#!/usr/bin/env bats
#
# shellcheck-012 phase 2, C2 (Req 5): `just harness-setup` runs
# `shellcheck-setup` in place of the retired uv tool install of the PyPI
# shellcheck wrapper.
# The recipe is only printed (`just --show`), never run.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "harness-setup recipe runs shellcheck-setup instead of the uv tool install" {
  cd "${REPO_ROOT}"
  run just --show harness-setup
  [ "$status" -eq 0 ]
  # shellcheck-setup invoked as a command on its own line
  run grep -c -E '^[[:space:]]*shellcheck-setup([[:space:]]|$)' <<<"${output}"
  [ "${output}" = "1" ]
  local legacy="uv tool install shellcheck""-py"
  run just --show harness-setup
  [[ "${output}" != *"${legacy}"* ]]
}

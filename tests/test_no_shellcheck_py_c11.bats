#!/usr/bin/env bats
# C11: no tracked file outside specs/ names the retired PyPI shellcheck wrapper or its pin.
# Needles are built from pieces so this file never matches its own grep.

bats_require_minimum_version 1.5.0

load helpers/setup

@test "no tracked file outside specs/ mentions the retired PyPI shellcheck wrapper or its version pin" {
  local needles=("shellcheck""-py" "0\.11\.0""\.1")
  local n hits
  for n in "${needles[@]}"; do
    hits="$(git -C "${REPO_ROOT}" grep -l -e "${n}" -- . ':!specs/' || true)"
    echo "needle ${n}: ${hits}" >&2
    [ -z "${hits}" ]
  done
}

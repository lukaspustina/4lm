#!/usr/bin/env bats
#
# shellcheck-012 C3: shellcheck 0.12.0 reports no SC2337 over the justfile `scripts` list.
# The binary is named by absolute path, never resolved through PATH.

SHELLCHECK_012="/opt/homebrew/bin/shellcheck"

@test "shellcheck 0.12.0 reports no SC2337 over the scripts list" {
  cd "${BATS_TEST_DIRNAME}/.."
  [ -x "${SHELLCHECK_012}" ]
  run "${SHELLCHECK_012}" --version
  [ "$status" -eq 0 ]
  [[ "$output" == *"version: 0.12.0"* ]]

  run "${SHELLCHECK_012}" -f gcc \
    bin/4lm bin/4lm-backend-start.sh bin/4lm-webui-start.sh \
    install.sh uninstall.sh tests/lint-profiles.sh
  if [[ "$output" == *"SC2337"* ]]; then
    printf '%s\n' "$output" | grep 'SC2337' >&2
    false
  fi
}

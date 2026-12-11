#!/usr/bin/env bats
#
# shellcheck-012 C4: the CI job (both matrix legs) runs `just shellcheck-setup`
# in its own step after `brew bundle` and before `just check`, with no `if:`.
# Static-content check against .github/workflows/ci.yml.

load helpers/setup

# Print "<step-number><TAB><line>" for every line inside the steps list.
steps_numbered() {
  awk '/^    steps:/{f=1;next} f && /^      - /{n++} f && n{print n "\t" $0}' \
    "${REPO_ROOT}/.github/workflows/ci.yml"
}

step_of() {
  steps_numbered | grep -F -- "$1" | head -n1 | cut -f1
}

@test "ci.yml runs 'just shellcheck-setup' after brew bundle, before just check, with no if:" {
  local setup bundle check
  setup="$(step_of 'just shellcheck-setup')"
  bundle="$(step_of 'brew bundle --file=Brewfile')"
  check="$(step_of 'run: just check')"

  [ -n "${setup}" ]
  [ -n "${bundle}" ]
  [ -n "${check}" ]
  [ "${setup}" -gt "${bundle}" ]
  [ "${setup}" -lt "${check}" ]

  # The step carries no `if:` key, so it runs on every matrix leg.
  run bash -c "$(declare -f steps_numbered); REPO_ROOT='${REPO_ROOT}'; steps_numbered | awk -F'\t' -v s='${setup}' '\$1==s' | grep -E '^[0-9]+	[[:space:]-]*if:'"
  [ "$status" -ne 0 ]
}

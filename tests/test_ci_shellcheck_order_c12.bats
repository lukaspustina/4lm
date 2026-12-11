#!/usr/bin/env bats
#
# C12: ci.yml runs `just shellcheck-setup` before `just check`, in a step with
# no matrix condition, so every matrix leg gets the pinned shellcheck.

load helpers/setup

CI_YML="${REPO_ROOT}/.github/workflows/ci.yml"

@test "ci.yml runs 'just shellcheck-setup' before 'just check' on every matrix leg" {
  run grep -nE 'run:[[:space:]]+just shellcheck-setup[[:space:]]*$' "$CI_YML"
  [ "$status" -eq 0 ]
  setup_line="${output%%:*}"

  run grep -nE 'run:[[:space:]]+just check[[:space:]]*$' "$CI_YML"
  [ "$status" -eq 0 ]
  check_line="${output%%:*}"

  [ "$setup_line" -lt "$check_line" ]

  # The setup step is the list item from its "- " line to the next one; it must
  # carry no `if:` condition and no reference to the matrix.
  run awk -v target="$setup_line" '
    /^      - / { start = NR; block[start] = "" }
    { if (start) block[start] = block[start] $0 "\n" }
    NR == target { hit = start }
    END { printf "%s", block[hit] }
  ' "$CI_YML"
  [ "$status" -eq 0 ]
  [[ "$output" == *"just shellcheck-setup"* ]]
  [[ "$output" != *"if:"* ]]
  [[ "$output" != *"matrix"* ]]
}

#!/usr/bin/env bats
#
# SC2337 fix, requirement 2: a command-substitution capture inside is_running
# and hf_is_cached is declared `local <var>` on its own line, then assigned with
# `<var>=$(...)` on a later line. `local <var>=$(...)` is forbidden: with SC2155
# disabled in .shellcheckrc it would mask the exit status the `&&` chain tests.

bats_require_minimum_version 1.5.0
load helpers/setup

# Print the body of function $1 from bin/4lm: from its definition line to the
# closing `}` (a one-line definition ends on its own line).
_function_body() {
  awk -v fn="$1" '
    $0 ~ "^" fn "\\(\\)" {
      print; if ($0 ~ /\}[[:space:]]*$/ && $0 !~ /\{[[:space:]]*$/) exit
      inside = 1; next
    }
    inside { print; if ($0 ~ /^\}/) exit }
  ' "${REPO_ROOT}/bin/4lm"
}

@test "c2: captures in is_running and hf_is_cached use a standalone local, then assign" {
  local fn body var found
  for fn in is_running hf_is_cached; do
    body="$(_function_body "${fn}")"
    [[ -n "${body}" ]]

    # No combined declaration and capture.
    run grep -E 'local[[:space:]]+(-[a-zA-Z]+[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=("?)\$\(' <<<"${body}"
    [ "$status" -eq 1 ]

    # At least one captured variable: `local <var>` alone on a line, and a
    # separate `<var>=$(` or `<var>="$(` assignment.
    found=0
    while IFS= read -r var; do
      if grep -Eq "^[[:space:]]*${var}=\"?\\$\\(" <<<"${body}"; then
        found=1
      fi
    done < <(sed -nE 's/^[[:space:]]*local[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*$/\1/p' <<<"${body}")
    if [[ "${found}" -ne 1 ]]; then
      echo "${fn}: no standalone 'local <var>' followed by '<var>=\$(' capture" >&2
      false
    fi
  done
}

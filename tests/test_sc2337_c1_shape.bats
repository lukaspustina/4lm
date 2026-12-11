#!/usr/bin/env bats
#
# SC2337 phase 1, requirement 1: the nine pipe-into-grep sites capture the
# upstream output first and feed grep through a here-string.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "no pipe-into-grep SC2337 site remains in bin/4lm, install.sh, uninstall.sh" {
  local -a patterns=(
    'pipx list[^|]*\|[[:space:]]*grep'
    'launchctl print[^|]*\|[[:space:]]*grep'
    'find [^|]*\|[[:space:]]*grep -q'
    'echo "\$\{_ollama_list\}"[[:space:]]*\|[[:space:]]*grep'
  )
  local p
  for p in "${patterns[@]}"; do
    # omlx_listed (install.sh) pipes pipx into a non-quiet grep with `|| true`; not one of the nine.
    run bash -c "grep -nE '${p}' '${REPO_ROOT}/bin/4lm' '${REPO_ROOT}/install.sh' '${REPO_ROOT}/uninstall.sh' | grep -v 'omlx_listed=' || true"
    [ -z "${output}" ] || {
      echo "pipe-into-grep remains for /${p}/: ${output}" >&2
      return 1
    }
  done
}

@test "script-level pipx sites capture into a _-prefixed variable and use a here-string" {
  # install.sh: 113, 316, 335, 386; uninstall.sh: 117, 125.
  run grep -cE '_[a-z0-9_]+=\$\(pipx list --short 2>/dev/null\)' "${REPO_ROOT}/install.sh"
  [ "${output}" -ge 4 ]
  run grep -cE '_[a-z0-9_]+=\$\(pipx list --short 2>/dev/null\)' "${REPO_ROOT}/uninstall.sh"
  [ "${output}" -ge 2 ]
  run grep -cE 'grep -qE? .*<<<"\$\{?_[a-z0-9_]+\}?"' "${REPO_ROOT}/install.sh"
  [ "${output}" -ge 4 ]
  run grep -cE 'grep -qE? .*<<<"\$\{?_[a-z0-9_]+\}?"' "${REPO_ROOT}/uninstall.sh"
  [ "${output}" -ge 2 ]
}

@test "bin/4lm ollama site uses grep -qF without -- on a here-string" {
  run grep -nF 'grep -qF "${_path}" <<<"${_ollama_list}"' "${REPO_ROOT}/bin/4lm"
  [ "$status" -eq 0 ]
}

@test "bin/4lm is_running and hf_is_cached capture output before testing it" {
  local body
  body="$(awk '/^is_running\(\)/ { f=1 } f { print } f && (/^}/ || /}[[:space:]]*$/) { exit }' "${REPO_ROOT}/bin/4lm")"
  [[ -n "${body}" ]]
  run grep -E '([A-Za-z_][A-Za-z0-9_]*)=\$\(launchctl print [^)]*2>/dev/null\) && grep -q "state = running" <<<"\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"' <<<"${body}"
  [ "$status" -eq 0 ]

  body="$(awk '/^hf_is_cached\(\)/ { f=1 } f { print } f && /^}/ { exit }' "${REPO_ROOT}/bin/4lm")"
  [[ -n "${body}" ]]
  run grep -E '[A-Za-z_][A-Za-z0-9_]*=\$\(find "\$\{snap_dir\}".*\) \|\| return 1' <<<"${body}"
  [ "$status" -eq 0 ]
  run grep -E '\[\[ -n "?\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"? \]\] \|\| return 1' <<<"${body}"
  [ "$status" -eq 0 ]
}

#!/usr/bin/env bats
#
# C8: with no $HOME/.local/bin/shellcheck, `just lint` exits non-zero and
# reports `(found: none)`, even when a shellcheck 0.12.0 sits on PATH.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "just lint fails with (found: none) when HOME has no shellcheck, despite one on PATH" {
  local fakehome stubdir
  fakehome="$(mktemp -d)"
  stubdir="$(mktemp -d)"
  cat >"${stubdir}/shellcheck" <<'EOF'
#!/usr/bin/env bash
printf 'ShellCheck - shell script analysis tool\nversion: 0.12.0\n'
EOF
  chmod +x "${stubdir}/shellcheck"

  run env HOME="$fakehome" PATH="${stubdir}:${PATH}" \
    just --justfile "${REPO_ROOT}/justfile" --working-directory "${REPO_ROOT}" lint
  rm -rf "$fakehome" "$stubdir"

  [ "$status" -ne 0 ]
  [[ "$output" == *"(found: none)"* ]]
}

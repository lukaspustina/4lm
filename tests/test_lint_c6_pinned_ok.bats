#!/usr/bin/env bats
#
# C6: with $HOME/.local/bin/shellcheck reporting `version: 0.12.0`, `just lint`
# over clean scripts exits 0. PATH's shellcheck fails, so only the pinned
# binary under $HOME can make the run pass.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "just lint exits 0 with a pinned 0.12.0 shellcheck under HOME" {
  local fake="${BATS_TEST_TMPDIR}/home" pathbin="${BATS_TEST_TMPDIR}/pathbin"
  mkdir -p "${fake}/.local/bin" "$pathbin"

  cat >"${fake}/.local/bin/shellcheck" <<EOF
#!/bin/sh
case "\$1" in
  --version)
    printf 'ShellCheck - shell script analysis tool\nversion: 0.12.0\nlicense: GNU General Public License, version 3\n'
    exit 0 ;;
esac
echo ran >>"${BATS_TEST_TMPDIR}/home-ran"
exit 0
EOF
  cat >"${pathbin}/shellcheck" <<'EOF'
#!/bin/sh
echo "path shellcheck must not be used" >&2
exit 1
EOF
  chmod +x "${fake}/.local/bin/shellcheck" "${pathbin}/shellcheck"

  cd "${REPO_ROOT}"
  HOME="$fake" PATH="${pathbin}:${PATH}" run just --justfile "${REPO_ROOT}/justfile" \
    --working-directory "${REPO_ROOT}" lint
  [ "$status" -eq 0 ]
  [ -s "${BATS_TEST_TMPDIR}/home-ran" ]
}

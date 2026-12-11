#!/usr/bin/env bats
#
# C1 (shellcheck-012 phase 2): `just shellcheck-setup` pins shellcheck 0.12.0.
# Offline checks only: recipe text, the shellcheck_url just variable, and that the
# sha256 cannot be overridden. HOME is a temp dir and uv is a stub, so the real
# machine is never touched and nothing is downloaded.

bats_require_minimum_version 1.5.0
load helpers/setup

readonly EXPECTED_SHA="4ea9ce683eb2a3350fb87940161b0c2c15e5d98dff3f410860401c9c9664c11a"
readonly EXPECTED_URL="https://github.com/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.darwin.aarch64.tar.xz"

setup_c1() {
  C1_HOME="${BATS_TEST_TMPDIR}/home"
  C1_STUBS="${BATS_TEST_TMPDIR}/stubs"
  mkdir -p "${C1_HOME}" "${C1_STUBS}"
  printf '#!/usr/bin/env bash\nexit 0\n' >"${C1_STUBS}/uv"
  chmod +x "${C1_STUBS}/uv"
  cd "${REPO_ROOT}"
}

@test "shellcheck-setup recipe exists and pins the exact sha256 and 0.12.0 version line" {
  setup_c1
  run env HOME="${C1_HOME}" PATH="${C1_STUBS}:${PATH}" just --show shellcheck-setup
  [ "$status" -eq 0 ]
  [[ "$output" == *"${EXPECTED_SHA}"* ]]
  [[ "$output" == *"version: 0.12.0"* ]]
}

@test "shellcheck_url is a just variable defaulting to the v0.12.0 darwin.aarch64 tarball" {
  setup_c1
  run env HOME="${C1_HOME}" PATH="${C1_STUBS}:${PATH}" just --evaluate shellcheck_url
  [ "$status" -eq 0 ]
  [ "$output" = "${EXPECTED_URL}" ]
}

@test "no just variable holds the sha256, so it is not overridable" {
  setup_c1
  run env HOME="${C1_HOME}" PATH="${C1_STUBS}:${PATH}" just --evaluate
  [ "$status" -eq 0 ]
  [[ "$output" == *"shellcheck_url"* ]]
  [[ "$output" != *"${EXPECTED_SHA}"* ]]
}

@test "overriding a sha variable is refused and nothing is installed" {
  setup_c1
  run env HOME="${C1_HOME}" PATH="${C1_STUBS}:${PATH}" \
    just shellcheck_sha256=0000 shellcheck_url="file://${BATS_TEST_TMPDIR}/none.tar.xz" shellcheck-setup
  [ "$status" -ne 0 ]
  [ ! -e "${C1_HOME}/.local/bin/shellcheck" ]
}

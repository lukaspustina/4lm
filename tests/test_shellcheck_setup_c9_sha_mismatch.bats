#!/usr/bin/env bats
#
# C9: a downloaded tarball whose sha256 does not match makes
# `just shellcheck-setup` exit non-zero and leave $HOME/.local/bin/shellcheck
# unchanged. The checksum check precedes the uv removal, so uv is never called.

bats_require_minimum_version 1.5.0
load helpers/setup

setup() {
  WORK="$(mktemp -d "${BATS_TEST_TMPDIR}/c9.XXXXXX")"
  export HOME="${WORK}/home"
  mkdir -p "${HOME}/.local/bin" "${WORK}/stubs" "${WORK}/src/shellcheck-v0.12.0"

  # Pre-existing shellcheck reporting 0.11.0, so no idempotence short-circuit.
  cat > "${HOME}/.local/bin/shellcheck" <<'SH'
#!/usr/bin/env bash
echo "ShellCheck - shell script analysis tool"
echo "version: 0.11.0"
SH
  chmod +x "${HOME}/.local/bin/shellcheck"
  cp "${HOME}/.local/bin/shellcheck" "${WORK}/shellcheck.before"

  # Fake tarball with a stub binary; its sha256 cannot match the pinned one.
  printf '#!/bin/sh\necho "version: 0.12.0"\n' > "${WORK}/src/shellcheck-v0.12.0/shellcheck"
  chmod +x "${WORK}/src/shellcheck-v0.12.0/shellcheck"
  tar -cJf "${WORK}/shellcheck.tar.xz" -C "${WORK}/src" shellcheck-v0.12.0

  # uv stub logs every call.
  cat > "${WORK}/stubs/uv" <<SH
#!/usr/bin/env bash
echo "\$@" >> "${WORK}/uv.log"
exit 0
SH
  chmod +x "${WORK}/stubs/uv"
  export PATH="${WORK}/stubs:${PATH}"
}

@test "shellcheck-setup with a sha256 mismatch exits non-zero and leaves the target unchanged" {
  run just --justfile "${REPO_ROOT}/justfile" --working-directory "${REPO_ROOT}" \
    "shellcheck_url=file://${WORK}/shellcheck.tar.xz" shellcheck-setup
  [ "$status" -ne 0 ]
  # The failure must come from the checksum, not from a missing recipe.
  [[ "$output" != *"Justfile does not contain recipe"* ]]
  grep -qiE 'sha256|checksum' <<<"$output"
  cmp "${HOME}/.local/bin/shellcheck" "${WORK}/shellcheck.before"
  [ ! -e "${WORK}/uv.log" ]
}

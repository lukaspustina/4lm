#!/usr/bin/env bats
#
# C3 (Req 6): `just lint` runs $HOME/.local/bin/shellcheck, never the PATH one,
# and the version guard fires before shellcheck or shfmt run.

bats_require_minimum_version 1.5.0
load helpers/setup

_stub() { # _stub <path> <log-tag> <version-output>
  printf '#!/usr/bin/env bash\nif [ "${1:-}" = "--version" ]; then printf "%%s\\n" %q; exit 0; fi\necho "%s $*" >>"${STUB_LOG}"\n' \
    "$3" "$2" >"$1"
  chmod +x "$1"
}

_lint() {
  run --separate-stderr just --justfile "${REPO_ROOT}/justfile" --working-directory "${REPO_ROOT}" lint
}

@test "just lint uses \$HOME/.local/bin/shellcheck and guards before shfmt" {
  export STUB_LOG="${BATS_TEST_TMPDIR}/stub.log"
  local bin="${BATS_TEST_TMPDIR}/pathbin"
  mkdir -p "$bin" "${HOME}/.local/bin"
  _stub "$bin/shellcheck" path-shellcheck 'version: 0.12.0'
  _stub "$bin/shfmt" path-shfmt 'v3.0.0'
  export PATH="$bin:$PATH"

  # Pinned binary present and 0.12.0: it, not the PATH one, checks the scripts.
  : >"$STUB_LOG"
  _stub "${HOME}/.local/bin/shellcheck" home-shellcheck 'version: 0.12.0'
  _lint
  [ "$status" -eq 0 ]
  grep -q '^home-shellcheck ' "$STUB_LOG"
  run ! grep -q '^path-shellcheck' "$STUB_LOG"

  # Non-executable and unparseable pinned binary: guard fails, nothing runs.
  local variant
  for variant in nonexec garbage; do
    : >"$STUB_LOG"
    if [ "$variant" = nonexec ]; then
      _stub "${HOME}/.local/bin/shellcheck" home-shellcheck 'version: 0.12.0'
      chmod -x "${HOME}/.local/bin/shellcheck"
    else
      _stub "${HOME}/.local/bin/shellcheck" home-shellcheck 'not a version line'
    fi
    _lint
    [ "$status" -ne 0 ]
    [[ "$stderr$output" == *"shellcheck 0.12.0 required at ${HOME}/.local/bin/shellcheck (found: none): run just shellcheck-setup"* ]] || {
      echo "variant $variant: $stderr$output" >&2
      false
    }
    [ ! -s "$STUB_LOG" ]
  done
}

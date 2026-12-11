#!/usr/bin/env bats
#
# C10: with $HOME/.local/bin/shellcheck already reporting 0.12.0,
# `just shellcheck-setup` downloads nothing and exits 0.

load helpers/setup

@test "shellcheck-setup downloads nothing when 0.12.0 is already installed" {
  local target="${HOME}/.local/bin/shellcheck"
  mkdir -p "${HOME}/.local/bin" "${BATS_TMPDIR}/c10-stubs"
  cat > "$target" <<'SH'
#!/usr/bin/env bash
printf 'ShellCheck - shell script analysis tool\nversion: 0.12.0\nlicense: GNU General Public License, version 3\n'
SH
  chmod +x "$target"
  local before
  before="$(cksum < "$target")"

  local log="${BATS_TMPDIR}/c10-curl.log"
  : > "$log"
  local name
  for name in curl wget; do
    printf '#!/usr/bin/env bash\necho "%s $*" >> "%s"\nexit 1\n' "$name" "$log" > "${BATS_TMPDIR}/c10-stubs/${name}"
    chmod +x "${BATS_TMPDIR}/c10-stubs/${name}"
  done

  PATH="${BATS_TMPDIR}/c10-stubs:${PATH}" run just --justfile "${REPO_ROOT}/justfile" \
    --working-directory "${REPO_ROOT}" \
    shellcheck_url="file://${BATS_TMPDIR}/c10-nonexistent.tar.xz" shellcheck-setup
  [ "$status" -eq 0 ]
  [ ! -s "$log" ]
  [ "$(cksum < "$target")" = "$before" ]
}

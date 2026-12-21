#!/usr/bin/env bats
#
# daemon-update-fixes C14: with omlx installed at another commit in a venv
# under lib/python3.12 and PIPX_PYTHON 3.12, install.sh makes pipx run exactly
# `install --force <omlx spec at OMLX_GIT_REF>`: no `--python`, no
# `uninstall omlx`.

load helpers/setup

setup() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat > "${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "tee" ]] && cat > /dev/null
exit 0
SH
  # Logs every pipx call verbatim. The fake venv holds omlx at another commit.
  cat > "${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
echo "$*" >> "${PIPX_CALL_LOG}"
venvs="${BATS_TMPDIR}/venvs-${BATS_TEST_NAME// /_}"
case "$1" in
  list)
    echo "omlx 0.7.0rc1"
    echo "open-webui 0.6.43"
    ;;
  environment)
    d="${venvs}/omlx/lib/python3.12/site-packages/omlx-0.7.0rc1.dist-info"
    rm -rf "${venvs}"
    mkdir -p "${d}"
    printf '{"url": "https://github.com/jundot/omlx.git", "vcs_info": {"vcs": "git", "commit_id": "0123456789abcdef0123456789abcdef01234567"}}\n' > "${d}/direct_url.json"
    echo "${venvs}"
    ;;
esac
exit 0
SH
  cat > "${STUB_BIN}/python3.12" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == "-m" && "$2" == "venv" && -n "$3" ]]; then
  mkdir -p "$3/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$3/bin/pip"
  chmod +x "$3/bin/pip"
fi
exit 0
SH
  cat > "${STUB_BIN}/xcrun" <<'SH'
#!/usr/bin/env bash
exit 1
SH
  chmod +x "${STUB_BIN}/sudo" "${STUB_BIN}/pipx" "${STUB_BIN}/python3.12" "${STUB_BIN}/xcrun"
  export PATH="${STUB_BIN}:${PATH}"
  export PIPX_CALL_LOG="${BATS_TMPDIR}/pipx-calls-${BATS_TEST_NAME}"
  : > "${PIPX_CALL_LOG}"
}

@test "omlx at another commit is reinstalled with install --force and no --python" {
  git_ref=$(grep -E '^readonly OMLX_GIT_REF=' "${REPO_ROOT}/install.sh" | cut -d'"' -f2)

  run "${REPO_ROOT}/install.sh"
  [ "$status" -eq 0 ]

  omlx_calls="$(grep 'omlx.git@' "${PIPX_CALL_LOG}")"
  [ "${omlx_calls}" = "install --force git+https://github.com/jundot/omlx.git@${git_ref}" ]
  [ "$(grep -c 'uninstall omlx' "${PIPX_CALL_LOG}")" = "0" ]
}

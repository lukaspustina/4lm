#!/usr/bin/env bats
# C7: no omlx `pipx install` combines --python with --force, and the native
# kernel build env rides along exactly when the Metal Toolchain works.

load helpers/setup

setup() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat > "${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == "tee" ]]; then
  cat > /dev/null
fi
exit 0
SH

  # omlx state comes from env: OMLX_ABSENT (not listed), OMLX_VENV_PY (the
  # minor of the venv's lib/python<X.Y>). Installed commit is always another
  # commit, so a listed omlx is reinstalled.
  cat > "${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
venvs="${BATS_TMPDIR}/venvs-${BATS_TEST_NAME// /_}"
case "$1" in
  list)
    [[ -z "${OMLX_ABSENT:-}" ]] && echo "omlx 0.7.0rc1"
    echo "open-webui 0.6.43"
    ;;
  environment)
    d="${venvs}/omlx/lib/python${OMLX_VENV_PY:-3.12}/site-packages/omlx-0.7.0rc1.dist-info"
    rm -rf "${venvs}"
    mkdir -p "${d}"
    printf '{"vcs_info": {"vcs": "git", "commit_id": "0123456789abcdef0123456789abcdef01234567"}}\n' > "${d}/direct_url.json"
    echo "${venvs}"
    ;;
  install)
    if [[ "$*" == *"omlx.git@"* ]]; then
      echo "$* kernel=${OMLX_WITH_CUSTOM_KERNEL:-0} nocache=${UV_NO_CACHE:-0}" >> "${OMLX_INSTALL_LOG}"
    fi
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
[[ "$1" == "metal" && -n "${METAL_PRESENT:-}" ]]
SH
  chmod +x "${STUB_BIN}"/*
  export PATH="${STUB_BIN}:${PATH}"
}

@test "omlx pipx install never combines --python with --force and carries the kernel env only with Metal" {
  export OMLX_INSTALL_LOG="${BATS_TMPDIR}/omlx-install-log-${BATS_TEST_NAME}"
  local scenario metal line
  # scenario: first install | same-minor reinstall | different-minor reinstall
  for scenario in first same diff; do
    for metal in 1 0; do
      unset OMLX_ABSENT METAL_PRESENT
      export OMLX_VENV_PY=3.12
      [[ "${scenario}" == first ]] && export OMLX_ABSENT=1
      [[ "${scenario}" == diff ]] && export OMLX_VENV_PY=3.11
      [[ "${metal}" == 1 ]] && export METAL_PRESENT=1
      : >"${OMLX_INSTALL_LOG}"

      run "${REPO_ROOT}/install.sh"
      [ "$status" -eq 0 ]

      [ "$(grep -c . "${OMLX_INSTALL_LOG}")" = "1" ] || { echo "${scenario}/${metal}: want one omlx install"; cat "${OMLX_INSTALL_LOG}"; false; }
      line="$(cat "${OMLX_INSTALL_LOG}")"
      if [[ "${line}" == *"--python"* && "${line}" == *"--force"* ]]; then
        echo "${scenario}/${metal}: --python with --force: ${line}"
        false
      fi
      if [[ "${metal}" == 1 ]]; then
        [[ "${line}" == *"kernel=1 nocache=1" ]] || { echo "${scenario}/${metal}: ${line}"; false; }
      else
        [[ "${line}" == *"kernel=0 nocache=0" ]] || { echo "${scenario}/${metal}: ${line}"; false; }
      fi
    done
  done
}

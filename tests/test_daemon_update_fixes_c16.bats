#!/usr/bin/env bats
# C16: both omlx reinstall paths build with native kernels and no uv cache.
# Same-Python path: `pipx install --force <spec>`. Differing-Python path:
# `pipx uninstall omlx`, then `pipx install --python ... <spec>`.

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
  chmod +x "${STUB_BIN}/sudo"

  # pipx stub: the fake omlx venv lives under lib/${OMLX_VENV_PY} and records a
  # commit other than the pin. Install and uninstall calls of omlx are logged.
  cat > "${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
venvs="${BATS_TMPDIR}/venvs-${BATS_TEST_NAME// /_}"
case "$1" in
  list)
    echo "omlx 0.7.0rc1"
    echo "open-webui 0.6.43"
    ;;
  environment)
    d="${venvs}/omlx/lib/${OMLX_VENV_PY}/site-packages/omlx-0.7.0rc1.dist-info"
    rm -rf "${venvs}"
    mkdir -p "${d}"
    printf '{"url": "https://github.com/jundot/omlx.git", "vcs_info": {"vcs": "git", "commit_id": "0123456789abcdef0123456789abcdef01234567"}}\n' > "${d}/direct_url.json"
    echo "${venvs}"
    ;;
  uninstall)
    [[ "$2" == "omlx" ]] && echo "uninstall omlx" >> "${OMLX_INSTALL_LOG}"
    ;;
  install)
    if [[ "$*" == *"omlx.git@"* ]]; then
      echo "$* kernel=${OMLX_WITH_CUSTOM_KERNEL:-0} nocache=${UV_NO_CACHE:-0}" >> "${OMLX_INSTALL_LOG}"
    fi
    ;;
esac
exit 0
SH
  chmod +x "${STUB_BIN}/pipx"

  cat > "${STUB_BIN}/python3.12" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == "-m" && "$2" == "venv" && -n "$3" ]]; then
  mkdir -p "$3/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$3/bin/pip"
  chmod +x "$3/bin/pip"
fi
exit 0
SH
  chmod +x "${STUB_BIN}/python3.12"

  cat > "${STUB_BIN}/xcrun" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "metal" ]]
SH
  chmod +x "${STUB_BIN}/xcrun"

  export PATH="${STUB_BIN}:${PATH}"
  export OMLX_INSTALL_LOG="${BATS_TMPDIR}/omlx-install-log-${BATS_TEST_NAME}"
  : >"${OMLX_INSTALL_LOG}"
}

@test "both omlx reinstall paths carry kernel=1 nocache=1 with a working Metal Toolchain" {
  local venv_py
  for venv_py in python3.12 python3.11; do
    export OMLX_VENV_PY="${venv_py}"
    : >"${OMLX_INSTALL_LOG}"

    run "${REPO_ROOT}/install.sh"
    [ "$status" -eq 0 ]

    # Exactly one omlx install, built with kernels and without the uv cache.
    [ "$(grep -c 'omlx.git@' "${OMLX_INSTALL_LOG}")" = "1" ]
    [ "$(grep -c 'kernel=1 nocache=1' "${OMLX_INSTALL_LOG}")" = "1" ]

    if [[ "${venv_py}" == "python3.12" ]]; then
      # Same Python: forced in-place reinstall, no uninstall.
      [ "$(grep -c -- '--force.*omlx.git@' "${OMLX_INSTALL_LOG}")" = "1" ]
      [ "$(grep -c '^uninstall omlx' "${OMLX_INSTALL_LOG}")" = "0" ]
    else
      # Differing Python: uninstall first, then install.
      [ "$(head -n 1 "${OMLX_INSTALL_LOG}")" = "uninstall omlx" ]
      [[ "$(tail -n 1 "${OMLX_INSTALL_LOG}")" == *"--python"*"omlx.git@"* ]] || false
    fi
  done
}

#!/usr/bin/env bats

load helpers/setup

setup() {
  # Disable interactive sudo prompts in the test by stubbing sudo.
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat > "${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
# Discard tee'd output silently.
if [[ "$1" == "tee" ]]; then
  cat > /dev/null
  exit 0
fi
exit 0
SH
  chmod +x "${STUB_BIN}/sudo"

  # Stub pipx so install.sh doesn't try to install real packages.
  # `pipx list --short` returns the lines requirements.txt expects, so the
  # idempotency check sees both pkgs as already-installed.
  #
  # omlx is commit-aware: install.sh compares the pinned OMLX_GIT_REF with the
  # commit pipx recorded in the package's direct_url.json. The stub keeps that
  # commit in OMLX_INSTALLED_MARKER (empty file = not installed) and renders it
  # into a fake venv tree that `pipx environment --value PIPX_LOCAL_VENVS`
  # points at. Without a marker, omlx counts as installed at the pinned ref, so
  # the "runs twice" test sees a settled install.
  #
  # omlx `install` invocations are logged to OMLX_INSTALL_LOG; with
  # OMLX_INSTALL_RESULT_COMMIT set, a successful install rewrites the marker.
  # Each logged line also carries the kernel-build environment. With
  # OMLX_KERNELS_PRESENT set, the fake venv holds a compiled native kernel.
  cat > "${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
venvs="${BATS_TMPDIR}/venvs-${BATS_TEST_NAME// /_}"
ref="$(grep -E '^readonly OMLX_GIT_REF=' "${REPO_ROOT}/install.sh" | cut -d'"' -f2)"
commit="${ref}"
if [[ -n "${OMLX_INSTALLED_MARKER:-}" && -f "${OMLX_INSTALLED_MARKER}" ]]; then
  commit="$(cat "${OMLX_INSTALLED_MARKER}")"
fi
case "$1" in
  list)
    [[ -n "${commit}" ]] && echo "omlx 0.7.0rc1"
    echo "open-webui 0.6.43"
    ;;
  environment)
    d="${venvs}/omlx/lib/python3.12/site-packages/omlx-0.7.0rc1.dist-info"
    rm -rf "${venvs}"
    if [[ -n "${commit}" && "${commit}" != "none" ]]; then
      mkdir -p "${d}"
      printf '{"url": "https://github.com/jundot/omlx.git", "vcs_info": {"vcs": "git", "commit_id": "%s"}}\n' "${commit}" > "${d}/direct_url.json"
      if [[ -n "${OMLX_KERNELS_PRESENT:-}" ]]; then
        mkdir -p "${d%/*}/omlx/custom_kernels/attention"
        : > "${d%/*}/omlx/custom_kernels/attention/_ext.cpython-312-darwin.so"
      fi
    fi
    echo "${venvs}"
    ;;
  uninstall)
    echo "$*" >> "${PIPX_UNINSTALL_LOG:-/dev/null}"
    ;;
  install)
    if [[ "$*" == *"omlx.git@"* ]]; then
      echo "$* kernel=${OMLX_WITH_CUSTOM_KERNEL:-0} nocache=${UV_NO_CACHE:-0}" >> "${OMLX_INSTALL_LOG:-/dev/null}"
      if [[ -n "${OMLX_INSTALLED_MARKER:-}" && -n "${OMLX_INSTALL_RESULT_COMMIT:-}" ]]; then
        echo "${OMLX_INSTALL_RESULT_COMMIT}" > "${OMLX_INSTALLED_MARKER}"
      fi
    fi
    ;;
  uninstall)
    echo "$*" >> "${OMLX_INSTALL_LOG:-/dev/null}"
    ;;
esac
exit 0
SH
  chmod +x "${STUB_BIN}/pipx"

  # Stub python3.12: handles compat-Python check and venv creation.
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

  # Stub xcrun: the host's Metal Toolchain must not decide the result.
  cat > "${STUB_BIN}/xcrun" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "metal" && -n "${METAL_PRESENT:-}" ]]
SH
  chmod +x "${STUB_BIN}/xcrun"

  export PATH="${STUB_BIN}:${PATH}"
}

# Seeds the installed commit; the fake venv holds lib/python3.12, which matches
# the stubbed python3.12 that install.sh picks as PIPX_PYTHON.
_c5_case() {
  export OMLX_INSTALLED_MARKER="${BATS_TMPDIR}/omlx-marker-${BATS_TEST_NAME}"
  echo "$1" >"${OMLX_INSTALLED_MARKER}"
  export OMLX_INSTALL_LOG="${BATS_TMPDIR}/omlx-install-log-${BATS_TEST_NAME}"
  : >"${OMLX_INSTALL_LOG}"
  export PIPX_UNINSTALL_LOG="${BATS_TMPDIR}/pipx-uninstall-log-${BATS_TEST_NAME}"
  : >"${PIPX_UNINSTALL_LOG}"
}

_c5_assert_in_place() {
  [ "$status" -eq 0 ]
  [ "$(grep -c 'omlx.git@' "${OMLX_INSTALL_LOG}")" = "1" ]
  [ "$(grep -c -- '--force' "${OMLX_INSTALL_LOG}")" = "1" ]
  [ "$(grep -c -- '--python' "${OMLX_INSTALL_LOG}")" = "0" ]
  [ ! -s "${PIPX_UNINSTALL_LOG}" ]
}

@test "omlx reinstall at another commit, venv python matching: one --force install, no --python, no uninstall" {
  _c5_case "0123456789abcdef0123456789abcdef01234567"
  run "${REPO_ROOT}/install.sh"
  _c5_assert_in_place
}

@test "omlx reinstall with unreadable commit and unreadable venv python: one --force install, no --python, no uninstall" {
  _c5_case "none"
  run "${REPO_ROOT}/install.sh"
  _c5_assert_in_place
}

@test "omlx reinstall for missing kernels, venv python matching: one --force install, no --python, no uninstall" {
  _c5_case "$(grep -E '^readonly OMLX_GIT_REF=' "${REPO_ROOT}/install.sh" | cut -d'"' -f2)"
  export METAL_PRESENT=1
  run "${REPO_ROOT}/install.sh"
  _c5_assert_in_place
}

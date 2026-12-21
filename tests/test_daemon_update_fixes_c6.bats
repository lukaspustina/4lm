#!/usr/bin/env bats
#
# daemon-update-fixes C6: an omlx venv whose lib/python<X.Y> differs from
# PIPX_PYTHON's major.minor is uninstalled, then installed with --python and
# without --force.

load helpers/setup

setup() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat >"${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "tee" ]] && cat >/dev/null
exit 0
SH
  # omlx sits at another commit in a python3.11 venv; every omlx uninstall and
  # install is appended to PIPX_LOG in call order.
  cat >"${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
venvs="${BATS_TMPDIR}/venvs-${BATS_TEST_NAME// /_}"
case "$1" in
  list)
    echo "omlx 0.7.0rc1"
    echo "open-webui 0.6.43"
    ;;
  environment)
    d="${venvs}/omlx/lib/python3.11/site-packages/omlx-0.7.0rc1.dist-info"
    rm -rf "${venvs}"
    mkdir -p "${d}"
    printf '{"vcs_info": {"vcs": "git", "commit_id": "0123456789abcdef0123456789abcdef01234567"}}\n' >"${d}/direct_url.json"
    echo "${venvs}"
    ;;
  uninstall)
    [[ "$2" == "omlx" ]] && echo "$*" >>"${PIPX_LOG}"
    ;;
  install)
    [[ "$*" == *"omlx.git@"* ]] && echo "$*" >>"${PIPX_LOG}"
    ;;
esac
exit 0
SH
  cat >"${STUB_BIN}/python3.12" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == "-m" && "$2" == "venv" && -n "$3" ]]; then
  mkdir -p "$3/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' >"$3/bin/pip"
  chmod +x "$3/bin/pip"
fi
exit 0
SH
  cat >"${STUB_BIN}/xcrun" <<'SH'
#!/usr/bin/env bash
exit 1
SH
  chmod +x "${STUB_BIN}"/*
  export PATH="${STUB_BIN}:${PATH}"
  export PIPX_LOG="${BATS_TMPDIR}/pipx-log-${BATS_TEST_NAME}"
  : >"${PIPX_LOG}"
}

@test "install.sh uninstalls omlx then installs with --python and no --force when the venv python differs" {
  git_ref=$(grep -E '^readonly OMLX_GIT_REF=' "${REPO_ROOT}/install.sh" | cut -d'"' -f2)

  run "${REPO_ROOT}/install.sh"
  [ "$status" -eq 0 ]

  [ "$(wc -l <"${PIPX_LOG}" | tr -d ' ')" = "2" ]
  [ "$(sed -n 1p "${PIPX_LOG}")" = "uninstall omlx" ]
  [ "$(sed -n 2p "${PIPX_LOG}")" = "install --python python3.12 git+https://github.com/jundot/omlx.git@${git_ref}" ]
}

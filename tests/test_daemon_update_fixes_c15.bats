#!/usr/bin/env bats
#
# daemon-update-fixes C15: omlx installed at another commit in a venv built
# for python3.11 while PIPX_PYTHON is python3.12. pipx rejects `--force` with
# `--python`, so install.sh must uninstall omlx first and then install it
# with `--python`, never passing `--force` alongside.

load helpers/setup

setup() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  PIPX_CALLS="${BATS_TMPDIR}/pipx-calls-${BATS_TEST_NAME}"
  : >"${PIPX_CALLS}"
  export PIPX_CALLS

  cat >"${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "tee" ]] && cat >/dev/null
exit 0
SH

  # Records every omlx-related pipx call, in order. The installed omlx sits at
  # an old commit inside a python3.11 venv.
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
    printf '{"url": "https://github.com/jundot/omlx.git", "vcs_info": {"vcs": "git", "commit_id": "0123456789abcdef0123456789abcdef01234567"}}\n' > "${d}/direct_url.json"
    echo "${venvs}"
    ;;
  uninstall | install)
    if [[ "$*" == *omlx* ]]; then
      echo "$*" >>"${PIPX_CALLS}"
    fi
    ;;
esac
exit 0
SH

  cat >"${STUB_BIN}/python3.12" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == "-m" && "$2" == "venv" && -n "$3" ]]; then
  mkdir -p "$3/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$3/bin/pip"
  chmod +x "$3/bin/pip"
fi
exit 0
SH

  cat >"${STUB_BIN}/xcrun" <<'SH'
#!/usr/bin/env bash
exit 1
SH
  chmod +x "${STUB_BIN}/sudo" "${STUB_BIN}/pipx" "${STUB_BIN}/python3.12" "${STUB_BIN}/xcrun"
  export PATH="${STUB_BIN}:${PATH}"
}

@test "install.sh uninstalls omlx then installs it with --python, never --force, across a python minor change" {
  git_ref=$(grep -E '^readonly OMLX_GIT_REF=' "${REPO_ROOT}/install.sh" | cut -d'"' -f2)

  run "${REPO_ROOT}/install.sh"
  [ "$status" -eq 0 ]

  [ "$(wc -l <"${PIPX_CALLS}" | tr -d ' ')" = "2" ]
  [ "$(sed -n 1p "${PIPX_CALLS}")" = "uninstall omlx" ]
  [ "$(sed -n 2p "${PIPX_CALLS}")" = "install --python python3.12 git+https://github.com/jundot/omlx.git@${git_ref}" ]
  [ "$(grep -c -- '--force' "${PIPX_CALLS}")" = "0" ]
}

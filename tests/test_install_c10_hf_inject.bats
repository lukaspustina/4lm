#!/usr/bin/env bats
# C10: install.sh §9c takes the inject branch when `pipx list --short` lists
# huggingface-hub and exits 0.

load helpers/setup

setup() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat > "${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "tee" ]] && cat > /dev/null
exit 0
SH
  cat > "${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
venvs="${BATS_TMPDIR}/venvs-c10"
ref="$(grep -E '^readonly OMLX_GIT_REF=' "${REPO_ROOT}/install.sh" | cut -d'"' -f2)"
case "$1" in
  list)
    echo "huggingface-hub 1.0.0"
    echo "omlx 0.7.0rc1"
    echo "open-webui 0.6.43"
    ;;
  environment)
    d="${venvs}/omlx/lib/python3.12/site-packages/omlx-0.7.0rc1.dist-info"
    rm -rf "${venvs}"
    mkdir -p "${d}"
    printf '{"vcs_info": {"vcs": "git", "commit_id": "%s"}}\n' "${ref}" > "${d}/direct_url.json"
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
  chmod +x "${STUB_BIN}"/*
  export PATH="${STUB_BIN}:${PATH}"
}

@test "C10: pipx list naming huggingface-hub (exit 0) takes the inject branch" {
  run "${REPO_ROOT}/install.sh"
  [ "$status" -eq 0 ]
  [[ "${output}" == *"hf-transfer already injected into huggingface-hub venv"* ]] || false
  [[ "${output}" == *"socksio already injected into huggingface-hub venv"* ]] || false
}

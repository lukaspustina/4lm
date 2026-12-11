#!/usr/bin/env bats
#
# SDD shellcheck-012, C11: a failing `pipx list --short` that still prints
# "huggingface-hub 1.0.0" must take the not-installed branch at install.sh §9c,
# so no extras are injected into the huggingface-hub venv.

load helpers/setup

setup() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  export NEWSYSLOG_CONF="${BATS_TMPDIR}/newsyslog-${BATS_TEST_NAME}.conf"
  rm -f "${NEWSYSLOG_CONF}"
  PIPX_RECORD="${BATS_TMPDIR}/pipx-record-${BATS_TEST_NAME}"
  : >"${PIPX_RECORD}"
  export PIPX_RECORD

  printf '#!/usr/bin/env bash\ncase "$1" in grep|install|tee) cat >/dev/null 2>&1 <&0 || true;; esac\nexit 0\n' >"${STUB_BIN}/sudo"
  printf '#!/usr/bin/env bash\nexit 0\n' >"${STUB_BIN}/visudo"
  printf '#!/usr/bin/env bash\nexit 0\n' >"${STUB_BIN}/brew"

  cat >"${STUB_BIN}/pipx" <<SH
#!/usr/bin/env bash
echo "\$@" >>"${PIPX_RECORD}"
if [[ "\$1" == "list" && "\$2" == "--short" ]]; then
  echo "huggingface-hub 1.0.0"
  exit 1
fi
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
  chmod +x "${STUB_BIN}"/*
  export PATH="${STUB_BIN}:${PATH}"
}

@test "install.sh skips huggingface-hub extras when pipx list --short exits 1" {
  run "${REPO_ROOT}/install.sh" --backend-only
  [ "$status" -eq 0 ]
  [ "$(grep -c -E '^(inject|runpip) huggingface-hub' "${PIPX_RECORD}")" = "0" ]
  [[ "${output}" != *"already injected into huggingface-hub venv"* ]] || false
}

#!/usr/bin/env bats
# C11: root `4lm stop` in daemon mode fails loudly when the system job is still listed
# after the stop bound, naming the job and the manual retry.

bats_require_minimum_version 1.5.0

load helpers/setup

BIN="${REPO_ROOT}/bin/4lm"

setup() {
  mkdir -p "${HOME}/.4lm/launchd" "${HOME}/.4lm/config/profiles" "${HOME}/.4lm/logs"
  cp "${REPO_ROOT}/config/network.example.yaml" "${HOME}/.4lm/config/network.yaml"
  sed "s|__HOME__|${HOME}|g" "${REPO_ROOT}/launchd/com.4lm.backend.plist" \
    >"${HOME}/.4lm/launchd/com.4lm.backend.plist"

  export FOURLM_DAEMON_PLIST="${BATS_TMPDIR}/daemon-${BATS_TEST_NAME}.plist"
  cp "${HOME}/.4lm/launchd/com.4lm.backend.plist" "${FOURLM_DAEMON_PLIST}"
  plutil -insert UserName -string _svc4lm "${FOURLM_DAEMON_PLIST}"

  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat >"${STUB_BIN}/id" <<'SH'
#!/usr/bin/env bash
case "$*" in
  -u) echo 0 ;;
  -un) echo root ;;
  *) exec /usr/bin/id "$@" ;;
esac
SH
  chmod +x "${STUB_BIN}/id"
  export PATH="${STUB_BIN}:${PATH}"
}

@test "root stop fails and names the job and sudo 4lm stop when the job stays listed" {
  # The launchctl stub prints the same output after bootout: the job never leaves the list.
  export LAUNCHCTL_PRINT_OUTPUT="state = running"
  export STOP_WAIT_SECS=1
  run timeout 20 "${BIN}" stop
  [ "$status" -ne 0 ]
  [ "$status" -ne 124 ]
  [[ "$output" == *"system/com.4lm.backend"* ]] || false
  [[ "$output" == *"sudo 4lm stop"* ]] || false
}

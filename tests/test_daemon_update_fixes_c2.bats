#!/usr/bin/env bats
# Daemon `sudo 4lm stop` returns only once the system job is gone from launchd:
# bootout is asynchronous, so a following `install` could race a job that is
# still listed. The wait is bounded by STOP_WAIT_SECS.

bats_require_minimum_version 1.5.0

load helpers/setup

BIN="${REPO_ROOT}/bin/4lm"
SVC=_svc4lm

setup() {
  mkdir -p "${HOME}/.4lm/launchd" "${HOME}/.4lm/config/profiles" "${HOME}/.4lm/logs"
  cp "${REPO_ROOT}/config/network.example.yaml" "${HOME}/.4lm/config/network.yaml"
  sed "s|__HOME__|${HOME}|g" "${REPO_ROOT}/launchd/com.4lm.backend.plist" \
    >"${HOME}/.4lm/launchd/com.4lm.backend.plist"

  export FOURLM_DAEMON_PLIST="${BATS_TMPDIR}/daemon-${BATS_TEST_NAME}.plist"
  cp "${HOME}/.4lm/launchd/com.4lm.backend.plist" "${FOURLM_DAEMON_PLIST}"
  plutil -insert UserName -string "${SVC}" "${FOURLM_DAEMON_PLIST}"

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
  # Stateful launchctl: the job is listed until bootout ran and then
  # LISTED_AFTER_BOOTOUT further `print` calls have failed to see it go.
  cat >"${STUB_BIN}/launchctl" <<'SH'
#!/usr/bin/env bash
state="${STUB_STATE}"
case "$1" in
  bootout) echo booted >"${state}.booted"; echo 0 >"${state}.after" ;;
  print)
    if [[ -f "${state}.booted" ]]; then
      n="$(<"${state}.after")"
      echo $((n + 1)) >"${state}.after"
      if ((n >= LISTED_AFTER_BOOTOUT)); then
        touch "${state}.gone"
        exit 113
      fi
    fi
    echo "state = running"
    ;;
esac
exit 0
SH
  chmod +x "${STUB_BIN}/id" "${STUB_BIN}/launchctl"
  export PATH="${STUB_BIN}:${PATH}"
  export STUB_STATE="${BATS_TMPDIR}/state-${BATS_TEST_NAME}"
  rm -f "${STUB_STATE}".*
}

@test "daemon stop returns only after launchctl print no longer lists the job" {
  export LISTED_AFTER_BOOTOUT=3 STOP_WAIT_SECS=20
  run "${BIN}" stop
  [ "$status" -eq 0 ]
  [ -f "${STUB_STATE}.gone" ]
  [ "$(<"${STUB_STATE}.after")" -eq 4 ]
}

@test "daemon stop fails naming the job and the retry when it stays listed" {
  export LISTED_AFTER_BOOTOUT=100000 STOP_WAIT_SECS=2
  run "${BIN}" stop
  [ "$status" -ne 0 ]
  [[ "$output" == *"com.4lm.backend"* ]] || false
  [[ "$output" == *"sudo 4lm stop"* ]] || false
  [ ! -f "${STUB_STATE}.gone" ]
}

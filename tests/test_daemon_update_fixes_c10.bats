#!/usr/bin/env bats
# Daemon stop then start: launchd keeps listing a booted-out job while a large
# process exits, and cannot kickstart it meanwhile. stop must wait for the job
# to go, so start bootstraps instead of taking the failing kickstart branch.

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
  export LAUNCHCTL_STATE="${BATS_TMPDIR}/lc-state-${BATS_TEST_NAME}"
  echo loaded >"${LAUNCHCTL_STATE}"
  cat >"${STUB_BIN}/launchctl" <<'SH'
#!/usr/bin/env bash
echo "$*" >>"${LAUNCHCTL_LOG}"
st="$(cat "${LAUNCHCTL_STATE}" 2>/dev/null || echo gone)"
case "$1" in
  print)
    case "${st}" in
      loaded) echo "state = running" ;;
      [1-9])
        if [ "${st}" -gt 1 ]; then echo $((st - 1)) >"${LAUNCHCTL_STATE}"; else echo gone >"${LAUNCHCTL_STATE}"; fi
        echo "state = exiting"
        ;;
      *) exit 113 ;;
    esac
    ;;
  bootout) [ "${st}" = loaded ] && echo 3 >"${LAUNCHCTL_STATE}" ;;
  bootstrap) [ "${st}" = gone ] || exit 5; echo loaded >"${LAUNCHCTL_STATE}" ;;
  kickstart) [ "${st}" = loaded ] || { echo "Could not find service" >&2; exit 113; } ;;
esac
exit 0
SH
  cat >"${STUB_BIN}/id" <<'SH'
#!/usr/bin/env bash
case "$*" in
  -u) echo "${STUB_UID:-$(/usr/bin/id -u)}" ;;
  -un) echo "${STUB_USER:-$(/usr/bin/id -un)}" ;;
  *) exec /usr/bin/id "$@" ;;
esac
SH
  cat >"${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
echo "$*" >>"${SUDO_LOG}"
exit 0
SH
  chmod +x "${STUB_BIN}/launchctl" "${STUB_BIN}/id" "${STUB_BIN}/sudo"
  export PATH="${STUB_BIN}:${PATH}"
  export SUDO_LOG="${BATS_TMPDIR}/sudo-${BATS_TEST_NAME}.log"
  : >"${SUDO_LOG}"
}

@test "root stop waits out a lingering job so start bootstraps" {
  export STUB_UID=0 STUB_USER=root
  export STOP_WAIT_SECS=10
  run "${BIN}" stop
  [ "$status" -eq 0 ]
  run "${BIN}" start
  [ "$status" -eq 0 ]
  [ "$(tail -n 1 "${LAUNCHCTL_LOG}")" = "bootstrap system ${FOURLM_DAEMON_PLIST}" ]
}

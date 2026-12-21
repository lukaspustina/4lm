#!/usr/bin/env bats
# C12: in a GUI (non-daemon) install, `4lm stop backend` waits until launchd
# drops the job, so the following `4lm start backend` bootstraps it again.

bats_require_minimum_version 1.5.0

load helpers/setup

BIN="${REPO_ROOT}/bin/4lm"

setup() {
  # A prepared install: start refuses without the active profile's runtime dir.
  mkdir -p "${HOME}/.4lm/runtime/default/models"
  mkdir -p "${HOME}/.4lm/launchd" "${HOME}/.4lm/config/profiles" "${HOME}/.4lm/logs"
  cp "${REPO_ROOT}/config/profiles/default.yaml" "${HOME}/.4lm/config/profiles/default.yaml"
  ln -sfn "${HOME}/.4lm/config/profiles/default.yaml" "${HOME}/.4lm/config/active-profile"
  cp "${REPO_ROOT}/config/network.example.yaml" "${HOME}/.4lm/config/network.yaml"
  sed "s|__HOME__|${HOME}|g" "${REPO_ROOT}/launchd/com.4lm.backend.plist" \
    >"${HOME}/.4lm/launchd/com.4lm.backend.plist"

  # Stateful launchctl: a booted-out job stays listed for three more `print`
  # calls and cannot be kickstarted meanwhile, as launchd does while a large
  # process exits.
  STUB_DIR="${BATS_TEST_TMPDIR}/stubs"
  mkdir -p "${STUB_DIR}"
  export LAUNCHCTL_STATE="${BATS_TEST_TMPDIR}/lc-state"
  cat >"${STUB_DIR}/launchctl" <<'SH'
#!/usr/bin/env bash
echo "$*" >>"${LAUNCHCTL_LOG}"
st="$(cat "${LAUNCHCTL_STATE}" 2>/dev/null || echo gone)"
case "$1" in
  print)
    case "${st}" in
      loaded) echo "state = running" ;;
      [1-9])
        if [ "${st}" -gt 1 ]; then echo $((st - 1)) >"${LAUNCHCTL_STATE}"; else echo gone >"${LAUNCHCTL_STATE}"; fi
        echo "state = exiting" ;;
      *) exit 113 ;;
    esac ;;
  bootout) [ "${st}" = loaded ] && echo 3 >"${LAUNCHCTL_STATE}"; exit 0 ;;
  bootstrap) [ "${st}" = gone ] || exit 5; echo loaded >"${LAUNCHCTL_STATE}" ;;
  kickstart) [ "${st}" = loaded ] || { echo "Could not find service" >&2; exit 113; } ;;
esac
exit 0
SH
  chmod +x "${STUB_DIR}/launchctl"
  export PATH="${STUB_DIR}:${PATH}"
}

@test "C12 GUI stop backend then start backend leaves the job loaded after a slow bootout" {
  echo loaded >"${LAUNCHCTL_STATE}"
  # Larger than three 0.5 s polls, small enough to keep the test fast.
  export STOP_WAIT_SECS=5

  run "${BIN}" stop backend
  run "${BIN}" start backend

  [ "$(cat "${LAUNCHCTL_STATE}")" = loaded ]
  grep -q "^bootstrap gui/.* ${HOME}/.4lm/launchd/com.4lm.backend.plist$" "${LAUNCHCTL_LOG}"
}

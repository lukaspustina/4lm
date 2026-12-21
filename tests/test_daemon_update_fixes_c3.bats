#!/usr/bin/env bats
# C3: GUI service_stop returns only once `is_loaded <label>` fails, within a
# bounded wait (STOP_WAIT_SECS, default 60); on timeout it warns naming the
# label and returns 1, so `4lm stop` exits non-zero and `4lm uninstall` stops.

bats_require_minimum_version 1.5.0

load helpers/setup

BIN="${REPO_ROOT}/bin/4lm"

setup() {
  mkdir -p "${HOME}/.4lm/launchd" "${HOME}/.4lm/config/profiles" "${HOME}/.4lm/logs" "${HOME}/.local/bin"
  cp "${REPO_ROOT}/config/profiles/default.yaml" "${HOME}/.4lm/config/profiles/default.yaml"
  ln -sfn "${HOME}/.4lm/config/profiles/default.yaml" "${HOME}/.4lm/config/active-profile"
  cp "${REPO_ROOT}/config/network.example.yaml" "${HOME}/.4lm/config/network.yaml"
  for p in "${REPO_ROOT}"/launchd/*.plist; do
    sed "s|__HOME__|${HOME}|g" "$p" > "${HOME}/.4lm/launchd/$(basename "$p")"
  done

  # Stateful launchctl stub. State dir holds the countdown of `print` calls
  # that still succeed after a bootout; STUCK=1 means it never drops.
  STATE="${BATS_TMPDIR}/c3-state-${BATS_TEST_NUMBER}"
  rm -rf "${STATE}"
  mkdir -p "${STATE}" "${BATS_TMPDIR}/c3-bin-${BATS_TEST_NUMBER}"
  export C3_STATE="${STATE}"
  cat > "${BATS_TMPDIR}/c3-bin-${BATS_TEST_NUMBER}/launchctl" <<'SH'
#!/usr/bin/env bash
state="${C3_STATE}"
case "${1:-}" in
  print)
    label="${2##*/}"
    if [[ -f "${state}/${label}.countdown" ]]; then
      n="$(<"${state}/${label}.countdown")"
      if ((n <= 0)) && [[ "${C3_STUCK:-0}" != 1 ]]; then
        : > "${state}/${label}.dropped"
        exit 1
      fi
      [[ "${C3_STUCK:-0}" == 1 ]] || echo $((n - 1)) > "${state}/${label}.countdown"
      exit 0
    fi
    [[ -f "${state}/${label}.loaded" ]] && exit 0
    exit 1
    ;;
  bootout)
    label="${2##*/}"
    echo 3 > "${state}/${label}.countdown"
    exit 0
    ;;
esac
exit 0
SH
  chmod +x "${BATS_TMPDIR}/c3-bin-${BATS_TEST_NUMBER}/launchctl"
  export PATH="${BATS_TMPDIR}/c3-bin-${BATS_TEST_NUMBER}:${PATH}"
  : > "${STATE}/com.4lm.backend.loaded"
  : > "${STATE}/com.4lm.webui.loaded"
}

@test "c3: stop backend waits until launchd drops the job, then reports stopped" {
  run "${BIN}" stop backend
  [ "$status" -eq 0 ]
  # The job stays listed for 3 print calls after bootout; stop must have
  # polled until print finally failed.
  [ -f "${STATE}/com.4lm.backend.dropped" ]
  [[ "$output" == *"stopped"* ]]
}

@test "c3: stop backend times out with a warning naming the label and exits 1" {
  export C3_STUCK=1 STOP_WAIT_SECS=2
  run -1 "${BIN}" stop backend
  [ "$status" -eq 1 ]
  [[ "$output" == *"com.4lm.backend"* ]]
  [[ "$output" == *"warn:"*"com.4lm.backend"* ]]
  [[ "$output" != *"com.4lm.backend stopped"* ]]
}

@test "c3: uninstall stops before removing further when the stop times out" {
  export C3_STUCK=1 STOP_WAIT_SECS=2
  ln -s "${REPO_ROOT}/bin/4lm" "${HOME}/.local/bin/4lm"
  run "${BIN}" uninstall --confirm
  [ "$status" -ne 0 ]
  [ -L "${HOME}/.local/bin/4lm" ]
  [[ "$output" != *"removed ${HOME}/.local/bin/4lm"* ]]
}

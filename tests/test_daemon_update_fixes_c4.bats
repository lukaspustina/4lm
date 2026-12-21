#!/usr/bin/env bats
# C4: the stop wait bound is 60 s polled every 0.5 s, overridable through
# STOP_WAIT_SECS (BACKEND_POLL_SECS pattern).

bats_require_minimum_version 1.5.0

load helpers/setup

BIN="${REPO_ROOT}/bin/4lm"

@test "stop wait: STOP_WAIT_SECS defaults to 60 s with a 0.5 s poll" {
  run grep -E '^readonly STOP_WAIT_SECS="\$\{STOP_WAIT_SECS:-60\}"' "${BIN}"
  [ "${status}" -eq 0 ]
  run grep -E 'sleep 0\.5' "${BIN}"
  [ "${status}" -eq 0 ]
}

@test "stop wait: a job launchd never drops times out at the STOP_WAIT_SECS bound" {
  mkdir -p "${HOME}/.4lm/launchd" "${HOME}/.4lm/config"
  cp "${REPO_ROOT}/config/network.example.yaml" "${HOME}/.4lm/config/network.yaml"
  sed "s|__HOME__|${HOME}|g" "${REPO_ROOT}/launchd/com.4lm.backend.plist" \
    >"${HOME}/.4lm/launchd/com.4lm.backend.plist"
  stubs="${BATS_TMPDIR}/c4-stubs-${BATS_TEST_NAME}"
  mkdir -p "${stubs}"
  # print always succeeds and bootout is a no-op: the job never drops.
  printf '#!/usr/bin/env bash\nexit 0\n' >"${stubs}/launchctl"
  chmod +x "${stubs}/launchctl"
  export PATH="${stubs}:${PATH}"
  export STOP_WAIT_SECS=2

  SECONDS=0
  run timeout 20 "${BIN}" stop backend
  [ "${status}" -ne 124 ]
  [ "${SECONDS}" -ge 2 ]
  [ "${SECONDS}" -lt 10 ]
  [[ "${output}" == *"2s"* ]]
}

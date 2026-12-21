#!/usr/bin/env bats
# C13: a GUI job that stays listed past the stop bound makes `4lm stop backend`
# exit non-zero with a warning naming com.4lm.backend.

bats_require_minimum_version 1.5.0

load helpers/setup

BIN="${REPO_ROOT}/bin/4lm"

setup() {
  mkdir -p "${HOME}/.4lm/launchd" "${HOME}/.4lm/config/profiles" "${HOME}/.4lm/logs"
  cp "${REPO_ROOT}/config/profiles/default.yaml" "${HOME}/.4lm/config/profiles/default.yaml"
  ln -sfn "${HOME}/.4lm/config/profiles/default.yaml" "${HOME}/.4lm/config/active-profile"
  cp "${REPO_ROOT}/config/network.example.yaml" "${HOME}/.4lm/config/network.yaml"
  for p in "${REPO_ROOT}"/launchd/*.plist; do
    sed "s|__HOME__|${HOME}|g" "$p" > "${HOME}/.4lm/launchd/$(basename "$p")"
  done
}

@test "stop backend: GUI job still listed past the stop bound exits non-zero and warns" {
  # The launchctl stub answers `print` with output for every call, so the job
  # never leaves the list after bootout.
  export LAUNCHCTL_PRINT_OUTPUT="state = running"
  export STOP_WAIT_SECS=1
  run --separate-stderr "${BIN}" stop backend
  [ "$status" -ne 0 ]
  [[ "$stderr" == *"warn:"*"com.4lm.backend"* ]]
}

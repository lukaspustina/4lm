#!/usr/bin/env bats
#
# is_running() must report "not running" when launchctl fails, even if its
# output (printed before the failure) contains "state = running".

bats_require_minimum_version 1.5.0
load helpers/setup

setup() {
  STUB_DIR="${BATS_TEST_TMPDIR}/stub"
  mkdir -p "${STUB_DIR}"
  cat >"${STUB_DIR}/launchctl" <<'STUB'
#!/usr/bin/env bash
printf '\tstate = running\n'
exit 1
STUB
  chmod +x "${STUB_DIR}/launchctl"
}

@test "is_running: launchctl printing 'state = running' but exiting 1 returns non-zero" {
  run bash -c "
    export PATH='${STUB_DIR}':\"\${PATH}\"
    source '${REPO_ROOT}/bin/4lm'
    is_running com.4lm.test
  "
  [ "$status" -ne 0 ]
}

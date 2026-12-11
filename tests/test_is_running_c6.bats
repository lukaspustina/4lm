#!/usr/bin/env bats
#
# is_running(): a service whose launchctl state is "waiting" is not running.

bats_require_minimum_version 1.5.0
load helpers/setup

@test "is_running: launchctl printing 'state = waiting' returns non-zero" {
  local stubdir="${BATS_TEST_TMPDIR}/stub"
  mkdir -p "${stubdir}"
  printf '#!/usr/bin/env bash\necho "state = waiting"\nexit 0\n' >"${stubdir}/launchctl"
  chmod +x "${stubdir}/launchctl"

  run bash -c "
    export PATH='${stubdir}':\"\${PATH}\"
    source '${REPO_ROOT}/bin/4lm'
    is_running com.4lm.test
  "
  [ "$status" -ne 0 ]
}

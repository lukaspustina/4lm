#!/usr/bin/env bats
#
# is_running(): a launchctl that prints "state = running" and exits 0
# makes it return 0 (protects the SC2337 capture-then-here-string rewrite).

bats_require_minimum_version 1.5.0
load helpers/setup

setup() {
  STUB_DIR="${BATS_TEST_TMPDIR}/stub"
  mkdir -p "${STUB_DIR}"
  cat >"${STUB_DIR}/launchctl" <<'STUB'
#!/usr/bin/env bash
printf 'gui/501/com.4lm.test = {\n\tstate = running\n}\n'
exit 0
STUB
  chmod +x "${STUB_DIR}/launchctl"
}

@test "is_running: launchctl printing 'state = running' returns 0" {
  run bash -c "
    export PATH='${STUB_DIR}':\"\${PATH}\"
    export HOME='${HOME}'
    source '${REPO_ROOT}/bin/4lm'
    is_running com.4lm.test
  "
  [ "$status" -eq 0 ]
}

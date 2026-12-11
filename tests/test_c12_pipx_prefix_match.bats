#!/usr/bin/env bats
#
# SDD shellcheck-012 C12: the install.sh webui-artifact probe matches the
# pipx package name exactly (`^open-webui `), not a longer name sharing the
# prefix. Observable: the backend-only notice is printed only on a real match.

bats_require_minimum_version 1.5.0
load helpers/setup

readonly EXPECTED_NOTICE="WebUI artifacts found; not managed in backend-only mode."

_stub_pipx_listing() {
  STUB_BIN="${BATS_TMPDIR}/stubs-${BATS_TEST_NAME}"
  mkdir -p "${STUB_BIN}"
  cat >"${STUB_BIN}/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "tee" ]] && cat >/dev/null
exit 0
SH
  cat >"${STUB_BIN}/pipx" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == "list" ]]; then
  echo "${PIPX_LIST_LINE}"
fi
exit 0
SH
  chmod +x "${STUB_BIN}/sudo" "${STUB_BIN}/pipx"
  export PATH="${STUB_BIN}:${PATH}"
}

@test "pipx list line open-webui-extra does not trigger the webui-artifact notice" {
  _stub_pipx_listing
  # No webui plist or start script exists under the sandboxed HOME, so the
  # pipx arm alone decides.
  [ ! -e "${HOME}/.4lm/launchd/com.4lm.webui.plist" ]
  [ ! -e "${HOME}/.4lm/bin/4lm-webui-start.sh" ]

  # Control: an exact open-webui line does print the notice.
  PIPX_LIST_LINE="open-webui 1.0" run "${REPO_ROOT}/install.sh" --backend-only
  [[ "${output}" == *"${EXPECTED_NOTICE}"* ]]

  rm -rf "${HOME}"
  mkdir -p "${HOME}"
  PIPX_LIST_LINE="open-webui-extra 1.0" run "${REPO_ROOT}/install.sh" --backend-only
  [[ "${output}" != *"${EXPECTED_NOTICE}"* ]]
}

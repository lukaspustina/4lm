#!/usr/bin/env bats
#
# daemon-update-fixes C17: the daemon Prerequisites in docs/setup.md name the
# hosts and the path the install needs.

load helpers/setup

@test "daemon Prerequisites name the network hosts and the pipx venvs path" {
  local section
  section="$(awk '/^\*\*Prerequisites\*\*/{f=1; next} /^\*\*Install\*\*/{f=0} f' "${REPO_ROOT}/docs/setup.md")"
  [ -n "${section}" ] || { echo "no daemon Prerequisites section"; return 1; }
  local needle
  for needle in \
    'github.com' \
    'pypi.org' \
    'files.pythonhosted.org' \
    '~/Library/Application Support/pipx/venvs'; do
    [[ "${section}" == *"${needle}"* ]] || { echo "Prerequisites missing: ${needle}"; return 1; }
  done
}

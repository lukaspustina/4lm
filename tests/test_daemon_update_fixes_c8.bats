#!/usr/bin/env bats
#
# daemon-update-fixes C8: the daemon Prerequisites in docs/setup.md name the
# outbound HTTPS hosts, why they matter for a hidden account, and where the
# pipx venvs may live.

load helpers/setup

@test "daemon Prerequisites name outbound hosts, the firewall reason and the pipx venvs path" {
  local section
  section="$(awk '
    /^\*\*Prerequisites\*\*/ { on = 1; next }
    on && /^\*\*Install\*\*/ { exit }
    on { print }
  ' "${REPO_ROOT}/docs/setup.md")"
  [ -n "${section}" ] || { echo "no daemon Prerequisites section"; return 1; }

  local needle
  for needle in \
    "github.com" \
    "pypi.org" \
    "files.pythonhosted.org" \
    "HTTPS" \
    "firewall" \
    "git fetch" \
    "~/Library/Application Support/pipx/venvs"; do
    [[ "${section}" == *"${needle}"* ]] || { echo "Prerequisites missing: ${needle}"; return 1; }
  done
}

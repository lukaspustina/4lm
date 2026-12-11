#!/usr/bin/env bats
#
# shellcheck-012 C5: doc lines that say how shellcheck is installed or pinned
# name version 0.12.0 and `just shellcheck-setup`; mention-only lines stay as is.

load helpers/setup

@test "install/pin doc lines name 0.12.0 and just shellcheck-setup" {
  # file | anchor regex of the install line (it may wrap onto the next line)
  local rows=(
    "README.md|core: shellcheck, shfmt"
    "docs/setup.md|installs Python 3.12, pipx, shellcheck"
    "docs/internals.md|^Brewfile .*core: shellcheck"
  )
  local row file anchor block
  for row in "${rows[@]}"; do
    file="${row%%|*}"
    anchor="${row#*|}"
    block="$(grep -A1 -E "${anchor}" "${REPO_ROOT}/${file}")"
    [ -n "${block}" ] || { echo "no install line in ${file}"; return 1; }
    [[ "${block}" == *"0.12.0"* ]] || { echo "${file}: missing 0.12.0"; return 1; }
    [[ "${block}" == *"just shellcheck-setup"* ]] || { echo "${file}: missing just shellcheck-setup"; return 1; }
  done
}

@test "mention-only shellcheck lines stay unchanged" {
  grep -qxF 'just lint         # shellcheck + shfmt -d' "${REPO_ROOT}/README.md"
  grep -qxF '`shellcheck`, `shfmt -d`, `bash -n`, `plutil -lint`, `xmllint --noout`,' "${REPO_ROOT}/README.md"
  grep -qxF -- '- Bash scripts: `set -euo pipefail`, `shellcheck` clean, `shfmt -i 2 -ci`.' "${REPO_ROOT}/README.md"
  grep -qxF '.github/workflows/         # macOS CI: shellcheck, shfmt, plutil, xmllint, bats; matrix runs default + backend-only' "${REPO_ROOT}/docs/internals.md"
}

#!/usr/bin/env bats
#
# daemon-update-fixes C1: the reproduction loop in bug.md exits 0 and prints
# only PASS lines, one per check.

@test "bug.md loop exits 0 and prints the five PASS lines" {
  cd "${BATS_TEST_DIRNAME}/.."
  local bug=specs/features/daemon-update-fixes/bug.md
  local loop
  loop="$(awk "/^bash <<'LOOP'\$/{on=1} on{print} /^LOOP\$/{on=0}" "${bug}")"
  [ -n "${loop}" ] || { echo "no LOOP block in ${bug}"; return 1; }

  run bash -c "${loop}"
  echo "${output}"
  [ "${status}" -eq 0 ]
  [[ "${output}" != *FAIL* ]]
  [[ "${output}" == *"PASS 1a daemon stop+start"* ]]
  [[ "${output}" == *"PASS 1b GUI stop+start"* ]]
  [[ "${output}" == *"PASS 2 (3.12 venv) "* ]]
  [[ "${output}" == *"PASS 2 (3.11 venv) "* ]]
  [[ "${output}" == *"PASS 3 docs/setup.md"* ]]
}

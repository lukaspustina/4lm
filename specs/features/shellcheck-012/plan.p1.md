## Phase 1 — Fix the SC2337 races

## Groups
G1: C1, C2, C3, C14

## Plan
### G1
1. bin/4lm — change — expand the one-line `is_running` into a multi-line body: `local out` on its own line, then `out=$(launchctl print "${LAUNCHD_DOMAIN}/$1" 2>/dev/null) && grep -q "state = running" <<<"${out}"` as the function's last command (its return value); `is_loaded` on the line above stays unchanged; the `launchctl print` argument must contain no `)` (C1 regex `[^)]*`) — hangs on `is_running`, bin/4lm:150
2. bin/4lm — change — replace `find "${snap_dir}" -mindepth 1 -print -quit 2>/dev/null | grep -q . || return 1` with `local snap_entry` on its own line, `snap_entry=$(find "${snap_dir}" -mindepth 1 -print -quit 2>/dev/null) || return 1`, `[[ -n "${snap_entry}" ]] || return 1`; the comment above and the later `local incomplete` block stay — hangs on `hf_is_cached`, bin/4lm:256-275 (site :268)
3. bin/4lm — change — `if echo "${_ollama_list}" | grep -qF "${_path}"; then` becomes `if grep -qF "${_path}" <<<"${_ollama_list}"; then`, no `--` — hangs on `_doctor_check_models_cached`, bin/4lm:1710 (site :1718)
4. install.sh — change — inside the §0b subshell, last `||` arm becomes `(command -v pipx >/dev/null 2>&1 && _pipx_webui=$(pipx list --short 2>/dev/null) && grep -q '^open-webui ' <<<"${_pipx_webui}")` — hangs on the `webui_artifacts_present` detection, install.sh:110-115 (site :113)
5. install.sh — change — `if _pipx_legacy=$(pipx list --short 2>/dev/null) && grep -q "^mlx-openai-server " <<<"${_pipx_legacy}"; then` — hangs on the legacy mlx-openai-server removal, install.sh:315-320 (site :316)
6. install.sh — change — inside the requirements loop, `if _pipx_pkgs=$(pipx list --short 2>/dev/null) && grep -qE "^${pkg_listed} ${ver}( |$)" <<<"${_pipx_pkgs}"; then` (re-captured each iteration, as `pipx list` runs each iteration today) — hangs on the `while IFS= read -r line` pipx install loop, install.sh:322-340 (site :335)
7. install.sh — change — `if _pipx_hf=$(pipx list --short 2>/dev/null) && grep -q "^huggingface-hub " <<<"${_pipx_hf}"; then`; leave `omlx_listed=` at install.sh:366 untouched (not an SC2337 site, excluded by the C1 test) — hangs on §9c huggingface-hub inject block, install.sh:380-395 (site :386)
8. uninstall.sh — change — inside the requirements loop, `if _pipx_req=$(pipx list --short 2>/dev/null) && grep -qE "^${pkg_listed} " <<<"${_pipx_req}"; then` — hangs on the `while IFS= read -r line` pipx uninstall loop, uninstall.sh:111-121 (site :117)
9. uninstall.sh — change — inside the `for _pkg in omlx mlx-openai-server` loop, `if _pipx_git=$(pipx list --short 2>/dev/null) && grep -qE "^${_pkg} " <<<"${_pipx_git}"; then` — hangs on the git-installed package uninstall loop, uninstall.sh:123-128 (site :125)
10. Verify (no file change) — `/opt/homebrew/bin/shellcheck` (0.12.0, absolute path) over the `scripts` list (justfile:13) reports no SC2337 (C3, C14; today 8 findings: bin/4lm 268, 1718; install.sh 113, 316, 335, 386; uninstall.sh 117, 125); `shfmt -i 2 -ci -d` clean over the three files; bats green for tests/test_sc2337_c1_shape.bats, tests/test_c2_local_capture_split.bats, tests/c3_sc2337.bats, tests/test_shellcheck_sc2337_c14.bats, tests/test_brewfile_split.bats, and the C4–C13 protection tests plus tests/test_hf_is_cached.bats — hangs on nothing existing

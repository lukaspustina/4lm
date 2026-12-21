---
class: unverified-claim-treated-as-fact
repeat-of: none
---
# `pipx install --python X --force` does not move a venv to X

**What failed.** `install_omlx` reinstalled omlx with `pipx install --python "${PIPX_PYTHON}" --force <spec>` on the belief that `--python` picks the interpreter. pipx 1.19.2 ignores `--python` under `--force` and reuses the existing venv (`pipx/commands/install.py:724`), so a venv built on another Python stayed on it while every bats test asserted the call, not its effect. `pipx reinstall --python` is no repair either: it reinstalls the original spec and cannot move omlx to a new `OMLX_GIT_REF`.
**What worked.** Read the venv's Python from `<PIPX_LOCAL_VENVS>/omlx/lib/python<X.Y>` (`omlx_venv_python`, `install.sh`); when it matches `PIPX_PYTHON` or cannot be read, `pipx install --force <spec>` without `--python`; only when it differs, `pipx uninstall omlx` then `pipx install --python "${PIPX_PYTHON}" <spec>` without `--force` (`reinstall_omlx`).
**How to notice next time.** A `pipx install` line carrying both `--python` and `--force`; `install.sh:339` and `bin/4lm:946` (the `requirements.txt` packages) still do, out of this block's scope.
**Check to build.** A bats test in `tests/` that fails on any `pipx install` line in `install.sh` or `bin/4lm` holding both `--python` and `--force`; it needs `install.sh:339` and `bin/4lm:946` fixed or listed as known sites first.

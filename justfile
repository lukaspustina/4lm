# The verb contract of 4lm.
#
# Migrated from a Makefile on 2026-08-18. `help` is the only target dropped —
# `just --list` builds the listing from these comments.
#
# This repository needed the least adjusting of the six: its `check` was already
# the static, offline, refuting set. So `harness-verify` is that set under the name
# the ADLC reads, and `check` is an alias rather than something larger — there is
# nothing slower to separate out. `ci` stays a verb of its own and is reachable
# from neither: it runs `brew bundle`, which writes outside the repository, and
# the contract rules that out of a gate.

scripts := "bin/4lm bin/4lm-backend-start.sh bin/4lm-webui-start.sh install.sh uninstall.sh tests/lint-profiles.sh"
plists  := "launchd/com.4lm.backend.plist launchd/com.4lm.webui.plist"
shfmt_opts := "-i 2 -ci"
shellcheck_url := "https://github.com/koalaman/shellcheck/releases/download/v0.12.0/shellcheck-v0.12.0.darwin.aarch64.tar.xz"
helpers_python := env_var_or_default("HELPERS_PYTHON", env_var("HOME") + "/.4lm/venv/bin/python")
ci_venv := justfile_directory() / ".venv"

default: harness-verify

# --- the contract ------------------------------------------------------------

# What the ADLC gate runs: every static check plus the suite. No network, no
# brew, nothing that writes outside the repository.
harness-verify: lint syntax plist-lint yaml-lint test
    @for t in tests/*.bats; do echo "ADLC-RAN $t"; done

# Identical to harness-verify, and that is not an oversight: everything this
# repository can check without installing something is already in it. When a
# slower check appears, it goes here and the two part company.
check: harness-verify

# The bats suite, plus pytest when the helpers venv exists.
test:
    #!/usr/bin/env bash
    set -euo pipefail
    bats tests/
    if [ -x "{{helpers_python}}" ]; then
        "{{helpers_python}}" -m pytest tests/python/ -q
    else
        echo "skip: pytest — venv not installed (run just install)"
    fi

# The pinned ~/.local/bin/shellcheck + shfmt -d over every script.
lint: _require-shellcheck
    "$HOME/.local/bin/shellcheck" {{scripts}}
    shfmt {{shfmt_opts}} -d {{scripts}}

# --- the other static gates --------------------------------------------------

# bash -n on all scripts + py_compile on the helpers.
syntax:
    #!/usr/bin/env bash
    set -euo pipefail
    for f in {{scripts}}; do bash -n "$f" && echo "OK   $f"; done
    python3 -m py_compile bin/4lm_helpers.py && echo "OK   bin/4lm_helpers.py"

plist-lint:
    plutil -lint {{plists}}
    xmllint --noout {{plists}}

# Validate every profile YAML against the bin/4lm schema.
yaml-lint:
    tests/lint-profiles.sh

# shfmt -w, rewriting the scripts in place.
fmt:
    shfmt {{shfmt_opts}} -w {{scripts}}

# --- setup: these write outside the repository -------------------------------
#
# Unreachable from harness-verify and check, deliberately.

# Brewfile (+ Brewfile-tui unless backend_only) and pipx ensurepath.
bootstrap backend_only="":
    #!/usr/bin/env bash
    set -euo pipefail
    brew bundle --file=Brewfile
    [ -n "{{backend_only}}" ] || brew bundle --file=Brewfile-tui
    pipx ensurepath

# ./install.sh — pass any value for backend_only to forward --backend-only.
install backend_only="":
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "{{backend_only}}" ]; then ./install.sh --backend-only; else ./install.sh; fi

# DESTRUCTIVE — removes ~/.4lm and the chat history.
uninstall:
    ./uninstall.sh

# --- CI legs, run locally ----------------------------------------------------

# Both matrix legs, mirroring .github/workflows/ci.yml.
ci: ci-default ci-backend-only

ci-default: ci-venv
    brew bundle --file=Brewfile
    brew bundle --file=Brewfile-tui
    HELPERS_PYTHON={{ci_venv}}/bin/python just check

ci-backend-only: ci-venv
    brew bundle --file=Brewfile
    HELPERS_PYTHON={{ci_venv}}/bin/python just check

# Build the helpers venv at .venv, matching CI's cache key.
[private]
ci-venv:
    #!/usr/bin/env bash
    set -euo pipefail
    [ -x {{ci_venv}}/bin/python ] || python3.12 -m venv {{ci_venv}}
    {{ci_venv}}/bin/pip install --quiet -r requirements-helpers.txt

# --- models ------------------------------------------------------------------
#
# Network verbs. Never reachable from a gate.

# Download or update the models named in config/profiles/ (backend-aware);
# `just models <profile>` limits it to one profile.
models profile="":
    #!/usr/bin/env bash
    set -euo pipefail
    yamls=(config/profiles/*.yaml)
    if [ -n "{{profile}}" ]; then
      [[ "{{profile}}" =~ ^[a-zA-Z0-9_-]{1,64}$ ]] || { echo "invalid profile name: {{profile}}" >&2; exit 1; }
      [ -f "config/profiles/{{profile}}.yaml" ] || { echo "profile not found: {{profile}}" >&2; exit 1; }
      yamls=("config/profiles/{{profile}}.yaml")
    fi
    for yaml in "${yamls[@]}"; do
      backend=$(awk '/^backend:/{print $2}' "$yaml")
      backend=${backend:-mlx}
      while IFS= read -r model; do
        [ -z "$model" ] && continue
        if [ "$backend" = "ollama" ]; then
          echo "-> ollama pull $model"; ollama pull "$model"
        else
          echo "-> hf download $model"; hf download "$model"
        fi
      done < <(awk '/^[[:space:]]*-[[:space:]]*model_path:/{print $NF}' "$yaml")
    done

# List cached HuggingFace repos (size + revisions).
models-list: _require-hf
    hf cache ls

# Prune orphaned revisions from the HF cache.
models-clean: _require-hf
    hf cache prune

# Remove a cached model: just models-rm mlx-community/GLM-4.7-Flash-8bit
models-rm model: _require-hf
    hf cache rm "model/{{trim_start_match(model, "model/")}}"

[private]
_require-hf:
    @command -v hf >/dev/null || { echo "hf not found — run: just install" >&2; exit 1; }

# Install shellcheck 0.12.0 from the upstream release into ~/.local/bin, verified against a pinned
# sha256, and drop a uv-installed legacy shellcheck tool if one is present.
shellcheck-setup:
    #!/usr/bin/env bash
    set -euo pipefail
    target="$HOME/.local/bin/shellcheck"
    if [ -x "$target" ] && _sc_ver=$("$target" --version 2>/dev/null) && grep -Fxq 'version: 0.12.0' <<<"$_sc_ver"; then
        exit 0
    fi
    d=$(mktemp -d)
    trap 'rm -rf "$d"' EXIT
    /usr/bin/curl -fsSL -o "$d/shellcheck.tar.xz" "{{shellcheck_url}}"
    if ! echo "4ea9ce683eb2a3350fb87940161b0c2c15e5d98dff3f410860401c9c9664c11a  $d/shellcheck.tar.xz" | shasum -a 256 -c - >/dev/null; then
        echo "shellcheck-setup: sha256 mismatch for {{shellcheck_url}}" >&2
        exit 1
    fi
    tar -xJf "$d/shellcheck.tar.xz" -C "$d"
    if command -v uv >/dev/null 2>&1; then
        _legacy="shellcheck"
        _tools=$(uv tool list 2>/dev/null || true)
        if grep -Fq "${_legacy}-py" <<<"$_tools"; then
            uv tool uninstall "${_legacy}-py"
        fi
    fi
    mkdir -p "$HOME/.local/bin"
    tmp=$(mktemp "$HOME/.local/bin/.shellcheck.XXXXXX")
    cp "$d/shellcheck-v0.12.0/shellcheck" "$tmp"
    chmod 755 "$tmp"
    mv -f "$tmp" "$target"

[private]
_require-shellcheck:
    #!/usr/bin/env bash
    set -euo pipefail
    sc="$HOME/.local/bin/shellcheck"
    found=none
    if [ -x "$sc" ] && _sc_ver=$("$sc" --version 2>/dev/null); then
        if grep -Fxq 'version: 0.12.0' <<<"$_sc_ver"; then
            exit 0
        fi
        found=$(sed -n 's/^version: //p' <<<"$_sc_ver" | head -n 1)
        found=${found:-none}
    fi
    echo "shellcheck 0.12.0 required at ${sc} (found: ${found}): run just shellcheck-setup" >&2
    exit 1

# The tools the contract calls, pinned: shellcheck through shellcheck-setup (upstream release,
# sha256-verified), shfmt through go install, bats-core from its release tag into ~/.local. python3,
# plutil and xmllint come with macOS, which plist-lint needs anyway.

# Install the pinned shellcheck, shfmt and bats the contract needs.
harness-setup:
    #!/usr/bin/env bash
    set -euo pipefail
    "{{just_executable()}}" --justfile "{{justfile()}}" \
        shellcheck-setup
    go install mvdan.cc/sh/v3/cmd/shfmt@v3.14.1
    if [ "$(bats --version 2>/dev/null)" != "Bats 1.14.0" ]; then
        d=$(mktemp -d)
        git clone -q --depth 1 --branch v1.14.0 https://github.com/bats-core/bats-core "$d"
        "$d/install.sh" "$HOME/.local"
        rm -rf "$d"
    fi

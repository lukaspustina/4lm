# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.10.0] - 2026-12-21

### Changed
- omlx pinned to v0.8.7 (`70b48f6a`). Upstream since v0.7.0: idle models stay
  wired, so the first request after a long idle no longer wires the whole model
  back in at once; faster Qwen3.8-Flash-Next decode; Qwen3-Reranker scores no
  longer tie at 1.0; support for Qwen4, Hy4, Mistral 5 and oQh v2 checkpoints.
  Two API changes for clients: `reasoning_effort: "none"` and `"off"` now turn
  thinking off, and clients on other machines get HTTP 429 after 8 wrong API
  keys.
- `install.sh` compiles omlx's native Metal kernels when the Metal Toolchain is
  installed, rebuilds an omlx that lacks them, and warns when it cannot.
  Earlier installs always ran without these kernels.

### Fixed
- `4lm stop` returns only once launchd has dropped the backend job (at most
  60 s), so `4lm stop && 4lm start` no longer fails on a job still being
  removed. In daemon mode `start` died with "kickstart … failed"; in GUI mode
  the backend stayed unloaded.
- Reinstalling omlx keeps the pinned Python: pipx ignored `--python` together
  with `--force`. When the venv's Python matches, the reinstall keeps the venv,
  so a failed install leaves the working omlx in place.
- `docs/setup.md`: the daemon account needs outbound HTTPS to GitHub and PyPI
  for install and update, and pipx may keep its venvs under
  `~/Library/Application Support/pipx/venvs`.

## [0.9.0] - 2026-10-02

### Added
- `4lm key create|list|revoke <name>` manages omlx sub keys through the admin
  API on loopback. `create` prints only the new key (pipe it to `pbcopy`);
  `list` shows names, dates and key prefixes, never full keys. In daemon mode,
  `sudo 4lm key …` runs as the service account.
- `docs/setup.md` and `SECURITY.md` document a known limitation: with
  `mode: lan`, omlx's admin dashboard answers on the LAN and its login sends
  the main key in clear text; omlx has no TLS and cannot keep `/admin` on
  loopback. Open it only on the host or through an SSH tunnel.
- `docs/setup.md`: updating a daemon install from a release tag.

## [0.8.1] - 2026-10-02

### Fixed
- `4lm bench` measures the decode rate itself, from one streamed 256-token
  completion through `/v1` like any client. It used omlx's bench figure, which
  comes from a run where omlx reloads the model itself and does not report
  whether Lightning MTP was active: the same model read 71 and 120 tok/s in
  two consecutive runs.

## [0.8.0] - 2026-10-02

Profiles for one machine class each, an always-on API key, a system daemon
mode for headless hosts, and omlx 0.7.0. Three breaking changes; read
**Changed** before upgrading.

### Added
- **System daemon mode.** `sudo <checkout>/bin/4lm install --daemon <user>`
  installs the backend as a LaunchDaemon under an existing account
  (`/Library/LaunchDaemons/com.4lm.backend.plist`, `UserName <user>`): up at
  boot, no GUI login. Root gets a root-owned CLI at `/usr/local/bin/4lm`;
  `sudo 4lm start|stop|restart` drive the system job, every other command
  re-executes as the account, so root never touches the account's files.
  `sudo 4lm uninstall --daemon --confirm` removes the system pieces and keeps
  the account's home. See `docs/setup.md`, "Running as a system daemon".
- `4lm install [--backend-only]` runs `install.sh` from the checkout the CLI
  lives in.
- **The backend API key is always on.** The installer generates
  `~/.4lm/config/api-key` (0600, never rewritten); the backend wrapper passes
  it to omlx as `OMLX_API_KEY` and exits 78 without it. Open WebUI, the seeded
  opencode config, `4lm` probes and the helpers send it as a bearer token.
  `4lm doctor` checks the key file and `~/.omlx/settings.json` are 0600.
  Remote clients get their own omlx sub keys.
- Profile fields: `omlx.memory_guard_gb` (`--memory-guard-gb`),
  `omlx.paged_ssd_cache_max_size` (`--paged-ssd-cache-max-size`; omlx's `auto`
  takes half the free disk), and per model `max_context_window`, `mtp`
  (Lightning MTP), `reasoning_effort` (the chat template's default) and
  `top_k`, rendered into `~/.omlx/model_settings.json`.
- `4lm bench [model…] [--context] [--json]`: cold and warm TTFT, prefill and
  decode rate, peak memory and system memory pressure through omlx's admin
  benchmark API; `--context` finds the largest admissible prompt.
- `4lm model download --profile <name>` and `just models <profile>` fetch one
  profile's models.
- `docs/setup.md`: "Running a large model on a shared machine" (jetsam,
  budgets, local snapshots) and "Running as a system daemon".

### Changed
- **BREAKING — one profile per memory class.** The repo ships `default`
  (now for 256 GB: Qwen3.8-Flash-Next with MTP, guard 170 GiB, 262k context),
  `mid` (128 GB: the former `default`, with Qwen3.8-27B as chat model instead
  of `qwen3.6-35b` and without `qwen3-vl-8b`), `lean` (64 GB, unchanged
  models) and `ollama`. `max-100gb`, `mlx-coding` and `mlx-knowledge` are
  gone, and no profile serves `qwen3-vl-8b` any more (the chat models read
  images). **On a 128 GB machine the old `default` is now `mid`.** Every omlx
  profile pins all models, sets a memory guard and caps the context; the
  embedder and reranker keep their served names, so knowledge bases need no
  reindexing. **Existing installs keep their old profiles** — adopt a new
  one with the `cp` the installer prints, then `4lm profile set <name>`.
- **BREAKING — LAN needs the key.** `4lm expose lan` refuses without a key
  file or when the active backend is not omlx; the ollama and `mlx_lm`
  wrappers exit 78 on `mode: lan`. An existing
  `~/.config/opencode/opencode.jsonc` needs
  `"apiKey": "{file:~/.4lm/config/api-key}"` under `provider.4lm.options`;
  the installer warns when it is missing.
- **BREAKING — served names.** `qwen3-vl-8b` and `qwen3-next-80b` are gone,
  and `qwen3.6-35b` remains only in `lean`. Clients that call them must switch
  to `qwen3.8-flash-next` (`default`) or `qwen3.8-27b` (`mid`).
- omlx pinned to v0.7.0 (`4d4f5a28`). Measured on a 256 GB Apple Silicon machine against
  0.7.0rc1 with Qwen3.8-Flash-Next: 65k cold TTFT 39 → 20 s, prefill
  1.7k → 3.4k tok/s, MTP decode 104 → 124 tok/s short and 95 → 107 tok/s at
  65k. The installer enforces the pin by the installed commit
  (`direct_url.json`), not the version string, and reinstalls on mismatch.
- The installer activates the profile matching the machine's RAM on first
  install (≥ 250 GB `default`, ≥ 120 GB `mid`, else `lean`) and reports drift
  between a repo profile and its installed copy.
- `4lm start` stages a missing runtime dir for the active omlx profile, or
  refuses to start with a pointer to `4lm model download --profile <name>`,
  instead of letting the backend crash-loop with EX_CONFIG.
- `4lm logs` fails on an unreadable log instead of waiting silently.
- open-webui 0.11.4, huggingface_hub 2.0.0, pytest 9.1.1.

### Fixed
- The backend runs with `--no-hf-cache`: omlx otherwise served every model in
  the HuggingFace cache next to the profile's staged set.
- Open WebUI sign-up was never disabled (4lm set a variable Open WebUI does
  not read); it now sets `ENABLE_SIGNUP=False`, and web search uses the
  current `ENABLE_WEB_SEARCH` / `WEB_SEARCH_*` names. Both are first-boot
  defaults: an existing `webui.db` keeps its stored values — check
  **Admin → Settings → General → Enable New Sign Ups** by hand.

### Removed
- `omlx.max_process_memory` and `omlx.max_model_memory` (omlx has no such
  flags). Unknown `omlx:` keys now fail validation.
- The `iogpu.wired_limit_mb` mechanism and its sudoers rule. The hard-coded
  value lowered the GPU working set on machines above 128 GB. The installer
  and uninstaller remove a leftover `/etc/sudoers.d/4lm-stack`.

## [0.7.0] - 2026-05-17

### Added
- `LICENSE` (MIT), `CONTRIBUTING.md`, `SECURITY.md`, README Credits section
  — public OSS launch tidy.
- GitHub Pages landing site at <https://lukaspustina.github.io/4lm/> with
  hand-rolled hero layout and `prefers-color-scheme` dark mode.
- README badge row (CI, latest release, MIT, macOS · Apple Silicon).
- GitHub issue templates (bug report + feature request) and pull-request
  template derived from the `CONTRIBUTING.md` checklist.
- Social preview image at `assets/social-preview.png` for rich-link
  unfurls.

### Changed
- **BREAKING**: launchd labels generalized to `com.4lm.{backend,webui}`
  (earlier per-user-prefixed labels removed via git history rewrite).
  Plist files renamed accordingly. Upgrade path:
  `4lm autostart disable && 4lm stop && ./install.sh && 4lm start`
  (existing services bound to the old labels need to be bootout'd before
  the new ones take over).
- `omlx` git dependency pinned to commit `51907f08` (2026-05-14) in
  `install.sh` for reproducible installs; bump deliberately via the
  `OMLX_GIT_REF` constant.
- `config/opencode.example.jsonc` rewritten for the v0.6 default profile
  (omlx + full Qwen3 stack); removed stale `mlx-openai-server`,
  `Qwen3.6-27B`, and `exp-*` profile references.
- `bin/4lm_helpers.py` `__version__` bumped from `0.4.0` to `0.7.0` so
  `4lm_helpers.py --version` reflects the public release.

### Fixed
- `install.sh` post-install summary referenced the removed `4lm health`
  command; now shows `4lm doctor`.

## [0.6.0] - 2026-05-09

### Added
- OpenWebUI feature baseline in `bin/4lm-webui-start.sh`: DuckDuckGo web
  search, Pyodide code interpreter, personal memory, follow-up +
  autocomplete suggestions; `WEBUI_NAME=4lm` (ee76145)
- RAG embeddings via omlx: `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ`
  (served as `qwen3-embedding`) added to default and omlx-coding profiles;
  WebUI wired to `RAG_EMBEDDING_ENGINE=openai` against the local backend (ee76145)
- `4lm profile validate <name>` subcommand for standalone profile validation (dfc5946)
- `4lm status --json` flag for machine-readable status output (dfc5946)

### Changed
- omlx-coding profile: replaced gated `mlx-community/bge-m3` with
  `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ` (ee76145)
- SDD work archived: 4lm-rework, ollama-backend (a66ec82, 97e5dc0)

### Fixed
- `4lm profile set` same-name path now re-renders `model_settings.json`
  and re-stages model symlinks before kickstart, so YAML edits to the
  active profile propagate without a full stop/start (ee76145)
- `4lm status --json` no longer emits invalid literal when backend field
  is set (c00b0ac)
- ollama-backend status header (a66ec82)

## [0.5.0] - 2026-05-09

### Added
- `4lm autostart enable|disable|status` subcommand for opt-in login autostart
  via LaunchAgents symlinks; `KeepAlive`+`ThrottleInterval` in plists (cd82714)
- `backend: omlx` as primary MLX backend: paged KV cache, continuous batching,
  multi-model EnginePool, DFlash speculative decoding for Qwen models (f3ea0b4)
- `4lm model purge [--confirm]` removes all cached models (HF + ollama) (a575a7c)
- `4lm model prune` (renamed from `clean`): prune stale HF snapshot revisions (a575a7c)
- `4lm uninstall --purge [--confirm]`: wipes ~/.4lm/, ~/.omlx/, all model
  caches — nothing left (a575a7c, 2f9fb00)
- `4lm status` shows active backend type, autostart state per service, and
  loaded model IDs; checks WebUI HTTP alongside backend (a575a7c, aee8134)
- omlx-coding.yaml profile: Qwen3-Coder-Next + BGE-M3 on omlx (e38a874)

### Changed
- Default MLX profiles (default, mlx-coding, mlx-knowledge) migrated from
  mlx-openai-server to `backend: omlx` (9d6ca82)
- `4lm autostart` service token renamed from `omlx` to `backend` for
  consistency with other subcommands (83207cd)
- Help text: removed stale phase3-ready, 4lm health, and mlx-openai-server
  references; clarified model prune vs cleanup vs purge (6fbfd48, b55c639)

### Removed
- `mlx-openai-server` backend (`backend: mlx` value); omlx supersedes it
  across all MLX inference use cases (c78861d)

### Fixed
- `4lm profile set` now stages omlx model-dir when same profile re-selected
  and backend is not loaded (595b6b9)
- model_settings.json written in omlx dict format; --model-dir passed to
  omlx serve (85dd1fe)
- `hf_is_cached` uses model_path not served_model_name (34d8b69)
- omlx installed from GitHub (not PyPI) (4666ad0)
- `4lm autostart enable` removes symlink on bootstrap failure (4511486)
- `4lm uninstall --purge` requires explicit `--confirm` to execute (2f9fb00)

## [0.4.0] - 2026-05-08

### Added
- `4lm doctor` runs a smoke test (`POST /v1/chat/completions`) for every model
  in `/v1/models` when the backend is running; handles thinking models via
  `completion_tokens` fallback (dd0feaa)
- `4lm status` probes backend HTTP and reports OK/unreachable (dd0feaa)
- `4lm doctor` and `4lm diag` moved into the Service Control help group (dd0feaa)

### Changed
- `_doctor_check_models_cached` reports each model individually with `ok`/`warn`
  instead of a single aggregate warning (dd0feaa)

### Fixed
- Ollama model cache check grepped `served_model_name` against `ollama list`
  output (which uses `model_path` format), causing spurious "no models cached"
  warnings — now greps `model_path` (dd0feaa)

### Removed
- `4lm health` command — GPU check absorbed into `4lm doctor`, HTTP probe
  into `4lm status` (dd0feaa)

## [0.3.0] - 2026-05-08

### Added
- Destructive-op guards for `model rm`, `cleanup`, `expose`, and `uninstall` — require `--confirm` (ccd7832)
- Onboarding UX: URL hints after start, doctor model-cache check, health output as table (faa4b37)
- `4lm diag` shows live TCP clients and in-flight inference (eb068e6)
- `backend: mlx_lm` as third backend option (`python -m mlx_lm server`) (21c832b)
- `4lm profile show` subcommand (cbbb33f)
- `4lm model cleanup` removes cached models not referenced in any profile (4a52dd4)
- `4lm model recommend` using llmfit + localmaxxing benchmarks (e035065)
- Active profile models appended below top-N in recommend output (d1e2b4a)
- Ollama backend support: `4lm model download` and `4lm model list` dispatch per backend with dedup (6be2130)
- hf-transfer enabled for faster model downloads (78eaee3)

### Fixed
- Poll loop, profile validator, port guards, atomic profile-symlink writes (c69c539)
- Consistent `error:` prefix via `die()` for all user-visible errors (047b3d3)
- WebUI secret key persisted across restarts; registration disabled in all modes (271c2f8)
- Service error propagation, dead code removal, health HTTP probe (eec1d28)
- Ollama cache check; unified outdated output into one table (3cfaa44)
- Synchronous hf download; always verify downloads, never skip based on size (3b1ac4e)

### Changed
- `4lm models` renamed to `4lm model` for consistency with `4lm profile` (c368066)
- `4lm model recommend` moved from top-level to `model` subcommand (c368066)
- Python helpers venv with rich table output for model list and recommend (792abf3)
- Profile set consolidated; ollama set as default profile (b77edb7)
- CI hardened: pinned actions, timeouts, concurrency cancel, venv cache (d2bc0b2)

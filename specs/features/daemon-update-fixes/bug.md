# Bug: daemon-update-fixes

Written by `harness feature start --bug`. The first four sections are yours; diagnose fills the last four.

## Symptom

Three defects seen rolling out omlx 0.8.7 to a daemon-mode install (`sudo <checkout>/bin/4lm install --daemon <user>`):
1. `sudo 4lm stop && sudo 4lm start` fails with `error: kickstart system/com.4lm.backend failed`: stop runs `launchctl bootout` and returns while launchd still lists the job (a ~100 GiB omlx process takes seconds to exit); start sees `launchctl print` succeed, takes the kickstart branch and fails. The GUI-mode stop/start path is to be checked for the same race.
2. On reinstall `install_omlx` calls `pipx install --python <py> --force <spec>`; pipx prints "pipx ignores --python when you pass --force" and reuses the venv, so the pinned Python is not honoured.
3. `docs/setup.md` does not say that the daemon account needs outbound HTTPS to github.com, pypi.org and files.pythonhosted.org for install and update (an application firewall that prompts per user cannot prompt a hidden account; the install then times out after minutes in `git fetch`), nor that pipx venvs may live under `~/Library/Application Support/pipx/venvs`.

## Expected

1. `stop` returns only once the job is gone (bounded wait), or `start` handles a job that is being removed: `sudo 4lm stop && sudo 4lm start` exits 0 with the backend loaded; the same holds for the GUI path.
2. The omlx reinstall runs on the pinned Python without pipx's "ignores --python" warning, and a failed install leaves the working omlx in place (revision through grant daemon-update-fixes/grant-1), keeping the native-kernel build env (`OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1`) and the bats coverage in `tests/test_install_idempotent.bats`.
3. `docs/setup.md`, daemon prerequisites, names the three hosts and the alternative pipx venv location, in generic wording (public repo: no host names, account names or personal setup).

## Reproduction

1. On a daemon install with a large model loaded: `sudo 4lm stop && sudo 4lm start`.
2. With omlx installed at a commit other than `OMLX_GIT_REF`: `sudo <checkout>/bin/4lm install --daemon <user>`; watch the pipx output.
3. Read `docs/setup.md`, "Running as a system daemon", Prerequisites.

## Environment

macOS on Apple Silicon, daemon-mode install (system-domain LaunchDaemon with `UserName`), omlx 0.8.7 pin, pipx 1.19.2, an application firewall prompting per user.

## Loop

Run from the repository root; stubs for `launchctl` (a booted-out job stays listed for three more `print` calls and cannot be kickstarted meanwhile, as launchd does while a large process exits), `id`, `sudo`, `pipx` (refuses an install over an existing venv without `--force`, as pipx does; its omlx venv is built with `VENV_PY`, visible as `lib/python<VENV_PY>`, `pyvenv.cfg` and `bin/python --version`), `python3.12` and `xcrun`. Check 2 runs install.sh once on a venv built with the pinned Python (3.12) and once on another one (3.11). One check per defect, exit 1 when any fails.

```sh
bash <<'LOOP'
set -uo pipefail
R="$PWD" T="$(mktemp -d)" S="$T/stubs" fail=0
mkdir -p "$S" "$T/home/.4lm/launchd" "$T/home/.4lm/config/profiles" "$T/home/.4lm/logs"
export HOME="$T/home" LAUNCHCTL_STATE="$T/lc" LAUNCHCTL_LOG="$T/lc.log" SUDO_LOG="$T/sudo.log"
cp config/network.example.yaml "$HOME/.4lm/config/network.yaml"
sed "s|__HOME__|$HOME|g" launchd/com.4lm.backend.plist >"$HOME/.4lm/launchd/com.4lm.backend.plist"
# launchctl: a booted-out job stays listed for 3 more prints, and cannot be
# kickstarted meanwhile -- as launchd does while a large process exits.
cat >"$S/launchctl" <<'SH'
#!/usr/bin/env bash
echo "$*" >>"$LAUNCHCTL_LOG"; st="$(cat "$LAUNCHCTL_STATE" 2>/dev/null || echo gone)"
case "$1" in
  print) case "$st" in loaded) echo "state = running" ;; [1-9]) echo $((st - 1)) >"$LAUNCHCTL_STATE"; [ "$st" -gt 1 ] || echo gone >"$LAUNCHCTL_STATE"; echo "state = exiting" ;; *) exit 113 ;; esac ;;
  bootout) [ "$st" = loaded ] && echo 3 >"$LAUNCHCTL_STATE" ;;
  bootstrap) [ "$st" = gone ] || exit 5; echo loaded >"$LAUNCHCTL_STATE" ;;
  kickstart) [ "$st" = loaded ] || { echo "Could not find service" >&2; exit 113; } ;;
esac
SH
printf '#!/usr/bin/env bash\ncase "$*" in -u) echo "${STUB_UID:-$(/usr/bin/id -u)}";; -un) echo "${STUB_USER:-$(/usr/bin/id -un)}";; *) exec /usr/bin/id "$@";; esac\n' >"$S/id"
printf '#!/usr/bin/env bash\necho "$*" >>"$SUDO_LOG"\n' >"$S/sudo"
chmod +x "$S"/*
export PATH="$S:$R/tests/helpers:$PATH"
# 1a. daemon mode: sudo 4lm stop && sudo 4lm start
export FOURLM_DAEMON_PLIST="$T/daemon.plist"
cp "$HOME/.4lm/launchd/com.4lm.backend.plist" "$FOURLM_DAEMON_PLIST"
plutil -insert UserName -string _svc4lm "$FOURLM_DAEMON_PLIST"
echo loaded >"$LAUNCHCTL_STATE"
if out="$(STUB_UID=0 STUB_USER=root bin/4lm stop 2>&1 && STUB_UID=0 STUB_USER=root bin/4lm start 2>&1)"; then
  echo "PASS 1a daemon stop+start"; else echo "FAIL 1a daemon stop+start: $(tail -1 <<<"$out")"; fail=1; fi
# 1b. GUI mode: 4lm stop backend && 4lm start backend
export FOURLM_DAEMON_PLIST="$T/none.plist"
echo loaded >"$LAUNCHCTL_STATE"
STUB_UID= STUB_USER= bin/4lm stop backend >/dev/null 2>&1; STUB_UID= STUB_USER= bin/4lm start backend >"$T/gui.out" 2>&1
if [ "$(cat "$LAUNCHCTL_STATE")" = loaded ]; then echo "PASS 1b GUI stop+start"; else
  echo "FAIL 1b GUI stop+start: job not loaded afterwards: $(grep -m1 kickstart "$T/gui.out")"; fail=1; fi
# 2. install.sh reinstalling omlx found at another commit, once on a venv
#    built with the pinned Python (3.12) and once on another one (3.11)
cat >"$S/pipx" <<'SH'
#!/usr/bin/env bash
v="$PIPX_VENVS/omlx"
case "$1" in
  list) [ -e "$PIPX_LOG.gone" ] || echo "omlx 0.8.7" ;;
  environment) d="$v/lib/python$VENV_PY/site-packages/omlx-0.8.7.dist-info"; mkdir -p "$d" "$v/bin"
    echo '{"url": "https://github.com/jundot/omlx.git", "vcs_info": {"vcs": "git", "commit_id": "0123456789abcdef0123456789abcdef01234567"}}' >"$d/direct_url.json"
    printf 'home = /usr/bin\nversion = %s.8\nversion_info = %s.8\n' "$VENV_PY" "$VENV_PY" >"$v/pyvenv.cfg"
    printf '#!/bin/sh\necho "Python %s.8"\n' "$VENV_PY" >"$v/bin/python"; chmod +x "$v/bin/python"; echo "$PIPX_VENVS" ;;
  uninstall) [[ "$2" != omlx ]] || { echo "$*" >>"$PIPX_LOG"; : >"$PIPX_LOG.gone"; } ;;
  install | reinstall) [[ "$*" == *omlx* ]] || exit 0; echo "$*" >>"$PIPX_LOG"
    # pipx refuses to install over an existing venv without --force
    [[ "$*" == *--force* || -e "$PIPX_LOG.gone" ]] || { echo "'omlx' already seems to be installed" >&2; exit 1; } ;;
esac
SH
cat >"$S/python3.12" <<'SH'
#!/usr/bin/env bash
case "$1" in
  --version) echo "Python 3.12.8" ;;
  -c) echo "3.12" ;;
  -m) mkdir -p "$3/bin"; printf '#!/bin/sh\n' >"$3/bin/pip"; chmod +x "$3/bin/pip" ;;
esac
SH
printf '#!/usr/bin/env bash\nexit 1\n' >"$S/xcrun"
chmod +x "$S"/*
ref="$(grep -E '^readonly OMLX_GIT_REF=' install.sh | cut -d'"' -f2)"
for VENV_PY in 3.12 3.11; do
  export VENV_PY PIPX_VENVS="$T/venvs-$VENV_PY" PIPX_LOG="$T/pipx-$VENV_PY.log"; : >"$PIPX_LOG"
  STUB_UID= STUB_USER= ./install.sh >"$T/install.out" 2>&1 || { echo "FAIL 2 ($VENV_PY venv) install.sh exited non-zero: $(tail -1 "$T/install.out")"; fail=1; continue; }
  calls="$(paste -sd';' "$PIPX_LOG")"
  if grep -- '--force' "$PIPX_LOG" | grep -q -- '--python'; then
    echo "FAIL 2 ($VENV_PY venv) omlx reinstall passes --python with --force: $calls"; fail=1
  elif [ "$VENV_PY" = 3.12 ] && ! [[ "$calls" =~ ^install\ --force\ [^\;]*omlx\.git@$ref$ ]]; then
    echo "FAIL 2 (3.12 venv) want one pipx install --force on the existing venv, got: $calls"; fail=1
  elif [ "$VENV_PY" = 3.11 ] && ! [[ "$calls" =~ ^uninstall\ omlx\;install\ --python\ [^\;]*omlx\.git@$ref$ ]]; then
    echo "FAIL 2 (3.11 venv) want pipx uninstall omlx, then install --python, got: $calls"; fail=1
  else echo "PASS 2 ($VENV_PY venv) $calls"; fi
done
# 3. docs/setup.md names the outbound hosts and the pipx venv location
d3=0
for h in github.com pypi.org files.pythonhosted.org "Library/Application Support/pipx/venvs"; do
  grep -qF "$h" docs/setup.md || { echo "FAIL 3 docs/setup.md lacks: $h"; d3=1 fail=1; }
done
[ "$d3" -eq 1 ] || echo "PASS 3 docs/setup.md"
rm -rf "$T"; exit "$fail"
LOOP
```

Run 1 and run 2 (identical):

```
FAIL 1a daemon stop+start: error: kickstart system/com.4lm.backend failed
FAIL 1b GUI stop+start: job not loaded afterwards: → com.4lm.backend already loaded, kickstarting…
FAIL 2 (3.12 venv) omlx reinstall passes --python with --force: install --python python3.12 --force git+https://github.com/jundot/omlx.git@70b48f6a02321430db2276d0fd7d0454724db2a0
FAIL 2 (3.11 venv) omlx reinstall passes --python with --force: install --python python3.12 --force git+https://github.com/jundot/omlx.git@70b48f6a02321430db2276d0fd7d0454724db2a0
FAIL 3 docs/setup.md lacks: pypi.org
FAIL 3 docs/setup.md lacks: files.pythonhosted.org
FAIL 3 docs/setup.md lacks: Library/Application Support/pipx/venvs
exit 1
```

```
FAIL 1a daemon stop+start: error: kickstart system/com.4lm.backend failed
FAIL 1b GUI stop+start: job not loaded afterwards: → com.4lm.backend already loaded, kickstarting…
FAIL 2 (3.12 venv) omlx reinstall passes --python with --force: install --python python3.12 --force git+https://github.com/jundot/omlx.git@70b48f6a02321430db2276d0fd7d0454724db2a0
FAIL 2 (3.11 venv) omlx reinstall passes --python with --force: install --python python3.12 --force git+https://github.com/jundot/omlx.git@70b48f6a02321430db2276d0fd7d0454724db2a0
FAIL 3 docs/setup.md lacks: pypi.org
FAIL 3 docs/setup.md lacks: files.pythonhosted.org
FAIL 3 docs/setup.md lacks: Library/Application Support/pipx/venvs
exit 1
```

## Hypotheses

1. H1 — `daemon_dispatch stop` (`bin/4lm:2586`) returns right after `launchctl bootout` without waiting for launchd to drop the job, so `start`'s `launchctl print` (`bin/4lm:2577`) still succeeds and it kickstarts a job being removed. Refuted if a wait until `launchctl print` fails, added after the bootout, leaves check 1a red.
   **held** — probe: a 10-try `launchctl print` wait after `bin/4lm:2586`; loop check 1a turned `PASS 1a daemon stop+start` (probe removed).
2. H2 — the kickstart fails for a reason unrelated to stop (e.g. `kickstart -k` on the system domain fails even for a loaded job). Refuted if `start` on a plainly loaded job succeeds in the loop.
   **refuted** — loop with the `stop` call removed (job `loaded`): `PASS 1a daemon stop+start`.
3. H3 — `start`'s `_prepare` re-exec as the account (`bin/4lm:2571`) fails and the kickstart error is a follow-on. Refuted if `start` reaches the kickstart branch with `_prepare` succeeding.
   **refuted** — same run as H2: `_prepare` via the `sudo` stub succeeded and the kickstart ran; the error text is the kickstart's, not `not started`.
4. H4 — the GUI path has the same race: `service_stop` (`bin/4lm:417`) returns right after the bootout, `service_start`'s `is_loaded` (`bin/4lm:383`) sees the exiting job, `service_kick` fails, which only warns, and the backend ends up not loaded while start reports `started`. Refuted if a wait in `service_stop` leaves check 1b red.
   **held** — probe: a 10-try `is_loaded` wait after `bin/4lm:417`; check 1b turned `PASS 1b GUI stop+start` (probe removed).
5. H5 — `install_omlx --force` (`install.sh:397`, `install.sh:400`) passes `--python` together with `--force`, which pipx 1.19.2 ignores and reuses the venv. Refuted if pipx's install code honours `--python` under `--force`, or if replacing the force-install by uninstall plus install leaves check 2 red.
   **held** — read: pipx 1.19.2 `pipx/commands/install.py:724` appends "pipx ignores --python when you pass --force." and `:658` keeps the recorded interpreter; probe: at `install.sh:397`, `pipx install --force <spec>` without `--python` when the venv's `lib/python<X.Y>` matches `"${PIPX_PYTHON}"`'s version, otherwise `pipx uninstall omlx` then `install_omlx`, turned both check 2 cases `PASS` (probe removed).
6. H6 — `docs/setup.md` "Running as a system daemon" (`docs/setup.md:302`) lists no network prerequisite and names the pipx venvs only as `~/`-relative. Refuted if check 3 finds the hosts and the path.
   **held** — check 3 of the loop: `pypi.org`, `files.pythonhosted.org` and `Library/Application Support/pipx/venvs` absent (`github.com` appears only in the clone URL and troubleshooting links).

`pipx reinstall --python` was read and rejected as fix direction: it reinstalls "with the same options used in the original install" (`pipx reinstall --help`, 1.19.2), i.e. the old git spec, so it would not move omlx to the new `OMLX_GIT_REF`.

## Root cause

Defect 1: both stop paths return as soon as `launchctl bootout` returns, while launchd keeps listing the job until its process has exited. Daemon mode:

```quote bin/4lm:2585
      if launchctl print "${job}" >/dev/null 2>&1; then
        launchctl bootout "${job}" || warn "${BACKEND_LABEL}: bootout returned non-zero"
        ok "${BACKEND_LABEL} stopped"
```

so the following `start` takes the kickstart branch on a job being removed and dies:

```quote bin/4lm:2577
      if launchctl print "${job}" >/dev/null 2>&1; then
        launchctl kickstart -k "${job}" || die "kickstart ${job} failed"
```

GUI mode has the same race, silently: `service_stop` returns right after the bootout,

```quote bin/4lm:417
  launchctl bootout "${LAUNCHD_DOMAIN}/${label}" >/dev/null 2>&1 ||
    warn "${label}: bootout returned non-zero — service may still be running"
  ok "${label} stopped"
```

and `service_start` kicks instead of bootstrapping, the failure being a warning only:

```quote bin/4lm:383
  if is_loaded "${label}"; then
    info "${label} already loaded, kickstarting…"
    service_kick "${label}" >/dev/null 2>&1 ||
      warn "${label}: kickstart returned non-zero — check: 4lm logs $(basename "${label##*.}")"
```

Defect 2: the omlx reinstall passes `--force` into a `pipx install --python` call; pipx 1.19.2 ignores `--python` under `--force` and reuses the existing venv's interpreter (`pipx/commands/install.py:724`).

```quote install.sh:381
    OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1 pipx install --python "${PIPX_PYTHON}" "$@" "${spec}"
```

```quote install.sh:397
    install_omlx --force
```

Defect 3: the daemon prerequisites name no network access and only a `~`-relative venv location:

```quote docs/setup.md:304
- An account for the daemon, typically hidden and without a login shell, with
  an existing home directory it owns. 4lm installs everything there: `~/.4lm`,
  `~/.omlx`, the HF cache, the pipx venvs.
```

## Diagnosis

Root cause: `daemon_dispatch stop` (bin/4lm:2586) and `service_stop` (bin/4lm:417) return when `launchctl bootout` returns, before launchd drops the job, so the next start kickstarts a job being removed (daemon: dies, bin/4lm:2578; GUI: warns and leaves the backend unloaded, bin/4lm:385); the omlx reinstall passes `--force` to `pipx install --python` (install.sh:381, install.sh:397), which pipx 1.19.2 ignores; docs/setup.md:304 lacks the network prerequisite and the alternative pipx venv location.
Red command: the `bash <<'LOOP' … LOOP` command under `## Loop`, run from the repository root (exit 1, six FAIL lines today).
Fix direction: both stop paths wait, bounded, until `launchctl print` no longer lists the job before reporting stopped, and fail with a message when the bound is hit;
  the omlx reinstall keeps the existing venv: `pipx install --force <spec>` without `--python` when the venv's Python (its `lib/python<X.Y>` directory) matches the pinned `PIPX_PYTHON`'s major.minor, and only when it differs `pipx uninstall omlx` then `pipx install --python "${PIPX_PYTHON}" <spec>` (a failed install in the normal case leaves the working omlx in place); the native-kernel env stays on both paths and the bats tests in tests/test_install_idempotent.bats follow the new calls (revision through grant daemon-update-fixes/grant-1);
  docs/setup.md daemon prerequisites gain outbound HTTPS to github.com, pypi.org and files.pythonhosted.org (why a hidden account cannot answer a per-user firewall prompt) and the `~/Library/Application Support/pipx/venvs` location.

## Task

Three defects found while rolling out omlx 0.8.7 to a daemon-mode install (sudo <checkout>/bin/4lm install --daemon <user>):
1. `sudo 4lm stop && sudo 4lm start` fails with "error: kickstart system/com.4lm.backend failed". daemon_dispatch stop runs `launchctl bootout` and returns while launchd still lists the job (a ~100 GiB omlx process takes seconds to exit); start then sees `launchctl print` succeed, takes the kickstart branch and fails. stop must return only once the job is gone (bounded wait), or start must handle a job that is being removed. Check the GUI-mode stop/start path for the same race.
2. install.sh install_omlx calls `pipx install --python <py> --force <spec>` on reinstall; pipx prints "pipx ignores --python when you pass --force" and reuses the venv. Make the reinstall honour the pinned Python (e.g. `pipx reinstall --python` or uninstall plus install), keeping the native-kernel build env (OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1) and the existing bats coverage in tests/test_install_idempotent.bats.
3. docs/setup.md, daemon mode prerequisites: state that the daemon account needs outbound HTTPS to github.com, pypi.org and files.pythonhosted.org for install and update (an application firewall that prompts per user cannot prompt a hidden account; the install then times out after minutes in git fetch). Also note that pipx venvs may live under ~/Library/Application Support/pipx/venvs. Generic wording only: 4lm is a public repo, no host names, account names or personal setup.

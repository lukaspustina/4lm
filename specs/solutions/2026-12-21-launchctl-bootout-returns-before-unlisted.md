---
class: environment-decides-the-outcome
repeat-of: specs/solutions/2026-12-11-path-shadowed-lint-pin.md
---
# `launchctl bootout` returning does not mean the job is gone

**What failed.** `sudo 4lm stop && sudo 4lm start` (and `4lm stop backend && 4lm start backend`) left the backend unloaded: `bootout` returned while launchd still listed the job, so `start` saw it loaded and its `kickstart` failed instead of a `bootstrap`. Whether it failed depended on how long launchd took to tear the job down, up to about 20 s for a ~100 GiB omlx job on a real host, never in the stateless `launchctl` test stub.
**What worked.** Both stop paths poll until the job is unlisted (`wait_unlisted`, `bin/4lm`: `launchctl print` every 0.5 s, bound `STOP_WAIT_SECS` default 60) and fail with a retry hint past the bound; `tests/helpers/launchctl` became stateful (a booted-out job stays listed for a few `print` calls) so the race is reproducible in bats.
**How to notice next time.** A stop followed at once by a start reports a failed `kickstart`, or the job is missing after a restart that worked on a small model.
**Check to build.** A bats test that fails when a `launchctl bootout` in `bin/4lm` is not followed by `wait_unlisted` in the same function, `_autostart_disable` and `daemon_uninstall` listed as known exceptions.

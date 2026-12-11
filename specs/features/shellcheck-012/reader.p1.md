### Reader

COUNTS blockers=0 majors=0 minors=0
LENSES Engineering, Testing

BLOCKER=0 AMENDMENT=0 DEFERRED=0 NIT=0

I traced all nine rewritten SC2337 sites and found that each one keeps today's pipefail result. The sites are `bin/4lm:150` is_running, `:268` hf_is_cached and `:1718` doctor ollama match, `install.sh:113/316/335/386` and `uninstall.sh:117/125`. For each site:
- A failing upstream capture (`launchctl`, `find`, `pipx list`) makes the condition false.
- A succeeding capture gives the same grep result as before.
- The race where `grep -q` exits early and SIGPIPE hits the producer is gone.

Other checks:
- Function captures use `local` on a separate line (Req 2).
- Captures assigned inside `&&`/`if` lists do not trigger errexit.
- Stdin inheritance inside the `while read` loops is unchanged.
- shellcheck 0.12.0 (`/opt/homebrew/bin/shellcheck`) reports 0 SC2337 findings, and `shfmt -i 2 -ci -d` is clean.

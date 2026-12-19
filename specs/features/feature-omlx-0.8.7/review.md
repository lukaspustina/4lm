## main..087cba5e0b7950a64ce6e3b26b7b65b4a82d8588

### Reader

COUNTS blockers=0 majors=0 minors=0
LENSES Engineering, Security, Testing

No input was found that makes this change produce a wrong result; the install, rebuild and warning branches of `install.sh` §9b, the pin, the four new tests and 4lm's use of the omlx v0.8.7 interface were traced and found sound.

#### What was run

- The 101 bats tests in the files that mention both `install.sh` and `pipx` pass, once with the host's working Metal Toolchain and once with an `xcrun` that always fails. The test result does not depend on the host toolchain.
- The same-commit rebuild was driven through the real pipx 1.19.2 with its uv backend, on a small fixture package that records the build environment. A plain install recorded kernel `0`; the `--force` install with the variables `install.sh` sets recorded `1` at the same commit. Without `UV_NO_CACHE`, uv did reuse the old wheel, so that variable is needed.
- pip does cache a wheel per commit and ignores `UV_NO_CACHE`, but did not reuse it for an unnamed `git+` URL, the form `install.sh` passes. Reuse happened only for the `name @ url` form. This was tested with pip directly, not through pipx's pip backend.
- The kernel glob matches under a path with a space (the macOS pipx default), and `"$@"` with no arguments is safe under `set -u`, both on bash 3.2.

#### What was read

- The pin is the commit of the upstream tag `v0.8.7`.
- Upstream `setup.py` reads `OMLX_WITH_CUSTOM_KERNEL` and names its extensions `omlx.custom_kernels.<name>._ext`, which the glob in `omlx_has_kernels` is written for.
- omlx v0.8.7 still has the `--no-hf-cache` option, the `model_settings.json` keys and the admin endpoints 4lm uses. It loads the `version: 1` file 4lm renders, with a log warning.
- The two API changes named in `CHANGELOG.md` (`reasoning_effort` `none`/`off`, HTTP 429 after 8 wrong keys from other machines) match the upstream source.

#### Not verified

- A real omlx build with native kernels: the command was denied by the permission check and was not retried. That the build succeeds on this host, and that the built `_ext*.so` files land where the glob looks, rests on reading `setup.py`.
- Runtime behaviour of v0.8.7 with the shipped profiles. `CHANGELOG.md` says it is not yet measured, and `CLAUDE.md` asks for one timed prompt after an omlx bump before relying on `chat_template_kwargs`.

#### Anchors

```quote install.sh:350
readonly OMLX_GIT_REF="70b48f6a02321430db2276d0fd7d0454724db2a0" # v0.8.7, 2026-12-18
```

```quote install.sh:368
  compgen -G "${venvs}/omlx/lib/python*/site-packages/omlx/custom_kernels/*/_ext*.so" >/dev/null
```

```quote install.sh:381
    OMLX_WITH_CUSTOM_KERNEL=1 UV_NO_CACHE=1 pipx install --python "${PIPX_PYTHON}" "$@" "${spec}"
```

```quote install.sh:398
  elif metal_works && ! omlx_has_kernels; then
```

```quote install.sh:405
if ! metal_works && ! omlx_has_kernels; then
```
### Spec reader

skipped: no spec at specs/features/feature-omlx-0.8.7/spec.md

### Findings

### Summary

Reader: 0/0/0 before and after refutation; verified 0, held 0. Spec reader: skipped: no spec at specs/features/feature-omlx-0.8.7/spec.md. No refuter run: no BLOCKER or MAJOR. Roll call: no principles declared.

The reader could not run a real kernel build. The orchestrating session had run one before the review, at the pinned commit with the same two variables: all five kernels loaded and the `omlx_has_kernels` glob matched 5 files.

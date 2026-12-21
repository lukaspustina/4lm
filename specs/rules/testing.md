# Testing rules

Governs the bats suite under `tests/` and the code it exercises.

- `tests/helpers/setup.bash` puts stubs (`curl`, `launchctl`, `pipx`, …) first on PATH: code that must reach the real tool under test calls it by absolute path (`/usr/bin/curl`). unenforced — no check: which calls must bypass a stub depends on what the test observes.
- A test that bans a literal from every tracked file builds its needle from pieces, and code that must still name the banned thing does too, or the ban matches itself. unenforced — no check: the ban's own test is the check, and it fails loudly when this rule is broken.
- A test that asserts a literal in production source greps only the function or line range the criterion names; a whole-file grep passes on any other site holding the literal (`tests/test_daemon_update_fixes_c4.bats` and `sleep 0.5`). unenforced — no check: which scope proves the criterion differs per test.

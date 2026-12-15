Tasks done: T003
Tasks not done:
- T004 — its test fails
Checks:
- bash tests/a.sh → fail (known red on @BASE@: tests/a.sh)
- bash tests/b.sh → fail (expected ok, got 1)
- shellcheck src/a.sh → pass
Not verified: none
Design problems: none
Files changed: 1
Skipped hooks: none
Wrote:
- @REPORT@

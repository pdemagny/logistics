Tasks done: T003, T004
Tasks not done: none
Checks:
- bash tests/a.sh → fail (known red on @BASE@: tests/a.sh)
- shellcheck src/a.sh → pass
Known red:
- tests/a.sh — bash tests/a.sh — expected 2, got 3
Not verified: none
Design problems: none
Files changed: 1
Skipped hooks: none
Wrote:
- @REPORT@

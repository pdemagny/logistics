Tasks done: T003
Tasks not done:
- T004 — its test fails
Checks:
- bash tests/a.sh → fail (expected 2, got 3)
- bash tests/b.sh → fail (expected ok, got 1)
- shellcheck src/a.sh → pass
Check errors:
- check: bash tests/a.sh
- ended: yes
- run test: tests/a.sh
Not verified: none
Design problems: none
Files changed: 1
Skipped hooks: none
Wrote:
- @REPORT@

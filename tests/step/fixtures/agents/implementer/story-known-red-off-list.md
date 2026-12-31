Tasks done: T003, T004
Tasks not done: none
Checks:
- bash tests/a.sh → fail (expected 2, got 3)
- shellcheck src/a.sh → pass
Check errors:
- check: bash tests/a.sh
- ended: yes
- run test: tests/a.sh
- run test: tests/b.sh
Not verified: none
Design problems: none
Files changed: 1
Skipped hooks: none
Wrote:
- @REPORT@

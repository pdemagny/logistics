Tasks done: T003
Tasks not done:
- T004 — its guard does not hold
Checks:
- bash tests/a.sh → pass
Not verified: none
Design problems:
- blocks: guard failed: tests/a_test.sh::a removed item is never billed — removed items are still billed
Files changed: 2
- src/a.sh — the step
Red runs (tdd):
- tests/a_test.sh::a removed item is never billed → red: expected 20, got 30
Skipped hooks: none
Wrote:
- @TOP@/src/new.sh
- @REPORT@

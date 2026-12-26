Tasks done: T003, T004
Tasks not done: none
Checks:
- bash tests/a.sh → pass
Not verified: none
Design problems: none
Files changed: 2
- src/a.sh — the step
Red runs (tdd):
- tests/a_test.sh::total skips removed items → red: expected 20, got 30
- tests/a_test.sh::an empty cart totals zero → guard (an empty cart already totals zero)
- tests/a_test.sh::a removed item is never billed → guard (removed items are already left out of the bill)
- tests/a_test.sh::full cart → red: passed first (the assertion is weak)
Skipped hooks: none
Wrote:
- @TOP@/src/new.sh
- @REPORT@

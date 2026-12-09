Tasks done: T005
Tasks not done: none
Checks:
- bash tests/a.sh → pass
Not verified: none
Design problems: none
Files changed: 1
- src/a.sh — the step
Red runs (tdd):
- tests/a_test.sh::total skips removed items → red: expected 20, got 30
- tests/b_test.sh → red: not run (the service is not up)
Skipped hooks: none
Wrote:
- @REPORT@

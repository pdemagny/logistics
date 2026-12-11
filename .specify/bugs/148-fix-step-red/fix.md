# Bug Fix: red-run results fill the PR's Not verified list

- **Slug**: 148-fix-step-red
- **Fixed**: 2026-12-11
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

`not_verified_lists` in step.sh now leaves the implementers' red-run items (`n/a → red run of … → not run (…)` and the counted `n/a → red runs → <n> … passed first (…)`) out of the shipper's `not verified items`, counts them, and gives the shipper one `test-first: <n> red run(s) not run, <m> test(s) passed first` key (none when both counts are 0), which the shipper writes as one `Test first:` line in the PR summary. `latest_who` (the /fix phase 3 tester's list) now drops the `not run` items too. The who-lines and the phase 6/7 gates are unchanged.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `not_verified_lists` filters and counts red-run items (`TF_NR`, `TF_PF`); new `test_first_key`, called by `enter_ship`; `latest_who` drops `not run` items; comments updated |
| `tests/step/run.sh` | modified | feat 7 and fix 5 ship cases assert the key and no red-run item; fix 4 asserts the tester's list has none; three new /feat 8 cases (summed counts with other items kept, red runs only, no red runs) |
| `tests/step/expected/tdd-feat7-fixes-redruns.out` | modified | `test-first:` key, no inputs file |
| `tests/step/expected/tdd-feat7-fixes-redruns.in` | removed | the ship spawn has no list left |
| `tests/step/expected/tdd-fix4-redruns.out` | modified | the re-test spawn has no inputs file |
| `tests/step/expected/tdd-fix4-redruns.in` | removed | the tester's list was only the red run |
| `tests/step/expected/tdd-feat8-redruns.{out,log,in}` | added | goldens of the new summed case |
| `.apm/agents/feat-shipper.agent.md` | modified | writes the `test-first:` key as one `Test first:` Summary line; humanize leaves that line alone |
| `specs/028-tdd-opt-in/spec.md` | modified | FR-012, FR-017, SC-004 amended |
| `specs/028-tdd-opt-in/contracts/spawns-and-reports.md` | modified | `log_who` reflects #146; new `not_verified_lists and latest_who` section |
| `docs/use/configure/write-tests-first.md` | modified | red runs stay at the gates; one `Test first:` PR line |
| `docs/develop/workflow/feat-phases.md` | modified | same, phase 6 and phase 8 |
| `docs/develop/workflow/fix.md` | modified | the tester never gets red runs; the shipper gets counts |

## Tests Added or Updated

- `tests/step/run.sh` "tdd: feat 8, red runs leave the shipper's list for one test-first key" — two stories and review fixes with not run and passed first items: the key sums them (`2 red runs not run, 4 tests passed first`), the task item stays, no red-run item in the inputs file, the who-lines keep theirs.
- "tdd: feat 8, only red runs, the key alone" — no inputs file, key `1 red run not run, 0 tests passed first`.
- "tdd: feat 8, no red runs, no test-first key".
- "tdd: feat 7 review fixes, red runs" and "tdd: fix 5, the shipper gets the passed first count as a key" — updated from asserting the count line in the ship list to asserting the key.
- "tdd: fix 4 review fixes, red runs" — the phase 3 tester's list holds no red run.

## Local Verification

- Commands run: `mise run test:step` → all cases pass; `mise run lint` → pass (after quoting one assignment for shellcheck SC2209).
- Manual checks: reviewed the golden diffs (`git diff tests/step/expected`).

## Deviations from Assessment

- The shipper writes the aggregate as a `Summary:` line; ship.sh and tests/ship are unchanged.

## Follow-ups

- none

# Bug Verification: red-run results fill the PR's Not verified list

- **Slug**: 148-fix-step-red
- **Tested**: 2026-12-11
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The symptom no longer reproduces: `not_verified_lists` leaves the `n/a → red run…` items out of the shipper's `not verified items` and passes one `test-first:` count key (omitted when both counts are 0), and `latest_who` drops the `not run` red-run items from the /fix tester's list. The who-lines and the phase 6/7 gates are unchanged (their goldens did not change). The step, ship and lint checks pass.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | `mise run test:step` (the assessment's reproduction: the feat 7 review-fixes case and the fix 4 case, now asserting no red-run item in the shipper's or tester's list) | pass | `step: all cases pass`; golden `tdd-feat7-fixes-redruns.out` carries `test-first: 0 red runs not run, 1 test passed first`, no inputs file |
| New / updated tests | `mise run test:step` (feat 8 cases: summed counts with a task item kept, red runs only, no red runs; fix 5 key; fix 4 tester list) | pass | `tdd-feat8-redruns.in` holds only `T004 → manual run → no terminal`; `.out` has `test-first: 2 red runs not run, 4 tests passed first` |
| Gate lists unchanged | `git diff HEAD --stat` over `tests/step/expected` | pass | only the three ship/tester red-run goldens changed; no phase 6 gate or who-line golden changed |
| Code review of the diff | read `step.sh`, `feat-shipper.agent.md` diffs | pass | patterns match `log_who`'s item text; a non-numeric count falls back to keeping the item; singular/plural handled in `test_first_key`; `latest_who` drops both item kinds |
| Regression suite (ship) | `mise run test:ship` | pass | `ship tests: 65 cases` |
| Lint | `mise run lint` | pass | exit 0 (shellcheck, actionlint, doc and harness greps) |

## Output Excerpts

```
[test:step] $ bash tests/step/run.sh
step: all cases pass
ship tests: 65 cases in 21s
lint exit status: 0
```

## Residual Risks

- The shipper's `Test first:` line is prompt-driven (the agent copies the key); no offline test exercises the shipper agent itself, only the spawn block's key.
- The pre-fix failure was not re-run against the old `step.sh`; the old behaviour is evidenced by the removed goldens in the diff (`tdd-feat7-fixes-redruns.in`, `tdd-fix4-redruns.in`).

## Recommendation

Close the bug: the red-run items stay at the gates, the PR gets at most one `Test first:` line, and the project's checks pass.

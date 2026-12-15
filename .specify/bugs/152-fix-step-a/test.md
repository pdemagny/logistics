# Bug Verification: A test already red on main gets a retry and a gate in every story

- **Slug**: 152-fix-step-a
- **Tested**: 2026-12-15
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

Cycle "after review fixes". The assessment's reproduction, re-run on the worktree's `step.sh` with the `tests/step` harness, no longer shows the bug: a check failing only on a test red on the base commit gets no retry and one hard gate, and after "carry on" the next story's same check goes on with no gate (1 hard gate, 0 retries across two stories). The review fixes hold: the record is asked for only on a tree equal to the base (B2/S2), the gate carries step.sh's own `    - known red: <base>` sub-line (S1), a known-red failure plus a new one still retries and gates and its approval accepts no list (new test), the `/fix` phase 3 test spawn gets `known red: accepted on <base>` (B5), and the phase 6 summary says `checks pass but known red` (B4). A plain new failure still retries and gates. The full `tests/step` suite, `mise run lint` and every other offline test task pass.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | scratch script reusing `tests/step/run.sh` lines 18-236 on the worktree's `step.sh`: state at `6 Implement` (medium), tree reset to the base; US1 report with `bash tests/a.sh → fail (known red on <base7>: tests/a.sh)` and a `Known red:` list; answer `approved (user: "already red on main, carry on")`; US2 report with the same known-red check | pass | resume spawn prints `known red: record on <base>`; US1 → `hard:` `- US1: known red on 7108626: tests/a.sh` (no retry), gate sub-line `    - known red: <base>`; answer → `answered`, US2 spawned with `known red: on <base>`, `known red — accepted on <base>` logged; US2 → `soft`; Log: 1 `[hard]`, 0 `retry 1 of 1`, phase line `checks pass but known red` |
| Record only on a tree equal to the base (B2/S2) | same script, resume with the run's work in the tree | pass | no `known red:` line on the spawn |
| Plain new failure unchanged | same script, `implementer/story-fail` for US1 then its retry US1-2 | pass | `soft` with `checks failed (retry 1 of 1): bash tests/a.sh`, then `hard:` `- US1: checks fail after retry: bash tests/a.sh` (the assessment's steps 1-2) |
| Known red plus a new failure in one report (new test) | same script, `implementer/story-known-red-new-fail` with a recorded list, then its retry, then `approved` | pass | `soft` retry on `bash tests/b.sh`, then `hard:` `checks fail after retry: bash tests/b.sh`; approving it logs no `known red — accepted` line |
| `/fix` 2 gate and phase 3 test spawn list (B5) | same script, `fix_at '2 Fix'`, tree reset, `implementer/bug-known-red`, then `approved` | pass | `hard:` `- known red on 7108626: tests/a.sh`; the answer spawns `feat-bug-assessor` mode `test` with `known red: accepted on <base>` |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass`, including the review-fix cases (record only on a clean tree, two `fail_once` retries logging each line once (B1), the mixed failure, the forged `known red on` command accepting nothing (S1), the tester's and shipper's accepted key (B3/B5), the phase 6 line (B4)) |
| Regression suite | `mise run test:state`, `test:tracker`, `test:story`, `test:sizes`, `test:ship`, `test:preflight`, `test:trail`, `test:spec-number`, `test:measure`, `test:secret-scan`, `test:apm` | pass | every task exit 0 |
| Lint / type-check | `mise run lint` | pass | exit 0 (shellcheck, actionlint, the sizes drift check, the agent-file greps and the six Last step paragraphs) |

## Output Excerpts

```
--- step 1: US1 report, known-red check + Known red list
hard:
- US1: known red on 7108626: tests/a.sh
--- US2 spawn known red line:
  known red: on @SHA@
--- step 4: US2 report with the same known-red check
soft
- [x] known red — on 71086260a7cef0bc6d31146e16b807dd3b9c3063 (6-US1):
- [x] 6 Implement [hard] — US1: known red on 7108626: tests/a.sh
    - known red: 71086260a7cef0bc6d31146e16b807dd3b9c3063
    - answer: approved (user: "already red on main, carry on")
- [x] known red — accepted on 71086260a7cef0bc6d31146e16b807dd3b9c3063 (user: "already red on main, carry on")
- [x] 6 Implement [soft] — tasks done: 6 (0 not verified); checks pass but known red
hard gates: 1; retries: 0
=== C: known-red failure plus a new failure in one report (new test)
- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/b.sh
- US1: checks fail after retry: bash tests/b.sh
accepted lines after approving: 0
=== D: /fix 2 known red, approved; the phase 3 test spawn gets the list (B5)
spawn: feat-bug-assessor
  mode: test
  known red: accepted on @SHA@
```

```
[test:step] $ bash tests/step/run.sh
step: all cases pass
```

## Residual Risks

- The fix depends on the implementer recording `Known red:` before its first edit and using the known-red form, and on the tester and shipper honouring the accepted list; that is prompt behaviour in the agent files, exercised here only through fixture reports, not a live agent run.
- After a move, or once the tree holds the run's work before any record, known red stays off for that base: a test red on main gets today's retry and gate again (by design of B2/S2).
- The installed (main checkout) `step.sh` is unfixed until the plugin updates; runs on it keep the old behaviour.

## Recommendation

Close the bug — verified end-to-end on the worktree's `step.sh` with the harness: the known-red check is gated once per base and the answer holds for later stories, phases and the `/fix` tester, new failures (alone or beside a known-red one) keep the retry and the gate, and the review fixes are covered by passing tests.

# Bug Verification: A test already red on main gets a retry and a gate in every story

- **Slug**: 152-fix-step-a
- **Tested**: 2026-12-15
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The assessment's reproduction, re-run on the worktree's `step.sh` with the `tests/step` harness, no longer shows the bug: a check failing only on a test red on the base commit gets no retry, one hard gate for the run, and after the user's "carry on" the next story's same check goes on with no gate (1 hard gate, 0 retries across two stories). A plain new failure still retries and then gates, as before. The full `tests/step` suite, `mise run lint` and every other offline test task pass.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | scratch script reusing `tests/step/run.sh` lines 18-236 on the worktree's `step.sh`: state at `6 Implement` (medium); US1 report with `bash tests/a.sh → fail (known red on <base7>: tests/a.sh)` and a `Known red:` list; answer `approved (user: "already red on main, carry on")`; US2 report with the same known-red check | pass | resume spawn prints `known red: record on <base>`; US1 → `hard:` `- US1: known red on 7108626: tests/a.sh` (no soft retry); answer → `answered`, US2 spawned, `known red — accepted on <base>` logged; US2 → `soft`, no gate; Log: 1 `[hard]`, 0 `retry 1 of 1` |
| Plain new failure unchanged | same script, `implementer/story-fail` for US1 then its retry US1-2 | pass | `soft` with `checks failed (retry 1 of 1): bash tests/a.sh`, then `hard:` `- US1: checks fail after retry: bash tests/a.sh`, as the assessment's steps 1-2 |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass`, including the known-red cases for feat 6 (record, gate once, next story goes on; off-list failure retries; off-list test in a known-red item is a plain failure; other base records again; unparsable Known red item), fix 2 (gate once, accepted → soft) and feat 7 review fixes (no retry, gate once, accepted → soft) |
| Regression suite | `mise run test:state`, `test:tracker`, `test:story`, `test:sizes`, `test:ship`, `test:preflight`, `test:trail`, `test:spec-number`, `test:measure`, `test:apm` | pass | every task exit 0 |
| Lint / type-check | `mise run lint` | pass | exit 0 (shellcheck, actionlint, the sizes drift check and the agent-file greps) |

## Output Excerpts

```
--- step 1: US1 report, known-red check + Known red list
hard:
- US1: known red on 7108626: tests/a.sh
--- step 4: US2 report with the same known-red check
soft
tasks: 1 done, 0 not verified; checks pass but known red
- [x] known red — on 71086260a7cef0bc6d31146e16b807dd3b9c3063:
- [x] 6 Implement [hard] — US1: known red on 7108626: tests/a.sh
    - answer: approved (user: "already red on main, carry on")
- [x] known red — accepted on 71086260a7cef0bc6d31146e16b807dd3b9c3063 (user: "already red on main, carry on")
hard gates: 1; retries: 0
```

```
[test:step] $ bash tests/step/run.sh
step: all cases pass
```

## Residual Risks

- The fix depends on the implementer agent recording `Known red:` before its first edit and using the known-red form; that is prompt behaviour in `feat-implementer.agent.md`, exercised here only through fixture reports, not a live agent run.
- `/fix` phase 3's tester gets no known-red list, so a test red on main can still read as `failed` there (fix.md follow-up).
- A list recorded after a move, or by a retry spawn whose first attempt left `Known red:` out, is taken on a tree already holding the run's work; nothing checks it against the base commit itself (fix.md follow-up).
- The installed (main checkout) `step.sh` is unfixed until the plugin updates; runs on it keep the old behaviour.

## Recommendation

Close the bug — verified end-to-end on the worktree's `step.sh` with the harness: the known-red check is gated once per base and the answer holds for later stories, while new failures keep the retry and the gate. Track the two follow-ups in fix.md as new issues.

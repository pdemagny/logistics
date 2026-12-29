# Bug Verification: /fix forgets the risk area after "back to N"

- **Slug**: 167-fix-step-fix
- **Tested**: 2026-12-29
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The bug reproduces with the `step.sh` of HEAD and no longer does with the
worktree's: after "back to 2" or "back to 3" the assessment is kept and the
code review with no findings is soft. "back to 1" still drops the facts. The
tests, lint and the APM check pass.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | scratch script on the `tests/step` helpers: answer a `3 Test` gate with `back to 2`, `3` and `1`, then the code review boundary with no findings, on the HEAD and the worktree `step.sh` | pass | HEAD: `hard`, `fact missing: risk area`, `security risk area`. Worktree: `assess gate: passed`, `soft`, `security bug: no` |
| Histories of "back to" | same script: none, `2`, `3`, `2 3`, `1`, `2 1`, sizes small and medium | pass | medium keeps `7a+7b` unless a `back to 1` is logged; `2 1` drops the facts |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass` |
| Approved commands and answers | cases `fix 2: the approved commands and answers after back to 2` and `back to 1`, in `mise run test:step` | pass | kept after 2, dropped after 1 |
| Regression suite | `mise run test:step`, `mise run test:apm` | pass | exit 0 |
| Lint / type-check | `mise run lint` | pass | exit 0 |

## Output Excerpts

```
=== BEFORE (HEAD)
back to 2: assess gate: open
   first=hard:
   - fact missing: risk area
   - security risk area
=== AFTER
back to 2: assess gate: passed
   first=soft
     security bug: no
```

## Residual Risks

- After "back to 3" with no new implementer run, the tester can still lose its
  not verified items (`latest_who`, `not_verified_lists`). The user put this
  out of scope; it needs a follow-up issue.
- Checked offline with fixture reports, not in a live `/fix` run.

## Recommendation

Ship the fix, and file the follow-up issue for the not verified items.

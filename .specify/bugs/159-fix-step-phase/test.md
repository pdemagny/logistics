# Bug Verification: /feat phase 7 gate before lens 7e refuses every going-on answer when a finding needs the user

- **Slug**: 159-fix-step-phase
- **Tested**: 2026-12-26
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

After review finding C1 (`k=${FL[0]-$MAIN}` in `review_answers`), the bug still does not reproduce at medium or large: before lens 7e ran, `approved` alone goes on to lens 7e, and the gate after it still wants an answer for each finding that needs the user. The refusal before 7e names `fix` or `leave` when one was given and `picked` when none was, and no regression was found.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | scratch test on the `tests/step` helpers and fixtures, throwaway state files, medium and large, B1 and B2 both `rec: user` | pass | `approved` alone printed lens 7e's spawn |
| Reproduction (unfixed) | same scratch test against `HEAD`'s `step.sh`, medium and large | pass | symptom seen: `approved` refused with `B1, B2 need an answer`; with `fix`, refused as `approved is not valid before lens 7e ran` |
| Rejected answer named | same scratch test, medium and large | pass | `fix` and `leave` named; `approved` with `leave B2` and `fix B1` names `leave` (the first); nothing logged on a refusal |
| Main answer named with no `fix` or `leave` (empty array, `set -u`) | same scratch test, `picked B1` alone, medium and large | pass | `picked is not valid before lens 7e ran`; stderr empty under `step.sh`'s `set -euo pipefail` (bash 5.3) |
| Gate after 7e | same scratch test, medium and large | pass | `approved` alone and with only one of the two answered refused; with both answered accepted, implementer spawned |
| Small size | same scratch test, `tests/step` small-size fixtures with a `rec: user` finding (B2) | pass | `approved` alone refused: `B2 need an answer` |
| New / updated tests, regression suite | `mise run test:step` | pass | `step: all cases pass`, exit 0; no existing golden changed |
| Lint | `mise run lint` | pass | exit 0 |
| APM package | `mise run test:apm` | pass | exit 0 |

## Output Excerpts

- Fixed: `refused: fix is not valid before lens 7e ran: answer approved, back to or stop`
- Fixed: `refused: picked is not valid before lens 7e ran: answer approved, back to or stop`
- Fixed, gate after 7e: `refused: B1, B2 need an answer`
- `step: all cases pass`

## Residual Risks

- With `picked` and a `fix` given together before 7e, the refusal now names `fix` (the unfixed script named `picked`). Both are refused there, so the message is still true.
- Bash 3.2 itself was not available; only the suite's check for constructs it lacks was run.
- A `resume` after `approved` at the pre-7e gate, with lens 7e not yet reported, was seen in the first cycle's test (./test-1.md) as a possible re-spawn of 7a to 7d; the diff does not touch the resume path and it was not run here.
- The new case in `tests/step/run.sh` covers medium only; large was checked by the scratch test.

## Recommendation

Close the bug: verified at medium and large on the code as it stands after the review fix.

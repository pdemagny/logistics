# Bug Verification: /feat phase 7 gate before lens 7e refuses every going-on answer when a finding needs the user

- **Slug**: 159-fix-step-phase
- **Tested**: 2026-12-26
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The bug no longer reproduces at medium or large: before lens 7e ran, `approved` alone goes on to lens 7e, and the gate after it still wants an answer for each finding that needs the user. The refusal of `fix` or `leave` before 7e names that answer, and no regression was found.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | scratch test on the `tests/step` helpers and fixtures, throwaway state files, medium and large, B1 and B2 both `rec: user` | pass | `approved` alone printed lens 7e's spawn |
| Reproduction (unfixed) | same scratch test against `HEAD`'s `step.sh`, medium | pass | symptom seen: `approved` refused with `B1, B2 need an answer`; with `fix`, refused as `approved is not valid before lens 7e ran` |
| Rejected answer named | same scratch test | pass | `fix`, `leave`, `picked` each named; `approved` with `leave B2` and `fix B1` names `leave` (the first); nothing logged on a refusal |
| Gate after 7e | same scratch test, medium and large | pass | `approved` alone and with only one of the two answered refused; with both accepted, implementer spawned |
| Small size | same scratch test, one `rec: user` finding | pass | `approved` alone refused: `B1 need an answer` |
| New / updated tests, regression suite | `mise run test:step` | pass | `step: all cases pass`, exit 0 |
| Lint | `mise run lint` | pass | shellcheck, actionlint and the repo checks |
| APM package | `mise run test:apm` | pass | completed without error |

## Output Excerpts

- Fixed: `refused: fix is not valid before lens 7e ran: answer approved, back to or stop`
- Fixed, gate after 7e: `refused: B1, B2 need an answer`
- `step: all cases pass`

## Residual Risks

- A `resume` after `approved` at the pre-7e gate, with lens 7e not yet reported, spawns 7a to 7d again instead of 7e. No finding is lost, since they are reviewed again. The diff does not touch the resume path; this was not run against the unfixed script.
- The new case in `tests/step/run.sh` covers medium only; large was checked by the scratch test.

## Recommendation

Close the bug: verified at medium and large.

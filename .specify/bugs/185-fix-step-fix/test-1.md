# Bug Verification: /fix ship fixes get the assessment's answers and assumptions

- **Slug**: 185-fix-step-fix
- **Tested**: 2026-12-29
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The bug no longer reproduces: the ship fixes' inputs file of `/fix` holds the same answers and assumptions as phase 2's, for a normal and a security bug. The same scratch check fails on the unfixed `step.sh`, and no regression was found.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | scratch script outside the repo, reusing the helpers of `tests/step/run.sh`: a real assessment gate, phase 2, a blocked ship, `changed` | pass | both lists equal phase 2's: normal bug 2 answers and 2 assumptions, security bug 3 and 1; also after a second blocked ship |
| Reproduction (unfixed script) | the same script on `HEAD`'s `step.sh` | fail, as expected | the inputs file holds only `instructions` and `secret hits` |
| Override report | a ship-fixes report reading `instructions → applied (overrides answer 1, assumption 1)` | pass | parsed, logged, phase 3 entered, then the ship |
| Security bug: no text leaks | state file and stdout searched for the private texts | pass | none found |
| Security bug: private file deleted | `resume`, then `back to 5`, then `stop` at the ship gate | pass | `resume` and `back to 5` give the existing error with no spawn; `stop` still works |
| Assessment with neither list | `changed` at the ship gate | pass | no `answers` or `assumptions` key |
| New / updated tests | `mise run test:step` | pass | all cases; no golden file changed, `/feat`'s included |
| Lint | `mise run lint` | pass | shellcheck, actionlint and the other lint steps |
| Package install | `mise run test:apm` | pass | |
| Regression suites | `mise run test:state`, `test:ship`, `test:preflight`, `test:trail`, `test:sizes`, `test:tracker`, `test:spec-number`, `test:story`, `test:measure`, `test:secret-scan` | pass | |
| Rules and docs | read the diff of the agent, skill, docs and spec 034 | pass | they agree with `step.sh`; no stale wording about which spawns get the lists in `.apm/` or `docs/` |

## Output Excerpts

- Fixed script, scratch check: `RESULT bad=0`; keys of the inputs file: `instructions: secret hits: answers: assumptions:`
- Unfixed script, scratch check: `RESULT bad=1`; keys of the inputs file: `instructions: secret hits:`
- `mise run test:step`: `step: all cases pass`

## Residual Risks

- The implementer's new rule (the instructions win, the override named by number only) is prompt text: no real agent run exercised it, only `step.sh`'s handling of such a report.
- An override is not carried forward: a later implementer of the run (another round of ship fixes, a redone fix) gets the original answers and assumptions again.
- The PR body still lists an overridden assumption as decided (noted in the assessment).
- `tests/step/run.sh` needs a short temp directory: with a long `TMPDIR`, the case `format: Tasks holding more than its path` fails, because `step.sh` cuts the `unparsable line:` value at 80 characters. Not caused by this fix; the run above used `TMPDIR=/run/user/1000`.

## Recommendation

Close the bug: verified end to end on `step.sh`.

# Bug Verification: /fix ship fixes get the assessment's answers and assumptions

- **Slug**: 185-fix-step-fix
- **Tested**: 2026-12-29
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

Verified again after the code-review fix (B2, one wording change in spec 034): the bug does not reproduce, and no regression was found. The ship fixes' inputs file of `/fix` holds the same answers and assumptions as phase 2's, for a normal and a security bug, and the same scratch check fails on the unfixed `step.sh`.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | new scratch script outside the repo, reusing the helpers of `tests/step/run.sh`: a real assessment gate, phase 2, a blocked ship, then `changed`, `resume`, `back to 5`, `resume`, and a second blocked ship | pass | both lists equal phase 2's, item for item: normal bug 2 answers and 2 assumptions, security bug 3 and 1 (the second blocked ship was run for the normal bug) |
| Reproduction (unfixed script) | the same script on `HEAD`'s `step.sh` | fail, as expected | the inputs files hold only `instructions` and `secret hits` |
| Override report | a ship-fixes report reading `instructions → applied (overrides answer 1, assumption 1)` | pass | parsed, logged, phase 3 entered |
| Security bug: no text leaks | state file and last stdout searched for the private texts | pass | none found |
| Security bug: private file deleted or one line cut | `changed` at the ship gate | pass | the existing `step:` error, no spawn |
| Assessment with neither list | `changed` at the ship gate | pass | no `answers` or `assumptions` key, as on the unfixed script |
| Review fix B2 | read the diff of `specs/034-assess-reasons/spec.md`, grep spec 034 for the spawns that get the lists | pass | the edge case and FR-016 both name the ship fixes, as `step.sh` does |
| New / updated tests | `mise run test:step` | pass | all cases; no file under `tests/step/expected` changed, `/feat`'s included |
| Lint | `mise run lint` | pass | shellcheck, actionlint and the other lint steps |
| Package install | `mise run test:apm` | pass | |
| Regression suites | `mise run test:state`, `test:ship`, `test:preflight`, `test:trail`, `test:sizes`, `test:tracker`, `test:spec-number`, `test:story`, `test:measure`, `test:secret-scan` | pass | |
| Rules and docs | read the diff of the agent, skill, docs and spec 034 | pass | they agree with `step.sh` |

## Output Excerpts

- Fixed script, scratch check: `RESULT fixed bad=0`; keys of the inputs file: `instructions: secret hits: answers: assumptions:`
- Unfixed script, scratch check: `RESULT head bad=1`; keys of the inputs file: `instructions: secret hits:`
- All check tasks ran in one `mise run -c` call with the default temp directory: exit code 0, `test:step` finished in 199s.

## Residual Risks

- The implementer's new rule (the instructions win, the override named by number only, no `blocks:` item) is prompt text: no real agent run exercised it, only `step.sh`'s handling of such a report.
- An override is not carried forward: a later implementer of the run (another round of ship fixes, a redone fix) gets the original answers and assumptions again (code review B1, skipped).
- The PR body still lists an overridden assumption as decided (noted in the assessment).
- Bash 3.2 itself was not run; the script was exercised with the machine's Bash.

## Recommendation

Close the bug: verified end to end on `step.sh`.

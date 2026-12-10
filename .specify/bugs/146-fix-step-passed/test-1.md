# Bug Verification: passed-first red runs and stale items fill the PR's Not verified list

- **Slug**: 146-fix-step-passed
- **Tested**: 2026-12-10
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The reproducible part of the bug (`step.sh` logging one not verified item per `passed first` red run) no longer occurs: the red-run goldens now carry one counted line and `mise run test:step` passes. The shipper and final-message parts are prompt behaviour; the new wording is present in the prompts, but it cannot be exercised by a run here. No regression: lint and every offline suite pass.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | `mise run test:step`; `grep -n "passed first" tests/step/expected/tdd-{feat6,fix2,feat7-fixes}-redruns.log` | pass | the per-test `red run of <test> → passed first` sub-line is gone; each golden holds `n/a → red runs → 1 test passed first (see the code review's weak-test findings)` |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass` (feat 6, fix 2, feat 7 red-run cases, two passed-first runs make one count line) |
| Regression suite | `mise run test:ship`, `test:state`, `test:preflight`, `test:trail`, `test:tracker`, `test:sizes`, `test:story`, `test:spec-number`, `test:measure`, `test:apm` | pass | all exit 0; `ship tests: 65 cases` |
| Lint / type-check | `mise run lint` | pass | exit 0 (shellcheck, docs and agent-format greps) |
| Prompt changes present | read of `git diff` for `feat-shipper.agent.md`; grep `PR not verified`/`Dropped:` in `feat/SKILL.md` and `fix/SKILL.md` | pass | shipper step 2 rewrites `ship-not-verified.md` after step 4; both coordinators' final message names `PR not verified:` and `Dropped:` |

## Output Excerpts

```
step: all cases pass
ship tests: 65 cases in 23s
all state tests passed / all preflight tests passed / all trail tests passed
sizes: all cases pass / all measure tests passed / all spec-number tests passed
```

## Residual Risks

- The shipper dropping stale items and the coordinators' final message are prompt behaviour; they were checked by reading, not by a live `/feat` or `/fix` run.
- Several stories with passed-first runs still give one counted line each in the PR body (noted in fix.md follow-ups).

## Recommendation

Close the bug: the step.sh behaviour is verified by the updated goldens and a green full offline suite; the prompt-side changes are in place and consistent across agents, skills and docs.

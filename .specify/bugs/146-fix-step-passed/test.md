# Bug Verification: passed-first red runs and stale items fill the PR's Not verified list

- **Slug**: 146-fix-step-passed
- **Tested**: 2026-12-10 (after review fixes B1 and B2)
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The reproducible part of the bug no longer occurs: `step.sh` logs `passed first` red runs as one counted line, and after the review fixes that line stays out of the /fix phase 3 tester's list and the `unaccounted` check while the shipper's list keeps it (B1). The shipper now rewrites `ship-not-verified.md` in the `reports/` dir next to the `Notes:` path and passes that path to `publish` (B2). `mise run test:step`, lint and every offline suite pass. The shipper and final-message parts are prompt behaviour, checked by reading, not by a live run.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | `mise run test:step`; `grep -n "passed first" tests/step/expected/tdd-fix2-redruns.{in,log}` | pass | no per-test `red run of <test> → passed first` sub-line; the counted line is in the `.log` only, the tester's `.in` list has none |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass`, including the new fix3 case (tester runs, verified, nothing unaccounted) and "tdd: fix 5, the shipper keeps the passed first count" |
| Review fix B1 | read of `git diff` for `step.sh` `latest_who`; golden `tdd-fix3-passed-first-verified.out` | pass | `latest_who` drops `n/a → red runs → … passed first (…)`; `not_verified_lists` is unchanged, so the shipper keeps it |
| Review fix B2 | read of `feat-shipper.agent.md` step 2; `ship.sh` `--not-verified-file` and `Notes:` output | pass | file rewritten in `reports/` next to the `Notes:` path, passed to `publish`; `ship.sh` takes `--not-verified-file` and prints `Notes: $AD/reports/…` |
| Final message | grep `PR not verified` / `Dropped:` in `feat/SKILL.md`, `fix/SKILL.md` | pass | both coordinators name the shipper's `PR not verified:` and `Dropped:` lists |
| Regression suite | `mise run test:ship`, `test:state`, `test:preflight`, `test:trail`, `test:tracker`, `test:sizes`, `test:story`, `test:spec-number`, `test:measure`, `test:apm` | pass | all exit 0; `ship tests: 65 cases` |
| Lint / type-check | `mise run lint` | pass | exit 0 (shellcheck, docs and agent-format greps) |

## Output Excerpts

```
step: all cases pass
ship tests: 65 cases in 23s
all state tests passed / all preflight tests passed / all trail tests passed
sizes: all cases pass / all measure tests passed / all spec-number tests passed
```

## Residual Risks

- The shipper dropping stale items, rewriting the file in the right dir, and the coordinators' final message are prompt behaviour; checked by reading, not by a live `/feat` or `/fix` run.
- Several stories with passed-first runs still give one counted line each in the PR body (fix.md follow-ups).

## Recommendation

Close the bug: the step.sh behaviour, including the review fixes, is verified by the goldens and a green full offline suite; the prompt-side changes are in place and consistent across agents, skills and docs.

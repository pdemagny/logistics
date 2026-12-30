# Bug Verification: The task count overrides the size chosen in the brief

- **Slug**: 166-fix-step-the
- **Tested**: 2026-12-30
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

Tested again after the review fixes, on the current tree. The bug still does not reproduce: all five reproduction steps show the symptom with `step.sh` at the base commit (90a3b0d) and not with the current one. `test:step`, `lint` and `test:apm` pass, the reworded size rules match what `step.sh` does, and no regression was found.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | New scratch harness under the system temp dir driving `step.sh feat` on throwaway repos, base and current, with the real `sizes.tsv` | pass | Steps 1 to 5 reproduce on base and are gone on the current tree. Step 3 does not gate at 73 any more; the same flow at 91 tasks, amended to 91 and 120, is not asked again |
| Thresholds | Same harness, gate 5 | pass | Small 30, 31 and 45 soft; 46 and 60 propose medium; 61 proposes large. Medium 6 to 90 soft; 91 proposes large. Large with 91 or 500 tasks stays large. `not set` reads as small |
| Declined increase, real answer calls | Same harness: `answer:` calls, then amend, `back to`, `stop` and `resume` | pass | Not asked again after `approved` or `changed`, also with a grown count. Asked again after `stop` then `resume`, after `back to 3` and after `back to 5`. Another new size is asked. `size medium` sets Size to medium, and only the user's `size small` lowers it |
| Plan trigger | Same harness with planner and design-reviewer fixture reports, gates 3, 4 and 5 | pass | Named as the reason; declined at gate 4, not asked at gate 4 again nor at gate 5; asked again after `stop`; not repeated with gate 3 configured hard. Missing trigger fact still a reason |
| Same flows in the C locale | `LC_ALL=C` on the follow-up scenarios | pass | Same verdicts and reasons |
| New / updated tests | `mise run test:step` | pass | "step: all cases pass" |
| New tests against the unfixed `step.sh` | Current `tests/step` on an export of the base commit | pass | Fails as expected at "feat 5 medium with 6 tasks: the size holds"; the suite stops at its first failure |
| Regression suite | `mise run test:apm` | pass | Exit 0 |
| Lint / type-check | `mise run lint`; `shellcheck` on `step.sh` and `tests/step/run.sh` | pass | Exit 0 |
| Reworded rules | Read `harness.md` *Size changes* and `SKILL.md` section 5 against the flows above | pass | The neutral sentence holds for both coordinators; the `/feat` rule in section 5 matches the behaviour |
| Docs | `grep` for the old automatic decrease in `.apm`, `docs`, `README.md` | pass | No description of it left |

## Output Excerpts

Base, then current:

```
medium, 28 tasks      soft  size: medium → small                        | soft, Size medium
medium, 73 tasks      hard  size increase: medium → large (73 tasks)    | soft
large, 40 tasks       soft  size: large → medium                        | hard: large, Size large
73 tasks, amended     hard  size increase: medium → large (73 tasks)    | soft (no gate opens)
trigger declined,
gate 5 with 10 tasks  hard  size increase: small → medium (10 tasks)    | soft
```

## Residual Risks

- No live `/feat` run with real agents: `step.sh` was driven with fixture reports.
- Bash 3.2 was not available; only Bash 5.3.9 ran the script.
- A different new size or cause is a new question, as the approved assumption says. After a declined small → large, a count amended down to 50 asks small → medium.
- `specs/013-step-command` and `specs/020-configurable-gates` still describe the old decrease; they are records of past features.

## Recommendation

Close the bug: verified through `step.sh` end to end and by the project's checks.

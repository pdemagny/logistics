# Bug Verification: The task count overrides the size chosen in the brief

- **Slug**: 166-fix-step-the
- **Tested**: 2026-12-30
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The bug no longer reproduces: all five reproduction steps show the symptom with `step.sh` at the base commit (90a3b0d) and not with the fixed one. `test:step`, `lint` and `test:apm` pass, and no regression was found.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | Scratch harness under the system temp dir driving `step.sh feat` on throwaway repos, base and fixed | pass | Steps 1 to 5 reproduced on base, gone on the fix |
| Thresholds | Same harness, gate 5 | pass | Small 31 and 45 soft; 46 and 60 propose medium; 61 and 70 propose large. Medium 6 to 90 soft; 91 proposes large. Large with 40 or 500 tasks stays large. `not set` reads as small |
| Declined increase, real answer calls | Same harness: `answer:` calls, then amend, `back to`, `resume` | pass | Not asked again after `approved` or `changed`, even with a grown count. Asked again after `stop` and after `back to 3` for the count. `size medium` sets Size to medium |
| Plan trigger, real gate 3 and gate 4 calls | Same harness with planner and design-reviewer fixture reports | pass | Named as the reason; declined at gate 4, not asked at gate 5 nor after a re-plan with the same trigger; another trigger and `stop` ask again. Same results under `LC_ALL=C` |
| New / updated tests | `mise run test:step` | pass | "step: all cases pass" |
| New tests against the unfixed `step.sh` | New `tests/step` on an export of the base commit | pass | Fails as expected at "feat 5 medium with 6 tasks: the size holds"; the suite stops at its first failure |
| Regression suite | `mise run test:apm` | pass | Exit 0 |
| Lint / type-check | `mise run lint`; `shellcheck` on `step.sh` and `tests/step/run.sh` | pass | Exit 0 |
| Docs | `grep` for the old automatic decrease in `.apm`, `docs`, `README.md` | pass | Only the new "never lowers the size" text |

## Output Excerpts

Base, then fixed:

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
- A different new size or cause is a new question, as the approved assumption says. After a declined small → large, a count amended down to 50 asks small → medium; after a declined trigger, a count over 45 asks small → medium again.
- `specs/013-step-command` and `specs/020-configurable-gates` still describe the old decrease; they are records of past features.

## Recommendation

Close the bug: verified through `step.sh` end to end and by the project's checks.

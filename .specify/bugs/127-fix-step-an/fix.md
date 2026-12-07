# Bug Fix: approved answer on an overridden phase 6 story retry still runs the retry

- **Slug**: 127-fix-step-an
- **Fixed**: 2026-12-07
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

`story_state` now counts a story done when its latest line is the soft retry line (`checks failed (retry 1 of 1)`) carrying an `override: hard — ` sub-line and an answer that goes on (anything but empty, `changed`, `back to …`, `stop`). `approved` then ends the story: the next story is spawned, or phase 7 is entered when it was the last.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `story_state` reads the override and answer under the soft retry line |
| `tests/step/run.sh` | added 3 cases | next story spawned, last story enters 7, `changed` still retries |
| `tests/step/expected/feat6-soft-override-*` | added | goldens (.in, .out, .log) for the three cases |

## Tests Added or Updated

- `feat6-soft-override-approved` — approved override spawns US2, not the US1 retry
- `feat6-soft-override-approved-last` — approved override on the last story enters phase 7
- `feat6-soft-override-changed` — `changed` still prints the US1 retry spawn

## Local Verification

- Commands run: `mise run test:step`, `mise run lint` (see the report for results)

## Deviations from Assessment

None. The last-story case needed no change in `next_story`: it already enters phase 7 when every story is done.

## Follow-ups

- None. The review fixes' retry has no gap (checked in the assessment).

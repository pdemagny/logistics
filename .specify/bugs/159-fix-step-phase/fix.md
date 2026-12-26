# Bug Fix: /feat phase 7 gate before lens 7e refuses every going-on answer when a finding needs the user

- **Slug**: 159-fix-step-phase
- **Fixed**: 2026-12-26
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

At a `/feat` phase 7 gate made before lens 7e ran, `step.sh` no longer asks for an answer to each `user` finding, so `approved` alone goes on to lens 7e and the gate after it asks. The refusal of `fix` or `leave` there now names that answer instead of `approved`.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `review_answers`: unanswered-findings check skipped while `NO7E` is set; the pre-7e refusal names `fix`, `leave` or `picked` |
| `tests/step/run.sh` | added test | medium run, failed check and a `user` finding (B2) in the first batch |
| `tests/step/expected/feat7-before-7e-user*` | added | goldens of the new case |

## Tests Added or Updated

- `tests/step/run.sh::gate before 7e: a failed check and a user finding`: `approved` with `fix B2` or `leave B2` is refused naming that answer; `approved` alone prints lens 7e's spawn; the gate after 7e lists B2, refuses `approved` alone and accepts it with `fix B2`.

## Local Verification

- Commands run: `mise run lint` → pass; `mise run test:step` → pass (all cases); `mise run test:apm` → pass
- Manual checks: the new goldens were read; no existing golden changed

## Deviations from Assessment

None. The refusal naming the rejected answer is the user's answer to the assessment's open question.

## Follow-ups

- none

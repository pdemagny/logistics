# Bug Fix: /fix forgets the risk area after "back to N"

- **Slug**: 167-fix-step-fix
- **Fixed**: 2026-12-29
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

`back_cut` now takes an optional phase. `assess_facts`, `assess_passed` and
`fix_lists` call `back_cut 1`, so only "back to 1" drops what the assess gate
recorded. A later "back to N" keeps the risk area, the performance flag, the
approved commands and the answers.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | optional phase on `back_cut`; the three readers of phase 1 lines pass `1`; comments |
| `tests/step/run.sh` | added tests | "back to 1", "back to 2" and "back to 3" cases for `/fix` |
| `docs/develop/workflow/fix.md` | modified | says that only "back to 1" drops what the assess gate recorded |

## Tests Added or Updated

All in `tests/step/run.sh`, with inline assertions (no new golden):

- `fix: back to 2 answered at the test gate keeps the assessment`
- `fix 4 small: back to 2|3 keeps the risk area` (soft, `security bug: no`)
- `fix 4 medium: back to 2|3 keeps the performance flag` (lenses `7a+7b`)
- `fix 4: back to 2 keeps a security risk area`
- `fix 4: back to 2 does not hide a risk area that is really missing`
- `fix: back to 1 drops the assessment's facts`
- `fix 4: the assessment after back to 1 wins` (also followed by "back to 2")
- `fix 2: the approved commands and answers after back to 2|1`

## Local Verification

- Commands run: `mise run lint` -> pass; `mise run test:step` -> pass; `mise run test:apm` -> pass
- Before the fix, the first new case failed with `assess gate: open` in place of `assess gate: passed`. The run stops at the first failure, so the later cases were not seen red.

## Deviations from Assessment

None.

## Follow-ups

- `latest_who` and `not_verified_lists` still use the general cut: after "back to 3" with no new implementer run, the tester loses its not verified items. File a follow-up issue.

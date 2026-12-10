# Bug Fix: passed-first red runs and stale items fill the PR's Not verified list

- **Slug**: 146-fix-step-passed
- **Fixed**: 2026-12-10
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

`step.sh` no longer logs one not verified item per `passed first` red run: it folds them into one counted item per who-line and keeps a sub-line only for `not run` runs. The shipper now rewrites `ship-not-verified.md` after its checks, dropping each item a check it ran and passed covers, and hands back the PR body's list (`PR not verified:`) and the dropped items (`Dropped:`); both coordinators' final message shows those lists instead of the shipper's own `Not verified:` list.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `log_who`: `not run` red runs stay sub-lines; `passed first` ones become one `n/a → red runs → <n> test(s) passed first (see the code review's weak-test findings)` item |
| `.apm/agents/feat-shipper.agent.md` | modified | step 2: rewrite `ship-not-verified.md` after step 4 without the items its checks covered (empty file when all go); hand-back adds `PR not verified:` and `Dropped:` lists, in no report file |
| `.apm/skills/feat/SKILL.md` | modified | final message shows `PR not verified:` and `Dropped:` |
| `.apm/skills/fix/SKILL.md` | modified | the same |
| `.apm/agents/feat-implementer.agent.md` | modified | the report-format note on red runs matches |
| `.apm/skills/feat/references/tdd.md` | modified | Implementer part says what becomes of `not run` and `passed first` |
| `docs/use/configure/write-tests-first.md` | modified | user doc matches |
| `docs/develop/workflow/feat-phases.md` | modified | phase 6 and the PR body's Not verified section match |
| `docs/develop/workflow/fix.md` | modified | the shipper's Not verified section matches |
| `tests/step/run.sh` | updated tests | red-run cases assert the counted line, no per-test passed-first sub-line, one count for two passed-first runs, and the ship spawn's list |
| `tests/step/expected/tdd-feat6-redruns.log`, `tdd-feat7-fixes-redruns.{in,log}`, `tdd-fix2-redruns.{in,log}` | updated goldens | the counted line replaces the per-test one |

## Tests Added or Updated

- `tests/step/run.sh` "tdd: feat 6 red runs, a not run sub-line and a passed first count" — one `red run of` sub-line (the `not run`), the counted line, no sub-line for the passed-first test; the gate still counts 3.
- `tests/step/run.sh` "tdd: feat 6 red runs, two passed first make one count line" — two passed-first runs give one `2 tests passed first` item.
- `tests/step/run.sh` "tdd: fix 2 red runs, sub-lines" — the passed-first run is the counted line; the tester's `not verified items` carry it, not the test.
- `tests/step/run.sh` "tdd: feat 7 review fixes, red runs" — the ship spawn's `not verified items` hold the counted line, never the passed-first test.

## Local Verification

- Commands run: `mise run lint` → pass; `mise run test:step` → pass; `mise run test:ship`, `test:state`, `test:preflight`, `test:trail`, `test:tracker`, `test:sizes`, `test:story`, `test:spec-number`, `test:measure`, `test:apm` → pass.
- Manual checks: reviewed the regenerated goldens (`git diff tests/step/expected`): only the five red-run goldens changed, each replacing the per-test passed-first line with the counted one.

## Deviations from Assessment

- The counted line reads `n/a → red runs → <n> test(s) passed first (see the code review's weak-test findings)`, keeping the three-part `<task> → <check> → <why>` item form, instead of the assessment's two-part wording.
- The shipper names the dropped items, and the PR body's full list, in two lists added to its hand-back after the digest (no report-file field, no `step.sh` or `ship.sh` change), per the user's answer.
- Also updated three docs pages (`write-tests-first.md`, `feat-phases.md`, `fix.md`) that described the old behaviour.

## Follow-ups

- Several stories with passed-first runs still give one counted line each in the PR body; merging them into one line across stories would need `step.sh`'s `not_verified_lists` or the shipper to sum them.

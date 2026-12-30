# Bug Fix: The task count overrides the size chosen in the brief

- **Slug**: 166-fix-step-the
- **Fixed**: 2026-12-30
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

The preferred remediation was applied: at `/feat` phase 5 the task count no longer changes the confirmed size. A lower count does nothing, a higher one stops the run only past the band and half as much again (more than 45 tasks on small, more than 90 on medium), and an increase the user declined is not asked again for the same reason. The plan's size trigger still raises small to medium, asked once and named as the reason.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `size_from_tasks` never sets Size and applies the margin; new `increase_kept` (reads earlier answered gates) and `trigger_increase` (shared by gates 4 and 5) |
| `tests/step/run.sh` | modified | new section "the task count against Size (#166)"; `many_tasks` takes a report key; three comments that described the old decrease |
| `tests/step/expected/feat5-size-holds.{out,log,in}` | added | replace `feat5-decrease.*` |
| `tests/step/expected/feat5-decrease.{out,log,in}` | removed | they locked in the silent decrease |
| `.apm/skills/feat/references/harness.md` | modified | *Size changes* |
| `.apm/skills/brief/SKILL.md` | modified | why the brief picks the smaller of two sizes |
| `docs/develop/workflow/feat-phases.md` | modified | *Size changes* |
| `docs/develop/workflow/_index.md` | modified | which size's gate cell applies |
| `docs/use/run/answer-a-gate.md` | modified | increases are asked once, no automatic decrease |
| `docs/use/configure/sizes-and-models.md` | modified | the bands guide the brief; when phase 5 asks |

## Tests Added or Updated

All in `tests/step/run.sh`:

- `feat 5 medium with 6 tasks: the size holds` — the full output and Log, no `size:` line
- `size-medium-*` — 28, 30, 63, 65, 73 and 90 tasks pass; 91 proposes large
- `size-small-*` — 45 passes; 46 and 60 propose medium; 61 proposes large
- `size-large-*` — 40 and 91 tasks keep large and its default stop
- `size-declined` — declined at 91 tasks, then amended to 95: not asked again
- `size-after` — `stop` and `back to` don't settle an increase; another new size, another trigger or the other cause is asked
- `size-trigger-4`, `size-trigger-4-kept` and the trigger cases at gate 5 — asked once, with the trigger as the reason

## Local Verification

- Commands run:
  - `mise run test:step` → pass (also run on the unfixed code: pass)
  - `mise run lint` → pass
  - `mise run test:apm` → fail: `git ls-remote timed out` for a third-party package; the same failure on the unfixed code (two tries), so the package install is not verified
- The pinned tools could not be installed (another mise run held the install lock and the network was slow). The mise tasks ran with auto-install off, claude 2.1.358 instead of 2.1.337 and apm 1.0.2 instead of 0.39.4.

## Deviations from Assessment

- When the count and the trigger both call for an increase on small, both reasons are listed, so one answer settles both.

## Follow-ups

- Run `mise run test:apm` again with a working network.

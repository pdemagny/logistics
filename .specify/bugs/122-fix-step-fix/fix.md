# Bug Fix: /fix ship spawn block says mode: ship, so the shipper calls ship.sh in ship mode

- **Slug**: 122-fix-step-fix
- **Fixed**: 2026-12-07
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

`step.sh`'s `enter_ship` now prints `mode: fix` in the /fix phase 5 shipper spawn block (`mode: ship` stays for /feat phase 8), so the shipper calls `ship.sh prepare fix` / `publish fix` with `--security-bug` and no `--spec-number`. The shipper prompt no longer presents /feat and `prepare ship` as its default: it runs the mode its spawn block gives.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `enter_ship` passes `fix` to `spawn_row` when `SKILL == fix`, `ship` otherwise |
| `.apm/agents/feat-shipper.agent.md` | modified | opening names both workflows and says the mode is the spawn block's `mode:` (`ship`, `fix` or `rebase`); steps 3, 5 and 7 use `prepare <mode>` / `publish <mode>`; `--spec-number` marked ship mode only; the fix-mode section says the spawn block reads `mode: fix` and names `prepare fix` / `publish fix` |
| `tests/step/expected/fix3-to-5.out`, `fix3-old-risk-approved.out`, `fix4-soft-zero.out`, `fix-skip4-approved.out`, `hum-fix4-medium-zero.out`, `hum-fix5-medium.out`, `override-after-ship.out` | updated test | row-5 shipper spawn reads `mode: fix` |
| `tests/step/expected/rows-per-size.out` | updated test | the three row-5 shipper blocks read `mode: fix`; the row-8 blocks keep `mode: ship` |

## Diff Highlights (optional)

```bash
  # the shipper's ship.sh mode: /fix ships in fix mode, /feat in ship mode
  local smode=ship
  if [[ $SKILL == fix ]]; then smode=fix; fi
  spawn_row "$SHIP" "$smode" "$SHIP-ship"
```

## Tests Added or Updated

- `tests/step/expected/*.out` (the eight files above) — the /fix row-5 shipper spawn block reads `mode: fix`; the /feat row-8 blocks (`fixes-pass`, `diff-empty-approved`, `feat8-elsewhere-approved`, `hum-feat8-medium`, `code-dash-none`, `override-after-review`, `ship-conflict-*`, `rows-per-size` row 8) still read `mode: ship`, so a regression either way fails `test:step`.

## Local Verification

- Commands run: `mise run test:step` → pass (all cases); `mise run lint` → pass (shellcheck, agent checks); `mise run test:apm` → pass
- Manual checks: nothing else in `step.sh` keys on the shipper's spawn mode (`role_of` sets no MODE for `fix:5`/`feat:8`; the reformat spawn keeps `mode: reformat`); `/fix`'s SKILL.md and `docs/workflow.md` already describe phase 5 as the shipper in fix mode, so they needed no change.

## Deviations from Assessment

None. The optional shipper rewording was applied, as the user answered at the assess gate.

## Follow-ups

- none

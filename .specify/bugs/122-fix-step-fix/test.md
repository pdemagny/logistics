# Bug Verification: /fix ship spawn block says mode: ship

- **Slug**: 122-fix-step-fix
- **Tested**: 2026-12-07
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

The /fix phase 5 shipper spawn block now reads `mode: fix` (`security bug:` still present), while every /feat row-8 shipper block still reads `mode: ship`. The step, lint and apm checks pass on the changed tree, and nothing else in the diff changes behaviour.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | `tests/step/expected/fix3-to-5.out` read after `mise run test:step` passed (the fixture that showed `mode: ship` before the fix) | pass | spawn block reads `row: 5`, `mode: fix`, `security bug: no`; the test compares the real step.sh output to it |
| Mode split | `grep -rn "mode: ship" tests/step/expected` | pass | only /feat row-8 outputs (fixes-pass, diff-empty-approved, ship-conflict-*, override-after-review, feat8-elsewhere-approved, hum-feat8-medium, code-dash-none, three row-8 blocks of rows-per-size) keep `mode: ship` |
| Downstream ship.sh accepts the block's flags | `bash .apm/skills/feat/scripts/ship.sh prepare fix --worktree /tmp/fix122t --default main --state /tmp/fix122t/s.md --security-bug no` (throwaway values) | pass | `--security-bug` accepted in fix mode; stops on the next missing flag (`--notes is required in fix mode`), rc=2; in ship mode the same flag was refused |
| Spawn call sites | read `step.sh` diff and `grep spawn_row` | pass | only `enter_ship` changed; reformat (`mode: reformat`), rebase, story, bug, fix, amend spawns untouched |
| Shipper prompt | read `git diff .apm/agents/feat-shipper.agent.md` | pass | mode comes from the spawn block's `mode:`; steps 3, 5 and 7 use `<mode>`; `--spec-number` marked ship mode only; fix section names `prepare fix` / `publish fix` |
| Docs agree | grep `.apm/skills/fix/SKILL.md` | pass | phase 5 is already "`feat-shipper`, fix mode" |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass` (8 expected files updated) |
| Lint / type-check | `mise run lint` | pass | rc=0, shellcheck and agent checks |
| apm package | `mise run test:apm` | pass | rc=0 |

## Output Excerpts

```
[test:step] $ bash tests/step/run.sh
step: all cases pass
```

```
ship: usage: --notes is required in fix mode      (prepare fix, with --security-bug no)
```

## Residual Risks

- A live /fix run through a real shipper model was not exercised; the shipper prompt rewording is checked by reading, not by a model run.
- `test:ship` and `test:trail` were not re-run: `ship.sh` and `trail.sh` are unchanged by the fix.

## Recommendation

Close the bug: the spawn block now carries the right mode for /fix and the golden outputs lock both modes in.

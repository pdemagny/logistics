# Bug Fix: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Fixed**: 2026-12-30
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

The preferred remediation was applied. A refused temporary commit is now an outcome of its own: the agent stops the move, puts the index back and tries nothing else, and the run stops at a gate that names the permission rule to add and takes `ok` or `stay`. Setup names the rule beforehand, and a project can set `move: ship` in `.logistics.yml` to leave main for the ship. logistics only shows the rule; it never writes one, and it never saves the work another way.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/agents/feat-implementer.agent.md` | modified | Rebase mode, step 4: what to do on a refusal (index back with `git reset` and `git add -N`, no hard reset, no second try), the `commit refused` value and the `Refused command` field; the general "split a refused command" advice excludes this commit |
| `.apm/skills/feat/scripts/step.sh` | modified | Reads the new report value and field, checks the command, prints `permission rule:`, stops at the new gate, refuses `changed` there; reads `Move:` and logs a main left for the ship |
| `.apm/skills/feat/scripts/state.sh` | modified | `init` takes `Move=auto\|ship` and writes `- Move: ship`; `set` refuses it |
| `.apm/skills/feat/scripts/tracker.sh` | modified | Parses the top-level `move:` key; new `tracker.sh move` |
| `.apm/skills/feat/scripts/preflight.sh` | modified | Prints `move: ship`, or the `move note:` naming the rule when no settings file holds one |
| `.apm/skills/feat/references/move.md`, `rebase.md`, `harness.md` | modified | The refused commit gate, `rebase` with a refused commit, the setting and the note at setup |
| `.apm/skills/feat/SKILL.md`, `.apm/skills/fix/SKILL.md` | modified | Setup shows the note and passes `Move=ship` to `S init` |
| `docs/use/configure/moves.md` | added | The rule, the gate and the `move:` setting |
| `docs/use/configure/_index.md`, `docs/use/configure/board-tracking.md`, `docs/use/run/when-main-moves.md`, `docs/use/run/troubleshooting.md` | modified | Links and short entries |
| `docs/develop/workflow/_index.md`, `rebase.md`, `state-file.md` | modified | The same for contributors |
| `tests/step`, `tests/state`, `tests/tracker`, `tests/preflight`, `tests/ship` | added tests | See below |

## Diff Highlights (optional)

What the gate prints:

```
hard:
- move stopped: the permission check refused its temporary commit (1a2b3c4 → 5d6e7f8)
permission rule: Bash(git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)
```

The rule is built from the command the agent reports. `step.sh` accepts only one git command that ends at `commit --no-verify -m "logistics-wip:` and holds no wildcard, shell operator or expansion, so a wrong report can't suggest a wider rule: it goes back for a reformat instead.

## Tests Added or Updated

- `tests/step/run.sh`: "move: commit refused, then stay" — its own gate, `changed` refused, the rule shown again on `resume`, `stay` logs the refused base and runs the phase
- `tests/step/run.sh`: "move: commit refused, approved, refused again, then moved" — a second refusal stops at the same gate; the phase follows once the move goes through
- `tests/step/run.sh`: "the rule holds the command as typed" and "not the command" — another git path is kept in the rule; anything wider prints no rule
- `tests/step/run.sh`: "ship conflict, the move's commit refused" — `stay` is refused there
- `tests/step/run.sh`: the `move ship`, `move auto` and bad `Move:` cases — no move and one Log line per new main; `auto` gives the same output as no field; a ship conflict under `ship` is handled as under `auto`
- `tests/tracker/run.sh`: "move accepted", "move refused", "move usage"
- `tests/preflight/run.sh`: the note on each run that can move, none when a settings file holds the rule or under `ship`, a refused value stops setup, no settings file written
- `tests/state/run.sh`: "init: Move field", and `set` refusing it
- `tests/ship/run.sh`: "a main left for the ship (move: ship) comes in with its rebase"

The existing `undone` cases and their expected outputs are unchanged.

## Local Verification

- Commands run: `mise run lint`, `mise run test:apm` and every `mise run test:*` task (tracker, spec-number, secret-scan, story, state, step, sizes, ship, preflight, trail, measure) → all pass, before and after the fix. `lint` and `test:apm` ran with the installed claude 2.1.358 and apm 1.0.2: the pinned 2.1.337 and 0.39.4 were not installed and could not be downloaded at the time.
- Manual checks: in a scratch repo, `git add -A`, then `git reset` and `git add -N` on the new files, gives back the index and leaves every file untouched. The documentation site builds with the pinned Hugo.
- Not verified: a real refusal by auto mode, and that the rule lifts it. Both depend on the permission check and need an interactive run.

## Deviations from Assessment

- `stay` is refused when the ship's own rebase conflicted and the move's commit was refused: it would send the run back to the same conflict. The assessment asked to check this before offering it. The gate for an undone move at ship is unchanged and still accepts `stay`.
- The setup reminder is also printed by `/feat rebase` and `/fix rebase`, which always move, and not by `resume`, since that run was reminded when it started.
- Setup prints `move:` only for `move: ship`. An explicit `move: auto` shows nothing, like no key.
- The Log line for a main left for the ship also names the two commits, so each new main is logged once.
- A temporary commit that fails in git itself, not by permission, now has the same way back and is reported as undone with git's error. Before, step 9 would have reset to a ref that didn't exist.
- `docs/use/configure/board-tracking.md` was updated too: it lists the keys the file accepts.

## Follow-ups

- By hand: a run in auto mode where the commit is refused, then retried with the rule added.
- At a ship conflict whose move was undone, `stay` ships again into the same conflict. This was so before the fix and is left as it is.

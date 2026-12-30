# Bug Fix: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Fixed**: 2026-12-30
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

The preferred remediation was applied. A refused temporary commit is now an outcome of its own: the agent stops the move, puts the index back and tries nothing else, and the run stops at a gate that names the permission rule to add and takes `ok` or `stay`. Setup names the rule beforehand, and a project can set `move: ship` in `.logistics.yml` to leave main for the ship. logistics only shows the rule; it never writes one, and it never saves the work another way.

This report covers the whole fix: the first pass (`fix-1.md`), the four code-review fixes, and a second pass that closes the two gaps the last test found (`test.md`):

- **The rule shown to the user.** A rule is built only from a command in one strict form, with a fixed list of characters allowed in its two paths. Tabs, quotes and anything else not on the list no longer pass. Any other command is shown as it is, without a rule.
- **`stay` after a ship conflict.** It is refused until a move goes through, whatever undone, refused, failed or interrupted moves came since.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/agents/feat-implementer.agent.md` | modified | Rebase mode, step 4: the form to type, what to do on a refusal (index back with `git reset` and `git add -N`, no hard reset, no second try), the `commit refused` value and the `Refused command` field, reported as typed; the general "split a refused command" advice excludes this commit |
| `.apm/skills/feat/scripts/step.sh` | modified | Reads the new report value and field, prints `permission rule:` or `refused command:` (`refused_rule`), stops at the new gate, refuses `changed` there; marks moves that didn't go through at ship and refuses `stay` from those marks (`ship_waits`, `interrupted_mark`); reads `Move:` and logs a main left for the ship |
| `.apm/skills/feat/scripts/state.sh` | modified | `init` takes `Move=auto\|ship` and writes `- Move: ship`; `set` refuses it |
| `.apm/skills/feat/scripts/tracker.sh` | modified | Parses the top-level `move:` key; new `tracker.sh move` |
| `.apm/skills/feat/scripts/preflight.sh` | modified | Prints `move: ship`, or the `move note:` naming the rule when no settings file holds one |
| `.apm/skills/feat/references/move.md`, `rebase.md`, `harness.md` | modified | The refused commit gate, with or without a rule; no `stay` after a ship conflict; `rebase` with a refused commit and the same strict form; the setting and the note at setup |
| `.apm/skills/feat/SKILL.md`, `.apm/skills/fix/SKILL.md` | modified | Setup shows the note and passes `Move=ship` to `S init` |
| `docs/use/configure/moves.md` | added | The rule and what it covers, the gate and the `move:` setting |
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

For a command in any other form, `refused command: <the command>` takes the place of the rule line.

The strict form, checked with `LC_ALL=C`:

```
^(/([A-Za-z0-9._@+-]+/)*)?git( -C /[A-Za-z0-9._@+/-]*)? -c commit\.gpgsign=false commit --no-verify -m "logistics-wip: *$
```

and no `..` anywhere. A wrong report can still name a program called `git` in another directory: the rule holds the path as typed, for the user to read.

How `stay` is decided after a ship conflict: each move there that didn't go through is marked `at ship` in the Log. `ship_waits` reads those marks back to the latest ship line or the latest kept move, so the order and number of the moves don't matter.

## Tests Added or Updated

- `tests/step/run.sh`: "move: commit refused, then stay" — its own gate, `changed` refused, the rule shown again on `resume`, `stay` logs the refused base and runs the phase
- `tests/step/run.sh`: "move: commit refused, approved, refused again, then moved" — a second refusal stops at the same gate; the phase follows once the move goes through
- `tests/step/run.sh`: "the rule holds the command as typed" — another git path is kept in the rule
- `tests/step/run.sh`: "not the command" — tabs, quotes, a leading program, extra settings and other subcommands: the gate shows the command and no rule, on `resume` too
- `tests/step/run.sh`: "refused_rule: a strict list of characters in both paths" — every byte in each path, and odd shapes (other whitespace, backslash, globs, shell operators, control characters, accented letters, `..`, line breaks)
- `tests/step/run.sh`: "no command named" — a missing, empty or `none` command goes back for a reformat
- `tests/step/run.sh`: "ship conflict, the move's commit refused" and "refused again" — `stay` is refused there, each time
- `tests/step/run.sh`: "ship conflict, moves …: stay is refused at each" — undone then refused, refused then undone, undone twice, and two longer mixes; the ship follows once a move is kept
- `tests/step/run.sh`: the same after a stop and a resume, a move that never reported, one that died and was repaired, and one whose report failed its check
- `tests/step/run.sh`: "move before the ship, after a refusal at ship was lifted" — `stay` is valid again after a kept move
- `tests/step/run.sh`: the `move ship`, `move auto` and bad `Move:` cases — no move and one Log line per new main; `auto` gives the same output as no field; a ship conflict under `ship` is handled as under `auto`
- `tests/tracker/run.sh`: "move accepted", "move refused", "move usage"
- `tests/preflight/run.sh`: the note on each run that can move, none when a settings file holds the rule or under `ship`, a refused value stops setup, no settings file written
- `tests/state/run.sh`: "init: Move field", and `set` refusing it
- `tests/ship/run.sh`: "a main left for the ship (move: ship) comes in with its rebase"

The `undone` cases before a phase are unchanged. The expected Log of an undone move at ship now reads `undone at ship (…)`.

## Local Verification

- Commands run: `mise run lint`, `mise run test:apm` and every `mise run test:*` task (tracker, spec-number, secret-scan, story, state, step, sizes, ship, preflight, trail, measure) → all pass, with the pinned tool versions.
- The new tests catch a relapse: on scratch copies, a loose `-C` path, no `..` check, and each of three `at ship` marks left out make a new case fail.
- Manual checks: in a scratch repo, `git add -A`, then `git reset` and `git add -N` on the new files, gives back the index and leaves every file untouched (first pass).
- Not verified: a real refusal by auto mode, and that the rule lifts it. Both depend on the permission check and need an interactive run.

## Deviations from Assessment

- `stay` is refused after a ship conflict, at the refused commit gate and at the gate of an undone move. The assessment asked to check this for the refused commit gate, and left the undone gate as it was. Accepting it there sent the run back into the same conflict.
- A command that isn't in the strict form stops at the gate, shown without a rule. In the first pass it went back to the agent for a reformat, which could push the agent to tidy up the command it reports.
- A ship conflict whose move never reported is logged as `interrupted at ship` when the run resumes. That adds a Log line in this case only. Logging every ship conflict would leave the state file changed each time, so the move would always need the temporary commit.
- The setup reminder is also printed by `/feat rebase` and `/fix rebase`, which always move, and not by `resume`, since that run was reminded when it started.
- Setup prints `move:` only for `move: ship`. An explicit `move: auto` shows nothing, like no key.
- The Log line for a main left for the ship also names the two commits, so each new main is logged once.
- A temporary commit that fails in git itself, not by permission, now has the same way back and is reported as undone with git's error. Before, step 9 would have reset to a ref that didn't exist.
- `docs/use/configure/board-tracking.md` was updated too: it lists the keys the file accepts.

## Follow-ups

- By hand: a run in auto mode where the commit is refused, then retried with the rule added.
- A run already stopped at an undone move at ship when this version is installed has no `at ship` mark yet, so `stay` is still accepted at that one gate.

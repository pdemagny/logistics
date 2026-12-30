# Bug Verification: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Tested**: 2026-12-30
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

In the scripts the symptom is gone: a reported refusal stops at its own gate and names the rule. Both gaps from the last test (S1 and B1) are closed, also under inputs and sequences that are not in the test suite, and every suite passes. The result is partial because no real refusal by auto mode was exercised.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix), scripts | One refused-commit report and one undone report through `step.sh`, at the base commit and with the fix, in scratch repos | pass | Before: the refused value is unparsable, and `undone` gives only `move undone`. After: a hard gate with its own reason and `permission rule:` |
| Reproduction (post-fix), live | a run in auto mode where the temporary commit is refused, then retried with the rule added | not-run | Needs an interactive run and the permission check's own verdict |
| S1, the check itself | 213,313 mutated commands against `refused_rule`, compared with a separate check written without a regular expression | pass | 0 differences. 4,336 were accepted, and a shell parser reads each one as exactly the documented commit |
| S1, through a report | 16 command forms through `step.sh`: tab, non-breaking space, quotes, `env`, `rtk`, `\git`, an extra `-c`, `--exec-path`, two spaces, single quotes, no `--no-verify`, `..`, a shell operator and the like | pass | Only the documented form gets a rule, and the others are shown as a command. A carriage return at the end of the line is dropped first, and the rule is then clean |
| S1, the texts agree | Read `references/rebase.md`, `references/move.md`, the agent file, `moves.md` and `docs/develop/workflow/rebase.md` | pass | Same form everywhere. The agent file leaves out the character list and sends other forms to the gate without a rule |
| B1, random histories | 280 random histories (20 seeds, `/feat` and `/fix`) of undone, refused, kept, interrupted, died and repaired, unreported, reformatted and stopped moves, and repeated conflicts | pass | `stay` was refused all 1,177 times while a ship conflict waited, with the state file unchanged, and accepted all 277 times when none did. `stop` and a retry worked each time they were picked |
| B1, before any conflict | `stay` on an undone move at `/feat` 3 and 6 and `/fix` 2 and 3, with the base commit's `step.sh` and with the fix | pass | Same result and Log line |
| B1, `back to` an earlier phase | Ship conflict, undone, `back to 6`, refused, `stay` | pass | `stay` is accepted there, because the run is no longer at the ship; see Residual Risks |
| S2 | Read `references/rebase.md` | pass | States the exact command, single spaces, git by name or absolute path, at most one `-C <absolute path>`, the allowed characters and no `..`; otherwise the command and no rule. It is prose, not run |
| S3 | Read `docs/use/configure/moves.md` | pass | Says the `*` covers the rest of the command, options included. Prefers the project's `.claude/settings.local.json` and says the user-wide file applies to every project |
| The move 90a3b0d → 90581bf | Each line of the diff saved before the move looked up in the current tree, and each line main added looked up in the fix's removals | pass | The lines no longer there are the ones the later S1, S2, S3 and B1 changes rewrote. None of main's 437 added lines was removed |
| The new tests catch a relapse | `tests/step/run.sh` on two scratch copies, one without the `interrupted at ship` mark and one with a loose `-C` path | pass | Each copy fails at its new case. The random histories catch the first one too |
| Way back after a refusal | The documented commands in a throwaway repo, the commit left out | pass | No pre-move ref, files untouched, new files intent-to-add again. A change that had been staged comes back unstaged |
| `move:` setting | `tracker.sh move` with seven inputs | pass | `ship`, `auto` and no key are read; a bad value, an empty one and a nested key are refused with their line |
| No way around the refusal | Read the whole diff of the scripts, agent, skills and docs | pass | No second try, other form or other way to save the work is instructed. Settings files are only searched, never written |
| New / updated tests | `mise run test:step`, `test:state`, `test:tracker`, `test:preflight`, `test:ship` | pass | All exit 0 |
| Regression suite | `mise run test:spec-number`, `test:secret-scan`, `test:story`, `test:sizes`, `test:trail`, `test:measure` | pass | All exit 0 |
| Lint / type-check | `mise run lint`, `mise run test:apm` | pass | Both exit 0, with the pinned claude 2.1.337 and apm 0.39.4 |
| Documentation site | Pinned Hugo on a scratch copy, module proxy off | pass | Builds, the new page included |

## Output Excerpts

The gate for the documented command, then the line that takes the rule's place when a tab follows `git`:

```
hard:
- move stopped: the permission check refused its temporary commit (1a2b3c4 → 5d6e7f8)
permission rule: Bash(git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)
```

```
refused command: git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:
```

The command check, and one seed of the random histories:

```
213313 commands, 4336 accepted, 0 differ from the oracle, 0 read otherwise by a shell
seed 116 ok: 14 sequences, 73 stays refused while waiting, 13 stays accepted before a conflict
```

## Residual Risks

- Not exercised: auto mode refusing the commit, the agent's behaviour on that refusal, and the rule allowing the commit on the retry.
- That the rule matches the command as typed and is read before auto mode's check rests on the assessment's reading of Claude Code, not on a run.
- After a ship conflict, `back to` an earlier phase followed by a move that doesn't go through still takes `stay`, for that phase. The run can then reach the ship on the old base and conflict again. The docs say `stay` is refused until a move goes through and don't mention this case.
- When a tab stands for a space, the gate shows the command with a space, so it can look like the documented one and still get no rule.
- After a `resume`, the refused commit gate gives its reason as `commit refused (…)`, not `move stopped: …`. The rule or command line is still shown, and `harness.md` links the rule line to that gate.
- A run already stopped at an undone move at ship when this version is installed still accepts `stay` at that one gate (from `fix.md`, not tested).
- The setup note searches for text. A rule that is present but wrong hides the note; the gate still names the rule.

## Recommendation

Hold only for the live check. S1, S2, S3 and B1 are closed and nothing regressed, so the fix needs no further change for them. To call the bug verified, do one interactive run in auto mode where the temporary commit is refused, add the rule the gate names, answer `ok`, and see the move go through. If a refusal can't be brought about, shipping with this item listed as not verified is the user's call.

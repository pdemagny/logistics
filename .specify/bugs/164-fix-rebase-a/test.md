# Bug Verification: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Tested**: 2026-12-30
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

In the scripts the symptom is gone: a reported refusal stops at its own gate and names the rule, or shows the command when no rule can be named. The two findings applied after the second review (B1 and S1) are in place and changed nothing else, the earlier fixes still hold, and every suite passes. The result is partial because no real refusal by auto mode was exercised.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix), scripts | A refused-commit report and an undone report through `step.sh`, in scratch repos | pass | The refusal gives a hard gate with its own reason and `permission rule:`; the undone move still says `move undone` |
| Reproduction (post-fix), live | a run in auto mode where the temporary commit is refused, then retried with the rule added | not-run | Needs an interactive run and the permission check's own verdict |
| Only B1 and S1 changed | The diff saved for the second review compared with the current one | pass | Only `references/harness.md`, `references/move.md` and `docs/use/configure/moves.md` differ, and only in the lines for B1 and S1. No script, test or agent file changed |
| B1, the texts | Read `harness.md` (output list) and `move.md` (Refused commit gate) | pass | The output list covers `refused command:`, sends the coordinator to the gate's section and says never to build a rule from a command. `move.md` gives the reasons a `resume` prints, and says to show the command and that no rule can be named for it |
| B1, against what is printed | 20 gates, each followed by `resume`: `/feat` and `/fix`, before a phase and at ship, five command forms | pass | The reasons are the ones `move.md` quotes: `commit refused (…)` and `commit refused at ship (…)`. The rule or command line is the same before and after each `resume` |
| S1, the texts | Read `move.md` and `moves.md` | pass | Both say to check that a git named by a path is the user's git, since the rule allows that program. A path such as `/w/x/tools/git` does get a rule, so the advice applies |
| Strict form for a rule | 16 command forms through a real report | pass | Only the documented form gets a rule. A carriage return at the end of the line is dropped first, and the rule is then clean |
| `stay` after a ship conflict | 96 random move histories (8 new seeds, `/feat` and `/fix`) | pass | Refused all 435 times while a ship conflict waited, with the state file unchanged; accepted all 99 times when none did |
| `stay` before a phase | `stay` on an undone move at `/feat` 3 and 6 and `/fix` 2 and 3 | pass | The base is logged as refused and the phase runs |
| Way back after a refusal | The documented commands in a throwaway repo, the commit left out | pass | Files untouched, new files intent-to-add again, no pre-move ref. A change that had been staged comes back unstaged |
| New / updated tests | `mise run test:step`, `test:state`, `test:tracker`, `test:preflight`, `test:ship` | pass | All exit 0 |
| Regression suite | `mise run test:spec-number`, `test:secret-scan`, `test:story`, `test:sizes`, `test:trail`, `test:measure` | pass | All exit 0 |
| Lint / type-check | `mise run lint`, `mise run test:apm` | pass | Both exit 0; the suites left the tree unchanged |
| Documentation site | Pinned Hugo on a scratch copy, module proxy off | pass | Builds, `moves.md` included |

## Output Excerpts

A command that gets no rule, at the gate and then after a `resume` (at ship):

```
- move stopped: the permission check refused its temporary commit (1a2b3c4 → 5d6e7f8)
refused command: env git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:
```

```
- commit refused at ship (1a2b3c4 → 5d6e7f8)
refused command: env git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:
```

`stay` at that gate, and the step suite:

```
refused: stay is not valid at move at ship: the ship needs this move, answer approved or stop
step: all cases pass
```

## Residual Risks

- Not exercised: auto mode refusing the commit, the agent's behaviour on that refusal, and the rule allowing the commit on the retry.
- That the rule matches the command as typed and is read before auto mode's check rests on the assessment's reading of Claude Code, not on a run.
- B1 and S1 are instructions to the coordinator and the user. The texts were read and compared with what `step.sh` prints; no coordinator session was run on them.
- The one gate that `rebase` shows for several pull requests is described in `references/rebase.md`, which doesn't repeat the advice to check git's path. `move.md` and `moves.md` hold it.
- Known and accepted by the user: under `move: ship`, resuming after an unsettled ship conflict can cost one extra shipper run before the move is made.
- After a ship conflict, `back to` an earlier phase followed by a move that doesn't go through still takes `stay`, for that phase. The run can then reach the ship on the old base and conflict again.
- When a tab stands for a space, the gate shows the command with a space, so it can look like the documented one and still get no rule.
- A run already stopped at an undone move at ship when this version is installed still accepts `stay` at that one gate (from `fix.md`, not tested).
- The setup note searches for text. A rule that is present but wrong hides the note; the gate still names the rule.

## Recommendation

Hold only for the live check. B1 and S1 are closed and nothing regressed, so the fix needs no further change for them. To call the bug verified, do one interactive run in auto mode where the temporary commit is refused, add the rule the gate names, answer `ok`, and see the move go through. If a refusal can't be brought about, shipping with this item listed as not verified is the user's call.

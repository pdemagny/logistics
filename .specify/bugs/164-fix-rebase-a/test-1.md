# Bug Verification: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Tested**: 2026-12-30
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

Given a report of a refused commit, the fixed scripts stop at a gate of its own that names the permission rule, and no longer at `move undone`. Setup names the rule beforehand, and `move: ship` leaves main for the ship. Every suite passes and no regression was found. The result is partial because no real refusal by auto mode was exercised: neither that an agent follows the new instructions on one, nor that the rule lifts it.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix), scripts | One refused-commit report through `step.sh` at the base commit and with the fix, in scratch repos | pass | Before: the new value is unparsable, and `undone` gives only `move undone`. After: a hard gate with the reason and `permission rule:` |
| Reproduction (post-fix), live | a run in auto mode where the temporary commit is refused, then retried with the rule added | not-run | Needs an interactive run and the permission check's own verdict |
| Answers at the gate | Own probe with the real commit hashes | pass | `changed` is refused; `stay` runs the phase, the same main isn't offered again, a newer one is |
| `move: ship`, chained | Real `tracker.sh move`, `state.sh init`, then `step.sh` after main moved | pass | `base: left for the ship`, one Log line, no move; `auto` still moves |
| Way back after a refusal | The documented commands in a throwaway repo, the commit left out | pass | Files, status and diff identical before and after; the old undo fails there with `unknown revision`; the move then goes through once the commit is made |
| No way around the refusal | Read the whole diff | pass | No second try, other form or other way to save the work is instructed; settings files are only searched, never written |
| New / updated tests | `mise run test:step`, `test:state`, `test:tracker`, `test:preflight`, `test:ship` | pass | All exit 0; the existing `undone` expected outputs are unchanged |
| Regression suite | `mise run test:spec-number`, `test:secret-scan`, `test:story`, `test:sizes`, `test:trail`, `test:measure` | pass | All exit 0 |
| Lint / type-check | lint and test:apm with the pinned claude 2.1.337 and apm 0.39.4 | pass | Both versions are installed now; `mise run lint` and `mise run test:apm` exit 0, and mise resolves both tools to the pinned versions in the worktree |
| Documentation site | Pinned Hugo on a copy, module proxy off | pass | Builds; the new page and the two anchors linked from troubleshooting exist |

## Output Excerpts

Before the fix, the only outcome the report format allowed:

```
hard:
- move undone (1a2b3c4 → 5d6e7f8)
```

After the fix:

```
hard:
- move stopped: the permission check refused its temporary commit (1a2b3c4 → 5d6e7f8)
permission rule: Bash(git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)
```

The way back, in a throwaway repo:

```
pre-move ref: absent
files: identical
status: identical
diff: identical
```

## Residual Risks

- Not exercised: auto mode refusing the commit, the agent's behaviour on that refusal, and the rule allowing the commit on the retry. The agent's part is instructions only, which no offline test covers.
- That the rule matches the command as typed and is read before auto mode's check rests on the assessment's reading of Claude Code, not on a run.
- The setup note searches for text. A rule that is present but wrong, for example with another git path, hides the note; the gate still names the right rule.
- Auto mode could also refuse the `git reset --hard` of an undo or a repair. The fix doesn't cover it, as the assessment says.
- At a ship conflict whose move was undone, `stay` still ships into the same conflict, as before the fix.

## Recommendation

Hold the "verified" label until one interactive run in auto mode has shown the refusal, the gate, and the move going through once the user has added the rule. Nothing found here argues against shipping the fix with that check listed as not verified.

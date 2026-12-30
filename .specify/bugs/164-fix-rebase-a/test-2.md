# Bug Verification: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Tested**: 2026-12-30
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: failed

## Summary

The original symptom is still gone in the scripts: a reported refusal stops at its own gate and names the rule, and every suite passes. The result is failed because one review fix (S1) doesn't hold: the check on the refused command still accepts a leading program, an extra `-c` setting and a form that allows other git subcommands, and prints a rule for each. B1 holds for the sequence it names, but `stay` is still accepted at ship when an undone move comes just before the refusal. No real refusal by auto mode was exercised.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix), scripts | One refused-commit report through `step.sh` at the base commit and with the fix, in scratch repos | pass | Before: the value is unparsable, and `undone` gives only `move undone`. After: a hard gate with the reason and `permission rule:` |
| Reproduction (post-fix), live | a run in auto mode where the temporary commit is refused, then retried with the rule added | not-run | Needs an interactive run and the permission check's own verdict |
| B1, the named sequence | Ship conflict, refused, `approved`, refused, then `stay`, in scratch repos | pass | `stay` is refused both times and both refusals are logged `at ship`. Before a phase, `stay` is still accepted |
| B1, an undone move in between or first | Ship conflict, undone, `approved`, refused, then `stay`; the same after a first refusal at ship | fail | `stay` is accepted and the ship is spawned again on the same base. The refusal is logged without `at ship`, because only the latest move line is looked at |
| S1, space-separated variants | 25 commands through `step.sh` | pass | The documented forms give a rule; `env`, `sudo`, a relative path, an extra `-c`, another subcommand, a second `-C`, `--amend` and the like go back for a reformat |
| S1, tabs and quotes | The same check with a tab in place of a space, and with a quote in the `-C` path | fail | Each prints a permission rule; see the excerpts |
| S2 | Read `references/rebase.md` | pass | States the exact command, git by name or absolute path, at most one `-C <path>`, and no `*` or shell operator; otherwise no rule |
| S3 | Read `docs/use/configure/moves.md` | pass | Says the `*` covers the rest of the command, options included, and prefers the project's `.claude/settings.local.json` |
| The new tests catch a relapse | `tests/step/run.sh` on scratch copies, with the B1 change removed and with a loose command check | pass | Each copy fails at its new case. No test holds a tab or a quote |
| Way back after a refusal | The documented commands in a throwaway repo, the commit left out | pass | No pre-move ref, the same paths changed and new files intent-to-add again. A change that had been staged comes back unstaged |
| `move:` setting | `tracker.sh move` with `ship`, `auto`, no key, a bad value and a nested key | pass | The bad value and the nested key are refused with their line |
| No way around the refusal | Read the diff of the scripts, agent, skills and docs | pass | No second try, other form or other way to save the work is instructed; settings files are only searched, never written |
| New / updated tests | `mise run test:step`, `test:state`, `test:tracker`, `test:preflight`, `test:ship` | pass | All exit 0 |
| Regression suite | `mise run test:spec-number`, `test:secret-scan`, `test:story`, `test:sizes`, `test:trail`, `test:measure` | pass | All exit 0 |
| Lint / type-check | `mise run lint`, `mise run test:apm` | pass | Both exit 0, with the pinned claude 2.1.337 and apm 0.39.4 |
| Documentation site | Pinned Hugo on a scratch copy, module proxy off | pass | Builds, the new page included |

## Output Excerpts

Rules `step.sh` printed for commands S1 should refuse. In the first two, the report held tabs, which the output turns into spaces:

```
permission rule: Bash(/bin/sh /x/git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)
permission rule: Bash(git -C /a -c core.hooksPath=/x -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)
permission rule: Bash(git -C /a" -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)
```

In the third, the quote makes the shell read the whole fixed text as the `-C` path, so the `*` can be any git subcommand. In a throwaway repo, `git status` ran that way.

B1 with an undone move first:

```
- [x] move [hard] — undone (1a2b3c4 → 5d6e7f8)
- [x] move [hard] — commit refused (1a2b3c4 → 5d6e7f8)
- [x] move — stayed on 1a2b3c4, refused 5d6e7f8 (user: "x")
```

## Residual Risks

- S1's hole needs a wrong or influenced report, and the user still has to add the rule. The check exists for exactly that case.
- `stay` straight after an undone move at ship was accepted before this fix and still is. The docs say `stay` isn't offered once the pull request's own rebase conflicted, which is not true after an undone move.
- Not exercised: auto mode refusing the commit, the agent's behaviour on that refusal, and the rule allowing the commit on the retry.
- That the rule matches the command as typed and is read before auto mode's check rests on the assessment's reading of Claude Code, not on a run.
- The setup note searches for text. A rule that is present but wrong hides the note; the gate still names the rule.

## Recommendation

Hold. In `step.sh`, let the git path and the `-C` path hold no whitespace of any kind and no quote, and add a tab case and a quote case to the "not the command" loop in `tests/step/run.sh`. For B1, also treat a refusal as at ship when the moves since the ship conflict include an undone one, with a test. The assessment itself stands: the root cause and the chosen fix are not in question. The interactive run in auto mode is still needed after that before the bug can be called verified.

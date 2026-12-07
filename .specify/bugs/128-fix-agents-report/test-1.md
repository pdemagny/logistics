# Bug Verification: Report-writing agents can start with Write deferred and hand back no report

- **Slug**: 128-fix-agents-report
- **Tested**: 2026-12-07
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

The deferral can't be triggered on demand, so the original symptom was not reproduced before or after the fix. The fix itself is in place and its checks hold: all 8 report-writing agents carry the ToolSearch line (the implementer loads `select:Write,Edit`), none disallows ToolSearch, `mise run lint` and `mise run test:apm` pass, and the new lint check flags an agent that lacks the line. Whether it cures the deferral can only be seen in later runs' logs.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | the deferred-Write session cannot be started from the worktree | not-run | intermittent, decided by Claude Code at session start |
| Diff review | `git diff` over `.apm/agents/*.agent.md` and `mise.toml` | pass | 8 agents carry the line before their report/write paragraph; feat-brief-reviewer (Write disallowed) untouched |
| ToolSearch stays allowed | `grep '^disallowedTools:' .apm/agents/*.agent.md` | pass | no agent lists ToolSearch |
| New lint check, negative test | scratch copy of the agents in the system temp dir, line removed from feat-tasker and feat-implementer, check logic re-run | pass | both flagged, `bad=1`; the real tree passes |
| Lint | `mise run lint` | pass | exit 0, includes the new Write/ToolSearch check |
| Regression suite | `mise run test:apm` | pass | 9 agents, 9 skills |

## Output Excerpts

```
lint exit=0
.claude/agents     9
.claude/skills     9
negative test: .apm/agents/feat-implementer.agent.md: lacks / .apm/agents/feat-tasker.agent.md: lacks / bad=1
```

## Residual Risks

- A prompt-only fix: nothing proves a sonnet session with Write deferred will follow the line. Only the absence of `report missing` over the next runs shows it.
- The lint check greps for the wording (`load .* with ToolSearch, query` plus `select:Write`); it proves the line exists, not that the agent obeys it.
- The deviation ("before your first write" instead of "before writing the report") is sound: five of the agents write other files before their report.
- If the deferral persists, report it upstream to Claude Code.

## Recommendation

Hold the bug open for observation: the code change and its guard are correct and nothing regressed, but the original symptom was never reproduced. Watch the next `/feat` and `/fix` runs for `report missing`.

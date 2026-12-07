# Bug Fix: Report-writing agents can start with Write deferred and hand back no report

- **Slug**: 128-fix-agents-report
- **Fixed**: 2026-12-07
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

Every agent that may use Write now has a line telling it to load Write with ToolSearch (`select:Write`; the implementer `select:Write,Edit`) when Write is only named among the deferred tools. A new `mise run lint` check makes every Write-allowed agent carry that line.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/agents/feat-code-reviewer.agent.md` | modified | ToolSearch line before the report-file paragraph |
| `.apm/agents/feat-design-reviewer.agent.md` | modified | same |
| `.apm/agents/feat-specifier.agent.md` | modified | same |
| `.apm/agents/feat-planner.agent.md` | modified | same |
| `.apm/agents/feat-tasker.agent.md` | modified | same |
| `.apm/agents/feat-bug-assessor.agent.md` | modified | same |
| `.apm/agents/feat-implementer.agent.md` | modified | loads `select:Write,Edit` (user's answer) |
| `.apm/agents/feat-shipper.agent.md` | modified | line before its "Write files with Write or Edit" paragraph |
| `mise.toml` | modified | new lint check and its mention in the task description |

## Diff Highlights (optional)

```
If Write is not in your tool list (only named among the deferred tools),
load it with ToolSearch, query `select:Write`, before your first write.
```

The lint check skips agents whose `disallowedTools` lists Write (feat-brief-reviewer) and greps each other agent, lines joined, for `load .* with ToolSearch, query `select:Write`.

## Tests Added or Updated

- `mise.toml` `[tasks.lint]` — new check: every agent that may Write carries the ToolSearch line. Checked by hand that it flags a copy of feat-tasker with the line removed and skips feat-brief-reviewer.

## Local Verification

- Commands run: `mise run lint` → pass; `mise run test:apm` → pass (9 agents, 9 skills)
- Manual checks: negative test of the new lint check (above). No reproduction of the deferral itself: it is intermittent and decided by Claude Code at session start.

## Deviations from Assessment

- The line says "before your first write" rather than "before writing the report", since the specifier, planner, tasker, implementer and shipper write other files before their report.

## Follow-ups

- Watch the next runs' logs for `report missing`; if the deferral persists, report it upstream to Claude Code.

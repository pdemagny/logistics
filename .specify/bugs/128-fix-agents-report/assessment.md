# Bug Assessment: Report-writing agents can start with Write deferred and hand back no report

- **Slug**: 128-fix-agents-report
- **Created**: 2026-12-07
- **Source**: pdemagny/logistics#128 (https://github.com/pdemagny/logistics/issues/128, host github.com, allowlisted; read with `gh issue view`)
- **Verdict**: likely valid, needs reproduction
- **Severity**: medium

## Report (verbatim or summarized)

pdemagny/logistics#128, "fix(agents): report-writing agents sometimes start without Write loaded, so their report goes missing".

Summary: in the docs-by-persona `/feat` run (PR #126), reviewers 7c and 7d (sonnet, medium) handed back `Report not written: …` instead of writing their report files. 7d said it had "no Write tool, only Bash, Read, ToolSearch and SubagentHandback"; 7c said Write "failed to run in this session". `step.sh` logged `report missing` and printed fresh spawns; each fresh spawn got one extra line ("If Write is not in your tool list, load it first with ToolSearch, query `select:Write`") and wrote its report on the first try. 5 of the last 10 `/feat` runs logged a missing report (runs 015, 016, 017, 023, 024); every reviewer case is a lens on sonnet (4b, 7c, 7d, 7e). The reporter's hypothesis: Write is sometimes deferred in a subagent session (visible only through ToolSearch), and no agent file mentions ToolSearch. Proposed fix: one line in every report-writing agent telling it to load Write with ToolSearch (`select:Write`) when it is not in its tool list.

## Symptom

A report-writing subagent sometimes starts with Write deferred (named only in the deferred-tool list, callable only after ToolSearch loads its schema), never loads it, and hands back `Report not written: …` (or no Write call at all). Expected: the agent writes its report file at the path its spawn gave, so `step.sh` finds it and no fresh spawn is needed.

## Reproduction

1. Run a `/feat` (or `/fix`) workflow whose reviewer batch includes sonnet lenses (4b, 7c, 7d, 7e).
2. Watch for a subagent session whose tool list holds Write only as a deferred tool.
3. Observe the agent hand back `Report not written: …` and `step.sh` log `report missing: <file>`.

[NEEDS CLARIFICATION: the deferral is intermittent and decided by Claude Code when it starts the subagent session; it can't be triggered on demand from this worktree. In this assessor's own session Write was loaded directly.]

## Suspected Code Paths

- `.apm/agents/feat-code-reviewer.agent.md:4` — `disallowedTools` leaves Write allowed, so the agent should have it; the report-file rule (`:231-246`) says "write … with Write" and "if the Write fails, try once more" but never says how to get Write when it is deferred.
- `.apm/agents/feat-design-reviewer.agent.md`, `feat-specifier.agent.md`, `feat-planner.agent.md`, `feat-tasker.agent.md`, `feat-bug-assessor.agent.md`, `feat-implementer.agent.md`, `feat-shipper.agent.md` — the same report-file rule (or, for the shipper, its `ship-notes.md` / `ship-not-verified.md` writes) with no ToolSearch fallback. `grep ToolSearch .apm` finds nothing.
- `.apm/agents/feat-brief-reviewer.agent.md:4` — disallows Write and writes no report: out of scope.
- `.apm/skills/feat/scripts/step.sh:1680` and `:4677` — detect the missing report and print the fresh spawn; they work as designed (the cost is the extra spawn, not a wrong decision).

## Root Cause Hypothesis

Claude Code can defer tools in a subagent session, listing them by name and requiring ToolSearch to load their schemas before a call. When Write is deferred, the agent prompts give no instruction to load it, so the agent either calls it and fails or skips it, then follows #82's rule and hands back `Report not written`. The fresh spawns that carried the one-line ToolSearch hint all succeeded, which supports the hypothesis; the earlier runs (016) fit it without proving it. Confidence: medium (strong circumstantial evidence from run 024, intermittent and not reproducible on demand; why it hits sonnet lenses more is unknown).

## Proposed Remediation

**Preferred**: add one sentence before the report-file rule in every agent that writes a report: "If Write is not in your tool list (only named among the deferred tools), load it with ToolSearch, query `select:Write`, before writing the report." Agents: feat-code-reviewer, feat-design-reviewer, feat-specifier, feat-planner, feat-tasker, feat-bug-assessor, feat-implementer (which also uses Edit: load `select:Write,Edit`), feat-shipper. ToolSearch must stay allowed (none of the agents list it in `disallowedTools`). Then watch the next runs' logs for `report missing`.

**Alternatives**:
- Put the hint in the spawn block `step.sh` prints (one more key on every spawn): one place to change, but it touches step.sh's output format, tests/step and both coordinators, and it costs tokens on every spawn.
- Put it in `harness.md` as a line the coordinator adds to every spawn prompt: keeps agent files untouched but relies on the coordinator adding it each time, which `harness.md`'s "spawn exactly what a spawn block says" rule works against.

**Files likely to change**:
- `.apm/agents/feat-code-reviewer.agent.md`
- `.apm/agents/feat-design-reviewer.agent.md`
- `.apm/agents/feat-specifier.agent.md`
- `.apm/agents/feat-planner.agent.md`
- `.apm/agents/feat-tasker.agent.md`
- `.apm/agents/feat-bug-assessor.agent.md`
- `.apm/agents/feat-implementer.agent.md`
- `.apm/agents/feat-shipper.agent.md`

**Tests to add or update**:
- A `mise run lint` check (grep) that every agent whose `disallowedTools` allows Write carries the ToolSearch line, so a new agent can't miss it.
- No step.sh change, so tests/step stays as it is.

## Risks & Considerations

- Prompt-only fix: it can't be proven by a test, only by the absence of `report missing` over the next runs.
- If the deferral is Claude Code behaviour, report it upstream; the line stays harmless when Write is already loaded.
- Agent prompt length grows by one line each; the report format is unchanged, so step.sh, tests/step and the skills need no change.
- `/tiny` spawns feat-code-reviewer and gets the fix through the agent file.

## Open Questions

- Should the implementer's line also load Edit (`select:Write,Edit`), since it writes source with Edit too? Recommended: yes.
- Should a lint check enforce the line on every Write-allowed agent? Recommended: yes, a grep in `mise run lint`.

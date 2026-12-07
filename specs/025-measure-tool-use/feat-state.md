# /feat state: measure reports calls per task, refused calls and how agents use their tools

- Branch: measure-tool-use Worktree: /home/pierre/Projects/logistics/.claude/worktrees/brief-measure-tool-use
- Size: small
- Agents: specifier a94342d9ad662b3db, planner acb2dc115ed7991e2, tasker a392bca3e84ef63ff (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): message, one logical change per commit, concise; the user is the only author (no Co-Authored-By); PR body says Closes #N, never a commit message. In the worktree call /usr/bin/git directly, one plain command per call. rm/cp/mv are aliased -i: use command rm -f etc. measure.py: Python 3.11+, standard library only (constitution V); mise run test:measure tests it. Run mise run lint and mise run test:apm before committing; shellcheck clean. New docs/ page needs title and weight front matter, a **For**: line and a row in its folder's I want to | See table. CHANGELOG.md is generated: never edit it.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #132
- Gates: none

## Brief

- Size: small — ~18 tasks expected: one script (`measure.py`), its fixtures and golden outputs, one docs page; no new dependency
- Short name: measure-tool-use
- Kind: feat
- Issue: #132

## Why
Whoever tunes `/feat` and `/fix` (today the maintainer, working through epic #31) needs `mise run measure` to say whether a change to an agent made it cheaper, and why calls are spent. #55 was judged on implementer calls per spawn, and that figure follows story size more than behaviour: since 2026-11-20, Sonnet spawns (small runs) take a median of 11 calls and Opus spawns 33.5, so a target across sizes passes or fails with the month's mix of features. Closing #55 needed ad-hoc scripts to find that the implementer reads with Bash, that about 1.3 of its calls per spawn are refused, and that its "One turn" rule is barely followed. #133 (implementer reads and edits with Read, Grep and Edit) and #31's implementer target (now calls per task) are judged with these figures.

## Today
- `measure.py` keeps only the tool names of each model call (`.apm/skills/feat/scripts/measure.py:450`); it holds each agent's raw records while parsing (`:545`) and drops them after the first-request figures (`:731`).
- The Agents table shows `calls/spawn`: a mean over a run's spawns, then the median across runs (`:941`, `:990`). Nothing relates calls to work done.
- "failed tool calls" exists for the coordinator only and counts every `is_error` result (`:662`): a refusal and a test that exits 1 count the same. Agents' refusals are not counted at all.
- Nothing shows how many tools a call carries or which Bash commands are reads.
- Since #69 the `story.sh` list reaches the implementer through an inputs file: only 22 of 273 story-mode implementer prompts since 2026-11-20 still carry it. The implementer's report line `Tasks done: <IDs>` is in all 273 transcripts.
- The columns are documented in `docs/use/configure/measure-your-runs.md` (Agents at line 138). `tests/measure` compares golden outputs over synthetic fixtures; every free-text fixture field holds a `SECRET-` sentinel that no output may contain.

## Behaviour
- The report gains a `Tool use` table right under the Agents table, one row per agent type, with these columns:
  - `calls/task`: the implementer only, empty for other types;
  - `multi-tool`: the share of a spawn's model calls that carry two or more tool calls (of the calls that carry at least one);
  - `bash reads/spawn`: Bash calls whose command is a read (see Constraints);
  - four refusal columns: `refused/spawn` (tool calls that never ran), then the same count split by cause in `classifier`, `guard` and `other`.
- Each figure is computed per run (for the per-spawn columns, a mean over the run's spawns of that type) and reported as the median across runs, like the Agents table.
- A run with no value for a figure (no implementer spawn whose `Tasks done:` lists IDs, or a type none of whose calls carries a tool) shows `-` for it with `--session` and is left out of that figure's median. A type that never calls Bash has 0 Bash reads, not `-`.
- `calls/task` for a run: the model calls of the implementer spawns whose last `Tasks done:` line lists at least one task ID, divided by the number of IDs those lines list (a ratio of sums), then the median across runs. Spawns whose last `Tasks done:` is `n/a`, `none` or absent are left out of it.
- A refusal is a tool result marked as an error whose text shows the call was not run: `classifier` for auto mode's classifier (no verdict, or denied), `guard` for the worktree isolation guard, `other` for any other refusal (a hook block, the user rejecting the call). It is recognised from the start of the result text; no result text is ever printed.
- `--compare-since` gets a `Tool use` section after its Agents section, built the same way: one block per agent type, one before / since / diff row per figure.
- `--session` shows the one run's own values in the same table.
- `docs/use/configure/measure-your-runs.md` describes the table and each column.

## Out of scope
- Commands that ran and exited non-zero (a failing test, a `grep` with no match, a zsh glob error): not counted as refused, and not reported in the new table.
- The coordinator's existing "failed tool calls" row: unchanged.
- Calls per task for any agent but the implementer, and for the implementer's bug, fix and rebase modes (their report says `n/a`).
- The `Not verified:` lists and code review finding counts (#55's second "Done when"): not measured here.
- Setting #31's implementer target: done with the numbers once this ships.
- Changing any agent's behaviour: that is #133.

## Alternatives rejected
- Task count from the `story.sh` list in the prompt or inputs file — the list is in only 22 of 273 transcripts since #69; the inputs file may be gone from disk.
- Task count from the boxes ticked in `tasks.md` — ticks are made with Edit, `sed -i` or Write, three forms to parse, and are as self-reported as the report.
- Counting tasks given instead of tasks done — honest for "cost of a story", but its source is missing from most transcripts.
- Counting failed commands with the refusals — a failing test during implementation is the implementer working, not waste; it would drown the refusals #133 targets.
- New columns on the Agents table — about 150 columns wide, wraps in an 80-column terminal, and rewrites every golden line.
- Indented sub-lines under each type in the Agents table — breaks the one-row-per-type table.
- The figures for the implementer only — the other three figures are the same code for any agent, and #133 asks whether the bug assessor, the reviewers and the planner hit the same refusals.
- A mean of per-spawn calls/task ratios — gives a one-task fix the weight of a 17-task story.
- Counting `Tasks done: none` story spawns with zero tasks — would show a spawn that finished nothing, but fix-mode spawns may write `none` too and would be mixed in.

## Acceptance
- `mise run measure` prints the `Tool use` table under Agents with the columns above, in the default, `--all`, `--compare-since` and `--session` reports.
- On a fixture run with two implementer spawns listing 3 and 2 task IDs over 10 and 5 calls, `calls/task` reads 3; a spawn with `Tasks done: n/a` changes nothing.
- On a one-spawn fixture holding a classifier refusal, a worktree guard refusal, an unrecognised refusal and a command that exited 1, `--session` reads `classifier` 1, `guard` 1, `other` 1 and `refused/spawn` 3: the failed command is not counted.
- `--compare-since` on fixtures with runs on both sides of the date prints the `Tool use` section, with before / since / diff rows per type, in a golden output.
- A run whose implementer spawns all say `Tasks done: n/a` shows `calls/task` `-` with `--session` and is left out of the median.
- A call with two tool calls and a call with one give `multi-tool` 50%.
- No output contains the fixtures' `SECRET-` sentinel, including the refused results' text.
- `mise run test:measure` and `mise run lint` pass.

## Constraints / decisions already made
- `measure.py` stays Python 3.11+, standard library only, read-only and offline (constitution principle V).
- A Bash read is a command that, once leading `cd <dir> &&` and `rtk ` prefixes are dropped, starts with `grep`, `rg`, `sed -n`, `cat`, `head`, `tail`, `ls`, `find` or `wc`; a chained command counts once, by its first word. It is a heuristic for "could have been a Read, Grep or Glob call", and its false positives are accepted rather than filtered: `cat <<EOF > file` (a write), `find … -exec` or `-delete`. They bias before and after alike, and #133 moves heredoc writes off Bash too.
- Per call, `measure.py` keeps only counts and flags (tools carried, a Bash read or not, refused and its cause, task IDs counted); no command, result or report text is kept after it is classified.
- The refusal causes are matched on Claude Code's wording, which can change between versions; unrecognised refusal text falls to `other`, never to an error.
- The fixtures are synthetic: never copy a real transcript into them.
- The `Tasks done:` line read is the last one in the spawn's transcript (a report can be written twice, after a reformat).

## Log

- [x] 0 Setup — brief specs/briefs/measure-tool-use.md, size small, issue #132, gates none, no hooks; board #132 set to In progress; started in existing worktree, fast-forwarded to origin/main 77ad40b
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 Implementer cost per task (P1); US2 Refused calls by cause (P1); US3 How agents call tools (P2); US4 Compare before and since a date, and a single run (P2); US5 Documentation (P3)
    - Requirements: 18; FR-005 calls/task as ratio of sums over last Tasks done; FR-008 Bash read heuristic; FR-009 refusal causes classifier/guard/other; FR-010 failed-but-ran commands not counted; FR-014 only counts and flags kept; FR-015 stdlib-only Python 3.11+
    - Spec assumptions: 1. Refusal wording matched on current Claude Code text, unrecognised falls to other (recommended: keep as written); 2. Existing docs page extended, no new page (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: 1; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [hard] — D1 need you; assumption 1 needs you
    - D1 spec.md: FR-009, FR-010, Assumptions; research.md: R1 Consequence — Plan counts every non-"Exit code" error result as a refusal (`other`), including Edit old_string not found, Read of a missing file and a Write before a Read. Spec FR-009/FR-010 and the brief define a refusal as a result whose text shows the call was not run, with `other` for a hook block or the user rejecting it. The spec lists no assumption for this, only research R1 does ("needs user"), so the cause that #133 targets is diluted by about 250 tool-input errors against about 2,000 refusals — rec: user (changes what a requirement counts and the brief's wording)
    - D2 plan.md: measure.py item 2; research.md: R2 — `task_count` is applied to every top-level string of every `tool_use` input (R2). An implementer editing a file that holds a line starting `Tasks done:` (for example `feat-implementer.agent.md` or step.sh tests in this very repo, through Edit `new_string` or a Bash heredoc) would override the real report line, because the last match wins. That corrupts `calls/task` for the maintainer's own tuning runs — rec: apply
    - D3 plan.md: Constitution Check IV, measure.py item 1; research.md: R3 — Plan's `task_count` regex `T(\d+)(?:\s*[–-]\s*T?(\d+))?` is applied to the whole line, while `step.sh` `id_list` splits on commas and accepts only whole tokens (`T001`, `T001–T003`), counting anything else as `?tok`. A line like `Tasks done: T001 (and T002 partly)` or prose with `T` digits counts differently from the run's own list. The claim that it is "parsed as step.sh parses it" (plan Constitution IV) is then only partly true — rec: apply
    - D4 spec.md: FR-014; data-model.md intro — Plan says `parse_agent` keeps only counts, yet its result still carries `recs` (raw records) until the first-request figures are computed. FR-014 ("no command, result or report text is kept after it is classified") is therefore true of the new keys but not of the agent dict. This is existing behaviour and harmless, but the spec's sentence is stronger than the code — rec: apply
    - D5 plan.md: Tests, `expected/` — 9 existing goldens are rewritten, 4 new goldens and about 12 fixture files are added for a table that most of the existing cases do not exercise. The existing-case goldens could stay untouched if the table were tested only through the four section-only cases; but FR-001 requires the table in every report mode, and a golden diff is how that is checked — rec: skip (FR-001 asks for the table in every mode; the cost is one-off and mechanical)
    - answer: approved (user: "ok")
    - answer: fix D1 (user: "ok")
    - outcome: picked D1, D2, D3, D4; rejected D5 (as recommended)
- [x] 3 Plan — amended (D1, D2, D3, D4); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] move — 77ad40b → f282682 (before 5 Tasks): checks pass; not verified: none
- [x] 5 Tasks [soft] — 20 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified:
    - n/a → mise run test:measure (whole suite) → the nine existing goldens differ until T016 adds the table or section to them; the tool-use-na case ran alone and passed
    - wrote: specs/025-measure-tool-use/tasks.md
- [x] 6 US1 [soft] — checks failed (retry 1 of 1): mise run test:measure
- [x] 6 US1 — not verified: none
- [x] 6 US2 — not verified: none
    - wrote: specs/025-measure-tool-use/tasks.md
    - wrote: tests/measure/expected/tool-use.txt
- [x] 6 US3 — not verified: none
    - wrote: specs/025-measure-tool-use/tasks.md
- [x] 6 US4 — not verified: none
    - wrote: specs/025-measure-tool-use/tasks.md
    - wrote: tests/measure/expected/tool-use-report.txt
    - wrote: tests/measure/expected/tool-use-compare.txt
- [x] 6 US5 — not verified: none
    - wrote: specs/025-measure-tool-use/tasks.md
- [x] 6 Implement [soft] — tasks done: 20 (0 not verified); checks pass
- [!] 7 Code review — report missing: 7-7a+7b.md; fresh spawn 1 of 1
- [x] 7 Code review [soft] — auto-applied C1
    - C1 .apm/skills/feat/scripts/measure.py:130-132 — shrink: task_count is called twice per text (once to test, once to assign) — rec: apply
- [x] 7 review fixes — C1 → applied; checks: mise run lint → pass, mise run test:measure → pass, mise run test:apm → pass; not verified: none
- [x] 8 Ship

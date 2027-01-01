# /feat state: Implementer reads with Read and edits with Edit/Write, not Bash, and `measure` shows whether it paid off

- Branch: implementer-tool-reads Worktree: /home/pierre/Projects/logistics/.claude/worktrees/brief-implementer-tool-reads
- Size: small
- Agents: specifier aaadfc2be4df92287, planner a945e4362a36b24fa, tasker a79d116631aa5697a (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): message, one logical change per commit, never co-author commits; git as /usr/bin/git, one plain command per call; zsh, use command rm -f / cp -f / mv -f; checks: mise run lint and mise run test:apm before committing, mise run test:measure for measure.py (Python 3.11+, stdlib only); agent report formats change together with step.sh and tests/step; agent frontmatter has no model/effort/tools/color; a new docs page needs title and weight front matter, a **For**: line and a line in its folder table; CHANGELOG.md is generated, never edit it; never name private projects from outside this repo
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #133
- Gates: none

## Brief

- Size: small — ~15–20 tasks expected: one agent prompt rewritten in two places, two columns split or added in `measure.py` with their fixtures, one docs page
- Short name: implementer-tool-reads
- Kind: feat
- Issue: #133

## Why
The implementer is the costliest agent of a run (46% of a `/feat` run's
cost, 49 finished runs since 2026-11-20). Its "One turn" rule (#55) asks it
to batch independent tool calls, but it reads files with Bash (`sed -n`,
`cat`, `head`), and Bash calls are where batching fails: in auto mode,
when the rtk hook rewrites one Bash call of a turn (`grep`, `cat`, `head`,
`find`, `ls`, `git`, `mise` are rewritten), that call and the others sent
with it are refused ("no verdict"); a chained command naming git anywhere
is refused by Claude Code's worktree guard. Result: 1.1 refused calls per
implementer spawn, a multi-tool share that fell from 0.25 to 0.22 after
#55, and 5.4 implementer calls per task. Read, Edit and Write are neither
rewritten by the hook nor checked by the guard, so several of them can go
in one turn. The person who pays is the logistics user, in tokens and wall
clock on every `/feat` and `/fix` run.

## Today
- `.apm/agents/feat-implementer.agent.md:43-51` ("One turn") says to send
  independent calls together and lists what to read first, but names no
  tool; `git status --short` is in the same first-turn batch as the reads.
- `.apm/agents/feat-implementer.agent.md:208-210` forbids writing through
  the shell (heredoc, `>`, `>>`, `tee`) but says nothing about reading or
  searching, nor about `python3 -` heredoc edits.
- The implementer has no Grep or Glob tool: on this Claude Code build
  (2.1.337) they are replaced by `grep`/`find` inside Bash (embedded ugrep),
  and `measure`'s tool-schema line for `feat-implementer` lists Bash, Read,
  Edit, Write and no Grep/Glob. 400 recent subagent transcripts hold 0
  Grep and 0 Glob calls.
- `measure.py` (`.apm/skills/feat/scripts/measure.py`) reports per agent
  type `calls/task` (implementer only: gated on `IMPLEMENTER` at lines
  1054, 1190 and 1338, counting only spawns that list task IDs),
  `multi-tool`, `bash reads/spawn` and `refused/spawn` (#132). `bash reads`
  lumps file reads (`cat`, `head`, `tail`, `sed -n`) with searches (`grep`,
  `rg`, `find`, `ls`, `wc`; `READ_WORDS` at line 61, `bash_read` at lines
  524-535), and there is no cost figure per agent other than its share of
  the run, so the issue's "cost no worse" cannot be read off.
- Baseline (`measure --all --since 2026-11-20`, 49 `/feat` runs):
  implementer 15.4 Bash reads/spawn, 1.1 refused/spawn, 5.4 calls/task, 23%
  multi-tool, 39.4 calls/spawn.

## Behaviour
- The implementer reads files with Read (`offset`/`limit` for a part,
  never `sed -n`, `cat`, `head` or `tail`), and edits with Edit and Write
  (never `python3 -` or other interpreter heredocs, `cat >>`, `sed -i`).
- It searches with Grep and Glob when they are in its tool list; when they
  are not, with plain `grep`/`find` in Bash, one search per call.
- Bash is otherwise only for the project's checks, the scripts it is told
  to run (`step.sh`, the trail script) and plain `/usr/bin/git`, one
  command per call; a Bash call never shares a turn with another Bash call.
- "One turn" names the tools it batches. Read, Edit and Write calls go
  together freely: the first turn's reads as Read calls sent together,
  edits to different files as Edit/Write calls together. A turn may also
  carry **at most one** Bash call (a search, or `git status --short` in the
  first turn) next to its Read calls. That sharing is the pilot's
  hypothesis (Read needs no classifier verdict, so it may survive a
  rewritten Bash call next to it), written as such in the prompt's
  rationale for whoever reworks it. Fallback, applied if the pilot sees
  those Reads refused: every Bash call goes alone in its own turn, and
  only Read/Edit/Write calls are batched.
- Rebase mode is unchanged: its steps are git commands, one per call
  already.
- `measure`'s Tool use table replaces `bash reads/spawn` with `bash file
  reads/spawn` (`cat`, `head`, `tail`, `sed -n`) and `bash searches/spawn`
  (`grep`, `rg`, `find`, `ls`, `wc`); any other command (`awk`, `nl`,
  plain `sed`, …) is in neither column, as today. It adds `cost/task` next
  to `calls/task`: implementer only, `-` for other types, same gating as
  `calls/task`, its numerator the cost units (same weights as the rest of
  the report) of the same filtered spawns that list task IDs, over their
  tasks done. All in the normal, `--session` and `--compare-since` views.
- `docs/use/configure/measure-your-runs.md` explains the new columns and
  drops the old one (line 155).

## Out of scope
- The planner, bug assessor, code and design reviewers, tasker, specifier
  and shipper: a follow-up issue (sub-issue of #31) carries the rule to
  them once the pilot has measured it on the implementer, probably as one
  paragraph kept identical across agents by `mise run lint`. They have no
  task count, so the follow-up judges them by other figures (Bash file
  reads, refused calls, calls per spawn within a size), not `cost/task`.
- Bringing Grep/Glob back (the `EMBEDDED_SEARCH_TOOLS` switch in Claude
  Code): a user setting logistics does not control, and unverified.
- Changing the rtk hook, auto mode or the worktree guard.
- The implementer's report format, `step.sh` and the coordinators: nothing
  they read changes.

## Alternatives rejected
- Absolute-path search binaries (`/usr/bin/grep -rn`, `/usr/bin/find`),
  which the rtk hook does not rewrite, batched — writes a workaround for one
  user's hook into a public package, loses rtk's compression of search
  output, and the path differs across systems.
- Documenting `EMBEDDED_SEARCH_TOOLS` so users get Grep/Glob back — outside
  logistics' control, its effect unverified, and only helps those who set
  it.
- Leaving search alone and changing only reads and edits — keeps the
  ~2,900 Bash greps with no rule on how they batch.
- Forbidding Bash search entirely and reading only known paths with Read —
  the implementer must find files before it can read them, and without a
  Grep tool Bash is the only search there is.
- The rule in all read-heavy agents now, or in a shared file each agent
  reads — the issue asks to measure whether the model follows it on two
  runs before writing more of it; a shared file also costs a read per spawn.
- `cost/spawn` (the issue's wording) — calls and cost per spawn follow the
  size (Sonnet 11 calls, Opus 33.5), so five mixed-size runs would measure
  the sizes that ran; cost per task normalises the same way `calls/task`
  does.
- Working cost out by hand at judging time — not repeatable, and the
  judgment needs the same number before and after.
- Keeping the issue's "all Bash reads halved" — searches stay in Bash by
  design, so the lumped column can't show the change; file reads alone get
  a stricter target.

## Acceptance
- `feat-implementer.agent.md` states the Behaviour rules above, the
  one-Bash-call sharing marked as the pilot's hypothesis with its fallback;
  `mise run lint` and `mise run test:apm` pass.
- `mise run test:measure` covers the split columns and `cost/task`
  (fixtures updated in `tests/measure/expected/`), including the
  `--compare-since` and `--session` views, a non-implementer type
  (`cost/task` reads `-`) and an implementer spawn with no task IDs (left
  out of both `calls/task` and `cost/task`).
- Before merge, `measure --all --since 2026-11-20` gives the baseline
  `cost/task` and Bash file reads/spawn for the implementer, recorded on
  #133.
- Pilot, the first 2 runs after merge: Bash file reads per implementer
  spawn clearly down; and, in turns holding Read calls and one rewritten
  Bash call, were the Reads refused (checked in the transcripts)? Yes →
  apply the fallback (every Bash call alone in its turn) before the
  follow-up issue is opened. File reads not down → rework the rule first.
- Judged on at least 5 finished runs after merge that have at least one
  implementer spawn listing task IDs, against the baseline since
  2026-11-20 (same selection): implementer Bash file reads/spawn −75% or
  more (≤2 is provisional: rechecked against the file-reads baseline
  recorded on #133, the −75% stands), refused calls/spawn ≤0.55, median
  calls/task ≤4.6, median cost/task no more than baseline +5%. Bash searches/spawn reported, no target.

## Constraints / decisions already made
- Agent frontmatter carries no `model`, `effort`, `tools` or `color`; use
  `disallowedTools` (project CLAUDE.md). The implementer's tool list does
  not change.
- `measure.py` stays Python 3.11+, standard library only, read-only and
  offline (constitution principle V); `mise run lint` compiles it.
- The rule is written for any user of the package, not for this machine's
  rtk hook: it names no rtk command and no absolute binary path except the
  existing `/usr/bin/git`.
- The "Write files with Write or Edit … worktree guard" paragraph stays;
  the new read/search rule sits next to it.
- A `feat` commit subject becomes a CHANGELOG entry: write it for users.

## Log

- [x] 0 Setup — brief specs/briefs/implementer-tool-reads.md, size small, issue #133 moved to In progress; no Spec Kit hooks; built in the brief's worktree (already at origin/main)
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 The implementer reads and edits with dedicated tools (P1); US2 Bash file reads and searches are counted apart (P1); US3 Cost per task (P1); US4 Documentation (P3)
    - Requirements: 16; FR-001 Read/Edit/Write instead of Bash reads and edits; FR-004/FR-005 one-Bash-call sharing as pilot hypothesis with fallback; FR-008 split Bash columns; FR-010 cost/task gated like calls/task; FR-015 fixtures for all views
    - Spec assumptions: 1. Grep and Glob are absent from the implementer's tool list on the current build, so the rule covers both cases (recommended: keep as written); 2. No new docs page, the existing page is extended (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: 1, 3; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [hard] — D1 need you; assumption 1 needs you; assumption 3 needs you
    - D1 spec.md FR-003, FR-007, US1-6 vs research.md R3 and contracts/implementer-tool-rules.md (new paragraph and last check) — Spec, plan and contract disagree on how git is named, and FR-007 cites an "existing" `/usr/bin/git` that is not in the prompt — rec: user (it changes a spec requirement and a brief behaviour line; research R3 records it as needing the user, but spec.md's Assumptions do not list it)
    - D2 spec.md SC-006, plan.md Design 1 — New batching rule leaves Bash searches serial, and the limit is not tied to the call-count target — rec: skip (SC-006 already judges calls/task and cost/task, and the fallback exists)
    - D3 contracts/implementer-tool-rules.md "One turn" — "Fix and rebase mode: the first sentence only" now points at a longer sentence — rec: apply
    - answer: changed (user: "D1: the repo rule to use /usr/bin/git is there for a reason (might be rtk messing up with the setup iirc), are you sure we can override this ?, rest is ok — go with the conventions wording")
    - answer: fix D1 (user: "go with the conventions wording")
    - answer: fix D3 (user: "rest is ok")
    - answer: leave D2 (user: "rest is ok")
    - outcome: picked D1, D3; rejected D2 (user: "rest is ok")
- [x] 3 Plan — amended (D1, D3); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 17 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/026-implementer-tool-reads/tasks.md
- [x] 6 US2 — not verified:
    - n/a → mise run test:measure → goldens not regenerated yet (T015)
    - wrote: specs/026-implementer-tool-reads/tasks.md
- [x] 6 US2 [soft] — checks failed (retry 1 of 1): mise run test:measure
- [x] 6 US2 — not verified: none
- [x] 6 US3 — not verified: none
    - wrote: specs/026-implementer-tool-reads/tasks.md
- [x] 6 US4 — not verified: none
    - wrote: specs/026-implementer-tool-reads/tasks.md
- [x] 6 Implement [soft] — tasks done: 17 (0 not verified); checks pass
- [x] 7 Code review [soft] — auto-applied R1; skipped C1 (reviewer: "a shared helper would not shorten either function")
    - C1 .apm/skills/feat/scripts/measure.py:1024-1029 — shrink: cost_task repeats calls_task's `done = [a for a in spawns if a["tasks"]]` filter; both are tiny and named for their metric, so leave them — rec: skip (a shared helper would not shorten either function)
    - R1 .apm/skills/feat/scripts/measure.py:627-629 — rename `kind_` (trailing underscore only avoids the outer `kind = rec.get("type")`) to `cmd_kind` — rec: apply
- [x] 7 review fixes — R1 → applied; performance: none; checks: mise run test:measure → pass, mise run lint → pass; not verified: none
- [x] 8 Ship

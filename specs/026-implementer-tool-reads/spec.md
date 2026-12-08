# Feature Specification: The implementer reads with Read and edits with Edit/Write, and `measure` shows whether it paid off

**Feature Branch**: `implementer-tool-reads`

**Created**: 2026-12-08

**Status**: Draft

**Input**: User description: "Brief specs/briefs/implementer-tool-reads.md (issue #133): the implementer reads files with Read and edits with Edit and Write instead of Bash, searches one call at a time, batches by tool; `measure` splits Bash reads into file reads and searches and adds cost per task."

## Overview

The implementer is the costliest agent of a `/feat` run (46% of its cost over 49 finished runs since 2026-11-20). It reads files with Bash (`sed -n`, `cat`, `head`), and Bash calls are where batching fails: in auto mode, when a hook rewrites one Bash call of a turn, that call and the others sent with it are refused, and a chained command naming git anywhere is refused by Claude Code's worktree guard. Today that is 1.1 refused calls per implementer spawn and 5.4 calls per task. Read, Edit and Write are neither rewritten by the hook nor checked by the guard, so several can go in one turn.

This feature rewrites the implementer's tool rules (which tool reads, edits, searches, and what a turn may batch), and makes `measure` able to judge the change: it splits the lumped Bash reads column into file reads and searches, and adds cost per task. The logistics user pays less in tokens and wall clock on every `/feat` and `/fix` run.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - The implementer reads and edits with dedicated tools (Priority: P1)

A logistics user's implementer spawn reads files with Read (an offset and limit for a part) and edits with Edit and Write, never through Bash, and sends its independent Read, Edit and Write calls in one turn.

**Why this priority**: it is the change itself; the measurement stories only judge it.

**Independent Test**: read `feat-implementer.agent.md` and check it states each rule; `mise run lint` and `mise run test:apm` pass.

**Acceptance Scenarios**:

1. **Given** the implementer prompt, **When** read, **Then** it tells the agent to read files with Read (never `sed -n`, `cat`, `head` or `tail`) and to edit with Edit and Write (never an interpreter heredoc such as `python3 -`, `cat >>` or `sed -i`).
2. **Given** the prompt, **When** read, **Then** the "One turn" section names the tools it batches: Read, Edit and Write calls go together freely (first-turn reads as Read calls sent together, edits to different files as Edit/Write calls together).
3. **Given** the prompt, **When** read, **Then** a turn may carry at most one Bash call (a search, or `git status --short` in the first turn) next to its Read calls, and a Bash call never shares a turn with another Bash call.
4. **Given** the prompt, **When** read, **Then** that one-Bash-call sharing is written as the pilot's hypothesis (Read needs no classifier verdict, so it may survive a rewritten Bash call next to it) in the rationale for whoever reworks it, with its fallback: if the pilot sees those Reads refused, every Bash call goes alone in its own turn and only Read, Edit and Write calls are batched.
5. **Given** the prompt, **When** read, **Then** search uses Grep and Glob when they are in the agent's tool list and plain `grep` or `find` in Bash, one search per call, when they are not.
6. **Given** the prompt, **When** read, **Then** Bash is otherwise only for the project's checks, the scripts the agent is told to run (`step.sh`, the trail script) and git as the conventions name it (plain `git` otherwise), one command per call.
7. **Given** the prompt, **When** read, **Then** the paragraph forbidding writing files through the shell (heredoc, `>`, `>>`, `tee`) and citing the worktree guard is still there, with the new read and search rule next to it, and rebase mode is unchanged.
8. **Given** the "One turn" first sentence (at most one Bash call next to Reads, never two Bash calls together), **When** read against each mode, **Then** rebase mode's steps (one git command per call) fit it unchanged, and bug mode's `slug` and `redact` trail calls, which step 2 sends in one turn today, go one per turn.

---

### User Story 2 - Bash file reads and searches are counted apart (Priority: P1)

The maintainer sees `bash file reads/spawn` (`cat`, `head`, `tail`, `sed -n`) and `bash searches/spawn` (`grep`, `rg`, `find`, `ls`, `wc`) in the Tool use table in place of `bash reads/spawn`.

**Why this priority**: searches stay in Bash by design, so the lumped column cannot show the change; file reads alone can.

**Independent Test**: a fixture with known Bash commands gives the expected value in each column; any other command (`awk`, `nl`, plain `sed`) is in neither.

**Acceptance Scenarios**:

1. **Given** commands `sed -n 1,5p f`, `cat f`, `grep x f`, `find . -name y` and `awk '{print}' f`, **When** the report runs, **Then** `bash file reads/spawn` counts the first two, `bash searches/spawn` the next two, and the last is in neither.
2. **Given** a chained command (`cd dir && rtk grep x`), **When** counted, **Then** it counts once, by its first word after leading `cd <dir> &&` and `rtk ` prefixes, as today.
3. **Given** a type that never calls Bash, **When** the table is printed, **Then** both columns read 0, not `-`.
4. **Given** the default, `--all`, `--session` and `--compare-since` reports, **When** printed, **Then** each shows the two columns and no `bash reads/spawn` column.

---

### User Story 3 - Cost per task (Priority: P1)

The maintainer reads `cost/task` for the implementer next to `calls/task`, so the claim "cost no worse" can be read off the report before and after the change.

**Why this priority**: the judgment needs the same repeatable number before and after; calls and cost per spawn follow the size, cost per task does not.

**Independent Test**: a fixture with two implementer spawns listing 3 and 2 task IDs gives `cost/task` equal to their summed cost units over 5.

**Acceptance Scenarios**:

1. **Given** implementer spawns whose last `Tasks done:` lines list task IDs, **When** the report runs, **Then** `cost/task` is the cost units (same weights as the rest of the report) of those spawns over the tasks they list.
2. **Given** an implementer spawn with no task IDs (`n/a`, `none` or absent), **When** the report runs, **Then** it is left out of both `calls/task` and `cost/task`.
3. **Given** a spawn type other than the implementer, **When** the table is printed, **Then** its `cost/task` reads `-`.
4. **Given** the normal, `--session` and `--compare-since` views, **When** printed, **Then** each shows `cost/task` next to `calls/task`, and the `--compare-since` view gives a before / since / diff row for it and for the two new columns.

---

### User Story 4 - Documentation (Priority: P3)

The maintainer reads what the new columns mean in `docs/use/configure/measure-your-runs.md`, which no longer describes `bash reads/spawn`.

**Why this priority**: the figures are heuristics and their limits must be known to judge them.

**Independent Test**: the page describes `bash file reads/spawn`, `bash searches/spawn` and `cost/task` and has no `bash reads/spawn`.

**Acceptance Scenarios**:

1. **Given** the page, **When** read, **Then** it explains the two new Bash columns (which commands each counts, that other commands are in neither) and `cost/task` (implementer only, same gating as `calls/task`), and the old column's description is gone.

---

### Edge Cases

- An implementer spawn with no task IDs is left out of `calls/task` and `cost/task` alike.
- A run with no implementer spawn listing task IDs: `cost/task` is `-` with `--session` and left out of the median, as `calls/task`.
- A command in neither list (`awk`, `nl`, plain `sed`) is in neither Bash column.
- Heuristic false positives (`cat <<EOF > file`, `find … -exec`) count as before; accepted.
- Pilot: if the Reads sent next to a rewritten Bash call are refused, the fallback applies (every Bash call alone in its turn) before any follow-up issue is opened; if file reads are not down, the rule is reworked first.
- The planner, reviewers, tasker, specifier, bug assessor and shipper are not touched; a follow-up issue carries the rule to them after the pilot.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The implementer prompt MUST tell the agent to read files with Read (`offset`/`limit` for a part), never with `sed -n`, `cat`, `head` or `tail`, and to edit with Edit and Write, never with interpreter heredocs (`python3 -`), `cat >>` or `sed -i`.
- **FR-002**: The prompt MUST tell the agent to search with Grep and Glob when they are in its tool list, and otherwise with plain `grep` or `find` in Bash, one search per call.
- **FR-003**: The prompt MUST limit Bash to the project's checks, the scripts the agent is told to run (`step.sh`, the trail script) and git as the conventions name it (plain `git` otherwise), one command per call, and a Bash call MUST NOT share a turn with another Bash call; bug mode's step 2 MUST send its `slug` and `redact` trail calls one per turn, no longer together.
- **FR-004**: The prompt's "One turn" section MUST name the tools batched: Read, Edit and Write calls together freely, and at most one Bash call (a search, or `git status --short` in the first turn) next to Read calls.
- **FR-005**: The prompt MUST mark the one-Bash-call sharing as the pilot's hypothesis, in the rationale for whoever reworks it, and state the fallback (every Bash call alone in its turn, only Read, Edit and Write batched).
- **FR-006**: The "Write files with Write or Edit … worktree guard" paragraph MUST stay, with the new read and search rule next to it; rebase mode MUST be unchanged; the implementer's tool list and frontmatter MUST NOT change.
- **FR-007**: The rule MUST be written for any user of the package: it MUST NOT name an rtk command or an absolute binary path; git MUST be named as the git the conventions name (plain `git` otherwise), the wording the harness uses, so a project whose conventions require a path (as this repo's `/usr/bin/git`) keeps it.
- **FR-008**: `measure`'s Tool use table MUST replace `bash reads/spawn` with `bash file reads/spawn` (commands starting `cat`, `head`, `tail`, `sed -n`) and `bash searches/spawn` (commands starting `grep`, `rg`, `find`, `ls`, `wc`), with the same prefix stripping and once-per-chained-command rule as today; any other command MUST be in neither.
- **FR-009**: A type that never calls Bash MUST show 0 in both Bash columns, not `-`.
- **FR-010**: The table MUST gain `cost/task` next to `calls/task`: implementer only, `-` for other types, gated like `calls/task`; its numerator the cost units (same weights as the rest of the report) of the same filtered spawns that list task IDs, its denominator their tasks done.
- **FR-011**: An implementer spawn with no task IDs MUST be left out of both `calls/task` and `cost/task`; a run with no value for `cost/task` MUST show `-` with `--session` and be left out of its median.
- **FR-012**: The new and changed columns MUST appear in the normal, `--all`, `--session` and `--compare-since` views (the last with before / since / diff rows).
- **FR-013**: `docs/use/configure/measure-your-runs.md` MUST explain the new columns and drop `bash reads/spawn`.
- **FR-014**: `measure.py` MUST stay Python 3.11+, standard library only, read-only and offline; the new figures MUST hold only counts and flags, never command or result text.
- **FR-015**: `tests/measure` fixtures and expected outputs MUST cover the split columns and `cost/task`, including `--compare-since`, `--session`, a non-implementer type (`cost/task` reads `-`) and an implementer spawn with no task IDs; fixtures stay synthetic with `SECRET-` sentinels no output contains.
- **FR-016**: Nothing the coordinators or `step.sh` read changes: the implementer's report format and `step.sh` are untouched.

### Key Entities

- **Bash file read**: a Bash call whose command starts with `cat`, `head`, `tail` or `sed -n`.
- **Bash search**: a Bash call whose command starts with `grep`, `rg`, `find`, `ls` or `wc`.
- **Cost per task**: the cost units of an implementer run's task-listing spawns over the tasks they list, medianed across runs.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: `mise run lint`, `mise run test:apm` and `mise run test:measure` pass.
- **SC-002**: A fixture with mixed commands yields the expected `bash file reads/spawn` and `bash searches/spawn`, with `awk`, `nl` and plain `sed` in neither.
- **SC-003**: The two-spawn fixture (3 and 2 IDs) yields `cost/task` of its summed cost units over 5, `-` for a non-implementer type, and an ID-less spawn changes neither `calls/task` nor `cost/task`.
- **SC-004**: Before merge, `measure --all --since 2026-11-20` gives the baseline `cost/task` and Bash file reads/spawn for the implementer, recorded on #133.
- **SC-005**: Pilot, first 2 runs after merge: implementer Bash file reads per spawn clearly down, and the Reads sent next to a rewritten Bash call were not refused (else the fallback applies).
- **SC-006**: Judged on at least 5 finished runs after merge with an implementer spawn listing task IDs, against the baseline since 2026-11-20 (same selection): implementer Bash file reads/spawn down 75% or more (at most 2 is provisional, rechecked against the baseline recorded on #133), refused calls/spawn at most 0.55, median calls/task at most 4.6, median cost/task no more than baseline +5%; Bash searches/spawn reported, no target.

## Assumptions

- Out of scope: the planner, bug assessor, code and design reviewers, tasker, specifier and shipper (a follow-up sub-issue of #31 after the pilot); bringing Grep and Glob back through the `EMBEDDED_SEARCH_TOOLS` switch; changing the rtk hook, auto mode or the worktree guard; the implementer's report format, `step.sh` and the coordinators.
- Rejected: absolute-path search binaries; documenting `EMBEDDED_SEARCH_TOOLS`; leaving search alone; forbidding Bash search entirely; the rule in all read-heavy agents or a shared file now; `cost/spawn`; working cost out by hand at judging time; keeping "all Bash reads halved".
- Grep and Glob are absent from the implementer's tool list on the current Claude Code build (2.1.337), so Bash `grep`/`find` is the working search; the rule covers both cases (recommended: keep as written).
- Git is named as the conventions name it (plain `git` otherwise), not as a hardcoded `/usr/bin/git` nor a bare `git` (user's decision at the design gate): the conventions the coordinator passes carry the path a project requires, as this repo's do.
- A new docs page is not needed: the existing page is extended, so no new front matter or index row.
- A `feat` commit subject becomes a CHANGELOG entry, so it is written for users.

# Feature Specification: measure reports calls per task, refused calls and how agents use their tools

**Feature Branch**: `measure-tool-use`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Brief specs/briefs/measure-tool-use.md (issue #132): the measure report gains a Tool use table: calls per task, multi-tool share, Bash reads, and refused calls split by cause."

## Overview

Whoever tunes `/feat` and `/fix` (today the maintainer, working through epic #31) needs `mise run measure` to say whether a change to an agent made it cheaper, and why calls are spent. Calls per spawn follows story size more than behaviour, so a target on it passes or fails with the month's mix of features. The report gains a `Tool use` table that relates implementer calls to tasks done and shows refused calls and how agents use their tools. #133 and #31's implementer target are judged with these figures.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Implementer cost per task (Priority: P1)

The maintainer reads `calls/task` for the implementer: model calls divided by tasks done, independent of story size.

**Why this priority**: it is the figure #31's implementer target is set on.

**Independent Test**: run the report on a fixture run with two implementer spawns listing 3 and 2 task IDs over 10 and 5 calls; `calls/task` reads 3.

**Acceptance Scenarios**:

1. **Given** two implementer spawns whose last `Tasks done:` lines list 3 and 2 IDs over 10 and 5 calls, **When** the report runs, **Then** `calls/task` reads 3.
2. **Given** an additional spawn whose last `Tasks done:` is `n/a`, `none` or absent, **When** the report runs, **Then** `calls/task` is unchanged.
3. **Given** a run whose implementer spawns all say `Tasks done: n/a`, **When** run with `--session`, **Then** `calls/task` shows `-` and the run is left out of the median.
4. **Given** a spawn type other than the implementer, **When** the table is printed, **Then** its `calls/task` is empty.
5. **Given** a transcript with two `Tasks done:` lines (a report written twice), **When** counted, **Then** the last one is used.
6. **Given** an implementer spawn with no `Tasks done:` line of its own whose Edit `new_string` or Bash command holds a line starting `Tasks done:` (it edits a file that contains one), **When** counted, **Then** the spawn is left out of `calls/task`.
7. **Given** a `Tasks done:` value holding a token that is neither `T<n>` nor a range `T<a>–T<b>` (for example `T001a` or a trailing note), **When** counted, **Then** that token counts 0 and the well-formed tokens count as `step.sh` counts them.

---

### User Story 2 - Refused calls by cause (Priority: P1)

The maintainer sees how many tool calls per spawn never ran, split into `classifier`, `guard` and `other`, without counting commands that ran and failed.

**Why this priority**: #133 targets these refusals, and today agents' refusals are not counted.

**Independent Test**: on a one-spawn fixture with a classifier refusal, a worktree guard refusal, an unrecognised refusal and a command that exited 1, `--session` reads `classifier` 1, `guard` 1, `other` 1 and `refused/spawn` 3.

**Acceptance Scenarios**:

1. **Given** the one-spawn fixture above, **When** run with `--session`, **Then** `refused/spawn` is 3, split 1/1/1, and the failed command is not counted.
2. **Given** refusal text Claude Code words in a way not recognised, **When** counted, **Then** it falls to `other`, with no error.
3. **Given** a tool input error (an Edit whose `old_string` is not found, a Read of a missing file), **When** counted, **Then** it is a refusal under `other`.
4. **Given** refused results whose text holds a `SECRET-` sentinel, **When** any report is printed, **Then** no output contains it.

---

### User Story 3 - How agents call tools (Priority: P2)

The maintainer sees `multi-tool` (share of calls carrying two or more tool calls) and `bash reads/spawn` (Bash calls that could have been Read, Grep or Glob) per agent type.

**Why this priority**: it shows why calls are spent and is the measure for #133's move from Bash reads to dedicated tools.

**Independent Test**: a call with two tool calls and a call with one give `multi-tool` 50%; a fixture with known Bash commands gives the expected `bash reads/spawn`.

**Acceptance Scenarios**:

1. **Given** one call with two tool calls and one call with one, **When** the report runs, **Then** `multi-tool` is 50%.
2. **Given** a type whose calls carry no tool, **When** run with `--session`, **Then** its `multi-tool` shows `-`.
3. **Given** a type that never calls Bash, **When** the table is printed, **Then** `bash reads/spawn` is 0, not `-`.
4. **Given** commands `cd dir && rtk grep x`, `sed -n 1,5p f`, and `git status`, **When** counted, **Then** the first two are reads and the third is not; a chained command counts once, by its first word.

---

### User Story 4 - Compare before and since a date, and a single run (Priority: P2)

The maintainer judges a change with `--compare-since` and inspects one run with `--session`.

**Why this priority**: judging a change to an agent is the purpose of the feature.

**Independent Test**: `--compare-since` on fixtures with runs on both sides of the date prints a `Tool use` section in a golden output.

**Acceptance Scenarios**:

1. **Given** runs on both sides of the date, **When** run with `--compare-since`, **Then** a `Tool use` section follows the Agents section, with one block per agent type and one before / since / diff row per figure.
2. **Given** the default, `--all` and `--session` reports, **When** printed, **Then** each shows the `Tool use` table right under the Agents table.
3. **Given** `--session`, **When** printed, **Then** it shows that one run's own values.

---

### User Story 5 - Documentation (Priority: P3)

The maintainer reads what each column means in `docs/use/configure/measure-your-runs.md`.

**Why this priority**: the figures are heuristics and their limits must be known to judge them.

**Independent Test**: the page describes the table and each column, including what is and is not counted as refused.

**Acceptance Scenarios**:

1. **Given** the page, **When** read, **Then** it describes the `Tool use` table, each column, the Bash read heuristic and its accepted false positives, that tool input errors count as refusals under `other`, and that commands that ran and failed are not counted.

---

### Edge Cases

- A run with no implementer spawn whose `Tasks done:` lists IDs: `calls/task` is `-` with `--session` and left out of the median.
- A type none of whose calls carries a tool: `multi-tool` is `-` and left out of the median.
- `Tasks done:` is `n/a` (bug, fix and rebase modes), `none` or absent: spawn left out of `calls/task`.
- Heuristic false positives (`cat <<EOF > file`, `find … -exec`, `-delete`) count as reads; accepted.
- A command that ran and exited non-zero (failing test, `grep` with no match, zsh glob error) is not a refusal.
- A tool that refuses its input (Edit `old_string` not found, Read of a missing file, a Write before a Read) is a refusal under `other`: the call never ran.
- A `Tasks done:` line inside an Edit or Bash input (a file the implementer edits) is not the spawn's report line and is never read.
- The coordinator's existing "failed tool calls" row is unchanged.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The report MUST print a `Tool use` table right under the Agents table, one row per agent type, in the default, `--all`, `--compare-since` and `--session` reports.
- **FR-002**: The table MUST have the columns `calls/task`, `multi-tool`, `bash reads/spawn`, `refused/spawn`, `classifier`, `guard` and `other`.
- **FR-003**: Each figure MUST be computed per run (per-spawn columns as a mean over the run's spawns of that type) and reported as the median across runs.
- **FR-004**: `calls/task` MUST apply to the implementer only and be empty for other types.
- **FR-005**: `calls/task` for a run MUST be the model calls of the implementer spawns whose last `Tasks done:` line lists at least one task ID, divided by the number of IDs those lines list (a ratio of sums); spawns whose last `Tasks done:` is `n/a`, `none` or absent MUST be left out. IDs MUST be counted as `step.sh`'s `id_list` reads the line: the value split on commas and whitespace, a token `T<n>` counting 1 and a token `T<a>–T<b>` (or `-`) counting `b - a + 1` (0 when `b < a`); any other token (`none`, `T001a`, a word of a trailing note) counts 0.
- **FR-006**: The `Tasks done:` line read MUST be the last one in the spawn's own output: its text blocks, its Write `content` and its `SubagentHandback` `message`. Edit and Bash inputs, other tool inputs, tool results and the prompt MUST NOT be searched.
- **FR-007**: `multi-tool` MUST be the share of a spawn's model calls carrying two or more tool calls, of the calls carrying at least one.
- **FR-008**: A Bash read MUST be a command that, once leading `cd <dir> &&` and `rtk ` prefixes are dropped, starts with `grep`, `rg`, `sed -n`, `cat`, `head`, `tail`, `ls`, `find` or `wc`; a chained command counts once, by its first word. False positives are accepted, not filtered.
- **FR-009**: `refused/spawn` MUST count tool calls that never ran, and `classifier`, `guard` and `other` MUST split that count by cause: `classifier` for auto mode's classifier (no verdict, or denied), `guard` for the worktree isolation guard, `other` for any other refusal (a hook block, the user rejecting the call, a tool refusing its input).
- **FR-010**: A refusal MUST be recognised as a tool result marked as an error whose text, from its start, shows the call was not run; unrecognised refusal text MUST fall to `other`, never to an error. Tool input errors (an Edit whose `old_string` is not found, a Read of a missing file, a Write before a Read, and similar) MUST count as refusals under `other`: the call never ran. Commands that ran and exited non-zero MUST NOT be counted or reported in the table.
- **FR-011**: A run with no value for a figure MUST show `-` with `--session` and be left out of that figure's median; a type that never calls Bash MUST show 0 Bash reads, not `-`.
- **FR-012**: `--compare-since` MUST print a `Tool use` section after its Agents section: one block per agent type, one before / since / diff row per figure.
- **FR-013**: `--session` MUST show the one run's own values in the same table.
- **FR-014**: The new figures MUST hold only counts and flags (tools carried, Bash read or not, refused and its cause, task IDs counted); the command, result or report text a call is classified from MUST NOT be stored in them, and no result text is ever printed. (The raw records `parse_agent` already keeps until the first-request figures are computed are existing behaviour and stay as they are.)
- **FR-015**: `measure.py` MUST stay Python 3.11+, standard library only, read-only and offline (constitution principle V).
- **FR-016**: Fixtures MUST be synthetic (never a copied real transcript), with golden outputs for the new table and the `--compare-since` section, and every free-text fixture field MUST hold a `SECRET-` sentinel that no output contains.
- **FR-017**: `docs/use/configure/measure-your-runs.md` MUST describe the table and each column, and MUST say that tool input errors count as refusals under `other`.
- **FR-018**: The coordinator's "failed tool calls" row MUST be unchanged; the Agents table MUST gain no column.

### Key Entities

- **Spawn**: one agent run within a run; has a type, model calls, tool calls carried per call, refusals, and a last `Tasks done:` line.
- **Refusal**: a tool call that never ran, with a cause (`classifier`, `guard`, `other`).
- **Run**: a set of spawns; each figure is computed per run, then medianed across runs.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The two-spawn fixture (3 and 2 IDs over 10 and 5 calls) yields `calls/task` 3, and an added `n/a` spawn changes nothing.
- **SC-002**: The refusal fixture yields `classifier` 1, `guard` 1, `other` 1, `refused/spawn` 3 and does not count the exit-1 command.
- **SC-003**: A one-call-with-two-tools plus one-call-with-one fixture yields `multi-tool` 50%.
- **SC-004**: A run whose implementer spawns all say `Tasks done: n/a` shows `-` for `calls/task` with `--session`.
- **SC-005**: A golden `--compare-since` output holds the `Tool use` section with before / since / diff rows per type.
- **SC-006**: No output of any fixture run contains the `SECRET-` sentinel.
- **SC-007**: `mise run test:measure` and `mise run lint` pass.

## Assumptions

- Out of scope: commands that ran and exited non-zero; the "failed tool calls" row; calls per task for agents other than the implementer and for its bug, fix and rebase modes; `Not verified:` lists and review finding counts; setting #31's implementer target; changing any agent's behaviour (#133).
- Rejected: task counts from the `story.sh` list or from `tasks.md` ticks; counting tasks given; counting failed commands as refusals; new Agents columns or sub-lines; implementer-only figures; a mean of per-spawn ratios; counting `Tasks done: none` as zero.
- The refusal wording is matched on Claude Code's current wording, which can change between versions (recommended: keep as written).
- Tool input errors (Edit `old_string` not found, Read of a missing file, a Write before a Read, and similar) count as refusals under `other`, since the call never ran and is as wasted as a refused one; they make about 250 of `other` against about 2,000 classifier and guard refusals in the maintainer's transcripts (decided by the user at the design review, option (a)).
- A new docs page is not needed: the existing page is extended, so no new front matter or index row.

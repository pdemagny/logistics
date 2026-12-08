# Implementation Plan: The implementer reads with Read and edits with Edit/Write, and `measure` shows whether it paid off

**Branch**: `implementer-tool-reads` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/026-implementer-tool-reads/spec.md` (issue #133)

## Summary

Two independent changes. The implementer prompt gains one paragraph (read
with Read, edit with Edit and Write, search with Grep/Glob or one plain
`grep`/`find` per Bash call, Bash otherwise only for checks, the told
scripts and git as the conventions name it) and a rewritten "One turn"
that names the tools a turn batches, allows at most one Bash call next to
Reads, and writes that sharing as the pilot's hypothesis with its
fallback; bug mode's `slug` and `redact` calls stop sharing a turn. `measure.py` splits
its Bash classifier into file reads and searches (two columns replacing
`bash reads/spawn`) and adds `cost/task` for the implementer, computed
over the same task-listing spawns as `calls/task` with the report's cost
weights; the tool-use fixtures, every golden's Tool use table, the `docs`
test case and the docs page follow.

## Technical Context

**Language/Version**: Python 3.11+ (`measure.py`), bash (`tests/measure/run.sh`), Markdown (agent prompt, docs).

**Primary Dependencies**: none new; standard library only.

**Storage**: N/A; reads Claude Code transcripts read-only.

**Testing**: `mise run test:measure` (synthetic fixtures, golden outputs, `SECRET-` sentinel check, `docs` case), `mise run lint` (py_compile and 3.11 syntax of `measure.py`, shellcheck of `run.sh`, agent-prompt greps), `mise run test:apm`.

**Target Platform**: any machine with Claude Code and Python 3.11+.

**Project Type**: agent prompt plus a CLI script shipped with the `feat` skill.

**Performance Goals**: none new: one more `call_units` sum per implementer spawn per run; the classifier still scans one prefix per Bash call.

**Constraints**: `measure.py` read-only, offline, counts only (FR-014); the prompt names no rtk command and no absolute binary path (FR-007); the implementer's frontmatter, report format, rebase mode and `step.sh` untouched (FR-006, FR-016).

**Scale/Scope**: one prompt (two paragraphs and one phrase of bug mode), ~30 lines of `measure.py`, one fixture file, 13 goldens, `run.sh` comments and `docs` case, one docs section.

## Constitution Check

*GATE: checked before research and again after design.*

- **I. Thin coordinators**: not touched; the change is in an agent prompt
  and a script.
- **II. The user decides at gates**: not touched.
- **III. One source of truth**: no size data; the word lists live once in
  `measure.py` (`FILE_READ_WORDS`, `SEARCH_WORDS`), the cost weights are
  the report's own (`call_units`).
- **IV. Fixed report formats**: the implementer's report format and
  `step.sh` do not change (FR-016); `measure.py` still reads only the
  `Tasks done:` line it already reads.
- **V. Small and plain**: the prompt grows by one short paragraph and a
  few words in "One turn" (each line a rule the pilot measures); the
  script change stays in the one shipped Python script, standard library
  only, covered by its offline tests; the docs page is extended, not
  added.

Result: pass, before and after design.

## Design

### 1. `.apm/agents/feat-implementer.agent.md` (US1, FR-001 to FR-007, US1-8)

Text in [contracts/implementer-tool-rules.md](contracts/implementer-tool-rules.md).

- Rewrite the "One turn" paragraph (lines 43-51) in place: name the tools
  (Read, Edit, Write batched freely; at most one Bash call next to Read
  calls; never two Bash calls), the first turn's reads as Read calls with
  `git status --short` as its one Bash call, then the hypothesis and the
  fallback (research R2).
- Add one paragraph directly above "Write files with Write or Edit, never
  through the shell …" (lines 208-215), which stays as is (research R1):
  Read with `offset`/`limit`, never `cat`/`head`/`tail`/`sed -n`; Edit and
  Write, never `python3 -`, `cat >>`, `sed -i`; Grep and Glob when in the
  tool list, else plain `grep`/`find` in Bash, one search per call; Bash
  otherwise only for the checks, the told scripts (`step.sh`, the trail
  script) and git as the conventions name it (plain `git` otherwise), one
  command per call (research R3; the harness's wording, so a project's
  required path such as `/usr/bin/git` still applies).
- Bug mode step 2: "Then, in one turn, `slug …` and `redact …`" becomes
  one call per turn (FR-003, US1-8), the only place a mode batched two
  Bash calls; the rest of the step stays.
- Check, by reading, that "Fix and rebase mode: the first sentence only"
  still fits the longer first sentence (rebase mode: one git command per
  call, no Bash call beside batched Reads); contract, last check.
- Nothing else changes: frontmatter, rebase mode, fix mode, the rest of
  bug mode, the report section.

### 2. `.apm/skills/feat/scripts/measure.py` (US2, US3, FR-008 to FR-012, FR-014)

Model in [data-model.md](data-model.md), output in
[contracts/tool-use-output.md](contracts/tool-use-output.md).

- Constants (line 59-61): `READ_WORDS` becomes `FILE_READ_WORDS = ("cat",
  "head", "tail")` and `SEARCH_WORDS = ("grep", "rg", "find", "ls",
  "wc")`, the comment saying `sed -n` is a file read.
- `bash_read` (line 524) becomes `bash_kind(command)` returning
  `"file_read"`, `"search"` or `None` (research R4); same prefix loop.
- `parse_agent` (lines 600, 620, 640-641): `bash_file_reads` and
  `bash_searches` counters replace `bash_reads`.
- `cost_task(spawns, weights, missing)` next to `calls_task` (research
  R5); `run_figures` sets `"cost_task"` for `IMPLEMENTER` only (else
  `None`) and `"file_reads"`, `"searches"` (means over the run's spawns)
  in place of `"bash_reads"`.
- `TYPE_KEYS` (line 1095): add `cost_task`, replace `bash_reads` with
  `file_reads`, `searches`.
- `render_block` (lines 1182-1194): the header and row format of the
  contract; `cost/task` is `funits(x["cost_task"])` for the implementer and
  `-` for every other type (research R6).
- `render_compare` (lines 1331-1340): rows `cost/task` (`funits`) after
  `calls/task`, gated the same way (implementer only), and `bash file
  reads/spawn`, `bash searches/spawn` replacing `bash reads/spawn`.
- The module docstring stays true (it reads "the first words of a Bash
  command" and stores counts); no new import.

### 3. `tests/measure/` (FR-015, SC-002, SC-003)

- `fixtures/tool-use/app/sess-tool-1/subagents/agent-t13.jsonl`: five Bash
  calls (`cat`, `find`, `awk`, `nl`, plain `sed`), one per model call,
  each with its `tool_result`, inserted before the `Tasks done: n/a` text;
  same usage and model as the other calls, every free-text field a
  `SECRET-` string, timestamps kept increasing (research R7).
- `expected/tool-use.txt`, `tool-use-na.txt`, `tool-use-report.txt`,
  `tool-use-compare.txt`: the values in the contract.
- The full goldens (`report`, `compare`, `compare-empty`, `project`,
  `all`, `session`, `weights`, `weights-prices`, `left-out`): regenerate
  by running the case and checking that only Tool use lines differ
  (quickstart step 2), never by editing other lines.
- `run.sh`: update the tool-use case comments (the two columns per spawn,
  cost/task 540 and its derivation, t13's commands); the `docs` case's
  column list becomes `calls/task`, `cost/task`, `multi-tool`, `bash file
  reads/spawn`, `bash searches/spawn`, `refused/spawn`, `classifier`,
  `guard`, `other`, plus a check that the page has no `` `bash
  reads/spawn` `` (FR-013).

### 4. `docs/use/configure/measure-your-runs.md` (US4, FR-013)

In the Tool use list (line 147 on): add `cost/task` after `calls/task`
(implementer only, `-` for other types; the cost units of the same spawns
`calls/task` counts, over the same task IDs; same weights as `cost
units`); replace the `bash reads/spawn` item with `bash file reads/spawn`
(`cat`, `head`, `tail`, `sed -n`) and `bash searches/spawn` (`grep`,
`rg`, `find`, `ls`, `wc`), keeping the prefix, chained-command,
false-positive and "shows 0" sentences once for both, and saying any other
command is in neither. Front matter and the folder table unchanged.

### Order and commits (for the tasker)

1. `measure.py` + fixture + goldens + `run.sh` + docs page: one commit,
   `feat(measure): …` (the `docs` case ties the page to the columns).
2. The prompt: one commit, `feat(agents): …`.
The two are independent; either may go first. CHANGELOG subjects are
written for users.

### Out of the code (manual, quickstart steps 4-5)

The baseline (SC-004) is a `measure --all --since 2026-11-20` run on the
maintainer's transcripts, recorded on #133 before merge; the pilot and
judgment (SC-005, SC-006) come after merge. No task writes them.

## Project Structure

### Documentation (this feature)

```text
specs/026-implementer-tool-reads/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── tool-use-output.md
│   └── implementer-tool-rules.md
└── tasks.md             # next phase
```

### Source Code (repository root)

```text
.apm/agents/feat-implementer.agent.md
.apm/skills/feat/scripts/measure.py
tests/measure/run.sh
tests/measure/fixtures/tool-use/app/sess-tool-1/subagents/agent-t13.jsonl
tests/measure/expected/*.txt            # tool-use* and the full goldens
docs/use/configure/measure-your-runs.md
```

**Structure Decision**: existing files only; no new script, page or
fixture session.

## Complexity Tracking

None: no constitution violation.

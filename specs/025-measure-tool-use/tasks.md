# Tasks: measure reports calls per task, refused calls and how agents use their tools

**Input**: `specs/025-measure-tool-use/` (plan.md, spec.md, research.md, data-model.md, contracts/tool-use-output.md, quickstart.md)

**Tests**: requested by the spec (FR-016, SC-007): synthetic fixtures with golden outputs and a `SECRET-` sentinel check, in `tests/measure/`.

**Paths**: `M` = `.apm/skills/feat/scripts/measure.py`, `R` = `tests/measure/run.sh`, `F` = `tests/measure/fixtures/tool-use/app/`, `E` = `tests/measure/expected/`, `D` = `docs/use/configure/measure-your-runs.md`.

Goldens are written from the arithmetic in quickstart.md and contracts/tool-use-output.md, never copied from the script's output.

## Phase 1: Setup

- [x] T001 Add to `R` a helper that installs `tests/measure/fixtures/tool-use/` under `$work/tool-use/projects` (read-only, like `fixtures/edge`), runs a case with `CLAUDE_CONFIG_DIR=$work/tool-use`, fails on `SECRET-` or a traceback, extracts the `Tool use` table or section (title line to next blank line or end) and diffs it plus `exit <code>` against `E/<case>.txt`; keep `shellcheck` clean

## Phase 2: Foundational (blocks all stories)

- [x] T002 In `M` add `IMPLEMENTER = "feat-implementer"`, `READ_WORDS`, the refusal prefix tuples (research R1) and update the module docstring (reads an error result's start, a Bash command's first words and the `Tasks done:` line, stores only counts)
- [x] T003 In `M` extend `run_figures` with the seven per-type keys of data-model.md (`calls_task` implementer only, `multi`, `bash_reads`, `refused`, `classifier`, `guard`, `other`) and `aggregate` so they join the medianed tuple (None dropped, FR-003, FR-011)
- [x] T004 In `M` extend `render_block` to print the `Tool use` table right under the Agents rows per contracts/tool-use-output.md (header widths, `fnum`/`fpct`, blank `calls/task` cell for non-implementers, `-` rules) (FR-001, FR-002, FR-018)
- [x] T005 In `M` extend `render_compare` with the `Tool use` section after Agents (one block per type, before / since / diff rows, `calls/task` under the implementer only) (FR-012)

**Checkpoint**: the table prints with zero values on existing fixtures.

## Phase 3: User Story 1 - Implementer cost per task (P1) MVP

**Goal**: `calls/task` = implementer calls / task IDs done.

**Independent Test**: sess-tool-1 `--session` reads `calls/task` 3; sess-tool-2 reads `-`.

- [x] T006 [US1] In `M` add `task_count(text)` (last `^Tasks done:` match, `id_list` token rules, unknown tokens 0, None when no line) and wire it in `parse_agent` over text blocks, Write `content` and SubagentHandback `message` only, setting `tasks` (FR-005, FR-006)
- [x] T007 [P] [US1] Create synthetic implementer A to D transcripts and metas for sess-tool-1 under `F` (subagents/), per quickstart.md: last-wins `Tasks done:`, Edit `new_string` line never read, `T005a` and note count 0, `n/a`, `none`; every free-text field holds `SECRET-`
- [x] T008 [P] [US1] Create the sess-tool-1 main transcript with `feat-shipper` and the sess-tool-2 main transcript, plus implementer E and F transcripts and metas under `F` (E `n/a`; F Edit and Bash inputs holding `Tasks done:`, no own line)
- [x] T009 [US1] Add case `tool-use-na` (`--session sess-tool-2`, SC-004) to `R` and write `E/tool-use-na.txt`

## Phase 4: User Story 2 - Refused calls by cause (P1)

**Goal**: `refused/spawn` split into `classifier`, `guard`, `other`.

**Independent Test**: the reviewer spawn of sess-tool-1 gives 1/1/1 and 3 refused; the exit-1 command is not counted.

- [x] T010 [US2] In `M` add `refusal(block)` (first 200 characters, strip whitespace, `<tool_use_error>`, `Error: `; `Exit code` is None; classifier and guard prefixes; else `other`) and wire it in `parse_agent` on `is_error` tool results into `refused` (FR-009, FR-010)
- [x] T011 [P] [US2] Create the `feat-code-reviewer` transcript and meta for sess-tool-1 under `F` (classifier no-verdict, guard in `<tool_use_error>`, `Exit code 1`, Read tool input error), and the sess-tool-2 reviewer (classifier denial), all texts with `SECRET-`
- [x] T012 [US2] Add case `tool-use` (`--session sess-tool-1`, SC-001 to SC-003, SC-006) to `R` with arithmetic comments and write `E/tool-use.txt`

## Phase 5: User Story 3 - How agents call tools (P2)

**Goal**: `multi-tool` and `bash reads/spawn` per type.

**Independent Test**: planner `multi-tool` 50%, `bash reads/spawn` 0; shipper `multi-tool` `-`.

- [x] T013 [US3] In `M` add `bash_read(command)` (drop `cd <dir> &&` and `rtk ` prefixes in a loop; first word in `READ_WORDS` or `sed -n`) and count Bash reads and calls carrying tools in `parse_agent` (FR-007, FR-008)
- [x] T014 [P] [US3] Create the `feat-planner` (Read+Grep, Read, text) transcript and meta for sess-tool-1 under `F`; the Bash read cases (`cd SECRET-d && rtk grep`, `sed -n 1,5p`, `git status`) are in implementer A (T007) and are checked by the `tool-use` golden (T012, which also needs T014)

## Phase 6: User Story 4 - Compare and single run (P2)

**Goal**: default, `--all`, `--compare-since` and `--session` all show the table or section.

**Independent Test**: golden `--compare-since` holds the `Tool use` section.

- [x] T015 [US4] Add cases `tool-use-report` (default, from `app`) and `tool-use-compare` (`--compare-since` between the two runs, SC-005) to `R` and write `E/tool-use-report.txt` and `E/tool-use-compare.txt`
- [x] T016 [P] [US4] Update the nine existing goldens `E/{report,all,compare,compare-empty,project,session,weights,weights-prices,left-out}.txt` with the table or section for their existing fixtures (no refusals, no reads, `calls/task` `-`, `multi-tool` 0% or `-`)

## Phase 7: User Story 5 - Documentation (P3)

**Goal**: the page explains each column and the heuristic's limits.

**Independent Test**: the `docs` case passes.

- [x] T017 [US5] In `D` add the **Tool use** paragraph after Agents (each column, ratio of sums, own-report rule, range counting, Bash read rule and accepted false positives, three causes, tool input errors count under `other`, exit-non-zero not counted, `-` meaning), a mention in Comparing and a Limits note on refusal wording (FR-017)
- [x] T018 [US5] Extend the `docs` case in `R` to check `D` names the seven columns and says tool input errors count under `other`

## Phase 8: Polish

- [x] T019 Run `mise run test:measure`, `mise run lint` and `mise run test:apm`; fix failures (SC-006, SC-007, FR-015); check by reading the diff of `M` that the new agent keys hold only counts and no command, result or report text (FR-014)
- [x] T020 Run `mise run measure -- --session <a real /feat run id>` and confirm `Tool use` shows under Agents with no traceback (quickstart.md)

## Dependencies

- T001, T002 first; T003 to T005 depend on T002 and are sequential (same file `M`).
- US1 to US3 depend on Phase 2; T006, T010, T013 touch `M` (do in order); fixtures T007, T008, T011, T014 are independent files and run in parallel with `M` tasks.
- Cases T009, T012 need their fixtures and parser tasks; T015 needs T008, T011, T014; T016 needs T003 to T005.
- T017 and T018 independent of `M` work; Polish last.

## Parallel example

T007, T008, T011, T014 and T017 (different files) can run together.

## Implementation strategy

MVP is Phase 1 and 2 plus US1 (T001 to T009): `calls/task` readable and tested. Then US2, US3, US4, US5 in order, each independently verified by its golden.

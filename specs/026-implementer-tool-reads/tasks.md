# Tasks: The implementer reads with Read and edits with Edit/Write, and `measure` shows whether it paid off

**Input**: Design documents from `specs/026-implementer-tool-reads/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: The spec asks for fixtures and goldens (FR-015); they are tasks below, in the story they judge. All paths are relative to the worktree root.

**Commits** (plan.md, "Order and commits"): US2, US3, US4 and their fixture and goldens go in one `feat(measure): …` commit; US1 in one `feat(agents): …` commit. The two are independent. Commit subjects are written for users (CHANGELOG).

## Phase 1: Setup

- [x] T001 Run `mise run test:measure` and `mise run lint` on the untouched tree to confirm a green baseline before editing (`mise.toml`)

## Phase 2: Foundational

None: the two changes (prompt, `measure.py`) share no prerequisite.

## Phase 3: User Story 1 - The implementer reads and edits with dedicated tools (Priority: P1) MVP

**Goal**: `feat-implementer.agent.md` states the read, edit, search and batching rules (FR-001 to FR-007).

**Independent Test**: read the prompt against `contracts/implementer-tool-rules.md`; `mise run lint` and `mise run test:apm` pass; `grep -n rtk` on the file prints nothing.

- [x] T002 [US1] Rewrite the "One turn" paragraph (lines 43-51) of `.apm/agents/feat-implementer.agent.md` per `contracts/implementer-tool-rules.md` and plan.md design 1: name the batched tools (Read, Edit, Write freely; at most one Bash call next to Read calls; never two Bash calls), first-turn reads as Read calls with `git status --short` as its one Bash call, then the pilot's hypothesis in the rationale for whoever reworks it and its fallback (FR-004, FR-005)
- [x] T003 [US1] In `.apm/agents/feat-implementer.agent.md`, add one paragraph directly above the "Write files with Write or Edit, never through the shell …" paragraph (lines 208-215, left as is): Read with `offset`/`limit` never `cat`/`head`/`tail`/`sed -n`; Edit and Write never `python3 -`, `cat >>`, `sed -i`; Grep and Glob when in the tool list, else plain `grep`/`find` in Bash, one search per call; Bash otherwise only for checks, the told scripts (`step.sh`, the trail script) and git as the conventions name it (plain `git` otherwise), one command per call; no rtk command, no absolute binary path (FR-001, FR-002, FR-003, FR-006, FR-007)
- [x] T004 [US1] In `.apm/agents/feat-implementer.agent.md` bug mode step 2, change "Then, in one turn, `slug …` and `redact …`" so the two trail calls go one per turn; leave the rest of the step (FR-003)
- [x] T005 [US1] Check by reading that "Fix and rebase mode: the first sentence only" still fits the longer "One turn" first sentence, that rebase mode and the frontmatter are unchanged, and that `git diff .apm/agents/feat-implementer.agent.md` shows only the two paragraphs and step 2's phrase (FR-006, US1 scenario 8; quickstart 3)

**Checkpoint**: the prompt carries every rule; US1 is deliverable alone.

## Phase 4: User Story 2 - Bash file reads and searches are counted apart (Priority: P1)

**Goal**: Tool use table shows `bash file reads/spawn` and `bash searches/spawn` in place of `bash reads/spawn` (FR-008, FR-009, FR-012).

**Independent Test**: the t13 fixture gives the expected value per column with `awk`, `nl` and plain `sed` in neither.

- [x] T006 [US2] In `.apm/skills/feat/scripts/measure.py`, replace `READ_WORDS` (lines 59-61) with `FILE_READ_WORDS = ("cat", "head", "tail")` and `SEARCH_WORDS = ("grep", "rg", "find", "ls", "wc")` (comment: `sed -n` is a file read); replace `bash_read` (line 524) with `bash_kind(command)` returning `"file_read"`, `"search"` or `None`, same prefix loop, per data-model.md "Agent"
- [x] T007 [US2] In `.apm/skills/feat/scripts/measure.py` `parse_agent` (lines 600, 620, 640-641), replace the `bash_reads` counter with `bash_file_reads` and `bash_searches` (counts only, FR-014); in `run_figures` replace `"bash_reads"` with `"file_reads"` and `"searches"` (means over the run's spawns of the type, 0 when none calls Bash; data-model.md "Type figures"); in `TYPE_KEYS` (line 1095) replace `bash_reads` with `file_reads`, `searches`
- [x] T008 [US2] In `.apm/skills/feat/scripts/measure.py` `render_block` (lines 1182-1194) and `render_compare` (lines 1331-1340), print `bash file reads/spawn` and `bash searches/spawn` in place of `bash reads/spawn` as in `contracts/tool-use-output.md`, showing 0 (not `-`) for a type that never calls Bash (FR-009)
- [x] T009 [US2] Add five Bash calls (`cat`, `find`, `awk`, `nl`, plain `sed`), one per model call, each with its `tool_result`, to `tests/measure/fixtures/tool-use/app/sess-tool-1/subagents/agent-t13.jsonl` before the `Tasks done: n/a` text; same usage and model as the other calls, free text all `SECRET-` strings, timestamps increasing (plan.md design 3, research R7; FR-015)

**Checkpoint**: classification and rendering done; goldens regenerated in T015.

## Phase 5: User Story 3 - Cost per task (Priority: P1)

**Goal**: `cost/task` for the implementer next to `calls/task` in the normal, `--session` and `--compare-since` views (FR-010, FR-011, FR-012).

**Independent Test**: the two-spawn fixture (3 and 2 task IDs) gives the summed cost units over 5; non-implementer types read `-`; an ID-less spawn changes neither `calls/task` nor `cost/task`.

- [x] T010 [US3] In `.apm/skills/feat/scripts/measure.py`, add `cost_task(spawns, weights, missing)` next to `calls_task`: sum of `call_units` over the calls of implementer spawns that list at least one task ID, over their summed task count, `None` when there is none (research R5; data-model.md `cost_task`); in `run_figures` set `"cost_task"` for `IMPLEMENTER` only (else `None`); add `cost_task` to `TYPE_KEYS` (line 1095) after `calls_task`
- [x] T011 [US3] In `.apm/skills/feat/scripts/measure.py` `render_block`, print a `cost/task` column next to `calls/task` using `funits(x["cost_task"])` for the implementer and `-` for other types (research R6); in `render_compare` add a `cost/task` row (`funits`) after `calls/task`, gated the same way, with before / since / diff; `--session` shows `-` when the run has no value (FR-011)
- [x] T012 [US3] Confirm the fixtures under `tests/measure/fixtures/tool-use/` already hold the two task-listing implementer spawns (3 and 2 task IDs, per the `tests/measure/run.sh` comment at line 608) and the ID-less spawn (t13, `Tasks done: n/a`); the cost/task 540 expectation goes in the goldens at T015 (FR-015, SC-003)

**Checkpoint**: both columns and `cost/task` render in every view.

## Phase 6: User Story 4 - Documentation (Priority: P3)

**Goal**: the docs page explains the new columns and drops `bash reads/spawn` (FR-013).

**Independent Test**: the `docs` case of `tests/measure/run.sh` passes with the new column list and the absence check.

- [x] T013 [US4] In `docs/use/configure/measure-your-runs.md` Tool use list (line 147 on): add `cost/task` after `calls/task` (implementer only, `-` for other types, cost units of the same spawns `calls/task` counts over the same task IDs, same weights as `cost units`); replace the `bash reads/spawn` item with `bash file reads/spawn` (`cat`, `head`, `tail`, `sed -n`) and `bash searches/spawn` (`grep`, `rg`, `find`, `ls`, `wc`), keep the prefix, chained-command, false-positive and "shows 0" sentences once for both, say any other command is in neither; front matter and folder table unchanged
- [x] T014 [US4] In `tests/measure/run.sh`, update the tool-use case comments (two columns per spawn, `cost/task` 540 and its derivation, t13's commands) and the `docs` case: column list becomes `calls/task`, `cost/task`, `multi-tool`, `bash file reads/spawn`, `bash searches/spawn`, `refused/spawn`, `classifier`, `guard`, `other`, plus a check that the page has no `` `bash reads/spawn` `` (FR-013, FR-015); keep shellcheck clean

## Phase 7: Goldens and Polish

- [x] T015 Regenerate by running each case, never by editing other lines, the goldens in `tests/measure/expected/`: `tool-use.txt`, `tool-use-na.txt`, `tool-use-report.txt`, `tool-use-compare.txt` (values per `contracts/tool-use-output.md`), then `report.txt`, `compare.txt`, `compare-empty.txt`, `project.txt`, `all.txt`, `session.txt`, `weights.txt`, `weights-prices.txt`, `left-out.txt`; check `git diff -U0 tests/measure/expected` shows only Tool use headers and rows changed in the full goldens (quickstart 2; SC-002, SC-003, FR-015). Depends on T006-T012, T014
- [x] T016 Run `mise run lint`, `mise run test:apm` and `mise run test:measure`; all pass, the `SECRET-` sentinel check included, `measure.py` still stdlib-only 3.11 (SC-001, FR-014). Depends on all above
- [x] T017 Run `grep -n rtk .apm/agents/feat-implementer.agent.md` (no match) and confirm `step.sh`, the implementer's report format and frontmatter are untouched with `/usr/bin/git diff --stat` (FR-007, FR-016)

The SC-004 baseline, the pilot and the judgment (SC-005, SC-006) are manual steps of quickstart.md 4-5, not tasks.

## Dependencies and Execution Order

- Phase 1 first. No Foundational phase.
- US1 (T002-T005) is independent of US2-US4; same file, so sequential.
- US2 and US3 edit `measure.py` and share `TYPE_KEYS`, `run_figures` and both renderers: do US2 then US3, sequentially.
- US4 (T013) can run in parallel with US2/US3; T014 follows T013 and the column names of T008/T011.
- T015 needs T006-T012 and T014; T016 and T017 close.

### Parallel opportunities

- [P] is not used: tasks touching different files are few and share column names that must agree. Safe parallel pairs if wanted: US1 (T002-T005) with US2 (T006-T009); T013 with T010-T011.

## Implementation Strategy

### MVP first

US1 alone (T001-T005) is the change itself and the MVP; stop and validate with `mise run lint` and `mise run test:apm`. US2-US4 only judge it and are delivered as the second commit. Then T015-T017 and the manual baseline (quickstart 4) before merge.

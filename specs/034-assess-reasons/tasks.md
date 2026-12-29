# Tasks: `/fix`'s assessment stops only for a real decision

**Input**: `specs/034-assess-reasons/` (spec.md, plan.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: required by SC-005. Each story ends with its offline tests and leaves its suites and `mise run lint` passing.

**Organization**: by user story, built in order, one implementer each. Short names below: `step.sh`, `state.sh`, `tracker.sh` are in `.apm/skills/feat/scripts/`.

**Shell**: Bash 3.2, no jq, no Python, shellcheck clean. `.apm/skills/feat/references/harness.md` stays unchanged.

## Phase 1: Setup

None: no new project, dependency or file in `.apm/`.

## Phase 2: Foundational

None: US1 holds the shared parsing that US2 to US4 build on.

## Phase 3: User Story 1 - A run with nothing to decide goes straight to the fix (Priority: P1) MVP

**Goal**: the assessor reports assumptions, only real decisions stop by default, and a passed assessment records and delivers what was decided.

**Independent Test**: quickstart.md step 2, rows from "medium, several remediations" to "no `Assumptions:`", and the `Gates:` values row.

- [x] T001 [US1] In `.apm/skills/feat/scripts/step.sh`, `schema assess` and `validate`: make `Preferred remediation` required and add the required list `Assumptions`, with the forms of data-model.md `Report items.Assumption` and `Report items.Preferred remediation` and the refusals of contracts/gates.md, Report fields (research.md R1) (FR-002, FR-004)
- [x] T002 [US1] In `.apm/skills/feat/scripts/step.sh`, add `assess_read`: from the parsed report set the questions with their recommended answers (data-model.md `Report items.Open question`, research.md R2), the assumptions, the remediation, the behaviour change (`Report items.Behaviour change`) and the entries of data-model.md `Entries.Kind`, identical items counted once
- [x] T003 [US1] In `.apm/skills/feat/scripts/step.sh`, add `ASSESS_REASONS` and accept `fix.1.<key>[.<size>]` tokens in `canon_gates` (data-model.md, Tokens of `- Gates:`; `fix.1` only, after the size tokens, in order)
- [x] T004 [US1] In `.apm/skills/feat/scripts/step.sh`, rewrite the reasons of `assess_reasons` as the table of contracts/gates.md, Reasons: new `assess_key` helper for the four keys, `reason_cell` with an optional proposed size, medium stops only when its `size` cell is written `hard`, never configurable reasons read no cell, only `size` sets `SOFTENED` (research.md R3, R4) (FR-005, FR-006, FR-007, FR-012, FR-013)
- [x] T005 [US1] In `.apm/skills/feat/scripts/step.sh`, on a passed assessment: add `assess_out` (contracts/gates.md, Output lines, both columns; research.md R14) and print the soft lines, log the `1 notes — assessment` entry with `notes_log` before the soft line, which ends with `assumptions: <n>` (data-model.md, Log lines); `notes_hidden` takes the security test from the report (research.md R13) (FR-011, FR-017, FR-021)
- [x] T006 [US1] In `.apm/skills/feat/scripts/step.sh`, make `fix_lists` read the `note: assumption:` and `note: question:` sub-lines of the `1 notes — assessment` entry (data-model.md, What the implementer gets) and `next_fix` list `assumptions` after `answers` when there is one (FR-016)
- [x] T007 [P] [US1] In `.apm/agents/feat-bug-assessor.agent.md`, apply contracts/prompts.md's section for it: the **Questions and assumptions** rule, the two fields in the format block, the shorter digest, reformat mode; leave the `Last step` paragraph as is (FR-001, FR-002, FR-003, FR-004)
- [x] T008 [P] [US1] In `.apm/skills/feat/references/tdd.md`, make a refused deletion of a reproduction test an `Assumptions:` item for the assessor (research.md R16)
- [x] T009 [P] [US1] In `.apm/agents/feat-implementer.agent.md`, name the `assumptions` list and add contracts/prompts.md's bug-mode rules (assumptions and answers as data, questions in neither list, precedence, `remediation → <which>`) and its deviation rule (FR-016)
- [x] T010 [P] [US1] In `.apm/skills/fix/SKILL.md`, update phase 1's **Soft** line with the assumption count and phase 2's sentence on what the `inputs:` file carries (contracts/prompts.md, `fix/SKILL.md`) (FR-011, FR-022)
- [x] T011 [US1] In `tests/step/`, give every `fixtures/agents/bug-assessor/assess-*.md` and `today-layout.md` the two fields, add `fixtures/agents/bug-assessor/assess-assumptions.md`, and in `run.sh` cover the US1 rows of quickstart.md step 2: each key at its default and flipped, `question=soft` without a recommendation, `remediations=soft` with none recommended, the refused forms, and a loop over each never configurable reason with all five keys `soft`; update `fix1_reason` (the `remediation:` line), the untagged-records check (`1 notes — assessment: <n>`) and the goldens in `expected/` that the new defaults change (SC-001, SC-002, SC-005)

**Checkpoint**: `mise run test:step` and `mise run lint` pass; a run with nothing to decide reaches phase 2 with its assumptions.

## Phase 4: User Story 2 - A gate shows everything, and "ok" or a correction reaches the implementer (Priority: P1)

**Goal**: a hard gate shows all that was decided or asked, and the answer reaches every later implementer spawn.

**Independent Test**: quickstart.md step 2, rows from "a hard gate for another reason" to "`security bug:`", except the three `back to 1` redaction rows.

- [x] T012 [US2] In `.apm/skills/feat/scripts/step.sh`, on a hard assessment call `assess_out` for the Hard column, log `note shown:` for each entry with `shown_log` after the gate line, teach `shown_override` `1 Assess`, and make `show_gate` print the record's lines again on `resume` (FR-008, FR-018)
- [x] T013 [US2] In `.apm/skills/feat/scripts/step.sh`, add `assess_answers`, run by `do_answer` before anything is logged for `approved` at `fix:1`: match `question:` arguments (data-model.md, Matching a `question:` argument; research.md R7), take each unanswered recommendation, and return the `refused:` verdicts of contracts/gates.md, Answers, an unparsable assessment included (research.md R8, R9) (FR-009, FR-010)
- [x] T014 [US2] In `.apm/skills/feat/scripts/step.sh`, make `apply_answer`/`fix_args_lines` log the kept assumptions and the answers after `passed:` as `1 Assess — assumption:` and `— answer:` lines (research.md R6), and `fix_lists` empty both lists at each `passed:` line and read the new lines (data-model.md, What the implementer gets) (FR-016)
- [x] T015 [US2] In `.apm/skills/feat/scripts/step.sh`, for a security bug: log only the counts line, write `reports/1-answers.in.md` with `state.sh inputs`, log every quoted user word of that gate as `(security bug: text not logged)`, and read the lists back in one checked helper that ends in the two `step: error:` messages (data-model.md, The private file; research.md R10, R11) (FR-021, FR-028)
- [x] T016 [US2] In `.apm/skills/feat/scripts/step.sh`, make `spawn_fixes` call `fix_lists` in `/fix` and list `answers` and `assumptions` after `apply` and `failures`, each only when it has an item, through the same private-file helper; `spawn_row` prints `security bug: yes|no` on every bug-mode spawn, with TDD on or off (research.md R15) (FR-016)
- [x] T017 [P] [US2] In `.apm/agents/feat-implementer.agent.md`, add the security-bug naming rule by position and the plain-words rule otherwise, the `security bug:` key on every bug-mode block, and the fix-mode rule that a finding contradicting an answer or assumption is reported `<id> → reverted (contradicts answer <n>)` or `(contradicts assumption <n>)` (contracts/prompts.md) (FR-016, FR-021)
- [x] T018 [P] [US2] In `.apm/skills/fix/SKILL.md`, apply contracts/prompts.md to phase 1's **Hard** block (lines shown and where, reasons, answer forms, "ok", corrections, the security-bug Log rule) and to phase 4's sentence on the review fixes' `inputs:` file (FR-008, FR-009, FR-010, FR-022)
- [x] T019 [US2] In `tests/step/run.sh` (fixtures and `expected/` beside it), cover the US2 rows of quickstart.md step 2: the gate output and `resume`, "ok" with answers and corrections, the refusals, the overridden soft gate, `back to 1|2|3` and the retry, the security bug's counts and private file with each damaged form, the review fixes' lists, the `reverted (contradicts …)` report and `security bug:` with TDD off (SC-004, SC-005)

**Checkpoint**: `mise run test:step` and `mise run lint` pass.

## Phase 5: User Story 3 - The PR lists what was decided without asking (Priority: P2)

**Goal**: the PR body lists what no gate showed since the latest "back to 1", and a security bug publishes no such text.

**Independent Test**: quickstart.md step 3, and the three `back to 1` redaction rows and the "poses as an answer" row of step 2.

- [x] T020 [US3] In `.apm/skills/feat/scripts/state.sh`, extend `passed_notes` as contracts/gates.md, `state.sh review-summary`: print phase 1 entries as ``- assessment — <kind>: `<text>` `` (data-model.md `Entries.Kind`), and before the latest `back to 1` skip phase 1 entries and subtract nothing for a `1 Assess` gate's `note shown:` lines (research.md R5) (FR-017, FR-018, FR-019, FR-020)
- [x] T021 [US3] In `.apm/skills/feat/scripts/state.sh`, extend `cmd_redact_notes` to every line listed in contracts/gates.md, `state.sh redact-notes`, keeping each line's head, idempotent (research.md R12) (FR-021, FR-026)
- [x] T022 [P] [US3] In `.apm/agents/feat-shipper.agent.md`, fix mode `Summary:`: with `Security bug: yes`, give the deviations as a count with no assumption or answer text (research.md R15) (FR-021)
- [x] T023 [P] [US3] In `.apm/skills/fix/SKILL.md`, add the **Gate commands** bullet warning at every hard gate of phases 2 to 5 on a security bug, and move phase 4's "logged as typed" sentence there, leaving its other bullet in phase 4 (FR-027)
- [x] T024 [US3] In `tests/state/run.sh`, cover quickstart.md step 3's `review-summary` cases and `redact-notes` lines, existing goldens unchanged (SC-003, SC-004, SC-005)
- [x] T025 [US3] In `tests/step/run.sh`, cover a new assessment making the bug a security one after texts and user words were logged (gates still read, lists still cut at `back to 1`) and an assumption that poses as an answer line (quickstart.md step 2) (FR-026, SC-004)

**Checkpoint**: `mise run test:state`, `mise run test:step` and `mise run lint` pass.

## Phase 6: User Story 4 - A project sets which reasons stop (Priority: P2)

**Goal**: `.logistics.yml` takes the four new keys under `gates: fix: assess:`, setup shows them, and the state file holds them.

**Independent Test**: quickstart.md step 1, and `state.sh init` with the token forms of contracts/config.md.

- [x] T026 [US4] In `.apm/skills/feat/scripts/tracker.sh`, add `ASSESS_REASONS` to `phase_reasons`, `gate_reason` and `cmd_gates`, with the three refusal messages, token order (data-model.md, Tokens of `- Gates:`) and shown values of contracts/config.md (FR-012, FR-014, FR-015)
- [x] T027 [US4] In `.apm/skills/feat/scripts/state.sh`, add `ASSESS_REASONS` and accept its tokens in `canon_gates` on `fix.1` only, the same rule as `step.sh`'s (contracts/config.md, The copies of the names) (FR-022)
- [x] T028 [P] [US4] In `tests/tracker/run.sh`, cover each key in every accepted value and place, each refusal, and unchanged output for the existing fixtures (quickstart.md step 1) (FR-014, SC-005)
- [x] T029 [P] [US4] In `tests/state/run.sh`, cover `init` accepting and refusing the token forms, and in `tests/preflight/run.sh` (goldens in `tests/preflight/expected/`) the `gates shown:` line holding `assess.behaviour-change=soft` and `question` under `feat.plan` stopping setup with its line (FR-015, SC-005)

**Checkpoint**: `mise run test:tracker`, `mise run test:state`, `mise run test:preflight` and `mise run lint` pass.

## Phase 7: Polish

**Purpose**: docs (contracts/prompts.md, Docs; `docs/develop/contributing/writing-docs.md`) and the full check. `docs/use/` names no agent, script, Log label or phase number.

- [x] T030 [P] In `docs/use/configure/gates.md`, document the `assess` row, the five keys with their defaults, `size: { medium: hard }` to restore the old stop, `/fix`'s never configurable list, the refusals and when a repository may set a new key (FR-023)
- [x] T031 [P] In `docs/use/run/fix-a-bug.md` and `docs/use/run/answer-a-gate.md`, describe what stops the assessment, assumptions, what the gate shows, "ok", corrections, naming another remediation and the PR list (FR-023)
- [x] T032 [P] In `docs/develop/workflow/fix.md`, update phase 1's row and gate, "Why these choices", what "back to 1" drops, what the review fixes get and the security bug's later warnings (FR-023)
- [x] T033 [P] In `docs/develop/workflow/_index.md` (outside the generated marker blocks), update the gates example, reasons list, refusals, the `fix` `assess` row and "In the Log" (FR-023)
- [x] T034 [P] In `docs/develop/workflow/state-file.md`, document the new Log lines, the "back to 1" rule, the security forms, `redact-notes`, `reports/1-answers.in.md`, the `fix.1.<key>` tokens and `security bug:` (FR-023)
- [x] T035 Run quickstart.md step 4: `mise run lint`, `mise run test:apm`, every `mise run test:*`, `mise run docs` with no `WARN`, `git diff --stat docs/img` empty; `CHANGELOG.md`, `README.md` and versions untouched (FR-024, SC-005)
- [x] T036 Check the branch's commit messages against `specs/034-assess-reasons/plan.md`, Order: a `feat` subject tells users that a medium size no longer stops `/fix` after the assessment, and no message holds `Closes #163` (PR body only) or a co-author line (FR-025)

## Dependencies & Execution Order

- US1, then US2, US3, US4, then Polish. US2 needs US1's `assess_read` and entries; US3 needs the lines US1 and US2 log; US4 needs only US1's token form.
- Within a story, `step.sh`, `state.sh` and `tracker.sh` tasks run in order (same file); `[P]` tasks touch other files and nothing unfinished; the tests come last.

## Parallel Examples

- US1: T007, T008, T009, T010 alongside T001–T006.
- US2: T017 and T018 alongside T012–T016.
- US3: T022 and T023 alongside T020 and T021.
- US4: T028 and T029 after T026 and T027.
- Polish: T030–T034.

## Implementation Strategy

MVP is US1 (T001–T011): the stops that asked nothing are gone and the assumptions reach the implementer. US2 to US4 follow; the release needs all four, since US1 alone removes stops without the gate display, the PR list or the settings.

# Tasks: Design problems are notes or blockers, and only blockers stop the run

**Input**: Design documents from `specs/031-design-notes-blockers/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: requested (SC-005): every acceptance scenario a script decides gets an offline test, in its story's phase.

**Organization**: grouped by user story. Paths are from the repository root. Scripts stay Bash 3.2, no jq, no Python, shellcheck clean.

## Phase 1: Setup

None: no new dependency, file layout or tool (plan.md, Project Structure).

## Phase 2: Foundational

None: the report format is User Story 1's own change and moves with its readers (constitution IV).

---

## Phase 3: User Story 1 - A blocker always stops the run (Priority: P1) MVP

**Goal**: a `blocks:` line stops the run at once, after a story and after review fixes, and an unlabelled line is reformatted.

**Independent Test**: `mise run test:step` with story and review-fix reports holding `blocks:` lines, with passing and failing checks.

- [X] T001 [US1] In `.apm/skills/feat/scripts/step.sh`, make `schema implementer` give `Design problems` type `L` in story and fix mode (bug and rebase mode unchanged) and add `problems_want`, called by `validate`, which refuses items with the fixed words of `contracts/gates.md`, Report field (`data-model.md` `Design problem.label`, `Design problem.text`; research.md R1, R2)
- [X] T002 [US1] In `.apm/skills/feat/scripts/step.sh`, add `problems_read <phase> <source>`: the report's blockers, the failed-guard flag and its distinct notes, the source taken from the report's key (`data-model.md` `Design problem.failed guard`, `Source.Phase`, `Source.Source`)
- [X] T003 [US1] In `.apm/skills/feat/scripts/step.sh` `dec_feat_6`, replace both `pget 'Design problems'` reads with `problems_read`: reasons and order as in `contracts/gates.md`, Story boundary (blocker first; no retry with a blocker; `guard failed` only with TDD on, research.md R3)
- [X] T004 [US1] In `.apm/skills/feat/scripts/step.sh` `dec_fixes`, add the reason `design problem` for any blocker, in both skills, and skip `/feat`'s retry then, as in `contracts/gates.md`, Review-fix boundary (research.md R11)
- [X] T005 [US1] In `.apm/skills/feat/scripts/step.sh`, print one `design problem: blocks: <text>` line per blocker at rank 17 (`contracts/gates.md`, Output lines) and make `show_gate` print the record's `design problem:` lines again on `resume` (research.md R8)
- [X] T006 [P] [US1] Update `.apm/agents/feat-implementer.agent.md` as `contracts/prompts.md`, `feat-implementer.agent.md`, says: the **Design problems** paragraph, `blocks:` in steps 1 and 3, **TDD** and the report file paragraph, the reformat rule and the format block; leave the `Last step` paragraph byte for byte
- [X] T007 [P] [US1] Label each story and review-fix `Design problems:` case in `.apm/skills/feat/references/tdd.md` as in `contracts/prompts.md`, `references/tdd.md`; bug-mode cases stay unlabelled
- [X] T008 [P] [US1] In `.apm/skills/feat/references/harness.md`, add the showing of `design problem:` lines and the reason `design problem` bullet of `contracts/prompts.md`, `references/harness.md` (recommended answers, the blocker passed as data to the agent that redoes the work); use no word `mise run lint` bans there
- [X] T009 [P] [US1] In `.apm/skills/feat/SKILL.md` phases 6 and 7, apply the blocker rules of `contracts/prompts.md`, `/feat` `SKILL.md` (no fresh implementer on a design problem; `changed`, `back to 5`, `back to 3`; `blocks: guard failed:` items; hard stop after review fixes)
- [X] T010 [P] [US1] In `.apm/skills/fix/SKILL.md` phase 4, apply `contracts/prompts.md`, `/fix` `SKILL.md`: `back to 2` or `back to 1` on `design problem`; on a security bug, no note or blocker text in a Log line the coordinator writes, and the warning before asking that the answer is logged as typed (FR-028); leave phase 2 unchanged
- [X] T011 [US1] Move `tests/step/fixtures/agents/implementer/story-design.md` and `story-guard-failed.md` to the list form, and update the existing `Design problems:` cases and goldens in `tests/step/run.sh` and `tests/step/expected/` (the two cases plan.md, Testing, says change on purpose now stop at once)
- [X] T012 [US1] Add the blocker cases of quickstart.md step 2 to `tests/step/run.sh` (with fixture `tests/step/fixtures/agents/implementer/fix-blocks.md` and goldens): story and review-fix blockers with passing and failing checks, missing `Not verified:` line, guard beside another blocker (TDD on and off), unlabelled and refused items (one `reformat`, then `unparsable:`), resume of a blocker gate, bug mode unlabelled as today

**Checkpoint**: every blocker stops; a report with only notes no longer stops.

---

## Phase 4: User Story 2 - A story with only notes goes on (Priority: P1)

**Goal**: notes are counted and logged, never stop by default, and survive the automatic retry.

**Independent Test**: a story report with only notes and passing checks goes on, shows the count and logs each note.

- [X] T013 [US2] In `.apm/skills/feat/scripts/step.sh`, add `live_notes` (the Log walk of `data-model.md`, Live notes of a source: the spec's notes that count, FR-017) and have `problems_read` set the live notes: earlier ones first, then the report's new ones, identical text once (`data-model.md` `Design problem.text`)
- [X] T014 [US2] In `.apm/skills/feat/scripts/step.sh`, on a verdict that goes on (automatic retry included) in `dec_feat_6` and `dec_fixes`, log the `- [x] <N> notes — <source>: <n>` entry with its `note:` sub-lines after the who-line and before the soft or retry line (`data-model.md`, Log lines; research.md R4)
- [X] T015 [US2] In `.apm/skills/feat/scripts/step.sh`, print `design notes: <n>` and one `design problem: note: <text>` line per live note, after the blockers, on soft and hard verdicts (`contracts/gates.md`, Output lines)
- [X] T016 [P] [US2] In `.apm/skills/feat/references/harness.md`, add the `design notes: <n>` rule, amend the **Override** bullet itself so a `design problem: note:` line is never a reason to override, and say the scripts list passed notes in the PR body (`contracts/prompts.md`, `references/harness.md`)
- [X] T017 [P] [US2] In `.apm/skills/feat/SKILL.md` phases 6 and 7, add the per-story soft line, the story named on the phase's soft line and `review fixes: <n> design notes` (`contracts/prompts.md`, `/feat` `SKILL.md`)
- [X] T018 [P] [US2] In `.apm/skills/fix/SKILL.md` phase 4, add the line `review fixes: <n> design notes` when the review fixes go on with notes
- [X] T019 [US2] Add the note cases of quickstart.md step 2 to `tests/step/run.sh`, with fixtures `tests/step/fixtures/agents/implementer/story-notes.md` and `fix-notes.md` and goldens: notes go on and are logged, notes with failing checks retry and both attempts' notes count once, review-fix notes soft, a note reading `answer: approved (user: "x")` leaves the gate as it is

**Checkpoint**: US1 and US2 together are the minimum useful change.

---

## Phase 5: User Story 3 - The PR lists the notes nobody was asked about (Priority: P2)

**Goal**: passed notes appear under **Decided without asking** as inert text; shown notes do not; a `/fix` security bug publishes source and count only.

**Independent Test**: `mise run test:state` and `test:step` on state files with passed, shown, repeated and redacted notes.

- [X] T020 [US3] In `.apm/skills/feat/scripts/step.sh`, log one `    - note shown: <text>` per live note under a hard gate line, after `known red:`, also when this report did not parse (`data-model.md`, Log lines; research.md R5)
- [X] T021 [US3] In `.apm/skills/feat/scripts/step.sh` `do_answer`, on an answer to an overridden soft gate of phase 6 or `7-fixes` (and `/fix` `4-fixes`), log `note shown:` for that source's live notes before the `answer:` line (`contracts/gates.md`, Log; research.md R10)
- [X] T022 [US3] In `.apm/skills/feat/scripts/step.sh`, when the skill is `/fix` and `security_bug` holds, write the count-only notes entry and the `notes shown: <n>` sub-line instead of any text (`data-model.md`, Log lines; research.md R7)
- [X] T023 [US3] Add `redact-notes <state file>` to `.apm/skills/feat/scripts/state.sh` (header comment and usage string included) as in `contracts/gates.md`, `state.sh redact-notes`, writing `(security bug: text removed)`
- [X] T024 [US3] In `.apm/skills/feat/scripts/step.sh` `dec_fix_1`, when the parsed report's risk area names security or is missing, have `commit` run `state.sh redact-notes` before its own Log lines (research.md R12)
- [X] T025 [US3] In `.apm/skills/feat/scripts/state.sh` `review-summary`, list the passed notes (`data-model.md`, Notes that passed) after the decisions in the one `**Decided without asking**` group, each text as a code span, also when code review was skipped, and skip `note:`, `note shown:` and `notes shown:` lines in the finding reader (`contracts/gates.md`, `state.sh review-summary`; research.md R13)
- [X] T026 [P] [US3] Add to `tests/step/run.sh` the record cases of quickstart.md step 2: large run with notes (`note shown:`, no entry), overridden soft retry answered, security bug and missing risk area (count only), `back to 1` then a security assessment (texts removed) and a `data` one (kept)
- [X] T027 [P] [US3] Add to `tests/state/run.sh` the `review-summary` and `redact-notes` cases of quickstart.md step 3; existing goldens stay unchanged

**Checkpoint**: every note is either shown at a gate or listed in the PR.

---

## Phase 6: User Story 4 - A project stops on notes when it wants to (Priority: P3)

**Goal**: `design-note` under `gates.feat.implement` makes a story with notes stop.

**Independent Test**: parse accepted and refused configurations; run the story boundary with notes per value and size.

- [X] T028 [P] [US4] In `.apm/skills/feat/scripts/tracker.sh` (`phase_reasons`, `gate_reason`, `cmd_gates`), accept `design-note` under `gates.feat.implement` only, with the refusals and output of `contracts/config.md` (`data-model.md` `design-note cell.v`)
- [X] T029 [P] [US4] In `.apm/skills/feat/scripts/state.sh` `canon_gates`, accept the `feat.6.design-note[.<size>]` tokens as in `contracts/config.md`, Canonical tokens (`data-model.md` `design-note cell.v`)
- [X] T030 [US4] In `.apm/skills/feat/scripts/step.sh`, accept the same tokens in `canon_gates`, give `reason_cell` its optional phase, and add `US<n>: design-note: hard` in `dec_feat_6` when there is a live note, the cell is `hard` and the verdict is not the retry (`contracts/gates.md`, Story boundary; `data-model.md` `design-note cell.v`; research.md R9)
- [X] T031 [P] [US4] In `.apm/skills/feat/SKILL.md` phase 6, say `US<n>: design-note: hard` is a story gate like `US<n>: large`, recommending `approved` unless a note is wrong
- [X] T032 [P] [US4] Add the setting cases of quickstart.md step 1 to `tests/tracker/run.sh`: accepted block and flow forms, a refusal under each other `/feat` phase and each `/fix` phase, other keys under `implement` still refused
- [X] T033 [P] [US4] Add to `tests/preflight/run.sh`, through the real `tracker.sh`, `gates shown:` holding `implement.design-note=hard` and one refusal with its line
- [X] T034 [P] [US4] Add to `tests/state/run.sh` the `init` cases of quickstart.md step 3: `feat.6.design-note=hard` accepted; misplaced, misordered and doubled forms refused
- [X] T035 [P] [US4] Add to `tests/step/run.sh` the `design-note` cases of quickstart.md step 2: `hard` with a note from a first attempt only, after `changed`, `large` cell on large and small, `soft` with a blocker, review-fix notes under `hard`

**Checkpoint**: all four stories work.

---

## Phase 7: Polish & Cross-Cutting Concerns

- [X] T036 [P] Document `design-note` in `docs/use/configure/gates.md` (`contracts/prompts.md`, Docs)
- [X] T037 [P] Update `docs/use/configure/write-tests-first.md` (a guard that does not hold is a `blocks:` line) and `docs/use/run/answer-a-gate.md` (answering a blocker; notes are in the PR)
- [X] T038 [P] Update the phase 6 row, the `implement` gate row and the Log line in `docs/develop/workflow/_index.md`, outside the `sizes-start`/`sizes-end` blocks
- [X] T039 [P] Update `docs/develop/workflow/feat-phases.md` (phases 6 and 7), `docs/develop/workflow/fix.md` (review fixes) and `docs/develop/workflow/state-file.md` (new Log lines and the token), as in `contracts/prompts.md`, Docs
- [X] T040 Run `mise run lint`, `mise run test:apm` and every `mise run test:*` suite of quickstart.md step 4, then `grep -rn "design problem" docs .apm` to check that no page or skill says any design problem stops the run; no commit message names #162 (`Closes #162` goes in the PR body only, FR-026)

---

## Dependencies & Execution Order

- US1 (T001-T012) first: T001, T002, then T003-T005 in order (all `step.sh`); T006-T010 are independent of each other; T011 then T012.
- US2 (T013-T019) needs US1.
- US3 (T020-T027) needs US2.
- US4 (T028-T035) needs US2; independent of US3 in behaviour, but shares `step.sh`, `state.sh` and the test files, so run it after.
- Polish (T036-T040) needs all stories; T040 last.

## Parallel Examples

- US1: T006, T007, T008, T009, T010 (five prompt files).
- US2: T016, T017, T018.
- US3: T026, T027.
- US4: T028 with T029; then T031-T035.
- Polish: T036-T039.

## Implementation Strategy

MVP: User Story 1 (T001-T012). It is not shipped alone: notes then pass with no record, so US2 and US3 ship in the same PR. Then US4, then docs and the full checks. Commit subjects start `feat`, written for users; `Closes #162` goes only in the PR body.

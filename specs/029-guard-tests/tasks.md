# Tasks: Guard tests, a TDD result for tests of behaviour that already holds

**Input**: Design documents from `specs/029-guard-tests/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/step.md, contracts/prompts-and-docs.md, quickstart.md

**Tests**: the `tests/step` cases listed in contracts/step.md. This run has no `TDD:` field: each `step.sh` change ends with `mise run test:step` green.

**Rules for every task**: `step.sh` stays Bash 3.2, no jq, no Python, shellcheck clean; `tdd.md` and agent wording is at least as short as contracts/prompts-and-docs.md; goldens are regenerated with `UPDATE=1 bash tests/step/run.sh`, and only `tests/step/expected/tdd-*` files may change (FR-018).

No setup or foundational phase: nothing is added to the layout, and each story builds on files that exist.

## Phase 3: User Story 1 - A guard test is planned, reported and accepted without a question (Priority: P1) MVP

**Goal**: the tasker marks a `(guard)` task, the implementer reports `guard`, and the run records it without a Not verified item.

**Independent Test**: the `story-guard` case logs `not verified: none` and the sub-line `test first: passed first 1, guard 2`; malformed and misplaced `guard` items ask for a reformat.

- [X] T001 [US1] In `.apm/skills/feat/scripts/step.sh`, make `red_run` accept `<test> → guard (<why>)` and reject the malformed forms, and make `red_runs_want <mode>` (mode passed by `validate`) reject a `guard` item outside `story` mode, as contracts/step.md says (research.md R3; update the comment above `RR_RE`); add to `tests/step/run.sh` the reformat cases: guard with no why, `guard ()`, `red: guard`, `red: guard (<why>)`, an item matching both forms, and a guard in `/feat` review fixes, `/fix` 2 and `/fix` 4 review fixes (US1.9, US1.10, FR-009)
- [X] T002 [US1] In one change in `.apm/skills/feat/scripts/step.sh`: `log_who` counts `passed first` and `guard` items into the count sub-line, `who_items` reads that sub-line and the old count line into two counts and leaves both out of `NV`, `not_verified_lists` sums them (passed first into `TF_PF`, guards into a new total) and drops its own old-line parsing, `latest_who` drops its old-line arm; update their comments (data-model.md "Count sub-line"; contracts/step.md; research.md R1, R2). In the same task, update the existing TDD cases in `tests/step/run.sh` and the `tests/step/expected/tdd-*` goldens, with `tdd_on` in the feat 8 and `/fix` 5 cases that log red-run lines without a `- TDD:` field (FR-010, FR-016, FR-017)
- [X] T003 [US1] Add `tests/step/fixtures/agents/implementer/story-guard.md` (every check passes, `Not verified: none`, one `red`, two `guard`, one `passed first` item) and in `tests/step/run.sh` the cases `story-guard` (accepted, `not verified: none`, one count sub-line, 0 not verified), `/fix` 3 with an old line in the Log (not in the tester's inputs) and feat 6 last story with an old line under US1 (left out of the phase's `not verified` total), per contracts/step.md "New cases"
- [X] T004 [US1] In `.apm/skills/feat/references/tdd.md` *Tasker*, add the guard rules of contracts/prompts-and-docs.md "Tasker": the `(guard)` task line and when not to mark, guard tasks first in their story, the exception to the "never after a code task" rule, no guard task for a pure refactor (FR-001 to FR-004)
- [X] T005 [US1] In `.apm/skills/feat/references/tdd.md` *Implementer*, add the guard-holds rules of contracts/prompts-and-docs.md "Implementer": four forms, "before the story's code", who may report `guard`, run guard tasks first and tick them when green, never touch a mark, a marked test that needs the story's symbol is `passed first (needs <symbol>)` or a failed guard, only `not run` items become Not verified items, the "red on purpose" rules do not cover a guard (FR-002, FR-005, FR-006, FR-010, FR-021, FR-022)
- [X] T006 [P] [US1] In the TDD paragraph of `.apm/agents/feat-tasker.agent.md`, say that a `(guard)` task comes first in its story and is the one test task allowed after the code it checks (contracts/prompts-and-docs.md "Agents")
- [X] T007 [P] [US1] In `.apm/agents/feat-implementer.agent.md`: the TDD paragraph (a marked test that holds is `guard`, never set or change a mark yourself), the digest (only `not run` red-run items, research.md R7), the field rules (`passed first` and `guard` only counted, `guard` only in story mode) and the `Red runs (tdd)` format line with the four forms; keep the **Last step** paragraph unchanged (contracts/prompts-and-docs.md "Agents")

**Checkpoint**: `mise run test:step` passes; a guard is accepted and counted.

---

## Phase 4: User Story 2 - A guard that does not hold stops the run (Priority: P1)

**Goal**: a `guard failed:` entry makes the story's gate hard, before any retry.

**Independent Test**: a `story-guard-failed` report gates hard with every check passing and with a failing check, and no retry is logged.

- [X] T008 [US2] In `dec_feat_6` of `.apm/skills/feat/scripts/step.sh`, look for `guard failed:` in `Design problems:` (TDD on only) before the missing-line, failing-checks and pass chain, with the reasons and retry behaviour of the table in contracts/step.md "dec_feat_6" (research.md R4, R5; FR-011)
- [X] T009 [US2] Add `tests/step/fixtures/agents/implementer/story-guard-failed.md` (every check passes, one `red` item, its `guard failed:` entry) and in `tests/step/run.sh` the cases of contracts/step.md "New cases": checks pass, a failing check (no `retry 1 of 1` line, no spawn), after the story's retry, two failed guards plus another design problem, another design problem with a failing check (soft retry), and `guard failed:` with TDD off (soft retry); goldens under `tests/step/expected/tdd-*`
- [X] T010 [US2] In `.apm/skills/feat/references/tdd.md` *Implementer*, add the guard-fails rules: fix a mistake in the test and run again; else `red: <the failure seen>` plus `guard failed: <test> — <behaviour that did not hold>` on the one `Design problems:` line (joined by `; `, before other problems); leave the test as written and its task unticked, write no code only to make it pass, finish the other tasks; after a `changed` answer, apply the user's decision to the test and its task line, removing the mark when the user says it is wrong (FR-007, FR-008, FR-024; research.md R6)
- [X] T011 [US2] In `.apm/agents/feat-implementer.agent.md`, add to the TDD paragraph that a marked test that does not hold is `red:` plus `guard failed:` on `Design problems:`, and show `guard failed: <test> — <behaviour that did not hold>` as an alternative on the format block's `Design problems:` line
- [X] T012 [P] [US2] In `.apm/skills/feat/SKILL.md` phase 6, add the failed guard to the hard reasons as contracts/prompts-and-docs.md "`/feat`'s SKILL.md" says: show each `guard failed:` entry, recommend `changed` (or `back to 5` or `back to 3`), and say what `approved` leads to (FR-023, FR-024)

**Checkpoint**: `mise run test:step` passes; no failed guard goes past phase 6 unseen.

---

## Phase 5: User Story 3 - Passed-first tests no longer stop the run at code review (Priority: P1)

**Goal**: lens 7a never asks the user about a test that passed first or has no red run.

**Independent Test**: the *Code reviewer* part of `tdd.md` holds no `user` recommendation and covers a marked guard, an unmarked `guard`, a `passed first` test and a test with no red run (US3.1 to US3.5).

- [X] T013 [US3] Rewrite the *Code reviewer* part of `.apm/skills/feat/references/tdd.md` as contracts/prompts-and-docs.md "Code reviewer" says: read `<feature dir>/tasks.md` for the marks (`/fix` has none), `guard` marked and pinning a real spec behaviour gives no finding, else `passed first`; `passed first` or no red run is `judgement` in `Standards (7a)` with `<test>` in the title, rec `apply` or `skip (<why>)`, never `user`, the test kept (FR-012, FR-013; research.md R8)
- [X] T014 [P] [US3] In `.apm/agents/feat-code-reviewer.agent.md`, update the 7a parenthesis: a new behaviour with no test, a new test that passed first or has no red run (never `user` for the last two), and the guards' marks

**Checkpoint**: the code review gate is never hard only because a test passed first.

---

## Phase 6: User Story 4 - The PR says how many tests were guards or passed first (Priority: P2)

**Goal**: the shipper receives the three counts on the `test-first:` key.

**Independent Test**: a feat 8 case over a Log with `not run` items, count sub-lines and one old line shows the three sums.

- [X] T015 [US4] In `test_first_key` of `.apm/skills/feat/scripts/step.sh`, add `, <g> guard(s)` and drop the key only when all three counts are 0 (data-model.md "Test-first counts"; update its comment); in the same task, give every asserted `test-first:` value in `tests/step/run.sh` and the `tests/step/expected/tdd-*` goldens the guard count (FR-014)
- [X] T016 [US4] Add to `tests/step/run.sh` the feat 8 cases of contracts/step.md "New cases": stories and review fixes with new sub-lines, `not run` items and one old line (the three sums, no count line in the shipper's inputs), and only guards (`0 red runs not run, 0 tests passed first, <g> guards`, no inputs file)
- [X] T017 [P] [US4] In `.apm/agents/feat-shipper.agent.md`, say that the `test-first:` key counts the red runs not run, the tests that passed first and the guards, still one line as given with no list under it (FR-015; US4.4 and US4.5 need no other change: the code review section already names each `skip` finding)

**Checkpoint**: `mise run test:step` passes.

---

## Phase 7: User Story 5 - The rules and docs describe the same four forms (Priority: P3)

**Goal**: users and maintainers read the same four forms and rules everywhere.

**Independent Test**: the quickstart.md "The same four forms everywhere" check.

Each page follows `docs/develop/contributing/writing-docs.md` and says what its row in the contracts/prompts-and-docs.md "Docs" table lists (FR-020).

- [X] T018 [P] [US5] Update `docs/use/configure/write-tests-first.md` for users: what a guard is and what they will see per phase, the `Test first:` line, no `step.sh` detail
- [X] T019 [P] [US5] Update the phase 6 TDD paragraph of `docs/develop/workflow/feat-phases.md`
- [X] T020 [P] [US5] Update the TDD paragraph of `docs/develop/workflow/fix.md`
- [X] T021 [P] [US5] In `docs/develop/workflow/_index.md`, add the failed guard to `feat.6`'s always-hard column and the phase 6 gate cell, and say in the TDD paragraph that only `not run` red runs show as Not verified items; leave every `sizes-start`/`sizes-end` block alone
- [X] T022 [P] [US5] Add the count sub-line and what it is for to `docs/develop/workflow/state-file.md`

---

## Phase 8: Polish & Cross-Cutting Concerns

- [X] T023 Run `mise run lint`, `mise run test:step` and `mise run test:apm`, then the checks of `specs/029-guard-tests/quickstart.md` (only `tdd-*` goldens changed, no `user` recommendation left in the *Code reviewer* part of `.apm/skills/feat/references/tdd.md`, `grep -rln 'passed first' .apm docs` pages agree with data-model.md); fix what fails (SC-001 to SC-006, FR-019)

---

## Dependencies & Execution Order

- US1 first: T001 → T002 → T003 → T004 → T005, then T006 and T007.
- US2 after US1: T008 → T009; T010 after T005; T011 after T007; T012 any time after T008.
- US3 after T005 (same file, `tdd.md`): T013 → T014.
- US4 after T002: T015 → T016; T017 any time after T015.
- US5 after US1 to US4, so the pages describe the final behaviour.
- T023 last.
- All `step.sh` and `tests/step/run.sh` tasks run one after the other (same files), as do all `tdd.md` tasks.

## Parallel Opportunities

- US1: T006 and T007 (two agent files).
- US2: T012 beside T010 and T011.
- US3: T014 beside T013.
- US4: T017 beside T016.
- US5: T018 to T022 (five pages).

```text
Task: T018 docs/use/configure/write-tests-first.md
Task: T019 docs/develop/workflow/feat-phases.md
Task: T020 docs/develop/workflow/fix.md
```

## Implementation Strategy

- MVP: US1 (T001 to T007), a guard planned, reported and accepted.
- US1 is not released alone: US2 is what stops a failed guard from going on behind a `red` result, and everything ships in one PR (FR-019).
- Then US3, US4, US5 and the final checks.

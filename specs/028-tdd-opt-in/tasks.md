# Tasks: Opt-in test-driven development for /feat and /fix

**Input**: Design documents from `specs/028-tdd-opt-in/` (plan.md, spec.md, research.md, data-model.md, contracts/setup.md, contracts/spawns-and-reports.md, contracts/tdd-rules.md, quickstart.md)

**Prerequisites**: plan.md, spec.md

**Tests**: Requested by the spec (FR-019, SC-001 to SC-008): offline tests and goldens under `tests/`. Within each story the test task comes first, written from the spec and contracts before its code, and seen failing (this repo keeps `tdd:` off for itself, so the order is a habit here, not a rule). Existing goldens never change; only added files.

**Organization**: grouped by user story. `step.sh`, `tests/step/run.sh` and the agent prompts are edited by several stories, so those tasks run in story order (never `[P]` against each other). Paths are relative to the worktree root. Bash 3.2, no jq, no Python, shellcheck clean (FR-019). Never edit `sizes.tsv`, `sizes.json` or CHANGELOG.

## Format: `[ID] [P?] [Story] Description`

## Phase 1: Setup

- [X] T001 Run `mise run lint`, `mise run test:tracker`, `test:state`, `test:preflight`, `test:step` and `test:apm` on the clean checkout to record the green baseline (no file change)

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: the rules file and the state reading that every story hands to agents.

- [X] T002 [P] Write `.apm/skills/feat/references/tdd.md` per contracts/tdd-rules.md: title line, *All agents*, *Tasker*, *Implementer* (red-run forms, `<file>::<name>` test form, red test vs rules 1-3, review fixes, bug mode with the checked delete), *Bug assessor* (re-assess/invalid delete, security withholding, in-place run, appended `## Reproduction test`), *Code reviewer* (lens 7a, `standard: tdd rules`) and the MIT credit line; about 90-130 lines, own words condensed from `~/.claude/skills/test-driven-development/SKILL.md`
- [X] T003 In `tests/step/run.sh` add the scratch `references/tdd.md` stub beside the `humanize.md` one and the helpers `tdd_on` (adds `- TDD: CI=1 mise run test-fast` to the fixture state file), `tdd_gone`, `tdd_back` (contracts/spawns-and-reports.md, tests/step/run.sh)
- [X] T004 In `.apm/skills/feat/scripts/step.sh` add `F_TDD=''` reset in `read_state`, the `'- TDD: '*)` arm, and the `tdd_rules` / `tdd_keys` functions (missing file is `step: error: tdd is on and the TDD rules are missing: <path>`); no spawn wiring yet (data-model.md "State file field", contracts/spawns-and-reports.md)

**Checkpoint**: `mise run test:step` still green; nothing calls the new functions.

---

## Phase 3: User Story 1 - A project turns TDD on or leaves it off (Priority: P1) MVP

**Goal**: setup reads, validates and records the `tdd:` block; off changes nothing.

**Independent Test**: run the tracker, state and preflight tests with the new fixtures (no block, off, on with/without command, unknown command, no `enabled`, `CI=1` prefix) and check the state file line.

### Tests for User Story 1

- [X] T005 [P] [US1] Add the `tdd` helper and the cases of contracts/setup.md to `tests/tracker/run.sh` (no block, on, OFF/Off/"off", missing command, missing/empty/`yes` enabled, `tdd: on`, unknown key, outside `tdd:`, duplicate, `check` with a `tdd:` block, extra argument usage); see them fail
- [X] T006 [P] [US1] Add the `init: TDD field` cases to `tests/state/run.sh` (line position with and without Humanize, empty refused, `set … TDD x` refused, control character refused); see them fail
- [X] T007 [P] [US1] In `tests/preflight/run.sh` make the stub `tracker.sh` answer `tdd` (`tdd-args`, `tdd-stdin`, `tdd-line` default `tracker: tdd off`, `tdd-exit`) and add the cases of contracts/setup.md for brief, issue and symptom (off, on with resolving stub never run, `CI=1 FOO=bar` prefix, only `VAR=value` words, unresolved first word, the real tracker's three messages with the `origin/main:.logistics.yml: ` prefix, resume and rebase never call `tdd`); see them fail

### Implementation for User Story 1

- [X] T008 [US1] In `.apm/skills/feat/scripts/tracker.sh` add the `tdd` section to `parse_config` (empty values allowed for `enabled` and `command`, `has_tdd`), `cmd_tdd`, the `tdd)` arm before the repo lookup, header comment and `USAGE` (contracts/setup.md; data-model.md "TDD setting"); `mise run test:tracker` green
- [X] T009 [US1] In `.apm/skills/feat/scripts/state.sh` add `TDD=<command>` to `cmd_init` (one non-empty line, error messages, `- TDD:` line after Gates and Humanize, `set` refuses it); `mise run test:state` green
- [X] T010 [US1] In `.apm/skills/feat/scripts/preflight.sh` add `tdd` to `slot` (S=22, later keys shift), `step_tdd` after `step_humanize` for brief and issue/symptom, and the header key-order lists (contracts/setup.md; first word resolved in `BASH_ENV= bash -c` from `$top`, globbing off, never run); `mise run test:preflight` green with existing goldens unchanged
- [X] T011 [P] [US1] In `.apm/skills/feat/references/harness.md` add the **TDD** paragraph after **Humanize** and the `- TDD: <command>` line to the state file template, keeping lint's `/feat`-only word list out
- [X] T012 [P] [US1] In `.apm/skills/feat/SKILL.md` setup steps 1 and 4 and phase 2 step 1: keep `tdd:`, show `TDD on: <command> (from origin/<default>:.logistics.yml)`, pass `'TDD=<tdd:>'` to `S init`
- [X] T013 [P] [US1] In `.apm/skills/fix/SKILL.md` setup steps 2, 5 and 6: the same as T012
- [X] T014 [US1] In `tests/step/run.sh` add a resume case: with `- TDD:` in the state file and `.logistics.yml` edited afterwards, the setting comes from the state file (spec US1 scenario 8)

**Checkpoint**: US1 independently testable: `mise run test:tracker test:state test:preflight` and `mise run lint` pass.

---

## Phase 4: User Story 2 - /feat plans tests first and the implementer shows red runs (Priority: P1)

**Goal**: with TDD on, phase 5 and 6 spawns carry the rules; tasker and implementer reports are validated; `passed first` and `not run` become `Not verified:` items.

**Independent Test**: `mise run test:step` new on-cases for `/feat` 5 and 6 and the off check.

### Tests for User Story 2

- [X] T015 [US2] In `tests/step/run.sh` add: the off check (no `tdd rules:` line in any spawn golden without a `TDD:` field), on-spawn goldens for `/feat` 5 first and amend and 6 story, none on `/feat` 2, 3, 8, a move or repair spawn, rebase; reformat of tasker and implementer reports carries the keys; tasker `Tests (tdd)` valid, malformed and missing; implementer `Red runs (tdd)` with `red:`, `passed first (…)`, `not run (…)`, malformed items, field missing with TDD on, ignored with TDD off; who-line sub-lines `n/a → red run of …` and counts; `tdd.md` missing error (SC-001, SC-003, SC-004); see them fail

### Implementation for User Story 2

- [X] T016 [US2] In `.apm/skills/feat/scripts/step.sh` wire `spawn_row` for `feat:5` and `feat:6` (not rebase, not a move reformat), add the tasker `Tests (tdd)` and implementer `Red runs (tdd)` schema entries (implementer in `story` mode), their `validate` rules and the `log_who` conversion of `passed first` and `not run` into `Not verified` sub-lines (contracts/spawns-and-reports.md; data-model.md "Report fields", "Red-run item")
- [X] T017 [P] [US2] In `.apm/agents/feat-tasker.agent.md` add the **TDD** paragraph, `Tests (tdd):` in the format block before `Skipped hooks`, the report rule and the digest list (contracts/tdd-rules.md "The four prompts")
- [X] T018 [US2] In `.apm/agents/feat-implementer.agent.md` add the **TDD** paragraph (incl. a red test left out of rule 2's check run, ticked when green with its implementation task, `Design problems:` if still red), `Red runs (tdd):` in the format block before `Skipped hooks`, story-mode report rules and the digest list
- [X] T019 [US2] In `.apm/skills/feat/SKILL.md` phase 5: show a `Tests (tdd)` list from the digest under the line; check the phase 6 gate text already shows `Not verified:` items (no gate change)
- [X] T020 [US2] Generate the new goldens with `UPDATE=1 bash tests/step/run.sh`, check `/usr/bin/git diff --stat tests/step/expected` shows only added files, then `mise run test:step` and `mise run lint` green

**Checkpoint**: a `/feat` run with TDD on gets rules at phases 5 and 6; US1 and US2 together are the MVP.

---

## Phase 5: User Story 3 - /fix reproduces the bug with a red test that ships (Priority: P2)

**Goal**: the assessor's reproduction test is run in place, named in `assessment.md`, moved by the implementer; a security bug's test never ships.

**Independent Test**: `mise run test:step` on-cases for `/fix` 1 and 2 and the assess gate reasons (SC-008).

### Tests for User Story 3

- [X] T021 [US3] In `tests/step/run.sh` add: on-spawn goldens for `/fix` 1 assess, 2 bug; none on `/fix` 3 and 5; assessor `Repro test:` with a bug-dir path, `none — <why>`, a path outside the bug dir, malformed, missing when on; `Risk area: security` with a path lists `repro test on a security bug` at the assess gate, with `none — security bug: test withheld` it doesn't, `Risk area: data` with a path doesn't; implementer `Red runs (tdd)` in fix and bug modes with sub-lines (SC-004, SC-008); see them fail

### Implementation for User Story 3

- [X] T022 [US3] In `.apm/skills/feat/scripts/step.sh` add `fix:1` and `fix:2` to the `spawn_row` wiring, the assess `Repro test` schema entry and `validate` rule (path under `SFDIR` compared with `phys`), `Red runs (tdd)` for implementer `fix` and `bug` modes, and the `assess_reasons` reason `repro test on a security bug` after the security risk area reason (contracts/spawns-and-reports.md)
- [X] T023 [P] [US3] In `.apm/agents/feat-bug-assessor.agent.md` add the **TDD** paragraph: the reproduction test in the bug dir run in place, the one allowed rewrite of the just-written `assessment.md` (append `## Reproduction test`, stage text unchanged, no `rotate`), delete-before-rotate on re-assess and `invalid`, security withholding, `Repro test:` in the assess-mode format before `Skipped hooks`, digest list and `Wrote:` (FR-013, FR-023, FR-025, FR-027)
- [X] T024 [US3] In `.apm/agents/feat-implementer.agent.md` add the bug-mode rules: move the reproduction test to the project's test location, checked `rm -f` of the bug-dir copy only for a regular file strictly under the given bug dir that is not `assessment.md`, `test.md` or a report and equals the section's path, else a `Design problems:` line; new path under `Files changed`, second red run; no section means write the tests first from the symptom (FR-014, FR-026)
- [X] T025 [US3] In `.apm/skills/fix/SKILL.md` phase 1 gate: show a `Repro test:` line from the digest; add the hard reason `repro test on a security bug` (recommend "back to 1") and the line in **Security bug** rules that no reproduction test ships for a security bug when TDD is on
- [X] T026 [US3] Generate the new goldens with `UPDATE=1 bash tests/step/run.sh`, check only added files, then `mise run test:step` and `mise run lint` green

**Checkpoint**: `/fix` with TDD on works end to end in fixtures.

---

## Phase 6: User Story 4 - The code reviewer checks the tests can fail (Priority: P2)

**Goal**: lens 7a gets the rules and checks red runs; review-fix rounds get them too.

**Independent Test**: `mise run test:step` on-cases for reviewer groups and review fixes.

### Tests for User Story 4

- [X] T027 [US4] In `tests/step/run.sh` add on-spawn goldens for `/feat` 7 reviewer groups at small/medium/large (only the `7a` group carries the keys), `/feat` 7 review fixes, `/fix` 4 reviewers and 4 fixes, and none for rebase mode; see them fail

### Implementation for User Story 4

- [X] T028 [US4] In `.apm/skills/feat/scripts/step.sh` make `spawn_group` call `tdd_keys` after the `prose rules` key for a group whose lenses hold `7a` when `F_TDD` is set, and extend `spawn_row`'s row list to the review-fix spawns, never rebase (FR-007)
- [X] T029 [P] [US4] In `.apm/agents/feat-code-reviewer.agent.md` add one sentence at the end of 7a's **Spec** pass pointing at the rules' reviewer part (missing test, missing red run, `passed first` is a weak test); no report change
- [X] T030 [US4] Generate the new goldens with `UPDATE=1 bash tests/step/run.sh`, check only added files, then `mise run test:step` and `mise run lint` green (the six Last step paragraphs stay identical)

**Checkpoint**: all four agents get the rules when on.

---

## Phase 7: User Story 5 - A configure page documents the key (Priority: P3)

**Goal**: users can adopt the feature from the docs.

**Independent Test**: read the pages and run `mise run lint` (docs lint) and the Hugo build checks it covers.

- [X] T031 [P] [US5] Write `docs/use/configure/write-tests-first.md` (title "Writing tests first", weight 45, `**For**:` line) per contracts/tdd-rules.md "Docs": the block, off default, three setup stops, first-word-only check with the two misjudged commands (`VAR="a b"`, `cd sub &&`) and the advice, per-phase changes, what never changes, cost, credit, absolute GitHub link to `tdd.md`
- [X] T032 [US5] Add the row and `**For**` line for the new page to `docs/use/configure/_index.md`
- [X] T033 [P] [US5] Document the `- TDD:` field in `docs/develop/workflow/state-file.md`
- [X] T034 [P] [US5] Add one or two sentences to `docs/develop/workflow/feat-phases.md` pointing at the configure page
- [X] T035 [P] [US5] Add one or two sentences to `docs/develop/workflow/fix.md`, including that a security bug's reproduction test never ships
- [X] T036 [P] [US5] Add one or two sentences after the humanize paragraph in `docs/develop/workflow/_index.md`, hand-written and outside any marker pair
- [X] T037 [P] [US5] Add three rows (one per setup stop message, each with its fix) to `docs/use/run/troubleshooting.md`
- [X] T038 [P] [US5] Credit the TDD rules from `test-driven-development` in `docs/use/start/install.md` ("built into" paragraph) and the README credits line (FR-008)
- [X] T039 [P] [US5] Add `references/tdd.md` from `test-driven-development` under Agent Skills in `THIRD_PARTY_NOTICES.md`

**Checkpoint**: docs complete; docs lint passes.

---

## Phase 8: Polish & cross-cutting

- [X] T040 Add `test -f .claude/skills/feat/references/tdd.md` to the `test:apm` task in `mise.toml`
- [X] T041 Run `mise run lint`, `test:tracker`, `test:state`, `test:preflight`, `test:step`, `test:apm`, and the other `test:*` tasks; confirm `shellcheck` is clean and `/usr/bin/git diff --stat` shows no existing golden changed (SC-001, SC-007); confirm `sizes.json`, `apm.yml`, `install.sh`, `plugin.json` and `docs/diagrams/` are untouched
- [X] T042 Run quickstart.md section 2 by hand against the final scripts
- [ ] T043 Manual runs (quickstart.md section 3) in another project with a test runner: one `/feat` and one `/fix` run with `tdd:` on; record the results for the PR body (SC-005, SC-006); `tdd:` stays off for logistics itself

---

## Dependencies & Execution Order

- Setup (T001) then Foundational (T002-T004) then stories; T004 and T003 share `step.sh`/`tests/step/run.sh` with later stories, so US2, US3, US4 step tasks run in that order.
- US1 (T005-T014) has no dependency on other stories; US2 needs T002-T004 and US1's state field (T009); US3 and US4 need US2's `step.sh` wiring.
- Within each story: tests, then scripts, then prompts and skills, then goldens.
- US5 docs can start once the behaviour is fixed (after US1), and finish in parallel with US3 and US4.
- Polish after all stories.

## Parallel Opportunities

- T005, T006, T007 (three test files); T011, T012, T013 (three coordinator files).
- T002 alongside T003 (different files).
- T031, T033-T039 (distinct docs files).
- T017 and T023 and T029 (distinct agent files; T018 and T024 share the implementer prompt, sequential).

## Implementation Strategy

### MVP first

1. T001-T004, then US1 (T005-T014): setup validates and records the setting.
2. US2 (T015-T020): `/feat` gets tests first and red runs. Stop and validate with `mise run test:step`.
3. Then US3 and US4 (P2), then docs (US5), then Polish.

### Commits

One `feat` commit for the user-facing change (e.g. "opt-in test-driven development for /feat and /fix with a tdd: block"), docs and tests folded in or split per the shipper's convention; the prompts, `step.sh`, `tests/step` and the skills of a report-format change go in the same commit. `Closes #120` only in the PR body.

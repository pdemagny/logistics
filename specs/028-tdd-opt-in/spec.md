# Feature Specification: Opt-in test-driven development for /feat and /fix

**Feature Branch**: `tdd-opt-in`

**Created**: 2026-12-09

**Status**: Draft

**Input**: User description: "Opt-in test-driven development for /feat and /fix (brief specs/briefs/tdd-opt-in.md, issue #120)"

## Overview

Runs already write tests, but nothing shows they are good ones: a test written after its code can be fitted to that code and would pass whether the code is right or not. A project can opt in, through a `tdd:` block in `.logistics.yml`, to a discipline where each new test is written from the spec before its code, seen failing for the expected reason (a "red run"), then made to pass. Off is the default and leaves `/feat` and `/fix` exactly as they are today.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A project turns TDD on or leaves it off (Priority: P1)

A maintainer adds a `tdd:` block with `enabled` and `command` to `.logistics.yml`. Setup reads it once, checks it, and records it for the run. A project with no block, or with `enabled: off`, sees no change at all.

**Why this priority**: every other story depends on the setting being read, validated and recorded; the off path must stay untouched.

**Independent Test**: run setup against `.logistics.yml` fixtures (no block, off, on with and without a command, on with an unknown command, block without `enabled`) and check the outcome and the state file.

**Acceptance Scenarios**:

1. **Given** no `tdd:` block, **When** a run starts, **Then** setup passes, the state file has no TDD line (off), and no agent is handed the TDD rules.
2. **Given** `enabled: OFF` (any case) with any `command`, **When** a run starts, **Then** TDD is off and the command is ignored.
3. **Given** `enabled: on` and a `command` whose first word resolves, **When** a run starts, **Then** setup passes without running the command and the state file records TDD as on with its command.
4. **Given** `enabled: on` and a `command` whose first word does not resolve, **When** a run starts, **Then** it stops before the first phase with `tdd is on and <command> isn't found`.
5. **Given** `enabled: on` with no `command`, **When** a run starts, **Then** it stops with `tdd.enabled is on and tdd.command is missing`.
6. **Given** a `tdd:` block without `enabled`, **When** a run starts, **Then** it stops with `tdd needs enabled: on or off`, even if a `command` is present.
7. **Given** `command: CI=1 mise run test-fast`, **When** setup checks it, **Then** it checks `mise`, skipping leading `VAR=value` words.
8. **Given** a run in progress and `.logistics.yml` edited afterwards, **When** the run resumes, **Then** the setting comes from the state file, not from the edited file.

---

### User Story 2 - /feat plans tests first and the implementer shows red runs (Priority: P1)

With TDD on, `/feat` phase 5 gives every user story its test tasks before its implementation tasks. In phase 6 the implementer writes each new test, runs it before the code, reports what it saw, makes it pass, then refactors with the checks green.

**Why this priority**: this is the core value, better tests written from the spec before the code.

**Independent Test**: on a `/feat` run with TDD on, read tasks.md and the implementer's reports.

**Acceptance Scenarios**:

1. **Given** TDD on, **When** the tasker writes tasks.md, **Then** each story's section lists its test tasks before its implementation tasks, even though Spec Kit treats tests as optional.
2. **Given** a story with no behaviour to test (docs, config, a pure refactor), **When** the tasker plans it, **Then** it has no test task and the tasker reports `tests: none — <why>`; this shows at the phase 5 gate and never stops the run.
3. **Given** a new test, **When** the implementer works on it, **Then** it runs the test before writing the code, narrowed the way the project's conventions narrow tests, otherwise the whole `tdd.command`, and reports one of `red: <the failure it saw>`, `red: passed first (<why>)`, `red: not run (<why>)`, naming the test as `<project-relative file>::<test name as the runner prints it>` (the file alone when the runner has no test names), e.g. `tests/test_cart.py::test_total_skips_removed_items`.
4. **Given** a test task whose test is red on purpose, **When** the implementer runs the checks after that task group, **Then** the red test is left out of that run and not "fixed", the test task is ticked once its test is green, together with its implementation task, and a test still red after its code is written is reported under `Design problems:`, never weakened.
5. **Given** a `passed first` or `not run` item, **When** the phase report is read, **Then** it becomes a `Not verified:` item shown at the gate after the phase and never stops the run on its own.
6. **Given** a malformed red-run item, **When** the report is parsed, **Then** a reformat is requested.
7. **Given** a run that writes no new test (every story `tests: none`), **When** phase 6 runs, **Then** there is no red run to report and the run goes on as today.

---

### User Story 3 - /fix reproduces the bug with a red test that ships (Priority: P2)

With TDD on, the bug assessor may write the reproduction test into the bug dir, names it in `assessment.md` with its red run on the unfixed code, and reports it. In `/fix` phase 2 the implementer moves it to where the project puts tests of that module, runs it red again on the unfixed code, then applies the fix. A bug in a security risk area is the exception: its reproduction test is a working exploit, so none ever ships, neither in the project's tests nor in the committed trail, and its red run is reported as not run with the reason.

**Why this priority**: it extends the discipline to bugs, but depends on the setting and the report parsing of the first two stories.

**Independent Test**: on a `/fix` run with TDD on, check the PR for the test under the project's tests, none left in the bug dir, and the red run in both reports; for a security bug, check that no reproduction test is in the PR or the bug dir and the assessor reported it withheld.

**Acceptance Scenarios**:

1. **Given** TDD on and a bug a test can reach, outside a security risk area, whose runner can run a test from the bug dir, **When** the assessor finishes, **Then** the reproduction test is in the bug dir, `assessment.md` names it with its red run in an appended `## Reproduction test` section (the stage's text unchanged), and the report has `Repro test: <path> → red: <failure seen>`; source is never edited.
2. **Given** a bug no test can reach, **When** the assessor finishes, **Then** the report has `Repro test: none — <why>` and the run goes on as today.
3. **Given** a runner that can't run a test from the bug dir (it needs the test beside its package), **When** the assessor finishes, **Then** the report has `Repro test: none — runner needs the test beside its package`, no test file is left, and in phase 2 the implementer writes the test itself from the assessment's symptom and reports its red run as for any new test.
4. **Given** TDD on and a bug whose risk area names security, **When** the assessor finishes, **Then** no reproduction test is in the bug dir, `assessment.md` has no `## Reproduction test` section, and the report has `Repro test: none — security bug: test withheld`; phase 2 moves nothing and the PR and the committed trail hold no reproduction test.
5. **Given** a bug whose risk area names security and a `Repro test:` line naming a path, **When** the assess gate is shown, **Then** it lists `repro test on a security bug` and recommends a re-assess, which deletes that test.
6. **Given** a reproduction test, **When** phase 2 starts, **Then** the implementer moves it (no copy left in the bug dir), reports its new path under `Files changed`, runs it red again on the unfixed code, then applies the fix.
7. **Given** a `## Reproduction test` section naming a path that is not a regular file strictly under this run's bug dir, or that is `assessment.md`, `test.md` or a report, **When** phase 2 starts, **Then** the implementer deletes nothing and reports the refused path under `Design problems:`.
8. **Given** a re-assess (or a rejected verdict) after an assessment that named a reproduction test, **When** the assessor runs, **Then** it deletes that test before the old assessment is rotated, so no stale test stays in the bug dir.
9. **Given** a malformed `Repro test:` line, **When** the report is parsed, **Then** a reformat is requested.

---

### User Story 4 - The code reviewer checks the tests can fail (Priority: P2)

With TDD on, lens 7a checks that each new behaviour in the diff has a test and each new test has a red run in the implementer's report. A `passed first` test is judged a weak test.

**Why this priority**: it closes the loop on stories 2 and 3 but changes nothing without them.

**Independent Test**: give the reviewer a diff and a report with a missing red run and a `passed first` test, and check its findings.

**Acceptance Scenarios**:

1. **Given** TDD on and a new behaviour with no test, **When** lens 7a reviews, **Then** it reports the gap.
2. **Given** a new test without a red run in the report, **When** lens 7a reviews, **Then** it reports the gap.
3. **Given** a `passed first` test, **When** lens 7a reviews, **Then** it judges it a weak test.
4. **Given** review-fix rounds (`/feat` phase 7, `/fix` phase 4) with TDD on, **When** a fixer adds a test, **Then** it gets the rules and reports a red run the same way; rebase mode gets none.

---

### User Story 5 - A configure page documents the key (Priority: P3)

A configure page next to humanize's documents the `tdd:` key, what it changes, what it costs, that only the command's first word is checked at setup, and the preflight stops. The workflow pages, the state-file page and troubleshooting are updated.

**Why this priority**: users need it to adopt the feature, but it ships nothing runtime.

**Independent Test**: read the docs and run the docs lint.

**Acceptance Scenarios**:

1. **Given** the new page, **When** a user reads it, **Then** it states the key's shape, the off default, the cost, the first-word-only check, and credits the source of the rules.
2. **Given** the troubleshooting page, **When** a user hits a TDD stop, **Then** each of the three setup messages (`tdd.enabled is on and tdd.command is missing`, `tdd needs enabled: on or off`, `tdd is on and <command> isn't found`) is listed with its fix, one row each.
3. **Given** the new page's "only the first word is checked" paragraph, **When** a user reads it, **Then** it names the two commands the check misjudges (a quoted `VAR="a b"` value, a leading `cd sub &&`) and advises putting them in a script or task named as the command.

### Edge Cases

- `enabled: on` with `command` set to an empty value counts as missing.
- A leading `VAR=value` word must be skipped, but a command made only of such words has no first word and fails to resolve.
- `command: mise run test` proves only that `mise` is installed, not that the task exists; the docs say so.
- A quoted environment value with a space (`PYTEST_ADDOPTS="-x -q" pytest`) is split on the space, so the quoted tail (`-q"`) is taken as the first word and setup stops with a misleading `isn't found`; the docs advise putting the setting in a script or task and naming that as the command. No parser change.
- A command beginning `cd sub && npm test` checks `cd`, which always resolves, so the check passes without checking `npm`; the docs give the same advice.
- A test that needs a service which is not up: reported `red: not run (<why>)`, never a stop.
- A reproduction test the assessor wrote that the implementer cannot place by the project's conventions: reported rather than left in the bug dir silently.
- A bug the assessor rejects leaves no stray test, in the project's tests or the bug dir: an `invalid` verdict writes none, and a re-assess or rejection deletes the test an earlier assessment named before that assessment is rotated.
- A runner that can't run a test from the bug dir: no reproduction test is kept in phase 1; the implementer writes the test in phase 2 (the assessor never copies the worktree to run it).
- A bug in a security risk area: the assessor's reproduction test is never written to the bug dir, so it never ships (FR-023); an assessor that writes one anyway is caught at the assess gate (FR-024).
- A `## Reproduction test` section naming a path outside the bug dir, a directory, or a trail file: the implementer deletes nothing and reports it.
- `/tiny` and `/brief` runs never receive the rules, even with TDD on.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The project config MUST accept a `tdd:` block with `enabled` and `command`, read by the same parser as `gates:` and `tracker:`.
- **FR-002**: No block, or `enabled: off` in any case, MUST mean off, with `command` ignored.
- **FR-003**: Setup MUST stop with `tdd.enabled is on and tdd.command is missing` when `enabled: on` has no command, and with `tdd needs enabled: on or off` when a block has no `enabled`.
- **FR-004**: When on, setup MUST check that the command's first word resolves, skipping leading `VAR=value` words, without running the command; on failure it MUST stop before the first phase with `tdd is on and <command> isn't found`.
- **FR-005**: The setting MUST be read once at setup from the default branch's `.logistics.yml`, recorded in the state file when on (off writes no line), and taken from the state file on resume.
- **FR-006**: When off, `/feat` and `/fix` MUST behave exactly as today: existing test fixtures pass unchanged and no spawn block carries the TDD rules path.
- **FR-007**: When on, the tasker, implementer, bug assessor and code reviewer MUST each be handed the rules file by path, and review-fix rounds MUST get it too; rebase mode MUST NOT.
- **FR-008**: The rules MUST be a single reference file, each agent taking only its part, crediting the adapted source (MIT) in the file, in `docs/use/start/install.md` and in the README. No new dependency is added.
- **FR-009**: When on, `/feat` phase 5 MUST place each story's test tasks before its implementation tasks; a story with no behaviour to test MUST be reported `tests: none — <why>`, shown at the phase 5 gate, never stopping the run.
- **FR-010**: When on, for each new test the implementer MUST run it before writing the code and report `red: <failure>`, `red: passed first (<why>)` or `red: not run (<why>)`, then make it pass, then refactor with checks green.
- **FR-011**: The implementer MUST run a new test narrowed per the project's conventions, otherwise via the whole `tdd.command`, and report `not run` when neither can run it.
- **FR-012**: The report parser MUST validate the implementer's red-run items, turn `passed first` and `not run` into `Not verified:` items shown at the existing gate, and request a reformat on a malformed item. These items MUST stay at the gate: they leave the list handed to the shipper (and to `/fix`'s phase 3 tester), since no later check can repeat a red run; the shipper gets their counts as one `test-first:` key and writes one summary line in the PR, none when both counts are 0 (#148).
- **FR-013**: When on, the bug assessor MAY write the reproduction test into the bug dir (never editing source) and run it red there, MUST name it in `assessment.md` with its red run by appending a `## Reproduction test` section to the assessment it just wrote (the stage's text unchanged), and MUST report `Repro test: <path> → red: <failure seen>` or `Repro test: none — <why>`; the parser MUST validate the line and request a reformat when malformed.
- **FR-014**: In `/fix` phase 2 the implementer MUST move the reproduction test to the project's test location with no copy left in the bug dir, report the new path under `Files changed`, run it red again on the unfixed code, then apply the fix.
- **FR-015**: Lens 7a, when on, MUST check that each new behaviour has a test and each new test has a red run in the implementer's report, matching them by the test's name as FR-021 defines it, and MUST judge a `passed first` test a weak test.
- **FR-016**: A run that writes no new test MUST go on as today.
- **FR-017**: Red-run problems MUST go through the existing `Not verified:` path up to the gate after the phase: no new gate, no new agent, no new size or reviewer row; past that gate they reach the PR only as the one aggregate line of FR-012.
- **FR-018**: The shipper MUST keep running the full checks the conventions name; `tdd.command` is only the working suite for agents.
- **FR-019**: Agent, parser, tests and skills MUST change together, and the parser and setup scripts MUST stay Bash 3.2 with no jq and no Python.
- **FR-020**: Docs MUST add a configure page (title, weight, `**For**:` line, a row in the folder's table), update the state-file page and add three troubleshooting rows (one per setup stop message), and add one or two sentences each to the `/feat` phases, `/fix` and workflow index pages.
- **FR-021**: Each red-run item MUST name its test as `<project-relative file>::<test name as the runner prints it>`, or the file alone when the runner has no test names; the implementer and lens 7a MUST use this form.
- **FR-022**: While a new test is red on purpose, the implementer's check run after its task group MUST leave it out and MUST NOT try to fix it; a test task MUST be ticked once its test is green, with its implementation task; a test still red after its code is written MUST be a `Design problems:` line, never a weakened test.
- **FR-023**: When on and the assessor's risk area names security, the assessor MUST write no reproduction test into the bug dir and no `## Reproduction test` section, and MUST report `Repro test: none — security bug: test withheld`; no reproduction test for such a bug MUST reach the project's tests, the committed trail or the PR.
- **FR-024**: When the assessor's risk area names security and its `Repro test:` names a path, the assess gate MUST list the reason `repro test on a security bug` and recommend a re-assess.
- **FR-025**: The assessor MUST run the reproduction test in place under the bug dir only; when the runner can't run it there, it MUST report `Repro test: none — runner needs the test beside its package`, leave no test file, and the implementer MUST write the test itself in phase 2 and report its red run as for any new test. The assessor MUST NOT copy the worktree to run a test.
- **FR-026**: The implementer MUST delete the bug-dir copy only when it is a regular file whose resolved path is strictly under this run's bug dir (as the spawn gives it, not as the section writes it), is not `assessment.md`, `test.md` or a report, and equals the path in the `## Reproduction test` section; otherwise it MUST delete nothing and report the refused path under `Design problems:`.
- **FR-027**: On a re-assess, and on an `invalid` verdict, the assessor MUST delete the reproduction test the existing `assessment.md` names, under FR-026's rules, before that assessment is rotated; an `invalid` verdict MUST write no new test.

### Key Entities

- **TDD setting**: on or off, plus the working test command; read once, recorded in the state file for the run.
- **TDD rules**: the reference file handed by path to the four agents when on.
- **Red-run item**: per new test, the implementer's report of what its first run showed (`red`, `passed first`, `not run`).
- **Repro test line**: the assessor's report of the reproduction test and its red run, or why none (a security bug's test is always withheld).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With no `tdd:` block, 100% of the existing step and preflight fixtures pass unchanged and 0 spawn blocks carry the rules path.
- **SC-002**: All three invalid configurations and the unresolvable command stop setup with their exact messages before any phase runs, in 100% of fixture cases.
- **SC-003**: With TDD on, all four agents' spawn blocks carry the rules path in 100% of fixture cases.
- **SC-004**: Every malformed red-run or `Repro test:` item in the fixtures triggers a reformat request, and every `passed first` or `not run` item appears as a `Not verified:` item at the gate, never as an item of the shipper's list (only in its `test-first:` count).
- **SC-005**: On one `/feat` run with TDD on, every story has test tasks before implementation tasks or a `tests: none — <why>`, and every new test has a red run in the reports.
- **SC-006**: On one `/fix` run with TDD on, the reproduction test is in the PR under the project's tests, not in the bug dir, with its red run reported by both assessor and implementer.
- **SC-007**: The repo's lint, step, preflight, tracker and package checks pass.
- **SC-008**: In the step fixtures, an assess report whose risk area names security lists `repro test on a security bug` at the assess gate when its `Repro test:` names a path, and not when it reads `none — security bug: test withheld`, in 100% of cases.

## Assumptions

- The gate after phase 6 already shows `Not verified:` items, so no gate change is needed.
- Turning `tdd:` on for logistics' own repo, `/tiny`, `/brief`, installing a test framework, running the command in setup, and test-quality measures beyond the red run are out of scope.
- The first-word check stays generic: logistics serves projects on many runners, so no runner-aware check that a task exists.
- No agent finds the test command itself: the project names it.
- The manual checks on real runs are recorded in the PR body.
- The never-ship rule for a security bug covers the assessor's reproduction test, which this feature would otherwise ship; the tests `speckit-bug-fix` adds in phase 2 ship as they do today, with TDD on or off (with TDD on they get their red run like any new test).

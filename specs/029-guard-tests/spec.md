# Feature Specification: Guard tests, a TDD result for tests of behaviour that already holds

**Feature Branch**: `guard-tests`

**Created**: 2026-12-26

**Status**: Draft

**Input**: User description: "Guard tests: a TDD result for tests of behaviour that already holds (brief `specs/briefs/guard-tests.md`, issue pdemagny/logistics#153, epic #169)"

## Overview

With a `tdd:` block on, a new test that passes on its first run comes back to the user as a possible weak test. Most such tests are not weak: they guard behaviour that already holds and must keep holding (a case that must never happen, a nil case the new code must keep, an existing refusal the change routes around), so they cannot fail before the code. Over 145 `/feat` and `/fix` runs, tests that passed first added a reason to 28 hard gates, were the only reason for 10, and the user kept them every time.

This feature lets the tasker mark such a test before its code exists, lets the implementer report it as a `guard`, and stops asking the user about tests that passed first. A marked test that shows the behaviour does not hold still stops the run.

Everything here applies only when the `tdd:` block is on.

This spec replaces FR-010, FR-012, FR-015, FR-017 and SC-004 of `specs/028-tdd-opt-in/spec.md` on the points stated below; the rest of that spec still holds.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A guard test is planned, reported and accepted without a question (Priority: P1)

The tasker marks a test task `(guard)` when its test checks behaviour that already holds before the story's code and that the story must not break. The implementer writes it first, sees it pass, and reports it as a guard. The run records it and goes on.

**Why this priority**: it is the core of the feature, and the second opinion (the mark made before the code exists) is what keeps a weak test from passing as "already held".

**Independent Test**: plan a story that must keep an existing behaviour, then read `tasks.md`, the implementer's report and the run's log.

**Acceptance Scenarios**:

1. **Given** TDD on and a story that must not break a behaviour that already holds, **When** the tasker writes `tasks.md`, **Then** the test task for it carries `(guard)` and names the behaviour it pins, and it comes before any test task of that story that must run red.
2. **Given** a behaviour an earlier story already built, **When** a later story must keep it, **Then** its guard task is allowed even though it comes after that code.
3. **Given** a pure refactor story, **When** the tasker plans it, **Then** it gets no guard task and is reported `tests: none — <why>`, as today.
4. **Given** a marked test that passes on its first run, before the story's code, **When** the implementer reports it, **Then** the item reads `<test> → guard (<what already held>)` and the guard task is ticked.
5. **Given** a marked test first run after the story's code, **When** it passes, **Then** it is reported `passed first`, not `guard`.
6. **Given** a test with no mark (one the implementer added beyond the tasks, a test a review fix adds, or any test in `/fix`), **When** it passes first, **Then** it is reported `passed first`.
7. **Given** a story report with a `guard (<why>)` item, **When** the run reads it, **Then** it is accepted and the guard is neither in the Not verified list nor in its count.
8. **Given** a story whose new tests are all guards or passed first and whose checks all pass, **When** the run reads the report, **Then** it records `not verified: none`.
9. **Given** a `guard` item without its why, **When** the run reads the report, **Then** it asks for a reformat that names the `Red runs (tdd)` line.
10. **Given** a `guard` item in a review-fix report or in a `/fix` implementer report, **When** the run reads it, **Then** it asks for a reformat.
11. **Given** a test that needs a symbol, parameter or signature the story adds, **When** the tasker plans it, **Then** its task is not marked `(guard)`.
12. **Given** a marked test that all the same cannot build without something the story adds, **When** the implementer reaches it, **Then** it runs the test once that exists and, when it passes, reports `passed first (needs <symbol>)`, with no `guard failed:` entry.
13. **Given** the first story, whose implementer also does the setup and foundational tasks, **When** a marked test passes after those tasks and before the story's first implementation task, **Then** it is reported `guard`.
14. **Given** a test task with no mark, **When** the implementer finds that its test passes first, **Then** it reports `passed first` and leaves the task line unmarked.

---

### User Story 2 - A guard that does not hold stops the run (Priority: P1)

A marked test shows on its first run that the behaviour it was to pin does not hold. Either the mark or the plan is wrong, and the user decides.

**Why this priority**: without it, a wrong plan would go on unseen behind a `red` result.

**Independent Test**: give the run a story report with a `guard failed:` line, once with every check passing and once with a failing check, and check the gate.

**Acceptance Scenarios**:

1. **Given** a marked test whose first run fails because of a mistake in the test itself (a typo, a broken import, a missing fixture), **When** the implementer sees it, **Then** it fixes the test and runs it again, as today.
2. **Given** a marked test whose first run shows that the behaviour does not hold, **When** the implementer reports, **Then** the item reads `<test> → red: <the failure seen>` and the report also holds a `Design problems:` line `guard failed: <test> — <behaviour that did not hold>`.
3. **Given** a story report with a `guard failed:` line and every check passing, **When** the run reads it, **Then** the story's gate is hard.
4. **Given** a story report with a `guard failed:` line and a failing check, **When** the run reads it, **Then** the story's gate is hard and no retry is recorded first.
5. **Given** a gate raised by a failed guard, **When** it is shown, **Then** it recommends `changed` (or going back to the tasks or the plan) and says that `approved` with the guard still failing makes later checks fail.
6. **Given** the user answers `changed` and says the mark is wrong, **When** the story is run again, **Then** the implementer removes the `(guard)` mark from the task line and does with the test what the user decided.

---

### User Story 3 - Passed-first tests no longer stop the run at code review (Priority: P1)

The code reviewer (lens 7a) still looks at every new test, but a test that passed first, or with no red run reported, is never turned into a question for the user.

**Why this priority**: these questions are what made code review gates hard, and the user kept the test every time.

**Independent Test**: give the reviewer a diff and reports holding a marked guard, an unmarked `guard`, a `passed first` test and a test with no red run, and check its recommendations.

**Acceptance Scenarios**:

1. **Given** a test reported `guard` that is marked in `tasks.md` and pins a real behaviour of the spec, **When** lens 7a reviews, **Then** it does not call it weak.
2. **Given** a test reported `guard` with no mark in `tasks.md`, **When** lens 7a reviews, **Then** it treats it as `passed first`.
3. **Given** a `passed first` test or a new test with no red run in any report, **When** a stronger assertion is clear, **Then** the finding recommends `apply` and names that assertion.
4. **Given** the same tests, **When** no stronger assertion is clear, **Then** the finding recommends `skip (<why>)` and the test is kept.
5. **Given** either of these findings, **When** it is read, **Then** it names the `<test>` and never recommends `user`.

---

### User Story 4 - The PR says how many tests were guards or passed first (Priority: P2)

The reader of the PR sees one `Test first:` line with the counts, and finds the unmarked tests that passed first in the code review section.

**Why this priority**: tests kept without asking the user must still be listed, but the run works without the summary.

**Independent Test**: ship a run whose log holds guards, passed-first tests and `not run` items (and one whose log holds the old count line) and read what the shipper receives and writes.

**Acceptance Scenarios**:

1. **Given** stories and review fixes with `not run`, `passed first` and `guard` items, **When** the run ships, **Then** the shipper's `test-first:` key carries the three counts summed over them, and the PR shows them on a single line, for example `Test first: 0 red runs not run, 2 tests passed first, 9 guards.`
2. **Given** all three counts are 0, **When** the run ships, **Then** there is no `test-first:` key and no `Test first:` line.
3. **Given** a run in progress at the upgrade whose log holds the old line `n/a → red runs → <n> tests passed first (…)`, **When** it ships, **Then** `<n>` is still in the passed-first count, and the line is not among the not verified items of the shipper or of `/fix`'s tester.
4. **Given** unmarked tests that passed first and were skipped by the code review, **When** the PR is written, **Then** the code review section names them with their why; guards are only counted.
5. **Given** the code review was skipped, **When** the PR is written, **Then** it shows only the counts.

---

### User Story 5 - The rules and docs describe the same four forms (Priority: P3)

Users and maintainers read the same rules everywhere: the four forms a new test can be reported in, who may use each, and what each leads to.

**Why this priority**: needed to use and maintain the feature; ships no behaviour of its own.

**Independent Test**: compare the rules file, the agents and the three documentation pages.

**Acceptance Scenarios**:

1. **Given** the user page on writing tests first, **When** a user reads it, **Then** it says what a guard is and what they will see, not how the run processes it.
2. **Given** the rules file, the tasker, implementer, code reviewer and shipper agents, the user page, the `/feat` phases page and the `/fix` page, **When** compared, **Then** they describe the same four forms and the same rules.

### Edge Cases

- A wrongly marked test (the behaviour was never meant to hold yet) stops the run too; this cost is accepted.
- A story with several failed guards, or a failed guard plus another design problem: every failed guard is reported and the gate is hard.
- A `Design problems:` line with no `guard failed:` keeps today's order: it is read when no check fails, after the one retry on a failing check.
- A legitimate guard in `/fix` or in a review fix shows up as `passed first`; this cost is accepted.
- `not run` items keep their form, stay Not verified items and keep their count.
- A run with no `tdd:` block behaves exactly as today.

## Requirements *(mandatory)*

### Functional Requirements

**Planning**

- **FR-001**: With TDD on, a test task whose test checks behaviour that already holds before the story's code, and that the story must not break, MUST carry `(guard)` in its task line, with the behaviour it pins. A test that cannot build and run against the code as it stands before the story MUST NOT be marked.
- **FR-002**: Guard tasks MUST come first in their story, before any test task that must run red, and MUST be ticked when they pass.
- **FR-003**: The rule that a test task never comes after code that already builds what it checks MUST NOT apply to guard tasks.
- **FR-004**: A pure refactor story MUST get no guard task; it keeps `tests: none — <why>`.

**Implementing**

- **FR-005**: The implementer MUST report each new test in exactly one of four forms: `<test> → red: <the failure seen>`, `<test> → red: passed first (<why>)`, `<test> → red: not run (<why>)`, `<test> → guard (<what already held>)`.
- **FR-006**: Only a test the tasker marked, passing on a first run made before the story's code, MUST be reported as `guard`. "Before the story's code" means before the story's first implementation task; setup and foundational tasks do not count as the story's code. A marked test first run after that code, every test in `/fix`, each test a review fix adds and each test added beyond the tasks MUST be `passed first` when it passes first.
- **FR-007**: A marked test failing because of a mistake in the test itself MUST be fixed and run again, as today.
- **FR-008**: A marked test whose first run shows that the behaviour does not hold MUST be reported `<test> → red: <the failure seen>` and also on the `Design problems:` line as `guard failed: <test> — <behaviour that did not hold>`.
- **FR-021**: A marked test that cannot build or run without something the story adds is not a failed guard: the implementer MUST run it once that exists and, when it passes, report it `passed first (needs <symbol>)`. When that run shows the behaviour does not hold, FR-008 applies.
- **FR-022**: The implementer MUST NOT add, move or remove a `(guard)` mark in `tasks.md`, except to apply the user's `changed` answer at a gate saying that the mark is wrong.

**At the gate**

- **FR-009**: The run MUST accept the `guard` form and MUST ask for a reformat when it has no why, or when a review-fix report or a `/fix` implementer report holds a `guard` item.
- **FR-010**: Neither guard nor passed-first tests MUST be Not verified items or counted as such. `not run` items MUST stay Not verified items, as today.
- **FR-011**: A `guard failed:` entry under `Design problems:` MUST make the story's existing gate hard, with every check passing and with a failing check; with a failing check, no retry MUST come first. Other design problems keep today's order.
- **FR-023**: The gate of a failed guard MUST recommend `changed`, or going back to the tasks or the plan, and MUST say that `approved` with the guard still failing makes later checks fail (the next stories, the review fixes, the ship).
- **FR-024**: On `changed`, the implementer that runs the story again MUST apply the user's decision to the test and to its task line, removing the `(guard)` mark when the user says the mark is wrong.

**Code review**

- **FR-012**: Lens 7a MUST check that a test reported `guard` is marked in `tasks.md` and pins a real behaviour of the spec, and MUST NOT call such a test weak. A `guard` with no mark MUST be treated as `passed first`.
- **FR-013**: For a `passed first` test or a new test with no red run in any report, lens 7a MUST NOT recommend `user`: it recommends `apply`, naming the stronger assertion, when one is clear, else `skip (<why>)`. The finding MUST name the `<test>`, and the test is kept.

**Shipping**

- **FR-014**: The shipper's `test-first:` key MUST carry the not run, passed first and guard counts, summed over the stories and review fixes, and MUST be absent when all three are 0.
- **FR-015**: The PR's `Test first:` line MUST stay a single line and include the guard count. No list of tests MUST be added under it; the code review section names the unmarked tests that passed first, through its `skip` findings.
- **FR-016**: The counts MUST survive the removal of passed-first tests from the Not verified list: they are read back from the state file's Log.
- **FR-017**: A Log holding the old `n/a → red runs → <n> tests passed first (…)` line MUST still give its count in `test-first:`, and that line MUST NOT be among the not verified items of the shipper or of `/fix`'s tester.

**Constraints**

- **FR-018**: With no `tdd:` block, behaviour MUST be unchanged and every existing step fixture that has no `tdd:` block MUST pass unchanged.
- **FR-019**: The agents, the step script, its tests and the docs MUST change together in one PR; the step script MUST stay Bash 3.2 with no jq and no Python. No new gate, agent, size row or reviewer is added.
- **FR-020**: The TDD rules file, the tasker, implementer, code reviewer and shipper agents, and `docs/use/configure/write-tests-first.md`, `docs/develop/workflow/feat-phases.md` and `docs/develop/workflow/fix.md` MUST describe the same four forms and the same rules. The user page says what a guard is and what users will see, not how the step script does it.

### Key Entities

- **Guard mark**: `(guard)` on a test task line in `tasks.md`, with the behaviour it pins; set by the tasker before the code exists; the implementer changes it only on the user's `changed` answer.
- **Red-run item**: per new test, the implementer's report of its first run: `red`, `passed first`, `not run` or `guard`.
- **Guard failure**: the `guard failed: <test> — <behaviour>` entry under `Design problems:`.
- **Test-first counts**: not run, passed first and guard totals of a run, kept in the Log and handed to the shipper.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In a TDD run, guard and passed-first tests account for 0 Not verified items and 0 questions to the user at code review.
- **SC-002**: In 100% of the fixture cases, a failed guard makes the story's gate hard, with no retry before it.
- **SC-003**: In 100% of the fixture cases, a malformed or misplaced `guard` item triggers a reformat request.
- **SC-004**: In 100% of the fixture cases, `not run` items appear as Not verified items at the gate and never in the shipper's list, and the not run, passed first and guard counts reach the shipper through `test-first:` only, none lost, including from a Log written before the upgrade.
- **SC-005**: With no `tdd:` block, 100% of the existing step fixtures pass unchanged.
- **SC-006**: `mise run lint`, `mise run test:step` and `mise run test:apm` pass.

## Assumptions

- The `Design problems:` field stays a single line: with several failed guards, or another design problem in the same story, the one line carries each.
- A guard task whose test fails for a real reason is not ticked; the hard gate is where the user decides what to do with it.
- A test reported `guard` and marked, but pinning no real behaviour of the spec, is treated by lens 7a like a `passed first` test.
- As for passed-first tests today, each story's and review fix's counts come from its latest report in the Log.
- Out of scope: every other `user` finding of the code review (#161); splitting `Design problems:` into notes and blockers (#162, where a failed guard must be a blocker); `not run` red runs; runs with no `tdd:` block; `/tiny` and `/brief`.

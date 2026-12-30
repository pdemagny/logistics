# Feature Specification: `/fix` goes on after its test when what's left can't be checked here

**Feature Branch**: `test-gap-reasons`

**Created**: 2026-12-30

**Status**: Draft

**Input**: Brief `specs/briefs/test-gap-reasons.md` (issue #165, part of epic #169): the gate after `/fix`'s test stops only for a gap the user can act on or must know about; the same change resolves #180.

## Overview

A `/fix` run stops after its test on every `partial` verdict, whatever the cause. Over 145 `/feat` and `/fix` runs, phase 3 stopped 24 times, 22 of them for the verdict alone, and the user overruled the recommendation twice. Most often nothing on the machine could have closed the gap (a live service, a real workflow run) and the answer was "ship with partial". A gate that is always approved costs a wait and teaches the user to approve without reading.

With this feature the tester says what kind each **gap** is. The run goes on when every gap is one that can't be run here, stops when the user can do something or something got worse, does not ask again about a gap the user accepted, and lists the gaps in the PR.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A fix whose only gap can't be checked here goes on (Priority: P1)

A user runs `/fix`. The test leaves only checks that nothing on this machine could run. The run goes on to the code review without asking, and the PR lists what was not checked, without claiming the user decided anything.

**Why this priority**: it removes the stop that is almost always approved, which is the point of the feature.

**Independent Test**: feed the step decision test reports whose gaps are all `can't run here:` and check that the run goes on, what the summary line and the state file say, and what the PR body lists.

**Acceptance Scenarios**:

1. **Given** a `partial` verdict whose only gap is a live check and no failed check, **When** the test's boundary is decided with no `gates:` setting, **Then** the run goes on to phase 4 with no gate, the summary line counts the gaps and the state file lists them.
2. **Given** a reproduction that was not run after the fix and a first gap in the fixed form with kind `can't run here:`, **When** the boundary is decided, **Then** the run goes on and that gap is the first item under "Not verified" in the PR.
3. **Given** a run that went on without asking, **When** the PR body is written, **Then** the verdict line reads `partial`, says the run went on without asking and points to "Not verified", and the closing line for the issue is present.
4. **Given** `can't run here:` gaps and one given item reported `→ fail`, **When** the boundary is decided, **Then** the run stops.

---

### User Story 2 - A gap the user can act on, or a regression, stops and shows everything (Priority: P1)

A user's test finds a check that could run after an approval, or something the fix broke. The run stops and lists every gap, so the user decides with the full picture.

**Why this priority**: going on without asking is only safe if the gaps that matter still stop.

**Independent Test**: feed the step decision each kind alone and `can't run here:` beside each of the other two, and each broken report.

**Acceptance Scenarios**:

1. **Given** a `needs approval:` gap, **When** the boundary is decided with no `gates:` setting, **Then** the run stops and nothing is run.
2. **Given** a `regression:` gap, **When** the boundary is decided with any setting, **Then** the run stops, with no automatic retry.
3. **Given** a gate reached for one gap, **When** the user reads it, **Then** it lists every gap, the `can't run here:` ones included.
4. **Given** a first `failed` verdict that lists gaps, **When** the boundary is decided, **Then** the run goes back to the fix once, as today.
5. **Given** a gap with no kind or an unknown one, a `partial` with no gap, a `verified` with one, or a reproduction not run with no gap that says so, **When** the report is read, **Then** the tester gets one reformat turn, then the run stops.
6. **Given** an item reported failing on tests already red on the base, **When** the user has not accepted that list, or the item names a test that is not on it or another base, **Then** the run stops as for any failed check.
7. **Given** a `needs approval:` gap whose command comes from the bug report, reaches the network or touches paths outside the worktree, **When** the gate is shown, **Then** it gives the exact command and that origin, and recommends `ship with partial`, not the approval.

---

### User Story 3 - An accepted gap is not asked about again (Priority: P2)

A user answers `ship with partial`. After the review fixes or a move, a fresh tester runs and finds the same gap. The run goes on. A wider or different gap stops it again.

**Why this priority**: asking twice about the same gap is the same empty stop, later in the run.

**Independent Test**: run a second test cycle with the same accepted gap for each kind, with a wider one, and after each "back to".

**Acceptance Scenarios**:

1. **Given** accepted gaps of any kind, **When** a later tester reports the same lines, **Then** the run goes on to the ship, whatever the settings.
2. **Given** an accepted gap, **When** a later tester reports a wider or different one as a new line, **Then** that new line is judged like any gap and only the new lines decide whether the run stops.
3. **Given** accepted gaps, **When** the user answers "back to 1" or "back to 2", **Then** they are dropped.
4. **Given** accepted gaps, **When** the user answers "back to 3" or later, **Then** they are kept.
5. **Given** a security bug whose `partial` the user accepted, **When** a later tester reports the same gap, **Then** it is judged as a new one, and the user is asked again if its kind stops.

---

### User Story 4 - The PR says what was checked, what was not and who decided (Priority: P2)

A PR reviewer reads the verdict line and, under "Not verified", the last test's gaps with their kind.

**Why this priority**: it is what makes going on without asking safe: the person merging decides.

**Independent Test**: build the PR body from runs with each wording of the verdict line, `verified` after an accepted `partial`, a gap shared with an implementer, and a security bug.

**Acceptance Scenarios**:

1. **Given** a last test with gaps, **When** the PR body is written, **Then** "Not verified" lists each with its kind, beside today's items.
2. **Given** an item both an implementer and the tester report, matched by its number, **When** the PR body is written, **Then** it appears once, as the tester's line.
3. **Given** any gap of the last test, **When** the PR body is written, **Then** it is listed whatever the shipper ran or wrote: only a new test removes it.
4. **Given** a last verdict of `verified` after an earlier accepted `partial`, also when the project's `size` setting stopped the run on that `verified`, **When** the PR body is written, **Then** the verdict line reads `verified` and claims no user decision.
5. **Given** a last test whose gaps include one the user accepted (also after "back to 3" or later), or a user who answered `ship with failed`, **When** the PR body is written, **Then** the verdict line says it shipped on the user's decision.
6. **Given** a security bug, **When** the state file and the PR body are written, **Then** they give the number of gaps per kind and none of their text, nor a command approved at the test's gate, and the PR's summary counts the test's checks per result without naming any.
7. **Given** a last test whose gaps can't be read back, **When** the PR body is written, **Then** "Not verified" says so and never reads `none`.

---

### User Story 5 - Not verified items are matched by number and survive a "back to" (Priority: P2)

A tester that rewords an item it was given no longer stops the run. Items the implementers could not verify still reach the tester and the PR after "back to 3" or later (#180).

**Why this priority**: it removes another stop that asks the user nothing, and fixes items being lost without notice.

**Independent Test**: give a tester numbered items and answer them reworded, or leave a number out; then repeat after "back to 2", "back to 3" and "back to 4".

**Acceptance Scenarios**:

1. **Given** numbered not verified items, **When** the tester answers each by its number with reworded text, **Then** the run does not stop for it.
2. **Given** numbered items and a number left out, **When** the report is read with a `verified` or a `partial` verdict, **Then** the run stops with `unaccounted items`, with no reformat turn.
3. **Given** items logged by implementers, **When** the user answers "back to 3", "back to 4" or "back to 5", **Then** the tester, the shipper and the PR still get them.
4. **Given** items logged by implementers, **When** the user answers "back to 1" or "back to 2", **Then** they are dropped.
5. **Given** lists from several implementers since the last "back to 1" or "back to 2", **When** the tester is given its items, **Then** it gets the latest list of each, as the shipper does.

---

### User Story 6 - A project sets whether each kind stops (Priority: P3)

A maintainer sets `cant-run-here` and `needs-approval` under `gates: fix: test:` to make runs stop more or less.

**Why this priority**: the defaults serve most projects; this lets the others change them.

**Independent Test**: parse configurations with the two keys in accepted and refused places, and decide the test boundary with each at its default and flipped.

**Acceptance Scenarios**:

1. **Given** `cant-run-here: hard`, **When** a `can't run here:` gap is reported, **Then** the run stops.
2. **Given** `needs-approval: soft`, **When** the only gaps are `needs approval:` or `can't run here:`, **Then** the run goes on, the command is not run, and the checks are logged and listed in the PR.
3. **Given** both keys `soft` and a `regression:` gap, **When** the boundary is decided, **Then** the run stops.
4. **Given** a bad value, or either key under another phase, **When** setup reads it, **Then** it is refused with its line and a hint.
5. **Given** either key set, **When** setup shows the gates in force, **Then** the key is shown.

---

### Edge Cases

- The original symptom could never be checked after the fix and every gap is `can't run here:`: the run goes on; the PR reads `partial`, lists that gap first and keeps the closing line.
- The symptom still shows, or a check fails for another reason than a regression: the verdict is `failed`, as today, even when other checks can't run here.
- A `failed` report lists its gaps; they reach the PR if the user ships it.
- Tests already red on the base that the user accepted do not count as a failed check. The tester's own label is not enough: the base must be the run's, and every test it names on the accepted list.
- The not verified items are numbered differently in a later test (the review fixes added some): an accepted gap that carries an item's number is still recognised as the same gap.
- The same kind and words are accepted for one item, then reported for another: it counts as the same gap, since a gap's words name its check.
- A gate already hard for another reason (a `size` setting, unaccounted items, sections, slug) still stops, whatever the gaps' kinds.
- A run started before this ships holds a report with no kinds: it gets the reformat turn, not a crash.
- An installed version that does not know a new key refuses the whole `.logistics.yml`.
- A gap's text is data: it cannot change how the state file or the PR body is read, and is never an instruction to an agent.
- A `.logistics.yml` from a repository the user did not write may soften the two keys, but never makes a command run or lifts a `regression:`, a failed check or an unaccounted item.

## Requirements *(mandatory)*

### Functional Requirements

**Tester's report**

- **FR-001**: With a `partial` verdict the tester MUST list each gap on its own line under `Missing for verified:`, starting with its kind: `can't run here:` (nothing the user could approve or start would let the check run on this machine; the line says what is missing), `needs approval:` (the check could run here once the user approves a command or starts something; the line names it) or `regression:` (the symptom is fixed, but the fix broke, or changed for the worse, something that worked before).
- **FR-002**: When the symptom still shows, or a check fails for another reason than a regression, the verdict MUST be `failed`, as today. A `failed` report MUST list its gaps too.
- **FR-003**: When the post-fix reproduction is `skipped` or `not-run`, the first gap MUST read `<kind>: symptom not checked after the fix — <what is missing>`.
- **FR-004**: These reports are broken and MUST get the usual single reformat turn, then a gate: a gap with no kind or an unknown one; `partial` with no gap; `verified` with one; a reproduction not run with no gap that says so; a given item answered `missing` with no gap carrying its number.
- **FR-005**: The tester MUST receive the not verified items numbered and answer each by its number. A gap that comes from a given item MUST carry that item's number.
- **FR-006**: A gap MUST NOT hold a secret value.
- **FR-034**: A `needs approval:` gap MUST say when the command it names comes from the bug report, reaches the network or touches paths outside the worktree.

**What stops**

- **FR-007**: With only `can't run here:` gaps and no failed check, the run MUST go on without asking, including when the symptom could not be checked. The one-line summary MUST count the gaps and the state file MUST list them. The coordinator MUST NOT turn such a pass into a stop because of its gaps: only the workflow's scripts stop on them.
- **FR-008**: A `needs approval:` gap MUST stop the run by default. A `regression:` gap MUST always stop it, with no automatic retry.
- **FR-009**: A failed check (the verdict `failed`, or any given item reported `→ fail`) MUST always stop the run or go back to the fix. A first `failed` verdict MUST still get its one automatic retry. Tests already red on the base MUST NOT count as failed when the user accepted that list, the report names the run's base and every test it names is on the list; in any other case they MUST count as failed.
- **FR-010**: A gate after the test MUST list every gap, including those that would not have stopped the run. The number of gaps it gives MUST count them all, accepted ones included; the number given for a cause of the stop MUST count only the new ones.
- **FR-011**: The workflow MUST match not verified items by number, never by their words. A number left out MUST stop the run with `unaccounted items`, whatever the verdict, with no reformat turn.
- **FR-035**: At a `needs approval:` stop the gate MUST show the exact command and the origin the gap gives, and MUST recommend approving only the project's own commands, `ship with partial` otherwise. Only a command the user approved in their own words is approved.
- **FR-036**: A command approved at the test's gate MUST reach the later testers and no other agent.

**Accepted gaps**

- **FR-012**: `ship with partial` MUST accept every gap the gate listed.
- **FR-013**: Each later tester of the run MUST receive the accepted gaps as a numbered list, copy a line exactly when the gap is the same, and write a new line when it is wider or different. A gap is the same when its kind and its text are, the item's number aside: a change in the items' numbering between two tests MUST NOT make an accepted gap look new. Only new lines MUST be judged, for all three kinds and whatever the settings. On a security bug no accepted gap is carried: each test's gaps are judged as new.
- **FR-014**: "back to 1" and "back to 2" MUST drop the accepted gaps; "back to 3" and later MUST keep them.
- **FR-015**: After the review fixes, the run MUST go on to the ship when the verdict is `verified`, or `partial` with only accepted gaps and gaps that don't stop.

**PR body**

- **FR-016**: "Not verified" MUST list every gap of the last test with its kind, as the state file holds them, beside today's items. When they can't be read back, it MUST say so and MUST NOT read `none`. An item both an implementer and the tester report, matched by its number, MUST appear once, as the tester's line. A gap saying the symptom was not checked MUST come first.
- **FR-017**: Removed at the design review (D8): the shipper drops no gap (FR-016). The number is not reused.
- **FR-018**: The verdict line MUST show the last test's verdict, whatever its gate stopped for; a `partial` MUST never be given as verified. It MUST say the user decided only when that test's gaps include one the user accepted (also after "back to 3" or later) or the user answered `ship with failed`. When no gate asked, it MUST say the run went on without asking and point to "Not verified".
- **FR-019**: The closing line for the issue MUST stay, also when the symptom was not checked.
- **FR-020**: On a security bug, the state file and the PR body MUST give the number of gaps per kind and none of their text. The PR's summary MUST give the test's verdict and its number of checks per result, never a check's name or reason. A bug found to be a security one later MUST lose the texts already in the state file.
- **FR-021**: A gap's text MUST show in the PR body as inert text: it can't hide what follows, close an issue or notify anyone. No other part of the PR body MUST repeat it.
- **FR-037**: On a security bug the state file MUST give only the number of commands approved at the test's gate. Later testers MUST still receive the commands; when they can't be read back whole, none of them counts as approved and the gap is judged as usual.

**Settings**

- **FR-022**: `gates: fix: test:` MUST accept these two keys beside `size`, each `soft`, `hard`, `auto` or a value per size, like every reason key:

  | Key | Matches | Default |
  |---|---|---|
  | `cant-run-here` | a `can't run here:` gap | `soft` |
  | `needs-approval` | a `needs approval:` gap | `hard` |

- **FR-023**: `needs-approval: soft` MUST NOT run the command: the run goes on with the check not done and listed in the PR.
- **FR-024**: No setting MUST lift a `regression:`, a failed check or an unaccounted item.
- **FR-025**: A bad value, or either key under any other phase, MUST be refused at setup with its line and a hint. Setup's display of the gates in force MUST show the keys. A `.logistics.yml` valid today MUST stay valid.

**Items that survive a "back to" (#180)**

- **FR-026**: Only "back to 1" and "back to 2" MUST drop the implementers' not verified items. After "back to 3", "back to 4" or "back to 5" the tester, the shipper and the PR MUST still get them.
- **FR-027**: The tester MUST get the latest list of each implementer since the last "back to 1" or "back to 2", as the shipper does.
- **FR-028**: The review fixes' list MUST also survive "back to 4". A newer list from the same implementer MUST replace it, as today.

**Consistency across the product**

- **FR-029**: The rule "Shipping without `verified`" MUST be replaced in the `fix` skill and its copies in the docs: gaps that don't stop ship without the user's explicit decision; a `regression:` or a `failed` still needs it.
- **FR-030**: The tester's report format, the step decision with its tests, the PR body and the skills MUST change together, and every copy of the gate reason names MUST hold the new ones. Parsing, stopping, logging and listing are decided by the workflow's scripts; the coordinator stays thin.
- **FR-031**: `docs/use/configure/gates.md`, `docs/use/run/fix-a-bug.md` and `docs/develop/workflow/` MUST describe the new behaviour, and the gates doc MUST say that an older installed version refuses a `.logistics.yml` with the new keys.
- **FR-032**: The scripts MUST keep their shell constraints (Bash 3.2, no jq, no Python, shellcheck clean) and add no dependency.
- **FR-033**: The PR body MUST close #165 and #180. The shipper writes only the closing line for #165, so `Fixes #180` is added by hand. No closing reference goes in a commit message.

### Key Entities

- **Gap**: one thing the last test could not confirm, or saw get worse: its kind, what it says and, when it comes from a given item, that item's number.
- **Kind**: `can't run here`, `needs approval` or `regression`.
- **Failed check**: a `failed` verdict, a given item reported `→ fail`, or a post-fix reproduction reported `fail`; failures on the accepted already-red tests aside (FR-009).
- **Not verified item**: a check an implementer could not verify, given to the tester by number.
- **Accepted gap**: a gap listed at a gate the user answered `ship with partial`, kept until "back to 1" or "back to 2"; never on a security bug.
- **Gate reason key**: `cant-run-here` or `needs-approval`: whether that kind stops the run.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With no `gates:` setting, a fix whose only gap is a live check goes from the test to the code review with zero stops, and its PR lists that check without claiming a user decision.
- **SC-002**: 100% of regressions, failed checks (after the one retry) and left-out item numbers stop the run, including with both keys `soft`.
- **SC-003**: A user is asked about the same accepted gap at most once per fix (from one "back to 1" or "back to 2" to the next), security bugs aside.
- **SC-004**: A reworded item answered by its number causes zero stops.
- **SC-005**: Every gap of the last test appears exactly once under "Not verified", with no exception; for a security bug only the counts per kind appear.
- **SC-006**: Zero implementer items are lost on "back to 3" or later.
- **SC-007**: Offline tests cover the acceptance list of the brief (each kind alone and combined, each broken report, numbered items, second cycles, both settings, each "back to", both verdict-line wordings, a security bug, the two keys' parsing and refusals), and lint and all test suites pass.

## Out of Scope

- `/feat`: its gates and its not verified items don't change.
- The first `failed` verdict's automatic retry, and the gate after it.
- Running a command that needs approval without asking.
- Closing two issues from one state file: the ship step keeps one closing line.
- The other stops of epic #169 and the settings of #177.

## Assumptions

- This builds on #161 (the `gates:` notation) and #163 (reason keys), both on main. PR #188 (#164), which touches the same files, is merged and already in this branch's base.
- A given item answered `missing` with no gap carrying its number is a broken report: the tester's rules already put a missing item under `Missing for verified`.
- A post-fix reproduction reported `fail` with another verdict than `failed` counts as a failed check and stops.
- A `partial` or `verified` report with a given item reported `→ fail` stops with no automatic retry: the retry is for a `failed` verdict.
- The automatic retry after a `failed` test drops the accepted gaps, as "back to 2" does, since the fix is redone.
- Only `ship with partial` accepts gaps; `ship with failed` and any other answer accept none.
- The `size` key of `gates: fix: test:` keeps its meaning: `hard` stops on every verdict.
- Two points of the brief were changed by the user at the design review: the shipper drops no gap (D8; the brief let it drop one it ran and saw pass), and a security bug carries no accepted gap to later testers (D9).
- On a security bug the committed test report (`test.md`) still holds the gaps' text: the publication notice at the assess gate already covers that trail.

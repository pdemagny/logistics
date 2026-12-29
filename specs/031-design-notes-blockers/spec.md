# Feature Specification: Design problems are notes or blockers, and only blockers stop the run

**Feature Branch**: `design-notes-blockers`

**Created**: 2026-12-29

**Status**: Draft

**Input**: Brief `specs/briefs/design-notes-blockers.md` (issue #162): each design problem is labelled `note:` or `blocks:`, and only a blocker stops the run.

## Overview

Today any value but `none` on the implementer's `Design problems:` line stops `/feat` after a story, even "done differently, all checks pass". Over 145 `/feat` and `/fix` runs, 30 gates stopped on `design problem`; it was the only reason in 28 of them and the user overruled none. Review fixes fill the same field, but nothing reads it there, so a real blocker goes on unseen.

This feature makes a stop mean that the user has something to decide. Each problem is a **note** (a way was found, the run goes on, the user reads it in the PR) or a **blocker** (the run stops), after a story and after review fixes alike.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A blocker always stops the run (Priority: P1)

A user runs `/feat` or `/fix`. When the implementer reports that work can't be finished as specified, or that finishing it would change behaviour the spec or the user's answers decided, the run stops at once, shows each blocker and recommends giving a decision.

**Why this priority**: it is the safety half of the change. Without it, letting notes through would also let real problems through, and blockers from review fixes are unseen today.

**Independent Test**: feed the step decision story and review-fix reports holding `blocks:` lines, with passing and with failing checks, and check the stop, its reason and that no retry is spawned.

**Acceptance Scenarios**:

1. **Given** a story report with a `blocks:` line and passing checks, **When** the run reaches the story's boundary, **Then** it stops with the reason `US<n>: design problem` and the gate shows each blocker.
2. **Given** a story report with a `blocks:` line and failing checks, **When** the boundary is decided, **Then** the run stops at once and no automatic retry is spawned.
3. **Given** a review-fix report with a `blocks:` line, in `/feat` or `/fix`, with passing or failing checks, **When** the boundary is decided, **Then** the run stops with the reason `design problem` (no story prefix) and no retry is spawned.
4. **Given** a failed TDD guard written `blocks: guard failed: <test> — <behaviour>`, **When** the boundary is decided, **Then** the run stops at once with the reason `guard failed` and its own advice.
5. **Given** a story or review-fix report with a problem line carrying neither label, **When** the boundary is decided, **Then** one reformat spawn is asked, and in reformat mode the implementer labels that line `blocks:`.
6. **Given** a blocker gate, **When** the user reads it, **Then** the recommended answer is `changed` with their decision, or going back to the plan or the tasks when those are wrong, not a fresh implementer with the same instructions.
7. **Given** a story or review-fix report with a `note:` line that speaks of a failed guard anywhere in its text, in any case (`note: T012 guard failed: …`, `note: Guard failed: …`), **When** the boundary is decided, **Then** the line is refused, one reformat spawn is asked and the implementer labels it `blocks:`.
8. **Given** a blocker gate answered `changed`, or in `/fix` by going back to the fix, **When** the implementer that redoes the work is spawned, **Then** its prompt holds each blocker, marked as data, beside the user's decision.
9. **Given** a blocker gate of a `/fix` run on a security bug, **When** the user is asked for an answer, **Then** they are told first that the answer is logged as typed in the committed state file and should name no exploit detail.

---

### User Story 2 - A story with only notes goes on (Priority: P1)

A user runs `/feat`. The implementer finds that the plan was wrong or incomplete, finds a way within the spec, the checks pass, and it reports a `note:`. The run goes on to the next story; the line that reports the story counts the notes and the state file lists each one.

**Why this priority**: it removes the 30 observed stops that asked the user nothing; with User Story 1 it is the minimum useful change.

**Independent Test**: feed the step decision a story report with only notes and passing checks, and check that the run goes on, the count is shown and each note is logged.

**Acceptance Scenarios**:

1. **Given** a story report with only `note:` lines and passing checks, and nothing else that stops, **When** the boundary is decided, **Then** the run goes on to the next story with no stop, the soft line has the count and the Log has each note.
2. **Given** a story report with notes and failing checks on the first attempt, **When** the boundary is decided, **Then** the story gets its one automatic retry, as today.
3. **Given** a retried story whose two attempts each report notes, **When** the story passes, **Then** the first attempt's notes are still recorded and a note worded identically by both is listed once.
4. **Given** a review-fix report with only notes and passing checks, **When** the boundary is decided, **Then** the run goes on with no stop and each note is logged.

---

### User Story 3 - The PR lists the notes nobody was asked about (Priority: P2)

A PR reviewer sees every note that passed without a stop under **Decided without asking**, beside the code review's decisions, with where it comes from, what was done and why.

**Why this priority**: it is what makes going on without asking safe, but it matters only once notes pass silently.

**Independent Test**: build the PR body from state files holding notes that passed, notes shown at a gate, repeated notes, a skipped code review and a `/fix` run on a security bug.

**Acceptance Scenarios**:

1. **Given** notes that passed without a stop, from stories and from review fixes, **When** the PR body is written, **Then** each is listed once under **Decided without asking**, with its source (the story or the review fixes), what was done and why, in the same list as the code review's decisions.
2. **Given** a run where code review was skipped, **When** the PR body is written, **Then** the notes are still listed.
3. **Given** a note shown at a gate that stopped, **When** the PR body is written, **Then** it is not listed, even if a later report repeats it word for word.
4. **Given** a `/fix` run on a security bug with notes, **When** the Log and the PR body are written, **Then** they carry only where the notes come from and how many there are; no note's text appears in either.
5. **Given** a note whose text holds `<!--`, `fixes #12`, `@name` and a backtick, **When** the PR body is written, **Then** the text shows as plain text: nothing after it is hidden, no issue is closed and nobody is notified.
6. **Given** a `/fix` run that logged notes with their text, **When** the run goes back to the assessment and the new one names security, **Then** the text of every earlier note is gone from the state file, and the PR body gives only their source and count.
7. **Given** notes that passed without a stop, **When** a later gate is answered with "back to" any phase, **Then** they are still listed under **Decided without asking**.

---

### User Story 4 - A project stops on notes when it wants to (Priority: P3)

A maintainer writes `design-note` under `implement` in `gates:` to see each story's notes at a gate, for every size or for some.

**Why this priority**: it is an opt-in for projects that want today's stops on notes; the default works without it.

**Independent Test**: parse configurations with `design-note` in accepted and refused places, and run the story boundary with notes under each value and size.

**Acceptance Scenarios**:

1. **Given** `design-note: hard`, **When** a story reports only notes, **Then** the run stops with the reason `US<n>: design-note: hard`.
2. **Given** `design-note: { large: hard }`, **When** a story reports only notes, **Then** it stops on a large run and not on a small one.
3. **Given** `design-note: soft`, **When** a report has a `blocks:` line, **Then** the run still stops.
4. **Given** `design-note` under any phase but `implement`, or under `fix`, **When** setup reads it, **Then** it is refused with its line and a hint.
5. **Given** a configuration with `design-note`, **When** setup prints "Gates in force", **Then** the key is shown.

---

### Edge Cases

- A report with both notes and blockers: it stops on the blocker; the gate shows the notes too, so they are logged and not listed as decided without asking.
- A gate that stops for another reason (large run, `gates:` size, failing checks after the retry, known red, missing `Not verified:` line): its notes are shown there, logged and not listed in the PR. On a large run, where each story stops by default, story notes therefore don't reach the PR list.
- A blocker reported together with another reason to stop (failing checks, missing `Not verified:` line): the gate lists both; the other reason never hides the blocker or earns a retry first.
- After an automatic retry, which builds on the same tree, the earlier attempt's notes are kept and count for `design-note`, even when the retry's report has none.
- After a `changed` answer only the new report's notes count; the earlier ones were shown at the gate.
- "Back to" discards no code: the notes of the phases it redoes are no longer counted, on the soft line or for `design-note`, but the PR still lists each one no gate showed.
- `approved` at a blocker gate keeps the work as built, its unfinished tasks unticked.
- A problem line still unlabelled after its one reformat takes the existing failed-report-check path; it never passes.
- A note's text is data: it cannot change how the Log or the PR body is read (it cannot pose as a gate line, an answer or a decision).
- A `.logistics.yml` from a repository the user did not write may set `design-note`, but no value lifts the stop on a `blocks:` line or the reformat of an unlabelled one.

## Requirements *(mandatory)*

### Functional Requirements

**Labels**

- **FR-001**: In story and review-fix reports, `Design problems:` MUST be `none` or a list of one problem per line, each starting with `note:` or `blocks:`.
- **FR-002**: `note:` MUST mean that the plan was wrong or incomplete, the implementer found a way within the spec and the checks pass; it says what was done and why.
- **FR-003**: `blocks:` MUST mean that the work can't be finished as specified, or that finishing it would change behaviour decided by the spec or the user's answers.
- **FR-004**: These MUST be `blocks:`: a failed TDD guard (written `blocks: guard failed: <test> — <behaviour>`), a test still red after its code is written, an existing test that can't be updated without a later task's behaviour, and a report whose Write failed.
- **FR-005**: The TDD rules MUST say, for each of their story and review-fix `Design problems:` cases, whether it is a note or a blocker. Bug-mode cases stay unlabelled.
- **FR-006**: A problem line with neither label, or a `note:` line that holds `guard failed` anywhere, in any case, MUST take the existing reformat path; in reformat mode the implementer MUST label it `blocks:`.
- **FR-007**: A note MUST NOT hold a secret value or how to exploit a security flaw. A note about a security finding (`S<n>` or `[sec]`) MUST give only the finding's id, the file and what was changed, never the weakness or how it is reached.

**Stops**

- **FR-008**: A `blocks:` line MUST stop the run after a story and after the review fixes, in `/feat` and `/fix`, at once, failing checks included, with no automatic retry first. The gate MUST show each blocker.
- **FR-009**: A blocker's gate reason MUST be `US<n>: design problem` after a story and `design problem` after review fixes. A failed guard MUST keep its own reason (`guard failed`) and its advice.
- **FR-010**: At a blocker gate the recommended answer MUST be `changed` with the user's decision, or going back to the plan or the tasks when they are what's wrong, never a fresh implementer with the same instructions. After review fixes the same holds, limited to the answers that gate takes. `approved` MUST keep the work as built, its unfinished tasks unticked. After `changed`, and after going back to the fix in `/fix`, the implementer that redoes the work MUST get each blocker, marked as data, beside the user's decision.
- **FR-011**: A story with only notes and passing checks MUST NOT stop on them by default, and the coordinator MUST NOT turn a verdict that goes on into a gate because of a note. A story with notes and failing checks MUST get its one retry, as today.
- **FR-012**: Notes from review fixes MUST never stop the run.

**Record**

- **FR-013**: The soft line MUST count the notes, and the state file's Log MUST list each one. Each story with notes gets such a line, not only the last one, and a count MUST name the story or the review fixes it belongs to.
- **FR-014**: Notes that passed without a stop, from stories and from review fixes, MUST be listed in the PR body under **Decided without asking**, in the same list as the code review's decisions, each with its source (the story or the review fixes), what was done and why. They MUST be listed when code review was skipped too.
- **FR-015**: Notes shown at a gate that stopped MUST be shown there and logged, and MUST NOT be listed as decided without asking.
- **FR-016**: Each note MUST be listed once, "once" meaning identical text. A note already shown at a gate MUST stay off the PR list when a later report repeats it word for word.
- **FR-017**: After an automatic retry the earlier attempt's notes MUST be kept and MUST count for `design-note`. After a `changed` answer only the new report's notes count. "Back to" MUST empty only the notes that count (the soft line's count and `design-note`) of the phases it redoes; the PR list MUST keep every note no gate showed, whatever "back to" follows, because the code it describes stays.
- **FR-018**: In a `/fix` run on a security bug, the Log and the PR body MUST carry only where the notes come from and how many there are; their text stays in the uncommitted report. When a new assessment makes the bug a security bug, the text of the notes already in the Log MUST be removed from it.
- **FR-027**: The PR body MUST show a note's text as inert text: it can't hide what follows, close an issue or notify anyone.
- **FR-028**: At a blocker gate on a `/fix` security bug, the user MUST be told, before being asked, that their answer is logged as typed in the committed state file and should name no exploit detail.

**Setting**

- **FR-019**: `gates:` MUST accept, beside `size`, the reason `design-note` under `feat`'s `implement`: `soft` (the default), `hard`, `auto` or a value per size.
- **FR-020**: Under `design-note: hard` for the run's size, the run MUST stop after each story that has a note, with the reason `US<n>: design-note: hard`. It covers stories only.
- **FR-021**: `design-note` under any other phase, or under `fix`, MUST be refused at setup with its line and a hint. Any other key but `size` under `implement` MUST still be refused. A `.logistics.yml` valid today MUST stay valid.
- **FR-022**: Setup's "Gates in force" line MUST show the key.

**Consistency across the product**

- **FR-023**: The stop, record and listing rules MUST be decided by the workflow's scripts, not by the coordinators, and the implementer's instructions, the scripts, their tests and the skills MUST change together.
- **FR-024**: The configuration docs MUST document `design-note`, and the workflow docs MUST NOT say any longer that any design problem stops the run.
- **FR-025**: The scripts MUST keep the shell constraints (Bash 3.2, no jq, no Python, shellcheck clean).
- **FR-026**: The closing reference for #162 goes in the PR body, never in a commit message.

### Key Entities

- **Design problem**: one line of an implementer's report about the spec or plan, labelled as a note or a blocker.
- **Note**: a problem already solved within the spec; its source (a story or the review fixes) and its text (what was done and why).
- **Blocker**: a problem the user must decide; a failed guard is a blocker with its own gate reason.
- **Note that passed**: a note that no gate showed; only these are listed in the PR.
- **`design-note`**: the gate reason that lets a project stop on story notes.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With no `gates:` setting for it, a run stops zero times because of a note.
- **SC-002**: 100% of `blocks:` lines in story and review-fix reports stop the run, with no retry spawned first, whatever the configuration.
- **SC-003**: Every note that passed without a stop appears exactly once under **Decided without asking** (on a `/fix` security bug: only its source and the count), and no note shown at a gate appears there.
- **SC-004**: No note text from a `/fix` run on a security bug appears in the state file or the PR body.
- **SC-005**: Every acceptance scenario above that a script decides is covered by an offline test, `design-note` is refused under every other phase in a test, and lint and all offline test suites pass.

## Out of Scope

- `/fix`'s bug fix step (phase 2): it already stops on a `scope:` deviation and on any status but `applied`; its report keeps `Design problems:` unlabelled.
- Rebase mode, `/tiny` and `/brief`.
- A setting that softens a `blocks:` line or the reformat path.
- The number of automatic retries (#175).
- Labels for stories only, or labels in every mode.
- Giving the notes to code reviewer 7a as claims to check.
- A separate list of notes in the PR.

## Assumptions

- This builds on #161's notation and record, both merged.
- "Security bug" means what the workflow already means by it: the assessment's risk area names security, or is missing.
- `/fix`'s gate after review fixes takes no `changed` answer today, and this feature adds none: there the recommendation is going back to the fix or the assessment.
- On a `/fix` security bug, a blocker's text is shown at the gate and, like a note's, is not copied into the committed state file or the PR body.
- A report with a failed guard and another blocker gives the single reason `guard failed`, as today; the gate shows every blocker.
- When two sources word a note identically, it is listed once under the first source; a security bug's count counts distinct notes.
- The "soft line" is the line that reports the story, or the review fixes, as passed without a stop.

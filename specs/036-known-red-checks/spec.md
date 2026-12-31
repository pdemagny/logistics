# Feature Specification: A check already broken on main is recognised in any phase and asked about once

**Feature Branch**: `known-red-checks`

**Created**: 2026-12-30

**Status**: Draft

**Input**: Brief `specs/briefs/known-red-checks.md` (issue #15): a project check that already fails on main is recognised in any phase of a `/feat` or `/fix` run, and the user is asked about it at most once, without the run hiding what it broke itself.

## Overview

A project check that already fails on main (docs build, lint, link check) stops a `/feat` or `/fix` run as if the run had broken it. A retry can't fix it, so the user is asked to carry on with something unrelated to the feature.

Issue #152 handles only tests already red on the run's base commit (the merge base of the branch and the default branch of `origin`), recorded once by the first implementer. In two runs that record read `known red: none`, then a docs build broken on main failed at the last story; a third run stopped on the same build. Code reviewers never get the accepted list, and after a move onto a new main the list is dropped.

With this feature, any kind of check is covered. A failing check is compared with a clean copy of the base commit in every phase that runs checks, the errors are matched one by one, and each broken check is asked about once.

Terms used below:

- **Base**: the run's base commit; after a move, the new one.
- **Error**: one failure a check shows: a failing test, or any other message.
- **Record**: the errors known to exist on the base, per check.
- **Comparison**: the rerun of one failing check on a clean copy of the base.
- **Broken check**: a check with at least one error on the record.
- **Accepted**: the user answered `approved` for a broken check.
- **The run's own failure**: an error that is not on the record, or more occurrences of one than the record holds.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A check broken on main is recognised when it fails, and asked about once (Priority: P1)

A user's run reaches a story, the review fixes or `/fix`'s fix or test, and a check fails with errors that main already has. The run compares that check with a clean copy of the base, stops once with the check and its errors, and after `approved` does not stop on that check again.

**Why this priority**: this is the stop the feature removes; a retry that can't help and a repeated question are the cost seen in real runs.

**Independent Test**: feed the step decision a first story with nothing red, then a later story whose docs build fails with an error the comparison also found, then an `approved` and further phases showing the same error.

**Acceptance Scenarios**:

1. **Given** a first story that recorded nothing red, **When** a later story's docs build fails with an error that is also on the base, **Then** there is no retry and one gate names the check and shows every error it has on the base.
2. **Given** that gate answered `approved`, **When** later stories, code review, review fixes and the ship meet the same errors, **Then** none of them stops on that check.
3. **Given** one broken check already accepted, **When** a second check is found broken, **Then** it gets its own gate.
4. **Given** two checks found broken at the same boundary, **When** the boundary is decided, **Then** they share one stop.
5. **Given** a broken check's gate, **When** the user asks to have it fixed in the run, **Then** the run goes on as it does today after that answer, and the next implementer is told to fix that check although its errors are on main.
6. **Given** a check that passes, or whose errors are all on the record, **When** the phase runs it, **Then** no comparison is made.
7. **Given** a failing check whose every error off the record is in a file that does not exist on the base, **When** the phase meets it, **Then** no comparison is made and those errors are the run's own.

---

### User Story 2 - What the run broke itself is never hidden (Priority: P1)

A user accepts a broken lint check, and the run then adds an error of its own to it. The run treats that error as its own failure: one retry, then a gate.

**Why this priority**: without it, accepting a broken check would let regressions through, which is worse than the stop being removed.

**Independent Test**: feed the step decision an accepted record of three errors, then reports with a fourth error, a duplicate of one of the three, shifted line numbers, other tree roots, and a comparison that could not be made.

**Acceptance Scenarios**:

1. **Given** lint red on the base with 3 errors, accepted, **When** the run adds a fourth, **Then** the fourth is the run's own failure, with a retry and then a gate.
2. **Given** the same record, **When** the fourth error has the same file and message as one of the three, **Then** it is still the run's own failure.
3. **Given** an accepted error, **When** it shows again with another line number, or with a path that differs only by the root of the tree checked, or with another duration or temporary path, **Then** it matches.
4. **Given** a broken check that stopped before its end, **When** the gate is shown and the PR is written, **Then** both say the check can't verify what the run broke behind its first error.
5. **Given** a broken check and a failure of the run's own at the same boundary, in that check or another, **When** the boundary is decided, **Then** the run's own failure gets its retry first and the question about the broken check comes at the next stop, or at the next boundary where the run has no failure of its own.
6. **Given** a comparison that could not be made (the clean copy fails for its own reasons, a dependency is missing from it, the rerun is killed or times out), **When** the boundary is decided, **Then** the failure gets today's retry and gate, and the gate says why main could not be compared.
7. **Given** an error caused by something missing in the clean copy that the run's own check shows too, **When** the comparison is read, **Then** it is not taken as evidence that main is broken.
8. **Given** a report that says a check was compared, **When** nothing shows that the rerun on the clean copy ran for that check and base, **Then** the check counts as not compared and its errors as the run's own.
9. **Given** a check that shows more than 200 distinct errors, on the run's tree or on the base, **When** the boundary is decided, **Then** it counts as not compared because of too many errors, with today's retry and gate.

---

### User Story 3 - The up-front record covers every check the first implementer runs (Priority: P2)

The first implementer, before its first edit, records the errors of every check it runs, builds and linters included, not only the failing tests.

**Why this priority**: it extends what #152 already does at no extra run, but the comparison of User Story 1 covers the same cases later.

**Independent Test**: feed the step decision a first report recording errors of a build, a lint and a test check, then later failures showing them.

**Acceptance Scenarios**:

1. **Given** a tree equal to the base, **When** the first implementer runs its checks before its first edit, **Then** the record holds the errors of each failing check, whatever its kind.
2. **Given** the same run, **When** the first implementer records, **Then** it runs no more checks than today.
3. **Given** a check on the up-front record, **When** it first fails at a boundary with no failure of the run's own, **Then** its question is asked there, with no retry.
4. **Given** the cases #152 covers for tests, **When** they are replayed, **Then** they still hold.
5. **Given** a check on the up-front record whose later comparison could not be made, **When** it shows only errors of that record, **Then** it is still already broken on main, not the run's own failure.

---

### User Story 4 - The ship and code review respect the answer (Priority: P2)

A check that only the ship runs turns out to be broken on main: the ship stops before anything is pushed. Code reviewers know which checks were accepted and do not report them.

**Why this priority**: these are the phases #152 misses or only half covers.

**Independent Test**: feed the step decision a ship report with a newly found broken check, a checks-only ship report after the PR is open, and a code review with an accepted check.

**Acceptance Scenarios**:

1. **Given** a check first found broken at the ship, **When** the ship reports it, **Then** the run stops with nothing pushed; `approved` ships, and having it fixed ships again afterwards.
2. **Given** a PR already open and a ship spawn that only reruns the checks, with nothing left to push, **When** a check fails with errors that are on the base, **Then** it is compared and listed as not verified.
3. **Given** an accepted check, **When** code review runs, **Then** the check is neither a failed check nor a finding.
4. **Given** a check of the run's own that still fails at the ship after one round of fixes, **When** the ship reports it, **Then** the run stops with nothing pushed, and the user can have it fixed there.

---

### User Story 5 - A move onto a new main keeps the answer when nothing changed (Priority: P2)

Main moves during a run or after the PR is open. A check that fails after the move is compared with the new base. The same errors raise no question; a new one does.

**Why this priority**: today every failing check counts as the run's own after a move.

**Independent Test**: feed the move's outcome with the same errors on the new base, a new error there, and an error absent there, during a run and through `/feat rebase` and `/fix rebase`.

**Acceptance Scenarios**:

1. **Given** an accepted check, **When** after a move it shows errors that are all on the new base and were accepted, **Then** there is no stop, the move is kept and the Log says the answer held.
2. **Given** an accepted check, **When** after a move it shows an error that is on the new base and was not accepted, **Then** the move is kept and the user is asked at that boundary.
3. **Given** a move, **When** a check shows an error that is not on the new base, **Then** it is the run's own failure, handled as today.
4. **Given** a PR already shipped, **When** `/feat rebase` or `/fix rebase` meets a broken check or a new accepted-check error from the new base, **Then** it asks before it pushes, also when the run has a failure of its own beside it.
5. **Given** that question, **When** the user has the check fixed, **Then** the fix is part of what is pushed.
6. **Given** `/feat rebase` or `/fix rebase` about to push, **When** main moves once more and a check then fails with errors, **Then** nothing is pushed, the branch is put back, and the move is made again, so any question comes before a push.
7. **Given** an accepted check whose full record on the earlier base is gone, **When** the state file lists all its errors there, **Then** that list decides whether the answer holds; the user is asked only when the list was cut.

---

### User Story 6 - The reviewer and the user see what was accepted (Priority: P3)

The gate, the state file and the PR show each broken check with its errors in a short, safe form.

**Why this priority**: it makes the accepted breakage visible; the stops are already removed without it.

**Independent Test**: build the gate, the state file and the PR body from a record with more than 20 errors, secret values, absolute paths and markup in the messages.

**Acceptance Scenarios**:

1. **Given** a check with more than 20 errors, **When** the gate, the state file and the PR are written, **Then** each shows the first 20 and a count of the rest.
2. **Given** that check accepted, **When** an error past the 20th shows again, **Then** it matches.
3. **Given** errors holding absolute paths and a secret value, **When** they are shown, **Then** paths are relative to the repository and the value is redacted.
4. **Given** an accepted check, **When** the PR body is written, **Then** it lists the check and its errors, and says when the check stopped before its end.
5. **Given** an error holding a secret whose text looks like a line number, a duration or a path (a password that starts with digits, a token that holds `/opt/`), **When** the error is shown, **Then** the whole value is redacted.
6. **Given** a check that fails after a move or a rebase, **When** the PR note, the move's Log line or the not verified list names it, **Then** it shows the command and whether main has the failure, never the error's text.

### Edge Cases

- A failure the run expects (a test it just wrote, or one its change is meant to update) is not compared and is not recorded.
- An agent about to fix a failure makes the comparison first, so it never repairs main by accident.
- An error that names no file is matched by its message alone.
- An agent that can't tell whether a check ran to its end marks it as stopped before its end.
- A check shows some recorded errors and one other: the check does not pass as already broken.
- A check shows fewer errors than the record: all are on the record, so it passes as already broken.
- Error messages holding `, ` or ` — ` are recorded and matched whole.
- A state file written before this change, with or without a known-red record or acceptance, resumes; what it recorded or accepted is not used, so a check that still fails is compared and asked about once more.
- The run has no base (no `origin` default branch): there is no record and no comparison, and failures are handled as today.
- The full record is no longer available (for example, a resume on another machine): the state file's list is used when it is complete. When it holds only the first 20 errors, or a cut one, the check is compared again rather than matched on the shortened list.
- A directory or worktree of the user's sits where the clean copy would go: it is left alone and the comparison can't be made.
- An error in a generated file that git ignores: the file is missing from the base commit without being the run's work, so the check is compared.

## Requirements *(mandatory)*

### Functional Requirements

**Record and comparison**

- **FR-001**: The first implementer's up-front record MUST cover every check it runs before its first edit, of any kind, and MUST NOT run more checks than today. As today, a tree holding the run's work records nothing.
- **FR-002**: When a check fails with an error that is not on the record, in any phase that runs the project's checks (a story, the review fixes, `/fix`'s fix and test, the ship and its fixes, the checks after a move), that check alone MUST be rerun on a clean copy of the base, unless every error off the record is in a file that does not exist on the base: those errors are the run's own whatever the base shows, and the check MUST NOT be compared for them. A healthy check MUST NOT be rerun.
- **FR-003**: Every error the comparison shows MUST join the record for that base. A claim that an error is already on main MUST rest on the comparison or the up-front record, never on an agent's opinion. A comparison MUST count only when the rerun itself left a trace of having run, for that check and that base; without it the check is not compared (FR-008). A check that passed on the clean copy adds no error to the record.
- **FR-004**: The comparison MUST come before any edit made to fix the failure. A failure the run expects MUST NOT be compared.
- **FR-005**: There MUST be at most one comparison per check and per base; later failures of that check use its result.
- **FR-006**: The comparison MUST use a clean copy of the base commit, never the run's tree. The copy MUST leave nothing in the worktree, the review diff or the commits, MUST be removed afterwards, and MUST be made in a way that works under Claude Code's worktree guard and auto mode. Only a copy the comparison itself made MAY be removed: anything else found at its place is left untouched.
- **FR-007**: The run MUST NOT install anything in the clean copy; it only reuses what is already on the machine. An error caused by something missing in the copy MUST NOT count as evidence that main is broken, even when the run's own check shows the same one.
- **FR-008**: When the comparison can't be made, the failure MUST count as the run's own and the gate MUST say why main could not be compared.

**Matching**

- **FR-009**: A test MUST be identified by its name; any other error by its file and message without its line number, or by its message alone when it names no file. Paths are compared relative to the root of the tree checked, and the parts of a message that change at every run (durations, temporary paths) are ignored.
- **FR-010**: A check MUST pass as already broken only when every error it shows is on the record, occurrences included: more errors with the same file and message than the base shows is the run's own failure. Errors already on the record stay on it when a later comparison of the check could not be made: only the errors outside the record are then the run's own.
- **FR-011**: The run's own failure MUST be handled as today: one retry, then a gate.
- **FR-012**: A check that stopped before its end MUST be marked so by the agent, which treats it as such when unsure.
- **FR-013**: Matching MUST use the full record, kept where it is not published. When that is gone, the state file's list MAY stand in for it only when it is complete.
- **FR-032**: A check that shows more than 200 distinct errors, on the run's tree or on the base, MUST NOT be matched: it counts as not compared because of too many errors (FR-008), with its errors not listed. This limits FR-002 and FR-013.

**Asking**

- **FR-014**: The first time a check is found broken on the base, the run MUST stop at the gate #152 added, with no retry before it, showing the check, its errors on the base and, where it applies, that it stopped before its end. No new kind of answer is added, and `gates:` MUST NOT soften the gate.
- **FR-015**: `approved` MUST cover all of that check's errors on that base in every later phase, including errors of that base recorded later; the check MUST NOT be asked about again there. The user can instead have it fixed in the run, as today: the implementer spawned next MUST be told which check to fix although its errors are on main, and every other check broken on main stays not to be fixed.
- **FR-016**: Each broken check found later MUST get its own question; checks found broken at the same boundary MUST share one stop.
- **FR-017**: With a failure of the run's own at the same boundary, its retry MUST come first; the question about the broken check comes at the next stop, or at the next boundary where the run has no failure of its own.

**Phases**

- **FR-018**: At the ship, a newly found broken check MUST stop the run before anything is pushed; `approved` ships, and having it fixed ships again afterwards. A failure of the run's own that is still there after one round of fixes at the ship MUST stop it the same way, with nothing pushed and the fix offered. A ship that stops without a check it can name MUST say so rather than show an empty question.
- **FR-019**: A ship spawn that only reruns the checks once the PR is open, with nothing left to push, MUST compare a failing check and list it as not verified. When it still has something to push, FR-023 applies.
- **FR-020**: Later implementers, the `/fix` tester, the shipper and the code reviewers MUST receive the accepted list, up to date with the user's last answer. At code review an accepted check is neither a failed check nor a finding.
- **FR-033**: The `/fix` tester MUST report each project check by its command with pass or fail, in a form the step decision checks. A failing one counts whatever the verdict; a check that is not a project command (the reproduction, a manual step) never does.
- **FR-021**: After main moves, a failing check MUST be compared with the new base. Errors there that were accepted keep the earlier answer, with no stop and a Log line, also when only the state file still lists them all; errors there that were not accepted are asked about; errors not on the new base are the run's own failure.
- **FR-022**: An error already on the new base MUST NOT undo a move; the move is kept and the question is asked at that boundary.
- **FR-023**: `/feat rebase` and `/fix rebase`, on a PR already shipped, MUST ask before they push, also when the run has a failure of its own at the same time. When main moves again during the push and a check then fails with errors, nothing MUST be pushed: the branch is put back and the move is made again, so the question still comes first. A fix the user asks for there MUST be part of the push.

**Publication**

- **FR-024**: The PR MUST list each check accepted as already broken with its errors, and MUST list a check that stopped before its end as unable to verify this change.
- **FR-025**: The PR, the gate and the committed state file MUST show paths relative to the repository, redact secret values and show the first 20 errors per check then a count. Secret values MUST be redacted before any other part of the text is rewritten, so no rewriting can hide one from the redaction.
- **FR-026**: Error text MUST be treated as data: it is shown as plain text in the PR and can't hide content, close an issue, notify anyone or act as an instruction to an agent. Outside the list of FR-024, the PR and the move's Log line MUST name a failing check by its command and fixed words only (already broken on main, not on main, or main not compared).

**Compatibility and delivery**

- **FR-027**: State files written before this change MUST still resume, and the cases #152 covers for tests MUST still hold for runs started after it. A list or an acceptance #152 logged is not carried forward.
- **FR-028**: The report format MUST carry error messages that hold `, ` or ` — ` without splitting them.
- **FR-029**: The report format, `step.sh`, `tests/step` and both skills MUST change together. `step.sh` stays Bash 3.2 with no jq and no Python; `/feat` and `/fix` MUST NOT run a check themselves.
- **FR-030**: `tests/step` MUST cover each acceptance case of the brief for `/feat`, the shared ones for `/fix`, and one case at code review.
- **FR-031**: The documentation that describes known red MUST be updated (`state-file.md`, `feat-phases.md`, `fix.md`, `_index.md`, `move.md`, `gates.md` and the page on when main moves).

### Key Entities

- **Record**: per base and per check, the errors known to exist on the base, with their number of occurrences and whether the check stopped before its end; or why the comparison could not be made.
- **Error**: a test name, or a message with its file when it names one.
- **Acceptance**: the user's `approved` for one check on one base, with the words used.
- **Accepted list**: the accepted checks and their errors, passed to later agents and published in the PR.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A run asks at most once per broken check and per base once `approved`, and a check found broken gets no retry before that question. A run left open across this change is asked once more.
- **SC-002**: In every acceptance case where the run adds an error to a broken check, the run stops or retries on it: none passes as already broken.
- **SC-003**: A run whose checks all pass runs no check more than it does today.
- **SC-004**: No check is run more than once on a clean copy for the same base.
- **SC-005**: After a move where the errors of an accepted check are unchanged, the user is asked nothing, unless both the full record and a complete list in the state file are missing.
- **SC-006**: No secret value and no machine-specific absolute path of an error appears in the gate, the state file or the PR.
- **SC-007**: Every existing test and lint task of the repository passes.

## Out of scope

- Fixing the broken check, or filing an issue for it without being asked.
- Remembering an answer from one run to the next.
- Naming the project's checks in `.logistics.yml` (#171); this works with the checks the conventions name today and doesn't wait for #171.
- A new setting in `.logistics.yml` for this behaviour.
- `/tiny`.

## Assumptions

- A check is identified by the command the conventions name; a narrowed rerun of its failing tests belongs to the same check.
- The up-front record is not a comparison: a check that later fails with an error outside it is still compared once.
- A comparison that could not be made is that check's result for that base: it is not tried again there.
- An answer other than `approved` (having the check fixed) accepts nothing: if the check is still broken afterwards, it is asked about again.
- An acceptance already logged by #152 in an older state file is not carried forward: the state file resumes, and a check that still fails is compared and asked about once more.
- At the run's own failure gate that also carries a broken check's question, one `approved` answers both.
- When `/feat rebase` or `/fix rebase` pushes after an `approved`, the accepted check and its errors are listed on the PR with the move's note.

# Feature Specification: A review puts back files that tools rewrite by themselves, and goes on

**Feature Branch**: `tool-rewrites`

**Created**: 2026-12-29

**Status**: Draft

**Input**: Brief `specs/briefs/tool-rewrites.md` (issue #168): after a review, a listed file that a tool rewrote by itself is put back, and the run goes on.

## Overview

Reviewers may not change files, so a `/feat` or `/fix` run stops when the worktree differs after a review. Some tools rewrite a file by themselves: in a Go workspace, any `go` command can add checksum lines to `go.work.sum`. The user is then stopped for a change nobody made on purpose and that needs no decision. Over 145 runs this gave 4 gates in 2 runs.

This feature lets a project list such files. After a review, a listed file that was clean when the review started is put back, and the run goes on. Any other change stops the run, as today.

In this spec, a **listed file** is a file on the list in force for the run, **changed during the review** means it differs from what it was when the review started, and **put back** means restored to its committed content.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A tool's rewrite no longer stops the run (Priority: P1)

A user runs `/feat` or `/fix` in a Go workspace. A reviewer runs a `go` command and `go.work.sum` gains checksum lines. The run puts the file back, logs it and goes on, without asking anything and without any setting.

**Why this priority**: it removes the false stop the issue reports, for every Go workspace, with nothing to configure.

**Independent Test**: take a clean worktree at the start of a review, change, delete or create `go.work.sum`, then run the review's boundary and check the file, the Log and that the run goes on.

**Acceptance Scenarios**:

1. **Given** `go.work.sum` committed and clean when a review starts, **When** the review adds lines to it and changes nothing else, **Then** the file is put back to its committed content, one Log line names it and says it was put back, and the run goes on as if the worktree were unchanged.
2. **Given** the same, **When** the review deletes the file, **Then** it is restored from its committed content, logged as put back, and the run goes on.
3. **Given** no `go.work.sum` when a review starts, **When** the review creates it, **Then** the file is deleted, one Log line names it and says it was removed, and the run goes on.
4. **Given** a medium or large `/feat` code review that left only a rewrite of a listed file, **When** its first batch of reviewers ends, **Then** the file is put back and lens 7e runs.
5. **Given** a `/feat` design review, a `/feat` lens 7e or a `/fix` code review that left only such a rewrite, **When** its boundary is decided, **Then** the outcome is the same: put back, logged, run goes on.

---

### User Story 2 - Any other change still stops the run (Priority: P1)

A user can still trust the stop: a change a review made to a file that is not listed, or to a listed file holding work from before the review, is never silently undone or passed over.

**Why this priority**: putting files back is only safe if it can never destroy the run's work or hide a real change. It ships with User Story 1.

**Independent Test**: run a review boundary with an unlisted change, with a mix of listed and unlisted changes, with a listed file that had uncommitted changes before the review, and with a put-back that fails.

**Acceptance Scenarios**:

1. **Given** a review changed a file that is not listed, **When** the boundary is decided, **Then** the run stops with the reasons it gives today and the file is left as it is.
2. **Given** a review changed a listed file and an unlisted one, **When** the boundary is decided, **Then** the listed file is put back and logged, and the run stops naming only the unlisted path.
3. **Given** a listed file with uncommitted changes when the review started (modified, staged, deleted or untracked), **When** it changes again during the review, **Then** the run stops as today, naming it, and its content is left untouched.
4. **Given** a listed file with uncommitted changes when the review started, **When** the review leaves it alone, **Then** nothing is put back, logged or stopped for it.
5. **Given** a listed file that cannot be put back or removed, **When** the boundary is decided, **Then** the run stops as today, naming it.

---

### User Story 3 - A project sets its own list (Priority: P2)

A maintainer whose tools rewrite other files (a lock file, for example) writes them under `review:` `tool-rewrites:` in `.logistics.yml`, or writes `[]` to turn the behaviour off. Setup shows the list, and a wrong value stops the run before it starts.

**Why this priority**: other tools rewrite other files, and a project must be able to refuse the default; the default alone already delivers User Story 1.

**Independent Test**: run setup with no key, a written list, `[]` and each refused value, then run a review boundary under the resulting list.

**Acceptance Scenarios**:

1. **Given** `tool-rewrites: [go.work.sum, poetry.lock]` on the default branch, **When** a run is set up, **Then** setup shows that list and both files are handled as in User Story 1.
2. **Given** a written list without `go.work.sum`, **When** a review rewrites `go.work.sum`, **Then** the run stops as for any unlisted file.
3. **Given** `tool-rewrites: []`, **When** a review rewrites `go.work.sum`, **Then** the run stops and the file is left as it is.
4. **Given** no file or no key, **When** a run is set up, **Then** the list is `[go.work.sum]` and setup shows nothing about it.
5. **Given** an unknown key under `review:` or a refused value, **When** setup runs, **Then** the run stops before it starts, with the line number and a hint.
6. **Given** a run in progress, **When** the list changes on the default branch and the run is resumed, **Then** the run still uses the list it started with.
7. **Given** a run started before this feature, **When** it reaches a review boundary, **Then** it uses `[go.work.sum]`.
8. **Given** a listed path holding an invisible format character (a text-direction override, for example), **When** setup runs, **Then** the run stops before it starts, with the line number and a hint, and the character is not printed as is.

### Edge Cases

- More than 10 paths changed during a review: the decision to put back and to stop uses every changed path, not only those a message has room to print; the stop still shortens the paths it names as today, after the listed ones are taken out.
- The boundary also stops for another cause (a failed check, a missing or unreadable report): listed files are still put back and logged.
- The boundary asks for a reformatted report or a fresh reviewer: listed files are put back first, so the next review does not see them as earlier uncommitted changes.
- The review staged its change to a listed file: after the put-back the file has no uncommitted change, staged or not.
- A review turned a listed file into a symbolic link or a directory: the run never writes or deletes through a link or outside the worktree; if the file cannot safely be put back or removed, the run stops, naming it.
- One listed file cannot be put back while others can: the others are still put back and logged, and the run stops naming the failed one with any unlisted paths.
- A listed file that git ignores is never reported as changed: it is neither touched nor a cause to stop, as today. When a review makes git report one that was already there (it adds it by force, or changes or removes an ignore rule), the file is not removed and the run stops, naming it.
- A listed path that matches nothing in the repo has no effect.
- A review was interrupted before its boundary: its rewrite stays, and the next review counts it as an earlier uncommitted change (out of scope).

## Requirements *(mandatory)*

### Functional Requirements

**Putting files back**

- **FR-001**: After every reviewer batch of `/feat` (design review, code review, lens 7e) and `/fix` (code review), each listed file that changed during the review and had no uncommitted change when it started MUST be handled on its own: put back when it was changed or deleted, deleted when it was created during the review.
- **FR-002**: Each file handled MUST get exactly one Log line naming it and saying whether it was put back or removed.
- **FR-003**: When nothing else changed, the review MUST go on exactly as if the worktree were unchanged, lens 7e included.
- **FR-004**: When anything else changed too, the listed files MUST still be put back and the run MUST stop as today, naming only the other paths.
- **FR-005**: A listed file that had uncommitted changes when the review started MUST never be modified or deleted; when it changed again during the review, the run MUST stop as today.
- **FR-006**: A path that is not on the list MUST never be modified or deleted, and a change to it MUST always stop the run. No setting changes this or FR-005.
- **FR-007**: When a listed file cannot be put back or removed, the run MUST stop as today, naming it.
- **FR-008**: The decision MUST take every path that changed during the review into account, however many there are.
- **FR-009**: The put-back MUST happen within the boundary step the coordinator already runs: no new command for the coordinator and no new question for the user.

**The list**

- **FR-010**: `.logistics.yml` MUST accept an optional `tool-rewrites:` key under a `review:` section, holding a one-line list of exact file paths from the repo's top level. Without the file or the key the list is `[go.work.sum]`; a written list replaces the default; `[]` turns the behaviour off.
- **FR-011**: Setup MUST stop the run before it starts, with the line number and a hint, on an unknown key under `review:` and on a value that is not a one-line list of paths inside the repo, including an absolute path, a path containing `..`, a glob, a directory ending in `/`, and a path holding a control character or an invisible format character (zero-width or text-direction), so that the list setup shows is always the list the run uses.
- **FR-012**: Setup MUST read the key from the default branch's committed `.logistics.yml`, like the other settings, and MUST show the list in force when the file sets it.
- **FR-013**: The run MUST keep its list to its end, `resume` included, an empty list staying empty; a run started before this feature MUST use the default.
- **FR-014**: With no `review:` section and no change to `go.work.sum`, a run's output MUST be what it is today.

**Documentation**

- **FR-015**: The configuration documentation MUST describe the key, its default and what it never does (FR-005, FR-006), say that the key needs this release or later (older versions refuse an unknown top-level key and stop at setup), and have a line in that section's "I want to | See" table.

### Key Entities

- **Tool-rewrite list**: the exact file paths that tools may rewrite by themselves. Set per project in `.logistics.yml`, fixed for a run at setup, `[go.work.sum]` when not set, possibly empty.
- **Listed file change**: a listed file that differs after a review from what it was when the review started. It is handled (put back or removed, then logged) when the file was clean at the start, and stops the run otherwise.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A review whose only change is a rewrite of clean listed files causes 0 stops and 0 questions, and leaves 0 of the rewritten lines in the worktree (the 4 gates counted over 145 runs would not have occurred, provided the file was clean when each review started).
- **SC-002**: In 100% of cases where an unlisted path, or a listed file with earlier uncommitted changes, changed during a review, the run stops and that file's content is left as the review left it.
- **SC-003**: Every file put back or removed can be found in the run's Log, one line per file and per review that changed it.
- **SC-004**: A project that sets nothing needs no action to get the behaviour, and a project can turn it off with one setting.
- **SC-005**: 100% of refused values are reported at setup, before any agent runs, with the line to fix.

## Assumptions

- "Uncommitted change" means anything git reports for the file when the review starts: modified, staged, deleted or untracked.
- Listed paths are compared exactly as written; a path that is accepted but names no file (a leading `./`, an existing directory without `/`) has no effect.
- A "glob" is a path holding `*`, `?` or `[`, so a file whose name holds one of these cannot be listed.
- When the file writes `[]`, setup shows the list as empty, since the file sets it.
- The default being on for every project deliberately departs from epic #177's rule that leaving a key out keeps today's behaviour (brief, Constraints).
- Setup showing the list is enough protection against a list set by a repo the user didn't write: at worst a run undoes what a review changed in a clean file, or deletes a file that appeared while a review ran.

## Out of Scope

- Rewrites made while implementing, testing or shipping: they stay in the worktree, and so in the PR, as today.
- A rewrite left by a review interrupted before its boundary.
- Restoring a listed file to its content from the start of the review when it had earlier uncommitted changes.
- Globs and directories in the list.
- Preventing the rewrite (tool flags or environment variables for reviewers).
- `/tiny`, which takes no snapshot.

# Feature Specification: Gates set per reason

**Feature Branch**: `gate-reasons`

**Created**: 2026-12-28

**Status**: Draft

**Input**: Brief `specs/briefs/gate-reasons.md` (issue #161): code review decides the findings a project marks soft, by section or by why.

## Overview

Over 145 `/feat` and `/fix` runs, 59 gates stopped on a code-review finding and none was overruled. How much code review may decide without asking is a choice each project makes, and it differs by kind of finding. Today no setting reaches a finding: `soft` only removes the stop that the run's size adds. This feature (a) changes the default so the user is not asked twice per finding, (b) replaces the `gates:` notation with one that keys phases by name and gates by **reason**, and (c) lets a project mark finding reasons at code review `soft` or `hard`. It is a breaking change for any project with a `gates:` section. Leaning, decision, plain finding and own-answer finding are defined under Key Entities.

## Clarifications

### Session 2026-12-28

(none yet)

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Fewer, clearer stops at code review with no configuration (Priority: P1)

A user runs `/feat` or `/fix` in a project with no `gates:` section. Code review ends every finding with a leaning (apply or skip), so one "ok" at the gate takes them all, and the user is never asked twice for the same finding. A Security finding the reviewer wants fixed is fixed without a stop and listed in the PR.

**Why this priority**: it is the default every project gets, and it removes the friction seen in the run history (a stop on a Security `apply`, and a second ask per `user` finding).

**Independent Test**: run the review step on fixture reports with no `gates:` section and check which ones stop, what "ok" alone does, and what is logged.

**Acceptance Scenarios**:

1. **Given** no `gates:` section and a review whose findings are only plain `apply`/`skip` and Security `apply`, **When** the review step runs, **Then** the run goes on with no gate and the Security fix is listed in the state file's code-review Log line and in the PR body's code-review record.
2. **Given** a finding the reviewer could not decide (`user apply (<why>)` or `user skip (<why>)`), **When** the gate stops, **Then** "ok" alone takes its leaning (fixes `apply`, leaves `skip`) and `fix <id>` / `leave <id>` still override one finding.
3. **Given** a Security finding that would be left unfixed, **When** the gate stops, **Then** "ok" alone is refused for it and it needs its own `fix <id>` or `leave <id>`.
4. **Given** a finding with no valid recommendation, **When** the gate stops, **Then** "ok" alone is refused for it until it has its own answer.
5. **Given** reviewers that disagree on the same spot, a high-confidence bug the reviewer would skip, or an acceptance criterion not met (`/feat`), **When** the gate stops, **Then** each such finding carries a leaning (see FR-014) so "ok" can answer it.

---

### User Story 2 - A project marks finding reasons soft or hard (Priority: P1)

A maintainer writes, under `code-review` in `gates:`, section keys (`bugs`, `spec`, `standards`, `security`, `performance`, `cuts`, `readability`, `prose`) and why keys (`disagree`, `bug-skip`, `judgement`, `criterion`), each `soft`, `hard`, `auto` or a per-size mapping. Findings resolve by the rules in FR-009 to FR-013: for example prose and readability decisions are decided by the reviewer, while bugs on a large feature and reviewer disagreement still stop.

**Why this priority**: it is the capability the issue asks for; without it a project cannot choose.

**Independent Test**: feed the review step fixture reports and a gates configuration per case; check stop or go-on, the leaning taken and the log.

**Acceptance Scenarios**:

1. **Given** `prose: soft` and a `judgement` finding in the prose section, **When** the review step runs, **Then** the finding is decided by its leaning without a stop and logged; with `judgement: hard` added it stops.
2. **Given** `readability: soft` and `disagree: hard` and a disagreement finding in readability, **When** the review step runs, **Then** the run stops (a written `hard` beats a written `soft`).
3. **Given** `security: hard` and a Security `apply` finding, **When** the review step runs, **Then** the run stops (today's behaviour restored).
4. **Given** `security: soft` and a Security finding that would be left unfixed, **When** the review step runs, **Then** the run still stops and needs its own answer.
5. **Given** `code-review: { size: { large: soft }, bugs: { large: hard } }` under `feat`, **When** a plain bug finding appears on a small run and on a large run, **Then** only the large run stops on it, with the reason `bugs: hard (<id>)`.
6. **Given** `code-review: { size: hard }`, **When** the run reaches code review, **Then** it stops there and every finding is shown with its final rec; on `/feat` no `<key>: hard` or `need you` reason is listed while the size reason holds (a finding that needs its own answer is always named), on `/fix` they are listed.

---

### User Story 3 - One notation by phase name, with refusals that say the fix (Priority: P1)

A maintainer writes `gates:` with phases keyed by name (`/feat`: `specify`, `plan`, `design-review`, `tasks`, `implement`, `code-review`; `/fix`: `assess`, `fix`, `test`, `code-review`). Each phase is a mapping of reasons; `size` is the reason "this run is this size" and is accepted on every settable phase. Any old or invalid form is refused at setup, with its line and the exact replacement, before the run starts.

**Why this priority**: the notation is the contract of the other two stories, and the break must be a one-line edit for existing users.

**Independent Test**: parse configurations covering each refused form and each accepted form; check the message, line and hint, and the setup stop.

**Acceptance Scenarios**:

1. **Given** a phase key that is a number (`feat: { 7: hard }`), **When** setup reads it, **Then** it is refused with its line and the replacement (`code-review: { size: hard }`), per skill (`4` maps to `design-review` under `feat`, to `code-review` under `fix`).
2. **Given** a scalar value on a phase, **When** setup reads it, **Then** it is refused, with the hint to move it under `size:`.
3. **Given** a finding key under `design-review` or any phase but `code-review`, **When** setup reads it, **Then** it is refused.
4. **Given** `criterion` under `fix`, or any unknown key or value, **When** setup reads it, **Then** it is refused as unknown.
5. **Given** a valid configuration, **When** setup reports "Gates in force", **Then** the reason keys appear as written, by phase name.

---

### User Story 4 - The PR shows what was decided without the user (Priority: P2)

A PR reviewer sees, in the PR body's code-review record and in the state file's Log line, each decision taken without the user: id, section, why it was a decision, what was done (fixed or left) and the reviewer's why, so they can disagree there.

**Why this priority**: it is what makes a soft setting safe to use, but it matters only once decisions are taken silently.

**Independent Test**: run a review that resolves decisions `soft` and a Security `apply`; check the state file Log and the PR body text.

**Acceptance Scenarios**:

1. **Given** a decision resolved `soft`, **When** the PR body is written, **Then** it lists id, section, why, what was done and the reviewer's why.
2. **Given** a Security `apply` fixed without a stop, **When** the PR body is written, **Then** the item lists id, file and title only, with no exploit detail.
3. **Given** a decision made by the step itself, **When** it is logged, **Then** its why uses the fixed wording of FR-016.
4. **Given** `security: soft` and a Security `user apply (<why>)`, **When** it is resolved and logged, **Then** its record lists id, file, title and `fixed`, and the reviewer's why appears in neither the state file's Log nor the PR body.
5. **Given** a decision resolved `soft` whose fix the implementer reverted, **When** the PR body is written, **Then** its record's action reads `reverted (<why>)`, not `fixed`; a reverted Security fix taken without a stop also stops the run after the review fixes.

---

### Edge Cases

- A key is written `hard` for one size and absent for the other: a size left out is `auto`, so the default applies there.
- Two matching keys written `soft` and `hard` (a section and a why): `hard` wins; two written `soft`: the finding's leaning is taken.
- A section key's `soft` on a plain finding (not a decision): no effect, since plain findings never stop; docs say so.
- Unparsable review report, or a failed check: always stops, not configurable.
- A `gates:` section inherited from a repo the user did not write: it may soften any configurable reason, never the non-configurable ones, and setup shows what is in force.
- `criterion` under `feat` with a per-size mapping: allowed like any reason.
- Reviewers split 1-1 (`apply` vs `skip`): stops by default as a `disagree` decision, and resolves to `apply` when `disagree: soft`.
- Two reviewers on the same spot and section that lean the same way (both skip with different whys, or `apply` and `user apply (<why>)` with the same fix): one finding, the earlier one kept with its why; not a disagreement.
- A Security fix taken without a stop that the implementer reverts: the run stops after the review fixes (FR-025).
- `cuts: soft` or `judgement: soft` also lets through, on its leaning, a cut that deletes a test, a check or a file; docs say so.

## Requirements *(mandatory)*

### Functional Requirements

**Default behaviour (no `gates:` section)**

- **FR-001**: Every code-review finding MUST end with a leaning. A decision the reviewer cannot make MUST be written `user apply (<why>)` or `user skip (<why>)`; the workflow's own `user` cases MUST carry the leaning given in FR-014.
- **FR-002**: Decisions MUST still stop the run by default. At that gate "ok" MUST take every leaning (fix `apply`, leave `skip`, `user` findings included); `fix <id>` / `leave <id>` MUST still override one finding; no finding is asked a second time.
- **FR-003**: A Security finding that would be left unfixed, and a finding with no valid recommendation, MUST always stop and MUST each need its own answer; "ok" alone MUST be refused for them, whatever the configuration.
- **FR-004**: A Security finding with `apply` MUST be fixed without a stop and listed in the PR.

**Notation**

- **FR-005**: `gates:` MUST key phases by name in kebab-case, never by number: `/feat` `specify`, `plan`, `design-review`, `tasks`, `implement`, `code-review`; `/fix` `assess`, `fix`, `test`, `code-review`.
- **FR-006**: A phase MUST NOT take a value of its own: it MUST be a mapping of reasons, each `soft`, `hard`, `auto` or a per-size mapping (a size left out is `auto`). Every reason means the same: does it stop the run at this gate.
- **FR-007**: `size` MUST be accepted on every settable phase as the reason "this run is this size": `hard` = this size stops here, `soft` = the size adds no stop here.
- **FR-008**: `code-review`, under both skills, MUST also accept the section keys `bugs`, `spec`, `standards`, `security`, `performance`, `cuts`, `readability`, `prose` and the why keys `disagree`, `bug-skip`, `judgement`; `criterion` MUST be accepted under `feat` only.

**Resolution at code review**

- **FR-009**: A finding resolves in this order: (1) any matching key the project wrote as `hard` stops; (2) else any matching key written as `soft` takes the finding's leaning and logs it; (3) else the default: a decision (disagree, bug-skip, judgement, criterion) stops, a plain `apply`/`skip` finding does not.
- **FR-010**: A section key's `hard` MUST match every finding in that section, decision or not.
- **FR-011**: A section key's `soft` MUST match that section's decisions only; a why key's `soft` MUST match findings with that why in any section.
- **FR-012**: A reason with no key written MUST NOT count as `hard`; defaults apply only at step 3 of FR-009.
- **FR-013**: These MUST NOT be configurable (no key): a Security finding left unfixed, a finding with no valid recommendation, an unparsable report, a failed check.
- **FR-014**: The workflow's own decisions MUST carry these leanings: reviewers split `apply`/`skip` gives `apply`; two `apply` with different fixes give the fix of the earlier lens (7a, 7b ... 7f), the other logged as not taken; `bug-skip` gives the reviewer's skip; `criterion` is sent to the implementer as a fix. Only a leaning split, or two `apply` with different fixes, is a `disagree` decision.
- **FR-026**: Findings from different reports or lenses on the same spot and section with the same leaning (and, for `apply`, the same fix) MUST be merged into one, whatever their recs' whys: the later is dropped and the earlier kept with its rec and why. Findings from one report merge only on the same rec and fix, and a high-confidence Bugs skip is never dropped under a finding that is not one.
- **FR-015**: `size: hard` on `code-review` MUST stop the run there, every finding shown at that gate with its final rec. On `/feat` the `<key>: hard` and `need you` reasons MUST NOT be listed while the size reason holds; on `/fix` they are always listed; the reason naming findings that need their own answer is always listed.

**Record**

- **FR-016**: Each decision resolved `soft` MUST be listed once, as a decision record, in the state file's code-review Log line and in the PR body's code-review record (its own group, not repeated among the fixes applied or skipped): id, section, why it was a decision, what was done (`fixed`, `left`, or `reverted (<why>)` when the implementer reverted the fix) and the reviewer's why. A plain Security `apply` fixed without a stop MUST be listed among the fixes applied without asking. Every Security item, a Security decision resolved `soft` included, MUST keep today's form (id, file, title, what was done) with no reviewer's why and no exploit detail. Where the workflow itself decided, the logged why MUST be fixed wording: `reviewers disagree: <lens>'s fix taken, <lens>'s not` (or `apply taken over <lens>'s skip (<its why>)`), `bug-skip: reviewer's skip kept (<its why>)`, `criterion not met: sent to the implementer`.
- **FR-025**: A Security fix that went through without a stop (a plain `apply`, or a Security decision resolved `soft`) and that the implementer reports reverted MUST stop the run after the review fixes, with the reason `<ids> need their own answer`.
- **FR-017**: Setup's "Gates in force" line MUST show the reason keys as written, by phase name.

**Refusals and migration**

- **FR-018**: Setup MUST refuse, with the line and a hint, and the run MUST NOT start on: a phase number, a scalar on a phase, a finding key outside `code-review` (`design-review` included), `criterion` under `fix`, an unknown key or value.
- **FR-019**: A refusal for an old key MUST name the exact replacement per skill: `feat` `2` to `7` map to `specify`, `plan`, `design-review`, `tasks`, `implement`, `code-review`; `fix` `1` to `4` map to `assess`, `fix`, `test`, `code-review`; a scalar or size mapping moves under `size:`. Nothing in `.logistics.yml` besides `gates:` changes.

**Consistency across the product**

- **FR-020**: The reviewer's report format change (`user apply|skip (<why>)`), the review-findings rules, both skills and `/tiny` (which spawns the same reviewer) MUST change together and stay consistent. Both skills MUST list findings at a code-review gate in the review-findings rules' order. `/tiny`'s gate MUST also stop on a Security finding left unfixed and on a finding whose rec is not one of the four values.
- **FR-021**: The resolution MUST live in the step script, not in the coordinators.
- **FR-022**: Every existing fixture and documentation example using the numeric or scalar form MUST be migrated; the gates configuration docs, the workflow docs section on configuring gates and the answer-a-gate page MUST be rewritten to the new notation, saying that a section's `soft` covers decisions only, that on `/feat` finding reasons are not listed while the size reason holds (on `/fix` always), and, under `cuts` and `judgement`, that `soft` also covers cuts that delete a test, a check or a file.
- **FR-023**: The main commit MUST be marked as a breaking change; the closing reference for #161 goes in the PR body, never in a commit message.
- **FR-024**: The scripts MUST keep the shell constraints (Bash 3.2, no jq, no Python, shellcheck clean) and the parser MUST keep mapping names to the numeric cells the step script reads.

### Key Entities

- **Phase**: a named gate of `/feat` or `/fix`; holds a mapping of reasons.
- **Reason**: why a gate may stop the run; a size, a finding section or a finding why; has a value `soft`, `hard`, `auto` or a per-size mapping.
- **Finding**: a code-review item with id, section, leaning (`apply` or `skip`), whether it is a decision and, if so, its why.
- **Leaning**: `apply` or `skip`, taken from a finding's final rec (`apply` and `user apply` lean apply, `skip` and `user skip` lean skip); a finding with no valid recommendation has none.
- **Decision**: a finding that has a why: `disagree`, `bug-skip`, `judgement` or `criterion`.
- **Plain finding**: any finding that is not a decision.
- **Own-answer finding**: a Security finding left unfixed (leaning skip) or a finding with no valid recommendation; "ok" never answers it.
- **Decision record**: the id, section, why, action and reviewer's why of a decision resolved `soft` (a Security one: id, file, title and action).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With no `gates:` section, a review of only plain `apply`/`skip` and Security `apply` findings passes with zero stops and every Security fix listed.
- **SC-002**: With no `gates:` section, no finding needs to be answered twice: "ok" alone answers every finding except the two never-covered kinds (FR-003).
- **SC-003**: Every refused form (phase number, scalar, finding key outside `code-review`, `criterion` under `fix`, unknown key, unknown value) is refused at setup with its line and a replacement hint, 100% of cases covered by a test.
- **SC-004**: Each resolution rule (hard beats soft, section soft covers decisions only, why soft in any section, per-size cells, non-configurable kinds) has at least one test case that fails if the rule is broken.
- **SC-005**: Every decision resolved `soft` appears once in both the state file and the PR body with id, section, why, action and reviewer's why (a Security one with id, file, title and action only), and every plain Security `apply` fixed without a stop appears among the fixes applied without asking.
- **SC-006**: No fixture or documentation example in the repo uses the numeric or scalar form; lint and all offline test suites pass.

## Assumptions

- The reason keys for sections are the eight sections the reviewer already prints; no heading is renamed.
- A user answer of "ok" at a stopped gate takes leanings only for findings that have one; the two never-covered kinds are the only exceptions.
- Findings of `design-review` and the `tasks` CRITICAL/HIGH items keep today's behaviour; the notation allows reasons there later but this feature refuses them.
- A shared block for both skills' `code-review` is not written; each skill states its own.
- Only the YAML subset the hand-written parser already reads is supported (no anchors).
- `/tiny`'s own flow does not change beyond the reviewer's new recommendation format and its gate naming the two own-answer kinds (FR-020).
- Reviewers split 1-1 resolve to `apply`, because a found problem shipped unfixed by a silent decision is the worst outcome.

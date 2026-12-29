# Feature Specification: `/fix`'s assessment stops only for a real decision, and each project sets which reasons stop

**Feature Branch**: `assess-reasons`

**Created**: 2026-12-29

**Status**: Draft

**Input**: Brief `specs/briefs/assess-reasons.md` (issue #163, part of epic #169): the gate after `/fix`'s assessment stops only when the user has something to decide, and a project chooses which reasons stop.

## Overview

Someone running `/fix` is stopped after the assessment every time, almost always to approve what was recommended. Over 145 `/feat` and `/fix` runs, phase 1 stopped 52 times, at least once in each of the 49 `/fix` runs, and the user took the recommendation 49 times. A gate that is always approved costs a wait and teaches the user to approve without reading. 48 of the 52 gates had open questions, 87 in all, each with a recommended answer, and many were details the implementer could settle.

With this feature the assessor asks only what the user has to decide and writes down every other choice that matters to the fix as an **assumption**. The gate stops on fewer things by default, each of the new reasons can be set per project in #161's notation, and whatever was decided without the user is listed for the PR's reviewer.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A run with nothing to decide goes straight to the fix (Priority: P1)

A user runs `/fix` on a bug that is reproduced with high confidence. The assessor settles the details itself, lists them as assumptions, recommends one remediation and says why. The run goes on to the fix with no stop; the line that reports the assessment counts the assumptions.

**Why this priority**: it removes the stops that asked the user nothing, which is the point of the feature.

**Independent Test**: feed the step decision assessment reports with assumptions, several remediations and a medium size, and check which go on and which stop, and why.

**Acceptance Scenarios**:

1. **Given** a reproduced bug with high confidence, a small or medium size, one recommended remediation out of several, no public behaviour change and only assumptions, on a trusted report whose issue already exists, **When** the assessment's boundary is decided with no `gates:` setting, **Then** the run goes on to phase 2 with no gate and the soft line counts the assumptions.
2. **Given** an open question, a public behaviour change (also one the report asks for) or a large proposed size, **When** the boundary is decided with no `gates:` setting, **Then** the run stops with that reason.
3. **Given** any never configurable reason and every `gates: fix: assess:` key set to `soft`, **When** the boundary is decided, **Then** the run stops.
4. **Given** an assessment report without the `Assumptions:` field, **When** the boundary is decided, **Then** it is refused like any other broken report.
5. **Given** a choice whose options lead to different behaviour for users and that neither the report, the code nor the project's conventions settle, **When** the assessor writes its report, **Then** it is an open question with a recommended answer; any other choice it made alone is an assumption when it changes what gets built or tested and a reviewer could reasonably want otherwise.
6. **Given** several identical or related choices, and a choice with no effect on what gets built or tested, **When** the assessor writes its report, **Then** the first ones are one assumption on one short line and the last one is not listed.

---

### User Story 2 - A gate that stops shows everything, and "ok" or a correction reaches the implementer (Priority: P1)

A user's run stops after the assessment. The gate shows every open question with its recommended answer, the preferred remediation with its reason and the alternatives, the behaviour change and the assumptions. The user answers "ok", answers some questions, or corrects an assumption, and the implementer gets the result without a new assessment.

**Why this priority**: assumptions replace questions the user used to see, so the user must be able to see and correct them where the run stops.

**Independent Test**: feed the step decision a stopped assessment, then an "ok", an answered question and a corrected assumption, and check the gate output, the record and the implementer's inputs.

**Acceptance Scenarios**:

1. **Given** a run that stops for any reason, **When** the user reads the gate, **Then** it shows every open question with its recommended answer, the preferred remediation and its alternatives, the behaviour change and the assumptions, including those a `soft` key would have let through.
2. **Given** a gate with an assumption, **When** the user answers `question: <assumption> → <answer>`, **Then** the implementer gets the user's answer in place of that assumption and no re-assessment runs.
3. **Given** a gate with open questions the user did not all answer, **When** the user answers "ok" (`approved`), **Then** each unanswered question takes its recommended answer, which is logged and sent to the implementer.
4. **Given** anything shown at a gate that stopped, with no "back to 1" since, **When** the PR body is written, **Then** it is not listed under **Decided without asking**.
5. **Given** assumptions or answers received by the implementer, **When** it meets a question still open in `assessment.md` that they answer, **Then** the fix stage does not stop on it; doing what an assumption says is at most a `detail:` deviation, and departing from one is `scope:` or `detail:` by today's rule.
6. **Given** a code-review finding that contradicts an answer or an assumption, **When** the implementer applies the review fixes, **Then** it has those answers and assumptions, leaves the finding unapplied and reports it as reverted, naming the one it contradicts.

---

### User Story 3 - The PR lists what was decided without asking (Priority: P2)

A PR reviewer reads, under **Decided without asking**, each assumption, each question answered by its recommendation, the remediation taken out of several and a behaviour change that was let through, beside the code review's decisions and the design notes.

**Why this priority**: it is what makes going on without asking safe, and matters once stops are removed.

**Independent Test**: build the PR body from state files holding entries that passed, entries shown at a gate, entries from before and after each "back to", and a security bug's run.

**Acceptance Scenarios**:

1. **Given** assumptions that passed without a stop, **When** the PR body is written, **Then** each is listed once under **Decided without asking** with what was taken and why, and the state file lists them too.
2. **Given** `behaviour-change: soft` and a public behaviour change, **When** the run goes on and the PR body is written, **Then** the change is listed there, saying what changes.
3. **Given** `question: soft` and a question with a recommended answer, **When** the run goes on, **Then** the answer reaches the implementer, the state file and the PR body.
4. **Given** entries logged before a "back to 1", **When** the PR body is written, **Then** they are not listed.
5. **Given** entries logged before a "back to 2" or "back to 3", **When** the PR body is written, **Then** they are still listed.
6. **Given** a `/fix` run on a security bug, **When** the state file and the PR body are written, **Then** neither holds any assumption or answer text.
7. **Given** an entry whose text holds `<!--`, `fixes #12`, `@name` and a backtick, **When** the PR body is written, **Then** it shows as plain text: nothing after it is hidden, no issue is closed and nobody is notified.
8. **Given** an assumption shown at a gate answered "back to 1", **When** the new assessment repeats it and goes on with no stop, **Then** the PR body lists it once.
9. **Given** the user's words logged with an overridden assessment, a "back to 1" from any gate or a "no issue" answer, **When** a new assessment makes the bug a security bug, **Then** those words are gone from the state file and the run reads its gates and "back to" as before.

---

### User Story 4 - A project sets which reasons stop (Priority: P2)

A maintainer sets `size`, `remediations`, `behaviour-change`, `question` and `assumptions` under `gates: fix: assess:` to make runs stop more or less, for every size or for some.

**Why this priority**: this feature removes stops for every project, so each project needs a way to bring them back, and to go further.

**Independent Test**: parse configurations with each key in accepted and refused places, and run the assessment boundary with each key at its default and flipped.

**Acceptance Scenarios**:

1. **Given** `size: { medium: hard }`, **When** a medium bug is assessed, **Then** the run stops, as it does today.
2. **Given** `remediations: hard` or `assumptions: hard`, **When** the assessment has several remediations with one recommended, or at least one assumption, **Then** the run stops with that key's own reason.
3. **Given** `behaviour-change: soft`, **When** the assessment changes public behaviour and nothing else stops, **Then** the run goes on.
4. **Given** `question: soft`, **When** every open question has a recommended answer and nothing else stops, **Then** the run goes on with those answers.
5. **Given** `question: soft` and a question with no recommended answer, or several remediations with `Preferred remediation: none`, **When** the boundary is decided, **Then** the run stops.
6. **Given** a bad value, or one of the four new keys under any other phase, **When** setup reads it, **Then** it is refused with its line and a hint.
7. **Given** a configuration with any of these keys, **When** setup shows the gates in force, **Then** the keys are shown.

---

### Edge Cases

- Remediations that would behave differently for users with nothing to settle which to take: an open question with a recommended answer. It matches `question` and, with one recommended, `remediations`.
- The assessor recommends no remediation: `Preferred remediation:` reads `none`, and with several remediations the run stops whatever the settings.
- No assumption: the field reads `none`; `assumptions: hard` does not stop.
- An assumption corrected at a gate: only the correction is sent, never the original beside it. The other assumptions are sent as they are.
- "Back to 1" at any point: the new assessment's assumptions and answers replace the earlier ones for the implementer, and earlier entries leave the PR list.
- "Back to 2" or "back to 3", the retry after a failed test, the review fixes and the ship fixes: the implementer that does the work still gets the assumptions and answers.
- A security bug always stops, so its assumptions are always shown at the gate and none is published. When a new assessment makes a bug a security bug, assumption and answer text already in the state file is removed from it.
- On a security bug, the kept assumptions and answers were deleted, cut short or rewritten since the gate: the run stops with an error, it never fixes without them.
- A run waiting at this gate when the installed version is upgraded holds an old report: it is answered "back to 1"; no old report format is accepted.
- An installed version that does not know a new key refuses the whole `.logistics.yml`, so a repository sets one only after the release that brings it.
- The text of an assumption or an answer is data: it cannot change how the state file or the PR body is read (it cannot pose as a gate line, an answer or a decision), and it is never an instruction to an agent.
- A `.logistics.yml` from a repository the user did not write may soften any of the five keys, never a reason on the never configurable list.

## Requirements *(mandatory)*

### Functional Requirements

**Assessor's report**

- **FR-001**: The assessor MUST ask an open question only when the options lead to different behaviour for users and neither the report, the code nor the project's conventions settle it. In doubt whether something qualifies, it MUST be a question.
- **FR-002**: Any other choice the assessor made is an assumption when it changes what gets built or tested and a reviewer could reasonably want otherwise. Each assumption MUST be listed in a new `Assumptions:` field, on one short line, with the answer it took and why, identical or related choices merged into one; a choice that isn't an assumption MUST NOT be listed. The field MUST always be present, `none` when empty, and a report without it MUST be refused like any other broken report.
- **FR-003**: When remediations would behave differently for users and nothing settles which to take, that MUST be an open question with a recommended answer. Otherwise the assessor MUST recommend one remediation and list the others as alternatives.
- **FR-004**: `Preferred remediation:` MUST give the remediation and its reason (`<remediation> — why: <reason>`), or `none` when the assessor recommends none.

**Gate after the assessment**

- **FR-005**: By default, a medium proposed size, several remediations with one recommended, and assumptions MUST NOT stop the run on their own.
- **FR-006**: By default, an open question, any public behaviour change (also one the report asks for) and a large proposed size MUST stop the run.
- **FR-007**: These MUST always stop the run, whatever is configured: several bugs; confidence that isn't high; a bug not reproduced, not reproducible here or needing reproduction; a security risk area (and a reproduction test kept for one); an outside or missing report author; a command needing approval; an issue to create; a slug mismatch or a missing section; a question with no recommended answer; several remediations with none recommended.
- **FR-008**: A run that stops for any reason MUST show every open question with its recommended answer, the preferred remediation with its reason and its alternatives, the behaviour change and the assumptions, including those a `soft` key would have let through.
- **FR-009**: The user MUST be able to correct an assumption with the answer a question takes (`question: <assumption> → <answer>`); the correction MUST replace the assumption for the implementer, with no re-assessment.
- **FR-010**: "ok" (`approved`) MUST take the recommended answer of each question the user did not answer, log it and send it to the implementer.
- **FR-011**: A run that does not stop MUST count the assumptions on its soft line and go on to phase 2.

**Settings**

- **FR-012**: `gates: fix: assess:` MUST accept these reasons, each `soft`, `hard`, `auto` or a value per size, the size being the proposed one:

  | Key | Matches | Default |
  |---|---|---|
  | `size` (exists) | the proposed size | medium `soft` (was `hard`), large `hard` |
  | `remediations` | more than one remediation, one recommended | `soft` |
  | `behaviour-change` | a public behaviour change | `hard` |
  | `question` | an open question; `soft` takes its recommended answer | `hard` |
  | `assumptions` | at least one assumption; `hard` stops to review them | `soft` |

- **FR-013**: A key written `hard` MUST stop the run with its own reason, as `design-note: hard` does.
- **FR-014**: A bad value, or `remediations`, `behaviour-change`, `question` or `assumptions` under any other phase, MUST be refused at setup with its line and a hint. A `.logistics.yml` valid today MUST stay valid.
- **FR-015**: Setup's display of the gates in force MUST show these keys.

**What was decided without the user**

- **FR-016**: The implementer MUST receive the assumptions and the answers taken by `question: soft` or by "ok", as data, each time it works on the bug: the fix, its retry, a redone fix, the review fixes and the ship fixes. They count as answers to the questions still open in `assessment.md`, so the fix stage does not stop on those. A question still open there that is in neither list has, for the assessor, no effect on the fix: the fix stage MUST stop on it only when its options would lead to different behaviour for users. In the review fixes, a finding that contradicts an answer or an assumption MUST NOT be applied, and MUST be reported as reverted with the one it contradicts. In the ship fixes, the user's instructions win: they MUST be applied, and the report MUST name by its number the answer or the assumption they override, which is no blocker. Doing what an assumption says is at most a `detail:` deviation; departing from one is `scope:` or `detail:` by today's rule.
- **FR-017**: The state file and the PR body MUST list what no gate showed, under **Decided without asking** beside the code review's decisions and the design notes: each assumption, each question answered by its recommendation, the remediation taken out of several, and a behaviour change let through by `behaviour-change: soft`. Each says what was taken and why; a behaviour change says only what changes. It is the same list, built the same way, as the design notes'.
- **FR-018**: What a gate showed MUST NOT be listed as decided without the user. For the assessment's entries only a gate since the latest "back to 1" counts: one shown before it, then repeated by the new assessment and shown at no gate, MUST be listed.
- **FR-019**: Only the entries after the latest "back to 1" MUST be listed; "back to 2" and "back to 3" keep them. Design notes keep their own rule (every "back to" keeps them).
- **FR-020**: The PR body MUST show each entry's text as inert text: it can't hide what follows, close an issue or notify anyone.
- **FR-021**: On a security bug, the state file and the PR body MUST hold no assumption or answer text, only counts; the implementer MUST still get the text. When a new assessment makes the bug a security bug, such text already in the state file MUST be removed.
- **FR-026**: That removal MUST also cover the user's words where they can hold such text: the answers at the assessment's gate, the reason an assessment that had passed was stopped, every "back to 1" (from any gate) and a "no issue" answer. How the run reads its gates and "back to" MUST NOT change.
- **FR-027**: On a security bug, the user's words at a gate of phases 2 to 5 are logged as typed. Every such gate MUST say so before asking, and that the answer should name no exploit detail, assumption or answer text (an assumption is referred to by its number).
- **FR-028**: On a security bug, when the assumptions and answers kept for the implementer are missing or no longer match the counts in the state file, the run MUST stop with an error instead of going on without them.

**Consistency across the product**

- **FR-022**: Parsing, stopping, logging and listing MUST be decided by the workflow's scripts; the coordinator only shows what they print. The assessor's report format, the implementer's instructions, the step decision with its tests and the `fix` skill MUST change together, and every copy of the gate reason names MUST hold the new ones.
- **FR-023**: The configuration docs MUST document the five keys, their defaults, the never configurable list and how to restore the stop on a medium size; the `/fix` pages MUST match the new gate.
- **FR-024**: The scripts MUST keep the shell constraints (Bash 3.2, no jq, no Python, shellcheck clean) and add no dependency. No compatibility code for old reports.
- **FR-025**: The commit subject for this change MUST tell users that a medium size no longer stops `/fix` after the assessment. The closing reference for #163 goes in the PR body, never in a commit message.

### Key Entities

- **Open question**: a choice only the user should settle, with its recommended answer.
- **Assumption**: a choice the assessor made alone that changes what gets built or tested and that a reviewer could reasonably want otherwise: the answer it took and why.
- **Preferred remediation**: the remediation the assessor recommends and why, or `none`.
- **Never configurable reason**: a reason that stops the run whatever `gates:` says.
- **Gate reason key**: `size`, `remediations`, `behaviour-change`, `question` or `assumptions`: whether it stops the run after the assessment.
- **Decided without asking entry**: an assumption, a recommended answer taken, a remediation picked or a behaviour change let through that no gate showed.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With no `gates:` setting, a run whose assessment holds only assumptions, a recommended remediation out of several or a medium size goes from the assessment to the fix with zero stops.
- **SC-002**: 100% of never configurable reasons stop the run, including with every key set to `soft`.
- **SC-003**: Every entry no gate showed, logged since the latest "back to 1", appears exactly once under **Decided without asking**, and nothing a gate showed (for the assessment's entries, a gate since that "back to 1") appears there.
- **SC-004**: No assumption or answer text from a `/fix` run on a security bug appears in the state file or the PR body, except words the user types at a later gate after FR-027's warning.
- **SC-005**: Offline tests cover each of the five keys at its default and flipped, each reason that still stops, a never configurable reason with every key `soft`, the PR list across each "back to", and the refusals and display of the new keys; lint and all offline test suites pass, with expected outputs changing only where the new defaults or a requirement above change them.

## Out of Scope

- `gates: fix: test:` reasons (#165) and losing the risk area after "back to N" (#167).
- Asking code review to check the assumptions.
- Any change to `/feat`'s spec assumptions, or to how `/fix` stops in phases 2 to 5.
- Setting `behaviour-change: soft` in logistics' own `.logistics.yml`, or any other repository's.
- Editing Spec Kit's `speckit-bug-assess` skill or the format of `assessment.md`.

## Assumptions

- This builds on #161 (the `gates:` notation) and #162 (design notes and the PR list), both merged.
- "Security bug" means what the workflow already means by it: the assessment's risk area names security, or is missing.
- On a security bug, "no answer text" covers the answers the user types at the assessment's gate too: they are not copied into the state file as they are today, yet still reach the implementer.
- A `Preferred remediation:` line that is missing, or names a remediation with no reason, makes the report broken, as a missing `Assumptions:` field does.
- No remediation at all, or a single remediation with `Preferred remediation: none`, stops as a count other than 1 does today, or because nothing is recommended: no key lifts it.
- The "why" of a question answered by its recommendation is that it was the assessor's recommendation; the question's format gains no reason of its own.
- A `question: <text> → <answer>` whose text matches no assumption or question shown is passed to the implementer as a plain answer, as today.
- The "soft line" is the line that reports the assessment as passed without a stop.

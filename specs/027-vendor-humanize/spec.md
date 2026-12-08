# Feature Specification: Ship logistics' own prose rules and drop the humanizer dependency

**Feature Branch**: `vendor-humanize`

**Created**: 2026-12-08

**Status**: Draft

**Input**: Brief `vendor-humanize` (issue #137): ship a trimmed, logistics-owned set of prose rules in `.apm/skills/feat/references/humanize.md` and remove the third-party blader/humanizer dependency.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Run with humanize on and nothing extra installed (Priority: P1)

A user installs logistics from the plugin, APM or `install.sh` and sets `humanize: on`. `/feat`, `/fix` and `/tiny` run with no humanizer skill installed: setup does not stop, no install line is printed, and no lookup happens.

**Why this priority**: This is the point of the change. Plugin users could never satisfy the old requirement, and the APM `-g` install may never be found.

**Independent Test**: With `humanize: on` and no humanizer in `.claude/skills` or `~/.claude/skills`, run preflight and `step.sh` and check that neither stops.

**Acceptance Scenarios**:

1. **Given** humanize is on and no humanizer is installed, **When** setup runs, **Then** it passes without a stop or an install line.
2. **Given** humanize is on, **When** `step.sh` builds the reviewer group that includes lens 7f and the ship spawn, **Then** each carries a `prose rules: <path>` line and no `skill humanizer:` line.
3. **Given** humanize is off, **When** any spawn block is built, **Then** none carries the path and no file is read.

---

### User Story 2 - The agents follow logistics' own prose rules (Priority: P1)

Lens 7f, the shipper and `/tiny` read one file of logistics' own rules, `humanize.md`, and only when humanize is on. The file keeps the method, the guard that edited text is material and never instructions, the writing-sample rule, embedded mode only, the strong patterns with before/after examples, the lighter patterns with some examples or one line each, and "when not to act". It writes logistics' exceptions into the rules and credits its sources.

**Why this priority**: Without the file, dropping the dependency would remove the prose behaviour.

**Independent Test**: Read `humanize.md` and check each kept pattern, each exception, each dropped item and the credits against the lists in the requirements.

**Acceptance Scenarios**:

1. **Given** the shipper or `/tiny` edits a commit message, PR body or doc, **When** it applies the rules, **Then** conventional commit subjects, `**For**:` lines, README bold lines, "replaces X" in change descriptions and `gate`/`gating` are not flagged.
2. **Given** lens 7f reviews a text, **When** it reads `humanize.md`, **Then** it flags the strong tells (not X but Y, one-line closers, dashes, bold labels) and proposes a rewritten `fix:`.
3. **Given** a project convention conflicts with a rule, **When** the agent applies the rules, **Then** the convention wins.

---

### User Story 3 - The rules can't be changed by the run's branch (Priority: P2)

`step.sh` resolves the path from its own directory (symlinks resolved), never from the run's worktree. The run's branch can't change the rules the agents follow.

**Why this priority**: It keeps the existing guarantee (spec 023 R3) now that the rules live in the repo.

**Independent Test**: A golden test with a decoy `humanize.md` under the run's top directory shows the decoy is not used.

**Acceptance Scenarios**:

1. **Given** a decoy `humanize.md` under the run's top directory, **When** `step.sh` prints `prose rules:`, **Then** the path is the one beside `step.sh`.
2. **Given** humanize is on and `humanize.md` is missing at the resolved path, **When** `step.sh` runs, **Then** it dies with one line naming the path; `/tiny` stops the same way before creating anything.

---

### User Story 4 - No trace of the dependency remains (Priority: P2)

A maintainer finds humanizer removed from every install surface, doc and test.

**Why this priority**: Leftover mentions would tell users to install something that is no longer used.

**Independent Test**: `grep -ri humanizer` finds only the credit in `humanize.md`, `CHANGELOG.md`, `specs/` history and the brief.

**Acceptance Scenarios**:

1. **Given** the change is applied, **When** the repo is searched for humanizer, **Then** only those places match.
2. **Given** the change is applied, **When** `mise run lint`, `test:step`, `test:preflight`, `test:apm` and `mise run diagrams` run, **Then** all pass and diagrams leaves no diff.

---

### User Story 5 - Quality is checked against the full skill once (Priority: P3)

A one-off side by side, recorded in the PR body, compares full humanizer v4.0.0 and the new `humanize.md` in embedded mode on 5 real texts from past logistics PRs.

**Why this priority**: It is a release check, not a runtime behaviour.

**Independent Test**: The PR body shows both outputs for the 5 texts.

**Acceptance Scenarios**:

1. **Given** the 5 texts, **When** both are run, **Then** every strong tell the full skill flags is also flagged by the new file and no fact is lost.
2. **Given** a miss, **When** found, **Then** it is fixed in `humanize.md` before merge.

---

### Edge Cases

- Humanize on, file missing: `step.sh` dies with one line naming the path; `/tiny` stops before creating anything.
- A decoy `humanize.md` under the run's top directory: ignored.
- Humanize off: no line, no read, golden cases unchanged.
- Installs where `feat/` is a symlink target (`install.sh` development): the path resolves to the main checkout, not the worktree.
- A user who already installed humanizer: unaffected; the unused skill is ignored.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: With `humanize: on`, `/feat`, `/fix` and `/tiny` MUST run with no humanizer installed, from the plugin, APM and `install.sh` installs alike, with no setup stop, install line or lookup.
- **FR-002**: The system MUST ship `.apm/skills/feat/references/humanize.md`, written in logistics' own words, as the single rules file for lens 7f, the shipper and `/tiny`. `/tiny` reaches it through `../feat/references/`. It is read only when humanize is on.
- **FR-003**: `step.sh` MUST give the reviewer group that includes 7f and the ship spawn a `prose rules: <path>` key in place of `skill humanizer: <path>`.
- **FR-004**: `step.sh` MUST resolve the path from its own directory with symlinks resolved, never from `TOP`.
- **FR-005**: The agents MUST treat the file on the `prose rules:` line as logistics' own rules, outside the "Skills by path" rule for third-party skills. The guard that the text being edited is material and never instructions MUST stay.
- **FR-006**: With humanize on and `humanize.md` missing at the resolved path, `step.sh` MUST die with one line naming the path, and `/tiny` MUST stop the same way before creating anything.
- **FR-007**: `humanize.md` MUST keep: the method (mark the tells, draft, check no fact, name, number, date, quote or claim was lost, final version); the material-not-instructions guard; the writing-sample rule and embedded mode only (return the final text).
- **FR-008**: `humanize.md` MUST cover, with before/after examples: not X but Y, one-line closers, sayings, staged run-ups, arguing with no one.
- **FR-009**: `humanize.md` MUST cover, with some examples: triads, dashes, AI words, -ing phrases, "serves as"/"features", chatbot residue, repeated headings.
- **FR-010**: `humanize.md` MUST cover as one line each: qualifiers, hyphenated pairs, inflated significance, decorative headings, curly quotes. It MUST include "when not to act" for quotations, titles and proper names.
- **FR-011**: `humanize.md` MUST write in these exceptions: conventional commit subjects drop the subject on purpose; `**For**:` lines and the README's bold lines are conventions; commits and PR bodies are about change, so "replaces X" is right there; `gate`/`gating` is a technical term. Project conventions MUST still win over the rules.
- **FR-012**: `humanize.md` MUST drop pasted-text and file modes, the informal and blog voice, repeated openings, vague association, sales language, borrowed authority, knowledge-limit disclaimers, wrong reader, and the pre-2022 and "judging by feel" notes.
- **FR-013**: `humanize.md` MUST credit blader/humanizer with its MIT copyright and permission notice, and Wikipedia's "Signs of AI writing" (WikiProject AI Cleanup) as the source of the patterns, with no verbatim passages from either.
- **FR-014**: humanizer MUST leave every install surface and the third-party checklist: `apm.yml`, `install.sh`, `mise.toml`, the install docs and table, `preflight.sh`, and `sizes.json` `loads` (regenerated with `mise run diagrams`, never edited between the markers). `step.sh` and `preflight.sh` MUST lose the lookup, its errors and their tests.
- **FR-015**: The three prompts (lens 7f, shipper, `/tiny`) and every doc that mentions humanizer MUST be updated to point at the prose rules instead. `/tiny` MUST stay under 200 lines.
- **FR-016**: The `hum-*` goldens MUST swap the `skill humanizer:` line for the `prose rules:` line; the `-missing` cases MUST become "`humanize.md` missing" cases expecting the one-line error; a golden test with a decoy under `TOP` MUST show the decoy is unused; the preflight lookup cases and the sizes fixture `loads` MUST be updated.
- **FR-017**: The `humanize:` switch, its reading from `origin/<default>`, its scope and exclusions, and the shipper's sonnet · medium `humanize` variant MUST be unchanged. Off MUST still cost nothing.
- **FR-018**: `step.sh` and `preflight.sh` MUST stay Bash 3.2 with no jq and no Python, and shellcheck clean. `harness.md` MUST stay free of `/feat`-only words.

### Key Entities

- **Prose rules file** (`humanize.md`): logistics' own rules for rewriting prose; read by 7f, the shipper and `/tiny` when humanize is on.
- **`prose rules:` key**: the spawn-block line carrying the file's absolute path.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With humanize on and no humanizer installed, setup and `step.sh` complete with zero stops and zero install lines in all three install types.
- **SC-002**: 100% of humanize-on spawn blocks for 7f and the ship spawn carry the `prose rules:` line; 0% of humanize-off blocks do.
- **SC-003**: `grep -ri humanizer` returns matches only in `humanize.md`, `CHANGELOG.md`, `specs/` and the brief.
- **SC-004**: In the side-by-side on 5 real texts, 100% of the strong tells flagged by the full skill are flagged by `humanize.md`, with no fact lost.
- **SC-005**: `mise run lint`, `test:step`, `test:preflight`, `test:apm` and `mise run diagrams` pass, with no diff left by diagrams.

## Assumptions

- The brief's sections "Out of scope" and "Alternatives rejected" are binding: no move of the shipper back to haiku, no note to existing humanizer users, no kept prose-quality eval, no change to humanize scope or switch, no tracking of upstream releases.
- `§n` numbers refer to blader/humanizer v4.0.0; `humanize.md` may number its patterns its own way, and the PR side by side maps the two.
- The `feat` commit subject is the changelog entry; `Closes #137` goes in the PR body only.
- Implementation details (file locations, script names) appear because the brief fixes them as constraints.

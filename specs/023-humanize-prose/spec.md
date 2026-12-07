# Feature Specification: Humanize the prose logistics writes in a project

**Feature Branch**: `humanize-prose`

**Created**: 2026-12-07

**Status**: Draft

**Input**: User description: "Humanize the prose logistics writes in a project, opt-in, via blader/humanizer" (brief: `specs/briefs/humanize-prose.md`, issue #123)

## Overview

The prose logistics writes into a project reads like AI wrote it: not-X-but-Y contrasts, forced triads, one-line closers, inflated words. It covers documentation pages the run creates or edits, commit subjects and bodies, and the PR title and body. The project owner reads and publishes all of it. The humanizer skill (blader/humanizer, pinned at v4.0.0) finds and removes these tells without changing what the text says.

Terms from humanizer's own text: **embedded mode** returns only the final text (humanizer's mode for a PR, a commit message or a document); **file mode** reads a whole file and writes it back; a **writing sample** is the surrounding unchanged text humanizer matches (its Voice section); **section A** is humanizer's first pattern group, "Staging instead of stating" (not-X-but-Y contrasts, one-line closers).

A project cannot turn it on by itself, because the agents that write cannot call skills. This feature wires humanizer into `/feat`, `/fix` and `/tiny`, and each project decides whether it runs, with one key in its `.logistics.yml`. Off, nothing changes.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Opt in and keep everything unchanged when off (Priority: P1)

A project owner adds `humanize: on` to the project's `.logistics.yml`. Runs of `/feat`, `/fix` and `/tiny` then apply humanizer. A project without the key, or with any other value, sees no difference: same spawns, same models, same efforts, no extra token.

**Why this priority**: The switch gates every other story, and "off changes nothing" is the safety guarantee that lets the feature ship.

**Independent Test**: Run the step and preflight tests with the key absent, set to another value, nested (setup stops), and set to `on` in several spellings. Off output is identical to today's; on output shows the changes in the other stories.

**Acceptance Scenarios**:

1. **Given** a project whose `.logistics.yml` on the default branch has a top-level `humanize: on`, **When** a run starts, **Then** humanize is on for the whole run.
2. **Given** `humanize: "On"`, `humanize: 'ON'` or `humanize: on # comment`, **When** the value is read, **Then** it counts as on.
3. **Given** the key absent, `humanize: off`, `humanize: yes` or an empty value, **When** the value is read, **Then** it counts as off; **given** `humanize:` nested under another key, **when** setup checks run, **then** a nested `humanize:` is never read: setup stops on it as on any unknown nested key.
4. **Given** the key is on only in the run's branch and not committed on `origin/<default>`, **When** the run starts, **Then** it counts as off, so a branch edit cannot flip it mid-run.
5. **Given** humanize is off, **When** any spawn block is printed, **Then** it is identical to today's: no lens 7f, no `/fix` row 4e, the ship spawn on haiku · medium with no `skill humanizer:` line, and humanizer is never checked for.

---

### User Story 2 - Stop early when humanizer is missing (Priority: P1)

With humanize on and humanizer not installed, the run stops before it starts, printing the install line, the same way a missing lens skill does today.

**Why this priority**: A run that silently skips the check would give AI-sounding docs while the owner believes they are checked.

**Independent Test**: Run preflight with `humanize: on` and humanizer absent; it stops and prints the install line. With humanizer present, or with humanize off, it proceeds.

**Acceptance Scenarios**:

1. **Given** humanize on and humanizer missing, **When** setup checks run, **Then** they stop with: `npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y`.
2. **Given** humanize off and humanizer missing, **When** setup checks run, **Then** they pass and do not mention humanizer.
3. **Given** humanize on and humanizer installed, **When** setup checks run, **Then** they pass.

---

### User Story 3 - Review prose added to documentation (lens 7f, `/feat` phase 7) (Priority: P1)

With humanize on, the code reviewer gains lens 7f Prose. It reads humanizer by path and reviews the prose the run added or changed in the project's documentation: changed lines and the sections around them, never whole files. Findings go to the code review gate like those of 7b to 7e, and the implementer applies the accepted ones.

**Why this priority**: The implementer writes most documentation edits, and nothing reviews that prose today.

**Independent Test**: The step tests show lens 7f in 7e's group at every size. A manual sample run on a docs-changing diff shows `Prose (7f)` findings at the gate.

**Acceptance Scenarios**:

1. **Given** humanize on, **When** phase 7 spawns are printed at small, medium and large, **Then** 7f sits in the same spawn as 7e (small `[7c,7d,7e,7f]`, medium and large `[7e,7f]`), with a `skill humanizer: <path>` line, and no extra spawn.
2. **Given** a run whose diff changes documentation prose, **When** the reviewer reports, **Then** a `Prose (7f)` section lists findings, each pointing at a changed line, each with `rec:`.
3. **Given** accepted 7f findings, **When** the implementer applies them, **Then** no line outside the change is rewritten: each finding is re-found by the quote of its original line's first words, and one whose quote no longer matches near its `at:` is not applied and is reported `reverted`.
4. **Given** a diff that changes only code, **When** the reviewer reports, **Then** `Prose (7f)` is present and reports no findings.
5. **Given** a diff that changes agent-instruction files (`CLAUDE.md`, `AGENTS.md`, skill or agent prompts), generated files or regions, `CHANGELOG.md`, or test fixtures and expected outputs, **When** the reviewer reports, **Then** `Prose (7f)` has no finding on them.

---

### User Story 4 - Humanize the shipper's own text (`/feat` phase 8, `/fix` phase 5) (Priority: P1)

With humanize on, the shipper gets humanizer's path and runs on sonnet · medium instead of haiku · medium. It applies humanizer in embedded mode only, to text it writes itself: doc entries, commit subjects and bodies, and the PR `Summary:`. It never uses file mode and never rewrites lines it did not write. The review record copied into the PR body keeps its format and is not humanized.

**Why this priority**: The commit messages and PR text are what the owner publishes, and no review sits after the shipper.

**Independent Test**: The step tests show the ship spawn with sonnet · medium and the `skill humanizer:` line when on, and byte-identical to today's when off. A manual sample run shows none of humanizer's section A patterns in the PR body and commit messages.

**Acceptance Scenarios**:

1. **Given** humanize on, **When** the ship spawn block is printed for `/feat` phase 8 or `/fix` phase 5, **Then** it names sonnet · medium and has a `skill humanizer: <path>` line.
2. **Given** humanize off, **When** the ship spawn block is printed, **Then** it is byte-identical to today's: haiku · medium, no `skill humanizer:` line.
3. **Given** the shipper writes a commit message and a PR `Summary:`, **When** it finishes, **Then** both went through humanizer in embedded mode.
4. **Given** the review record in the PR body (findings lists with `— at:`/`— rec:` separators, not-run lines, group labels), **When** the shipper copies it, **Then** its format is unchanged.

---

### User Story 5 - Review `/fix` prose (row 4e) (Priority: P2)

With humanize on, `/fix` phase 4 adds row 4e, the same lens 7f, on sonnet · medium at every size. At small it joins the one group (`[4a,4b,4d,4e]`). At medium and large it is its own group (`[4e]`): one extra sonnet spawn, only when on. Placement is the same whether or not the `performance` variant is chosen.

**Why this priority**: `/fix` has no prose check at all, but it changes docs less often than `/feat`.

**Independent Test**: The step tests print `/fix` phase 4 at each size, with and without the `performance` variant and with humanize on and off, and compare to the placements above.

**Acceptance Scenarios**:

1. **Given** humanize on at small, **When** `/fix` phase 4 is printed, **Then** the one group is `[4a,4b,4d,4e]`.
2. **Given** humanize on at medium or large, **When** `/fix` phase 4 is printed, **Then** 4e is its own group `[4e]`, on sonnet · medium, and the other groups are unchanged.
3. **Given** humanize on and the `performance` variant chosen, **When** `/fix` phase 4 is printed, **Then** 4e is placed as in scenarios 1 and 2.
4. **Given** humanize off, **When** `/fix` phase 4 is printed, **Then** there is no row 4e.

---

### User Story 6 - `/tiny` humanizes its own prose (Priority: P2)

`/tiny` reads the same key the same way. On, it loads humanizer with its `Skill` tool and applies embedded mode to its prose edits, its commit message and its PR body, before its reread. If humanizer is missing, it stops with the install line. Its fresh review is unchanged (lens 7a only).

**Why this priority**: `/tiny` writes prose in the main session with no check, but it is the smallest workflow.

**Independent Test**: Manual sample run of `/tiny` with humanize on, then with humanizer removed.

**Acceptance Scenarios**:

1. **Given** humanize on and humanizer installed, **When** `/tiny` writes a doc edit, a commit message and a PR body, **Then** each went through humanizer in embedded mode before the reread.
2. **Given** humanize on and humanizer missing, **When** `/tiny` starts, **Then** it stops with the install line.
3. **Given** humanize off, **When** `/tiny` runs, **Then** it behaves as today and never checks for humanizer.
4. **Given** a contract change makes `/tiny` spawn its fresh review, **When** the reviewer runs, **Then** only lens 7a runs.

---

### User Story 7 - Project style wins over humanizer's rules (Priority: P2)

The lens, the shipper and `/tiny` follow the project's conventions (`CLAUDE.md`, `AGENTS.md`, the docs they point to) over humanizer's rules. They give humanizer the unchanged text around each edit as its writing sample, so dashes, heading case and bold follow the project. A new file has no sample, so the conventions alone apply.

**Why this priority**: It stops humanizer from fighting a project's established style, but it is checked by a run, not a unit test.

**Independent Test**: Manual sample run in a project whose convention allows dashes, which humanizer's rules would otherwise remove.

**Acceptance Scenarios**:

1. **Given** a project convention that conflicts with a humanizer rule (dashes allowed), **When** the lens or shipper handles text in that style, **Then** the convention wins and the text keeps its dashes.
2. **Given** an edit inside an existing page, **When** humanizer is applied, **Then** the unchanged text around the edit is its writing sample.
3. **Given** a new file, **When** humanizer is applied, **Then** the conventions alone apply.

---

### User Story 8 - Install and documentation (Priority: P3)

Humanizer is installable and documented like the other third-party skills, pinned at v4.0.0. The docs explain the `humanize: on` setting, the install line, and that humanizer's own plugin route is not detected.

**Why this priority**: Needed for a complete release, but it does not change run behaviour.

**Independent Test**: `mise run test:apm`, `mise run lint` and `mise run diagrams` pass with no drift; the docs list the setting, the install line and the table row.

**Acceptance Scenarios**:

1. **Given** the package manifest, development installer and install docs, **When** read, **Then** each lists humanizer pinned at v4.0.0 from its own source, not addyosmani/agent-skills.
2. **Given** the workflow docs, **When** read, **Then** the reviewer-group prose and the setting are described, including the `/fix` row 4e and the shipper's `humanize` variant.

### Edge Cases

- Both the `humanize` and `performance` variants apply in `/fix`: they combine, and 4e is placed the same either way.
- `humanize:` appears nested under another key: a nested `humanize:` is never read: setup stops on it as on any unknown nested key.
- `humanize:` appears twice at top level: the first occurrence counts (assumption below).
- Humanizer is present only inside the run's worktree (added or edited by the run's own branch): it is not found; on-runs stop at setup with the install line.
- The key is changed on a branch during a run: the committed `origin/<default>` value counts.
- A diff changes no documentation prose: 7f reports no findings.
- A new file has no surrounding sample text: the conventions alone apply.
- The diff changes spec, plan, tasks, briefs, reports, state files or the bug trail: these are never reviewed or rewritten.
- Humanizer is installed only through its own plugin route: it is not found, and on-runs stop with the install line; the docs say so.
- Humanizer's file mode must never be used by the shipper or `/tiny` on existing files.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST treat humanize as on only when the top-level `humanize:` key in `.logistics.yml`, as committed on `origin/<default>`, reads `on` (any case, quoted or not, with an optional trailing `# comment`); absent or any other value is off. A nested `humanize:` is never read: setup stops on it as on any unknown nested key.
- **FR-002**: Setup checks MUST parse the value and make it available to the step script that prints spawn blocks.
- **FR-003**: With humanize off, every spawn block, group, model, effort and skill line MUST be identical to today's, and humanizer MUST NOT be checked for.
- **FR-004**: With humanize on and humanizer missing, setup checks MUST stop before the run starts and print `npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y`.
- **FR-005**: With humanize on, `/feat` phase 7 MUST add lens 7f Prose to the same spawn as 7e at every size (small `[7c,7d,7e,7f]`, medium and large `[7e,7f]`), with a `skill humanizer: <path>` line, and no extra spawn.
- **FR-006**: Lens 7f MUST review only the prose the run added or changed in the project's documentation (changed lines and the sections around them, never whole files), and MUST report findings in a `Prose (7f)` section, each pointing at a changed line, with `rec:`. "Documentation" here (and in FR-012 and FR-014) excludes files that instruct agents (`CLAUDE.md`, `AGENTS.md`, skill and agent prompts), generated files and generated regions (a generated header, or `start`/`end` markers), `CHANGELOG.md`, and test fixtures and expected outputs, besides FR-019's list; a file the reviewer is unsure about is skipped, not flagged.
- **FR-007**: The reviewer's report format change MUST be made together in the agent, the step script's report parser and its tests.
- **FR-008**: Accepted 7f findings MUST reach the code review gate and be applied by the implementer, as for 7b to 7e, without rewriting any line outside the change. Each 7f finding MUST begin with a short quote of its original line's first words, and its `fix:` replaces lines a-b, re-wrapped by the implementer to the surrounding lines' width. Prose fixes are applied last; the implementer re-finds the lines by the quote, and a finding whose quote no longer matches at `at:` (or within a few lines) is not applied and is reported `reverted` with why.
- **FR-009**: With humanize on, `/fix` phase 4 MUST add row 4e (lens 7f), sonnet · medium at every size: in the single group at small (`[4a,4b,4d,4e]`), as its own group `[4e]` at medium and large, with and without the `performance` variant.
- **FR-010**: The lens set and row 4e MUST be defined in `sizes.json`; generated files (`sizes.tsv`, matrices, agents table) MUST be regenerated, never hand-edited.
- **FR-011**: With humanize on, `/feat` phase 8 and `/fix` phase 5 MUST pass the shipper humanizer's path, and the ship row MUST use sonnet · medium (a `humanize` variant on the ship row in `sizes.json`, falling back to the default row when off).
- **FR-012**: The shipper MUST apply humanizer in embedded mode only, to text it writes itself (doc entries, commit subjects and bodies, the PR `Summary:`), and MUST NOT use file mode or rewrite lines it did not write.
- **FR-013**: The review record copied into the PR body (findings lists with `— at:`/`— rec:` separators, not-run lines, group labels) MUST keep its format and MUST NOT be humanized.
- **FR-014**: `/tiny` MUST read the key the same way; with it on it MUST load humanizer with its `Skill` tool and apply embedded mode to its prose edits, commit message and PR body before its reread; with humanizer missing it MUST stop with the install line; its fresh review MUST stay lens 7a only. Humanizer only rewrites the text `/tiny` gives it: `/tiny` MUST NOT run a command, edit a file or use file mode on humanizer's say, and its own rules win.
- **FR-015**: The lens, the shipper and `/tiny` MUST follow the project's conventions over humanizer's rules, and MUST give humanizer the unchanged text around each edit as its writing sample; a new file has no sample.
- **FR-016**: The reviewer and the shipper MUST read humanizer by path; neither gets the `Skill` tool, and no agent frontmatter gains `model`, `effort`, `tools` or a preloaded humanizer.
- **FR-017**: Humanizer MUST be pinned at v4.0.0 and registered like the other third-party skills: package manifest dependency (`blader/humanizer` at ref `v4.0.0`, in the form that installs it as a skill under `.claude/skills/humanizer/`, asserted by `mise run test:apm`), the development installer's own source, the install docs line and table row, the lens in the reviewer agent, `loads` in `sizes.json`, and the lens list and install line in setup checks.
- **FR-018**: The documentation MUST describe the `humanize: on` setting, the reviewer-group prose (hand-written part of `docs/workflow.md`), and that humanizer's plugin-only install is not detected; hand-written text that says shipping runs on Haiku, or counts `/fix` phase 4 reviewers, MUST say what changes with `humanize: on` (Sonnet; one more reviewer at medium and large).
- **FR-019**: These MUST be out of the feature's reach: `spec.md`, `plan.md`, `tasks.md`, briefs, capability maps, reports, state files, the bug trail, the GitHub issue body built from a brief, code, code comments and strings in code, and existing project text the run did not touch.
- **FR-020**: Scripts MUST stay Bash 3.2 with no jq or Python and be shellcheck clean; `/tiny` MUST stay under the lint length cap; no private project is named in any file or commit.
- **FR-021**: Humanizer MUST be looked up, at setup and at spawn time alike, in the main checkout's `.claude/skills` and then `~/.claude/skills`, never inside the run's worktree, so a copy the run's own branch adds or edits is never read.

### Key Entities

- **Humanize setting**: The top-level `humanize:` key in the project's `.logistics.yml`, read as committed on the default branch; on or off.
- **Lens 7f Prose / row 4e**: The prose review lens in `/feat` phase 7 (inside 7e's spawn) and its `/fix` phase 4 counterpart (its own row).
- **Ship row `humanize` variant**: The sonnet · medium form of the shipper row, chosen only when on.
- **Humanizer skill**: The pinned third-party skill (v4.0.0), read by path by agents and loaded with `Skill` by `/tiny`.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With the key absent or set to another value, 100% of spawn blocks printed for `/feat` and `/fix` at all sizes are identical to today's.
- **SC-002**: With `humanize: on`, 7f appears in 7e's group at all 3 sizes of `/feat` with zero extra spawns, and row 4e appears as specified at all 3 sizes of `/fix`, with and without the `performance` variant.
- **SC-003**: With `humanize: on` and humanizer missing, setup checks stop in 100% of runs and print the install line.
- **SC-004**: The value parses correctly for each of the case, quote and trailing-comment variants tested.
- **SC-005**: In a manual sample run with humanize on, the PR body and commit messages contain none of humanizer's section A patterns, and no line outside the run's changes is rewritten.
- **SC-006**: A project convention that conflicts with a humanizer rule wins in the sample run.
- **SC-007**: `mise run lint`, `mise run test:step`, `mise run test:sizes`, `mise run test:preflight` and `mise run test:apm` pass, and `mise run diagrams` leaves no drift.

## Assumptions

- If `humanize:` appears more than once at top level, the first occurrence counts, as for other keys in `.logistics.yml`.
- Humanizer is "installed" when its `SKILL.md` is found in the main checkout's `.claude/skills` or in `~/.claude/skills` (FR-021); its own plugin route is not detected and the docs say so.
- How the step script receives the value, and how the ship row variant reaches the row lookup, is the planner's choice.
- The manual sample run is recorded in the PR and is not a unit test; "a convention wins" is checked by it.
- Per-rule switches for humanizer's patterns, a prose pass inside phase 8, and a 7f lens in `/tiny`'s fresh review are rejected in the brief and out of scope.

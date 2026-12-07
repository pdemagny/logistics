---

description: "Task list for Docs by persona"
---

# Tasks: Docs by persona

**Input**: Design documents from `specs/024-docs-by-persona/` (plan.md, spec.md, research.md, data-model.md, contracts/site.md, contracts/pages.md, contracts/doc-paths.md, quickstart.md)

**Prerequisites**: plan.md, spec.md

**Tests**: No new test suites are requested. Existing expectations that name old paths are updated (US5), and validation is the one-off checks of quickstart.md.

**Organization**: grouped by user story. The stories share one build (the theme), so it is foundational. The developer split (US3) comes before the path fixes (US5) and the user rewrite (US1) because both link into it. Implementers do not commit: the shipper commits once, grouped by path (research R9), so no commit tasks.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- Paths are relative to the worktree root. Page shape, link rules and the Using rules are in contracts/pages.md; the inventory (titles, weights, aliases, "From") is in data-model.md. Never edit between `sizes-start`/`sizes-end` markers by hand (FR-019). Name no private project (FR-021).

## Phase 1: Setup

**Purpose**: folders and the module

- [X] T001 Create the empty folders `docs/use/{start,run,configure}`, `docs/develop/{workflow,contributing}`, `assets/css` and `layouts/_markup`
- [X] T002 Run `hugo mod get github.com/imfing/hextra@v0.13.0` then `hugo mod tidy`, updating `go.mod` and `go.sum` (no hugo-book left); `mise.toml` stays unchanged since Hugo 0.171.0 meets Hextra's 0.146.0 minimum (FR-001, FR-002)

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: the site builds on Hextra, and the two whole pages are moved, before any page is written

**CRITICAL**: no story work starts until this phase is done

- [X] T003 Rewrite `hugo.toml` per contracts/site.md: module import and mounts (`README.md` → `content/_index.md`, `docs` → `content` without `img/**` and `diagrams/**`, `docs/img` → `assets/docs/img`, `assets` → `assets`), markup, Search and GitHub menu entries, params (wide, system theme with toggle, editURL, `search.flexsearch.version = "0.8.143"`), the two `[[cascade]]` blocks; drop every `Book*` param and the old render-hook settings (FR-001, FR-003 to FR-005)
- [X] T004 [P] Create `assets/css/custom.css` with the accent, dark background `#1a1a1a` and hidden first `h1` rules of contracts/site.md, each with a one-line why-comment (FR-003, FR-006)
- [X] T005 [P] Create `layouts/_markup/render-link.html`: a copy of `github.com/imfing/hextra@v0.13.0/layouts/_markup/render-link.html` with the home-page `docs/` strip after the `$pagePath` join and the FR-023 header comment (tag, the three added lines, re-copy and re-apply on bump)
- [X] T006 [P] Add `assets/**` and `layouts/**` to both `paths` lists of `.github/workflows/docs.yml`
- [X] T007 `git mv docs/measure.md docs/use/configure/measure-your-runs.md` and `git mv docs/design.md docs/develop/design-notes.md` (FR-018; nothing else in the same step)
- [X] T008 [P] In `docs/use/configure/measure-your-runs.md` add front matter (title matching its `#` heading, weight 50, alias `/docs/measure/`), the `**For**:` line and fix links; change nothing else (FR-014, FR-018)
- [X] T009 [P] In `docs/develop/design-notes.md` add front matter (title `Design notes`, weight 30, alias `/docs/design/`), the `**For**:` line and fix links; change nothing else (FR-014, FR-018)
- [X] T010 Create `docs/develop/workflow/_index.md` from `docs/workflow.md`: intro, Roles, Phases at a glance, Size × phase matrix, Configuring the gates, `## /fix size matrix` (whole, up to but not including `### Why these choices`) and Agents (whole, up to Baseline), with all three `sizes-*` marker pairs and their text copied as is; add front matter (weight 20, alias `/docs/workflow/`), the `**For**:` line and the "I want to | See" table of the workflow pages (feat-phases, fix, tiny, rebase, state-file, board-tracking, baseline); fix links, `img/models.svg` → `/docs/img/models.svg` (data-model.md, FR-011)
- [X] T011 Run `mise run docs` and confirm the theme builds (no hugo-book or Hextra-config warning); warnings about pages still to be written are expected until the end

**Checkpoint**: the site builds on Hextra; link targets for the stories exist

---

## Phase 3: User Story 3 - A contributor learns how logistics works (Priority: P2)

**Goal**: `docs/develop/` holds architecture, the workflow split, design notes and contributing pages.

**Independent Test**: open `docs/develop/`; reach architecture, each workflow page, design notes and contributing pages from its index table.

- [X] T012 [P] [US3] Create `docs/develop/workflow/feat-phases.md` (title `Phase details`, weight 10) from workflow § Phase details: headings up a level, intra-page anchors as cross-page links, `**For**:` line
- [X] T013 [P] [US3] Create `docs/develop/workflow/fix.md` (title `/fix`, weight 20) from workflow § /fix without its `### Size matrix`; one line linking `_index.md#fix-size-matrix` in its place, between Gates and Why these choices
- [X] T014 [P] [US3] Create `docs/develop/workflow/tiny.md` (title `/tiny`, weight 30) from workflow § /tiny
- [X] T015 [P] [US3] Create `docs/develop/workflow/rebase.md` (title `When main moves`, weight 40) from workflow § When main moves
- [X] T016 [P] [US3] Create `docs/develop/workflow/state-file.md` (title `The state file`, weight 50) from workflow § The state file
- [X] T017 [P] [US3] Create `docs/develop/workflow/board-tracking.md` (title `Board tracking`, weight 60) from workflow § Board tracking
- [X] T018 [P] [US3] Create `docs/develop/workflow/baseline.md` (title `Baseline`, weight 70) from workflow § Baseline
- [X] T019 [P] [US3] Create `docs/develop/architecture.md` (title `Architecture`, weight 10): coordinator and agents, `step.sh`, `harness.md` and its references, report formats, the README's two "How it works" paragraphs, and `gates.svg`, `chain.svg`, `models.svg` as `/docs/img/<name>.svg` with the README's alt texts; sources are README, `.claude/CLAUDE.md` and design harness description
- [X] T020 [P] [US3] Create `docs/develop/contributing/setup.md` (title `Setting up`, weight 10) from CONTRIBUTING § Working on it, with `assets/` and `layouts/` added to where things are
- [X] T021 [P] [US3] Create `docs/develop/contributing/sizes-and-generated-copies.md` (title `sizes.json and generated copies`, weight 20) from CONTRIBUTING and `.claude/CLAUDE.md` sizes and diagrams bullets, as prose
- [X] T022 [P] [US3] Create `docs/develop/contributing/tests-and-lint.md` (title `Tests and lint`, weight 30) from CONTRIBUTING § Before you open a pull request and the test task list
- [X] T023 [P] [US3] Create `docs/develop/contributing/distribution-and-releases.md` (title `Distribution and releases`, weight 40) from CONTRIBUTING § Releases and CLAUDE's three-ways, third-party-skill and release-please bullets
- [X] T024 [P] [US3] Create `docs/develop/contributing/writing-docs.md` (title `Writing docs`, weight 50): the page rules of contracts/pages.md for contributors, and FR-023's sentence on re-diffing `layouts/_markup/render-link.html` and re-checking the pinned FlexSearch version on a Hextra bump
- [X] T025 [US3] Create `docs/develop/contributing/_index.md` (title `Contributing`, weight 40) from CONTRIBUTING intro and § Issues, with the "I want to | See" table, one row per contributing page (depends on T020-T024)
- [X] T026 [US3] Create `docs/develop/_index.md` (title `Developing logistics`, weight 20): `**For**:` line and a table with one row each for architecture, the workflow group, design-notes and the contributing group, no page of a group (depends on T019, T025)
- [X] T027 [US3] Cut `CONTRIBUTING.md` to a few lines: thanks, issues through templates, security via `SECURITY.md`, the rest at `docs/develop/contributing/` as an absolute GitHub URL (FR-012)
- [X] T028 [US3] Delete `docs/workflow.md` once every `##` topic is mapped to a page under `docs/develop/workflow/` (SC-002); confirm the three `sizes-*` marker pairs are intact in `docs/develop/workflow/_index.md`

**Checkpoint**: the developer guide is complete and reachable from its index

---

## Phase 4: User Story 5 - Nothing that worked before breaks (Priority: P1)

**Goal**: every file that names a doc path follows (contracts/doc-paths.md); generated files have no drift.

**Independent Test**: old URLs redirect, the old-path grep is empty, lint and offline tests pass.

- [x] T029 [US5] Update `docs/diagrams/sizes.py` (docstring, `TARGETS`, `WORKFLOW`) to `docs/develop/workflow/_index.md`
- [x] T030 [US5] Run `mise run diagrams` and `python3 -I docs/diagrams/sizes.py --check`; confirm no drift in `docs/img`, `docs/develop` or `.apm/skills` (depends on T010, T029; FR-019)
- [x] T031 [P] [US5] Point `release-please-config.json` `extra-files` at `docs/use/start/install.md` (FR-015)
- [x] T032 [P] [US5] Update the doc paths and section numbers printed by `install.sh` (lines 4, 137, 142, 150, 154, 158) per contracts/doc-paths.md; text only (FR-022)
- [x] T033 [P] [US5] Update the hint at `.apm/skills/feat/scripts/preflight.sh` (about line 1013) to `docs/use/start/install.md section 4`; text only (FR-022)
- [x] T034 [P] [US5] Update `tests/sizes/run.sh` (`wf="docs/develop/workflow/_index.md"`, `mk()` creates `$root/docs/develop/workflow`)
- [x] T035 [P] [US5] Update `tests/measure/run.sh` (the `docs` case reads `docs/use/configure/measure-your-runs.md`; the `install-check` case expects the new `install.sh` line)
- [x] T036 [P] [US5] Update `tests/preflight/expected/feat-resume-note.out` to the new hint text
- [x] T037 [P] [US5] Replace old doc paths with new ones in `tests/step/fixtures/logs/{fix-10-agents-report-files,feat-011-size-data}.md`, `tests/state/fixtures/{fix-10-agents-report-files,feat-011-size-data}.md` and `tests/story/fixtures/{006,009}-tasks.md` (research R10)
- [x] T038 [P] [US5] Update `SECURITY.md` lines 26, 32 and 49 to the new paths and anchors
- [x] T039 [P] [US5] Update `.claude/CLAUDE.md` per contracts/doc-paths.md: install path, sizes bullet, third-party-skill bullet, and the website bullet (Hextra, `**For**:` line, own-folder table row, root-relative images, FR-023 sentence, pointer to `writing-docs.md`)
- [x] T040 [P] [US5] Update `.specify/memory/constitution.md` principle III paths, version 1.4.0 → 1.4.1, Last Amended 2026-12-07
- [x] T041 [P] [US5] Update the first-line comment of `.github/workflows/check.yml` to `docs/develop/contributing/tests-and-lint.md`
- [x] T042 [US5] Run `mise run lint` and each of `mise run test:sizes`, `test:measure`, `test:preflight`, `test:step`, `test:state`, `test:story` (one task per call) and fix failures (depends on T029-T041)

**Checkpoint**: nothing outside `docs/` names an old path (the final grep runs in Polish, after the old pages are deleted)

---

## Phase 5: User Story 1 - A newcomer installs and runs logistics from the user guide (Priority: P1) 🎯 MVP

**Goal**: `docs/use/` lets a reader install, run a first feature, answer a gate, resume, fix a bug and change a default, with no internals.

**Independent Test**: read only `docs/use/` and do each of those.

Use today's `docs/install.md` and `docs/usage.md` as sources, the skills' own messages (`.apm/skills/*/SKILL.md`) for text the user sees, and data-model.md's "From" column. No agent names, `step.sh`, `harness.md`, state-file labels or phase numbers except in the three exempt places (FR-009).

- [X] T043 [P] [US1] Create `docs/use/start/install.md` (title `Installing logistics`, weight 10, alias `/docs/install/`) with headings Prerequisites, `1. Install the skills and agents`, `2. The third-party skills`, `3. Set up Spec Kit in each project`, `4. Wait for each agent (optional)`, and the `x-release-please-start-version` / `x-release-please-end` block with the version string unchanged (FR-015)
- [X] T044 [P] [US1] Create `docs/use/start/first-feature.md` (title `Your first feature`, weight 20): one small run, with what to type and what you see at each stop, from `/brief` through `/clear` and `/feat` to the PR link (never merges)
- [X] T045 [P] [US1] Create `docs/use/start/check-your-setup.md` (title `Checking your setup`, weight 30) from install § 4
- [X] T046 [US1] Create `docs/use/start/_index.md` (title `Get started`, weight 10): `**For**:` line and a table with one row per page of the folder
- [X] T047 [P] [US1] Create `docs/use/run/build-a-feature.md` (title `Building a feature`, weight 10), including the section "Using the agents on their own" (exempt)
- [X] T048 [P] [US1] Create `docs/use/run/answer-a-gate.md` (title `Answering a gate`, weight 20) from usage § Answering a gate and the review phases, from the user's side
- [X] T049 [P] [US1] Create `docs/use/run/resume.md` (title `Resuming a run`, weight 30)
- [X] T050 [P] [US1] Create `docs/use/run/fix-a-bug.md` (title `Fixing a bug`, weight 40)
- [X] T051 [P] [US1] Create `docs/use/run/tiny-change.md` (title `Making a trivial change`, weight 50)
- [X] T052 [P] [US1] Create `docs/use/run/when-main-moves.md` (title `When main moves`, weight 60)
- [X] T053 [P] [US1] Create `docs/use/run/troubleshooting.md` (title `When something goes wrong`, weight 70), grown from usage § When something goes wrong
- [X] T054 [US1] Create `docs/use/run/_index.md` (title `Run it`, weight 20): `**For**:` line and a table with one row per page of the folder
- [X] T055 [P] [US1] Create `docs/use/configure/sizes-and-models.md` (title `Sizes and models`, weight 10): small, medium and large in prose, link to `../../develop/workflow/_index.md#size--phase-matrix`, no copied matrix
- [X] T056 [P] [US1] Create `docs/use/configure/gates.md` (title `Configuring the gates`, weight 20) from install § 7; phase-number gate keys allowed here
- [X] T057 [P] [US1] Create `docs/use/configure/board-tracking.md` (title `Board tracking`, weight 30) from install § 5
- [X] T058 [P] [US1] Create `docs/use/configure/humanize-the-prose.md` (title `Humanizing the prose`, weight 40) from install § 8 (FR-010)
- [X] T059 [P] [US1] Create `docs/use/configure/update-and-uninstall.md` (title `Updating and uninstalling`, weight 60), keeping the `## Updating` and `## Uninstalling` headings
- [X] T060 [US1] Create `docs/use/configure/_index.md` (title `Change its defaults`, weight 30): `**For**:` line and a table with one row per page of the folder, measure-your-runs included
- [X] T061 [US1] Create `docs/use/_index.md` (title `Using logistics`, weight 10, alias `/docs/usage/`): who it is for, a sentence or two on how a run works, a table with one row per group (Get started, Run it, Change its defaults), no page of a group
- [X] T062 [US1] Delete `docs/install.md` and `docs/usage.md` once every `##` topic is mapped under `docs/use/` (SC-002)
- [X] T063 [US1] Check internals: `grep -rnE 'feat-[a-z]+|step\.sh|harness\.md|Current phase' docs/use` matches only `configure/measure-your-runs.md` and the "Using the agents on their own" section; read `docs/use/` once for phase numbers outside `configure/gates.md` and quoted gate text (SC-003)

**Checkpoint**: the user guide stands alone

---

## Phase 6: User Story 2 - A stranger understands and tries logistics from the README (Priority: P1)

**Goal**: the README is a two-screen product page.

**Independent Test**: read only the README; install and start `/brief`; each capability link resolves.

- [X] T064 [US2] Rewrite `README.md` per contracts/pages.md (README): badges (plugin badge to `https://pdemagny.github.io/logistics/use/start/install/`), headline and one line; `## What it does for you` with 8 to 10 bold lines each linking a page under `docs/use/` (reviewers line to `answer-a-gate`), no humanizer or unshipped line; `## Commands`; `## How a run goes` (text only, link to `docs/develop/architecture.md`); `## Quick start`; `## Documentation`; `## Status` with the `<!-- x-release-please-version -->` marker kept on its line, and `## License`; no image beyond the badges; 90 lines or fewer
- [X] T065 [US2] Check the README: section order, `grep -nE '<img|!\[' README.md` matches only badges, the release-please marker is on its line, every link resolves to an existing file

**Checkpoint**: the README stands alone

---

## Phase 7: User Story 4 - The site looks distinct and navigates by persona (Priority: P2)

**Goal**: verify the theme on the finished content (the files are from Phase 2).

**Independent Test**: build the site and open the home page and a doc page in light and dark mode.

- [X] T066 [US4] Run `mise run docs` and confirm no `WARN` or `ERROR` line (SC-008); check the five old URLs in `public/docs/*/index.html` each redirect to the right new page (SC-004)
- [X] T067 [US4] In `public/`, check the sidebar on `index.html` and `use/start/install/index.html` (`/logistics/use/` then `/logistics/develop/`, every item `open`), the edit links (`…/edit/main/docs/use/start/install.md`, `…/edit/main/README.md`), the three SVGs and the architecture page's three `<img>`
- [ ] T068 [US4] With `mise run docs:serve`, check light and dark mode: magenta accent, `#1a1a1a` dark background, title printed once, `**For**:` line shown, search and GitHub in the menu, edit link, system theme with toggle; spot-check link contrast against research R6

---

## Phase 8: Polish & cross-cutting

**Purpose**: the one-off checks of quickstart.md and the final suites

- [X] T069 Run `git grep -nE 'docs/(install|usage|workflow|measure|design)\.md' -- ':!specs' ':!.specify/bugs' ':!CHANGELOG.md'` and fix any match (SC-006)
- [X] T070 Check page links and anchors on `public/` (no `.md` href except absolute GitHub URLs; every `#fragment` has a matching `id`, `#size--phase-matrix` first) and with a throwaway `/tmp` script (`python3 -I`) every source anchor against GitHub heading slugs in `README.md` and `docs/**/*.md`, plus the `install.sh` and `preflight.sh` hints naming existing pages and sections (SC-005); no script is added to the repo
- [X] T071 Check every `docs/**/*.md` outside `img/` and `diagrams/` has `title` and `weight`, a `#` heading equal to `title`, a `**For**:` line next and, in each `_index.md`, the table with one row per page (group) or per group and direct page (section) (SC-007, SC-010)
- [X] T072 Run `mise run lint`, `mise run test:apm`, every `mise run test:*` offline task and `mise run diagrams` with no drift (`git status --porcelain docs/img docs/develop .apm/skills` empty) (SC-008)
- [X] T073 Confirm the release-please block: two marker lines in `docs/use/start/install.md` and one match for it in `release-please-config.json`; no private project name anywhere in the changed files (FR-021)

---

## Dependencies & Execution Order

- Setup (T001-T002) → Foundational (T003-T011) → everything else.
- US3 (T012-T028) needs T010. US5 (T029-T042) needs US3 done (T030 needs T010 and T029; T042 does not need the Using pages; the hint targets are checked in Polish). US1 (T043-T063) links into US3 pages, so it follows US3. US2 (T064-T065) follows US1 (capability links). US4 (T066-T068) follows all content. Polish is last.
- Inside a story, indexes come after the pages they list; deletions of old pages come after their topics are mapped.

## Parallel Opportunities

- T004, T005, T006 together; T008 with T009.
- T012-T018 together, T019-T024 together.
- T031-T041 together after T029.
- T043-T045, T047-T053 and T055-T059 are each parallel sets (different files).

## Implementation Strategy

- **MVP**: Setup, Foundational, US5's `release-please-config.json` and the install hints (T031-T033), then US1. Finish with T066.
- Then US3 (if not already done as link targets), US2, US4 verification and Polish.
- The shipper commits once, grouped by path in research R9's order: theme, move, developer split, path fixes, user rewrite, README.

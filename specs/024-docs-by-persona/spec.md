# Feature Specification: Docs by persona

**Feature Branch**: `docs-by-persona`

**Created**: 2026-12-07

**Status**: Draft

**Input**: Brief `specs/briefs/docs-by-persona.md` (issue #124): a product README, a user guide (Using logistics) and a developer guide (Developing logistics), on a new site theme.

## Overview

logistics wants outside users to try it and adopt it. Today the docs serve two readers from one flat folder, the README lists commands without saying what a run does for you, and the site wears default colours. This feature splits the docs into two sections, one per reader, rewrites the README as a product page, and gives the site a distinct look, without breaking any existing link, path or generated file. A future feature or connector must drop into this structure as one page plus one table line.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A newcomer installs and runs logistics from the user guide (Priority: P1)

A person who wants to enable logistics on their project opens the docs, finds "Using logistics", and follows Get started (install, first feature, check your setup), then Run it and Change its defaults, without meeting phase numbers, agent names or script names.

**Why this priority**: adoption by outside users is the reason for the feature.

**Independent Test**: read only `docs/use/`; install logistics, run a first feature, answer a gate, resume, fix a bug, and change a default, using nothing but those pages.

**Acceptance Scenarios**:

1. **Given** a reader who has never used logistics, **When** they open `docs/use/`, **Then** its index states who it is for and lists its three groups (Get started, Run it, Change its defaults) in an "I want to | See" table, one row per group, and each group's index lists every page in that group.
2. **Given** the first-feature page, **When** the reader follows it, **Then** they see what to type and what they will see at each stop of one small run, from `/brief` through `/clear` to `/feat`.
3. **Given** any task described by today's install and usage pages, **When** the reader looks for it under `docs/use/`, **Then** exactly one page covers it.
4. **Given** a manual review of `docs/use/`, **When** the reviewer looks for internals, **Then** no agent name, `step.sh`, `harness.md`, state-file label or phase number appears; only slash commands, `apm`, `mise`, `specify`, `gh` and `claude` commands, and gate text as the user sees it. Three places are exempt, because there the user types or reads the name: `configure/measure-your-runs.md` (today's `measure.md` kept whole, which names `feat-shipper` and `feat-*` as its report prints them), the "Using the agents on their own" section of `run/build-a-feature.md` (agent names the user types), and the phase-number gate keys (such as `3: hard`) in `configure/gates.md`.

---

### User Story 2 - A stranger understands and tries logistics from the README (Priority: P1)

A visitor lands on the README, learns in about two screens what logistics does for them, and can install it and start `/brief` from the README alone.

**Why this priority**: the README is the first contact; it must pitch before it explains.

**Independent Test**: read only the README; install logistics and start `/brief`; every capability line's link resolves to an existing page under `docs/use/`.

**Acceptance Scenarios**:

1. **Given** the README, **When** read top to bottom, **Then** it has these sections in order: title with badges and headline plus one line on what it is; what it does for you; commands; how a run goes; quick start; documentation; status and license.
2. **Given** the capability section, **When** counted, **Then** it has 8 to 10 bold capability lines, each linking to a page under Using, the reviewers line linking to the answer-a-gate page, and none naming an unshipped capability.
3. **Given** the README, **When** searched for images, **Then** none is found, and "how a run goes" is text only with a link to Architecture.
4. **Given** the status section, **When** the release process runs, **Then** the version marker on its line still works.

---

### User Story 3 - A contributor learns how logistics works from the developer guide (Priority: P2)

A person working on logistics opens "Developing logistics" and finds how the coordinator, the agents and `step.sh` fit together, the workflow in detail, the design notes, and how to contribute.

**Why this priority**: it serves the second reader and keeps internals out of the user guide, but adoption does not depend on it.

**Independent Test**: open `docs/develop/`; reach architecture, each workflow page, design notes and contributing pages from its index table.

**Acceptance Scenarios**:

1. **Given** `docs/develop/`, **When** opened, **Then** its index has a `**For**:` line and an "I want to | See" table with one row per group (workflow, contributing) and per page directly in the section (architecture, design-notes), and each group's index lists every page in that group.
2. **Given** the architecture page, **When** read, **Then** it covers the coordinator and its agents, `step.sh`, the shared rules in `harness.md`, the report formats, and shows the three diagrams (`gates.svg`, `chain.svg`, `models.svg`).
3. **Given** today's workflow page, **When** its `##` topics are looked up, **Then** each lives on a page under `docs/develop/workflow/` (overview and size matrices, feat phases, fix, rebase, state file, board tracking internals), and today's design page lives whole at `docs/develop/design-notes`.
4. **Given** `docs/develop/contributing/`, **When** opened, **Then** it holds setup, sizes.json and generated copies, tests and lint, distribution and releases, and writing docs; `CONTRIBUTING.md` at the repo root is a few lines linking to it.

---

### User Story 4 - The site looks distinct and navigates by persona (Priority: P2)

A visitor on the website sees a magenta-accented site with a sidebar showing both sections open on every page, including the home page, with search, a GitHub link, an edit link per page and a system-following light/dark theme.

**Why this priority**: "a look worth landing on" is part of the brief, but the content matters more than the colours.

**Independent Test**: build the site, open the home page and any doc page in light and dark mode, and check accent, backgrounds and sidebar.

**Acceptance Scenarios**:

1. **Given** the built site, **When** viewed in light and dark mode, **Then** the accent is the specified magenta (hue 325deg, saturation 75%, lightness 50% light and 75% dark) and the dark background is `#1a1a1a`, with links and sidebar text at WCAG AA 4.5:1 contrast on both backgrounds.
2. **Given** any page including the home page, **When** viewed, **Then** the sidebar shows Using logistics (Get started, Run it, Change its defaults) and Developing logistics, all open, on a wide layout.
3. **Given** any page, **When** viewed, **Then** the title is printed once (the file's own first heading is hidden on the site, kept on GitHub), the `**For**:` line still shows, and the page's `title` front matter matches its heading.
4. **Given** the top menu, **When** viewed, **Then** it offers search and a GitHub link, each page has an edit link, and the theme toggle follows the system by default.
5. **Given** `mise run docs`, **When** run, **Then** it builds on a tagged Hextra release without warnings.

---

### User Story 5 - Nothing that worked before breaks (Priority: P1)

Existing bookmarks, release automation, generated tables, installer hints and tests keep working after the move.

**Why this priority**: broken links and a broken release or lint pipeline would block the PR and hurt users.

**Independent Test**: build the site and request each old URL; run the one-off link check, grep for old paths, and run lint and the offline tests.

**Acceptance Scenarios**:

1. **Given** the old URLs `/docs/install/`, `/docs/usage/`, `/docs/workflow/`, `/docs/measure/` and `/docs/design/`, **When** requested on the built site, **Then** each serves a redirect page to its new location (install to `use/start/install`, usage to `use/_index`, workflow to `develop/workflow/_index`, measure to `use/configure/measure-your-runs`, design to `develop/design-notes`).
2. **Given** the install page, **When** the release process reads the file `release-please-config.json` names, **Then** it contains the `x-release-please-start-version` and `x-release-please-end` markers with the version string between them.
3. **Given** `docs/diagrams/sizes.py`, **When** `mise run diagrams` runs, **Then** it writes the generated tables into the new overview page between its `sizes-start`/`sizes-end` markers and leaves no drift in `docs/img` or the pages.
4. **Given** `install.sh` and `preflight.sh`, **When** they print hints, **Then** the hints name existing pages and sections, and the `tests/preflight` expectations match.
5. **Given** the repository outside `specs/`, `.specify/bugs/` and `CHANGELOG.md`, **When** searched for `docs/install.md`, `docs/usage.md`, `docs/workflow.md`, `docs/measure.md` and `docs/design.md`, **Then** nothing is found.
6. **Given** every relative link and anchor in `docs/` and the README, **When** the one-off checks run, **Then** all resolve: the built site has no `href` left pointing at a `.md` file (an unresolved page link stays one), every `href` with a `#fragment` in the built HTML has a matching `id` in its target page, and every anchor matches a heading's GitHub slug in its target file.

---

### Edge Cases

- A page under `docs/` without `title` and `weight` front matter would be missing from, or misordered in, the sidebar; every page and `_index.md` has both.
- A page whose `title` differs from its `#` heading would show two different titles (site vs GitHub); they must match.
- Hextra's minimum Hugo version above the pinned `hugo-extended`: the pin must satisfy it.
- hugo-book settings and render hooks left over after the switch could warn or mis-render; they are dropped or re-checked.
- Links between pages must work on both GitHub (relative `.md` paths) and the site; repo files outside `docs/` use absolute GitHub URLs.
- The old `usage` URL has no single successor page; it redirects to the Using section index.
- A page moved whole (measure, design) must keep git rename tracking, so its move lands in a commit of its own; pages rewritten or split (install, usage, workflow) show as new files, because their text no longer lives in one successor.
- A later Hextra bump can silently outdate the project's copy of Hextra's link hook, or change the search script it fetches; the hook's header comment and the contributor docs say what to re-check, and the search script's version is pinned.
- Private project names from outside this repo must not appear in docs, commits or the PR.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The website MUST run on Hextra, pinned at a tagged version in `go.mod`, replacing hugo-book; its settings, hooks and unused mounts MUST be dropped or re-checked, and `mise run docs` MUST build without warnings. Search's FlexSearch script, which Hextra fetches from jsdelivr at build time, MUST be pinned in `hugo.toml` (`params.search.flexsearch.version = "0.8.143"`), so a Hextra bump can't change it silently.
- **FR-002**: The `hugo-extended` pin in `mise.toml` MUST meet Hextra's minimum Hugo version.
- **FR-003**: `assets/css/custom.css` MUST set the accent through `--primary-hue: 325deg`, `--primary-saturation: 75%`, `--primary-lightness: 50%` in light mode and `75%` in dark mode, and the dark background `#1a1a1a`, keeping WCAG AA 4.5:1 for links and sidebar text on both backgrounds.
- **FR-004**: The site MUST use wide pages, keep every sidebar section open, show search and a GitHub link in the top menu, an edit link on each page, and a theme that follows the system with a toggle.
- **FR-005**: The home page (README) MUST use the docs layout through a `[[cascade]]` with `type = "docs"` targeting `kind = "home"` in `hugo.toml`, so the sidebar shows on every page.
- **FR-006**: CSS MUST hide the first `h1` of page content on the site; files MUST keep the `#` heading for GitHub, each page's `title` front matter MUST match it, and the `**For**:` line MUST still show.
- **FR-007**: `docs/` MUST contain two sections, `docs/use/` (subfolders `start`, `run`, `configure`) and `docs/develop/` (`architecture`, `workflow/`, `design-notes`, `contributing/`), as laid out in the brief.
- **FR-008**: Every section and sub-section MUST have an `_index.md` with `title`, `weight`, a `**For**:` line and an "I want to | See" table. A group's table MUST list every page in the group, one row each; a section's table MUST list each of its groups and each page directly in the section (in `docs/develop/`: architecture and design-notes), one row each, and no page of a group. A new page therefore adds one row, to the table of the folder that holds it. Every page MUST have `title` and `weight` front matter, then its `#` title and a `**For**:` line.
- **FR-009**: `docs/use/` MUST be rewritten from the user's point of view (what to type, what you see, what to answer, what to change), explain how it works in at most a sentence or two, and contain no phase numbers, agent names, `step.sh`, `harness.md` or state-file labels, except in three places where the user types or reads them: `configure/measure-your-runs.md` (kept whole; it names `feat-shipper` and `feat-*` as its report prints them), the "Using the agents on their own" section of `run/build-a-feature.md` (the agent names the user types), and the phase-number gate keys in `configure/gates.md`. Gate text quoted as the user sees it is allowed anywhere.
- **FR-010**: Every task in today's `install.md` and `usage.md` MUST be covered under `docs/use/` according to the brief's mapping table; `start/first-feature` MUST walk one small run end to end with what the user sees at each stop; `run/troubleshooting` MUST grow from today's "When something goes wrong"; `configure/sizes-and-models` MUST describe each size in prose and link to the generated matrices in `develop/workflow/`; `configure/measure-your-runs` MUST be today's `measure.md`, whole; `install.md`'s "8. Humanize the prose (optional)", which the brief's mapping predates, MUST become its own page, `configure/humanize-the-prose`, with no README capability line.
- **FR-011**: `docs/develop/` MUST hold a new `architecture.md` (coordinator and agents, `step.sh`, `harness.md`, report formats, the three diagrams), today's `workflow.md` split along its headings per the mapping table, today's `design.md` moved as `design-notes`, and contributing pages (setup, sizes.json and generated copies, tests and lint, distribution and releases, writing docs); content beyond the split, architecture and path and link fixes MUST NOT be rewritten.
- **FR-012**: `CONTRIBUTING.md` MUST stay at the repo root as a few lines linking to `docs/develop/contributing/`.
- **FR-013**: The README MUST follow, in order: title/badges/headline plus one line on what it is; "what it does for you" with 8 to 10 bold capability lines each linking to its page under Using (reviewers line to `use/run/answer-a-gate`), shipped capabilities only; commands (`/brief`, `/feat`, `/fix`, `/tiny`, `rebase`, one line each); how a run goes (one-line flow idea → brief → spec → plan → reviews → tasks → code → review → PR, two sentences on gates and never merging, link to Architecture, no diagram); quick start as today; documentation (Using, Developing, roadmap, CONTRIBUTING, SECURITY); status and license with the release-please version marker kept on its line. It MUST contain no image and be about two screens long.
- **FR-014**: Each old page URL MUST redirect through `aliases` in the new page's front matter per the brief's table.
- **FR-015**: `use/start/install.md` MUST keep the `x-release-please-start-version` / `x-release-please-end` pair and the version string between them, and `release-please-config.json` MUST point at that file.
- **FR-016**: Every file naming a doc path MUST be updated: `docs/diagrams/sizes.py` (target now the new overview page), `release-please-config.json`, the hints in `install.sh` and `preflight.sh` (section numbers too), `hugo.toml`, `mise.toml`, `check.yml`, `CONTRIBUTING.md`, `SECURITY.md`, `.claude/CLAUDE.md`, the constitution, and `tests/` expectations.
- **FR-017**: Links between pages MUST be relative `.md` paths; repo files outside `docs/` MUST be linked with absolute GitHub URLs.
- **FR-018**: The two pages moved whole, `docs/measure.md` → `docs/use/configure/measure-your-runs.md` and `docs/design.md` → `docs/develop/design-notes.md`, MUST be moved with `git mv` and land in a move commit of their own, changed only in front matter, `**For**:` line and links, so git records them as renames. `install.md`, `usage.md` and `workflow.md` are rewritten or split, so their successors land as new files with the deletions. The work MUST land as one PR with one commit per logical change, grouped by path, in this order: theme, move, developer split, path fixes, user rewrite, README.
- **FR-019**: Text between `sizes-start`/`sizes-end` markers MUST NOT be edited by hand; generated files MUST come from `mise run diagrams`, with `docs/img` committed with its sources; the diagram sources MUST stay in `docs/diagrams/`.
- **FR-020**: README.md and `docs/` MUST remain the single source mounted by `hugo.toml`, never copied.
- **FR-021**: The docs, commits and PR MUST NOT name private projects from outside this repo.
- **FR-022**: No skill, agent or script behaviour MAY change; only doc paths they print.
- **FR-023**: The project's copy of Hextra's link render hook (`layouts/_markup/render-link.html`) MUST open with a comment naming the Hextra tag it was copied from and the lines added, and saying to re-copy it from the new tag and re-apply those lines when Hextra is bumped. The website bullet of `.claude/CLAUDE.md` and `develop/contributing/writing-docs.md` MUST each say that bumping Hextra means re-diffing that hook against the new release and re-checking the pinned FlexSearch version.

### Key Entities

- **Section**: a top-level docs folder for one reader (Using, Developing), with an index page.
- **Group**: a sub-folder of Using (Get started, Run it, Change its defaults) or Developing (workflow, contributing), with an index page.
- **Page**: one document with `title` and `weight` front matter, a `#` heading and a `**For**:` line; may carry `aliases` for old URLs.
- **Index table**: an "I want to | See" table on each index page: in a group's index, one line per page; in a section's index, one line per group and per page directly in the section. A new feature adds its one line to the table of the folder that holds its page.
- **Doc-path reference**: any code, config or doc text naming a docs page by path, section number or URL.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A new reader can install logistics and start `/brief` using only the README.
- **SC-002**: 100% of the `##` topics of today's install and usage pages map to a page under `docs/use/`, and 100% of those of the workflow and design pages to a page under `docs/develop/`.
- **SC-003**: A manual review of `docs/use/` finds 0 agent names, `step.sh`, `harness.md`, state-file labels or phase numbers outside FR-009's three exempt places (`configure/measure-your-runs.md`, the "Using the agents on their own" section of `run/build-a-feature.md`, and the phase-number gate keys in `configure/gates.md`).
- **SC-004**: 5 of 5 old URLs serve a redirect page to their new location on the built site.
- **SC-005**: One-off checks find 0 unresolved relative links or anchors in `docs/` and the README (0 `.md` hrefs and 0 `#fragment` hrefs without a matching `id` in the built site, 0 anchors without a matching GitHub heading slug in the source files), and 0 hints printed by `install.sh` and `preflight.sh` that name a missing page or section.
- **SC-006**: A search for the five old doc file paths outside `specs/`, `.specify/bugs/` and `CHANGELOG.md` finds 0 matches.
- **SC-007**: 100% of section and sub-section index pages have a `**For**:` line and a table: each group's table lists every page in the group, and each section's table lists every group and every page directly in the section.
- **SC-008**: `mise run docs` builds with 0 warnings; `mise run lint`, `mise run test:apm`, `mise run test:preflight`, every offline test and `mise run diagrams` (no drift) pass, as do the `check` and `docs` workflows on the PR.
- **SC-009**: The README is about two screens and has 0 images.
- **SC-010**: Adding a feature needs one new page and one table line in its group's index.

## Assumptions

- Out of scope, per the brief: a screenshot or recording in the README; the humanizer capability line (#123) and any other unshipped capability; a Connectors section (board tracking is one page under `configure/`); rewriting Developing content beyond the split, architecture and path fixes; a permanent link checker; moving diagram sources; behaviour changes to skills, agents or scripts.
- The README's capability lines are a starting tone, not final copy; the user iterates on them.
- The link and anchor check is a one-off by hand or a throwaway script, not a new task or workflow step. Hugo's `refLinksErrorLevel` setting does not reach Hextra's link hook (it resolves `.md` links with `GetPage`, not `ref`/`relref`), so no build setting fails on a broken link; page links are checked instead from the built site, where an unresolved one keeps its `.md` href, and the throwaway script is limited to anchors (GitHub slugs) and the `install.sh`/`preflight.sh` hints.
- Search's FlexSearch script stays fetched from jsdelivr at build time, pinned by version; vendoring it as a committed asset is left as a later option.
- Hextra's current tagged release works with the pinned Hugo version or the pin is bumped within this feature.
- The old `usage` URL redirects to the Using section index because no single page succeeds it.

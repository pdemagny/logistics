# Data model: Docs by persona

The "data" is the docs tree. This file lists each entity's fields and
rules, then the full inventory: every file, its title, its weight, its
aliases and what it is written from. The page rules themselves (front
matter, `**For**:` line, tables, links) are in
[contracts/pages.md](contracts/pages.md).

## Entities

### Section

A top-level folder for one reader: `docs/use/` or `docs/develop/`.

- **Fields**: `title`, `weight`, and an index page `_index.md`.
- **Rules**:
  - Its index has a `**For**:` line.
  - Its index has an "I want to | See" table with one row per group and
    one per page directly in the section (`develop/`: architecture and
    design-notes). It lists no page of a group (FR-008).
  - Its `weight` orders the sidebar: Using 10, Developing 20.

### Group

A subfolder with its own `_index.md`: `use/start`, `use/run`,
`use/configure`, `develop/workflow` and `develop/contributing`.

- **Fields**: `title`, `weight`, `_index.md`.
- **Rules**: its index has a `**For**:` line and a table that lists every
  page in the folder.

### Page

One `.md` file under a section or group.

- **Fields**: front matter `title` (equal to its `#` heading), `weight`,
  `aliases` (optional, old URLs only); then the `#` heading, then the
  `**For**:` line.
- **Rules**:
  - Exactly one `#` heading.
  - Links follow [contracts/pages.md](contracts/pages.md).

### Index table

The "I want to | See" table on an `_index.md`. In a group's index each
row is one page; in a section's index each row is one group or one page
directly in the section.

- **Rules**: a group's table has one row per page in the group, the
  newest feature's row included. A section's table has one row per group
  and per direct page. Adding a page adds one row, to the table of the
  folder that holds it (FR-008, SC-010).

### Doc-path reference

Code, config or doc text that names a page by path, section number or
URL.

- **Rules**: each is listed with its new text in
  [contracts/doc-paths.md](contracts/doc-paths.md), and none of the five
  old paths remains.

## Inventory

Weights step by 10 within a folder. "From" names the source in today's
tree: `install` is `docs/install.md`, `usage` is `docs/usage.md`,
`workflow` is `docs/workflow.md`, `CONTRIB` is `CONTRIBUTING.md`, `CLAUDE`
is `.claude/CLAUDE.md`. The `§` sign is a `##` heading. "new" marks text
written for this feature.

### `docs/use/`: Using logistics (weight 10)

| File | Title | W | Aliases | From |
|---|---|---|---|---|
| `_index.md` | Using logistics | 10 | `/docs/usage/` | new: who it is for, a sentence or two on how a run works, the table (one row per group: Get started, Run it, Change its defaults) |
| `start/_index.md` | Get started | 10 | | new |
| `start/install.md` | Installing logistics | 10 | `/docs/install/` | install § Prerequisites, 1, 2, 3, 6; keeps the release-please block |
| `start/first-feature.md` | Your first feature | 20 | | usage § 1–3, walked as one small run, from `/brief` through `/clear` to `/feat` and the PR |
| `start/check-your-setup.md` | Checking your setup | 30 | | install § 4 |
| `run/_index.md` | Run it | 20 | | new |
| `run/build-a-feature.md` | Building a feature | 10 | | usage § 1–3 (the reference), § Using the agents on their own (a section) |
| `run/answer-a-gate.md` | Answering a gate | 20 | | usage § Answering a gate, § Phase 3–4 (findings from the user's side) |
| `run/resume.md` | Resuming a run | 30 | | usage § Resuming |
| `run/fix-a-bug.md` | Fixing a bug | 40 | | usage § Fixing a bug |
| `run/tiny-change.md` | Making a trivial change | 50 | | usage § A trivial change |
| `run/when-main-moves.md` | When main moves | 60 | | usage § When main moves |
| `run/troubleshooting.md` | When something goes wrong | 70 | | usage § When something goes wrong, grown |
| `configure/_index.md` | Change its defaults | 30 | | new |
| `configure/sizes-and-models.md` | Sizes and models | 10 | | usage § Sizes, Tuning; prose per size, a link to the matrices in `develop/workflow/_index.md` |
| `configure/gates.md` | Configuring the gates | 20 | | install § 7 |
| `configure/board-tracking.md` | Board tracking | 30 | | install § 5 |
| `configure/humanize-the-prose.md` | Humanizing the prose | 40 | | install § 8 (plan.md, Assumption 5) |
| `configure/measure-your-runs.md` | Measuring what a run costs | 50 | `/docs/measure/` | `docs/measure.md`, whole: its title changes from "Measure" to match its heading, plus the `**For**:` line and link fixes |
| `configure/update-and-uninstall.md` | Updating and uninstalling | 60 | | install § Updating, Uninstalling; keeps the `## Updating` and `## Uninstalling` headings |

### `docs/develop/`: Developing logistics (weight 20)

| File | Title | W | Aliases | From |
|---|---|---|---|---|
| `_index.md` | Developing logistics | 20 | | new: the `**For**:` line, a table with one row each for architecture, workflow, design-notes and contributing |
| `architecture.md` | Architecture | 10 | | new: coordinator and agents, `step.sh`, `harness.md` and the references, report formats, the three diagrams (`gates.svg`, `chain.svg`, `models.svg`) with the README's alt texts and its two "How it works" paragraphs |
| `workflow/_index.md` | The workflow in detail | 20 | `/docs/workflow/` | workflow intro, § Roles, § Phases at a glance, § Size × phase matrix, § Configuring the gates, `/fix`'s whole ### Size matrix as `## /fix size matrix` (heading, intro sentence, `fix-matrix` block, "Phase 4 reviewers" paragraph, up to ### Why these choices), § Agents whole (the `agents-table` block and all its text up to § Baseline); the table of the workflow pages follows the `**For**:` line, as on every index. Holds all three `sizes-*` blocks |
| `workflow/feat-phases.md` | Phase details | 10 | | workflow § Phase details |
| `workflow/fix.md` | /fix | 20 | | workflow § /fix without its ### Size matrix; in that section's place, between ### Gates and ### Why these choices, one line linking `_index.md#fix-size-matrix` |
| `workflow/tiny.md` | /tiny | 30 | | workflow § /tiny |
| `workflow/rebase.md` | When main moves | 40 | | workflow § When main moves |
| `workflow/state-file.md` | The state file | 50 | | workflow § The state file |
| `workflow/board-tracking.md` | Board tracking | 60 | | workflow § Board tracking |
| `workflow/baseline.md` | Baseline | 70 | | workflow § Baseline |
| `design-notes.md` | Design notes | 30 | `/docs/design/` | `docs/design.md`, whole |
| `contributing/_index.md` | Contributing | 40 | | CONTRIB intro, § Issues |
| `contributing/setup.md` | Setting up | 10 | | CONTRIB § Working on it (clone, `mise install`, `dev:install`, where things are, with `assets/` and `layouts/` added) |
| `contributing/sizes-and-generated-copies.md` | sizes.json and generated copies | 20 | | CONTRIB's sizes and diagrams bullets; CLAUDE's sizes and diagrams bullets, as prose |
| `contributing/tests-and-lint.md` | Tests and lint | 30 | | CONTRIB § Before you open a pull request; the test task list |
| `contributing/distribution-and-releases.md` | Distribution and releases | 40 | | CONTRIB § Releases; CLAUDE's three-ways, third-party-skill and release-please bullets |
| `contributing/writing-docs.md` | Writing docs | 50 | | new: the rules of [contracts/pages.md](contracts/pages.md) for contributors: the site, front matter, the `**For**:` line, tables, links, images, diagrams; and FR-023's sentence: bumping Hextra means re-diffing `layouts/_markup/render-link.html` against the new release and re-checking the pinned FlexSearch version |

The split pages keep their text. Only three kinds of change are made:

- each heading goes up one level;
- intra-page anchors become cross-page links;
- the front matter and the `**For**:` line are added.

### Repo root

`CONTRIBUTING.md` becomes a few lines: thanks, issues through the
templates, security through SECURITY.md, and the rest at
`docs/develop/contributing/`.

# Contract: pages and the README

The shape every page under `docs/` keeps, and the README's sections.
`develop/contributing/writing-docs.md` restates the page rules for
contributors.

## Every page and `_index.md`

```markdown
---
title: <same words as the # heading>
weight: <10, 20, …>
aliases: [/docs/<old>/]          # only the five pages in data-model.md
---

# <same words as title>

**For**: <who reads it>. <what it answers, one sentence>.
```

- Exactly one `#` heading. The site hides it, because the theme prints
  `title`. GitHub shows it.
- An `_index.md` follows the `**For**:` line with its table:

  ```markdown
  | I want to | See |
  |---|---|
  | <task, starting with a verb> | [<page title>](<relative path>.md) |
  ```

  - A group's table lists each page in the folder, one row each.
  - A section's table has one row per group (linking its `_index.md`)
    and one per page directly in the section (`develop/`: `architecture`
    and `design-notes`). It lists no page of a group, so a new page adds
    one row, to its own folder's table (FR-008, SC-010).

## Links

- **Page to page**: a relative `.md` path with an optional anchor, as in
  `../run/resume.md` or `../../develop/workflow/_index.md#configuring-the-gates`.
  A folder index is linked as its `_index.md`.
- **To the README**: never linked from `docs/`; the site's title already
  goes home.
- **Repo files outside `docs/`**: an absolute
  `https://github.com/pdemagny/logistics/blob/main/<path>` URL.
- **Images**: root-relative, `![<alt>](/docs/img/<name>.svg)`. A diagram's
  alt text says what the diagram shows.
- **Anchors**: GitHub's slug of the target heading (lowercase, spaces to
  `-`, punctuation dropped). Hugo's default heading ids follow GitHub's
  rule, but that is checked, not assumed: quickstart step 1 matches every
  site `#fragment` against the target page's `id`s, and step 3 matches
  every source anchor against GitHub slugs (research R13).

## Using pages (`docs/use/`)

- Written from the user's side: what to type, what you see, what to
  answer, what to change. How a run works gets one or two sentences, with a
  link to `develop/` for more.
- **Allowed names**: the slash commands (`/brief`, `/feat`, `/fix`,
  `/tiny`, `rebase`, `resume`, and the plugin forms `/logistics:…`); the
  `apm`, `mise`, `specify`, `gh` and `claude` commands; `./install.sh`
  (clone install); `.logistics.yml` and its keys (the gate keys are phase
  numbers, typed by the user); gate text as the user sees it.
- **Not allowed**: agent names (`feat-*`), `step.sh`, `harness.md`,
  state-file labels (`Current phase:` and the like), and phase numbers
  outside quoted gate text. There are three exceptions (FR-009, US1.4,
  SC-003):
  - `configure/measure-your-runs.md`, which keeps `docs/measure.md` whole,
    because the report prints the agent names (`feat-shipper`, `feat-*`);
  - the "Using the agents on their own" section of
    `run/build-a-feature.md`, where the user types agent names;
  - the phase-number gate keys (such as `3: hard`) in
    `configure/gates.md`, which the user types.
- **`start/install.md`** keeps these headings, with this numbering
  (scripts print them):
  - `## Prerequisites`
  - `## 1. Install the skills and agents`
  - `## 2. The third-party skills`
  - `## 3. Set up Spec Kit in each project`
  - `## 4. Wait for each agent (optional)`

  Under `## 1.`, the block below stays exactly as written, and only
  release-please changes the version:

  ````markdown
  <!-- x-release-please-start-version -->
  ```sh
  apm install -g pdemagny/logistics#v1.1.0 -t claude
  ```
  <!-- x-release-please-end -->
  ````

- **`start/first-feature.md`** walks one small run. At each stop it shows
  what to type and what you see:
  1. `/brief "<idea>"`: the interview, then the brief to confirm (gate);
  2. `/clear`;
  3. `/feat <brief>`: setup's summary, a spec question if one comes up, the
     plan and design-review gate (check the spec, decide on findings), the
     code-review gate if a finding needs you;
  4. the PR link, and the fact that it never merges.
- **`configure/sizes-and-models.md`** describes small, medium and large in
  prose and links to `../../develop/workflow/_index.md#size--phase-matrix`
  for the generated matrices. It copies no matrix.
- **`configure/update-and-uninstall.md`** keeps the headings `## Updating`
  and `## Uninstalling`, because SECURITY.md links `#updating`.

## Developing pages (`docs/develop/`)

- **Split pages** (`workflow/*`) and **moved pages** (`design-notes.md`)
  keep their text. Each heading goes up one level, a link into another
  split page becomes a cross-page link, and a link into `docs/use/` points
  at the page that now holds that topic.
- **`workflow/_index.md`** keeps the three `sizes-*` marker pairs and the
  text between them as `mise run diagrams` writes it. `/fix`'s
  `### Size matrix` and `## Agents` move there whole, hand-written text
  included (data-model.md, `workflow/_index.md` row); `fix.md` links
  `_index.md#fix-size-matrix` where its section was.
- **`contributing/writing-docs.md`** says that bumping Hextra means
  re-diffing `layouts/_markup/render-link.html` against the new release
  and re-checking the pinned FlexSearch version (FR-023).
- **`architecture.md`** shows `gates.svg`, `chain.svg` and `models.svg`.

## README (FR-013)

The seven parts, in order, about two screens (about 90 lines at most):

1. **`# logistics`**: the six badges, with the plugin badge's target
   changed to `https://pdemagny.github.io/logistics/use/start/install/`.
   Then the `###` headline as today, then one line on what it is: Claude
   Code skills and agents, built on Spec Kit.
2. **`## What it does for you`**: 8 to 10 bold capability lines, shipped
   capabilities only, no humanizer line. Each links one page under
   `docs/use/`:

   | Capability (tone, not final copy) | Link |
   |---|---|
   | Interviews you before it writes a line | `docs/use/start/first-feature.md` |
   | Writes the spec, plan, stories and tasks so you don't have to | `docs/use/run/build-a-feature.md` |
   | Sends a swarm of specialised reviewers after your design and your code | `docs/use/run/answer-a-gate.md` |
   | Right-sizes every model | `docs/use/configure/sizes-and-models.md` |
   | Stops you only when it matters, and never merges for you | `docs/use/configure/gates.md` |
   | Keeps your PR on top of main | `docs/use/run/when-main-moves.md` |
   | Has a second agent check every bug fix | `docs/use/run/fix-a-bug.md` |
   | Tells you what each run cost | `docs/use/configure/measure-your-runs.md` |
   | (optional 9th) Handles a typo in one session | `docs/use/run/tiny-change.md` |
   | (optional 10th) Moves your issue across your board | `docs/use/configure/board-tracking.md` |

3. **`## Commands`**: `/brief`, `/feat`, `/fix`, `/tiny` and `rebase`, one
   line each.
4. **`## How a run goes`**: the flow in one line of text (idea → brief →
   spec → plan → reviews → tasks → code → review → PR), then two sentences
   on gates and never merging, then a link to
   `docs/develop/architecture.md`. No image or `<img>`.
5. **`## Quick start`**: as today. Its install link becomes
   `docs/use/start/install.md`.
6. **`## Documentation`**: links to Using logistics
   (`docs/use/_index.md`), Developing logistics (`docs/develop/_index.md`),
   the roadmap, and CONTRIBUTING and SECURITY (absolute GitHub URLs).
7. **`## Status`** and **`## License`**: as today. The
   `<!-- x-release-please-version -->` marker stays on its line.

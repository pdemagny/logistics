# Implementation Plan: Docs by persona

**Branch**: `docs-by-persona` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/024-docs-by-persona/spec.md` (issue #124)

## Summary

The website moves from hugo-book to Hextra v0.13.0, with a magenta theme
and the sidebar on every page. `docs/` splits into `docs/use/` (Using
logistics, rewritten from the user's side) and `docs/develop/`
(Developing logistics: a new architecture page, `workflow.md` split along
its headings, `design.md` moved, contributing pages). The README becomes a
two-screen product page, and every file that names a doc path follows.

The build settings come from a throwaway Hextra build (research.md):

- `docs/` is mounted at the content root, so the sidebar's top level is
  the two sections and the edit links are right.
- A three-line patch to a copy of Hextra's link hook lets the README's
  GitHub-style `docs/…` links resolve on the home page. Its header comment,
  `.claude/CLAUDE.md` and `contributing/writing-docs` say to re-diff it
  when Hextra is bumped (FR-023).
- Diagrams are linked root-relative from an `assets` mount.

## Technical Context

**Language/Version**: Markdown pages; Hugo 0.171.0 extended (the
`mise.toml` pin) with Go 1.27 modules; CSS; one Go-template file; edits
to bash (`install.sh`, `preflight.sh`, tests) and Python 3.11
(`docs/diagrams/sizes.py`), limited to strings and paths.

**Primary Dependencies**:

- Hextra v0.13.0, a Hugo module that replaces hugo-book v0.15.0. Its
  minimum Hugo version is 0.146.0.
- FlexSearch 0.8.143, fetched from jsdelivr by Hextra at build time for
  search (`resources.GetRemote` in Hextra's `scripts/search.html`), then
  served from the site's own origin. `go.sum` doesn't cover it, so
  `hugo.toml` pins the version (FR-001, research R7).

**Storage**: N/A. Files in the repo.

**Testing**:

- `mise run docs`, with no `WARN` lines.
- `mise run lint`, `mise run test:apm` and the offline `test:*` tasks.
  `tests/sizes`, `tests/measure` and `tests/preflight` have expectations
  that change.
- `mise run diagrams`, with no drift.
- One-off link and anchor checks ([quickstart.md](quickstart.md)): page
  links and site anchors on the built `public/`, GitHub anchors and the
  script hints with a throwaway script in `/tmp` (research R13).

**Target Platform**: GitHub Pages (`pdemagny.github.io/logistics/`) and
GitHub's Markdown view. Both must resolve every link.

**Project Type**: documentation site and repo docs for a Claude Code
skills package.

**Performance Goals**: N/A. A static build of about 40 pages.

**Constraints**:

- No skill, agent or script behaviour changes (FR-022).
- The `sizes-*` regions are generated only.
- README.md and `docs/` stay the single mounted source.
- WCAG AA 4.5:1 for link and sidebar text.
- No private project names.
- No permanent link checker.

**Scale/Scope**:

- 16 pages and 4 indexes under `docs/use/`.
- 14 pages and 3 indexes under `docs/develop/` (the workflow overview is
  one of the indexes).
- README, about 90 lines.
- About 15 files with doc-path references ([contracts/doc-paths.md](contracts/doc-paths.md)).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check |
|---|---|
| I. Thin coordinators | Not touched. No skill or agent text changes. |
| II. The user decides at gates | Not touched. |
| III. One source of truth per fact | Kept. The generated regions move with their page: `sizes.py` has one target, `docs/develop/workflow/_index.md`, and `mise run lint` still fails on drift. `configure/sizes-and-models` links the matrices and copies none. The contributing pages link `.claude/CLAUDE.md` for the full rules, and carry only what CONTRIBUTING.md already carries. The constitution's own paths are updated (1.4.0 → 1.4.1, PATCH). |
| IV. Fixed report formats | Not touched. |
| V. Small and plain | Three new non-doc files, each required: `assets/css/custom.css` (FR-003, FR-006), `layouts/_markup/render-link.html` (a copy of Hextra's hook plus three lines, research R3) and the Hextra pin. The copy shadows the theme's hook, so its header comment, `.claude/CLAUDE.md` and `contributing/writing-docs` tell the next person who bumps Hextra to re-diff it (FR-023). No new script, task or workflow. |
| Distribution | Not touched. `apm.yml`, the plugin and `install.sh` ship the same files. Only the hint text changes. |
| Development workflow | The commits are conventional, one logical change each (research R9). No CHANGELOG or version is edited by hand, and the release-please markers are kept. |

**Result**: pass, both before and after Phase 1. No complexity tracking
needed.

## Project Structure

### Documentation (this feature)

```text
specs/024-docs-by-persona/
├── plan.md              # this file
├── research.md          # Phase 0: R1–R13, verified on a throwaway Hextra build
├── data-model.md        # Phase 1: entities and the full page inventory
├── quickstart.md        # Phase 1: validation steps
├── contracts/
│   ├── site.md          # hugo.toml, custom.css, link hook, what public/ must show
│   ├── pages.md         # page shape, link rules, Using rules, README sections
│   └── doc-paths.md     # every doc-path reference, old → new
└── tasks.md             # Phase 2 (not created here)
```

### Source Code (repository root)

```text
hugo.toml                        # Hextra, mounts, params, cascades (contracts/site.md)
go.mod, go.sum                   # Hextra v0.13.0, hugo-book gone
assets/css/custom.css            # new: accent, dark background, hidden first h1
layouts/_markup/render-link.html # new: Hextra's link hook + home-page docs/ strip
docs/
├── use/                         # Using logistics (data-model.md inventory)
│   ├── _index.md
│   ├── start/    _index, install, first-feature, check-your-setup
│   ├── run/      _index, build-a-feature, answer-a-gate, resume, fix-a-bug,
│   │             tiny-change, when-main-moves, troubleshooting
│   └── configure/ _index, sizes-and-models, gates, board-tracking,
│                 humanize-the-prose, measure-your-runs, update-and-uninstall
├── develop/                     # Developing logistics
│   ├── _index.md
│   ├── architecture.md
│   ├── workflow/ _index (overview + all sizes-* blocks), feat-phases, fix,
│   │             tiny, rebase, state-file, board-tracking, baseline
│   ├── design-notes.md
│   └── contributing/ _index, setup, sizes-and-generated-copies,
│                 tests-and-lint, distribution-and-releases, writing-docs
├── diagrams/                    # unchanged
└── img/                         # unchanged (mounted at assets/docs/img)
README.md, CONTRIBUTING.md, SECURITY.md
docs/diagrams/sizes.py, release-please-config.json, install.sh,
.apm/skills/feat/scripts/preflight.sh, tests/{sizes,measure,preflight,step,state,story},
.claude/CLAUDE.md, .specify/memory/constitution.md, .github/workflows/{check,docs}.yml
```

**Structure Decision**: two section folders with three groups under
Using and two under Developing, as the brief lays out. The workflow
group adds `tiny` and `baseline` (research R8), and Using adds
`configure/humanize-the-prose` (Assumption 5).

## How it is built

The order of the work follows the commits in research R9. Each step names
its contract.

1. **Theme** ([contracts/site.md](contracts/site.md)):
   - Run `hugo mod get github.com/imfing/hextra@v0.13.0`, then
     `hugo mod tidy`.
   - Rewrite `hugo.toml`.
   - Pin search's FlexSearch at `0.8.143` under `[params.search.flexsearch]`.
   - Add `assets/css/custom.css` and the patched copy of the link hook,
     with the header comment contracts/site.md gives.
   - Add `assets/**` and `layouts/**` to `docs.yml`'s `paths`.
   - Check: `mise run docs`, with no warnings.
2. **Move**: `git mv docs/measure.md docs/use/configure/measure-your-runs.md`
   and `git mv docs/design.md docs/develop/design-notes.md`. Then add the
   front matter (the title matches the heading, plus the alias), the
   `**For**:` line and the link fixes. Nothing else changes.
3. **Developer split** ([data-model.md](data-model.md),
   [contracts/pages.md](contracts/pages.md)):
   - Cut `docs/workflow.md` into `docs/develop/workflow/*.md` along its
     headings. Each heading goes up one level.
   - The overview keeps the intro, Roles, Phases at a glance, the Size ×
     phase matrix, Configuring the gates, `/fix`'s Size matrix (as `## /fix
     size matrix`) and Agents, with all three marker pairs.
   - `/fix`'s `### Size matrix` moves whole: its heading, its intro
     sentence, the `fix-matrix` marker block and the "Phase 4 reviewers"
     paragraph that ends "…use the phase 2 row.", up to but not including
     `### Why these choices`. `fix.md` keeps a one-line link to the
     overview's `#fix-size-matrix` where the section was.
   - `## Agents` moves whole: the `agents-table` block and all the text
     after it up to `## Baseline` ("`feat-code-reviewer` also runs
     `/fix`'s phase 4…" through the `Wrote:` rules).
   - Intra-page anchors become cross-page links, and `img/models.svg`
     becomes `/docs/img/models.svg`.
   - Write `architecture.md`, from the README's "How it works" section,
     `.claude/CLAUDE.md` and `design.md`'s harness description. Its three
     diagrams use the README's alt texts.
   - Write the contributing pages from CONTRIBUTING.md's sections, cut
     `CONTRIBUTING.md` to a few lines, and write the indexes (a section's
     table: one row per group and per direct page; a group's: one row per
     page). `writing-docs` carries FR-023's re-diff sentence.
4. **Path fixes** ([contracts/doc-paths.md](contracts/doc-paths.md)):
   - Change `sizes.py`'s target. Run `mise run diagrams` and `sizes.py
     --check`.
   - Update release-please, the hints in `install.sh` and `preflight.sh`,
     the three test suites and the frozen fixtures, SECURITY, CLAUDE.md
     (its website bullet gains FR-023's re-diff sentence), the
     constitution (1.4.1) and `check.yml`.
   - Run lint and the tests.
5. **User rewrite** ([contracts/pages.md](contracts/pages.md), Using
   pages):
   - Write `docs/use/` from today's `install.md` and `usage.md`, along
     data-model.md's "From" column, from the user's side.
   - In `start/install.md`, keep its fixed headings and the release-please
     block.
   - Write the indexes. Delete `docs/install.md` and `docs/usage.md`.
   - The user-visible text comes from the skills' own messages
     (`.apm/skills/*/SKILL.md`), quoted as the user sees it.
6. **README** ([contracts/pages.md](contracts/pages.md#readme-fr-013)): the
   seven parts, no diagram, about two screens.
7. **Validate**: [quickstart.md](quickstart.md), steps 1–9.

## Assumptions

1. **URLs.** The site mounts `docs/` at the content root, so its URLs
   become `/use/…` and `/develop/…`, without `/docs/`. This is what makes
   the sidebar show the two sections at its top level (US4.2) and makes the
   edit links right. The five old URLs redirect (FR-014). Needs user: no.
2. **Link hook.** A project copy of Hextra's link render hook drops a
   leading `docs/` from `.md` links on the home page only, so the README's
   GitHub links resolve on the site (research R3). Needs user: no.
3. **Images.** Diagrams are linked root-relative (`/docs/img/<name>.svg`),
   from a `docs/img` → `assets/docs/img` mount. This form works on both
   GitHub and the site (research R4). Needs user: no.
4. **Overview page.** All three generated blocks live in
   `develop/workflow/_index.md`, so `sizes.py` keeps one target (FR-016).
   `/fix`'s Size matrix and the Agents section move there. /tiny and
   Baseline get their own pages (research R8). Needs user: no.
5. **Humanize page.** `install.md`'s "8. Humanize the prose (optional)"
   landed after the brief's mapping was written. It becomes
   `use/configure/humanize-the-prose.md`, and the README gets no humanizer
   capability line (the spec's Assumptions rule it out). Accepted at the
   design gate, now in FR-010. Needs user: no.
6. **One table line per new page.** Settled at the design gate (FR-008,
   US1.1, US3.1, SC-007): a group's index lists its pages, and a section's
   index lists its groups and its direct pages (architecture,
   design-notes), one row each. A new page adds one row, to its group's
   table, which is what SC-010 counts. Needs user: no.
7. **Internals in Using.** The three exempt places are now in FR-009,
   US1.4 and SC-003: `configure/measure-your-runs.md` (kept whole, with
   `feat-shipper` and `feat-*`), the "Using the agents on their own"
   section of `run/build-a-feature.md`, and the phase-number gate keys in
   `configure/gates`. Needs user: no.
8. **Badges.** "No image in the README" leaves the six badges, which
   FR-013 keeps. It rules out diagrams, screenshots and recordings. Needs
   user: no.
9. **The move commit.** Accepted at the design gate and written into
   FR-018: only the shipper commits, once, from the final files grouped
   by path, so only the two whole pages (measure, design) get a move
   commit, which keeps their history. `install.md`, `usage.md` and
   `workflow.md` are rewritten or split, so their successors show as new
   files (research R9). Needs user: no.
10. **Test fixtures.** The frozen test fixtures in `tests/step`,
    `tests/state` and `tests/story` that quote the old paths get the new
    ones, so SC-006's search is clean. No golden output quotes those lines
    (research R10). Needs user: no.
11. **Install headings.** `use/start/install.md` keeps fixed numbered
    headings (Prerequisites, 1–4). The hints name those numbers: "section
    6" becomes "section 4", and `preflight.sh`'s note gains "section 4".
    SECURITY's anchor `#2-the-third-party-skills` still resolves (research
    R11). Needs user: no.
12. **Site details.**
    - Hextra is pinned at v0.13.0, the latest tag; Hugo 0.171.0 meets its
      0.146.0 minimum, so there is no bump.
    - The navbar logo is off, since the repo has none and Hextra would
      show its own.
    - `docs.yml` also triggers on `assets/**` and `layouts/**`.

    Needs user: no.
13. **No build-time link failure.** `refLinksErrorLevel = "ERROR"` was
    checked and doesn't help: it applies to `ref`/`relref` only, and
    Hextra's link hook resolves `.md` links with `GetPage`, which fails
    silently and leaves the `.md` href. So no build setting is added, and
    the brief's "no permanent link checker" holds. Page links are checked
    from the built site (that leftover `.md` href), anchors there by
    matching `id`s, and the throwaway script keeps only GitHub-slug anchors
    and the script hints (research R13). An `errorf` in the copied hook
    would make broken page links fail every build; it is not added, since
    the brief rules out a permanent checker. Needs user: no.
14. **FlexSearch stays on the CDN.** Search's script is fetched from
    jsdelivr at build time, with its version pinned in `hugo.toml`.
    Vendoring it as a committed asset (`search.flexsearch.js`) is left for
    later. Needs user: no.

## Complexity Tracking

None. The Constitution Check passes.

# /feat state: Docs by persona: a product README, a user guide and a developer guide

- Branch: docs-by-persona Worktree: /home/pierre/Projects/logistics/.claude/worktrees/brief-docs-by-persona
- Size: medium
- Agents: specifier a861f905f46becd87, planner a820d8e4e14eca41f, tasker ab307e26cfa448364 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): msg, one logical change per commit, never co-author (the user is sole author); git as /usr/bin/git, one plain command per call; zsh, quote variables; rm/cp/mv are -i aliases: use command rm -f etc.; mise run lint and mise run test:apm before committing; a new docs/ page needs title and weight front matter; link repo files outside docs/ with absolute GitHub URLs, pages with relative ones; diagrams: mise run diagrams, commit docs/diagrams and docs/img; never hand-edit sizes-start/sizes-end blocks; CHANGELOG and versions are generated, never edit; PR body says Closes #124, never a commit message
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #124
- Gates: none

## Brief

- Size: medium — ~55 tasks expected: a theme switch (a new Hugo module), 15 user pages rewritten plus 6 section index pages, ~10 developer pages moved and split, the README rewritten, ~12 files with doc paths updated
- Short name: docs-by-persona
- Kind: feat
- Issue: #124

## Why
logistics wants outside users to try it and adopt it, and it will keep growing with more features and connectors. The docs serve two readers from one flat folder: someone enabling logistics on their project, who wants the commands and the steps, and someone working on logistics, who wants to know how the coordinator, the agents and `step.sh` fit together. Neither finds a clear starting point, and the README lists commands without saying what a run does for you. The docs need an organization that a new feature drops into without blurring the pitch, and a look worth landing on.

## Today
- The website is Hugo with the hugo-book theme (`hugo.toml:9`, `go.mod:5`), default colours, mounting `README.md` as the home page and `docs/` as the Docs section.
- `docs/` is one level: `install.md` (338 lines), `usage.md` (364), `workflow.md` (1,180), `measure.md` (244), `design.md` (240). `usage.md` is written by someone who knows the internals: phase numbers, agent names, `step.sh`.
- The README (137 lines) mixes the pitch, the quick start, and a "How it works" section (`README.md:75`) with two internal diagrams (`README.md:77`, `README.md:86`).
- Doc paths are named in code and config: `docs/diagrams/sizes.py:42` writes generated tables into `docs/workflow.md` between `sizes-start`/`sizes-end` markers; release-please rewrites a version block in `docs/install.md:56-60` (`release-please-config.json`); `install.sh` and `preflight.sh` print hints naming `docs/install.md` (with section numbers) and `docs/measure.md`; `hugo.toml`, `mise.toml`, `check.yml`, `CONTRIBUTING.md`, `SECURITY.md`, `.claude/CLAUDE.md` and the constitution name doc paths too.
- `mise run docs` is `hugo --gc --minify`, with no link check.

## Behaviour
### The site's look
- The website runs on [Hextra](https://github.com/imfing/hextra), pinned in `go.mod`, instead of hugo-book.
- Magenta accent through Hextra's variables in `assets/css/custom.css`: `--primary-hue: 325deg`, `--primary-saturation: 75%`, `--primary-lightness: 50%` in light mode and `75%` in dark mode (so links and sidebar text keep WCAG AA 4.5:1 contrast on both backgrounds); dark background `#1a1a1a` instead of Hextra's `#111`.
- Wide pages; every sidebar section open; the home page (README) on the docs layout, so the sidebar shows on every page.
- Search and a GitHub link in the top menu, an edit link on each page, a theme that follows the system with a toggle.
- The page's own `# Title` is hidden on the site by CSS in `custom.css` (hide the first `h1` of the content; Hextra prints the front-matter title); the files keep it for GitHub, each page's `title` front matter matches its `#` heading, and the `**For**:` line still shows.
- The home page gets the docs layout through a `[[cascade]]` with `type = "docs"` targeting `kind = "home"` in `hugo.toml`. hugo-book's settings (its `[params]`, the embedded link and image render hooks) are dropped or re-checked against Hextra, and the `docs/img` mount is kept only if a page still needs it. Hextra is pinned at a tagged version, and `mise run docs` builds without warnings.

### Two sections, one per persona
Each section and sub-section is a folder with an `_index.md` (`title`, `weight`) that opens with a `**For**:` line (who it is for, what it answers) and an "I want to | See" table of its pages. Each page has `title` and `weight` front matter, then its `#` title and a `**For**:` line.

```
docs/
├─ use/                     Using logistics: how, not why
│  ├─ _index.md
│  ├─ start/                Get started
│  │   install · first-feature (/brief → /clear → /feat) · check-your-setup
│  ├─ run/                  Run it
│  │   build-a-feature · fix-a-bug · tiny-change · answer-a-gate ·
│  │   resume · when-main-moves (rebase) · troubleshooting
│  └─ configure/            Change its defaults
│      sizes-and-models · gates · board-tracking · measure-your-runs · update-and-uninstall
└─ develop/                 Developing logistics: how it works
   ├─ _index.md
   ├─ architecture          coordinator vs agents, step.sh, harness.md, report formats + the 3 diagrams
   ├─ workflow/             today's workflow.md split: overview & size matrices · feat phases · fix · rebase · state file · board tracking internals
   ├─ design-notes          today's design.md
   └─ contributing/         setup · sizes.json & generated copies · tests & lint · distribution & releases · writing docs
```

- **Using logistics** (`docs/use/`) is rewritten from the user's point of view: what to type, what you see, what to answer, what to change. It is thorough on how to use logistics and says how it works in a sentence or two at most: no phase numbers, agent names, `step.sh` or state-file labels unless the user has to type or read them. Every task in today's `install.md` and `usage.md` is covered.
  - `start/first-feature.md` walks one small run end to end, with what the user sees at each stop.
  - `run/troubleshooting.md` grows from `usage.md`'s "When something goes wrong".
  - `configure/sizes-and-models.md` says in prose what each size gets and links to the generated matrices in `develop/workflow/`.
  - `configure/measure-your-runs.md` is today's `measure.md`, whole.
- **Developing logistics** (`docs/develop/`) explains in depth how logistics works. `architecture.md` is new: the coordinator and its agents, `step.sh`, the shared rules in `harness.md`, the report formats, and the three diagrams (`gates.svg`, `chain.svg`, `models.svg`). The rest is today's `workflow.md`, split along its headings, and `design.md`, moved, with links and paths fixed.
- Where each `##` topic of today's pages goes:

  | Today | Goes to |
  |---|---|
  | `install.md`: Prerequisites, 1. Install the skills and agents, 2. The third-party skills, 3. Set up Spec Kit in each project, 6. Wait for agents (optional) | `use/start/install` |
  | `install.md`: 4. Check | `use/start/check-your-setup` |
  | `install.md`: 5. Board tracking (optional) | `use/configure/board-tracking` |
  | `install.md`: 7. Configure the gates (optional) | `use/configure/gates` |
  | `install.md`: Updating, Uninstalling | `use/configure/update-and-uninstall` |
  | `usage.md`: 1. Brief, 2. Fresh context, 3. Build | `use/start/first-feature` (the walk-through) and `use/run/build-a-feature` (the reference) |
  | `usage.md`: Answering a gate, Phase 3–4: Plan and design review | `use/run/answer-a-gate` |
  | `usage.md`: Resuming | `use/run/resume` |
  | `usage.md`: Fixing a bug | `use/run/fix-a-bug` |
  | `usage.md`: A trivial change | `use/run/tiny-change` |
  | `usage.md`: When main moves | `use/run/when-main-moves` |
  | `usage.md`: Sizes, Tuning | `use/configure/sizes-and-models` |
  | `usage.md`: Using the agents on their own | a section of `use/run/build-a-feature` |
  | `usage.md`: When something goes wrong | `use/run/troubleshooting` |
  | `workflow.md`: Roles, Phases at a glance, Size × phase matrix, Configuring the gates (the mechanics) | `develop/workflow/` overview |
  | `workflow.md`: Phase details, Board tracking, The state file, When main moves, /fix, /tiny, Agents, Baseline | `develop/workflow/` pages along these headings |
  | `measure.md` | `use/configure/measure-your-runs`, whole |
  | `design.md` | `develop/design-notes`, whole |
- `docs/develop/contributing/` holds how to work on logistics; `CONTRIBUTING.md` stays at the repo root (GitHub reads it there) as a few lines linking to it.
- A new feature or connector is one page in the group it belongs to plus a line in that group's "I want to" table.

### The README as a product page
Its job: get a stranger to try logistics in five minutes, in about two screens. Sections, in order:
1. **Title, badges, headline**: badges and the headline as today, then one line on what it is (Claude Code skills and agents, built on Spec Kit).
2. **What it does for you**: 8–10 bold capability lines in concrete, appealing prose, each linking to its page under Using (the reviewers line links to `use/run/answer-a-gate`, which shows the findings from the user's side); shipped capabilities only. Tone, not final copy: "Interviews you before it writes a line", "Writes the spec, plan, stories and tasks so you don't have to", "Sends a swarm of specialised reviewers after your design and your code", "Right-sizes every model", "Stops you only when it matters, and never merges for you", "Keeps your PR on top of main", "Has a second agent check every bug fix", "Tells you what each run cost".
3. **Commands**: `/brief`, `/feat`, `/fix`, `/tiny`, `rebase`, one line each.
4. **How a run goes**: the flow in one line of text (idea → brief → spec → plan → reviews → tasks → code → review → PR), two sentences on gates and never merging, a link to Architecture. No diagram.
5. **Quick start**: as today.
6. **Documentation**: Using logistics, Developing logistics, the roadmap, CONTRIBUTING, SECURITY.
7. **Status, License**: as today, the release-please version marker kept on its line.

### Nothing breaks
- Every old page URL redirects through `aliases` in the new page's front matter:

  | Old URL | Redirects to |
  |---|---|
  | `/docs/install/` | `use/start/install` |
  | `/docs/usage/` | `use/_index` |
  | `/docs/workflow/` | `develop/workflow/_index` |
  | `/docs/measure/` | `use/configure/measure-your-runs` |
  | `/docs/design/` | `develop/design-notes` |
- `use/start/install.md` keeps the release-please version block: the `x-release-please-start-version` / `x-release-please-end` pair and the version string between them survive the rewrite, and `release-please-config.json` points at that file.
- Every file that names a doc path is updated: `docs/diagrams/sizes.py` (its `docs/workflow.md` target), `release-please-config.json`, the hints in `install.sh` and `preflight.sh` (their section numbers too), `hugo.toml`, `mise.toml`, `check.yml`, `CONTRIBUTING.md`, `SECURITY.md`, `.claude/CLAUDE.md`, the constitution, and `tests/` expectations that name them.
- Links between pages stay relative `.md` paths, so GitHub and the site both resolve them; repo files outside `docs/` are linked with absolute GitHub URLs.

## Out of scope
- A screenshot or terminal recording of a run in the README (needs a recording kept current; possible follow-up).
- The humanizer capability line (comes with #123) and any other unshipped capability in the README.
- A Connectors section or folder: board tracking is one page under `configure/`; future connectors get their pages when they ship.
- Rewriting the Developing section's content beyond the split, the new `architecture.md`, and path and link fixes.
- A permanent link checker for `mise run docs` (the acceptance check is one-off).
- Moving the diagram sources: they stay in `docs/diagrams/`, rendered to `docs/img/`.
- Changes to any skill, agent or script behaviour; only the doc paths they print change.

## Alternatives rejected
- Adding a capability list to today's README and leaving the docs as they are — doesn't separate the two readers or give new features an obvious place; the user wants organization and looks, not only a pitch.
- A flat Using section (one folder, ~11 pages ordered by `weight`) — the user preferred the three groups (start, run, configure).
- A Connectors sub-section or a third top-level Connectors section — structure for features that don't exist yet; board tracking is the only connector today.
- Moving today's `install.md` and `usage.md` text into the new pages with light trimming — keeps the voice of a reader who knows the internals; the user asked for a rewrite from the user's point of view.
- Splitting `measure.md` between the two sections — everything in it is about running the script and reading its report.
- Generating the size matrices in both sections — one generated copy in `develop/workflow/`, prose plus a link in Using.
- Two or three PRs (theme first, or theme / restructure / README) — the README links into the new pages and the move touches the same files as the path fixes; one PR with one commit per logical change.

## Acceptance
- The site builds with `mise run docs` on Hextra; in light and dark mode the accent and backgrounds match the values above; the sidebar shows Using logistics (Get started, Run it, Change its defaults) and Developing logistics, open, on every page including the home page.
- The README has no image, follows the seven sections above in that order, and from it alone a new reader can install logistics and start `/brief`; each capability line links to an existing page under `docs/use/`.
- Every `##` topic of today's `install.md` and `usage.md` maps to a page under `docs/use/`, and every `##` topic of `workflow.md` and `design.md` to a page under `docs/develop/`.
- A manual review of `docs/use/` finds no internals: the names allowed are the slash commands, `apm`, `mise`, `specify`, `gh` and `claude` commands, and gate text as the user sees it; no agent name (`feat-*`), `step.sh`, `harness.md` or state-file label.
- The file `release-please-config.json` names for the install page contains the `x-release-please-start-version` and `x-release-please-end` markers.
- A one-off check (by hand or a throwaway script, not a new task) finds that every relative link and anchor in `docs/` and the README resolves, and the hints printed by `install.sh` and `preflight.sh` name existing pages and sections; `tests/preflight` expectations match the new hints.
- Each section and sub-section `_index.md` has a `**For**:` line and an "I want to | See" table listing every page in it.
- For each old URL, the built site has a redirect page to the new one.
- `grep -rn "docs/\(install\|usage\|workflow\|measure\|design\)\.md"` outside `specs/`, `.specify/bugs/` and `CHANGELOG.md` finds nothing.
- `mise run diagrams` leaves no drift; `mise run lint`, `mise run test:apm`, `mise run test:preflight` and every offline test pass; the `check` and `docs` workflows pass on the PR.

## Constraints / decisions already made
- One PR, one commit per logical change (theme, move, user rewrite, developer split, README, path fixes). The move commit relocates pages verbatim (`git mv`) before any split or rewrite, so git tracks the renames and content changes are reviewable on their own.
- Never edit between `sizes-start`/`sizes-end` markers by hand: change `sizes.py`'s target and run `mise run diagrams`; commit `docs/img` with its sources.
- README.md and `docs/` stay the single source, mounted by `hugo.toml`, never copied; a page needs `title` and `weight` front matter.
- The release-please version markers (README, the install page) keep working; never edit the versions by hand.
- Hextra's minimum Hugo version must be met by the `hugo-extended` pin in `mise.toml` (0.171.0 today).
- Never name private projects from outside this repo in the docs, commits or PR.
- The README's capability lines are a starting tone; the user iterates on the copy.

## Log

- [x] 0 Setup — brief specs/briefs/docs-by-persona.md, size medium, issue #124; board move to In progress ok; worktree fast-forwarded onto origin/main 0b49df9
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 Newcomer installs and runs from the user guide (P1); US2 Stranger tries logistics from the README (P1); US3 Contributor learns from the developer guide (P2); US4 Site looks distinct and navigates by persona (P2); US5 Nothing that worked before breaks (P1)
    - Requirements: 22; FR-001 Hextra pinned, build without warnings; FR-003 magenta accent and #1a1a1a dark background at AA contrast; FR-009 no internals in docs/use; FR-013 README seven sections, no image; FR-014 aliases for 5 old URLs; FR-015 release-please markers kept; FR-016 all doc-path references updated; FR-018 git mv move commit first, one PR
    - Spec assumptions: 1. Link and anchor check is a one-off, not a new task (recommended: keep as written); 2. Old usage URL redirects to the Using index since no single successor exists (recommended: keep as written); 3. Hextra's current tag works with the pinned Hugo or the pin is bumped within this feature (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: 5, 9; constitution: pass; blockers: none; size trigger: dependency
- [!] 4 Design review — unparsable: 4-4c.md: line 4 (Paraphrase vs brief (4c)) — a value outside its format; reformat 1 of 1
- [x] 4 Design review [hard] — D3, D4, D7, D8 need you; assumption 5 needs you; assumption 9 needs you
    - D1 plan.md: Technical Context (Primary Dependencies); contracts/site.md: `hugo.toml` `[params]` — Search pulls FlexSearch from jsdelivr at build time, and the plan never says so: Hextra v0.13.0's `layouts/_partials/scripts/search.html` calls `resources.GetRemote` on `https://cdn.jsdelivr.net/npm/flexsearch@0.8.143/dist/flexsearch.bundle.min.js` (search is on by default and the plan adds a Search menu item). The site then serves that file from its own origin with an `integrity` hash computed from whatever was fetched, so the hash proves nothing, and `go.sum` does not cover the file. A compromised or changed CDN response at build time would ship as first-party script on the Pages site, and a later Hextra bump can change the version without anyone noticing
    - D2 contracts/site.md: `layouts/_markup/render-link.html` — The copied link hook won't pick up upstream fixes. `layouts/_markup/render-link.html` replaces Hextra's own hook, which parses URLs and emits them with `safeURL`. If a later Hextra release fixes that hook, the project copy hides the fix, and nothing in the plan says to check for one
    - D3 plan.md: Source Code tree (`docs/develop/contributing/`), How it is built step 3 — Six contributing files for a 96-line CONTRIBUTING.md that has four sections; each page adds front matter, a `**For**:` line, a `#` heading and two index-table lines (group and section) to keep in step forever, and the plan says they "carry only what CONTRIBUTING.md already carries" — rec: user (changes the brief's page list in FR-007/FR-011)
    - D4 quickstart.md: step 3; spec.md: Assumptions (one-off check), Out of scope (permanent link checker) — The throwaway link and anchor checker is hand-written Python in /tmp (slug rules, fenced-block skipping, relative and root-relative resolution), run once, so it costs real effort and catches nothing after the PR; Hugo can fail the build on broken `.md` links itself — rec: user (touches the "no permanent link checker" decision, though it is one config line)
    - D5 research.md: R9 Rationale; plan.md: Assumption 9 — Commits 3 to 6 leave `mise run lint` red between them (the hints and `sizes.py` name paths that a later commit creates), which defeats bisect and per-commit review for four of seven commits — rec: skip (the PR head is green and the shipper groups by path; the regrouping is guesswork for the shipper)
    - D6 plan.md: Summary, Constitution Check V; contracts/site.md — The project copy of Hextra's link render hook (`layouts/_markup/render-link.html`) shadows the theme's file, so each Hextra bump will need a diff and a re-patch with no signal that it drifted — rec: apply
    - D7 spec.md: SC-010, FR-008; plan.md: Assumption 6; data-model.md: Index table — SC-010 and the brief say a new feature is "one page and one table line", but FR-008, US1.1, US3.1 and plan Assumption 6 require two lines per new page (group index and section index), so the success criterion fails by its own design — rec: user (changes acceptance criteria of the spec)
    - D8 spec.md: US1 scenario 4, SC-003, FR-009; plan.md: Assumption 7 — US1.4 and SC-003 demand zero agent names, `step.sh`, `harness.md` or state-file labels in docs/use/, but plan Assumption 7, research R12 and quickstart step 7 allow matches in `configure/measure-your-runs.md` (kept whole, names feat-shipper and feat-*), the "Using the agents on their own" section, and phase-number gate keys in `configure/gates`. Today's measure.md has 3 such matches and usage.md 13, so the exceptions are real and a reviewer applying the spec literally would fail the page — rec: user (relaxes an acceptance criterion the brief also states without exceptions)
    - D9 plan.md: How it is built step 3; data-model.md: `workflow/_index.md` and `workflow/fix.md` rows; research.md: R8 — The split of `/fix`'s `### Size matrix` is under-specified. In docs/workflow.md (lines ~920-952) that section is an intro sentence, the fix-matrix marker block, and a long hand-written "Phase 4 reviewers" paragraph ending "…use the phase 2 row.", sitting between "Gates" and "Why these choices". The plan says only "/fix without its Size matrix" stays in fix.md and "`## /fix size matrix`" goes to the overview — rec: apply
    - D10 contracts/pages.md: Links, Anchors; quickstart.md: steps 1 and 3 — The site-side link check does not cover anchors. Quickstart step 1 greps only for hrefs ending in `.md`; fragments are checked only by a throwaway script that uses GitHub's slug rule, and pages.md asserts "Hugo produces the same" without evidence. Headings such as "Size × phase matrix" (`#size--phase-matrix`, which `sizes-and-models` links), "Phase 3–4: …" and "/fix size matrix" are exactly where slugs can differ — rec: apply
    - D11 plan.md: Constitution Check V; contracts/site.md: render-link.html; doc-paths.md: `.claude/CLAUDE.md` website bullet — The copied link hook (`layouts/_markup/render-link.html`) pins a Hextra internal. Nothing tells the next person who bumps Hextra in go.mod to re-diff it; a stale copy silently overrides the new theme's hook (external-link and fragment handling) — rec: apply
    - D12 research.md: R9 Rationale — Commits 3 to 5 of R9 each leave `mise run lint` or a test red (sizes.py, the measure test and the hints point at paths the next commit creates), and the repo rule is lint before every commit. R9 admits it and the PR head is green, so this only costs `git bisect` — rec: skip (acknowledged in R9; the brief lists "path fixes" as its own logical change)
    - answer: approved (user: "ok")
    - answer: fix D7 (user: "ok")
    - answer: fix D8 (user: "ok")
    - answer: fix D4 (user: "ok")
    - answer: leave D3 (user: "ok")
    - outcome: picked D1, D2, D4, D6, D7, D8, D9, D10, D11; rejected D3 (user: "ok"), D5 (as recommended), D12 (as recommended)
- [x] 3 Plan — amended (D1, D2, D4, D6, D7, D8, D9, D10, D11); assumptions needing you: none; constitution: pass; blockers: none; size trigger: dependency
- [x] 5 Tasks [hard] — size increase: medium → large (73 tasks)
    - answer: approved (user: "ok")
- [x] 6 US3 — not verified: none
    - wrote: assets/css/custom.css
    - wrote: layouts/_markup/render-link.html
    - wrote: docs/use/configure/measure-your-runs.md
    - wrote: docs/develop/design-notes.md
    - wrote: docs/develop/_index.md
    - wrote: docs/develop/architecture.md
    - wrote: docs/develop/workflow/_index.md
    - wrote: docs/develop/workflow/feat-phases.md
    - wrote: docs/develop/workflow/fix.md
    - wrote: docs/develop/workflow/tiny.md
    - wrote: docs/develop/workflow/rebase.md
    - wrote: docs/develop/workflow/state-file.md
    - wrote: docs/develop/workflow/board-tracking.md
    - wrote: docs/develop/workflow/baseline.md
    - wrote: docs/develop/contributing/_index.md
    - wrote: docs/develop/contributing/setup.md
    - wrote: docs/develop/contributing/sizes-and-generated-copies.md
    - wrote: docs/develop/contributing/tests-and-lint.md
    - wrote: docs/develop/contributing/distribution-and-releases.md
    - wrote: docs/develop/contributing/writing-docs.md
    - wrote: specs/024-docs-by-persona/tasks.md
- [x] 6 US3 [soft] — checks failed (retry 1 of 1): mise run lint, mise run test:measure
    - override: hard — US3 retry would not fix lint and test:measure: both fail on paths that US5 tasks T029 and T035 update (planned red intermediate state, D5/D12)
    - answer: approved (user: "ok")
- [x] 6 US3 — not verified: none
    - wrote: specs/024-docs-by-persona/tasks.md
- [x] 6 Implement [hard] — US3: checks fail after retry: mise run test:measure, mise run test:sizes
    - answer: approved (user: "didn't we just do that ?")
- [x] 6 US5 — not verified: none
    - wrote: specs/024-docs-by-persona/tasks.md
- [x] 6 US1 — not verified: none
    - wrote: docs/use/_index.md
    - wrote: docs/use/start/_index.md
    - wrote: docs/use/start/install.md
    - wrote: docs/use/start/first-feature.md
    - wrote: docs/use/start/check-your-setup.md
    - wrote: docs/use/run/_index.md
    - wrote: docs/use/run/build-a-feature.md
    - wrote: docs/use/run/answer-a-gate.md
    - wrote: docs/use/run/resume.md
    - wrote: docs/use/run/fix-a-bug.md
    - wrote: docs/use/run/tiny-change.md
    - wrote: docs/use/run/when-main-moves.md
    - wrote: docs/use/run/troubleshooting.md
    - wrote: docs/use/configure/_index.md
    - wrote: docs/use/configure/sizes-and-models.md
    - wrote: docs/use/configure/gates.md
    - wrote: docs/use/configure/board-tracking.md
    - wrote: docs/use/configure/humanize-the-prose.md
    - wrote: docs/use/configure/update-and-uninstall.md
    - wrote: specs/024-docs-by-persona/tasks.md
- [x] 6 US2 — not verified:
    - n/a → quickstart step 8: install logistics in a scratch project from the README alone and start /brief → manual step needing an interactive Claude Code session
    - wrote: specs/024-docs-by-persona/tasks.md
- [x] 6 US4 — not verified:
    - T068 → mise run docs:serve visual check (light and dark mode, accent, link contrast against R6) → no browser to render the site; static checks passed (custom.css #1a1a1a in the compiled CSS, theme toggle, search input, GitHub menu, edit link, **For**: line in the HTML)
    - wrote: specs/024-docs-by-persona/tasks.md
- [x] 6 Implement [soft] — tasks done: 73 (2 not verified); checks pass
- [!] 7 Code review — report missing: 7-7c.md; fresh spawn 1 of 1
- [!] 7 Code review — report missing: 7-7d.md; fresh spawn 1 of 1
- [x] 7 Code review [hard] — criterion not met: US4-2 sidebar with both sections open on every page; criterion not met: US4-3 title printed once, For line shown, title matches heading
    - B1 hugo.toml:78-85 — Every regular page under docs/use/ and docs/develop/ renders with Hextra's default `single.html`, not the docs layout: with `docs/` mounted at the content root their type is `use`/`develop`, and only the home page gets `type = "docs"`. As a result there is no desktop sidebar on those pages (`sidebar.html` is called with `disableSidebar true`), the title is a centred h1 outside `.content`, and the page's own `#` heading is the first child of `.content`, so `.content > h1:not(:first-child)` does not hide it and the title shows twice. Built site: use/start/install/index.html and develop/architecture/index.html each hold `<h1 class="hx:text-center …">` plus `<div class=content><h1 …>`. Section `_index` pages and the home page are not affected — rec: apply
    - B2 hugo.toml:78-85, assets/css/custom.css:24-26 — wrong: the sidebar and the single title are missing on regular doc pages (same cause as the bug above) — rec: apply
    - C1 layouts/_markup/render-link.html:1-8 — yagni: layouts/_markup/render-link.html is a full copy of Hextra's hook for a three-line change; the file documents why and how to re-sync, and the D4 decision accepts it, so keep it — rec: skip (needed for the README's docs/ links and already documented)
    - answer: approved (user: "ok")
    - outcome: picked B1, B2; rejected C1 (as recommended)
- [x] 7 review fixes — B1 → applied; B2 → applied (same fix as B1); C1 → skipped by the user; performance: none; checks: hugo --gc --minify -d <clean tmp dir> → pass (home, use/, develop/, use/start/ and regular pages use/start/install/, develop/architecture/, develop/contributing/setup/ all have the docs layout: sidebar with use/ and develop/ links, title div first in .content so the page's own h1 is hidden by the existing .content > h1:not(:first-child) rule; home keeps its single h1), mise run lint → pass, mise run test:apm → pass, mise run docs → pass; not verified: none
    - wrote: specs/024-docs-by-persona/contracts/site.md
- [x] 8 Ship

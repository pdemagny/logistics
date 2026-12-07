# Research: Docs by persona

Every decision below was checked against Hextra v0.13.0 and Hugo 0.171.0
(the `mise.toml` pin) with a throwaway site built outside the repo. The
findings marked **verified** come from that build's HTML.

## R1. Theme version

- **Decision**: Hextra `v0.13.0` (`github.com/imfing/hextra`), the latest
  tag on the Go module proxy on 2026-12-07. Install it with `hugo mod get
  github.com/imfing/hextra@v0.13.0`, then `hugo mod tidy` so `go.mod` and
  `go.sum` no longer list hugo-book.
- **Rationale**: its `theme.toml` and `hugo.toml` set the minimum Hugo
  version to `0.146.0`. The pin is `0.171.0`, so FR-002 needs no bump
  (`mise.toml` keeps `hugo-extended = "0.171.0"`).
- **Alternatives considered**: tracking `main` (rejected: FR-001 asks for
  a tag).

## R2. Where `docs/` is mounted

- **Decision**: mount `docs` at `content` (not `content/docs`), with
  `files = ["! img/**", "! diagrams/**"]`, and keep `README.md` at
  `content/_index.md`. The site URLs become `/use/…` and `/develop/…`. The
  five old `/docs/<page>/` URLs redirect through `aliases` (FR-014).
- **Rationale** (verified):
  - With home on the docs layout (FR-005), Hextra's sidebar starts at the
    home page. With `content/docs`, the sidebar shows a third node, "Docs",
    above both sections, and that node links to an empty auto-generated
    page. With `content`, the sidebar's top level is Using logistics and
    Developing logistics, as US4.2 asks.
  - Hextra builds the edit link as `base + <mount source dir> + <content
    path>`. With `content/docs` that gives `…/edit/main/docs/docs/…`, which
    is broken. With `content` it gives `…/edit/main/docs/use/start/install.md`,
    which is right.
  - Hugo 0.171 removed `excludeFiles` and errors on it. The filter is
    `files` with `!` globs. Without it, `img/` and `diagrams/` would become
    content sections.
- **Alternatives considered**: `content/docs` plus CSS that hides the
  "Docs" sidebar row and a copy of Hextra's `toc.html` to fix the edit URL
  (rejected: two overrides instead of one, and the empty `/docs/` page still
  shows in every breadcrumb). Two mounts, `docs/use` → `content/use` and
  `docs/develop` → `content/develop` (rejected: the edit URL doubles the
  folder again: `…/docs/use/use/…`).

## R3. README links on the home page

- **Decision**: add a project copy of Hextra's link render hook at
  `layouts/_markup/render-link.html`, changed in one place. On the home
  page only, a `.md` link's path loses a leading `docs/` before `GetPage`:

  ```
  {{- if .PageInner.IsHome -}}
    {{- $pagePath = replaceRE "^/?docs/" "/" $pagePath -}}
  {{- end -}}
  ```

  A comment at the top names the Hextra tag it was copied from and the
  three added lines, and says to re-copy the hook from the new tag and
  re-apply them when Hextra is bumped (FR-023). The copy shadows the
  theme's hook, so a fix in a later Hextra release (URL parsing,
  `safeURL`, external links, fragments) would be hidden without that
  re-diff. `.claude/CLAUDE.md`'s website bullet and
  `contributing/writing-docs.md` say the same in one sentence.
- **Rationale** (verified): on GitHub, the README must link
  `docs/use/start/install.md`. With R2's mount, that page's content path is
  `use/start/install`, so Hextra's own hook can't resolve the link and
  leaves a raw `docs/….md` href, which 404s on the site. With the
  three-line patch, the home page's links resolve to `/logistics/use/…/`
  and keep their fragments. Links between pages under `docs/` already
  resolve through Hextra's hook, `_index.md` targets and `#anchors`
  included.
- **Alternatives considered**: absolute site URLs in the README (rejected:
  FR-017; GitHub readers would leave GitHub). A small hand-written hook
  (rejected: it would lose Hextra's external-link and fragment handling). A
  copy is easier to diff against the next Hextra release.

## R4. Diagram images

- **Decision**: mount `docs/img` at `assets/docs/img`. Pages link a
  diagram root-relative as `![…](/docs/img/<name>.svg)`. This applies to
  `develop/architecture.md` (all three diagrams) and
  `develop/workflow/_index.md` (`models.svg`). Also add the
  `assets` → `assets` mount: once any mount targets `assets`, Hugo drops
  its default one, and `assets/css/custom.css` lives there.
- **Rationale** (verified): Hextra's image hook resolves a `/`-prefixed
  path through `resources.Get`, which gives `/logistics/docs/img/gates.svg`.
  A relative `../img/x.svg` is left as written, and the page URL is one
  folder deeper than its file, so it breaks on the site. GitHub reads a
  link that starts with `/` as relative to the repository root, so
  `/docs/img/x.svg` works there too.
- **Alternatives considered**: today's embedded image hook (rejected: it
  resolves `img/x.svg` only from the folder that holds `img/`, and no page
  is there any more). Static mount at `static/img` with `../../img/…`
  (rejected: wrong for regular pages, right only for `_index` pages).

## R5. Hiding the page's own `#` title

- **Decision**: put `.content > h1:not(:first-child) { display: none; }`
  in `assets/css/custom.css`.
- **Rationale** (verified on a regular page, a section index and the
  home page):
  - On a regular page, Hextra's title `<h1>` sits inside a `div` that is
    the first child of `.content`, and the page's own `<h1>` comes next.
  - On a section page, Hextra's title `<h1>` is the first child, and the
    page's own heading comes second.
  - On the home page, Hextra prints no title (the README has no front
    matter), so the README's `# logistics` is the first child and stays
    visible. The title therefore shows exactly once everywhere.
  - The `**For**:` paragraph is not touched.
- **Alternatives considered**: `h1:first-of-type`, which would hide
  Hextra's own title on section pages.

## R6. Colours and contrast

- **Decision**: `assets/css/custom.css` sets `:root { --primary-hue: 325deg;
  --primary-saturation: 75%; --primary-lightness: 50%; --hx-color-dark:
  #1a1a1a; }` and `.dark { --primary-hue: 325deg; --primary-saturation: 75%;
  --primary-lightness: 75%; }`.
- **Rationale**: Hextra's compiled CSS paints the dark background with
  `var(--hx-color-dark)` (`#111`). That variable is declared inside
  Tailwind's theme layer, so an unlayered `:root` rule overrides it. Hextra
  loads `custom.css` after its own CSS, so the later `.dark` rule wins over
  Hextra's `.dark` hue (204deg).
- **Contrast** (WCAG relative luminance, computed):

  | Use | Shade | Light (on #fff) | Dark (on #1a1a1a) |
  |---|---|---|---|
  | Links in content (`primary-600`) | L 45% / 67.5% | 5.29:1 | 6.15:1 |
  | Active sidebar item | `primary-800` on `primary-100` / `primary-600` | 7.23:1 | about 6:1 (6.15 on the bare background, the 10% tint barely changes it) |
  | `primary-500` (decoration only) | L 50% / 75% | 4.42:1 | 7.84:1 |

  The inactive sidebar text keeps Hextra's greys: `gray-500` on white is
  4.83:1, `neutral-400` on #1a1a1a is about 7.4:1. Every text use clears
  AA 4.5:1. `primary-500` (4.42:1 on white) is used for borders and rings,
  not text.
- **Alternatives considered**: none. FR-003 fixes the values.

## R7. Site settings (FR-004, FR-005)

- **Decision** (`hugo.toml`):
  - `[params.page] width = "wide"` and `[params.navbar] width = "wide"`,
    `displayTitle = true`, `displayLogo = false` (the repo has no logo, and
    Hextra would show its own).
  - `[params.theme] default = "system"`, `displayToggle = true`.
  - `[params.editURL] enable = true`, `base =
    "https://github.com/pdemagny/logistics/edit/main"`.
  - Two menu entries under `[[menu.main]]`: Search (`params.type =
    "search"`) and GitHub (`url`, `params.icon = "github"`).
  - A `[[cascade]]` with `target.kind = "home"` that sets `type = "docs"`
    and `params.editURL = "…/edit/main/README.md"`. The home page's mount
    gives no source folder to build the edit URL from, so it is set here
    (verified).
  - A second `[[cascade]]` that sets `params.sidebar.open = true` for every
    page. Hextra 0.13 already opens every item. The explicit setting keeps
    that if the default changes.
  - Search is Hextra's FlexSearch, on by default. Hextra's
    `layouts/_partials/scripts/search.html` fetches
    `https://cdn.jsdelivr.net/npm/flexsearch@<version>/dist/flexsearch.bundle.min.js`
    at build time with `resources.GetRemote` (default version `0.8.143` in
    v0.13.0), copies it into the site and adds an `integrity` hash computed
    from what was fetched. That hash proves only that the served file is
    the fetched one, and `go.sum` doesn't cover the file. So
    `[params.search.flexsearch] version = "0.8.143"` is set explicitly
    (FR-001): a Hextra bump then can't change the script silently.
    Vendoring it (`search.flexsearch.js` naming a committed asset) is left
    as a later option.
- **Dropped**: hugo-book's `[params]` (`Book*`), both
  `renderHooks.*.useEmbedded = "always"` settings (Hextra's own hooks
  apply, plus R3's), and the `docs/img` → `assets/img` mount (R4 replaces
  it).
- **Kept after re-check**:
  - `goldmark.renderer.unsafe = true`: the HTML comments for the
    release-please markers and `sizes-*` markers must reach the output as
    written.
  - `passthrough.enable = false`: the pages hold `$` in shell text, which
    Hextra's math passthrough would capture.
  - `highlight.noClasses = false`: Hextra ships the chroma class CSS.
  - `disableKinds`: no warnings with it (verified).
- The build of the throwaway site printed no `WARN` line.

## R8. Splitting `workflow.md` (FR-011, FR-016)

- **Decision**: `develop/workflow/_index.md` (the overview) holds all three
  generated blocks: `feat-matrix`, `fix-matrix` and `agents-table`.
  `sizes.py` keeps a single target file: `TARGETS` and `WORKFLOW` change
  their path, nothing else. To make that work:
  - `/fix`'s `### Size matrix` moves to the overview as `## /fix size
    matrix`, whole: the heading, the intro sentence ("Each cell: model ·
    effort…"), the `fix-matrix` marker block and the "Phase 4 reviewers"
    paragraph ending "…use the phase 2 row.", up to but not including
    `### Why these choices`. `fix.md` keeps a one-line link to the
    overview's `#fix-size-matrix` in its place, between Gates and Why
    these choices.
  - `## Agents` moves to the overview, whole: the `agents-table` block and
    all the hand-written text after it up to `## Baseline`
    ("`feat-code-reviewer` also runs `/fix`'s phase 4…", the tool-limit
    and commit rules, and the `Wrote:` rules).
  - Every other `##` gets its own page, along its headings: `feat-phases`
    (Phase details), `fix`, `tiny`, `rebase` (When main moves),
    `state-file`, `board-tracking` and `baseline`.
  - Each split page's headings go up one level, so its old `##` becomes
    its `#` title.
- **Rationale**: FR-016 and US5.3 name one target, "the new overview
  page". `configure/sizes-and-models` then links one page for every
  matrix. `tests/sizes` changes one path. The brief's mapping table lists
  /tiny and Baseline among the "pages along these headings", but its tree
  omits them. Each gets a page because neither fits another one.
- **Alternatives considered**: three target files, one per generated
  block (rejected: it contradicts FR-016's single target and splits the
  `tests/sizes` fixtures in three).

## R9. Commits (FR-018)

- **Constraint**: no agent in this run can commit an intermediate state.
  - The implementer never commits.
  - The shipper commits once, at the end, through `ship.sh`. Its
    `Commit:` entries group final working-tree paths, and the last one is
    the main change, whose subject becomes the PR title.
  - So a commit that moves `install.md`, `usage.md` or `workflow.md`
    verbatim, with a rewrite of the same file on top, can't be made.
- **Decision**: the shipper makes one commit per logical change, grouped
  by path, in this order:
  1. the run's `docs(specs)` commit;
  2. **theme**: `hugo.toml`, `go.mod`, `go.sum`, `assets/`, `layouts/`,
     `.github/workflows/docs.yml`;
  3. **move**: the two pages moved whole, `docs/measure.md` →
     `docs/use/configure/measure-your-runs.md` and `docs/design.md` →
     `docs/develop/design-notes.md`. Only their front matter,
     `**For**:` line and links change, so git records them as renames;
  4. **developer split**: the rest of `docs/develop/`, the `docs/workflow.md`
     deletion, `CONTRIBUTING.md`;
  5. **path fixes**: `docs/diagrams/sizes.py`, `release-please-config.json`,
     `install.sh`, `.apm/skills/feat/scripts/preflight.sh`, `tests/`,
     `SECURITY.md`, `.claude/CLAUDE.md`, `.specify/memory/constitution.md`,
     `.github/workflows/check.yml`;
  6. **user rewrite**: the rest of `docs/use/`, the `docs/install.md` and
     `docs/usage.md` deletions;
  7. **README**, last, as the main change.

  The implementer moves the two whole pages with `git mv`, so their history
  follows.
- **Rationale**:
  - The order keeps FR-018's logical changes and the spirit of its move
    rule: a page moved whole keeps its history. The text of `install.md`
    and `usage.md` is rewritten, and `workflow.md`'s is split across eight
    pages, so a rename record would point at a file that no longer holds
    that text.
  - Commits 3–6 leave lint red in between: `sizes.py` or a hint names a
    path that the next commit creates. The PR head is green.
- **Accepted** at the design gate: FR-018 now states this rule.
- **Alternatives considered**:
  - The user makes the verbatim `git mv` commit by hand before the
    implement phase (rejected at the design gate: a manual step mid-run).
  - One squashed commit (rejected: FR-018).

## R10. Old paths in test fixtures (SC-006)

- **Decision**: replace the five old paths, by `sed` with their new
  paths, in the frozen fixtures that quote them:
  `tests/step/fixtures/logs/{fix-10-agents-report-files,feat-011-size-data}.md`,
  `tests/state/fixtures/{fix-10-agents-report-files,feat-011-size-data}.md`
  and `tests/story/fixtures/{006,009}-tasks.md`. Update the live test code
  in `tests/sizes/run.sh`, `tests/measure/run.sh` and
  `tests/preflight/expected/feat-resume-note.out`.
- **Rationale**: SC-006's search excludes only `specs/`, `.specify/bugs/`
  and `CHANGELOG.md`. No golden output quotes those fixture lines
  (checked with grep), so the tests keep passing. The test runs confirm it.

## R11. Hints printed by scripts (FR-016, FR-022)

- **Decision**: `use/start/install.md` keeps fixed numbered headings:
  `## Prerequisites`, `## 1. Install the skills and agents`, `## 2. The
  third-party skills`, `## 3. Set up Spec Kit in each project` and
  `## 4. Wait for each agent (optional)`. The hints name the page and these
  numbers (exact text in [contracts/doc-paths.md](contracts/doc-paths.md)).
  Only the printed text changes.
- **Rationale**: SECURITY.md's anchor `#2-the-third-party-skills` still
  resolves. The "section 6" hint becomes "section 4".

## R12. Content that the brief's mapping doesn't place

- `install.md`'s `## 8. Humanize the prose (optional)` landed (commit
  0b49df9) after the brief's mapping was written. It becomes
  `use/configure/humanize-the-prose.md`: one page plus one table line, the
  rule the spec sets for new features. The README gets no humanizer
  capability line (the spec's Assumptions rule it out). Accepted at the
  design gate; FR-010 names it.
- `measure-your-runs.md` stays whole. It keeps `feat-shipper` and
  `feat-*`, because `measure.py`'s report prints them and the user reads
  them (the exception in FR-009).
- "Using the agents on their own" (a section of `run/build-a-feature`)
  names agents because the user types them there (the same exception).
- `/feat`'s gate settings take phase numbers as keys (`3: hard`).
  `configure/gates` shows those numbers because the user types them.
- These three exceptions are now written into FR-009, US1.4 and SC-003.
  Today's `measure.md` has 3 such matches and `usage.md` 13.
- The README's badges are images, and FR-013 keeps them. "No image" means
  no diagram, screenshot or recording.

## R13. Checking links and anchors (SC-005, US5.6)

- **Question**: can Hugo fail `mise run docs` on a broken `.md` link
  through `refLinksErrorLevel = "ERROR"`, so the throwaway script shrinks?
- **Finding** (Hextra v0.13.0 source, `layouts/_markup/render-link.html`):
  no. `refLinksErrorLevel` sets the log level of `ref` and `relref` only.
  Hextra's hook resolves a `.md` link with `.PageInner.GetPage`, which
  returns nothing on a miss and logs nothing; the hook then leaves the
  original `.md` path as the `href`.
- **Decision**:
  - No build setting is added, and the copied hook gains no `errorf`
    (that would be a permanent link checker, which the brief rules out).
  - **Page links** are checked on the built site: an unresolved one keeps
    its `.md` href, so `grep` over `public/` for `.md` hrefs finds it
    (quickstart step 1). This covers GitHub too: the hook resolves a
    relative path against the file's folder, as GitHub does, and the
    home-page `docs/` strip matches GitHub's repo-root view of the README.
  - **Site anchors** are checked on the built site: every `href` with a
    `#fragment`, to the same page or another, must match an `id` in the
    target page's HTML (quickstart step 1). The first to look at is
    `#size--phase-matrix`, which `configure/sizes-and-models` links; then
    the slugs of headings with punctuation ("Phase 3–4: …", "/fix size
    matrix").
  - **GitHub anchors and hints** stay with the throwaway script in `/tmp`
    (quickstart step 3): each `#anchor` in `README.md` and `docs/**/*.md`
    matches a GitHub heading slug in its target file, and each
    `install.sh`/`preflight.sh` hint names an existing page and section.
- **Alternatives considered**: `refLinksErrorLevel` (has no effect here);
  an `errorf` in the copied hook (rejected: a permanent checker, out of
  scope); the full throwaway script resolving every link (rejected: the
  built site already shows every unresolved page link).

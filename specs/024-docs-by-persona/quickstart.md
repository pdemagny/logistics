# Quickstart: validating Docs by persona

Run from the worktree root, with the tools from `mise install` (Hugo
0.171.0, Go). Throwaway scripts go in `/tmp`, never in the repo: the link
check is a one-off, by the spec's Assumptions.

## 1. Build the site (US4, US5.1, FR-001)

```sh
mise run docs 2>&1 | tee /tmp/docs-build.log
grep -E 'WARN|ERROR' /tmp/docs-build.log   # expect nothing
```

Then check `public/` against
[contracts/site.md](contracts/site.md#what-the-built-site-shows-public):

- **Redirects** (SC-004): `grep -o 'url=[^"]*' public/docs/*/index.html`
  shows five redirects, each to its new page.
- **Unresolved page links** (SC-005, site side):
  `grep -rhoE 'href="?[^" >]*\.md(#[^" >]*)?' public | grep -v 'https://'`
  prints nothing. Hextra's hook leaves a page link it can't resolve as its
  `.md` path, so this covers every page link in `docs/` and the README
  (research R13).
- **Anchors** (SC-005, site side): over `public/**/*.html`, every `href`
  with a `#frag` that points at the same page or at another page under
  `/logistics/` has a matching `id="frag"` (or `id=frag`, after
  `--minify`) in the target page's `index.html`. Look at
  `#size--phase-matrix` first (linked from
  `use/configure/sizes-and-models`), then the fragments of headings with
  punctuation ("Phase 3–4: …", "/fix size matrix"). A throwaway loop in
  `/tmp` will do; expect 0 misses.
- **Sidebar**: on `public/index.html` and on
  `public/use/start/install/index.html`, the desktop sidebar's first-level
  links are `/logistics/use/` then `/logistics/develop/`, and every `<li>`
  in it has the class `open`.
- **Edit links**:
  - `public/use/start/install/index.html` links
    `…/edit/main/docs/use/start/install.md`.
  - `public/index.html` links `…/edit/main/README.md`.
- **Images**: `ls public/docs/img/` lists the three SVGs, and
  `public/develop/architecture/index.html` has three `<img>` pointing at
  them.

## 2. Look at it (US4.1–4.4)

`mise run docs:serve`, then open `http://localhost:1313/logistics/`.

- **Light and dark**: switch the toggle, and set the system theme for
  "system".
  - The accent is magenta.
  - The dark background is `#1a1a1a` (devtools, `body` background).
  - Links and sidebar text are readable. The contrast figures are in
    research.md, R6; spot-check one link per mode with the devtools
    contrast picker.
- **Pages**: on the home page and on any doc page:
  - The sidebar shows Using logistics (Get started, Run it, Change its
    defaults) and Developing logistics, open, on a wide layout.
  - The title shows once, and the `**For**:` line shows under it.
  - The top menu has search and GitHub.
  - "Edit this page" opens the right file on GitHub.

## 3. GitHub anchors and hints, one-off (SC-005, US5.6)

Page links are covered by step 1 (research R13). What is left is the
GitHub view of anchors. Write a throwaway script in `/tmp` (Python
standard library, run with `python3 -I`). Over `README.md` and
`docs/**/*.md`, for each link with an `#anchor` (same file or another),
check that the target file has a heading whose GitHub slug matches. Skip
fenced code blocks and `http(s)` links. Expect 0 failures. Also read the
hints:

```sh
grep -n 'docs/' install.sh .apm/skills/feat/scripts/preflight.sh
```

Each names an existing file. A "section N" hint names a `## N.` heading of
`docs/use/start/install.md`.

## 4. Old paths are gone (SC-006, US5.5)

```sh
git grep -nE 'docs/(install|usage|workflow|measure|design)\.md' -- ':!specs' ':!.specify/bugs' ':!CHANGELOG.md'
```

Expect no output.

## 5. Generated copies, release markers (US5.2, US5.3)

```sh
mise run diagrams && git status --porcelain docs/img docs/develop .apm/skills   # expect nothing
python3 -I docs/diagrams/sizes.py --check                                        # exit 0
grep -c 'x-release-please-start-version\|x-release-please-end' docs/use/start/install.md   # 2
grep -n 'docs/use/start/install.md' release-please-config.json                              # one match
```

## 6. Lint and the offline tests (SC-008)

```sh
mise run lint
mise run test:apm
for t in tracker spec-number secret-scan story state step sizes ship preflight trail measure; do mise run "test:$t" || break; done
```

All pass. On the PR, the `check` and `docs` workflows pass.

## 7. Pages and indexes (SC-002, SC-003, SC-007, FR-006, FR-008)

- **Front matter and headings**: for every `docs/**/*.md` outside `img/`
  and `diagrams/`, check four things:
  - front matter has `title` and `weight`;
  - the first `# ` line equals `title`;
  - the next non-empty line starts with `**For**:`;
  - in each `_index.md`, an `| I want to | See |` table follows.

  A throwaway loop in `/tmp` will do.
- **Index tables** (FR-008, SC-007): each group's table links every `.md`
  in its folder, one row each. Each section's table has one row per
  group (its `_index.md`) and per page directly in the section, and no
  row for a page inside a group.
- **Internals** (FR-009, SC-003):
  `grep -rnE 'feat-[a-z]+|step\.sh|harness\.md|Current phase' docs/use`.
  Only `configure/measure-your-runs.md` and the "Using the agents on their
  own" section of `run/build-a-feature.md` may match. Then read
  `docs/use/` once for phase numbers: only the gate keys in
  `configure/gates.md` and quoted gate text may hold them.
- **Topic mapping**: tick each `##` of today's `install.md` and `usage.md`
  against data-model.md's "From" column, and the same for `workflow.md` and
  `design.md`.

## 8. README (US2, SC-001, SC-009)

- It has the seven parts of
  [contracts/pages.md](contracts/pages.md#readme-fr-013) in order, and is
  90 lines or fewer.
- `grep -nE '<img|!\[' README.md` matches only the six badge lines.
- Every capability line links an existing `docs/use/` page (step 3 covers
  this).
- From the README alone, install logistics in a scratch project and start
  `/brief`.

## 9. Git history (FR-018)

- `git log --oneline origin/main..` shows, after the `docs(specs)` commit,
  six commits in research.md R9's order: theme, move, developer split,
  path fixes, user rewrite, README.
- `git show -M --stat <move commit>` lists the two whole pages as renames.
- `git log --follow docs/use/configure/measure-your-runs.md` and
  `git log --follow docs/develop/design-notes.md` reach back past the
  move.

# Contract: doc-path references (FR-016, SC-005, SC-006)

Every place outside `docs/` that names a page, with its new text. Only
the printed text and paths change; no script's behaviour does (FR-022).
Links inside `docs/` are listed by rule in [pages.md](pages.md).

## Code and config

| File | Today | Becomes |
|---|---|---|
| `docs/diagrams/sizes.py` (docstring, `TARGETS`, `WORKFLOW`) | `docs/workflow.md` | `docs/develop/workflow/_index.md` |
| `release-please-config.json` `extra-files` | `"docs/install.md"` | `"docs/use/start/install.md"` |
| `install.sh:4` (comment) | `(docs/install.md)` | `(docs/use/start/install.md)` |
| `install.sh:137` | `needed by measure.py only: docs/measure.md` | `needed by measure.py only: docs/use/configure/measure-your-runs.md` |
| `install.sh:142` | `(docs/install.md section 6)` | `(docs/use/start/install.md section 4)` |
| `install.sh:150`, `:154` | `see docs/install.md` | `see docs/use/start/install.md` |
| `install.sh:158` | `plugin or clone: docs/install.md section 2` | `plugin or clone: docs/use/start/install.md section 2` |
| `.apm/skills/feat/scripts/preflight.sh:1013` | `(docs/install.md)` | `(docs/use/start/install.md section 4)` |
| `hugo.toml` | the `docs/img` → `assets/img` mount and its comment | see [site.md](site.md) |
| `.github/workflows/check.yml:1` (comment) | `as CONTRIBUTING asks` | `as docs/develop/contributing/tests-and-lint.md asks` |
| `.github/workflows/docs.yml` | `paths` lists | add `assets/**` and `layouts/**` |
| `mise.toml` | no page path (only `docs/img` and `docs/diagrams`, which stay) | unchanged |

## Tests

| File | Change |
|---|---|
| `tests/sizes/run.sh` | `wf="docs/develop/workflow/_index.md"`. `mk()` creates `$root/docs/develop/workflow`. The fixture and expected file names (`workflow.md`) stay |
| `tests/measure/run.sh` | the `docs` case reads `$root/docs/use/configure/measure-your-runs.md`, and its messages and comments name that path. The `install-check` case expects the new `install.sh:137` line |
| `tests/preflight/expected/feat-resume-note.out` | the spawn note line carries the new `preflight.sh:1013` text |
| `tests/step/fixtures/logs/{fix-10-agents-report-files,feat-011-size-data}.md`, `tests/state/fixtures/{fix-10-agents-report-files,feat-011-size-data}.md`, `tests/story/fixtures/{006,009}-tasks.md` | each old path is replaced by its new one (research R10) |

Old to new path, for every replacement:

| Old | New |
|---|---|
| `docs/install.md` | `docs/use/start/install.md` |
| `docs/usage.md` | `docs/use/_index.md` |
| `docs/workflow.md` | `docs/develop/workflow/_index.md` |
| `docs/measure.md` | `docs/use/configure/measure-your-runs.md` |
| `docs/design.md` | `docs/develop/design-notes.md` |

## Prose files

| File | Change |
|---|---|
| `README.md` | rewritten ([pages.md](pages.md), README). It names no old path |
| `CONTRIBUTING.md` | a few lines: issues by template, security via `SECURITY.md`, everything else at `docs/develop/contributing/_index.md` |
| `SECURITY.md:26` | `docs/install.md#updating` → `docs/use/configure/update-and-uninstall.md#updating` |
| `SECURITY.md:32` | `docs/workflow.md` → `docs/develop/workflow/_index.md` |
| `SECURITY.md:49` | `docs/install.md#2-the-third-party-skills` → `docs/use/start/install.md#2-the-third-party-skills` |
| `.claude/CLAUDE.md` | see the bullets below this table |
| `.specify/memory/constitution.md` | principle III: both `docs/workflow.md` → `docs/develop/workflow/_index.md` (marked regions), and the hand-written group prose → `docs/develop/workflow/`. Version 1.4.0 → 1.4.1 (PATCH, wording), Last Amended 2026-12-07 |

`.claude/CLAUDE.md` changes in these places:

- "See README.md and docs/install.md" → `docs/use/start/install.md`.
- The sizes bullet: matrices and agents table "in
  `docs/develop/workflow/_index.md`"; the hand-written reviewer-group prose
  "in `docs/develop/workflow/`".
- The third-party skill bullet: "`npx skills add` line in
  `docs/use/start/install.md`".
- The website bullet:
  - "Hextra" in place of "hugo-book".
  - The page rule gains the `**For**:` line, a line in its own folder's
    "I want to | See" table (a group's table lists pages, a section's its
    groups and direct pages), and root-relative `/docs/img/…` images.
  - One sentence (FR-023): bumping Hextra in `go.mod` means re-diffing
    `layouts/_markup/render-link.html` against the new release and
    re-checking the pinned FlexSearch version in `hugo.toml`.
  - "see `docs/develop/contributing/writing-docs.md`".

## Left alone

- `specs/`, `.specify/bugs/` and `CHANGELOG.md`: they are records or
  generated.
- `docs/diagrams/` and `docs/img/`: same paths. `check.yml` still runs
  `git diff --exit-code docs/img`.

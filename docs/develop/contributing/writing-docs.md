---
title: Writing docs
weight: 50
---

# Writing docs

**For**: contributors writing or moving a page. It answers where a page goes, what shape it takes and how it links.

## The site

The website is [Hugo](https://gohugo.io) with the
[Hextra](https://github.com/imfing/hextra) theme, built from `README.md`
and `docs/` (`hugo.toml` mounts them; nothing is copied). `README.md` is the
home page; `docs/` is mounted at the content root, so `docs/use/start/install.md`
becomes `/use/start/install/`. Preview it with `mise run docs:serve`; build
it with `mise run docs`, which should print no `WARN` line.

`docs/` has two sections, one per reader:

- `docs/use/`: Using logistics, written from the user's side: what to
  type, what you see, what to answer, what to change. It names no agent,
  no `step.sh`, no `harness.md`, no state-file label and no phase number,
  except in three places: `configure/measure-your-runs.md` (the report
  prints agent names), the "Using the agents on their own" section of
  `run/build-a-feature.md`, and the gate keys in `configure/gates.md`
  (the user types them).
- `docs/develop/`: Developing logistics, for contributors: architecture,
  the workflow in detail, design notes and contributing.

## A page

Every page, `_index.md` included, starts like this:

```markdown
---
title: <same words as the # heading>
weight: <10, 20, …>
---

# <same words as title>

**For**: <who reads it>. <what it answers, one sentence>.
```

- `title` and `weight` are required; `weight` orders the sidebar, in steps
  of 10 within a folder.
- Exactly one `#` heading, the same words as `title`. The site hides it,
  since the theme prints the title; GitHub shows it.
- `aliases` is only for an old URL that must keep working.

## The index tables

Each folder's `_index.md` follows its `**For**:` line with a table:

```markdown
| I want to | See |
|---|---|
| <task, starting with a verb> | [<page title>](<relative path>.md) |
```

- A group's table (`use/start`, `use/run`, `use/configure`,
  `develop/workflow`, `develop/contributing`) lists each page in the
  folder, one row each.
- A section's table (`use/`, `develop/`) has one row per group, linking its
  `_index.md`, and one per page directly in the section. It lists no page
  of a group.

So a new page is one file plus one row, in its own folder's table.

## Links and images

- **Page to page**: a relative `.md` path, with an optional anchor:
  `../run/resume.md`, `../../develop/workflow/_index.md#configuring-the-gates`.
  A folder index is linked as its `_index.md`. The anchor is GitHub's slug
  of the heading (lowercase, spaces to `-`, punctuation dropped).
- **To the README**: never from `docs/`; the site's title goes home.
- **Repo files outside `docs/`**: an absolute
  `https://github.com/pdemagny/logistics/blob/main/<path>` URL.
- **Images**: root-relative, `![<what the diagram shows>](/docs/img/<name>.svg)`.
  That path works on GitHub (from the repo root) and on the site.
- **Diagrams** are D2 sources in `docs/diagrams/`, rendered by
  `mise run diagrams`: see
  [sizes.json and generated copies](sizes-and-generated-copies.md).

## Bumping Hextra

`layouts/_markup/render-link.html` is a copy of Hextra's link hook with
three added lines, so the README's `docs/…` links resolve on the home page.
The copy shadows the theme's own hook. So bumping Hextra in `go.mod` means
re-diffing `layouts/_markup/render-link.html` against the new release
(re-copy it and re-apply the three lines) and re-checking the FlexSearch
version pinned in `hugo.toml` against the one the new release expects.

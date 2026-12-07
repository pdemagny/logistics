---
title: sizes.json and generated copies
weight: 20
---

# sizes.json and generated copies

**For**: contributors changing a model, an effort, a reviewer group or a diagram. It answers which file to edit and what to regenerate.

`.apm/skills/feat/sizes.json` is the one source of the models, efforts and
loads of every phase at every size, and of both skills' reviewer groups
(`/feat` phases 4 and 7, `/fix` phase 4). Neither `/feat` nor `/fix` holds a
size table. To change any of them, edit `sizes.json` and run
`mise run diagrams`. That regenerates:

- `.apm/skills/feat/sizes.tsv`, which `step.sh` reads to print each spawn's
  model and effort. Never edit it in the repo;
- the size × phase matrices and the agents table in
  [the workflow in detail](../workflow/_index.md);
- row 1's sentence in `.apm/skills/brief/SKILL.md`;
- the model grid, `docs/img/models.svg`.

Each generated copy sits between a `sizes-start` and a `sizes-end` marker.
Never edit between a marker pair by hand: `mise run lint` fails when a copy
differs from what `sizes.json` gives. The prose around the tables,
including the description of the reviewer groups, stays hand-written, so
change it with the groups.

The diagrams are D2 sources in `docs/diagrams/`, rendered to `docs/img/` by
the same `mise run diagrams`; commit both. `models.svg` is drawn from
`sizes.json` by `docs/diagrams/sizes.py --d2`, so a change to the data needs
a re-render. A change to `/feat`'s phases or gates updates `gates.d2` and
`chain.d2`. The `check` workflow fails when `docs/img` differs from a fresh
render.

The full rules are in
[`.claude/CLAUDE.md`](https://github.com/pdemagny/logistics/blob/main/.claude/CLAUDE.md).

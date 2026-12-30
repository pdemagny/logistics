---
title: Board tracking
weight: 30
---

# Board tracking

**For**: anyone who keeps their issues on a GitHub Projects board. It answers how to have runs move the cards for you, and what to set on the board.

`/brief` and `/feat` can move a brief's issue across a GitHub Projects
board: Brief when the brief is written, In progress while it is built, In
review from the code review on. `/fix` moves a bug's issue the same way,
and `/tiny` the issue it is given or creates from its tiny brief. Which
moment sets which status: [Board tracking](../../develop/workflow/board-tracking.md)
in the workflow details.

It is off unless the repo has a `.logistics.yml` at its root with a
`tracker:` section:

```yaml
tracker:
  provider: github            # only value accepted
  project: https://github.com/users/<login>/projects/<number>   # or /orgs/<org>/...
  statuses:                   # option names of the board's Status field, exact case
    brief: Brief
    building: In progress
    review: In review
```

Exactly this shape: comments and quoted values are fine, other keys (but
a `gates:` section, [Configuring the gates](gates.md), a `humanize:`
line, [Humanizing the prose](humanize-the-prose.md), a `tdd:` section,
[Writing tests first](write-tests-first.md), a `review:` section,
[Files your tools rewrite](tool-rewrites.md), and a `move:` line,
[Moving onto a new main](moves.md)) or indents are
refused. Commit and push it: `/feat` builds in a worktree branched from
`origin/<default>`, which only sees what is pushed (without it the run
says so and skips its moves).

Then give `gh` (tested on 2.103.3) the `project` scope:

```sh
gh auth refresh -s project
```

That scope is broad: it grants read and write on every Projects board your
account can reach, not just this one. Without a `tracker:` section,
nothing calls `gh` for a board and the scope isn't needed.

## On the board

In the board's workflows:
- **Enable "Item closed"** (sets Done). Merging the PR closes the issue and
  this moves the card. Without it, cards stop at In review and you move
  them to Done by hand.
- **Check what "Pull request linked to issue" sets.** It fires when the
  run opens the PR (`Closes #N`) and could move the card back from In
  review; turn it off or point it at In review. It also fires when a
  release PR built from commits (release-please) copies a `Closes #N`
  footer, and moves the closed card from Done back to In review: the run
  keeps closing keywords in the PR body for that reason, so keep them out
  of the commits you write by hand too.

## Labels

**`feat` and `bug` labels in the repo.** The issues `/fix` creates are
labelled `bug` (one of GitHub's default labels); those `/brief` and
`/tiny` create take the label their brief's `Kind:` line names: `feat`
(also when the line is missing), `bug`, or none for `none` (a refactor or
docs change from `/tiny`). If the repo has no such label, the issue is
created without it and the run says so; create the labels (`gh label
create feat`, `gh label create bug`) to keep issues labelled.

## Repos you didn't write

A repo's `.logistics.yml` and a brief's `Issue:` line decide where the
writes go: they can point at any board your account can edit and add any
issue you can read to it. Each run starts by printing the board it will
write to (`tracker: ok users/<login>/projects/<n> ...`); on a repo you
didn't write, check that line before going on. The same file can soften
that repo's size gates (never a safety reason: [Configuring the
gates](gates.md)); setup shows the gates in force and where they come
from (`Gates in force (from origin/<default>:.logistics.yml): …`): check
that line as you check the tracker line.

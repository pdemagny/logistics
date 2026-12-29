---
title: Files your tools rewrite
weight: 47
---

# Files your tools rewrite

**For**: anyone whose tools rewrite a file nobody edits, such as `go.work.sum`. It answers which files a run puts back after a review, how to set the list and what a run never touches.

Reviewers may not change files, so `/feat` and `/fix` stop when the
worktree differs after a review. Some tools rewrite a file by themselves:
in a Go workspace, any `go` command can add checksum lines to
`go.work.sum`. For the files on a list, the run puts the change back and
goes on, without asking.

## The list

With nothing set, the list is `go.work.sum` alone. To set your own, add a
`review:` section to `.logistics.yml`:

```yaml
review:
  tool-rewrites: [go.work.sum, poetry.lock]
```

Each item is the exact path of one file from the repo's top level. The list
is on one line; items may be quoted, and a `# comment` may follow it. A list
you write replaces the default, so keep `go.work.sum` in it if you still
want it put back. `[]` turns the behaviour off:

```yaml
review:
  tool-rewrites: []
```

## What happens after a review

A listed file that the review changed, and that had no uncommitted change
when the review started:

- changed or deleted: restored to its committed content;
- created during the review: deleted.

The run's log gets one line for each file, saying whether it was put back or
removed. When nothing else changed, the run goes on as if the worktree were
untouched.

## What it never does

- A listed file with uncommitted changes from before the review (modified,
  staged, deleted or untracked) is never modified or deleted. If it changes
  again during the review, the run stops and leaves it as it is.
- A file that is not on the list is never modified or deleted, and a change
  to it always stops the run. When listed files changed too, they are still
  put back, and the run names the others only.
- A file that was already on disk, ignored by git, is never deleted.

No setting changes these. The run also stops, naming the file, when a listed
file can't safely be put back or removed (it became a directory, it sits
behind a symbolic link, or git refuses).

Only what a review rewrites is handled. A file your tools rewrite while the
run writes, tests or ships the code stays changed, and can end up in the
pull request.

## Values that are refused

The run stops before it starts, with the line number and a hint, on:

- another key under `review:`, or `tool-rewrites:` outside it;
- a value that is not a one-line list (a block list with `-` lines
  included), or an empty item;
- an absolute path, a path holding `..`, a glob (`*`, `?` or `[`) or a
  directory ending in `/`;
- a path holding a comma, a quote, `\`, `$`, a backtick, `{`, `}`, `]`, a
  control character or an invisible character (zero-width or
  text-direction).

A path that names no file in the repo has no effect.

## Turning it on

The default needs nothing. For your own list, commit and push the file:
setup reads it from `origin/<default>`, shows `Files put back after reviews
(from origin/<default>:.logistics.yml): <list>`, and the run keeps that list
to its end, a resumed run included.

The `review:` section needs a logistics release that has it. Older versions
refuse an unknown top-level key and stop at setup, so update everyone who
runs logistics on the repo before you push it.

A repo you didn't write can set this list too. The most it can do is undo
what a review changed in a clean file, or delete a file that appeared while
a review ran: check the list setup shows.

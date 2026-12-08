---
title: Humanizing the prose
weight: 40
---

# Humanizing the prose

**For**: anyone who wants the docs, commits and PRs a run writes to read less like AI wrote them. It answers how to turn humanize on, what it changes and what it costs.

The prose a run writes into a project can read like AI wrote it:
not-X-but-Y contrasts, forced triads, one-line closers, inflated words.
logistics ships its own prose rules, a file that lists those patterns and
says how to rewrite text without them
([`humanize.md`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/references/humanize.md)),
and nothing else needs installing. A project turns them on with one
top-level key in `.logistics.yml`, beside `tracker:` and `gates:` or
alone:

```yaml
humanize: on
```

`on` in any case, quoted or not, with a `# comment` after it if you like;
the key missing, or any other value, is off. Nested under another key it
is refused like any unknown key, and the run stops before it starts.

## What it changes

When on:
- `/feat`'s code review gains a prose lens, in the same reviewer as the
  readability lens, with no extra agent. It reviews only the prose the run
  added or changed in the project's documentation (the changed lines and
  the sections around them), and its findings are fixed with the others.
- `/fix`'s code review gains a prose reviewer: in the one reviewer at
  small, a reviewer of its own at medium and large.
- The ship step of `/feat` and `/fix` runs on Sonnet instead of Haiku and
  passes the text it writes itself (doc entries, commit messages, the PR
  summary) through the prose rules.
- `/tiny` reads the prose rules and runs its doc edits, commit message and
  PR body through them before rereading them.

What it never touches: `spec.md`, `plan.md`, `tasks.md`, briefs,
capability maps, reports, state files, the bug trail, the issue body built
from a brief, code, code comments and strings in code, and existing text
the run did not change. The rules return the rewritten text; they never
rewrite a whole file.

Your conventions win. The prose lens, the ship step and `/tiny` follow the
project's `CLAUDE.md`, `AGENTS.md` and the docs they point to over the
prose rules (a project that allows dashes keeps its dashes), and use the
unchanged text around each edit as the writing sample; a new file follows
the conventions alone.

## What it costs

The prose rules file is read by the code reviewer that holds the prose
lens and by the ship step; the ship step moves from Haiku to Sonnet;
`/fix` at medium and large starts one more Sonnet reviewer. Off, none of
this happens: no agent, line, token or file read.

## Turning it on

Commit and push it: setup reads the value from `origin/<default>`, shows
`Humanize on (from origin/<default>:.logistics.yml)`, and the run keeps it
to its end (an edit takes effect on the next run).

The rules file ships with logistics, beside the scripts, so a branch can't
change the text the agents follow. If it is missing, `/feat`, `/fix` and
`/tiny` stop before they start with a one-line error: the install is
incomplete, so reinstall or update logistics.

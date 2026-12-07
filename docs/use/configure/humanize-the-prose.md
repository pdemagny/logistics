---
title: Humanizing the prose
weight: 40
---

# Humanizing the prose

**For**: anyone who wants the docs, commits and PRs a run writes to read less like AI wrote them. It answers how to turn humanizer on, what it changes and what it costs.

The prose a run writes into a project can read like AI wrote it:
not-X-but-Y contrasts, forced triads, one-line closers, inflated words.
[humanizer](https://github.com/blader/humanizer) (v4.0.0) is a skill that
lists those patterns and rewrites text without them. A project turns it
on with one top-level key in `.logistics.yml`, beside `tracker:` and
`gates:` or alone:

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
  summary) through humanizer.
- `/tiny` loads humanizer and runs its doc edits, commit message and PR
  body through it before rereading them.

What it never touches: `spec.md`, `plan.md`, `tasks.md`, briefs,
capability maps, reports, state files, the bug trail, the issue body built
from a brief, code, code comments and strings in code, and existing text
the run did not change. Only humanizer's embedded mode is used (it returns
the rewritten text); never its file mode, which rewrites a whole file.

Your conventions win. The prose lens, the ship step and `/tiny` follow the
project's `CLAUDE.md`, `AGENTS.md` and the docs they point to over
humanizer's rules (a project that allows dashes keeps its dashes), and
give humanizer the unchanged text around each edit as its writing sample;
a new file follows the conventions alone.

## What it costs

humanizer is about 8k tokens, read by the code reviewer that holds the
prose lens and by the ship step; the ship step moves from Haiku to Sonnet;
`/fix` at medium and large starts one more Sonnet reviewer. Off, none of
this happens: no agent, line, token or file read, and nothing checks
whether humanizer is installed.

## Turning it on

Commit and push it: setup reads the value from `origin/<default>`, shows
`Humanize on (from origin/<default>:.logistics.yml)`, and the run keeps it
to its end (an edit takes effect on the next run).

Install humanizer with the skills CLI, the sure route:

```sh
npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y
```

(`./install.sh deps` in a clone runs the same line.) Setup looks for
`humanizer/SKILL.md` in the main checkout's `.claude/skills/` and in
`~/.claude/skills/` only, never in a copy inside the run's worktree, so a
branch can't change the text the agents follow. With humanize on and
humanizer not found, `/feat`, `/fix` and `/tiny` stop before they start
and print that line. A humanizer installed only as a Claude Code plugin
(humanizer's own plugin route) is not found by `/feat` and `/fix`;
`/tiny` loads humanizer with its `Skill` tool, which does see a plugin's
skills, so it runs while the other two stop. APM installs it as a skill
with logistics in a project scope install; a user scope install (`apm
install -g`) may land it as a plugin instead, with the same result: then
use the npx line.

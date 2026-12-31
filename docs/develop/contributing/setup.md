---
title: Setting up
weight: 10
---

# Setting up

**For**: contributors. It answers how to get a working copy of logistics and where things are in it.

You need Claude Code, [mise](https://mise.jdx.dev) and the
[prerequisites](../../use/start/install.md#prerequisites).

```sh
git clone https://github.com/pdemagny/logistics
cd logistics
mise install            # the pinned tools
mise run dev:install    # symlink the skills and agents into ~/.claude, add the third-party skills
```

Edits apply in the next Claude Code session. `mise run dev:uninstall`
removes the links. `mise tasks` lists the rest.

Where things are:

```
.apm/skills/feat/             the orchestrator: phases and gate messages (no size table); sizes.json (the source of models, efforts, loads, reviewer groups), sizes.tsv (generated from it, read by step.sh)
.apm/skills/feat/scripts/     step.sh (the one call at each phase boundary: checks reports, decides gates, logs, prints the next spawn), tracker.sh (board moves), spec-number.sh (numbers the spec dir), story.sh (a story's tasks), state.sh (writes and queries the state file, report paths), ship.sh (the shipper's git and gh steps), preflight.sh (setup checks, hooks read as data, the /fix slug, the worktree's branch rename), trail.sh (rotate, sections, slug and redact for the bug trail), base-check.sh (runs a failing check on a clean copy of the base), secret-scan.sh, measure.py (run cost)
.apm/skills/feat/references/  harness.md: the coordinators' share of the rules /feat and /fix share (step script, gates, state file, board, resume); move.md (when main moved); rebase.md (the rebase entry point); known-red.md (the agents' rules for a check that may be broken on main)
.apm/skills/fix/              the bugfix orchestrator: assess, fix, test, review, ship (no size table)
.apm/skills/brief/            phase 1: interview, size, brief or capability map
.apm/skills/tiny/             a trivial change in one session: tiny brief, edit, checks, PR
.apm/agents/*.agent.md        one subagent per phase role
apm.yml                       APM package: metadata and the third-party skill dependencies
.claude-plugin/               Claude Code plugin and marketplace manifests
install.sh                    developer install (symlinks), deps, check, uninstall
tests/                        offline tests for the scripts (stub gh, fake GraphQL endpoint, scratch repos)
specs/, .specify/bugs/        records of the /feat and /fix runs that built this repo
mise.toml                     pinned tools and tasks (lint, check, test:*, docs, diagrams, dev:*)
docs/                         the documentation (use/ and develop/), published with README.md as the website
hugo.toml, go.mod             the website's Hugo config and theme, Hextra (`mise run docs:serve` previews it)
assets/                       the website's own CSS (accent colour, dark background)
layouts/                      the website's template overrides: a patched copy of Hextra's link hook
```

The rules for changing the skills and agents are in
[`.claude/CLAUDE.md`](https://github.com/pdemagny/logistics/blob/main/.claude/CLAUDE.md),
which Claude Code loads when you work in this repo. The ones that bite
most:

- `/feat` and `/fix` only coordinate. New work goes into an agent or
  `step.sh`, not the coordinator. `/tiny` is the exception: one session
  doing the work itself, kept under 200 lines by `mise run lint`.
- Every agent prompt ends with a fixed report format that `step.sh` parses
  and `/feat` or `/fix` reads as a digest (and `/tiny`, for
  `feat-code-reviewer`): change the agent, `step.sh` with its `tests/step`
  cases, and the skills together.
- The size tables and diagrams are generated: see
  [sizes.json and generated copies](sizes-and-generated-copies.md).

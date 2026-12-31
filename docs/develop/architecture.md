---
title: Architecture
weight: 10
---

# Architecture

**For**: contributors and the curious. It answers how a run is put together: who coordinates, who does the work, and what holds the rules.

## A coordinator and its agents

Each of `/feat` and `/fix` is a coordinating skill. The session you type in
runs it, and it does almost nothing itself: it never reads code and never
edits an artifact. Every phase runs in a fresh subagent (the specifier, the
planner, the reviewers, the implementer, the shipper), on a model and an
effort sized to the job. The coordinator spawns the agent, waits for its
report, and shows you the gate when one stops. That keeps the session you
type in small, and each agent starts with only what its phase needs.

`/brief` writes the brief in its own context before the build starts.
`/tiny` is the exception: one session that does a trivial change itself,
with no subagent unless the change touches a contract other files read.

The phase subagents are `.apm/agents/*.agent.md`. Their frontmatter carries
no model or effort: the coordinator passes both on every spawn. Tools are
limited with `disallowedTools`, a deny list. Which agent runs which phase,
on which model at each size, is in [the workflow in detail](workflow/_index.md#agents).

## The rules: `step.sh` and `harness.md`

The rules live once, in two places.

- **`step.sh`**
  ([source](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/scripts/step.sh))
  applies the rules a script can apply: it checks each report, decides the
  gates, merges review findings, runs the base check when main moved, and
  prints the next spawn with its model and effort (read from `sizes.tsv`,
  which is generated from `sizes.json`). It is the one call a coordinator
  makes at each phase boundary. A call already decided prints its decision
  again and writes nothing, so a repeated call is safe. Bash 3.2, no jq, no
  Python.
- **`harness.md`**
  ([source](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/references/harness.md))
  holds the coordinators' share of the rules `/feat` and `/fix` share: the
  step script, gates, review findings, the state file, board moves and
  resume. `/fix` reaches it as `../feat/references/harness.md`. Two
  references sit beside it: `move.md`, read only when main moved under a
  run, and `rebase.md`, the `rebase` entry point of both skills. They are
  written with named values that each skill's `## Harness values` block
  fills, and `mise run lint` keeps `/feat`-only words out of them.

Other scripts sit beside `step.sh` under the same rules: `ship.sh` (the
shipper's git and gh steps), `preflight.sh` (setup checks), `trail.sh` (the
bug trail's chores), `base-check.sh` (one check run on a clean copy of the
base commit), `tracker.sh` (board moves), `state.sh` (the state file) and
`story.sh` (one story's tasks). What the agents do when a check fails that
may already be broken on main is in `references/known-red.md`, which the
implementer, the `/fix` tester and the shipper read; `step.sh` decides.

## Report formats

Every agent prompt ends with a fixed report format. `step.sh` parses it,
and the coordinator reads only its digest, never the agent's work. Each
report ends with `Wrote:`, the absolute paths of the files the agent wrote,
which the coordinator checks on disk before it goes on. A report that
doesn't parse is written again by its agent, in the same format. So an
agent, `step.sh` (with its `tests/step` cases) and the skills that read
that agent's digest change together.

## How a run goes

![Sequence diagram of a small or medium feature: you, Claude Code and the agents. You always confirm the brief, and decide when a code review finding needs your call. The run also stops when the spec has open questions, when the plan and design review need your call (you then check the spec too), and when the consistency check finds serious gaps or tasks.md doesn't match the task list. Before each phase, if main moved, the run moves onto it and stops only for a conflict that changes behaviour; after the pull request, /feat rebase brings a conflicting PR onto the current main and pushes it.](/docs/img/gates.svg)

Agents do the work, each phase in a fresh one. Solid orange arrows are gates
where the run always waits for you; dashed ones wait only when something
needs your call. The spec stops only on an open question; otherwise you see
its summary at the plan and design review gate. By default a large feature
also stops after the plan, the design review, the tasks, each story and the
code review.

![From your idea to a pull request: brief, fresh reader, you confirm; spec, you answer its questions; plan; security, cost, and clarity and fit reviewed in parallel; you check the spec and decide on findings that need you, then spec and plan are amended; tasks and a consistency check; code written one story at a time; correctness, security, performance and over-engineering reviewed in parallel, readability after over-engineering; you decide on findings that need you; pull request. When the pull request conflicts, /feat rebase moves it onto the current main and runs the checks, you decide only on a conflict that changes behaviour, and it is pushed. A huge idea first becomes a capability map, one brief per capability.](/docs/img/chain.svg)

Each artifact is checked before the next one is built from it. Shown for
medium and large features, with one reviewer per lens; a small feature runs
one design reviewer and two code reviewers covering the same lenses.

## Models by size and phase

![Grid of phases by size, coloured by model: Opus plans at every size and runs most of a large feature, Sonnet most of a small one, Haiku ships. Split cells are reviewers running in parallel (O = Opus, S = Sonnet).](/docs/img/models.svg)

The grid is drawn from
[`sizes.json`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/sizes.json),
the one source of models, efforts and reviewer groups. The matrices it
generates are in [the workflow in detail](workflow/_index.md#size--phase-matrix);
how to change them is in
[sizes.json and generated copies](contributing/sizes-and-generated-copies.md).

## Further reading

- [The workflow in detail](workflow/_index.md): every phase, gate and agent.
- [Design notes](design-notes.md): why it is built this way, and the
  Claude Code behaviour it relies on.
- [`.claude/CLAUDE.md`](https://github.com/pdemagny/logistics/blob/main/.claude/CLAUDE.md):
  the rules for changing the skills and agents.

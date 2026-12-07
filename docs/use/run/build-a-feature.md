---
title: Building a feature
weight: 10
---

# Building a feature

**For**: anyone building a feature with logistics. It answers what `/brief` and `/feat` do, what they take, and where the work ends up.

Everything here runs in Claude Code. A feature takes two commands, in two
contexts:

```
/brief "let users edit a stack's config from the CLI"
   … interview, brief, size …
/clear
/feat specs/briefs/edit-stack-config.md
   … gates …  → PR link
```

A bug takes one: `/fix #42` ([Fixing a bug](fix-a-bug.md)). So does a
trivial change, in a single session: `/tiny "fix the install link"`
([Making a trivial change](tiny-change.md)). For a guided first run, see
[Your first feature](../start/first-feature.md).

Words you'll meet:

- **Brief**: a one-page description of the feature (why, behaviour, scope,
  acceptance), written with you by `/brief`. `/feat` builds from it alone.
- **Size**: small, medium, large or huge. It picks the model and effort of
  every agent and how often the run stops for you
  ([Sizes and models](../configure/sizes-and-models.md)).
- **Gate**: a point where the run reports to you. At a *hard* gate it waits
  for your answer; at a *soft* one it reports and goes on
  ([Answering a gate](answer-a-gate.md)).
- **Agent**: each step of the run (plan, review, implement…) is done by
  its own agent, in a fresh context, which then reports back.
- **Lens**: one angle of a review (security, cost, performance…).
- **State file**: the run's memory, next to the spec: size, step, every
  decision you made. `/feat resume` and `/fix resume` start from it.

## Brief: `/brief "<idea>"`

Claude reads the code the idea touches, then asks you questions one at a
time (`interview-me`), each with its guess attached. When a question is a
real choice between roads, you get one table of the options by criteria,
the recommended one marked, before the guess; yes/no questions get none.
It proposes a size and writes the brief to `specs/briefs/<short-name>.md`
at the top of the repo (of its worktree when you run it in one): why, how
it's handled today, behaviour, out of scope, alternatives rejected,
acceptance, constraints, size, short name. Expect pushback: before writing
a decision down, Claude gives its strongest counter-argument. It ends by
printing the brief's absolute path; run outside a git checkout, it asks
for the repo's path before anything else (and stops without one), and the
brief never goes to a temporary dir.

A fresh agent then reads the brief without the interview, as the build
will. You confirm the brief together with its paraphrase of the feature,
its own size estimate and its findings `F1…`, each with a recommendation;
"ok" accepts them all.

Claude may also start it on its own when you ask it to build a feature.
It's not for bugfixes (use [`/fix`](fix-a-bug.md)), trivial changes (use
[`/tiny`](tiny-change.md)) or pure refactors. You can also write a brief
by hand in the same format and skip this step.

From a GitHub issue, run `/brief #N` (or pass its URL): Claude reads it
with `gh`, its title and body are the idea and its unchecked checklist
items are questions the interview answers. It reads the code and docs the
issue touches and opens with "Where it stands" (the ask, today with
file:line, what is decided, what is open), then asks its first question in
the same message. The brief records the issue, and the PR says
`Closes #N`, so merging closes it.

From a tiny brief, run `/brief <its path>` (`/tiny` hands you this when
the work outgrew it): its why, behaviour and acceptance stand, the
interview asks only for the rest, and the full brief keeps its short name
and issue. `/feat` refuses a tiny brief and points here or to `/tiny`.

**Board tracking** (optional): with a `tracker:` section in
`.logistics.yml` at the repo root, `/brief` and `/feat` move the issue
across a GitHub Projects board (Brief, In progress, In review; Done when
the PR merges). Each run first prints the board it will write to. A brief
without an issue gets one created after you confirm it at the gate. Setup:
[Board tracking](../configure/board-tracking.md).

**Huge** ideas (several capabilities that could ship on their own) get a
capability map in `specs/maps/<name>.md` instead: you approve the map, then
it writes the first capability's brief. Each later capability starts with
`/brief specs/maps/<name>.md <capability-id>`.

## Fresh context: `/clear`

The brief step ends by telling you to run `/clear`. Do it: the build
re-reads its whole context on every call, so starting it without the
interview in it is the single cheapest thing in the workflow. A skill
can't clear the context itself; that's why the workflow is split into two
commands at this point, where you are typing anyway. Opening a new
session works too.

Start that session on the model you want coordinating (Opus recommended):
the run's coordinator uses the session's model.

## Build: `/feat <brief>`

The session becomes a thin coordinator: it never reads code. Every step
runs in its own agent and Claude stops only at gates; see
[Configuring the gates](../configure/gates.md) for where it stops. It
ends with a PR link and never merges.

`<brief>` is the brief's path or just its short name (`/feat
edit-stack-config`): then `/feat` looks for `specs/briefs/<name>.md` in
this checkout and in the repo's other worktrees, asks when it finds more
than one, and names every path it searched when it finds none. Once the
brief is in the run's state file, `/feat` deletes it only when it is this
checkout's `specs/briefs/<short-name>.md`; any other brief (in another
worktree, or a file elsewhere you gave by path) stays, and the final
message names it.

A check an agent could not run (no credentials, a service down, a manual
step, a killed run) is never passed off as green: its task stays
unticked, the implementation gate lists it as Not verified, and the PR
body repeats it under `Not verified`. Run it and tick the task yourself.

The spec, plan, tasks and the run's state file live in
`specs/<NNN-name>/` (`specs/<name>/` until the PR is opened and the
folder numbered). The feature is built on branch `<name>`, in a worktree
under `.claude/worktrees/` when possible, so your checkout stays
untouched.

How the run works inside: [The workflow in
detail](../../develop/workflow/_index.md).

## Using the agents on their own

They're ordinary Claude Code subagents: "have feat-code-reviewer review my
uncommitted diff with lenses 7b and 7d", "have feat-design-reviewer review
this plan with lens 4b". Installed as a plugin, they're
`logistics:feat-code-reviewer` and so on. Agent files carry no model or
effort; outside the workflow an agent runs on the session's model unless
you name one.

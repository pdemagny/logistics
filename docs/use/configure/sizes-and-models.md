---
title: Sizes and models
weight: 10
---

# Sizes and models

**For**: anyone choosing a size for a run or changing the models it uses. It answers what each size changes and how to change a model or an effort.

`/brief` proposes a size; you decide. The size picks the model and effort
of every agent, how many reviewers read the code and how often the run
stops for you.

## The sizes

- **Tiny**: one reading, no design choice, about 10 files and 300 lines,
  nothing sensitive. There is no `/feat` run: [`/tiny`](../run/tiny-change.md)
  does it in one session, with no subagent.
- **Small**: up to about 30 tasks, with no new service, permissions,
  exposure or dependency; docs-only work is small too. Most steps run on
  Sonnet at medium effort, two reviewers read the code, and the run stops
  the fewest times.
- **Medium**: about 31 to 60 tasks, or a small feature that adds a
  service, permissions, exposure or a dependency. Opus plans, reviews the
  design's security, writes the code and reviews its correctness and
  security; five reviewers read the code.
- **Large**: more than about 60 tasks. Opus runs nearly every step, with
  higher effort on planning and reviews. By default the run stops after
  the plan, the design review, the tasks and each story
  ([Configuring the gates](gates.md)).
- **Huge**: several capabilities that could ship on their own. `/brief`
  writes a capability map, then one brief per capability; each gets its
  own `/feat` run and PR.

These task counts guide the brief's proposal; the size you confirm there
holds for the run. Once the tasks are written, fewer than expected change
nothing, and the run stops to propose a larger size only when there are
more than 45 on small or more than 90 on medium. It also asks, once, when
the plan of a small feature adds a service, permissions, exposure or a
dependency.

At any gate you can say `size large` (or small, medium): later steps use
the new size ([Answering a gate](../run/answer-a-gate.md)).

Every model and effort, step by step and size by size, is in the
generated matrices: [Size × phase matrix](../../develop/workflow/_index.md#size--phase-matrix).

## Changing a model or effort

[`.apm/skills/feat/sizes.tsv`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/sizes.tsv)
is what the runs read: it gives the model and effort of each agent, and
the run passes them on every agent call.

- **In a checkout**, edit
  [`.apm/skills/feat/sizes.json`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/sizes.json)
  (models, efforts and the reviewer groups of the design review, the code
  review and `/fix`'s code review) and run `mise run diagrams`, which
  regenerates `sizes.tsv` and the tables in [The workflow in
  detail](../../develop/workflow/_index.md).
- **In an install**, edit the installed `sizes.tsv`: the `row` line for
  the step, size and variant (`default`, or `humanize` for an agent run
  with `humanize: on`), and every `group` line that names that row. A
  group line carries its own model and effort (the strongest of its rows),
  and the groups are the reviewers the design and code reviews start.

| Setting         | Values                                                 | Effect                                                       |
| --------------- | ------------------------------------------------------ | ------------------------------------------------------------ |
| model           | `haiku`, `sonnet`, `opus`, `fable`, or a full model ID | capability vs. usage; Opus also has its own plan limit       |
| effort          | `low`, `medium`, `high`, `xhigh`, `max`                | thinking per step and number of tool calls on the same model |
| reviewer groups | `groups` in `sizes.json` (the `group` lines of `sizes.tsv`) | fewer reviewers = fewer cold starts                     |
| gates           | `gates:` in `.logistics.yml` ([Configuring the gates](gates.md)) | more stops where mistakes cost more                |

Suggested approach: run two or three real features, note the step where
results were weakest, and raise that step's effort before its model.
[Measuring what a run costs](measure-your-runs.md) shows where a run
spends.

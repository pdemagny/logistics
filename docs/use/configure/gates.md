---
title: Configuring the gates
weight: 20
---

# Configuring the gates

**For**: anyone who wants a run to stop more, or less, for them. It answers how to set where `/feat` and `/fix` stop, per project and per size.

By default a run's size decides where `/feat` and `/fix` stop for you (a
large feature stops after the plan, the design review, the tasks, each
story and the code review). A `gates:` section in `.logistics.yml` at the
repo root, with or without `tracker:`, changes that per phase, for every
size or per size. The keys are the phase numbers the gate headings show:

```yaml
gates:
  feat:
    3: hard                          # always stop after the plan
    6: { large: soft }               # no stop between stories on large
    4: { small: hard, large: soft }  # medium stays auto
  fix:
    1: "soft"                        # every size
```

| `/feat` key | Gate after |
|---|---|
| `2` | the spec |
| `3` | the plan |
| `4` | the design review |
| `5` | the tasks |
| `6` | each story |
| `7` | the code review |

| `/fix` key | Gate after |
|---|---|
| `1` | the assessment |
| `2` | the fix |
| `3` | the test |
| `4` | the code review |

Values are `soft`, `hard` or `auto` (the size's default); `/feat` 2–7 and
`/fix` 1–4 are settable, ship is not. `soft` lifts only the stop the size
adds: a finding that needs you, a security finding or any other safety
reason still stops the run. Comments and quoted values are fine; anything
else is refused with its line, and the run stops before it starts.

Commit and push it: setup reads it from `origin/<default>`, shows the
gates in force (`Gates in force (from origin/<default>:.logistics.yml):
…`), and the run keeps them to its end (an edit takes effect on the next
run). On a repo you didn't write, check that line: the file can soften
that repo's size gates, never a safety reason.

What each setting changes, gate by gate: [Configuring the
gates](../../develop/workflow/_index.md#configuring-the-gates) in the
workflow details. What to answer when a gate stops: [Answering a
gate](../run/answer-a-gate.md).

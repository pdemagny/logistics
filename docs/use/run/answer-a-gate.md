---
title: Answering a gate
weight: 20
---

# Answering a gate

**For**: anyone whose run has stopped and is waiting for an answer. It answers how to read a gate, how to decide on review findings, and what you can say.

A gate is the run reporting to you. At a *hard* gate it waits for your
answer; at a *soft* one it reports and goes on. Every gate has the same
shape:

```
## Phase 3–4: Plan and design review — needs your call
**What I did:** design review ×3 on spec + plan: 4a (opus · medium), 4b (sonnet · medium), 4c (sonnet · high)
**How a fresh reader understood it:** … (check it against what you meant)
**What you should know:** D2 needs you
**Your call:**
1. D2 [cost] … — apply or leave? reviewer: drops FR-004, which the brief asked for
2. D1 [sec] … — rec: apply
3. D3 [design] plan says `config.Load` validates the file; it doesn't → validate in the new command — rec: apply
**Next:** phase 5 Tasks
```

## Review findings

After the plan, reviewers read the spec and plan, each from one angle:
security, cost, and clarity and fit. After the code, other reviewers read
the diff for correctness, security, performance, over-engineering and
readability (and prose, with [`humanize: on`](../configure/humanize-the-prose.md)).
Each finding comes with a tag (`[sec]`, `[cost]`, `[design]`…) and a
recommendation:

- `apply`: the run applies it unless you say otherwise;
- `skip`: the run leaves it, with the reason;
- `user`: it needs your own answer, because it is a judgement call, drops
  something the brief asked for, or touches security.

On small and medium features, plan and design review share one gate,
which stops only when something needs your call. "ok" applies every
`apply` and leaves every `skip`; a `user` finding needs its own answer. A
size increase is always asked on its own; a decrease is applied and
logged.

When the spec leaves no question open, the run doesn't stop to ask. The
next gate (after the plan, on large features by default) opens with the
spec, the assumptions it was written on and the checklist question, and
"ok" accepts those too. A spec change you ask for there is written
together with the findings; going back to the spec (`back to N`, with
the number its gate heading shows) is for a rewrite.

The code review works the same way: plain findings are applied or left
without asking (a security finding with `apply` is fixed and listed in
the PR), and it stops for a decision or a security finding left unfixed.
A code review decision is `user apply` or `user skip`: it shows the way
it leans, and "ok" takes it (`fix <id>` or `leave <id>` overrides one). A
security finding left unfixed, and a finding with no recommendation, each
need their own answer: `fix <id>` or `leave <id>`. A project can soften
or harden the reasons a finding stops the run, by section or by why:
[Configuring the gates](../configure/gates.md#finding-reasons-at-code-review).
Each decision taken without you is listed in the PR body.

## What you can say

Answer in plain words ("apply D1, leave D2: behind the VPN"). Rejections
are logged with your reason and never proposed again. You can also say:

| Say                            | Effect                                                       |
| ------------------------------ | ------------------------------------------------------------ |
| `back to N`                    | rerun step N (as numbered in the gate headings) with what you now know |
| `skip N`                       | skip step N; the skip and your reason are logged             |
| `size large` (or small/medium) | change the size from now on; later steps use the new size    |
| `stop`                         | pause; the state file keeps everything                       |

Silence or an ambiguous answer is not taken as approval.

**Answer within the hour when you can.** After an hour the prompt cache
expires and the next call re-processes the whole context. Back later?
Prefer `/clear` then `/feat resume`: it starts from the state file, which
is smaller than the conversation ([Resuming a run](resume.md)).

Which gates stop and when: [Configuring the gates](../configure/gates.md).

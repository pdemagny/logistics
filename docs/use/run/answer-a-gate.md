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
size increase is always asked on its own: keep the size and the same
increase isn't asked again for the same reason. The run never lowers the
size by itself.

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

## At `/fix`'s assessment

When `/fix` stops after its assessment, the gate shows the open questions
with their recommended answers, the recommended remediation and its
alternatives, the change in behaviour and the assumptions
([what they are](fix-a-bug.md#questions-and-assumptions)). You can say:

- "ok": each question you didn't answer takes its recommended answer. A
  question with none, or a bug with no recommended remediation, needs your
  own answer first;
- an answer to a question, or a correction to an assumption ("ok, but put
  the test in the parser's folder"): yours replaces the original, with no
  new assessment;
- another remediation ("take the second alternative");
- `back to N`, with the number this gate's heading shows, when the
  assessment itself is wrong: it runs again, and its new questions and
  assumptions replace these.

What a gate showed you is not listed in the PR as decided without asking.
On a security bug, neither the PR nor the committed state file holds the
text of an assumption or of your answers at this gate. At its later gates
your answer is logged as typed: name an assumption by its number, and give
no exploit detail.

## When the implementer is blocked

The reason `design problem` (`US<n>: design problem` after a story) means
the implementer could not finish the work as specified, or that finishing
it would change something the spec or your answers decided. The run stops
at once, even with checks failing, and shows each `blocks:` line. Running
the same instructions again would hit the same wall, so it needs a
decision:

- after a `/feat` story, its review fixes or its ship fixes, `changed` with your decision
  ("flatten the lists, nesting is out of scope"): the implementer runs
  again with it and the blocker;
- `back to N` when an earlier step is wrong: the tasks or the plan in
  `/feat`, the fix or the assessment in `/fix`, whose gate takes no
  `changed`;
- `approved` keeps the work as built, its unfinished tasks unticked.

On a `/fix` security bug, your answer is logged as typed in the state file
the PR commits: name no exploit detail, assumption or earlier answer in it.

A problem the implementer solved within the spec is a note. It doesn't
stop the run by default: read the notes in the PR body, under **Decided
without asking** (on a `/fix` security bug, only how many there are). To be
asked after each story that has one, set
[`design-note: hard`](../configure/gates.md#design-note-at-implement).

## When a check is already broken on main

The reason `known red on <commit>: <checks>` means a check (build, lint,
tests, links) fails, and every error it shows is on main without your
change. The run knows it from running the check before its first edit, or on
a clean copy of main. The gate shows the check and its errors there, 20 at
most, and says so when the check stopped before its end: it then can't tell
what your change broke further on. You have two answers:

- `approved`: carry on. It covers all the errors that check has on that main
  commit, for the rest of the run, and the PR lists them under **Already
  broken on main**. Consider an issue for the check.
- have it fixed here: `changed` in `/feat`, and at a ship or after a move in
  `/fix`; `back to 2` at `/fix`'s other gates.

An error your change adds to such a check is never covered: it is handled as
any failing check. So is a check that could not be compared with main; the
gate then says why (`main not compared: …`). A check with more than 200
different errors is one of these: it is not recognised as broken on main,
even when it is.

**A ship is held** when a check fails just before the push: nothing was
pushed. `approved` accepts the checks broken on main and ships again;
`changed` has the failing check fixed, then ships. If your change broke the
check, choose `changed`: `approved` would only be held again.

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

**A ship stopped by the secret scan on a file** also takes `changed`, with
what to change: a fresh agent rewrites the fixture and the run ships again.
Name the hits by `<file>:<line>` and never type the value: your answer is
logged in the state file, which is pushed
([The secret scan](../configure/secret-scan.md#when-a-ship-stops)).

**Answer within the hour when you can.** After an hour the prompt cache
expires and the next call re-processes the whole context. Back later?
Prefer `/clear` then `/feat resume`: it starts from the state file, which
is smaller than the conversation ([Resuming a run](resume.md)).

Which gates stop and when: [Configuring the gates](../configure/gates.md).

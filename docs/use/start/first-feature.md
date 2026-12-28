---
title: Your first feature
weight: 20
---

# Your first feature

**For**: anyone who has installed logistics and wants to see a run end to end. It answers what to type and what you see at each stop, from the idea to the pull request.

Pick something small for a first run: a new flag, a short command, a
config option. The whole run is two commands in two contexts:

```
/brief "add a --json flag to the status command"
   … interview, brief, size …
/clear
/feat specs/briefs/status-json.md
   … gates …  → PR link
```

## 1. Describe the idea: `/brief`

Type, in Claude Code at the root of your project:

```
/brief "add a --json flag to the status command"
```

What you see:

- **The interview.** Claude reads the code the idea touches, then asks you
  questions one at a time, each with its guess attached. Answer in plain
  words; "yes" takes the guess. A question that is a real choice between
  roads comes with a small table of the options, the recommended one
  marked.
- **Pushback.** Before writing a decision down, Claude gives its
  strongest counter-argument. Keep or change your answer.
- **The brief, to confirm.** Claude proposes a size (small here), writes
  `specs/briefs/<short-name>.md`, and a fresh agent reads it as the build
  will. You see its paraphrase of the feature (check it against what you
  meant), its own size estimate if it differs, and its findings `F1…`,
  each with a recommendation. "ok" accepts them all; or say which to
  change.

It ends with the next step, ready to paste:

```
Brief saved: /home/you/your-project/specs/briefs/status-json.md
Start the build in a fresh context:
  /clear
  /feat /home/you/your-project/specs/briefs/status-json.md
```

## 2. Start fresh: `/clear`

Type `/clear` (or open a new session). The build should not carry the
interview: starting it without that context is the cheapest thing you can
do for the run. Start that session on the model you want coordinating;
Opus is recommended.

## 3. Build it: `/feat`

Paste the `/feat` line. From here the run works in its own worktree under
`.claude/worktrees/`, so your checkout stays untouched. What you see:

- **Setup's summary.** The size, the branch and worktree, and the gates in
  force. With board tracking, the board it will write to.
- **A spec question, if one comes up.** When the brief leaves something
  open, the run asks before planning. Answer it as you answered the
  interview.
- **The plan and design review gate.** Reviewers read the spec and plan
  for security, cost, and clarity and fit. On a small feature this gate
  stops only when something needs your call. When it stops, check the
  spec against what you meant, then decide on each finding marked for
  you; "ok" applies every recommendation.
  [Answering a gate](../run/answer-a-gate.md) shows a gate and the
  answers you can give.
- **The code review gate, if a finding needs you.** The code is written
  one story at a time and reviewed for correctness, security, performance,
  over-engineering and readability. Findings that are plain are applied
  without asking; a judgement call or a security finding left unfixed
  stops for you.

## 4. The pull request

The run ends with a link to the PR. It never merges: you review the PR
and merge it yourself. A check an agent could not run is listed in the
PR body under `Not verified`; run it before you merge.

If the session closes on the way, `/feat resume` picks the run up
([Resuming a run](../run/resume.md)).

## Next

- Everything `/brief` and `/feat` can do: [Building a feature](../run/build-a-feature.md).
- How often a run stops for you: [Configuring the gates](../configure/gates.md).

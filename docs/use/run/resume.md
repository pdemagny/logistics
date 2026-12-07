---
title: Resuming a run
weight: 30
---

# Resuming a run

**For**: anyone whose run was paused, closed or interrupted. It answers how to pick it up where it stopped.

```
/feat resume
/fix resume
```

`/feat resume` finds the latest unfinished `/feat` run (it asks if there
are several), recaps it, and shows the gate you were at. `/fix resume`
finds the unfinished `/fix` run in this checkout or any of its worktrees
(it asks when there are several) and continues where it stopped.
Installed as a plugin, they are `/logistics:feat resume` and
`/logistics:fix resume`.

Both start from the run's state file, which holds the size, where the run
is and every decision you made. Nothing you answered is asked again.

When to resume rather than answer in place:

- **You said `stop`** at a gate: the run paused there.
- **The session closed, crashed or ran out of context**: start a new
  session and resume.
- **You come back after more than an hour**: the prompt cache has expired,
  so the next call would re-process the whole conversation. `/clear` then
  resume is cheaper, because the state file is smaller than the
  conversation.
- **A ship step failed** with a message such as `! spec-number: error: …`:
  nothing was pushed; fix the cause, then resume
  ([When something goes wrong](troubleshooting.md)).

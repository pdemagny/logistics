---
title: Fixing a bug
weight: 40
---

# Fixing a bug

**For**: anyone fixing a bug with logistics. It answers what `/fix` takes, where it stops for you and what you answer.

```
/fix #42                      # a GitHub issue (or owner/repo#42, or its URL)
/fix "export drops the last row when the file has no trailing newline"
/fix resume
```

One command, no brief and no `/clear` step: `/fix` assesses the report
with Spec Kit's bug extension (install it once per project: `specify
extension add bug`), fixes it, has a different agent verify the fix,
reviews the code and opens a PR with `Fixes #N` when there is an issue.
Installed as a plugin, it is `/logistics:fix`. A report that turns out to
be a missing feature stops at the first gate and points to `/brief #N`.

## The gates you see

- **Assess**: the root cause, its confidence, whether it was reproduced,
  the remediation and the proposed size. It stops for you unless all of
  it is plain and safe; it always stops when the report comes from
  someone who is not an owner, member or collaborator of the repo
  (nothing from it runs unless you approve it), for a security bug, and
  before it creates an issue for a `"<symptom>"` with board tracking.
- **Fix**: shown when the fix deviates from the assessment or a check
  fails.
- **Test**: it also tries each check the fix could not run, and one it
  still can't run makes it `partial`, so the PR's `Not verified` section
  lists only checks the ship step could not run. `verified` goes on;
  `partial` asks for what is missing; a `failed` test goes back to the
  fix once, then asks you. A fix that is not `verified` ships only if you
  say so.
- **Code review**: the reviewers' recommendations are applied unless the
  bug touches security, is large, or a finding is a judgement call or a
  security finding left unfixed; then you pick.

The same answers work at every gate (`back to N`, `size <s>`, `stop`;
[Answering a gate](answer-a-gate.md)), except that assess, fix and test
can't be skipped. `/fix resume` finds the unfinished run in this checkout
or any of its worktrees (it asks when there are several) and continues
where it stopped.

How `/fix` works inside, with its models and board moves:
[/fix](../../develop/workflow/fix.md).

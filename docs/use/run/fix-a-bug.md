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
  the remediation and the proposed size. It stops when you have something
  to decide: an open question, a change in public behaviour or a large
  size. It always stops when the bug isn't reproduced with high
  confidence, when the report comes from someone who is not an owner,
  member or collaborator of the repo (nothing from it runs unless you
  approve it), for a security bug, and before it creates an issue for a
  `"<symptom>"` with board tracking. A medium size, or several possible
  remediations with one recommended, doesn't stop it. A project can change
  the first list, never the second:
  [assessment reasons](../configure/gates.md#assessment-reasons-at-assess).
- **Fix**: shown when the fix deviates from the assessment or a check
  fails.
- **Test**: it also tries each check the fix could not run. `verified`
  goes on. `partial` means the test could not confirm everything: it goes on
  when nothing could be done about it here, and stops when you can act or
  when the fix broke something ([below](#what-the-test-could-not-check)). A
  `failed` test goes back to the fix once, then asks you; one failed check in
  an otherwise good test asks you at once.
- **Code review**: the reviewers' recommendations are applied unless the
  bug touches security, is large, or a finding is a judgement call or a
  security finding left unfixed; then you pick.

The same answers work at every gate (`back to N`, `size <s>`, `stop`;
[Answering a gate](answer-a-gate.md)), except that assess, fix and test
can't be skipped. `/fix resume` finds the unfinished run in this checkout
or any of its worktrees (it asks when there are several) and continues
where it stopped.

## Questions and assumptions

The assessment asks you a question only when the options lead to different
behaviour for users and neither the report, the code nor the project's
conventions settle it. Each question comes with a recommended answer when
there is one.

Any other choice that changes what gets built or tested, and that a
reviewer could want otherwise, is an **assumption**: the choice, the answer
taken and why, on one line. For example `where the test goes → beside the
parser's tests — why: that folder covers this module`.

- **When the run stops** after the assessment, for whatever reason, the gate
  shows every question, the recommended remediation and the alternatives,
  the change in behaviour and all the assumptions. Correct any of them
  there: [At `/fix`'s
  assessment](answer-a-gate.md#at-fixs-assessment).
- **When it goes on**, one line gives the number of assumptions, and the PR
  body lists each under **Decided without asking**, with the remediation
  picked out of several. A security bug always stops, and its PR lists no
  such text.

The fix, its retry, the review fixes and the changes you ask for when the
ship is blocked all follow your answers and the assumptions. A review finding
that contradicts one is not applied, and is reported. What you ask for at a
blocked ship is applied even then, and the report names the answer or the
assumption it overrides by its number.

## What the test could not check

Each thing the test could not confirm is a **gap**, of one of three kinds:

| Kind | Meaning | By default |
|---|---|---|
| `can't run here` | nothing you could approve or start would let the check run on this machine: a live service, a real run of a workflow, a device | goes on |
| `needs approval` | the check could run here once you approve a command or start something | stops |
| `regression` | the bug is fixed, but the fix broke, or made worse, something that worked before | always stops |

A project can change the first two:
[test reasons](../configure/gates.md#test-reasons-at-test). When the run goes
on, one line gives the number of gaps. When it stops, the gate lists all of
them, and you can say:

- **the command is approved** ("yes, run `make device`"): a new test runs with
  it. The gate shows the exact command and says when it comes from the bug
  report, reaches the network or touches files outside the worktree. Approve
  your project's own commands (its tests, its build); read the others twice,
  or ship without that check;
- **`ship with partial`**: accept every gap listed and go on. A later test of
  the same fix doesn't ask about them again; a new or wider gap does. Going
  back to the assessment or to the fix forgets what you accepted;
- **`back to N`**, with the number the gate's heading shows, to redo the fix:
  usually the answer to a `regression`.

On a security bug nothing is remembered from one test to the next, so the
same gap can be asked about twice, and neither the PR nor the committed state
file holds a gap's text, only how many there are of each kind. The committed
test report does hold it.

**In the PR**, the verdict line gives the last test's verdict, and a `partial`
is never called verified. It says that you decided only when you did;
otherwise it says that the run went on without asking and points to **Not
verified**, which lists every gap of the last test with its kind. When the
bug itself could not be checked after the fix, that gap comes first. The PR
still closes the issue, so read that list before you merge.

How `/fix` works inside, with its models and board moves:
[/fix](../../develop/workflow/fix.md).

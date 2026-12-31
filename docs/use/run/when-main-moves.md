---
title: When main moves
weight: 60
---

# When main moves

**For**: anyone whose run or pull request falls behind main. It answers what the run does on its own, when it asks you, and how `rebase` brings a conflicting PR back.

```
/feat rebase           # every open PR of yours here that conflicts
/feat rebase 57        # one PR (number, URL or branch)
/fix rebase            # the same for /fix runs
```

## During a run

While a run is going, it keeps up with main on its own: before each step
(from Plan in `/feat`, from Fix in `/fix`) it checks whether main has
moved. When it has not, nothing changes and you see nothing. When it has,
the run moves onto the new main and the next gate says so, with the files
it resolved alone. A conflict that would drop or change behaviour stops
before the step, with the move undone and the run on its old base:

| Answer        | Effect                                                          |
| ------------- | --------------------------------------------------------------- |
| `ok`          | the move again, with my recommendations                         |
| your words    | the move again, with your resolution for that file              |
| `stay`        | the step runs on the old base; asked again once main moves on   |
| `stop`        | pause, as at any gate                                           |

When the ship's own rebase conflicted, `stay` is refused until a move goes
through: the ship would meet the same conflict again.

The new main may come with a check that is broken there. The run stays on
it and asks once whether to carry on (`approved`) or fix the check here
(`changed`); `stay` is refused, as the move is made. If you already accepted
that check on the old main, your answer holds and you are not asked, unless
main now shows a new error in it ([When a check is already broken on
main](answer-a-gate.md#when-a-check-is-already-broken-on-main)).

A move saves the run's work in a temporary commit, which auto mode may
refuse. The run then stops with nothing moved and names the permission rule to
add: answer `ok` once you have added it, or `stay` to go on without the move.
To give the permission beforehand, or to have runs leave main for the ship
(`move: ship`): [Moving onto a new main](../configure/moves.md).

## After the pull request

When another PR merges first, yours may conflict with the new main.
`rebase` (as a plugin, `/logistics:feat rebase` or `/logistics:fix
rebase`) brings it back on its own: it rebases the branch onto the
current main, resolves the conflicts that keep both sides' intent, runs
the full checks and pushes with `--force-with-lease`, so nothing someone
else pushed to the PR is overwritten. It takes only your own PRs of this
repository whose branch holds a `/feat` or `/fix` state file; naming
someone else's PR asks first. A conflict that would drop or change
behaviour stops for your call; nothing is pushed until you answer. With
several PRs, the ones that need you wait and the others go on: their
questions come together in one gate at the end, grouped by PR.

A check that is broken on the new main, and that you haven't accepted yet,
also stops for your call before the push: `approved` pushes, `changed` has
it fixed first, `stop` leaves the PR as it is. A check your branch breaks
doesn't stop the push: the note in the PR names it.

Every move is logged in the run's state file. On a PR, that log line
lands in its own commit, `docs(specs): log rebase onto <short sha>`
(nothing but log lines), and the PR body gets a note under `### Rebases`
with what was resolved alone, what you decided, the checks, and those
already broken on main.

At the end you get one line per PR: pushed, with what was resolved alone
and what you decided; nothing to do; skipped, with why; waiting; or its
error. You never get a command to run.

How the move works inside: [When main moves](../../develop/workflow/rebase.md).

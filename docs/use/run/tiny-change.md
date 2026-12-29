---
title: Making a trivial change
weight: 50
---

# Making a trivial change

**For**: anyone making a typo fix, a docs change or a small obvious change. It answers what `/tiny` does in one session and when it hands you on to `/brief` or `/fix`.

```
/tiny "fix the broken install link in the README"
/tiny #42                     # a GitHub issue (or owner/repo#42, or its URL)
/tiny specs/briefs/<name>.md  # a tiny brief from an earlier run
```

For a typo, a docs or markdown change, a small obvious feature or a bug
whose cause is plain: the whole run happens in the session you type in,
with no Spec Kit and no subagent. Installed as a plugin, it is
`/logistics:tiny`.

1. **Frame**: at most three questions, then a tiny brief in
   `specs/briefs/` (`Size: tiny`, Why, Behaviour, Acceptance) in its own
   worktree. You confirm it at the one gate; with board tracking and no
   issue, you also choose to **create an issue** from it or **proceed
   without one**. With an issue, the card moves to *In progress*.
2. **Do**: the edit, plus what your conventions say moves with it, then
   your project's checks.
3. **Check**: the card moves to *In review*; the diff is reread against
   the brief. When the change touches a contract other files read (a
   report format, a mirrored table, a schema), one fresh code reviewer
   reads it; it stops for you only on a judgement call.
4. **Ship**: secret scan, one commit with the brief, rebase on main, the
   scan again, push, PR with `Closes #N`. Obvious fakes are let through and
   listed in the PR body, with your project's `test-paths` if it sets any
   ([The secret scan](../configure/secret-scan.md)).

It stays tiny on purpose: one reading of the ask, no design choice, about
10 files and 300 lines at most, nothing touching auth, secrets, personal
data or a public interface, a bug's cause plain from the code. When the
work breaks one of these, `/tiny` stops and hands you the next command,
`/brief <tiny brief>` (or `/brief #N`) or `/fix #N`; the card stays on the
board for it. `/brief` and `/fix` offer `/tiny` the other way round.

How `/tiny` works inside: [/tiny](../../develop/workflow/tiny.md).

---
title: Moving onto a new main
weight: 48
---

# Moving onto a new main

**For**: anyone who runs `/feat` or `/fix` in auto mode, or whose main moves often. It answers which permission a move needs, how to give it, and how to leave main for the end of the run.

When main moves during a run, the run moves onto it before its next step
([When main moves](../run/when-main-moves.md)). To do that it saves its
uncommitted work in a temporary commit, rebases, then undoes the commit. The
commit is never pushed.

In auto mode, Claude Code's permission check may refuse that commit. You can
allow it, or have runs leave main alone until they ship.

## Allow the temporary commit

Add this rule to `permissions.allow`, preferably in the project's
`.claude/settings.local.json`: in `~/.claude/settings.json` it applies to
every project.

```json
{
  "permissions": {
    "allow": [
      "Bash(git -c commit.gpgsign=false commit --no-verify -m \"logistics-wip: *)"
    ]
  }
}
```

It allows commits that start with that exact text; the `*` covers the rest of
the command, options included. A rule matches the command as it is typed, so
when your project's conventions call git another way, write it that way in the
rule, for example `Bash(/usr/bin/git -c commit.gpgsign=false …`.

Setup reminds you of the rule when a run can move and none of your settings
files (`~/.claude/settings.json`, the project's `.claude/settings.json` and
`.claude/settings.local.json`) holds one for `logistics-wip:`. It looks for
that text only: it can't tell whether the rule works, and the reminder never
stops a run. A deny rule, or `autoMode.classifyAllShell`, wins over the rule.

logistics never adds the rule for you, and never saves the work some other
way when the commit is refused: that choice is yours.

## When the commit is refused

The run stops before its next step, with your work as it was. The gate names
the rule for the command that was refused. It does so only for the exact
command above, git called by name or by absolute path, with at most a
`-C <absolute path>` after it. Both paths may hold unaccented letters, digits
and `. _ @ + - /`, but no `..`. For anything else, such as a path with a space,
it shows the command and no rule: a rule built from it could allow more than
that commit. When the rule names git by a path, check that it is your git
before you add it: the rule allows that program.

| Answer | Effect |
|---|---|
| `ok` | the move again; add the rule first, or it may be refused again |
| `stay` | the step runs on the old base; asked again once main moves on |
| `stop` | pause, as at any gate |

When the ship's own rebase conflicted, the ship can't go on without the move.
`stay` is then refused, here and at a move that was undone, until a move goes
through.

## Leave main for the ship

Add a top-level `move:` key to `.logistics.yml`:

```yaml
move: ship
```

| Value | What a run does when main moves |
|---|---|
| `auto` (the default) | moves onto the new main before its next step |
| `ship` | goes on where it is; the rebase at the ship brings main in |

With `ship`, the run's log says `main moved: left for the ship`, once for each
new main, and setup prints no reminder. The price: a conflict with main shows
up at the end of the run, not before the next step. A conflict that keeps both
sides' intent is still resolved for you, and a real one still stops for your
answer. Resolving it takes a move, which may need the temporary commit.

`/feat rebase` and `/fix rebase` move your pull request whatever the value:
you asked for it.

Commit and push the file: setup reads it from `origin/<default>`, shows
`Moves left for the ship (from origin/<default>:.logistics.yml)`, and the run
keeps the setting to its end, a resumed run included. Any other value, or
`move:` under another key, stops setup with the line number and a hint.

The key needs a logistics release that has it. Older versions refuse an
unknown top-level key and stop at setup, so update everyone who runs logistics
on the repo before you push it.

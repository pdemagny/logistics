# Moving onto a new main

Read this when `step.sh` prints `base: moved`, when a shipper reports `PR:
conflict`, and from `references/rebase.md`. The harness's rules hold here
too; the values in *italics* are the skill's (its `## Harness values`
block).

Runs go in parallel, one worktree each; when one merges, the others fall
behind `origin/<default>`. `step.sh` runs the base check and the repair
check, prints the rebase-mode spawn (`feat-implementer` on the *implement
row*, `action: move`, `fix` or `repair`, `shipped: no`, key `move`) in place of
the phase's, and reads the move's report at its `move` or `repair`
boundary. Give that spawn the worktree, the default branch, the state
file, the *resolver context* and the fields the spawn block prints. The
last base is never stored: it is `git merge-base HEAD origin/<default>`,
and each move's old and new base are on its Log line.

## The move's report

Its `Move:` line, after `step.sh` checked the report like any other:

- `<old> → <new>`: `step.sh` logs the move and prints `move:` and the
  phase's spawn (under a new snapshot when the phase's reviewers run under
  one). The next gate, or the final message, shows `Main moved <old> →
  <new>; checks <result>`, then its `Resolved alone:` lines, one per file.
  It is not a surprise. When only checks already broken on the new main
  fail and one waits for an answer, `step.sh` logs the move, then stops: the
  known red gate (below). A failure of the run's own doesn't stop here; the
  question about main's checks comes when `step.sh` next judges the
  project's checks, not at a review gate.
- `undone (<old> → <new>)`: the move gate (below), before the phase.
- `commit refused (<old> → <new>)`: nothing moved and nothing conflicts;
  the permission check refused the move's temporary commit. The refused
  commit gate (below), before the phase.
- `nothing to do`: nothing is logged or shown, except after `action: fix`
  (below): its checks are judged and logged like a kept move's.
- `repaired`: a move that died part way was put back; `step.sh` logs it
  and goes on.

## Move gate

A hard gate: the worktree is back on `<old>`, its tracked content and
index as before. Show each `Needs decision:` item as file, the run's side,
main's side and the recommendation.

```
## Main moved before phase <N> <name> — needs your call
**What I did:** feat-implementer, rebase mode (<model · effort>): <old7> → <new7>, then undone; the worktree is on <old7>, its tracked content and index as before
**What you should know:** resolved alone: <n> files (listed); checks with my recommendations: <result>
**Your call:**
1. <file> — run: <one line> — main: <one line> — I recommend <rec>
**Next:** the move with your answers ("ok": my recommendations), then phase <N> <name>
```

At ship, the heading says `before <the ship phase>` and **Next:** "the
move with your answers, then the ship again". Once the ship itself
conflicted, there is no `stay`, whatever undone or refused moves follow:
the ship would only conflict again. It is back once a move is kept.

Answers:

- `approved` ("ok") or `changed` (the user's words for some items):
  `step.sh` prints a fresh rebase-mode spawn. Give it `Decisions:`, one
  line per item, `<file> — <the accepted rec | the user's words>` ("ok"
  copies each item's rec as is). Its report is read the same way.
- `stay`: `step.sh` logs `- [x] move — stayed on <old>, refused <new>
  (user: "<words>")` and runs the phase on `<old>`; that base is not
  offered again. `step.sh` refuses it after a ship conflict (above).
- `stop`: as at any gate.

## Known red gate

A hard gate whose reason is `known red on <base7>: <checks>`: the move is
kept, and the new main came with a check that fails there too. Show the
printed `known red:`, `known red note:` and `known red error:` lines as they
are (harness, Known red).

```
## Main moved before phase <N> <name> — a check is broken on main
**What I did:** feat-implementer, rebase mode (<model · effort>): <old7> → <new7>, kept; checks <result>
**What you should know:** <each check, its errors on main, its note>; resolved alone: <n> files (listed)
**Your call:** carry on with <checks> broken on main, or have them fixed here? I recommend carrying on, with an issue for them
**Next:** "ok": phase <N> <name>; "changed": the fix, its checks again, then phase <N> <name>
```

At ship, the heading and **Next:** name the ship, as at the move gate.

Answers:

- `approved` ("ok"): accepted for this base; `step.sh` prints the phase's
  spawn, or the ship's.
- `changed`: `step.sh` prints a rebase-mode spawn with `action: fix`, the
  user's words in its `inputs:` file and a `fix known red:` key per check.
  Pass both on as printed. Its report comes back at the `move` boundary, and
  this gate again while such a check still waits.
- `back to <N>`, `stop`: as at any gate. `stay` is refused: the move is made.

## Refused commit gate

A move saves the uncommitted work in a temporary commit, rebases, then
undoes that commit. When Claude Code's permission check refuses it (auto
mode can), a hard gate whose reason starts `move stopped: the permission
check refused its temporary commit` (after a `resume`, the reason reads
`commit refused (…)`, or `commit refused at ship (…)`): the worktree is on
`<old>`, its files as before. `step.sh` prints the rule that allows the
command as it was typed, on its `permission rule:` line. Show it as is:

```
## Main moved before phase <N> <name> — a permission is missing
**What I did:** feat-implementer, rebase mode (<model · effort>): the permission check refused the move's temporary commit (`logistics-wip:`); nothing moved, the work is as before
**Your call:** allow the commit, or leave the move for the ship? To allow it, add this rule to `permissions.allow` (with `/permissions`, or in `.claude/settings.local.json`, each `"` in it written `\"`), then answer "ok":
`<the permission rule: value>`
**Next:** "ok": the move again, then phase <N> <name>; "stay": phase <N> <name> on <old7>, main comes in at the ship
```

Never add the rule yourself, nor any other permission, and never have the
commit made some other way: the refusal is the user's to lift. "ok" without
the rule may be refused again, and stops at the same gate.

`step.sh` prints the rule only for the exact command the agent file gives,
with plain paths. When the rule names git by a path, add to **Your call:**
`check that <path> is your git: the rule allows that program`. For anything
else it prints `refused command:` instead: show that command as is, say that
no rule can be named for it, and ask only "ok" (the move again) or "stay".
Never build a rule from it.

Answers:

- `approved` ("ok"): `step.sh` prints a fresh rebase-mode spawn. When the
  refused one had `Decisions:`, give it the same.
- `stay`: as at the move gate, refused after a ship conflict there too: the
  heading then says `before <the ship phase>`, and the choice is "ok" or
  "stop".
- `stop`: as at any gate. `changed` is refused: there is no file to decide
  on.

## Left for the ship

Under `move: ship` in the project's `.logistics.yml`, `step.sh` still
fetches at each boundary, but makes no move: it prints `base: left for the
ship`, logs `main moved: left for the ship` once per new main, and goes on.
Nothing to show or ask. The shipper's rebase brings main in, and a conflict
there goes as below.

## At ship

A shipper report `PR: conflict` pushed nothing; its `Conflicts:` lists the
files, or reads `none` when main moved after the shipper's rebase (its
publish found a new main before pushing). Both go the same way. `step.sh`
prints `read:` (this file) and the rebase-mode spawn (`shipped: no`); its
`boundary:` line carries the ship report with its
`sum=` and the move's report. Follow it: a move that needs the user's call
stops at the move gate, or the refused commit gate, first; a kept one logs
the move (`at ship`) and prints the ship spawn again, as the first time.
When the shipper numbered the artifact dir, `step.sh` prints the state file's new path on its
`state:` line and writes there. List the move in the final message.

## Log

One entry per move, kept or decided. `step.sh` writes it at its
boundaries; `rebase` writes its own `PR #<n>` moves with `S log`.
`<where>` is `before <N> <name>`, `at ship`, or `PR #<n>`:

    - [x] move — <old> → <new> (<where>): checks <result>; not verified: <none | items>
        - resolved: <file> — <how>
        - asked: <file> — <decision> (user: "<words>" | as recommended)

`<result>` is `pass`, or `fail: <command> — <fixed words>` for the first
failing check, the run's own first: `already broken on main <base7>`, `fails,
not on main <base7>` or `fails, main not compared`, never an error's text. The
move's not verified items stay on that line and at the next gate; they are not
passed on (the ship's full checks run after any move). After `action: fix` the
entry reads `- [x] move — fix (<report>, <where>): checks <result>; …`.

**An answer holds.** What the user accepted about a check on the old base
still holds on the new one while every error main shows there was already on
the old base's record: `step.sh` logs `- [x] known red check — held on <base>
(move): <command>` and doesn't stop. A new error of main in that check, or an
earlier list that isn't whole any more, is asked about once.

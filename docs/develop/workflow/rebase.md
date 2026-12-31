---
title: When main moves
weight: 40
---

# When main moves

**For**: contributors. It answers how a run moves onto a main that moved, and when it stops for you.

Runs go in parallel, one worktree each; when one merges, the others fall
behind `origin/<default>`, and the open PRs among them may conflict.
Running runs keep up on their own; `/feat rebase [PR]` and `/fix rebase
[PR]` (as a plugin, `/logistics:feat rebase` and `/logistics:fix rebase`)
bring shipped runs back onto the current main. The rules are in
[`.apm/skills/feat/references/move.md`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/references/move.md),
read only when `step.sh` reports that main moved, and, for shipped runs, in
[`.apm/skills/feat/references/rebase.md`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/references/rebase.md),
read only by a `rebase` run.

- **Before each phase** (from phase 3 of `/feat`, phase 2 of `/fix`, and
  any phase rerun by "back to N"): `step.sh` runs `git fetch origin
  <default>` and `git merge-base --is-ancestor origin/<default> HEAD`. When
  main has not moved, nothing happens: no agent, nothing shown or logged.
  When it has, the move below runs before the phase. A move that went
  through is listed at the next gate (`Main moved <old> → <new>; checks
  <result>`, then each file resolved alone); one that needs you stops
  before the phase at `## Main moved — needs your call`, where you answer
  "ok" (the recommendations), your own resolution, "stay" (the run stays
  on the old base until main moves again) or "stop". A failed fetch is
  logged as `[!] move — git fetch failed`, flagged at the next gate, and
  the run goes on.
- **Which PRs** (`rebase`): with an argument (a PR number, URL or branch), that PR;
  without one, every open PR of yours on this repository that GitHub marks
  conflicting. Only your own PRs of this repository whose branch adds one
  state file: forks and other repositories are skipped, and naming
  another author's PR stops to ask before anything is fetched.
- **The move**: `feat-implementer` in rebase mode, on the implement row
  at the run's size, rebases the branch onto `origin/<default>`, resolves
  alone the conflicts that keep both sides' intent and undoes the whole
  move to ask you about the others (`move.md` has the rules); then the
  checks (the full ones on a PR).
- **A check broken on the new main**: a check that fails after a move is
  compared with the new base. When all its errors are main's, the move is
  kept and the `move` gate asks whether to carry on (`known red on <base7>:
  <checks>`): `approved`, `changed` (a rebase-mode spawn with `action: fix`),
  `back to N` or `stop`; `stay` is refused, since the move is made. What you
  accepted on the old base holds, with no question, while main shows no
  error in that check that wasn't there already (`known red check — held
  on`). A failure of the run's own doesn't stop there: it is logged, and the
  question about main's checks comes at the next step that judges the
  project's checks (a review or tasks gate doesn't ask it).
- **Uncommitted work**: set aside in a temporary `logistics-wip:` commit
  and a pre-move ref, never the stash and never pushed, both gone once the
  move reports.
- **A refused commit**: Claude Code's permission check may refuse that
  commit. The agent then puts the index back (`git reset`, never `--hard`:
  no pre-move ref exists yet and the working tree holds the only copy),
  tries no other way to save the work, and reports `commit refused` with the
  command it typed. `step.sh` stops at a gate of its own: `approved` (the
  move again), `stay` or `stop`; `changed` is refused. It builds the
  `permission rule:` line from that command only when it is exactly that
  commit: git by name or absolute path, at most a `-C <absolute path>`,
  single spaces, and both paths made of a fixed list of characters
  (`refused_rule`). Any other command is shown on a `refused command:` line,
  with no rule. `preflight.sh` names the rule at setup (`move
  note:`) when no settings file holds one. Nothing in logistics writes a
  permission rule.
- **`stay` after a ship conflict**: refused until a move is kept, since the
  ship would only conflict again. `step.sh` marks each move that didn't go
  through there `at ship` in the Log (undone, commit refused, report check
  failed, or interrupted and resumed), and `ship_waits` reads those marks
  back to the latest ship line, so the order of the moves doesn't matter.
- **`move: ship`** in `.logistics.yml` ([Moving onto a new
  main](../../use/configure/moves.md)): the base check still fetches, but a
  main that moved gets `base: left for the ship` and one Log line per new
  main instead of a move. The shipper's rebase brings it in, a conflict
  there starts a move as usual, and `rebase` ignores the setting.
- **Undo and repair**: when you refuse a recommendation at the move's
  gate, or stop there, the run stays on the old base: the move was undone
  before it asked, the WIP commit too, so tracked files and the index are
  as before (untracked files a check created may remain). A run that died
  mid-move is repaired by `resume` before anything else: it aborts an
  unfinished rebase, puts the branch back on the pre-move ref and undoes a
  leftover `logistics-wip:` commit (found by its subject even when the ref
  was never set), then logs `move — repaired`.
- **The log**: every move, kept or refused, gets a `move —` line in the
  state file's Log (format in `move.md`, written by `step.sh`), so
  `resume` and the PR body show it.
- **The push**: `feat-shipper` in rebase mode, on the ship row, through
  the same two `ship.sh` calls, commits
  the move's mechanical check fixes in a commit of their own, then the
  move's Log lines alone (`docs(specs): log rebase onto <short sha>`,
  holding only Log lines: the local `done (PR #N)` mark stays out),
  checks the spec number again, and pushes with
  `--force-with-lease=<branch>:<the PR head it started from>`. If someone
  pushed to the PR meanwhile, the push is refused, the branch goes back to
  that PR head, nothing is overwritten, and the run says so. It scans for
  secrets twice: the staged files before each commit, and before the push
  the lines the PR brings onto the new main, none of main's own commits.
  The rules are the ship's ([The secret
  scan](../../use/configure/secret-scan.md)), with the `test-paths` of
  `origin/<default>` at that time, not the state file's; a bad value there
  stops the rebase before any commit. What it lets through is listed
  nowhere, and a stop offers no `changed`.
  Before the push it checks that the PR's head is the run's branch and
  the PR is in this repo. It adds a
  note under `### Rebases` in the PR body (what was resolved alone, what
  you decided, the checks, and those already broken on main with their
  errors), and points the body's state-file link at the
  new path when the spec number changed.
- **Before the push**: `rebase` runs `step.sh … checks` on the move's
  report. It compares each failing check with the new main and records it,
  and leaves the state file's phase alone. When a check broken there needs
  your answer, a hard gate asks before anything is pushed: `approved`
  pushes, `changed` has the check fixed first, `stop` pushes nothing and
  leaves the branch moved. A failure of the run's own alone doesn't stop
  the push: the note in the PR body names it (`checks fail: <check> —
  fails, not on main <base7>`).
- **When main moves again during the push**: the shipper pushes nothing and
  the branch goes back to the PR head. If one of its checks then fails, it
  calls `publish` with `--checks-failed`, which does the same, since that
  check was never compared with the newer main. The move is made again,
  once, with its comparison and its question. The Log keeps what you already
  answered about checks broken on main, so the same errors aren't asked
  about twice.
- **Several PRs waiting on you**: without an argument, a PR whose move
  needs your call waits, undone, and one with a check broken on main to ask
  about waits, moved and not pushed; the next one goes on. After the last
  PR, one gate lists every waiting PR's questions under `PR #<n>`
  headings, after what was already pushed or skipped; then each one moves
  with your answers. A PR you refuse stays as it is, its `stayed on` line
  logged, nothing pushed.
- **At the end**: one line per PR: pushed with what was resolved alone
  and decided, nothing to do, skipped with why, waiting, or its error.
  Never a command for you to run.

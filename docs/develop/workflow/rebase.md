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
- **Uncommitted work**: set aside in a temporary `logistics-wip:` commit
  and a pre-move ref, never the stash and never pushed, both gone once the
  move reports.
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
  the PR is in this repo. A check that fails after the move is listed
  under `Not verified`, never fixed at this point. It adds a
  note under `### Rebases` in the PR body (what was resolved alone, what
  you decided, the checks), and points the body's state-file link at the
  new path when the spec number changed.
- **Several PRs waiting on you**: without an argument, a PR whose move
  needs your call waits, undone, and the next one goes on. After the last
  PR, one gate lists every waiting PR's questions under `PR #<n>`
  headings, after what was already pushed or skipped; then each one moves
  with your answers. A PR you refuse stays as it is, its `stayed on` line
  logged, nothing pushed.
- **At the end**: one line per PR: pushed with what was resolved alone
  and decided, nothing to do, skipped with why, waiting, or its error.
  Never a command for you to run.

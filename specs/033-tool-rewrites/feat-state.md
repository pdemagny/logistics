# /feat state: a review puts back files that tools rewrite by themselves, and goes on

- Branch: tool-rewrites Worktree: /home/pierre/Projects/logistics/.claude/worktrees/fix-168-fix-step-code
- Size: small
- Agents: specifier a5fd4890e3ef67c10, planner aa2f15f4871a4f669, tasker ae142132d8a603255 (for SendMessage)
- Current phase: done (shipping)
- Conventions: conventional commits, type(scope): short message, one logical change per commit, concise; feat and fix subjects are written for users (they become the changelog); never add a co-author line, the user is the only author; stage only files of this task; Closes #168 goes in the PR body, never in a commit message; call /usr/bin/git directly, one plain command per call; command rm -f, command cp -f, command mv -f; shell is zsh, quote variables; scripts are Bash 3.2, no jq, no Python; checks: mise run lint, mise run test:apm and the mise run test:<name> tasks of the scripts touched (type rtk mise run <task>, alone in its response); shellcheck stays clean; never edit CHANGELOG.md, versions or .release-please-manifest.json, nor between sizes-start and sizes-end markers; sizes.json or diagram changes need mise run diagrams with docs/img committed; keep /feat-only words out of harness.md, rebase.md and move.md; docs/ pages follow docs/develop/contributing/writing-docs.md; never name private projects from outside this repo
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #168
- Gates: none

## Brief

- Size: small — ~22 tasks expected: one config key, one restore step after a review, their tests and docs
- Short name: tool-rewrites
- Kind: feat
- Issue: #168

## Why
Reviewers may not change files, so a run stops when the worktree differs
after a review. Some tools rewrite a file by themselves: in a Go workspace,
any `go` command can add checksum lines to `go.work.sum`. The user is then
stopped for a change nobody made on purpose and that needs no decision.
Counted over 145 `/feat` and `/fix` runs (2026-11-23 to 2026-12-26): 4 gates
in 2 runs, each time about 141 lines added, none removed, and no `go.mod`,
`go.sum` or `go.work` changed. In one run the file was clean when the review
started (once restored, the tree matched the snapshot); the other had the
same 141-line change from the same starting version, so it very likely was
too. It is part of epic #169 (stop only when the
user has something to decide).

## Today
- `state.sh snapshot` records the paths `git status` lists, with their
  content, before each reviewer batch; `state.sh unchanged` compares after
  it. `snap_check` in `step.sh` turns any difference outside the reports and
  the state file into the hard reasons `files changed outside the reports`
  and `changed: <path>`. No path is exempt and nothing is put back.
- On medium and large `/feat` runs the stop also comes before lens 7e has
  run.
- `.logistics.yml` has `tracker:`, `gates:`, `tdd:` and `humanize:`; it has
  no `review:` section, and its parser reads no lists.

## Behaviour
- `.logistics.yml` takes a new optional key:

  ```yaml
  review:
    tool-rewrites: [go.work.sum, poetry.lock]
  ```

  It lists files, as exact paths from the repo's top level, that tools
  rewrite by themselves. Without the key (or without the file) the list is
  `[go.work.sum]`. A written list replaces that default; `[]` turns the
  behaviour off.
- After every reviewer batch of `/feat` (design review, code review, lens
  7e) and `/fix` (code review), each listed file that changed during the
  review and had no uncommitted change when it started is handled on its
  own:
  - changed or deleted: put back to its committed content;
  - created during the review: deleted.

  Each one gets one Log line naming the file and saying whether it was put
  back or removed.
- If nothing else changed, the review goes on exactly as if the worktree
  were unchanged, lens 7e included.
- If anything else changed too, the listed files are still put back, and the
  run stops as today, naming only the other paths.
- A listed file that already had uncommitted changes when the review
  started, and changed again during it, stops the run as today and is left
  as it is.
- If a listed file cannot be put back or removed, the run stops as today,
  naming it.
- Setup reads the key from `origin/<default>:.logistics.yml`, like the other
  settings, and shows the list in force when the file sets it. The run keeps
  that list to its end, `resume` included. A run started before this feature
  uses the default.
- An unknown key under `review:`, or a value that is not a one-line list of
  paths inside the repo (absolute, containing `..`, a glob, a directory
  ending in `/`), stops the run before it starts, with the line number and a
  hint.

## Out of scope
- Rewrites made while implementing, testing or shipping: they stay in the
  worktree, and so in the PR, as today. This narrows the issue's
  expectation: only lines added *by a review* are kept out of the PR.
- A rewrite left by a review that was interrupted before its boundary call:
  it stays, and the next review counts it as an earlier uncommitted change,
  as today.
- Globs and directories in the list.
- Preventing the rewrite (Go flags or environment variables for reviewers).
- `/tiny`: it takes no snapshot.

## Alternatives rejected
- Covering every agent's hand-back — an implementer may have added a
  dependency; its real checksum lines look the same as the noise, and
  putting them back would lose the run's work.
- Reviews plus a notice at the gate when a listed file is already in the
  diff — the user chose reviews only.
- Saving a listed file's content when the review starts and restoring that,
  so a file with earlier uncommitted changes is handled too — more to build,
  and no counted run is known to need it; such a file stops the run.
- Stopping when a listed file was created during the review — it keeps the
  false gate in workspaces with no committed `go.work.sum`; the file was
  absent before, so none of the run's work is in it.
- Putting listed files back only when nothing else changed (the issue's
  first proposal) — answering `approved` at the stop would carry the
  checksum lines into the PR.
- A fixed `go.work.sum` rule with no setting — other tools rewrite other
  files; the issue settled on a list per project (2026-12-28).

## Acceptance
- `tests/step` and `tests/state` cover: a listed file changed and put back,
  the review going on; a listed file created and removed; a listed file
  deleted and restored; an unlisted file that stops; a listed and an
  unlisted file together (the listed one put back, only the other named); a
  listed file with prior uncommitted changes that stops, its content
  untouched; `[]` stopping on `go.work.sum`.
- `tests/step` also covers: a put-back that fails, which stops and names the
  file; `resume` keeping the run's list; a run started before this feature
  using the default; a put-back after a `/fix` code review and after a
  `/feat` design review.
- `tests/step` covers a medium `/feat` code review going on to lens 7e after
  a put-back.
- `tests/tracker` covers the accepted forms and each refused value with its
  line and hint; `tests/preflight` covers the default, a written list and a
  refused one.
- With no `review:` section and no `go.work.sum` change, existing fixtures
  give the same output.
- `docs/use/configure/` documents the key, its default and what it never
  does, says that the key needs this release or later (older versions refuse
  an unknown top-level key and stop at setup), with a line in that folder's "I want to | See" table.
- `mise run lint` and `mise run test:apm` pass.

## Constraints / decisions already made
- Never configurable: a path not on the list always stops the run; a listed
  file with uncommitted changes from before the review is never touched.
- The default is on for every project. Epic #177's rule "leaving it out
  keeps today's behaviour exactly" is deliberately not followed here: #168
  is a false stop for every Go workspace, and its default was set in the
  issue.
- A repo the user didn't write can set the list. The worst it can do is
  undo what a review changed in a clean file, or delete a file that appeared
  while a review ran; setup shows the list.
- `state.sh unchanged` prints at most 10 changed paths, then a count: the
  decision must use every changed path, not the printed ones.
- `tracker.sh` parses the key; `state.sh` and `step.sh` stay the only
  writers of the state file. Scripts stay Bash 3.2, with no jq and no
  Python; `shellcheck` stays clean.
- Coordinators run no new command: the work happens inside the existing
  `step.sh` call.
- Rules shared by `/feat` and `/fix` go in
  `.apm/skills/feat/references/harness.md`, with no `/feat`-only words.

## Log

- [x] 0 Setup — install ok, board ok, #168 set to In progress, base is origin/main 2f5a384, no Spec Kit hook to run or skip; reused the session worktree, branch renamed
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 A tool's rewrite no longer stops the run (P1); US2 Any other change still stops the run (P1); US3 A project sets its own list (P2)
    - Requirements: 15; FR-001 put back or delete listed files that were clean at review start; FR-005 and FR-006 never touch an unlisted or already-changed file; FR-008 decide on every changed path; FR-010 `review: tool-rewrites:` key, default `[go.work.sum]`; FR-013 list fixed for the run, default for older runs
    - Spec assumptions: 1. "Uncommitted change" means modified, staged, deleted or untracked at review start (recommended: keep as written); 2. Listed paths are compared exactly as written, so `./x` or a directory without `/` is accepted and has no effect (recommended: keep as written); 3. A glob is a path holding `*`, `?` or `[`, so such file names cannot be listed (recommended: keep as written); 4. With `[]` written, setup shows the list as empty (recommended: keep as written); 5. Listed files are also put back when the boundary stops for another cause or asks for a reformat or fresh reviewer, and one failed put-back does not stop the others (recommended: keep as written); 6. A put-back never writes or deletes through a symbolic link or outside the worktree, and stops the run instead (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [soft] — auto-applied D1, D2, D3
    - D1 contracts/setting.md: Refusals (the "holds a character a listed path can't have" row) — A listed path may hold invisible or bidirectional format characters (U+202E, zero-width): they are not `[[:cntrl:]]` under `LC_ALL=C`, so they pass the refusals, and the setup line `Files put back after reviews: <list>`, the only protection the spec's Assumptions give against a list set by someone else's repo, can display something other than what is matched
    - D2 contracts/put-back.md: Rules, 5 and 6 — Rule 5 does not say whether `rm -f` still runs when `git rm --cached` fails (a held `.git/index.lock`, which R3's table names): rule 6 only says the failing command is silent and prints no line, so an implementer running both in sequence would delete the file with no Log line, against FR-002 — rec: apply
    - D3 plan.md: Tests, `tests/step` — The brief's Acceptance asks `tests/step` and `tests/state` to cover a listed file created and removed and one deleted and restored, but the plan's `tests/step` list names neither (only `tests/state` lists those states) — rec: apply
    - spec assumptions: kept as recommended
- [x] 3 Plan — amended (D1, D2, D3); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 24 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/033-tool-rewrites/tasks.md
    - wrote: tests/step/expected/putback-check-failed.log
    - wrote: tests/step/expected/putback-check-failed.out
    - wrote: tests/step/expected/putback-created.log
    - wrote: tests/step/expected/putback-created.out
    - wrote: tests/step/expected/putback-deleted.log
    - wrote: tests/step/expected/putback-deleted.out
    - wrote: tests/step/expected/putback-feat4.log
    - wrote: tests/step/expected/putback-feat4.out
    - wrote: tests/step/expected/putback-feat7-medium.log
    - wrote: tests/step/expected/putback-feat7-medium.out
    - wrote: tests/step/expected/putback-feat7-small.log
    - wrote: tests/step/expected/putback-feat7-small.out
    - wrote: tests/step/expected/putback-feat7e.log
    - wrote: tests/step/expected/putback-feat7e.out
    - wrote: tests/step/expected/putback-fix4.log
    - wrote: tests/step/expected/putback-fix4.out
    - wrote: tests/step/expected/putback-reformat-hard.log
    - wrote: tests/step/expected/putback-reformat-hard.out
    - wrote: tests/step/expected/putback-reformat.log
    - wrote: tests/step/expected/putback-reformat.out
- [x] known red — on 2f5a3844050c590c22e200931cea5a62d587e8d4 (6-US1): none
- [x] 6 US2 — not verified: none
    - wrote: specs/033-tool-rewrites/tasks.md
    - wrote: tests/step/expected/putstop-unlisted.out
    - wrote: tests/step/expected/putstop-unlisted.log
    - wrote: tests/step/expected/putstop-mixed.out
    - wrote: tests/step/expected/putstop-mixed.log
    - wrote: tests/step/expected/putstop-many.out
    - wrote: tests/step/expected/putstop-many.log
    - wrote: tests/step/expected/putstop-dirty.out
    - wrote: tests/step/expected/putstop-dirty.log
    - wrote: tests/step/expected/putstop-failed.out
    - wrote: tests/step/expected/putstop-failed.log
- [x] 6 Implement [hard] — US2: design problem
    - answer: changed (user: "ok, run US2 again with the snapshot fix")
- [x] 6 US2 — not verified: none
    - wrote: specs/033-tool-rewrites/tasks.md
    - wrote: tests/step/expected/putstop-unignored.out
    - wrote: tests/step/expected/putstop-unignored.log
    - wrote: specs/033-tool-rewrites/contracts/put-back.md
    - wrote: specs/033-tool-rewrites/research.md
    - wrote: specs/033-tool-rewrites/data-model.md
    - wrote: specs/033-tool-rewrites/plan.md
    - wrote: specs/033-tool-rewrites/spec.md
- [x] 6 US3 — not verified: none
    - wrote: specs/033-tool-rewrites/tasks.md
    - wrote: docs/use/configure/tool-rewrites.md
    - wrote: tests/step/expected/putstop-delisted.out
    - wrote: tests/step/expected/putstop-delisted.log
    - wrote: tests/step/expected/putstop-empty.out
    - wrote: tests/step/expected/putstop-empty.log
    - wrote: tests/step/expected/putback-two.out
    - wrote: tests/step/expected/putback-two.log
    - wrote: tests/step/expected/putback-resume.out
    - wrote: tests/step/expected/putback-resume.log
- [x] 6 Implement [soft] — tasks done: 24 (0 not verified); checks pass
- [x] 7 Code review [hard] — A1 need you
    - S1 .apm/skills/feat/scripts/tracker.sh — The invisible-character refusal is incomplete: U+00AD, U+180E, U+2028, U+2029, U+2061-2064, U+206A-206F and the U+E0000 tag block are accepted and printed as is by tracker.sh tool-rewrites, so FR-011's "the list setup shows is the list the run uses" does not hold for them
    - A1 - — US3-8 invisible format character refused and not printed — rec: user apply (criterion not met)
    - C1 .apm/skills/feat/scripts/state.sh:1323-1328 — reuse: the hand-rolled `clean` flag and loop over the start manifest repeat `in_list` — rec: apply
    - C2 .apm/skills/feat/scripts/state.sh:1257-1260 — shrink: `save_absent` reads and checks the field itself and then calls `rewrite_list`, which reads and checks it again — rec: apply
    - C3 .apm/skills/feat/scripts/tracker.sh:521-532 — shrink: `check_rewrite` carries a `bad` flag only to turn it into `why` afterwards — rec: apply
    - R1 .apm/skills/feat/scripts/state.sh:259 — restore the space the diff removed in the `log_lines` comment (`G =the Log's` to `G = the Log's`) — rec: apply
    - R2 .apm/skills/feat/scripts/preflight.sh:67 — merge the two case arms that give slot 22 — rec: apply
    - [std]1 .apm/skills/feat/scripts/state.sh:259 — judgement: the diff drops a space in an unrelated comment ("G =the Log's lines", was "G = the Log's lines") — rec: apply
    - [std]2 .apm/skills/feat/scripts/preflight.sh:67 — judgement: slot() gets a second arm with the same number for "tool rewrites", where keys sharing a slot are written as one arm with "|" (gates, 'gates shown') — rec: apply
    - answer: approved (user: "ok, apply all the fixes and open the PR")
    - outcome: picked S1, A1, C1, C2, C3, R1, R2, [std]1, [std]2
- [x] 7 review fixes — S1 → applied; A1 → applied; C1 → applied; C2 → applied; C3 → applied; R1 → applied; R2 → applied; [std]1 → applied; [std]2 → applied; checks: rtk mise run lint → pass, rtk mise run test:tracker → pass, rtk mise run test:state → pass, rtk mise run test:step → pass, rtk mise run test:preflight → pass, rtk mise run test:apm → pass; not verified: none
- [x] 8 Ship
- [!] step: step: error: boundary 8 8-ship.md is neither the open boundary (8) nor the last decided one with the same report
- [x] move — 2f5a384 → 5f35ec4 (PR #183): checks pass; not verified: none
    - resolved: .apm/skills/feat/SKILL.md, .apm/skills/fix/SKILL.md, .apm/skills/feat/references/harness.md — kept both settings, test paths then tool rewrites
    - resolved: .apm/skills/feat/scripts/preflight.sh, state.sh, tracker.sh — kept both steps, subcommands and init fields
    - resolved: docs/develop/workflow/_index.md, docs/use/configure/_index.md — kept both paragraphs and table rows
    - resolved: tests/preflight/run.sh, tests/state/run.sh, tests/step/run.sh, tests/tracker/run.sh — kept both groups of cases
    - resolved: tests/tracker/run.sh — check fix: the secret-scan usage case expects the usage line to end with tool-rewrites

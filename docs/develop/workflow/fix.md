---
title: /fix
weight: 20
---

# /fix

**For**: contributors. It answers how `/fix` assesses, fixes, tests and ships a bug, and why.

`/fix #N`, `/fix <issue URL>`, `/fix "<symptom>"` or `/fix resume` takes a
bug report to a reviewed PR with Spec Kit's bug extension (`specify
extension add bug`): assess, fix and test, each in a subagent, then the
code review and the ship of `/feat`. It reads the same harness as `/feat`
([`.apm/skills/feat/references/harness.md`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/references/harness.md):
thin orchestrator, the step script, gate shape, review findings, state
file, board moves, resume) and calls the same `step.sh`; its own values
and gate messages are in [`.apm/skills/fix/SKILL.md`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/fix/SKILL.md),
which is what the coordinator reads for this section. Its sizes and
reviewer groups are `sizes.json`'s `fix` part.

## Roles

- **Coordinator**: the session running `/fix`. As in `/feat`, it holds the
  gates `step.sh` decides, changes only the state file (through `state.sh`
  and `step.sh`), never reads
  code, report files or runs checks; it
  quotes a line of assessment.md, fix.md or test.md only when you must
  decide on it. The calls to `step.sh` split as in `/feat`: the assessor
  (assess and test), the implementer (fix and review fixes) and the
  shipper each run their boundary's call and hand the output back; the
  coordinator calls it at setup, after the review batch, for each answer,
  after a move, when an agent's block slipped and for the `done:` check
  after the shipper. Setup is two `preflight.sh` calls around `EnterWorktree`:
  the first classifies the argument, checks the install and the three bug
  skills (resolving each to a path), runs the board check, fetches the default branch, reads the
  hooks as data, reads an issue's title and its author's association, and
  builds a slug unused by any bug dir, local branch or remote branch
  `fix-<slug>`; the second renames the branch to `fix-<slug>`, chained
  with `state.sh init` and the first `step.sh` call. The model still
  judges a refactor, a backport, several bugs in one report, the `/tiny`
  offer and a symptom's slug words.
- **`feat-bug-assessor`**: runs `speckit-bug-assess` (phase 1) or
  `speckit-bug-test` (phase 3); never edits source. Every test is a fresh
  spawn, never the agent that wrote the fix. Its chores are calls to
  [`trail.sh`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/scripts/trail.sh):
  `rotate` numbers an earlier report, `sections` checks the required
  parts, `slug` compares the slugs, and `redact` replaces every
  secret-looking value in the report with `<redacted>` by
  `secret-scan.sh`'s own rules (a key's value whatever its length).
- **`feat-implementer`** in bug mode runs `speckit-bug-fix` (phase 2),
  with `trail.sh`'s `rotate`, `slug` and `redact` on `fix.md`; in fix mode
  it applies the review fixes (phase 4).
- **`feat-code-reviewer`**, unchanged, with a subset of its lenses.
- **`feat-shipper`** in fix mode commits `fix(<scope>)` with the
  `.specify/bugs/<slug>/` trail and opens the PR through the same two
  `ship.sh` calls, with no numbering and `Fixes #N`; its `Not verified`
  section lists the last test's gaps (written by `ship.sh` from the Log),
  the implementers' logged items that neither a gap nor its own checks
  cover, then its own unrun checks. Never merges. As in `/feat`, `ship.sh`
  runs `.apm/skills/feat/scripts/secret-scan.sh` on everything it will
  commit, then on the lines and on each commit it is about to push: only
  added lines count, and a match (a vendor token prefix,
  a key named password, token, secret or api key holding a literal
  value, an `Authorization` `Bearer` token, a bare JWT, or a URL with a
  password in its authority) stops the ship with `<file>:<line>` and the
  rule, never the value, unless it is an obvious fake: that one is let
  through and listed ([The secret
  scan](../../use/configure/secret-scan.md)). The tracker refuses an issue
  body by the same rules, fakes included.

No agent is continued: every spawn is fresh.

With a `tdd:` block on, the assessor writes the reproduction test into the
bug dir and runs it red on the unfixed code, and the implementer moves it
into the project's tests and runs it red again before the fix, so it ships
with the PR. A security bug's reproduction test never ships: the assessor
withholds it (`Repro test: none — security bug: test withheld`), one
kept anyway makes the assess gate hard, and the implementer, told
`security bug: yes` by `step.sh`, moves none and deletes the bug-dir copy
whatever the gate's answer was. `/fix` has no tasks to mark, so no test is
a `guard`: each new test is `red:`, `red: passed first` or `red: not run`,
and a `guard` item asks for a reformat. A test that passes first is
counted and is never a question at the code review (`apply` or `skip`).
No red-run item reaches phase 3's tester (a red run can't be repeated once
the fix exists) or the PR's Not verified section: only `not run` items are
Not verified items, and the shipper gets only the counts, as one
`Test first:` line in the PR. See
[Writing tests first](../../use/configure/write-tests-first.md).

## Phases at a glance

| # | Phase       | Runs in                                         | Produces                                          | Gate                                                                                         |
| - | ----------- | ----------------------------------------------- | ------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| 0 | Setup       | coordinator                                     | worktree on `fix-<slug>`, state file              | hard only if a hook would branch or commit                                                   |
| 1 | Assess      | `feat-bug-assessor` (assess mode)               | `assessment.md`, the proposed size, the assumptions | **stop** if not a bug; **hard** on an open question, a public behaviour change, a large size or a reason no setting lifts (below); else soft |
| 2 | Fix         | `feat-implementer` (bug mode)                   | the code, `fix.md`                                | soft unless a scope deviation from the assessment, a failing check or a status other than `applied` |
| 3 | Test        | `feat-bug-assessor` (test mode), always fresh   | `test.md` with `verified`, `partial` or `failed`  | soft on `verified` and on a `partial` whose gaps all can't run here; **hard** on a gap that needs approval, a regression, a failed check or an item left unaccounted; `failed` back to 2 once, then **hard** |
| 4 | Code review | `feat-code-reviewer` ×1 (small, medium) or ×2–3 | findings B, S, P, C with recommendations; fixes applied, then 3 again | **hard** on a security risk area, `Size: large` (by default), a decision (`user`), a security finding left unfixed or a finding with no leaning; else soft; **hard** on a blocker in the fixes |
| 5 | Ship        | `feat-shipper` (fix mode)                       | one `fix(<scope>)` commit, push, PR               | none unless the ship is blocked                                                              |

From phase 2 on (once the assess gate has set the size), each phase starts
with the base check of [When main moves](rebase.md).

## Gates

`step.sh` decides each of them from the reports and the Log, as in `/feat`.
The size rules below are the defaults: `.logistics.yml` can soften or
harden phases 1–4 ([Configuring the gates](_index.md#configuring-the-gates)).

- **Assess** stops the run when the report is not a bug (a missing
  feature points to `/brief #N`), invalid or unintelligible; the issue is
  left untouched. By default an open question, a public behaviour change
  (also one the report asks for) and a large proposed size make it hard; a
  medium size, several remediations with one recommended and assumptions
  don't. The [assessment
  reasons](../../use/configure/gates.md#assessment-reasons-at-assess) move
  those five. No setting lifts the others: several bugs, a confidence that
  isn't high, a bug not reproduced, a security risk area, an untrusted
  author, a command to approve, an issue to create, a slug mismatch, a
  missing section, a question with no recommended answer, no remediation or
  none recommended. Nothing from the report (command, script or code) runs
  unless you approve it, and only an `OWNER`, `MEMBER` or `COLLABORATOR` of
  this repo's issue (or you, for a typed symptom) counts as trusted.

  The assessor asks only what leads to different behaviour for users and
  that nothing settles; any other choice that matters to the fix goes on its
  `Assumptions:` list. A hard gate shows both, with the remediation, its
  alternatives and the behaviour change, whatever stopped it. "ok" takes the
  recommended answers left; `question: <assumption> → <answer>` replaces an
  assumption, with no re-assessment. `step.sh` refuses "ok" while a question
  or the remediation has no recommendation and no answer. On a soft gate the
  line counts the assumptions, and what was decided goes in the Log and the
  PR body ([The state file](state-file.md#what-the-assessment-decided)).
  Every later spawn of the implementer gets the answers and the assumptions:
  the fix, its retry, a redone fix, the review fixes and the ship fixes.

  A security bug is always hard: it
  suggests a private security advisory instead of an issue and states the
  repo's visibility. The assessor makes this boundary's `step.sh` call
  itself, so the gate (or phase 2's spawn) arrives in its hand-back;
  issue creation and the building move follow it, before the
  implementer's spawn.
- **Fix** turns hard on a scope deviation from the assessment (handled
  like a size increase: one size step up, or "back to 1"), a failing
  check, or a status other than `applied`. The implementer labels each
  deviation `scope:` (a behaviour or component neither the assessment nor
  your answers covered) or `detail:` (a different technique, reshaped
  tests, an extra doc line); `detail:` ones are only counted in the soft
  line. A check that fails only on errors main shows too is not a failing
  check: it is recorded before the first edit, or compared on a clean copy
  of the base, and the gate asks you once per check and base (as `/feat`
  does, [Implement](feat-phases.md#6-implement-feat-implementer-per-story)).
  Your `approved` holds for the Test phase, the review fixes and the ship;
  "back to 2" has the check fixed here.
- **Test**: the tester gets the checks the implementers could not run,
  numbered (the latest list of each since the last "back to 1" or "back to
  2"; the fix gate doesn't show them). It runs each one its rules allow and
  answers each by its number: `step.sh` compares numbers, never words, and a
  number left out makes the gate hard (`unaccounted items`), whatever the
  verdict. A missing `Not verified:` line in the review fixes' report just
  before the test does too.

  What it could not confirm goes under `Missing for verified:`, one gap a
  line, starting with its kind: `can't run here:`, `needs approval:` or
  `regression:`. A gap from a given item carries its number, and a
  reproduction not run after the fix needs a gap that says so (`symptom not
  checked after the fix`). A `partial` with only `can't run here:` gaps goes
  on; by default a `needs approval:` gap stops, and the [test
  reasons](../../use/configure/gates.md#test-reasons-at-test) move those two
  kinds. No setting lifts a `regression:`, a failed check (an item `→ fail`,
  or the reproduction, under another verdict than `failed`: no retry) or an
  unaccounted item. The first `failed` goes back to the fix once (`retry 1 of
  1` in the log), a second one, or one after review fixes, is hard with "back
  to 1" offered. A hard gate shows every gap; a soft line gives their count,
  and they are never a reason for the coordinator to override it.

  A `regression:`, a failed check, a `failed` verdict or a gap that stops
  reaches ship only on your explicit words (`ship with partial`, `ship with
  failed`), logged and copied into the PR body. `ship with partial` accepts
  the gaps listed: each later tester gets them, copies the line of one that
  is the same, and only new lines are judged, until "back to 1", "back to 2"
  or the automatic retry. A command you approve at this gate goes to the
  later testers only. `ship.sh`, not the shipper, lists the last test's gaps
  in the PR body and writes the verdict line, which claims your decision only
  when there was one ([The state file](state-file.md#what-the-test-left-open)).

  The tester compares a failing project check with main too: a failure of
  the run's own stops even a `verified` test (`checks fail: <checks>;
  verdict: <v>`), and a check broken on main that you haven't been asked
  about stops with `known red on <base7>: <checks>; verdict: <v>`, where
  `approved` goes on to what the verdict calls for. A given item that fails
  only because of such a check names it (`fail (known red: <command>)`) and
  is no failed check, as long as `step.sh` finds that check only as broken as
  main.
- **Code review**, in this order: a security bug is hard (the go-ahead
  to ship is asked here); `Size: large` is hard by default; a decision
  (`user`), a security finding left unfixed or a finding with no leaning is
  hard (a project's [finding
  reasons](../../use/configure/gates.md#finding-reasons-at-code-review)
  can let decisions through or stop on more, and are listed even on
  large); otherwise soft, and the findings are taken as they lean, unasked
  (a security `apply` is fixed and listed in the PR). Fixes go to the
  implementer in fix mode, then a fresh test (`after review fixes`) must
  say `verified` again; a security fix taken with no stop that the
  implementer reverts stops the run there. So does a blocker in the fixes'
  report (a `blocks:` item, reason `design problem`), before that test: the
  gate takes `back to` a phase (recommended: `back to 2` or `back to 1`),
  `approved` or `stop`, no `changed`. Its notes (`note:` items) never stop
  the run and are listed in the PR body under **Decided without asking**; on
  a security bug the state file and the PR give only how many there are, and
  no blocker's text is logged. The review fixes get the answers and
  assumptions of phase 1 beside the findings: one that contradicts them is
  not applied, and is reported `reverted (contradicts answer <n>)` or
  `(contradicts assumption <n>)`. Phase 2's own report keeps its `scope:` and
  `detail:` deviations, with no such labels.
- **Ship** stops when `ship.sh` is blocked. When the secret scan stopped on
  a file, `changed` spawns a fresh implementer in fix mode with your
  instructions and the hits, then a fresh test (`after review fixes`) must
  say `verified` before the shipper runs again; there is no second code
  review. A blocker or a note in that implementer's report is handled as in
  the review fixes'. It gets the answers and assumptions of phase 1 too, but
  your instructions win over them, as your latest word: they are applied,
  and the report says `instructions → applied (overrides answer <n>)` or
  `(overrides assumption <n>)`, the number alone. That is no blocker. When
  its report fails its check, `back to 5` gives the same instructions to a
  fresh implementer. A held ship (`PR: held`: a check fails, nothing was
  pushed) also takes `changed`, for the same ship fixes and the test after
  them, or `approved`, which accepts the checks broken on main and ships
  again. Any other block takes `approved` to ship again, never `changed`.
- At every phase, a failed check of the agent's `Wrote:` line (assessment.md,
  fix.md or test.md must be on it) makes the gate hard before any other
  rule, as in `/feat`.
- On a security bug, every hard gate of phases 2 to 5 says before asking
  that the answer is logged as typed in the committed state file: it should
  name no exploit detail, assumption or answer text, gap's text or approved
  command, and refer to an assumption by its number.
- "skip 1", "skip 2" and "skip 3" are refused; "skip 4" on a security bug
  still asks for the go-ahead to ship; every "back to N" is logged and
  starts a new test cycle. Only "back to 1" drops what the assess gate
  recorded (the assessment's facts, the approved commands, the answers, the
  assumptions and what the PR would list of them) and the commands approved
  at the test's gate, since the assessment runs again. "Back to 1" and "back
  to 2" drop the implementers' not verified items and the accepted gaps, since
  the fix is redone; "back to 3" and later keep both.

The size matrix, with the phase 4 reviewer groups, is on the overview: [/fix size matrix](_index.md#fix-size-matrix).

## Why these choices

- **Assess on Opus at every size.** Every later phase builds on its root
  cause, and the size isn't known until it reports.
- **A different agent tests the fix.** The fixer never marks its own work:
  each test run is a fresh `feat-bug-assessor`.
- **One retry, then you.** A first `failed` is often a missed case the fix
  can catch; a second means the assessment is wrong, which a person should
  see.
- **Fewer reviewers than `/feat`.** A fix is a small diff against a known
  root cause; readability (7e) and the design review are left out, and
  performance joins only for a performance bug.
- **The assess gate stops for a decision, not for every bug.** Over 145
  `/feat` and `/fix` runs it stopped at least once in each `/fix` run, and
  the user nearly always took the recommendation; a gate always approved
  gets approved unread. So a choice that doesn't change behaviour for users
  is an assumption, listed in the PR, and a medium size no longer stops.
- **The test stops for what you can act on, not for every `partial`.** Over
  the same 145 runs phase 3 stopped 24 times, 22 of them for the verdict
  alone, and the user overruled the recommendation twice: most often nothing
  on the machine could have closed the gap. So such a gap goes to the PR,
  which never calls the fix verified, and the person merging decides.
- **Some assess reasons no setting lifts.** Running a stranger's
  reproduction steps, opening a public issue for a security bug or fixing
  the wrong thing costs more than one stop.

## Board moments

| Moment                                                                       | Status      |
| ---------------------------------------------------------------------------- | ----------- |
| Assess gate passes (after creating the issue for `/fix "<symptom>"`); resume in 1–3; "back to N" (1–3) from 4 or 5 | In progress |
| Phase 4 starts; resume in 4–5                                                | In review   |
| The PR (`Fixes #N`) is merged                                                | Done, by the board's workflow |

Setup runs `check` only. With board tracking and no issue, `/fix
"<symptom>"` creates a `bug` issue from the assessment after the gate,
in the repo you confirm (never for a report that isn't a bug, nor by
default for a security bug). Without an issue there are no moves and no
`Fixes` line.

## State file

`.specify/bugs/<slug>/feat-state.md`, beside the extension's reports, in
`/feat`'s format (`# /fix state: <bug title>`, a `## Report` section
instead of the brief). It is committed with the trail (state file,
assessment, fix and test files; never `reports/`), already marked
`done (shipping)`. `/fix resume` searches it in this checkout and in every
worktree of `git worktree list`, enters that worktree, and asks when
several runs are unfinished.

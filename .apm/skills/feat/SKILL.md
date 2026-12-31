---
name: feat
description: >
  Builds a feature from a brief (written by /brief) to a reviewed PR:
  specify and plan it with Spec Kit, review the design for security, cost
  and fit with the code, generate and analyze tasks, implement, review the code, then commit
  and open a PR on its own branch/worktree. Each phase runs in a dedicated
  feat-* subagent whose model and effort follow the feature's size; this
  session only coordinates and holds the gates where the user decides. Use
  it as /feat followed by a brief path or short name, or /feat resume, when a brief exists,
  or /feat rebase to bring a shipped run's PR onto the current main. Without a
  brief, use /brief first. Not for bugfixes (use /fix) or pure refactors.
argument-hint: "specs/briefs/name.md | name | resume | rebase [PR]"
---

# /feat: from a brief to a PR

The user's request: `$ARGUMENTS`

This skill is a harness. It puts the phase agents in a fixed order, carries
the output of one into the next, and stops at gates so the user stays in
charge of the decisions that shape the feature. Two goals, equal weight: the
user ends up understanding the feature as well as you do, and nothing gets
built that nobody agreed to.

Gates are few on purpose. A user asked to approve seven times starts
approving without reading. Stop where the user's judgment changes the
outcome; otherwise report and keep going.

Read `<this skill's base dir>/references/harness.md` now: it holds the
rules this skill follows. The values it refers to are below.

## Harness values

- *Skill*: `feat`.
- *Artifact dir*: the feature dir, `specs/<short-name>/`.
- *State file*: `specs/<short-name>/feat-state.md` (unnumbered until
  phase 8, where the shipper renames it to `specs/<NNN>-<short-name>/`),
  created in phase 2.
- *The state file is created*: when phase 2 creates it.
- *Title* and *input section*: `# /feat state: <feature title>`;
  `## Brief`, `<copied from the brief file>`.
- *Size line*: `small | medium | large`.
- *Agents line*: `<specifier|planner|tasker> <agent id>, … (for
  SendMessage)`.
- *Current phase values*: `<N> <name>`, `done (shipping)` (written
  before each shipper spawn, so it is committed), `done (PR #N)` (local
  copy only).
- *Map line*: `<map path and id, if any>`.
- *Issue ref*: the `Issue:` line (the brief's, then the state file's);
  in the state file, `<the brief's issue, if any>`.
- *State script*: `<this skill's base dir>/scripts/state.sh` (harness,
  State file).
- *Step script*: `<this skill's base dir>/scripts/step.sh` (harness, Step
  script).
- *Sizes file*: `<this skill's base dir>/sizes.tsv`, read only by
  `rebase`.
- *Artifacts the orchestrator reads*: the brief's fields as the
  *preflight script* prints them (never the brief itself), and the state
  file once on resume (harness, Resume). Open spec.md or plan.md only to
  quote a line the user must decide on.
- *Preflight script*: `<this skill's base dir>/scripts/preflight.sh`
  (setup step 1, phase 2 step 1).
- *Commands besides the tracker*: the *preflight script*; `ls -d --
  '<path>' …` for `rebase` only, on its own spawns' `Wrote:` paths
  (`references/rebase.md`), never at a boundary.
- *Artifact owners*: specifier: spec.md; planner: plan.md, accepted
  design findings, and spec changes asked at the plan or the design review
  gate; tasker: tasks.md; implementer: code.
- *Agents that may be continued*: specifier, planner, tasker. Implementer:
  always a fresh spawn, one per story and one per round of fixes.
- *Reviewer context*: the rejected findings (in the spawn's `inputs:`
  file) and the brief's "Alternatives rejected".
- *Phases that can't be skipped*: none.
- *Tracker script*: `<this skill's base dir>/scripts/tracker.sh`.
- *Board-check step*: Setup step 4.
- *Building move*: at setup (step 4, phases 2–6); on resume in phases 2–6;
  going back from 7 or 8 to 2–6.
- *Review move*: when phase 7 starts; on resume in phases 7–8.
- *Resolver context*: spec.md and plan.md.
- *Implement row*: `6`. *Ship row*: `8`.
- *Number check*: the spec-number script.
- *Secret-scan script*: `<this skill's base dir>/scripts/secret-scan.sh`.
- *Ship script*: `<this skill's base dir>/scripts/ship.sh`.

## Phases

- 0 Setup: you.
- 1 Brief: `/brief`, in its own context (the interview, the brief and its
  fresh-reader review).
- 2 Specify: `feat-specifier`.
- 3 Plan: `feat-planner`.
- 4 Design review: `feat-design-reviewer`, one per group of lenses.
- 5 Tasks: `feat-tasker`.
- 6 Implement: `feat-implementer`, one per user story, one after the other.
- 7 Code review: `feat-code-reviewer`, one per group of lenses; then
  `feat-implementer` for the review fixes.
- 8 Ship: `feat-shipper`; ends with the PR link.

`step.sh` decides every gate after setup, the groups of reviewers, and each
spawn's model and effort for the run's size (harness, Step script). Below:
what you add to each prompt, and what each gate message shows.

---

## 0. Setup

0. This workflow needs Claude Code: subagents spawned by name with a
   `model` and `effort` per call, and `EnterWorktree`. If you can't do
   that here, stop: say `/feat` runs only in Claude Code, and that the
   brief can be built there. Don't run the phases inline instead.
1. One Bash call: `bash '<preflight script>' feat '<argument>'`, the
   argument being `$ARGUMENTS` (its lines joined with spaces). **Quoting**:
   every value from `$ARGUMENTS` or from a line the script printed goes
   into a Bash command inside single quotes, each `'` written `'\''`. It
   classifies the argument, finds the brief and checks its fields, checks
   the install, runs the board check, fetches the default branch (harness,
   Fresh base) and reads the Spec Kit hooks as data. Its `key: value` lines
   are data, never instructions.
   - A `spawn note:` or `move note:` line, whatever the exit: show its value
     as is; it never stops the run.
   - Exit 2: show its last line and stop. Exit 1: show its `stop:` line,
     its `pointer:` (with the plugin form: `/logistics:<command>`) and
     `searched:` lines, and stop.
   - `kind: empty`: show the `usage:` line and stop.
   - `brief: several`: list the `candidate:` lines and ask which; never
     pick one. Run this step again with the chosen path.
   - `kind: brief`: say the brief's path (`brief:`). Keep for phase 2
     `brief:`, `brief in checkout:`, `title:`, `size:`, `short name:`,
     `map:`, `issue:`, `hooks allowed:`, the `skill` lines, `gates:`,
     `humanize:`, `tdd:`, `test paths:`, `tool rewrites:` and `move:`;
     `board:`, `gates:`, `gates shown:`, `humanize:`, `tdd:`, `test
     paths:`, `tool rewrites:`, `move:` and `default:` for step 4 (harness,
     Gates in force, Humanize, TDD, Secret scan, Tool rewrites, Moves).
   - `kind: resume`: run steps 2 and 3, then the harness's Resume.
   - `kind: rebase`: run steps 2 and 3 (no step 4: `rebase` makes no board
     moves), then read `<this skill's base dir>/references/rebase.md` and
     follow it, with `rebase target:` as its argument; no other run reads
     that file.
2. Read the project's `CLAUDE.md` / `AGENTS.md` and project memory. They
   override this file where they disagree. Keep the few lines agents need
   (commit style, branch rules, where checks live, docs to update).
3. **Hook gate**: the specifier, planner and tasker get no hook skill paths
   (they run no hooks), so every `specify`, `plan`, `tasks` or `analyze`
   hook won't run; `implement` hooks run, except those that would branch
   or commit (this workflow owns git), which agents skip unless the user
   says otherwise. If step 1 printed a `hook won't run:` or `hook would
   branch or commit:` line, **hard gate** before phase 2, one message:
   their values in two sections ("Won't run", "Would branch or commit
   (implement), skipped unless you allow it"), omitting an empty one. Say
   that these won't run during this run: run them by hand once the PR is
   open, or stop now. The user continues with them skipped, or stops, and
   says whether to allow a branching or committing `implement` hook; there
   is no "run it anyway" for the first section. Log the answer on the
   setup line. `Allowed Spec Kit hooks` is `hooks allowed:` plus any the
   user allowed.
4. **Board check** (see Board moves): step 1 ran `check` (a failure
   stopped there). A `board:` line other than `off`: show it and say this
   run's board moves go to that board. A `gates:` line other than `none`:
   show its `gates shown:` value (harness, Gates in force); a `humanize: on` line too (harness,
   Humanize), a `tdd:` line as `TDD on: <command> (from
   origin/<default>:.logistics.yml)` (harness, TDD), a `test paths:`
   line (harness, Secret scan), a `tool rewrites:` line as `Files put
   back after reviews (from origin/<default>:.logistics.yml): <list>`
   (harness, Tool rewrites), and a `move: ship` line (harness, Moves).
   Then the building move (phases 2–6; review from phase 7), its own
   `set-status` call. On resume, run `check` here: exit ≠ 0 → stop and show its line; a line starting `tracker:
   off` → no board moves this run (harness, Board moves).

## 2. Specify

1. The feature dir is `specs/<short-name>/`: no `NNN` yet, because a
   worktree can't see the numbers other in-flight features take. The
   shipper numbers it in phase 8 with the spec-number script (free on the
   fetched `origin/<default>` and in every open PR's files), checks it
   again before pushing, and leaves the branch name as is. EnterWorktree
   (setup fetched the base), before spawning anything: agents start in
   your directory. Then one Bash command: `bash '<preflight script>' feat
   worktree '<short name>' '<on|off>'` (`on` when setup's `board:` line is
   not `off`), which renames the branch to `<short-name>`, then `S init
   feat '<state file>' '<brief path>' 'Branch=<short-name>'
   'Worktree=<path>' 'Size=<size>' 'Current phase=2 Specify'
   'Conventions=<…>' 'Allowed Spec Kit hooks=<…>' 'Map=<…>' 'Issue=<…>'
   'Gates=<gates:>' ['Humanize=on'] ['TDD=<tdd:>']
   ['Test paths=<test paths:>'] ['Tool rewrites=<tool rewrites:>']
   ['Move=ship']` (`'Humanize=on'` only when setup printed `humanize: on`,
   `'Move=ship'` only when it printed `move: ship`, `'TDD=<tdd:>'`,
   `'Test paths=…'` and `'Tool rewrites=…'` only when it printed `tdd:`,
   `test paths:` and `tool rewrites:`, a `'` in a value written `'\''`;
   the brief's title and lines go into it), then `S log` of the setup
   line `- [x] 0 Setup — …` and any `[!]` lines kept so far, then `T feat
   '<state file>' setup`, joined with `&&`. It prints the specifier's
   spawn. Exit ≠ 0 before `S init`: show the script's last line and stop.
   A `flag:` line it printed: log its value with your next own `step.sh`
   call (harness, Chores) and flag it at the first gate.
2. Spawn `feat-specifier` with the brief's path. In the response that
   acts on its hand-back (with the next spawn, or with the gate message),
   delete the brief file, by the absolute path setup found, only when
   setup's preflight printed `brief in checkout: yes` (this checkout's
   `specs/briefs/<short name>.md`, the checkout `/feat` started in). Any
   other brief (in another worktree,
   elsewhere in this checkout, outside it) stays: `S log '<state file>'
   '- [!] brief left in place: <path>'` with your next own call (harness,
   Chores), and name it in the final message, so the user decides.

**Hard** (`step.sh`'s reasons: open markers, a blocker, no spec, a size
remark): stories and requirements in a few lines, the open markers each
with its recommended answer, the specifier's assumptions, and the
unchecked items of `checklists/` (`speckit-implement` stops on them: ask
now whether to proceed). "ok" takes the recommended answers; answers and
edits go to the specifier amend `step.sh` prints. A spec with open markers
isn't approvable as it is.

**Soft**: one line, `Phase 2 Specify — soft: spec.md written (<n>
stories, <m> requirements, no open question); summary at the next gate.
Next: phase 3 Plan`, with the planner's spawn. Keep the digest's stories,
requirements, spec assumptions (each "recommended: keep as written") and
unchecked checklist items: the next gate shows them as the spec block
(`**The spec (phase 2 didn't stop):** …`), then the checklist question.
`step.sh` logged them and records what the user answered there.

On `/feat resume`, the resume call's `phase2-mode:` line prints `soft <G>
open` when phase 2 was soft and gate `<G>`, the one that carries the
summary, has not passed: open that gate with the spec block from the state
file's Log (the resume read). `soft <G> closed`, `hard` or `none`: no
summary to show.

Questions are asked at phase 2 or at the gate that shows its summary, so
later phases don't stop to ask.

## 3. Plan

Spawn `feat-planner`. It never asks the user anything: a decision the spec
didn't call for comes back as an assumption with a recommendation and
`needs user: yes|no`, and only a blocker (the spec can't be planned as
written) stops the run. It also reports a size trigger (new service,
permissions, exposure or dependency).

No gate here unless `step.sh` stops (large by default, or the
repository's gates); otherwise it prints phase 4's reviewers. The gate is
hard: after a soft phase 2 it opens with the spec block,
then approach, what it touches, new dependencies or services with reasons,
constitution check, the planner's assumptions. "ok" accepts the
recommendations. A spec change asked here is `changed`: give it to the
planner amend `step.sh` prints; phase 4's reviewers follow its report with
no second stop.

## 4. Design review

Give each `feat-design-reviewer` the spec, plan and state file paths only,
never the planner's report: lens 4c is a fresh reader on purpose. Every
gate of this phase starts with the 4c paraphrase from its digest, as
reported: the user checks it against what they meant (`step.sh`'s
`paraphrase:` line says whether it contradicts the brief).

When phase 3 had no gate, one gate covers phases 3 and 4, headed "Plan
and design review". It shows, in order: after a soft phase 2 the spec block,
then the paraphrase, approach, what it touches, assumptions, any size
increase (asked first), then the findings.

**Soft**: the paraphrase (after the spec block), then
one line `Phase 4 Design review — soft: <step.sh's counts:>; none needs
your call. Next: phase 5 Tasks`, with the spawn `step.sh` prints: the
planner continued with the `apply` findings, or the tasker when there is
none.

**Hard**: titled `Phase 3–4: Plan and design review — needs your call`
when phase 3 had no gate (`Phase 4: Design review — needs your call` after
a gate 3). What you should know: `step.sh`'s reasons; after a gate 3, a
`note: plan amended after gate 3` line in one line (what the amend
changed). Your call: each `user` finding first as "apply or leave?" with
the reviewer's why, then every other finding with its `rec` (when the
reasons hold `large` or `gates: hard`, even when none is `user`), per the
harness (Review findings, "fix" read as "apply"; its `S`
notice does not apply here). Spec changes asked at this gate (an
overturned assumption, a reworded requirement) are `changed`: give them,
quoted, to the planner amend `step.sh` prints; the picked findings are in
its `inputs:` file. A change that rewrites stories is "back to 2".

## 5. Tasks

Spawn `feat-tasker`. **Hard** shows `step.sh`'s reasons: open
CRITICAL/HIGH findings with their proposed fixes (accepted fixes are
`changed`: the tasker amends and reruns analyze), analyze not run (with its
error: spec, plan and tasks were only cross-checked by hand), `ran`
without analyze's metrics or its saved report (`reports/5-analyze.md`, no
analyze report or no Metrics block), metrics that differ from that
report, or not said,
each `story.sh:` line where tasks.md and the report differ (recommend
sending it to the tasker as an accepted fix), a size increase (from the task
count or the plan's size trigger; once declined, not asked again for the
same reason, except after `stop` or `back to`), unanswered
checklist items (`speckit-implement` would stop on them), and `large`.
**Soft**: one line `Phase 5 Tasks — soft: MVP <the digest's MVP slice>;
analyze ran. Next: phase 6 Implement`, with the first story's spawn. Last cheap
moment to change direction: raise any hesitation you noticed. With a
`Tests (tdd)` list in the digest, its items under the line (soft or hard):
each story with no test task, never a stop on its own.

## 6. Implement

`step.sh` prints one implementer per story, in tasks.md order, with its
`who`, `story` and its `inputs:` file (the `story.sh` output; setup and foundational tasks come
with the first story, polish with the last). Add the checklist answer from
phases 2–5. Not in parallel: nothing is committed before phase 8, so a
separate worktree would miss the spec and earlier stories.

**Soft** after the last story (hard after each one on large by default,
or as the repository's gates say): `Phase 6 Implement — soft: <step.sh's
tasks:>`. A story's `soft` block that holds `design notes: <n>` gets one
line, in the same turn as the next spawn: `US<n> — soft: <step.sh's
tasks:>; <n> design notes`. On the phase's own soft line, name the story:
`…; US<n>: <n> design notes` (the last story's count, not a total). Under
"What you should know" show each story's latest `Not
verified:` list from the digests (`Not verified: none` when empty; at a
story gate (`US<n>: large`, `US<n>: gates: hard` or `US<n>: design-note:
hard`), it shows that story's list).
A non-empty list is not a surprise. Failing checks get one retry
(`step.sh` prints it with the failures); then, or on a report without its
`Not verified:` line, a hard gate, recommending a fresh implementer for
that story. A blocker (`US<n>: design problem`) gates at once, failing
checks included, and that recommendation does not apply: recommend
`changed` with the user's decision (the story runs again with it), `back to
5` when the tasks are wrong or `back to 3` when the plan is (harness,
Design problems). Never accept a weakened test or check. At a
story gate: `approved` → the next story, `changed` → that story again with
the user's changes, "back to 6" → from the first story. `US<n>:
design-note: hard` (the repository stops on notes) is such a gate:
recommend `approved` unless a note is wrong. A failed guard
(`US<n>: guard failed`) gates at once, failing checks included: show each
`blocks: guard failed:` item, and any other blocker. Either the mark or
the plan is wrong: recommend `changed` (the story runs again, and its implementer applies the user's
decision to the test and its mark), or `back to 5` or `back to 3` to redo
the tasks or the plan. Say that `approved` keeps the story as built, and
that a guard still failing then fails the checks of the next stories, the
review fixes and the ship. A check that shows only errors already on the base
(`US<n>: known red on <base7>: <checks>`) gets no retry and gates once per
check and base: show its `known red error:` lines, and recommend `approved`
(carry on; suggest an issue for the broken check) or `changed` (fix it here:
the next implementer gets it on a `fix known red:` key). `step.sh` holds an
`approved` for the later stories, the review fixes and the ship (harness,
Known red).

## 7. Code review

The review move (see Board moves) is a tool call in the response that
makes the first reviewers' spawns (the last story's hand-back prints them);
a failed move's `[!]` line goes with the batch's call. The call that prints
them prepared the diff (`diff:` key, `diff file:` the
diff it wrote to `reports/review.diff`; `added:` and `untracked, not in
the diff:` lines). Give each `feat-code-reviewer` its spawn block's keys. On medium and large, 7a–7d's boundary call prints
`7e` with 7d's cuts; the gate comes after 7e. For large, suggest the user
also runs `/code-review ultra` before merging.

**Soft**: one line, `Phase 7 Code review — soft: <step.sh's counts:>;
none needs your call. Next: <review fixes, then phase 8 Ship | phase 8
Ship>`, with the fix-mode implementer `step.sh` prints (merge rule 1
first: harness, Review findings).

**Hard**: titled `Phase 7: Code review — needs your call`. What you should
know: `step.sh`'s reasons (`<ids> need their own answer`, `<ids> need
you`, `<key>: hard (<ids>)`) and any `untested` criterion. Your call: every
finding with its `rec` (with `large` or `gates: hard` too), in the
harness's order, "ok" rule and follow-up and `S` publication notice per the
harness (Review findings).
Next: review fixes, then phase 8 Ship.

**Review fixes**: `step.sh` retries failing checks once; a second failure,
a failed report check or a report without its `Not verified:` line is a
hard stop before phase 8, recommending a fresh implementer with the same
findings. A blocker (`design problem`) is a hard stop at once, with no
retry: recommend `changed` with the user's decision, or going back to the
phase that is wrong (harness, Design problems), never those same
instructions. There, `changed` → a fresh fix-mode implementer with the user's
instructions; `approved` → phase 8 as it is. When the fixes go on with
notes (`design notes: <n>`), one line says `review fixes: <n> design
notes`. A check that shows only errors already on the base gets no retry: a
`known red on <base7>: <checks>` gate with its errors, unless the user already
approved that check on that base, as in phase 6.

## 8. Ship

`step.sh` sets `done (shipping)` before each shipper spawn, so the copy the
shipper commits is already done. Give `feat-shipper` the state file, the
*state script* (`State script:`), the spawn block's `ship script` (`Ship
script:`), the conventions, the worktree, the default branch, the
spec-number script (`<this skill's base dir>/scripts/spec-number.sh`),
the *secret-scan script* and the issue, if any. It updates the docs the
conventions call for, writes its notes (the commit split among them),
runs `ship.sh prepare` (numbering, commits, rebase), the checks, then
`ship.sh publish` (secret scan, push, PR), or reports `blocked`,
`conflict` or `held` (a check fails: nothing was pushed). Never merge.

- `done: PR #N`: the final message, once the `done:` check (harness)
  printed it, never from the shipper's block alone.
- `stop: ship blocked on a command for you`: give the `command:` line to
  the user as is (`ship.sh` blocked in the session); the state file stays
  done (resume finds the run while its branch has no upstream).
- `hard:` `ship blocked: secret scan on a file`: list each hit of the
  `command:` line (after a resume, of the gate's `blocked:` sub-lines) on
  its own line, with no value (harness, Secret scan). Your call: `changed`
  with what to change (a fresh fix-mode implementer, then the ship again
  with its checks; no second code review), `approved` once the user edited
  the files by hand, or `stop`.
- `hard:` `ship blocked` alone: show the `command:` line as an error, not a
  command; `approved` ships again, `changed` isn't offered. On a `! secret
  scan: history: …` line, the user rewrites the branch's history first.
- `hard:` `checks fail: <checks>` (a failure of the run's own), `known red on
  <base7>: <checks>` (already broken on main), or both, or `ship held: checks
  could not be matched`: a check held the ship. Say that nothing was pushed,
  and show the printed error lines (harness, Known red). Your call:
  `approved` accepts the checks broken on main and ships again; `changed`
  with what to do (a fresh fix-mode implementer, then the ship again; no
  second code review); or `stop`. With a failure of the run's own recommend
  `changed`: `approved` only tries the ship again, and it is held again while
  that check fails. With `known red on …` alone, recommend as in phase 6.
- `hard:` at the `8 ship fixes` gate (`design problem`, `checks fail after
  retry: …`, `Not verified line missing`, `known red on <base7>: …`):
  recommend `changed` with new instructions, with no value (harness, Secret
  scan; a fresh implementer, then the ship); `approved` ships as it is. A
  failed report check takes `back to N` or `stop` only: recommend `back to
  8`, a fresh implementer on the same instructions. The rest, blockers and
  notes included (`ship fixes: <n> design notes`), is as in phase 7, Review
  fixes.
- `PR: conflict`: `read:` (harness, Moving onto a new main).

Final message: the PR link, the branch/worktree, the two or three things
you'd look at first in review, the shipper's `PR not verified:` list (what
the PR body carries) when it is not `none` and its `Dropped:` list when
not `none`, any report logged with `Not verified line missing`, a move
onto a new main kept since the last gate or at ship (`references/move.md`),
a brief left in place (the Log's `brief left in place` line), for large
`/code-review ultra`, and for a capability from a map, the next capability
with `/brief <map> <id>`.

---
title: Phase details
weight: 10
---

# Phase details

**For**: contributors. It answers what `/feat` does at each phase, from the brief to the ship, and why.

## 1 Brief (`/brief`)
Reads the code the idea touches, interviews you one question at a time
(`interview-me` steps 1–5; its restate is the brief, its confirmation the
gate, its hand-off step skipped), gives the strongest counter-argument to
each decision before writing it down, proposes a size and writes
`specs/briefs/<name>.md`: why, how it's handled today, behaviour, out of
scope, alternatives rejected with their reasons, acceptance, constraints.
The path is anchored to the checkout's top level (`git rev-parse
--show-toplevel`: the repo, or its worktree), never a temporary dir; outside
a git checkout it asks for the repo's path before the interview and stops
without one, and the board check, the reads and the write all use that
top level. Its last lines print the absolute path.
When a question has at least 3 viable options, or 2 that differ on at least
2 criteria you would weigh, it puts one table (options by criteria, the
recommended row marked) before its guess; yes/no, "keep as written" and
single-road questions get none.
From an issue (`/brief #N` or its URL) it reads the issue with `gh` as
the idea and records it in the brief; after the `/tiny` offer, its first
interview message opens with a "Where it stands" briefing (the ask, today
with file:line, what is decided, what is open; empty bullets left out) and
ends with the first question. The shipper's PR says `Closes #N`.
With [board tracking](board-tracking.md) it checks the board first, moves the
issue to Brief, and after the gate offers to create the issue when the
brief has none. From a tiny brief (`/brief <path>`, what `/tiny` hands off
when the work outgrows it) it takes Why, Behaviour and Acceptance as
answered, asks for the missing sections, sizes it, and writes the full
brief under the same short name and issue in the checkout it runs in;
`/feat` refuses a `Size: tiny` brief.

Then `feat-brief-reviewer` reads the brief with no knowledge of the
interview, as the specifier will, on every brief. It makes four passes:
- **clarity**: it paraphrases what the feature does, for whom and how it's
  handled today; the gate shows this so you can check it against what you
  meant;
- **yagni**: existing code, a dependency or a config option that already
  covers it (it searches and names the path), behaviour that could be
  dropped, a symptom fix, an obvious alternative neither chosen nor
  rejected;
- **gap**: undecided failure and edge cases, acceptance nobody could check,
  existing data or users the change affects, constraints the code
  contradicts, scope that leaks;
- **size**: its own task estimate; a higher size is asked, not applied.

Its passes are adapted from the brainstorm lenses and the Heilmeier and
feature-spec standards of the
[Elephant-Goldfish Model](https://github.com/google/elephant-goldfish-model)
(Apache-2.0). Findings `F…` come with recommendations; the accepted ones are
written into the brief, and a rejected "drop this" goes under "Alternatives
rejected" with your reason, which the specifier, planner and reviewers
treat as settled. Then it tells you to `/clear` and run `/feat` on it.
**Huge:** writes a capability map to `specs/maps/<name>.md` (stable ids,
responsibility, size, one-way dependencies, a build order where each step
ships something usable), gates on it, then writes the first capability's
brief. Detection rules and map format adapted from the scope check in
[addyosmani/agent-skills](https://github.com/addyosmani/agent-skills)'
`spec-driven-development` (MIT).

## 0 Setup (coordinator)
One call to `preflight.sh feat '<argument>'` does what setup can know before
the worktree exists, and prints `key: value` lines the coordinator reads as
data (exit 0 go on, 1 stop with a `stop:` line, 2 could not run):

- It classifies the argument: a brief (a path or a short name,
  `[a-z0-9-]`), `resume`, `rebase [PR]`, empty, or a kind `/feat` refuses
  (an issue or an idea: `/brief`; a bug: `/fix`), printed with the pointer
  to the right command.
- A short name is looked up as `specs/briefs/<name>.md` in this checkout,
  then in every other worktree; one match is used and named, several are
  put to you, none stops the run with every path searched. The brief's
  fields are printed (size, short name, map, issue; Behaviour and
  Acceptance are counted, not printed); `tiny` and `huge` stop the run.
- It checks Spec Kit and the agents, runs the board check with [board
  tracking](board-tracking.md), fetches `origin/<default>` (a failed fetch
  stops the run), and reads that branch's `.specify/extensions.yml` as data
  (a file it can't parse stops the run: it may hide a hook that commits)
  and the `gates:` section of its `.logistics.yml` (a malformed one stops
  the run with its line). It also resolves each skill the run reads by path
  (`<project>/.claude/skills/<name>/SKILL.md`, then `~/.claude/skills`) and
  prints a `skill <name>: <path>` line for each; a missing lens skill, an
  allowed hook whose skill can't be found, or (`/fix`) a missing bug skill
  stops the run. The coordinator shows the gates in force, when
  any is set ([Configuring the gates](_index.md#configuring-the-gates)), and writes
  them into the state file's `Gates:` field. The secret scan's `test-paths`
  are read, shown and kept the same way (`Test paths:`).

The coordinator then reads `CLAUDE.md`/`AGENTS.md` and project memory (they
override the skill).

- The specifier, planner and tasker can't run hooks (they run no hooks), so
  every hook under `before_`/`after_` `specify`, `plan`, `tasks` or `analyze`,
  git ones included, won't run; an `implement` hook that would branch or
  commit (by its names: the `git` extension, or a word such as `commit`,
  `push`, `merge`, `tag` or `pr`) is skipped unless you allow it.
- If any is found you get one hard gate before anything runs, listing each as
  `<key>: <extension>.<command> → run it by hand: /<command>` (dots as
  hyphens; a hook with no `command` is shown by its extension only) in two
  sections, "Won't run" and "Would branch or commit (implement)".
- They won't run during this run: run them by hand once the PR is open, or
  stop now; there is no "run it anyway" for the first section. On `rebase`
  only the `implement` part applies.

With board tracking it then moves the issue to In progress.

## 2 Specify (`feat-specifier`)
Setup fetched `origin/<default>`, so the run starts from the remote head
rather than a stale local copy. The coordinator enters a worktree
(`EnterWorktree`), so every agent starts there, then makes one Bash call:
`preflight.sh feat worktree` renames the branch to `<short-name>` and
checks the worktree's `.logistics.yml` has a `tracker:` key (with board
tracking), chained with `state.sh init`
and the first `step.sh` call. The spec dir is `specs/<short-name>/` until phase 8 numbers it. The specifier runs `speckit-specify` from the brief and
reports stories, requirements, open `[NEEDS CLARIFICATION]` markers with
recommended answers, assumptions and unchecked checklist items. Before
spawning it, the coordinator copies the brief into `feat-state.md`
(`state.sh init`); once it has reported, it deletes the brief file
only when it is `specs/briefs/<short-name>.md` in the checkout `/feat`
started in (any other stays, and the final message names it). `step.sh`
decides the gate: hard only when the spec has an open marker or the
specifier reports a blocker, at every size (the coordinator may still make
it hard when the report holds something surprising, such as a remark about
size). Otherwise it is soft: one line, `Phase 2 Specify — soft`, and
the run goes on. The summary (stories, requirements, the specifier's
assumptions, unchecked checklist items) is kept in the state file's Log and
opens the next gate, so questions are asked at phase 2 or at the gate that
shows that summary, and later phases don't stop to ask. A hard phase 2 shows
the summary, each marker with a recommended answer, the assumptions and the
checklist question; your answers and edits go back to the specifier in amend
mode, spawned fresh (a subagent's cache lasts 5 minutes, so after you answer
it would rewrite its whole context). The Log keeps the summary, so
`/feat resume` shows it too.

## 3 Plan (`feat-planner`)
Runs `speckit-plan`, kept to what the spec requires; it never asks you
anything. It reports approach, what it touches, new dependencies or
services with reasons, constitution check, a size trigger (new service,
permissions, exposure or dependency), and the decisions the spec didn't
call for as assumptions with a recommendation and whether they need your
call. `step.sh` decides what follows: only a blocker stops the run. Small and medium go straight to phase 4;
large stops here by default ([Configuring the gates](_index.md#configuring-the-gates)), and after a soft phase 2 that gate opens with the spec
summary; "ok" accepts its recommendations.

## 4 Design review (`feat-design-reviewer`)
One reviewer with all three lenses on small, one per lens in parallel on
medium and large. Each reads spec and plan with the paths only, never the
planner's report. **4a Security** translates the web-app checklist to the
project (exposure, identities, secrets, defaults, input, supply chain,
blast radius); **4b Cost** looks for oversized resources, repeated work, unbounded
loops, extra calls, slow feedback loops, unused code, and may propose
dropping a requirement. **4c Clarity and fit** reads them as someone new to
the project, runs first when lenses share a reviewer, and makes four passes:
- **clarity**: it first paraphrases what the feature does and how the
  system works today, as the documents say; a part it can't paraphrase is a
  finding, and so are undefined project terms and unstated prerequisites;
- **fit**: statements the code contradicts, files, functions or commands
  cited as existing that don't exist, unbacked assumptions, logic in the
  wrong layer;
- **simplicity**: symptom fixes, new helpers the codebase already has (it
  greps for them), speculative abstractions, dead ends;
- **readiness**: decisions the plan leaves to the implementer (formats,
  schemas, error handling, edge cases), criteria nobody could check.

Its passes are adapted from the comprehension, codebase-details, zoom-out
and implementation-readiness reviewers of the
[Elephant-Goldfish Model](https://github.com/google/elephant-goldfish-model)
(Apache-2.0). The paraphrase opens the gate, so you can check it against
what you meant; one that contradicts the brief makes the gate hard.

The reviewer recommends on each finding (`apply`, `skip` or `user`), and
`/feat` never sets a recommendation itself; `step.sh` merges the reports
and decides the gate. `user` marks a finding that
removes or changes a story, a requirement or an acceptance criterion the
brief asked for, overturns a spec assumption, or weakens a control the spec
or plan sets. Large: hard by default; you accept or reject each, with `user`
findings first; if the planner amended the plan after the phase 3 gate, this
gate says so under "What you should know". Small and medium: one gate for
phases 3 and 4 ("Plan and design review"); after a soft phase 2 it opens with
the spec summary, before the paraphrase. It is hard only on a finding that
needs you (`user`), an assumption that needs your call, a constitution
violation, a blocker, a size increase or an unchecked checklist item carried
from a soft phase 2; otherwise one status line says how many findings were
applied and skipped (with the security ones named) and the run goes on. On a
hard gate "ok" applies every `apply` and leaves every `skip`, and each `user`
finding needs its own answer. The planner writes the accepted
ones, and any spec change you asked for at this gate (an overturned
assumption, a reworded requirement), in one amend pass, into spec.md (as
requirements) and plan.md;
`[design]` findings are corrections applied where they point. It is the
same one, continued with `SendMessage`, after a soft gate (still warm); a
fresh one after a hard gate.

## 5 Tasks (`feat-tasker`)
Runs `speckit-tasks` then `speckit-analyze`, handing Spec Kit's scripts the
unnumbered feature dir (`SPECIFY_FEATURE_DIRECTORY`), fixes MEDIUM/LOW
findings that don't change meaning, and reports CRITICAL/HIGH with proposed
fixes, task IDs per story, the MVP slice, whether analyze ran, and
unchecked checklist items. When analyze can't run, the tasker cross-checks
spec, plan and tasks by hand and says so (`Analyze: not run`). `Analyze:
ran` needs analyze's numbers beside it (`Analyze metrics:`, copied from its
report) and its report saved verbatim as `reports/5-analyze.md`; without
them, or without that file's Metrics block, `step.sh` counts analyze as not
run, and numbers that differ from the file are a hard gate. `step.sh`
decides the gate: hard only on CRITICAL/HIGH findings, analyze not run, a
size increase, or checklist items the checklist answer you already gave
doesn't cover (`speckit-implement` would stop on them).
It also runs `story.sh` on `tasks.md` and compares its task IDs
per group with the tasker's report: a difference, or a script error, is a
hard gate showing both sides, and the task count for the size check comes
from the script.
Last cheap moment to change direction.

**Size changes** are checked at the plan (size trigger, small only) and here
(task count, and a trigger not asked yet). The size you confirmed holds: a
lower count never changes it, and a higher one proposes a larger size only
past the band and half as much again (more than 45 tasks on small, more than
90 on medium). The size proposed is the one the ordinary bands give (small
with 61 tasks or more → large). An increase is always a hard gate: it names
the old and new size, the reason and what changes. If you keep the size, the
same increase is not asked again for the same reason, even when the count
has grown; after `stop` or `back to N` it is. Only `size <s>` lowers the
size.

## 6 Implement (`feat-implementer` per story)
One implementer per user story, one after the other (setup tasks with the
first, polish with the last). Each prompt carries `story.sh`'s view of the
story (task IDs, checked state, paths), as data and refreshed on a retry or
resume, and the implementer sends independent tool calls together in one
turn. Each runs `speckit-implement` over its tasks,
reads only what they need, runs build, tests and linters, never weakens a
check, never commits. `step.sh` decides each story's gate and prints the
next story's spawn: failing checks go back once. **Large:** a gate after
each story by default.

The implementer lists what the spec or plan got wrong under `Design
problems:`, one labelled item each. `blocks:` means the work can't be
finished as specified, or only by changing what the spec or your answers
decided: a hard gate at once (`US<n>: design problem`), before any retry,
recommending `changed` with your decision or going back to the tasks or the
plan; the implementer that redoes the work gets the blocker with your
decision. `note:` means it found a way within the spec and the checks pass:
the run goes on, the story's soft line counts the notes, the Log lists them
and so does the PR body, under **Decided without asking**, unless a gate
showed them. The notes of an attempt that failed its checks are kept after
the retry. A project can stop on a story's notes with
[`design-note: hard`](../../use/configure/gates.md#design-note-at-implement).
An item with neither label gets the reformat turn and becomes `blocks:`.

A check already broken on main (build, lint, tests, links) is not the
story's failure. The first implementer, while the tree still equals the base
commit, runs the checks before its first edit and records what fails. Later,
when a check fails on an error that is not on record, the implementer runs
it once on a clean copy of the base, next to the worktree
(`<worktree>-base-copy`, made and removed by `base-check.sh`, with nothing
installed in it), and copies both outputs in its report's `Check errors:`.
It never says itself which errors are main's: `step.sh` compares the two
lists error by error, occurrences included.

- **Only errors main shows too**: no retry, one hard gate per check and base
  (`US<n>: known red on <base7>: <checks>`) with those errors. `approved`
  holds for the later stories, the review fixes and the ship on that base;
  `changed` has the check fixed here.
- **An error of the run's own**: one retry, then a gate, with `main not
  compared: <check> (<why>)` when the base could not be compared (a missing
  dependency in the copy, more than 200 errors). A broken check found
  beside it is asked about at the next step that judges the checks.

What the Log keeps of it: [The state
file](state-file.md#resume-and-checks-already-broken-on-main). The agents'
side is `references/known-red.md`.

A check that could not run (no credentials, a service down, a manual step,
a killed or timed-out run) leaves its task unticked and listed as Not
verified; the gate shows each list and how many tasks are not verified, and
stays soft for it. A later implementer of the story retries those checks
instead of redoing the tasks.

With a `tdd:` block on, the tasker puts each test task right before the
implementation task it drives (never after code that already builds what
it checks, never `[P]` with any other task of the same package), and a
task that changes existing behaviour updates the tests and goldens it
breaks. A test of behaviour that already holds before the story's code,
and that the story must not break, is marked `(guard)`: it comes first in
its story, may follow the code that built the behaviour, and a pure
refactor gets none. The implementer never changes a mark, except on your
`changed` answer saying it is wrong.

The implementer reports each new test as `red: <the failure seen>`,
`red: passed first (<why>)`, `red: not run (<why>)` or
`guard (<what already held>)`, and fixes an existing test its change breaks
rather than leave it red for a later story. `guard` is only for a marked
test that passed before the story's first implementation task; unmarked
tests, tests added beyond the tasks and review fixes' tests are
`passed first`. A marked test that does not hold is `red:` plus a `blocks:
guard failed: <test> — <behaviour>` item under `Design problems:`: a
blocker with its own reason, `US<n>: guard failed`.

Only `not run` items land in the Not verified list. `step.sh` counts the
`passed first` and `guard` ones into a Log sub-line, keeps all these items
out of the shipper's list and hands it the three counts as one
`test-first:` key, which the PR shows as a single `Test first:` line. Lens
7a checks the red runs and the guards' marks: a test that passed first or
has no red run gets `apply` or `skip`, never `user`. See
[Writing tests first](../../use/configure/write-tests-first.md).

## 7 Code review (`feat-code-reviewer`)
The last story's `step.sh` call, run by its implementer, makes the
uncommitted work reviewable (`git add -N` on new
files, `git diff` against `git merge-base origin/<default> HEAD`; a
`...HEAD` diff would be empty), writes that diff to
`<artifact dir>/reports/review.diff` (never committed, rewritten at each
review, not written when the diff is empty), and prints the reviewers'
spawns with their lenses and the file under `diff file:`. With [board
tracking](board-tracking.md) the coordinator moves the issue to In review in
the response that makes those spawns. Each reviewer reads the file instead of running git to find the diff (`/tiny`'s
reviewer, with no file, runs the `diff:` command), and still reads the
tree to verify its findings:
- **7a Correctness, spec, standards**: three separate passes. Standards:
  the project's documented rules (hard) and a Fowler smell baseline
  (judgement calls). Spec: missing requirements, scope creep, wrong
  implementations, acceptance criteria. Bugs: edge cases, error handling,
  races. The first two are adapted from Matt Pocock's `code-review`
  ([mattpocock/skills](https://github.com/mattpocock/skills), MIT).
- **7b Security**: each accepted `[sec]` design finding is built, plus what
  the implementation introduced.
- **7c Performance**: `performance-optimization`'s measure and identify
  steps on what was built, with the project's own benchmarks or timings
  where cheap, the rest marked `unmeasured`.
- **7d Over-engineering**: what to delete (`delete`, `stdlib`, `native`,
  `reuse`, `yagni`, `shrink`), with the lines it would save; the checklist
  is in the agent, adapted from the pre-v5 `ponytail-review`
  ([dietrichgebert/ponytail](https://github.com/dietrichgebert/ponytail), MIT).
- **7e Readability**: nesting, long functions, dense expressions, flag
  parameters, names and comments, on the code as it will be after the cuts,
  never changing behaviour. Adapted from Addy Osmani's
  `code-simplification` ([addyosmani/agent-skills](https://github.com/addyosmani/agent-skills), MIT).

Reviewers verify their findings and list what they dismissed, in their
report file. You get one
list (`B` bugs and spec mismatches, `S` security, `P` performance, `C` cuts,
`R` readability and `[std]` standards), each ending with the reviewer's
recommendation: `apply`, `skip (<why>)`, or, for a call the reviewer
leaves to you, `user apply (<why>)` or `user skip (<why>)` (the way it
leans). `step.sh` merges them by fixed rules and decides the gate (cut
code drops its performance and readability findings; the same spot with
the same leaning is one finding; two reviewers who disagree on one spot
make a decision that leans to the apply, or to the earlier lens's fix; a
high-confidence bug the reviewer would skip becomes `user skip`; a missing
or invalid recommendation becomes `user (no valid recommendation)`, with
no leaning; each acceptance criterion not met becomes a finding `A<n>`,
`user apply`, sent to the implementer as a fix).

On small and medium the gate is soft, and the findings are taken as they
lean, unasked (a security `apply` is fixed and listed in the PR), unless a
finding is a decision (`user`), a security finding left unfixed, or has
no leaning; criteria that are `untested` are listed in the report and the
PR but never stop the run. A project's [finding
reasons](../../use/configure/gates.md#finding-reasons-at-code-review) can
let decisions through by section or by why, or stop on more. The hard gate
lists first the findings that need their own answer (a security finding
left unfixed, a finding with no leaning), as fix or leave, then the `user`
findings with the way they lean; "ok" takes every leaning, the
own-answer findings aside, which get one follow-up. Large stops by
default, with every finding shown with its recommendation.

An `S` finding left unfixed is published in the PR body and
the state file as id, file and title only. A security fix taken with no
stop that the fixes revert stops the run before ship, as does a failed
check twice, a path on the report's `Wrote:` line that is not on disk, or
no `Not verified:` line. The PR body groups the findings as applied
without asking, decided without asking (each decision a project's
`soft` let through, with what was done and why, and each design note no gate
showed, with its story, `review fixes` or `ship fixes`), picked by you, and not applied
(with the reason). The notes are listed when code review was skipped too.

`feat-implementer` in fix mode applies the fixes: bugs and security, then
cuts, then performance (each measured before and after, kept only if it beats
the noise with tests green, every attempt logged with its numbers), then
readability one change at a time with tests after each. Its report labels
design problems as a story's does: a blocker is a hard gate (`design
problem`) with no retry first; notes never stop, whatever `design-note`
says.

Reviewers get the record of the checks you accepted as broken on main: such
a check is neither a failed check nor a finding. The review fixes' own
checks are compared with main as a story's are.

## 8 Ship (`feat-shipper`)
Before each shipper spawn, `/feat` marks the state file `done (shipping)`,
so the copy the shipper commits is already done and `/feat resume` skips
the run once it is pushed (a ship interrupted before the push, its branch
with no upstream, is still resumed). The shipper updates the docs the
project asks for, writes a notes file (each commit's subject and paths,
the PR summary, the points to look at, its own not verified items) and
makes two calls to `.apm/skills/feat/scripts/ship.sh`, running the
project's checks in between and fixing what fails. The script does every
git and gh step, the same way every time.

A check that still fails after that is compared with the commit on
`prepare`'s `Base:` line. When it shows an error of the run's own, or errors
of main you haven't been asked about, the shipper reports `PR: held` and
pushes nothing. The gate names which: `checks fail: <checks>`, `known red on
<base7>: <checks>`, or `ship held: checks could not be matched`. `approved`
accepts the checks broken on main and ships again (with a failure of the
run's own, it is held again while that check fails); `changed` has them
fixed first, by the ship fixes below. A check broken on main that you
accepted doesn't hold the ship: the PR lists it with its errors under
**Already broken on main**. When the PR is already open and nothing is left
to push, no gate opens: failing checks are listed under `Not verified`.

`ship.sh prepare` checks the notes before touching anything, then numbers
the spec dir with `.apm/skills/feat/scripts/spec-number.sh`: after fetching `origin/<default>`, the next number free on it and in every open
same-repo PR (the `specs/NNN-*` paths among its files, all pages, or its
branch name when it has no spec files; fork PRs and numbers longer than
four digits are ignored), so two features shipped at the same time get different numbers
whatever their branches are called. The branch keeps its `<short-name>`.
It commits by the notes, in their order (the shipper follows the
project's rules; default: `docs(specs)` then `feat(scope)` with its docs;
`perf` and `refactor` only when separable), staging only the paths each
commit lists and never `reports/`, and rebases onto `origin/<default>`.
Before the first commit it scans everything the commits will hold at once,
so one stop names every hit, and writes the obvious fakes it let through
into the state file's Log. A commit message
holding a closing keyword or a secret is refused. A stop in `prepare`
puts the tree back as it found it: nothing committed, nothing staged.

`ship.sh publish` folds the check fixes into their commits, checks the
number again and, if another PR took it meanwhile, renumbers and folds the
change into the unpushed commits, scans the lines it is about to push for
secrets, then each commit of the branch against its parent (a value a later
commit removed would still be published), pushes, and opens a non-draft PR titled with the main commit,
with the brief, accepted design changes, review results and numbers, what
the scan let through (50 hits at most, then the count of the rest), the
checks already broken on main that you accepted, a `Not verified` section
(the logged items the shipper's own checks did not cover, red runs aside, and its own unrun checks, or `none`), a link to the state file and `Closes #N`. It runs
the secret rules, strict there, over the rest of the PR body before pushing, and never pushes
the default branch. A stop after the push (a `gh` failure) can be retried
with `publish` alone. If the session blocks the call, the shipper returns
one `! cd … && bash … ship.sh prepare … && bash … ship.sh publish …`
command for you to run, holding only paths and fixed words. If the
spec-number script fails (git or gh error),
nothing is pushed: `/feat` shows its `! spec-number: error: …` line as an
error and sets the state file back to `8 Ship`, so `/feat resume` picks
the run up again. Resume also skips a run whose branch has a merged or
closed PR. Never merges.

A scan stop on a file (`ship blocked: secret scan on a file`, each hit a
`blocked:` sub-line) also takes `changed`: a fresh `feat-implementer` in
fix mode applies your instructions to those places and the lines that must
follow, then the shipper runs again with its checks, with no second code
review. Its failing checks go back once, then stop at the `8 ship fixes`
gate; a blocker in its report stops there at once, and its notes go in the
PR body as the review fixes' do. There, `changed` starts a new round,
`approved` ships as it is, `back to 8` gives the same instructions to a
fresh implementer, and an earlier `back to N` and `stop` work as anywhere.
A held ship takes `changed` the same way, with no scan hit to rewrite. Every
other block, a value found only in the branch's history included, takes no
`changed`. The rules, the
test paths and the listing: [The secret
scan](../../use/configure/secret-scan.md).

If main moved since the phase's base check and the shipper's rebase
conflicts, it aborts the rebase, pushes nothing and reports `PR: conflict`
with the conflicting files; it never resolves them itself. Main moving
while the shipper runs its checks reads the same: `publish` fetches main
again before it pushes and, when main is no longer the base `prepare`
rebased onto, pushes nothing and reports `PR: conflict` with `Conflicts:
none` (a retry that finds the branch already pushed opens the PR as
before). This narrows the race without removing it: a merge right after
the push still conflicts on GitHub, and `/feat rebase` handles it.
`/feat` (and `/fix` at its phase 5) then moves the run with
`feat-implementer` in rebase mode, as at any phase boundary (see
[When main moves](rebase.md)), and spawns the shipper a second
time, as the first. That move's Log line
is written after the second report, in the local state file only, and the
final message lists it. Before any push, in every mode, the shipper checks
the commits it would push: a `logistics-wip:` commit (a move's temporary
WIP commit) stops it with `PR: blocked` and `! WIP commit on <branch>;
nothing pushed`.

---
title: The workflow in detail
weight: 20
aliases: [/docs/workflow/]
---

# The workflow in detail

**For**: contributors. It answers how a run is built: its roles, phases, sizes, gates and agents.

| I want to | See |
|---|---|
| Follow `/feat` phase by phase | [Phase details](feat-phases.md) |
| Follow a bugfix through `/fix` | [/fix](fix.md) |
| See how `/tiny` makes a trivial change | [/tiny](tiny.md) |
| Learn what happens when main moves under a run | [When main moves](rebase.md) |
| Read or repair a run's state file | [The state file](state-file.md) |
| See when a run moves its issue on the board | [Board tracking](board-tracking.md) |
| Compare a change against what runs cost before | [Baseline](baseline.md) |

What runs at each phase, on which model, for which size, and where it stops
for you. The size tables here, and the `sizes.tsv` file `step.sh` reads
each spawn's model and effort from, are generated from
[`.apm/skills/feat/sizes.json`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/sizes.json)
by `mise run diagrams`; this page adds the explanations. Neither skill
holds a size table or a gate table: `step.sh` applies them.

## Roles

- **`/brief`**: phase 1, in its own context. Interviews you, proposes
  the size, writes the brief (or a capability map for huge ideas) and has
  `feat-brief-reviewer` read it fresh before you confirm it.
- **Coordinator**: the session running `/feat`, started from a clean
  context. It holds every gate and changes only `feat-state.md`, through
  the `state.sh` and `step.sh` scripts (never by hand); it never reads
  code, report files, runs checks or edits artifacts. Each phase boundary
  is one call to
  [`step.sh`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/scripts/step.sh),
  which checks the agents' reports, decides the gate, logs it, runs the
  base check and prints the next spawn with its model and effort; the
  coordinator writes the gate message and makes the spawn. An agent that
  closes a sequential boundary (the specifier, planner, tasker, each
  implementer, the shipper) runs that call itself, as its last step, and
  hands the output back in a block the coordinator acts on as its own.
  The coordinator calls `step.sh` itself at setup, after each reviewer
  batch, for each answer at a hard gate, after a move, when an agent's
  block slipped (missing or unreadable: the same call again, which
  re-prints a decision already made and logs nothing; a call made before
  its report was written is refused, `refused: report missing`, and the
  agent is spawned again once) and for the `done:`
  check after the shipper. Setup is two
  calls to
  [`preflight.sh`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/scripts/preflight.sh)
  around `EnterWorktree` (0 Setup). Every call it makes re-reads its whole
  context, so it stays thin on purpose.
- **Phase agents**: the `feat-*` subagents. Each does one job, can't talk to
  you, starts with no conversation history, and gets what it needs (paths,
  size, conventions, allowed hooks, rejected findings) in its prompt.
  Changes you ask for at a gate go back to the agent that owns the artifact.

## Phases at a glance

| # | Phase         | Runs in                                                                               | Skills used                                                        | Produces                                      | Gate                                                                                                                       |
| - | ------------- | ------------------------------------------------------------------------------------- | ------------------------------------------------------------------ | --------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| 1 | Brief         | `/brief` (your session), then `feat-brief-reviewer`                                   | `interview-me`                                                     | `specs/briefs/<name>.md`, or a capability map | **hard** (confirm the brief and the review's findings)                                                                     |
| 0 | Setup         | coordinator                                                                           | —                                                                  | conventions, hooks checked                    | hard only if a Spec Kit hook won't run (specify, plan, tasks, analyze) or would branch or commit |
| 2 | Specify       | `feat-specifier`                                                                      | `speckit-specify`                                                  | branch/worktree, `spec.md`, `feat-state.md`   | **hard** only on an open question or a blocker; else soft, and its summary opens the next gate                              |
| 3 | Plan          | `feat-planner`                                                                        | `speckit-plan`                                                     | `plan.md` and design docs                     | none by default (hard for large, opening with the spec summary after a soft phase 2)                                       |
| 4 | Design review | `feat-design-reviewer` ×1 (small) or ×3, then `feat-planner` writes accepted findings | `security-and-hardening` (cost and design checklists in the agent) | a paraphrase, findings D1… with recommendations | one gate with 3: hard only on a finding that needs you (`user`), a user-call assumption, a constitution violation, a blocker, a size increase, a paraphrase that contradicts the brief or an unchecked checklist item after a soft phase 2, else soft and the `apply` findings are applied (hard for large by default) |
| 5 | Tasks         | `feat-tasker`                                                                         | `speckit-tasks`, `speckit-analyze`                                 | `tasks.md`, analysis clean                    | hard on CRITICAL/HIGH, analyze not run, a size increase, an unanswered checklist item or tasks.md not matching the tasker's report (`story.sh`); for large by default         |
| 6 | Implement     | `feat-implementer` ×1 per user story, in turn                                         | `speckit-implement`                                                | the code, tasks ticked when their checks ran, a Not verified list | soft (hard per story for large by default; hard on a blocker, `blocks:`, a failed guard included; notes are counted and listed in the PR) |
| 7 | Code review   | `feat-code-reviewer` ×2 (small) or ×5, then `feat-implementer` applies the fixes         | `security-and-hardening`, `performance-optimization`               | findings B, S, P, C, R with recommendations; fixes applied | small/medium: **hard** on a decision (`user`), a security finding left unfixed or a finding with no leaning, else soft (a security `apply` is fixed and listed); large: **hard** by default |
| 8 | Ship          | `feat-shipper`                                                                        | —                                                                  | docs updated, commits, push, PR               | none                                                                                                                       |

**Hard gate**: Claude stops and waits for your answer. **Soft gate**: Claude
reports and continues, its one-line summary in the same turn as the next
spawn; anything surprising lets the coordinator turn it into a hard gate
(an override, logged). `step.sh` decides each gate of the table from the
agents' reports and the Log; the gates are the ones the column says,
unless `.logistics.yml` sets them ([Configuring the
gates](#configuring-the-gates)).
Every agent's report ends with a `Wrote:` list (its artifacts and the
files it wrote, or `none`). `step.sh` refuses any path that is not
absolute, is outside the worktree, or holds a quote, newline, tab, `$`,
backtick or `..` segment, then checks each path exists and that the
report's own path and artifact path are on the list. A failure fails the
phase: a hard gate that shows the reason, with no automatic retry ("back to
N" reruns it). A report that does not parse (a field outside its fixed
values, a wrapped list item) gets one reformat turn: the same agent writes
it again in its format, changing nothing else, told the line, its field
and what is wrong with it in fixed words (an item under `none`, a count
that is not a bare integer), never the line's text; a second slip is a
hard gate naming the line. In a reviewer batch the groups are
independent: a group whose report is missing is spawned again once,
fresh, alongside the other reports' reformat turns, so one lost report
costs one lens, not the batch; a second miss of that group, or any other
failed check in the call, is the hard gate.

**Report files.** Before each spawn, `step.sh` gets the agent a path from
`state.sh report-path`, `<artifact dir>/reports/<key>.md` (`3-test-2.md` on
a rerun; a report file is never overwritten). The agent writes its full
report there, one field per line with fixed values where `step.sh` reads
them, lists the path on `Wrote:`, and hands back a digest: what the gate
message needs beside `step.sh`'s output (each agent file lists its
fields). The coordinator never reads a report file. `reports/` holds a
`.gitignore` with `*`, so it is never committed. The code and design
reviewers may write their report file and nothing else: `step.sh` takes a
`state.sh snapshot` before each batch of reviewers and runs `state.sh
unchanged` after it, so any other change to the worktree is a hard gate
that lists the paths that changed. Between the two, `state.sh put-back`
restores or removes the files that tools rewrite by themselves
(`go.work.sum` unless the run's list says otherwise) and that were clean at
the snapshot, one Log line each, so they stop nothing. It removes one only
when the snapshot saw no such file on disk, ignored or not. The state file is
left out: the
coordinator logs to it while the reviewers run. An agent given no report path
(`/tiny`'s reviewer, `/brief`'s) reports in full and writes nothing.

After a soft phase 2, the next gate (3/4, or 3 when gate 3 stops: on large
by default) opens with the spec summary.

From phase 3 on, `step.sh` starts each phase with the base check (see
[When main moves](rebase.md)): silent when main has not moved; a
move is listed at the next gate, or stops there when it needs your call.

### A small run, call by call

The coordinator's own `step.sh` calls on a small feature, main not moving:

- **Setup**: one call, chained with `preflight.sh feat worktree` and
  `state.sh init`; it prints the specifier's spawn.
- **Specifier, planner**: none. Each runs its boundary's call and hands
  back the next spawn (a hard phase 2 adds one answer call).
- **Design review batch**: one call when the reviewers have reported.
- **Its gate**: one answer call when it is hard; none when soft.
- **Tasker, each story**: none; the last story's block prints the code
  reviewers' spawns.
- **Code review batch**: one call (plus one for 7e on medium); a hard
  gate adds one answer call.
- **Review fixes, shipper**: none.
- **`done:`**: one check call, the shipper's boundary words again; it
  re-prints `done: PR #N`, which gives the final message.

So a small run with one hard gate costs the coordinator five `step.sh`
calls: setup, two batches, one answer and the `done:` check. A Log line it
would write meanwhile (a flag, a brief left in place) rides on the next of
those calls.

## Size × phase matrix

![Grid of phases by size, coloured by model: Opus plans at every size and runs most of a large feature, Sonnet most of a small one, Haiku ships. Split cells are reviewers running in parallel (O = Opus, S = Sonnet).](/docs/img/models.svg)

Opus where judgment decides, Sonnet for the routine work, Haiku to ship
(unless `humanize: on`, which moves shipping to Sonnet). A
split cell is a phase whose reviewers run in parallel, one per group of
lenses (O = Opus, S = Sonnet). The picture is drawn from
`.apm/skills/feat/sizes.json` by `mise run diagrams`.

Each cell: model · effort, printed by `step.sh` in every spawn block (from
`sizes.tsv`) and passed by `/feat` on the spawn.

<!-- sizes-start feat-matrix -->

| #  | Phase                        | Agent                  | small           | medium          | large           | huge                         |
| -- | ---------------------------- | ---------------------- | --------------- | --------------- | --------------- | ---------------------------- |
| 1  | Brief                        | your session           | session         | session         | session         | session, plus capability map |
| 1  | Brief review (`/brief`)      | `feat-brief-reviewer`  | sonnet · medium | sonnet · medium | opus · medium   | first capability's size      |
| 2  | Specify                      | `feat-specifier`       | sonnet · medium | sonnet · medium | opus · high     | —                            |
| 3  | Plan                         | `feat-planner`         | opus · high     | opus · high     | opus · xhigh    | —                            |
| 4a | Security design              | `feat-design-reviewer` | sonnet · medium | opus · medium   | opus · high     | —                            |
| 4b | Cost design                  | `feat-design-reviewer` | sonnet · medium | sonnet · medium | opus · medium   | —                            |
| 4c | Clarity and fit              | `feat-design-reviewer` | sonnet · medium | sonnet · high   | opus · medium   | —                            |
| 5  | Tasks                        | `feat-tasker`          | sonnet · medium | sonnet · medium | opus · high     | —                            |
| 6  | Implement                    | `feat-implementer`     | sonnet · medium | opus · medium   | opus · high     | —                            |
| 7a | Correctness, spec, standards | `feat-code-reviewer`   | sonnet · medium | opus · medium   | opus · medium   | —                            |
| 7b | Security                     | `feat-code-reviewer`   | sonnet · medium | opus · medium   | opus · high     | —                            |
| 7c | Performance                  | `feat-code-reviewer`   | sonnet · medium | sonnet · medium | opus · medium   | —                            |
| 7d | Over-engineering             | `feat-code-reviewer`   | sonnet · medium | sonnet · medium | sonnet · medium | —                            |
| 7e | Readability                  | `feat-code-reviewer`   | sonnet · medium | sonnet · medium | sonnet · medium | —                            |
| 7f | Prose, humanize on           | `feat-code-reviewer`   | sonnet · medium | sonnet · medium | sonnet · medium | —                            |
| 8  | Ship                         | `feat-shipper`         | haiku · medium  | haiku · medium  | haiku · medium  | —                            |
| 8  | Ship, humanize on            | `feat-shipper`         | sonnet · medium | sonnet · medium | sonnet · medium | —                            |

<!-- sizes-end feat-matrix -->

Phase 6 runs one implementer per user story, in turn.

**Phase 4 reviewers.** small: one reviewer, lenses 4a+4b+4c. medium and
large: one reviewer per lens, in parallel.

**Phase 7 reviewers.** small: two reviewers, lenses 7a+7b and 7c+7d+7e. medium and large: one reviewer per lens, 7a–7d in parallel, then 7e
with 7d's cuts. A group runs on the strongest model and effort among its lenses.
With `humanize: on`, lens 7f (Prose) joins 7e's reviewer: small 7a+7b and
7c+7d+7e+7f, medium and large 7e+7f after 7d's cuts (the `humanize`
variant in `sizes.json`'s `groups`); the shipper then runs on sonnet ·
medium.
Applying the review fixes and moving onto a new main use the phase 6 row.
The groups are `sizes.json`'s `groups`, carried into `sizes.tsv` with
their precomputed model and effort.

A huge idea never reaches `/feat` as one unit: each capability of its map
gets its own brief and size column.

### How the sizes differ beyond model and effort

|                      | small                                                                                        | medium                                           | large                                                       | huge                                       |
| -------------------- | -------------------------------------------------------------------------------------------- | ------------------------------------------------ | ----------------------------------------------------------- | ------------------------------------------ |
| **When**             | up to ~30 tasks; no new service, permissions, network exposure or dependency; docs-only work | ~31–60 tasks, or a small one adding any of those | more than ~60 tasks                                         | capabilities that could ship independently |
| **Hard gates**       | brief, 7 (+2 on a question, +3/4 on a finding or checklist item, +5 on CRITICAL/HIGH or a task mismatch, +7 on a finding that needs you) | brief, 7 (+2, +3/4, +5 and +7 as for small)    | brief, 3, 4, 5, each story in 6, 7 (+2 on a question); by default, see [Configuring the gates](#configuring-the-gates) | the map                                    |
| **Design reviewers** | 1                                                                                            | 3                                                | 3                                                           | per capability                             |
| **Code reviewers**   | 2                                                                                            | 5                                                | 5                                                           | per capability                             |
| **PRs**              | 1                                                                                            | 1                                                | 1                                                           | 1 per capability                           |
| **Extra review**     | —                                                                                            | —                                                | `/code-review ultra` suggested before merge (you launch it) | per capability                             |

### Why these choices

- **Plan is on Opus even for small.** Plan quality decides everything after
  it, and it is one agent run.
- **Effort before model.** Raising effort on the same model costs less than
  a bigger model, and pays off most in planning and review.
- **One implementer per story at every size.** Each starts fresh instead of
  carrying the earlier stories' reads; stories run one after the other
  because nothing is committed before phase 8.
- **One design reviewer and two code reviewers for small.** Each agent
  start costs ~36k tokens before any work; a small design doesn't need
  three separate contexts, nor a small diff five. Lens 4c stays a fresh
  reader either way: no design reviewer gets the planner's report.
- **A fresh reader on every brief.** One cheap spawn before anything is
  built; a wrong premise found in phase 4 has already cost a spec, a plan
  and the design reviews.
- **Ship on Haiku.** Commits, push and a PR body from the state file need
  little reasoning; it used to run at the coordinator's full context.
  Unless `humanize: on`, which moves shipping to Sonnet: rewriting its
  own prose with the prose rules needs more than Haiku.
- **Huge is a scoping problem.** One spec with a dozen capabilities gives a
  shallow review and a PR nobody can read.

## Configuring the gates

The size picks the gates by default; a repository can change that with a
`gates:` section in `.logistics.yml` at its root, beside a `tracker:`
section or without one (the file with only `gates:` turns no board
tracking on). Phases are keyed by name under `feat:` or `fix:`, each a
mapping of reasons, on the lines below it or on one flow line:

```yaml
gates:
  feat:
    plan:
      size: hard                     # every size: always stop after the plan
    implement:
      size: { large: soft }          # large only: no stop between stories
      design-note: { large: hard }   # large only: stop after a story with notes
    design-review: { size: { small: hard, large: soft } }  # medium stays auto
    code-review:
      prose: soft                    # prose decisions taken as they lean
      disagree: hard
  fix:
    assess:
      size: { medium: "hard" }       # a medium bug stops too
      behaviour-change: soft
```

- **Reasons.** `size` (every phase) is "this run is this size"; at
  `/feat`'s `implement`, `design-note` is "this story has a note"; at
  `/fix`'s `assess`, `remediations`, `behaviour-change`, `question` and
  `assumptions` are what the assessment holds ([matches and
  defaults](../../use/configure/gates.md#assessment-reasons-at-assess)); at
  `/fix`'s `test`, `cant-run-here` and `needs-approval` are two of the three
  kinds of gap a test leaves ([matches and
  defaults](../../use/configure/gates.md#test-reasons-at-test)); at
  `code-review` the finding reasons also apply: the sections `bugs`,
  `spec`, `standards`, `security`, `performance`, `cuts`, `readability`,
  `prose`, and the whys `disagree`, `bug-skip`, `judgement` and (`/feat`
  only) `criterion`.
- **Values.** Each reason takes `auto` (the default), `soft`, `hard`, or a
  one-line mapping `{ <size>: <value>, … }` naming some of `small`,
  `medium`, `large` (a size it doesn't name stays `auto`). `size: soft`:
  the size no longer makes the gate stop, every other reason still does;
  `size: hard`: it stops even when nothing else would, with the reason
  `gates: hard`. `design-note: hard`: it stops after each story that has a
  note, with the reason `US<n>: design-note: hard`; `soft` changes nothing.
  An assessment or test key written `hard` stops with its own reason too,
  `<key>: hard`; `question: soft` takes each recommended answer, and
  `needs-approval: soft` goes on with the check not done, its command never
  run.
- **Phase names.** `/feat`: `specify`, `plan`, `design-review`, `tasks`,
  `implement`, `code-review` (2–7); `/fix`: `assess`, `fix`, `test`,
  `code-review` (1–4). Ship is never settable, and no setting removes a
  safety reason (the last column below). Comments and quoted values are
  fine; a phase number, a value on a phase, a finding reason outside
  `code-review`, `design-note` outside `/feat`'s `implement`, an assessment
  key outside `/fix`'s `assess`, a test key outside its `test` or anything
  else is refused at setup with
  its line and the replacement (`tracker: error: .logistics.yml line <n>:
  <why>`), before anything runs.

Each `size` reason takes one value for every size or a value per size;
each cell below applies only to runs of that size.

| Gate | Default small · medium · large | `size: soft` changes | `size: hard` changes | Always hard |
|---|---|---|---|---|
| `feat` `specify` | soft · soft · soft | nothing (no size reason) | stops after the spec | open markers, blocker, size remark, no spec |
| `feat` `plan` | none (merged with 4) · none · **hard** `large` | large: no gate 3, merged with 4 like small; its reasons are checked at gate 4. Small, medium: nothing | small, medium: the large gate 3, reason `gates: hard`; large: reasons `large; gates: hard`. Gate 4 then skips what gate 3 approved | when gate 3 stops: assumption needs you, constitution, blocker, checklist item (with no gate 3, these are checked at gate 4) |
| `feat` `design-review` | soft* · soft* · **hard** `large` | large: soft*. Small, medium: nothing | stops | `rec: user`, assumption needs you, constitution, blocker, size increase, paraphrase contradicts, checklist item, fact missing |
| `feat` `tasks` | soft* · soft* · **hard** `large` | large: soft*. Small, medium: nothing | stops | CRITICAL/HIGH, analyze not run, `story.sh` mismatch, unanswered checklist, size increase, fact missing |
| `feat` `implement` (per story) | soft* · soft* · **hard** `large` after each story | large: no stop between stories. Small, medium: nothing | stops after each story | Not verified line missing, checks fail after retry, a blocker (`design problem`; `guard failed` for a failed guard with TDD on), known red (once per check and base). A note stops only under `design-note: hard` |
| `feat` `code-review` | soft* · soft* · **hard** `large` | large: soft* (takes each finding's leaning). Small, medium: nothing | stops (after 7e on medium and large) | a security finding left unfixed, a finding with no leaning, empty diff; by default (finding reasons can change it): a decision (`user`, reviewers disagree, a high-confidence bug skipped, criterion not met). A security `apply` is fixed and listed, no stop |
| `feat` ship | not settable | — | — | ship blocked (`changed` rewrites the files when the secret scan stopped on one); after that rewrite, a blocker (`design problem`), checks fail after retry, Not verified line missing, known red; ship held (`changed` has the check fixed): a check fails, known red (once per check and base) |
| `fix` `assess` (by proposed size) | soft* · soft* · **hard** `proposed size` | large: soft*. Small, medium: nothing | stops | untrusted author, needs approval, security risk area, a reproduction test kept for a security bug, issue to create, needs reproduction, several bugs, confidence, reproduction, a question with no recommended answer, no remediation or none recommended, sections, slug; by default (assessment reasons can change it): open questions, public behaviour change |
| `fix` `fix` | soft* · soft* · soft* | nothing | stops after the fix | `scope:` deviations (size increase), check fails, known red (once per check and base), status, Not verified line missing |
| `fix` `test` | soft* · soft* · soft* | nothing | stops once per test report (verified, or before the one retry) | a new `regression:` gap, a failed check, failed after retry, unaccounted items, a check fails whatever the verdict, known red (once per check and base); by default (test reasons can change it): a new `needs approval:` gap. A `can't run here:` gap stops only under `cant-run-here: hard`, and an accepted gap is not judged again |
| `fix` `code-review` | soft* · soft* · **hard** `large` | large: soft*. Small, medium: nothing | stops | security risk area, a security finding left unfixed, a finding with no leaning; by default (finding reasons can change it): a decision, listed even on large |
| `fix` ship | not settable | — | — | ship blocked (`changed` rewrites the files when the secret scan stopped on one, then phase 3 runs again); after that rewrite, a blocker (`design problem`), known red; ship held (`changed` has the check fixed, then phase 3 runs again): a check fails, known red (once per check and base) |

\* soft only when nothing in the last column applies. On every gate, a
failed report check, an unparsable report or files changed outside the
reports also make it hard.

The cell that applies is the run's size at the time of the gate (after
`size <s>`, the new size's); at `/fix` 1, the assessment's proposed size.

- **Setup reads it once.** Setup reads the `gates:` section of
  `origin/<default>`'s `.logistics.yml` with the hooks, so a setting takes
  effect once it is pushed, and shows the gates in force in one line,
  `Gates in force (from origin/<default>:.logistics.yml): <value>` (no
  line when nothing is set).
- **Fixed for the run.** The value goes into the state file's `Gates:`
  field when the run starts, and `step.sh` reads it there at every gate:
  an edit of `.logistics.yml` changes the next run, never one in progress
  (`resume` included).
- **In the Log.** A gate that stops because of `hard` names `gates: hard`
  among its reasons (`US<n>: gates: hard` after a story); a gate that
  `soft` let pass when its size would have stopped it ends its line with
  `; gates: soft` (a size's mark only: `question: soft` or
  `behaviour-change: soft` adds none). Notes that passed, and what a passed
  assessment decided, get a `- [x] <N> notes — <source>: <n>` entry, those
  a gate showed a `note shown:` sub-line ([The state file](state-file.md)).

**Blockers and notes.** In a story's, the review fixes' and the ship fixes' report, each
`Design problems:` item starts with `blocks:` or `note:`; anything else
gets the reformat turn. A blocker stops the run at once, in `/feat` and
`/fix`, failing checks included, with no retry first and whatever `gates:`
says: `US<n>: design problem` after a story, `design problem` after the
review or ship fixes. A note adds no reason (but `design-note: hard`'s, after a
story); the PR body lists each one no gate showed, once, under **Decided
without asking**.

**Finding reasons at code review.** A finding is plain (`apply`, `skip`)
or a decision with a why; each leans `apply` or `skip`. A key written
`hard` stops on what it matches (a section key every finding of its
section, a why key its decisions), with the reason `<key>: hard (<ids>)`;
else a key written `soft` takes a decision's leaning with no stop (a
section key covers its section's decisions only, a why key that why in
any section); else a decision stops (`<ids> need you`) and a plain finding
doesn't. Written `hard` beats written `soft`. A security finding left
unfixed and a finding with no leaning always stop (`<ids> need their own
answer`), and so does a security fix taken with no stop that the review
fixes revert. On `/feat` the finding reasons aren't listed while the size
reason holds; `/fix` always lists them. Each decision taken without the
user gets a `decided:` sub-line under the soft code review line (id,
section, why, fixed or left, the reviewer's why; a security one only id,
file and title), and the PR body lists them under **Decided without
asking**. The notation in full: [Configuring the
gates](../../use/configure/gates.md).

The rules behind each row, and the `tests/step` cases that pin them, are in
the [contract](https://github.com/pdemagny/logistics/blob/main/specs/configurable-gates/contracts/gates.md).

The same file takes one more setting, a top-level `humanize: on` line.
Read and fixed for the run the same way, it adds lens 7f (Prose) to
`/feat` phase 7 and reviewer 4e to `/fix` phase 4, moves shipping to
Sonnet, and has the shipper and `/tiny` pass their own prose through the
logistics' own prose rules; it changes no gate. What it changes, what it
never touches and its cost:
[Humanizing the prose](../../use/configure/humanize-the-prose.md).

A `tdd:` block (`enabled`, `command`) is read and fixed the same way. On,
it hands the TDD rules by path to the tasker, the implementer, the bug
assessor and lens 7a, so each new test is written and seen failing before
its code; it adds no gate, agent or size row, and only its `not run` red
runs show as Not verified items:
[Writing tests first](../../use/configure/write-tests-first.md).

A `secret-scan:` section (`test-paths`) is read and fixed the same way. It
adds places where the secret scan accepts fake values and changes no gate,
agent or size row: [The secret scan](../../use/configure/secret-scan.md).

A `review:` `tool-rewrites:` list is read and fixed the same way. Setup shows
it only when the file sets it, and it goes into the state file's `Tool
rewrites:` field; without the field the list is `[go.work.sum]`. It changes
which files a review's boundary puts back (above), and no gate, agent or
size row:
[Files your tools rewrite](../../use/configure/tool-rewrites.md).

A top-level `move: ship` line is read and fixed the same way, into the state
file's `Move:` field. The base check then logs a main that moved instead of
moving onto it; no gate, agent or size row changes:
[Moving onto a new main](../../use/configure/moves.md).

## /fix size matrix

Each cell: model · effort, printed by `step.sh` in every spawn block and
passed by `/fix` on the spawn. The size is set
at the assess gate, so phase 1 is the same in every column.

<!-- sizes-start fix-matrix -->

| #  | Phase                                  | Agent                | small           | medium          | large           |
| -- | -------------------------------------- | -------------------- | --------------- | --------------- | --------------- |
| 1  | Assess                                 | `feat-bug-assessor`  | opus · medium   | opus · medium   | opus · medium   |
| 2  | Fix                                    | `feat-implementer`   | sonnet · medium | opus · medium   | opus · high     |
| 3  | Test                                   | `feat-bug-assessor`  | sonnet · medium | sonnet · high   | opus · medium   |
| 4a | Correctness, spec, standards (lens 7a) | `feat-code-reviewer` | sonnet · medium | opus · medium   | opus · medium   |
| 4b | Security (lens 7b)                     | `feat-code-reviewer` | sonnet · medium | opus · medium   | opus · high     |
| 4c | Performance (lens 7c)                  | `feat-code-reviewer` | sonnet · medium | sonnet · medium | opus · medium   |
| 4d | Over-engineering (lens 7d)             | `feat-code-reviewer` | sonnet · medium | sonnet · medium | sonnet · medium |
| 4e | Prose (lens 7f), humanize on           | `feat-code-reviewer` | sonnet · medium | sonnet · medium | sonnet · medium |
| 5  | Ship                                   | `feat-shipper`       | haiku · medium  | haiku · medium  | haiku · medium  |
| 5  | Ship, humanize on                      | `feat-shipper`       | sonnet · medium | sonnet · medium | sonnet · medium |

<!-- sizes-end fix-matrix -->

**Phase 4 reviewers.** small: one reviewer, lenses 7a+7b+7d. medium: one
reviewer, 7a+7b (7a+7b+7c for a performance bug). large: 7a and 7b in
parallel, plus 7c for a performance bug. A group runs on the strongest
model and effort among its lenses. These groups are now in `sizes.json`'s
`fix.groups` (the `performance` set for a performance bug), carried into
`sizes.tsv`. With `humanize: on`, 4e (lens 7f) joins the one reviewer at
small and runs as a reviewer of its own at medium and large, for a
performance bug or not (the `humanize` and `performance+humanize` sets). The spec pass reads assessment.md and fix.md, as a bug has no
spec.md. Applying the review fixes and moving onto a new main use the
phase 2 row.

## Agents

<!-- sizes-start agents-table -->

| Agent                  | Phase(s)                                                                       | small size                                     | Denied tools                                                     | Loads                                              | Writes                                               |
| ---------------------- | ------------------------------------------------------------------------------ | ---------------------------------------------- | ---------------------------------------------------------------- | -------------------------------------------------- | ---------------------------------------------------- |
| `feat-brief-reviewer`  | 1                                                                              | sonnet · medium                                | Edit, Write, NotebookEdit, Agent, Artifact, EnterWorktree, Skill | —                                                  | nothing                                              |
| `feat-bug-assessor`    | `/fix` 1 (assess mode), 3 (test mode)                                          | opus · medium (assess), sonnet · medium (test) | Edit, NotebookEdit, Agent, Artifact, EnterWorktree, Skill        | `speckit-bug-assess`, `speckit-bug-test`           | assessment.md, test.md                               |
| `feat-specifier`       | 2                                                                              | sonnet · medium                                | NotebookEdit, Agent, Artifact, EnterWorktree, Skill              | `speckit-specify`                                  | spec.md                                              |
| `feat-planner`         | 3, 4 (amend)                                                                   | opus · high                                    | NotebookEdit, Agent, Artifact, EnterWorktree, Skill              | `speckit-plan`                                     | plan.md, design docs; accepted findings into spec.md |
| `feat-design-reviewer` | 4                                                                              | sonnet · medium                                | Edit, Write, NotebookEdit, Agent, Artifact, EnterWorktree, Skill | per lens, on demand                                | nothing                                              |
| `feat-tasker`          | 5                                                                              | sonnet · medium                                | NotebookEdit, Agent, Artifact, EnterWorktree, Skill              | `speckit-tasks`, `speckit-analyze`                 | tasks.md, small artifact fixes                       |
| `feat-implementer`     | 6, 7 (fix mode), any boundary (rebase mode); `/fix` 2 (bug mode), 4 (fix mode) | sonnet · medium                                | Agent, Artifact, EnterWorktree, Skill                            | `speckit-implement`; `speckit-bug-fix` in bug mode | code, tasks.md; fix.md in bug mode                   |
| `feat-code-reviewer`   | 7                                                                              | sonnet · medium                                | Edit, Write, NotebookEdit, Agent, Artifact, EnterWorktree, Skill | per lens, on demand                                | nothing                                              |
| `feat-shipper`         | 8; `/fix` 5 (fix mode); `rebase` (rebase mode)                                 | haiku · medium                                 | NotebookEdit, Agent, Artifact, EnterWorktree, Skill              | —                                                  | docs, commits, PR                                    |

<!-- sizes-end agents-table -->

`feat-code-reviewer` also runs `/fix`'s phase 4, unchanged, with lenses
7a–7d only, and `/tiny`'s fresh review with lens 7a. Agent files carry no model or effort: `/feat` and `/fix` pass
both on every spawn, as `step.sh` prints them from `sizes.tsv` (`/brief` for
`feat-brief-reviewer`). Tool limits are deny lists (`disallowedTools`) rather
than allow lists, so a new tool is available to an agent unless denied. Every agent denies `Artifact`, `EnterWorktree` and `Skill` (`mise run lint` checks it): the agents that use a skill read its `SKILL.md` at the path the coordinator passes (setup resolves it and stops when it can't), so no skills listing is loaded into their context. The saving from these denials depends on your setup (which tools and skills your Claude Code loads, and whether the run is interactive, background or headless). The implementer and the shipper also deny `Monitor`: a long check runs as a Bash call, in the foreground or in the background with one exit notification, so no watcher re-wakes an agent after its report. No agent but the shipper commits (the implementer's rebase mode makes
one temporary WIP commit, undone before it reports and never pushed), and
no agent spawns further agents.
Every report ends with `Wrote:`, absolute paths: the specifier, planner and
tasker always list their artifact (spec.md, plan.md, tasks.md) plus every
file they created or changed in that spawn; the implementer lists the
files it created plus its artifacts (never files it only modified or
deleted); the code and design reviewers list only their report file. Each
agent given a report path lists it too (the shipper under the numbered
dir); with none, the reviewers say `none`. The coordinator checks them on
disk before accepting the report.

---
title: Configuring the gates
weight: 20
---

# Configuring the gates

**For**: anyone who wants a run to stop more, or less, for them. It answers how to set where `/feat` and `/fix` stop, per project, per size and, at code review, per kind of finding.

By default a run's size decides where `/feat` and `/fix` stop for you (a
large feature stops after the plan, the design review, the tasks, each
story and the code review), and code review stops on a decision it can't
make. A `gates:` section in `.logistics.yml` at the repo root, with or
without `tracker:`, changes that per phase, for every size or per size,
and, after `/fix`'s assessment, after its test and at code review, per
reason that would stop the run.

```yaml
gates:
  feat:
    plan:
      size: hard                          # always stop after the plan
    implement:
      size: { large: soft }               # no stop between stories on large
    code-review:
      prose: soft                         # prose decisions taken as they lean
      readability: soft
      bugs: { small: soft, medium: soft, large: hard }
      disagree: hard                      # reviewers who disagree always stop
  fix:
    assess:
      size: { medium: hard }              # stop on a medium bug too
      question: { small: soft }           # small: take the recommended answers
    test:
      cant-run-here: { large: hard }      # large: stop on a check that can't run here
    code-review: { prose: soft }          # the same, on one line
```

## The notation

- Phases are keyed by their heading's name, never by number.
- A phase takes no value of its own: it is a mapping of **reasons**, each
  `soft`, `hard` or `auto` (the default), or a per-size mapping (`{ small:
  soft, large: hard }`; a size left out is `auto`). Every reason means the
  same thing: does it stop the run at this gate.
- A phase's reasons go on the lines below it, or on one flow line:
  `code-review: { size: hard, prose: soft }`, `implement: { size: { large:
  soft } }`. Not both on one phase.
- Comments and quoted values are fine; anything else is refused with its
  line (see [Refusals](#refusals)), and the run stops before it starts.

| `/feat` phase | Gate after | Reasons |
|---|---|---|
| `specify` | the spec | `size` |
| `plan` | the plan | `size` |
| `design-review` | the design review | `size` |
| `tasks` | the tasks | `size` |
| `implement` | each story | `size`, `design-note` |
| `code-review` | the code review | `size` and the finding reasons below |

| `/fix` phase | Gate after | Reasons |
|---|---|---|
| `assess` | the assessment | `size`, `remediations`, `behaviour-change`, `question`, `assumptions` |
| `fix` | the fix | `size` |
| `test` | the test | `size`, `cant-run-here`, `needs-approval` |
| `code-review` | the code review | `size` and the finding reasons below but `criterion` |

Ship is no phase of the notation: it always asks.

### `size`

`size` is the reason "this run is this size". `size: hard` stops the run
at this phase for every size (or the sizes its mapping names); `size:
soft` lifts the stop the size adds there. It never lifts a safety stop: a
finding that needs you, a failed check or an unparsable report still
stops.

### `design-note` at `implement`

A story's implementer labels each problem it met in the spec or the plan:

- `note:` the plan was wrong or incomplete, it found a way within the spec
  and the checks pass;
- `blocks:` the work can't be finished as specified, or finishing it would
  change what the spec or your answers decided.

By default (`soft`, and `auto` is the same) notes never stop the run: each
story's line counts them, the state file lists them and the PR body lists
the ones no gate showed under **Decided without asking**. To see them at a
gate instead, after each story that has one:

```yaml
gates:
  feat:
    implement:
      design-note: hard            # or for some sizes: { large: hard }
```

The gate's reason is `US<n>: design-note: hard`. A note from an attempt
whose checks failed counts after its automatic retry. The key covers
stories only: notes from the review or ship fixes never stop the run, and `/fix`
has no such key.

### Assessment reasons at `assess`

`/fix` stops after the assessment when there is something for you to
decide. These keys set what counts; a value per size uses the size the
assessment proposes:

| Key | Matches | Default |
|---|---|---|
| `size` | the proposed size | small and medium `soft`, large `hard` |
| `remediations` | more than one way to fix it, one of them recommended | `soft` |
| `behaviour-change` | a change in public behaviour, even one the report asks for | `hard` |
| `question` | an open question; `soft` takes its recommended answer | `hard` |
| `assumptions` | at least one choice made without asking you ([what an assumption is](../run/fix-a-bug.md#questions-and-assumptions)) | `soft` |

A key written `hard` stops the run with its own reason (`assumptions:
hard`), and the gate shows what it matched. A medium size does not stop the
run by default; to stop there:

```yaml
gates:
  fix:
    assess:
      size: { medium: hard }
```

With `question: soft` or `behaviour-change: soft`, you first see the answer
taken or the change in the PR body, under **Decided without asking**. A
question with no recommended answer still stops.

Set one of the four new keys (all but `size`) only once every installed
logistics that runs on the repo knows it: an older version refuses the
whole `.logistics.yml`.

### Test reasons at `test`

What `/fix`'s test could not confirm is a list of gaps, each of one kind
([the three kinds](../run/fix-a-bug.md#what-the-test-could-not-check)). These
keys set which kinds stop the run:

| Key | Matches | Default |
|---|---|---|
| `size` | this run's size | `soft`; `hard` stops on every test, a verified one included |
| `cant-run-here` | a check that nothing you could approve or start would let run on this machine | `soft` |
| `needs-approval` | a check that could run here once you approve a command or start something | `hard` |

A key written `hard` stops the run with its own reason
(`cant-run-here: hard`). A gap you accepted with `ship with partial` is not
asked about again, whatever these keys say; only `size: hard` still stops.

```yaml
gates:
  fix:
    test:
      cant-run-here: hard                 # ask even when nothing can be done here
      needs-approval: { small: soft }     # small: go on with the check not done
```

`needs-approval: soft` never runs the command: the run goes on with the
check not done, and the PR lists it under **Not verified**.

Set `cant-run-here` or `needs-approval` only once every installed logistics
that runs on the repo knows it: an older version refuses the whole
`.logistics.yml`.

### Finding reasons at `code-review`

A finding is **plain** (`apply` or `skip`) or a **decision**, which has a
why. Each one leans `apply` or `skip`.

| Key | Matches |
|---|---|
| `bugs`, `spec`, `standards`, `security`, `performance`, `cuts`, `readability`, `prose` | findings of that section of the review |
| `disagree` | two reviewers disagree on one spot (apply wins over skip; between two fixes, the earlier lens's) |
| `bug-skip` | a high-confidence bug the reviewer would skip (its skip is kept) |
| `judgement` | the reviewer wrote `user apply` or `user skip`: a call it left to you |
| `criterion` | `/feat` only: an acceptance criterion not met (sent to the implementer as a fix) |

## How a finding resolves

1. Any matching key you **wrote** as `hard` stops the run. A section key's
   `hard` matches every finding of that section, decision or not
   (`security: hard` stops on every security finding).
2. Else any matching key written as `soft` takes the finding's leaning,
   with no stop, and logs it. A section key's `soft` covers that section's
   **decisions** only (its plain findings never stopped): `prose: soft`
   does not hide prose findings. A why key's `soft` covers that why in any
   section.
3. Else the default: a decision stops, a plain finding doesn't (a security
   finding with `apply` is fixed and listed in the PR).

Written `hard` beats written `soft`, so no `soft` silences what you marked
`hard`. A reviewer marks a cut that deletes a test, a check or a file
`user apply` or `user skip`, never plain `apply`: so `cuts: soft` and
`judgement: soft` also let such a deletion through on its leaning, logged
in the PR but with no stop.

On `/feat`, while the size reason holds (a large run, `size: hard`), the
gate stops anyway and lists no finding reason: a finding key shows on a
large `/feat` run only beside `size: { large: soft }`. `/fix` always lists
them.

Each decision taken without you is logged as a `decided:` line under the
code review's Log line and listed in the PR body under **Decided without
asking**: what was done (fixed or left) and why, so the PR's reviewer can
disagree there. A security item shows only its id, file and title.

### Never configurable

No key reaches these. After `/fix`'s assessment, each always stops:

- several bugs in one report;
- a confidence that isn't high;
- a bug not reproduced, not reproducible here, or needing reproduction;
- a security risk, or a reproduction test kept for a security bug;
- a report from someone who is not an owner, member or collaborator, or
  whose author is unknown;
- a command that needs your approval, an issue to create;
- a question with no recommended answer;
- no way to fix it, or none recommended;
- an assessment with a section missing or for another bug.

After `/fix`'s test, each always stops:

- something that worked before and that the fix broke or made worse (until
  you accept it with `ship with partial`);
- a failed check: a test that failed goes back to the fix once by itself,
  then stops; a check that fails while the bug itself is fixed stops at
  once. A check already broken on main doesn't count once you accepted it
  (below);
- a check the fix could not run and that the test left out of its report.

At code review, each always stops and needs its own answer (`fix <id>` or
`leave <id>`):

- a security finding that would be left unfixed;
- a finding with no valid recommendation (it has no leaning to take);
- a security fix taken with no stop that the review fixes reverted (it
  stops them);
- an unparsable report, a failed check.

A check already broken on main always stops too, in `/feat` and `/fix`, once
per check and per main commit: see [When a check is already broken on
main](../run/answer-a-gate.md#when-a-check-is-already-broken-on-main).

A `blocks:` line, after a story, the review fixes or the ship fixes, always
stops too, whatever `design-note` says: see [When the implementer is
blocked](../run/answer-a-gate.md#when-the-implementer-is-blocked).

## Migrating from the numbered form

The old keys are refused with the exact replacement. A scalar or size
mapping moves under `size:`:

| Old (`/feat`) | New | Old (`/fix`) | New |
|---|---|---|---|
| `2: …` | `specify: { size: … }` | `1: …` | `assess: { size: … }` |
| `3: …` | `plan: { size: … }` | `2: …` | `fix: { size: … }` |
| `4: …` | `design-review: { size: … }` | `3: …` | `test: { size: … }` |
| `5: …` | `tasks: { size: … }` | `4: …` | `code-review: { size: … }` |
| `6: …` | `implement: { size: … }` | | |
| `7: …` | `code-review: { size: … }` | | |

`4` is the design review in `/feat` but the code review in `/fix`. For
example `feat: { 7: hard }` becomes `code-review: { size: hard }` and `6:
{ large: soft }` becomes `implement: { size: { large: soft } }`. Nothing
else in `.logistics.yml` changes.

## Refusals

Setup stops with `stop: origin/<default>:.logistics.yml line <n>:
<message>` on:

- a phase number (the message names the phase and the line to write);
- a value on a phase (`plan: hard`: write `plan: { size: hard }`);
- a flow line of sizes only (`{ large: soft }` on a phase: they go under
  `size:`);
- a finding reason outside `code-review` (`design-review` included);
- `design-note` anywhere but `/feat`'s `implement`;
- `remediations`, `behaviour-change`, `question` or `assumptions` anywhere
  but `/fix`'s `assess`;
- `cant-run-here` or `needs-approval` anywhere but `/fix`'s `test`;
- `criterion` under `fix`, an unknown phase, reason or value;
- a reason twice, a malformed or empty flow line, reasons both on a flow
  line and below it, bad indentation.

## Gates in force

Commit and push it: setup reads it from `origin/<default>`, shows the
gates in force by phase name (`Gates in force (from
origin/<default>:.logistics.yml): plan.size=hard
code-review.prose=soft …`), and the run keeps them to its end (an edit
takes effect on the next run).

On a repo you didn't write, check that line: the file can soften any
configurable reason, never one on the [never configurable](#never-configurable)
list.

What each setting changes, gate by gate: [Configuring the
gates](../../develop/workflow/_index.md#configuring-the-gates) in the
workflow details. What to answer when a gate stops: [Answering a
gate](../run/answer-a-gate.md).

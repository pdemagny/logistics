---
title: The state file
weight: 50
---

# The state file

**For**: contributors. It answers what the state file holds and how a run resumes from it.

`specs/<short-name>/feat-state.md` (`specs/<NNN>-<short-name>/` once the
shipper numbers it) is the memory of the run: branch,
worktree, size, current phase, conventions, allowed hooks, the issue if any, the brief, and a
log of every gate with what you accepted and rejected (and why) and every
performance attempt with its numbers, and each implementer's Not verified
list (the latest one per implementer counts). Every agent reads it; `/feat resume`
starts from it; the PR links to it. It's updated at each gate, only
through [`state.sh`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/scripts/state.sh):
`init` creates it, `set` changes one header field, `log` appends Log
lines, and fixed queries answer what `step.sh` and the shipper read from
the Log (the test cycle and retry, the shipped verdict, phase 2's mode on
resume, a refused base, the resume and rebase searches, the PR body's code
review part). `step.sh` writes the gate lines, `Current phase`, `Size`
and the moves; the coordinator writes only the setup line, an override,
the tracker's and the issue's lines. The agents' report files sit beside
it, in `reports/`, never committed.

The `Gates:` header field holds the gates the repository set
([Configuring the gates](_index.md#configuring-the-gates)), `none` when it set
nothing. `state.sh init` writes it once at setup and `set` refuses it, so
the run keeps the gates it started with; like `Size:`, it is trusted as
written: nothing guards it against an edit of the state file. A run
started before the field existed has none, and every gate is the size's.
Its tokens keep phase numbers, as `step.sh` reads them: `<skill>.<n>=<v>`
or `<skill>.<n>.<size>=<v>` for the size reason (`feat.3=hard`,
`feat.6.large=soft`), and, at code review only (`feat.7`, `fix.4`),
`<skill>.<n>.<reason>=<v>` or `<skill>.<n>.<reason>.<size>=<v>` for a
finding reason (`feat.7.prose=soft`, `feat.7.bugs.large=hard`;
`criterion` only on `feat.7`), in one canonical order. A story's
`design-note` reason is `feat.6.design-note=<v>` or
`feat.6.design-note.<size>=<v>`, after `feat.6`'s size tokens. `/fix`'s
assessment reasons are `fix.1.<key>=<v>` or `fix.1.<key>.<size>=<v>`, after
`fix.1`'s size tokens, `<key>` in the order `remediations`,
`behaviour-change`, `question`, `assumptions`. Its test reasons are
`fix.3.cant-run-here[.<size>]=<v>`, then `fix.3.needs-approval[.<size>]=<v>`,
after `fix.3`'s size tokens.

The `TDD:` header field holds the `tdd.command` of a repository that turned
TDD on ([Writing tests first](../../use/configure/write-tests-first.md)),
after `Gates:` and `Humanize:`. It is written only when TDD is on: no
line means off, so an older state file reads as off. Like `Gates:`,
`state.sh init` writes it once and `set` refuses it; `step.sh` reads it at
each boundary and adds the rules' path (`tdd rules:`) and the command
(`tdd command:`) to the tasker's, implementer's, bug assessor's and lens
7a reviewer's spawns. Every spawn of `/fix`'s bug implementer also gets
`security bug: yes | no` from the latest assess facts, with TDD on or off.

The `Test paths:` header field, after `TDD:`, holds the repository's
`secret-scan.test-paths`, joined with spaces, and is written only when set
([The secret scan](../../use/configure/secret-scan.md)). `state.sh init`
writes it once and `set` refuses it; `ship.sh` hands it to every scan of a
ship. A `rebase` ignores it and reads the default branch's list.

The `Tool rewrites:` header field holds the `review.tool-rewrites` list of a
repository that set one ([Files your tools
rewrite](../../use/configure/tool-rewrites.md)), after `TDD:`, as `[]` or
`[<path>, <path>]`. No line means the default, `[go.work.sum]`, so an older
state file reads as the default. `state.sh init` writes it once and `set`
refuses it, so the run keeps its list to its end; `state.sh put-back` reads it
at each review's boundary.

The `Move:` header field, last, is written only for a repository that set
`move: ship` ([Moving onto a new main](../../use/configure/moves.md)). No line
means `auto`, so an older state file reads as before. `state.sh init` writes
it once and `set` refuses it; `step.sh`'s base check reads it.

With TDD on, an implementer's who-line may carry one count sub-line,
`    - test first: passed first <p>, guard <g>`, written when either count
is above 0 (`<g>` is 0 outside a story). Those tests are not Not verified
items; the sub-line keeps their number so that `step.sh` can sum it, with
the `not run` items, into the shipper's `test-first:` key. An older Log's
`n/a → red runs → <n> tests passed first (…)` line is still counted.

Each gate line carries its tag, `[soft]` or `[hard]`, after the phase
name, and its sub-lines say what happened at it:

```markdown
- [x] 4 Design review [hard] — finding needs you: D2
    - D2 <spot> — <a few words> — rec: user (<why>)
    - answer: leave D2 (user: "behind the VPN")
    - outcome: picked D1; rejected D2 (user: "behind the VPN")
- [x] 5 Tasks [soft] — analyze ran, no CRITICAL/HIGH
```

- `answer:` is your answer, its kind first (`approved`, `changed`,
  `picked`, `back to N`, `stop`, …) and your words quoted;
- `outcome:` is what the answer led to, when it is more than the answer
  says (the findings picked and rejected, a size change);
- `override: hard — <reason>` is the coordinator turning a soft verdict
  into a hard gate, written just before the boundary call;
- `decided: <id> <Section> — <why> — <fixed | left> — <reviewer's why>`,
  under a soft code review line only, records a decision the repository's
  gates let through on its leaning (a security one reads `decided: <id>
  <file> — <title> — fixed`, with no why); the PR body lists them under
  **Decided without asking**, and the readers of finding sub-lines skip
  them.

The design notes of a story's, the review fixes' or the ship fixes' report
(its `note:` items) are logged by what became of them:

```markdown
- [x] 6 US1 — not verified: none
- [x] 6 notes — US1: 1
    - note: the plan names no empty state — an empty list prints none — the spec asks for a line
- [x] 6 US2 — not verified: none
- [x] 6 Implement [hard] — US2: design problem
    - note shown: the plan reads the file twice — it is read once — the two reads could differ
    - answer: changed (user: "keep one read")
```

- `- [x] <N> notes — <source>: <n>` (the source is `US<n>`, `review
  fixes` or `ship fixes`) follows the line of a report that went on, its automatic retry
  included, and lists the notes not logged yet for that source;
- `note shown:` is a note a gate showed, an overridden soft one included.
  The PR body lists every `note:` text with no `note shown:` line, once,
  whatever `back to` follows;
- a blocker's text is never logged: the gate line holds only its reason;
- on a `/fix` security bug the texts are left out: `- [x] 4 notes — review
  fixes: <n> (security bug: text not logged)`, and `notes shown: <n>
  (security bug: text not logged)` under a gate. When a new assessment makes
  the bug a security one, `state.sh redact-notes` replaces the texts already
  logged with `(security bug: text removed)`, those of the assessment
  (below) included.

The secret scan leaves two kinds of lines, each a file, a line and a rule,
never the value:

```markdown
- [x] 8 Ship [hard] — ship blocked: secret scan on a file
    - blocked: src/login.go:14: key-literal
- [x] secret scan — let through:
    - let through: tests/login_test.go:12: key-literal
```

`blocked:` lists what stopped the ship; `step.sh` reads it to accept
`changed` and to hand the hits to the implementer, after a `resume` too.
The `let through` entry carries no gate tag; `ship.sh` writes it before its
commits, through `state.sh let-through`, and replaces it at each try.

## What the assessment decided

A `/fix` assessment that goes on logs what nobody was asked as notes, the
source being `assessment`: each assumption, each recommended answer taken,
the remediation picked out of several and a public behaviour change let
through. The soft line counts the assumptions:

```markdown
- [x] 1 notes — assessment: 2
    - note: assumption: <choice> → <answer> — why: <reason>
    - note: remediation: <remediation> — why: <reason>
- [x] 1 Assess [soft] — gate: …; performance bug no; assumptions: 1
```

A gate logs the same texts as `note shown:`, then what the answer kept:

```markdown
- [x] 1 Assess [hard] — open questions: 1
    - note shown: assumption: <choice> → <answer> — why: <reason>
    - note shown: question: <question> → <answer> — why: the assessor's recommendation
    - answer: approved (user: "ok, but <choice> is X")
    - passed: gate: …
- [x] 1 Assess — answer: <choice> → X
- [x] 1 Assess — answer: <question> → <answer> (as recommended)
```

An assumption the user left alone is a `- [x] 1 Assess — assumption: ` line.
`step.sh` rebuilds the implementer's `answers` and `assumptions` from these
lines at each spawn: a `passed:` line empties both lists, so an answered
gate replaces what the soft line it overrode had logged.

- **"Back to 1"** starts over: only what follows the latest one reaches the
  implementer or the PR body, and what an assess gate showed before it no
  longer counts as shown. "Back to 2" and "back to 3" keep everything.
  Design notes keep their own rule: no `back to` drops one.
- **On a security bug** (always a gate) the Log holds counts only:
  `    - notes shown: <n> (security bug: text not logged)`, then `- [x] 1
  Assess — assumptions: <n>, answers: <m> (security bug: text not logged)`.
  The user's quoted words at that gate become `(security bug: text not
  logged)` too. The texts go to `reports/1-answers.in.md`, which git
  ignores, one `assumption: ` or `answer: ` line each (`none` when there is
  neither). `step.sh` checks its lines against the two counts before each
  spawn that needs them; a missing file, or one that doesn't match, is a
  `step: error:` and no spawn. A line reworded in place is not detected.
- **When a new assessment makes the bug a security one**, `redact-notes`
  also removes the text of the `assumption:` and `answer:` lines and the
  user's words where they can hold it: the answers and the `override: hard`
  reason of an assess gate, every "back to 1", from any gate, and a "no
  issue" answer. Each line keeps its head, so the gates and `back to` read
  as before.

## What the test left open

Each `/fix` `3 Test` gate line, soft or hard, lists the gaps of its report as
sub-lines, the unchecked symptom first. The leading `partial: <n> gaps (…)`
counts every gap, the reasons after it only the new ones:

```markdown
- [x] 3 Test [soft] — partial: 1 gap (1 can't run here)
    - gap: can't run here: item 1 — a live run of the workflow, no token here
- [x] 3 Test [hard] — partial: 1 gap (1 needs approval); needs approval: 1
    - gap: needs approval: the integration suite, once `docker compose up` runs
    - answer: ship with partial (user: "fine")
- [x] 3 Test [soft] — partial: 1 gap (1 needs approval)
    - gap accepted: needs approval: the integration suite, once `docker compose up` runs
```

- **Accepted gaps** have no record of their own: `step.sh` rebuilds them from
  the `gap:` and `gap accepted:` lines of the gates answered `ship with
  partial`, and gives them to each later tester. A gap is the same when its
  kind and its text are, the `item <n> — ` part aside: the number is a
  position in one test's list, and moves.
- **A command approved at this gate** (`changed` with `approved: <command>`)
  is a `- [x] 3 Test — approved: <command>` line, read for the testers only.
- **The PR body** reads the latest tagged `3 Test` line since the last "back
  to 1" or "back to 2": `state.sh test-gaps` prints its gaps and
  `shipped-verdict` its verdict, with `ship with <x>` when the user decided
  and `not asked` when a `partial` raised no gate. A `partial` with no gap
  listed, from an older version, is an error: the PR body says that the gaps
  could not be read.

What each "back to" keeps:

| Answered | Not verified items | Accepted gaps | Commands approved at the test |
|---|---|---|---|
| back to 1 | dropped | dropped | dropped |
| back to 2 | dropped | dropped | kept |
| back to 3, 4 or 5 | kept | kept | kept |
| the automatic retry | kept until the new fix's list replaces the old one | dropped | kept |

**On a security bug** the Log holds counts only:

```markdown
    - gaps: 1 can't run here, 1 needs approval; items 1, 3 (security bug: text not logged)
- [x] 3 Test — approved: 1 (security bug: text not logged)
```

- No accepted gap is carried: each test's gaps are new, and the user is asked
  again. The item numbers only let `step.sh` leave those items out of the
  shipper's list.
- The commands approved at this gate go to `reports/3-approved.in.md`, which
  git ignores. It counts only when it holds as many commands as the latest
  `approved: <n>` line says; otherwise none is approved, with no error, and
  the gap stops the run again.
- The committed `test.md` still holds the gaps' text: the publication notice
  of the assess gate covers that trail.
- When a new assessment makes the bug a security one, `redact-notes` removes
  the text of the `gap:` and `gap accepted:` lines, their kind kept, the
  commands of the `3 Test — approved: ` lines, and the user's words at the
  test's gate: its answers, its `override: hard` reason, and the "back to" and
  `unaccounted:` lines it logs.

## Resume, and checks already broken on main

A file that the review's boundary put back before it decided gets one line,
ahead of the lines of that decision:

```markdown
- [!] tool rewrite: go.work.sum put back
- [!] tool rewrite: go.work.sum removed (created during the review)
```

It has no sub-lines and no gate tag, and no query of the Log reads it
(`step.sh` steps over it when it looks for an earlier reformat turn).

`resume` reads the tags and the `answer:` lines, so an answered gate is
never asked again and an amend it led to is not redone. A gate the user
has not answered yet is shown again by `resume`, never stepped over.

A check already broken on the run's base commit (the merge base of the
branch and `origin/<default>`) is not the run's failure. What is known of a
base is in one file, `reports/known-red-<first 12 characters of its
sha>.in.md`: per check its command, where its errors come from, whether it
ran to its end, whether you accepted it, and every error. Like the rest of
`reports/` it is never committed. The Log, which is, holds a shorter copy,
with paths relative, line numbers and durations left out and secret values
written `<redacted>`:

```markdown
- [x] known red — on <base> (6-US1): none
- [x] known red check — on <base> (6-US2, compared): mise run docs
    - error: docs/a.md: broken link
    - 2 x error: docs/b.md: REF_NOT_FOUND
    - … and 7 more
    - stopped before its end
- [x] 6 Implement [hard] — US2: known red on <base7>: mise run docs
    - known red: <base> mise run docs
    - answer: approved (user: "main is broken, carry on")
- [x] known red check — accepted on <base>: mise run docs
    - user: "main is broken, carry on"
- [x] known red check — held on <new base> (move): mise run docs
    - from: <base>
```

- **The list** (`on <base>`): `up front` when an implementer recorded it
  before its first edit, `compared` when an agent ran the check on a clean
  copy of the base after it failed; `: none` when nothing failed up front.
  It shows 20 errors at most, then the count of the others. The latest list
  of a check on a base counts.
- **The marks**: a gate that asks about a check has a `known red: <base>
  <command>` sub-line for each. When a check has to wait (a retry comes
  first, or a phase that doesn't ask), the line of that step has `known red
  to ask: <base> <command>` instead. The next step that judges the project's
  checks asks; the design review, tasks and code review gates don't, and
  leave the question open.
- **The acceptance**: an `approved` at a marked gate accepts every check
  marked there, for all of its errors on that base. The later stories, the
  review fixes, `/fix`'s test and the ship don't ask again.
- **Held after a move**: the answer goes on to the new base while every
  error main shows there was already on the old base's list. A new one is
  asked about.

`step.sh` writes all of these. When the record file is gone (a run resumed
in a fresh clone), it is built again from the Log; a list the Log had cut is
then compared again, and its answer stands.

An older version's list (`- [x] known red — on <base> (<key>):` with `test:`
lines) and its acceptance name no check, so they are not used: the check is
compared, and asked about, again.

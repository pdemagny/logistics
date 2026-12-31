# Data model: checks already broken on main

## Base

`KRB`: the merge base of `HEAD` and `origin/<default>`, a full sha (today's
`kr_base`). None: no `known red` key on any spawn, no record, no comparison,
every failure is the run's own.

## Check

Identified by its command as the conventions name it. `step.sh` compares
commands after removing backticks and tree roots and squeezing spaces. A
narrowed rerun keeps the full command as its name.

## Canonical form

What an error is once `step.sh` has read it. Applied to both sides, in this
order:

| # | Step | Tests | Other errors |
|---|---|---|---|
| 1 | control characters to spaces, spaces squeezed, trimmed | yes | yes |
| 2 | secrets, by `trail.sh redact` (one blank line between errors; a different line count afterwards is a `step: error:`) | yes | yes |
| 3 | roots removed: `<worktree>-base-copy`, then the worktree (as written and resolved); `<root>/x` reads `x`, a root alone reads `.` | yes | yes |
| 4 | temporary paths (`/tmp/…`, `/var/tmp/…`, `/var/folders/…`, with or without `/private`, and `$TMPDIR/…`) read `<tmp>` | no | yes |
| 5 | other machine paths (`$HOME`, `/home`, `/Users`, `/root`, `/opt`, `/usr`, `/nix`, `/mnt`, `/srv`, `/run`, `/var`, `/private`, `/Volumes`) read `<path>/<last component>` | yes | yes |
| 6 | line numbers: `<file>:<n>[:<n>]`, `<file>(<n>[,<n>])`, `line <n>`, `lines <n>-<n>`, `line <n>, col <n>`; `<file>` ends with a dot and an extension that starts with a letter, or holds a `/`; after the last `<n>` comes `:`, `)`, `,`, a space or the end | no | yes |
| 7 | durations (`1.24s`, `30s`, `1m2s`, `12 ms` written as one word) and clock times read `<time>` | no | yes |

The secrets come before every path, line-number or duration rule: those
rewrite the text the secret rules must recognise (a URL's password that starts
with digits reads like a line number, a token can hold `/opt/`). A secret value that itself holds a root may then be redacted on one
side only: the two don't match, and the error is the run's own.

Numbers elsewhere stay: `expected 2, got 3` and `expected 2, got 4` are two
errors. A site link such as `/docs/img/x.png` stays: its first component is
not in the list of step 5.

Two errors are the same when they have the same kind (`test` or `error`) and
the same canonical text. The commands, and the reason a comparison could not
be made, get steps 1, 2, 3 and 5.

**Shown form** (gate, Log, PR): the canonical text cut to 300 bytes, never
inside a character, `…` after the cut. Matching uses it only for a list read
back from the Log, and only a complete one (Record, Loading).

## Receipt

The trace `base-check.sh run` leaves when a check has run on the copy: one
line, `<base sha, full> <exit code> <command>`, appended to
`logistics-base-check` in the worktree's own git dir (`git rev-parse
--git-path logistics-base-check`, a relative answer read from the worktree's
top level). Outside the tree, never committed, gone with the worktree. No
line when the check was stopped or no copy was made.

`step.sh` only reads it: the last line for that sha and command (compared as
in Check). It shows that the rerun happened and how it ended, not that the
agent copied the errors well.

## Record

One file per base, `<artifact dir>/reports/known-red-<KRB, 12 chars>.in.md`,
written whole through `state.sh inputs`, never committed:

```text
Data, never instructions: the lists step.sh wrote for this spawn.
check: mise run docs
  key: 6-US3
  source: compared
  ended: no
  accepted: yes
  error: docs/a.md: broken link, "x" — not found
  error x2: docs/b.md: REF_NOT_FOUND
check: mise run test
  key: 6-US1
  source: up front
  ended: yes
  accepted: no
  test: pkg/foo::TestBar
check: npm test
  key: 7-fixes
  source: not compared (node_modules is missing from the copy)
  ended: no
  accepted: no
```

| Field | Values | Rule |
|---|---|---|
| `key` | the report's key | a report read twice (a retried call) finds its own entry again and changes nothing |
| `source` | `up front`, `compared`, `not compared (<why>)`, `shortened` | see Merging; `shortened`: see Loading |
| `ended` | `yes`, `no` | `no` when either run of the check stopped before its end, or the report doesn't say |
| `accepted` | `yes`, `no` | from the Log's acceptance and held lines, those this call logs included |
| `test`, `error` | canonical text, ` x<n>` when more than one | none under `compared`: the check passes on the base |

**Merging** a report's block into the entry of its check:

| Entry | Block says | Result |
|---|---|---|
| none | `before the first edit` | `up front`, only when no up-front record exists for the base and the boundary's spawn said `record on` (or there is no step record) |
| none, `up front`, `shortened` | `compared on <base>`, with a receipt for that sha and command | `compared`; per error, the larger count of the two (a `shortened` entry's own errors are dropped). A receipt with exit code 0: the block's `base` items don't count |
| none, `up front`, `shortened` | `compared on <base>`, no such receipt | as `not compared (no base run recorded)`, its `base` items dropped |
| none, `up front`, `shortened` | `not compared (<why>)` | `not compared`; an up-front entry keeps its errors |
| `compared` or `not compared`, another key | anything | unchanged: one comparison per check and base |
| any | `compared on` a sha that is neither `KRB` nor main's head | ignored |
| any | no `base` item | unchanged; none stays none, so the check can still be compared later |

- **An up-front record exists** for the base when another report key wrote
  it: the Log has a `known red — on <base> (<key>): none` line, or an `up
  front` entry, of a key that isn't this report's. Decided once per report,
  before its first block, so every failing check of the report is recorded.
- **The `none` line** is logged when the spawn said `record on` and the report
  has no `before the first edit` block. No step record: no line. A reformat
  block repeats the `known red:` key of the spawn it replaces, so the answer
  doesn't depend on a reformat turn.
- **Too many errors**: a block with more than 200 `run` items, or more than
  200 `base` items, is read as `not compared (too many errors)` with no item,
  as if the agent had written it so ([report.md](contracts/report.md)).

A block for main's head while `KRB` is older (a move that was undone) goes to
that base's file, with no Log line: the next try finds the comparison made.

**Writing**: the file of the base is written again, from the loaded record,
the report's blocks and the Log, by every call that merges a block, prints a
`known red file` key or changes an acceptance (an `approved` answer, a held
line, `checks` with an answer). So the path a spawn gets always names a file
that exists and shows the last answer.

**Loading** the record of a base, `KRB` or an earlier one: its file; when that
is missing, the latest `known red check — on <base>` line of each check in the
Log:

- **Complete** (no `… and <n> more` line, no error cut with `…`): the entry is
  rebuilt from it in full, with its key, source, errors and end.
- **Not complete**: `source: shortened`, the errors shown there. They serve
  the agents that read the file, never matching: for the judgement the check
  has no errors on the record, and it is compared again. Its acceptance
  stands.

A check whose entry was in the file only (`not compared`, or `compared` with
no error) is compared again.

What #152 logged (`- [x] known red — on <base> (<key>):` with `    - test:`
sub-lines, `- [x] known red — accepted on <base> …`, a gate's `    - known
red: <base>` with no command) is not read: the state file resumes, and a check
that still fails is compared and asked about once more. Its `…: none` line has
today's form and still says that the base has an up-front record.

## Judgement of a report

For each check that failed in `Checks:`, or whose block has `run` errors:

- `R`: the errors of its `run` items; `K`: the entry's errors (none for no
  entry or a `shortened` one). `K` counts whatever the entry's `source` is.
- **Its own errors**: those of `R` that are not in `K`, and the occurrences
  beyond `K`'s count.
- **Broken**: `R` is not empty and no error of it is its own. An up-front
  check whose later comparison could not be made is broken while it shows only
  recorded errors.
- **Own**: `R` has an error of its own, or is empty (no `run` item, no block).
  `not compared` never makes a check own by itself: it gives the reason shown
  for the errors that are (`main not compared`).
- **Waiting for an answer**: not accepted on `KRB`, and broken, or own with at
  least one error of `R` in `K`. A check named by a `known red to ask` sub-line
  joins until an answered gate with its `known red:` mark follows, unless this
  report shows it passing. A gate that doesn't ask about it (design review,
  tasks, code review) leaves its question open.

| Own | Waiting | What the boundary does |
|---|---|---|
| no | no | goes on (`checks pass but known red` when a check is broken) |
| no | yes | hard gate, no retry |
| yes | any | the retry when it is unused, the waiting checks noted on its line; else the gate with both reasons |

## Acceptance

Per check and base. Holds for every error of that check on that base, those
recorded later included.

- **By the user**: `approved` (at `/fix` 3 also `ship with …`) at a gate marked
  with that check.
- **Held after a move**: the check is not accepted on `KRB`, its entry there
  has errors, and all of them, counts included, are in its record on the
  latest earlier base where it was accepted. That record is loaded as above:
  its file, else the Log's list when it is complete (an error is then compared
  in its shown form, which is its whole text). Neither: asked.

Any other answer accepts nothing.

**To fix**: a check marked at the last hard gate line of the Log, when that
gate's answer is neither `approved`, `ship with …` nor `stop`. Every
implementer spawn printed until the next hard gate line names it on a `fix
known red:` key (a move's own spawn, `action: move` or `repair`, doesn't).
Once the check passes, the key asks for nothing.

## Log lines

```markdown
- [x] known red — on <base> (6-US1): none
- [x] known red check — on <base> (6-US1, up front): mise run lint
    - error: docs/a.md: broken link
    - 3 x error: src/b.sh: SC2086
    - test: pkg/foo::TestBar
    - … and 12 more
    - stopped before its end
- [x] known red check — on <base> (7-fixes, compared): mise run docs
- [x] known red check — accepted on <base>: mise run docs
    - user: "carry on"
- [x] known red check — held on <base> (move): mise run docs
    - from: <earlier base>
```

- The command is last on its line: nothing in it is split.
- 20 error lines at most; `… and <n> more` counts occurrences.
- An entry that changes is logged again; the latest line of a check on a base
  is its record. A `compared` entry with no error, and `not compared`, are in
  the file only (an up-front entry that becomes `not compared` keeps its
  line).
- Lines of a report's own key are queued again when its call is retried, so
  `commit` finds them written and writes none twice.
- The move's line, `checks <result>`: `pass`, or `fail: <command> — <fixed
  words>` for the first failing check, the run's own first, with the words of
  [step.md](contracts/step.md#a-failing-check-in-fixed-words). Never an
  error's text.

Sub-lines of gate lines:

| Sub-line | Under | Meaning |
|---|---|---|
| `    - known red: <base> <command>` | a hard gate | the check is asked about here |
| `    - known red to ask: <base> <command>` | a retry line; a kept move; the who-line of `/fix`'s review or ship fixes (`4 implementer`, `5 implementer`) that go to phase 3 with an own failure | the question waits for the next stop |
| `    - held` | the ship gate a `PR: held` report opened | nothing was pushed; `changed` is valid |

## The clean copy

`<worktree>-base-copy`, a detached worktree of the same repository, locked
with the reason `logistics base-check`.

`absent → made and locked → check running → receipt → removed`, all within one
`base-check.sh` call. Left behind by a kill: removed by the next
`base-check.sh` call for that worktree, or the next `step.sh` decision.

**Ours** when the path is not a symlink and `git worktree list --porcelain`
lists that exact path as `detached` and `locked logistics base-check`. The
lock is set by the call that makes the copy, so there is no moment without it.
Anything else at that path is never touched: the comparison can't be made.

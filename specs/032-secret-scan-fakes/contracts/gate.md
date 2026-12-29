# Contract: `changed` at the ship gate (`step.sh`, `state.sh cycle`)

## The gate

`dec_ship`, on `PR: blocked`, reads `Command for the user`. When it is `!
secret scan: ` followed only by `<file>:<line> matches <rule>` parts joined
with `; `, the block is on files:

```markdown
- [x] 8 Ship [hard] — ship blocked: secret scan on a file
    - blocked: src/login.go:14: key-literal
    - blocked: config/dev.env:3: github-token
```

Every other block (a commit message, the PR body, a value found only in the
branch's history, a scan that could not run, a push, `gh`) keeps today's `ship blocked`, with no sub-line. The
`command:` line is printed as today, with every hit on it.

| Answer | `ship blocked: secret scan on a file` | `ship blocked` |
|---|---|---|
| `approved` | ships again | ships again |
| `changed` | the ship fixes, below | `refused: changed is not valid at <head>` |
| `back to N`, `stop` | as today | as today |

## The ship fixes

| | `/feat` | `/fix` |
|---|---|---|
| token and report key | `8-fixes` | `5-fixes` |
| Log head | `8 ship fixes` | `5 implementer` |
| `who` | `ship fixes` | `implementer` |
| row, mode | 6, `fix` | 2, `fix` |
| then | `enter 8`: the shipper, which reruns the checks | `enter 3`: the tester, then the shipper |

The answer's words are logged as they are given (`answer: changed (user:
"<words>")`): the coordinator has taken any stopped value out of them
before the call ([prompts.md](prompts.md), Skills; FR-030), so neither the
Log nor the inputs file holds one.

The spawn is fresh. Its inputs file holds `instructions` (the words of the
`changed` answer the fixes start from, below), `secret hits` (the latest
ship gate's `blocked:` items), `known red` when it applies and, on a
retry, `failures`. Both lists come from the Log, so `resume` builds the
same spawn. `Current phase` stays `8 Ship` or `5 Ship` until the next phase
is entered; the tokens above join the ones that phase takes.

The report is a fix-mode report, handled as the review fixes' one:

- `/feat`: failing checks get one retry with the same lists, then a hard
  gate `8 ship fixes` (`changed`: a fresh spawn with the new words and a
  retry of its own; `approved`: ship; `back to N`; `stop`). A missing `Not
  verified:` line and known red behave as at the review fixes.
- `/fix`: phase 3 settles the checks. Only a failed report check stops at
  `5 implementer`, with the answers `4 implementer` has today.
- The check on reverted security findings (`sec_reverted`) is the review
  fixes' alone and doesn't run here.

**Where the ship fixes start**: at the latest ship gate, when it was
answered `changed`, or at a later hard `8 ship fixes` gate answered
`changed`. That is what `fixes_start` computes for the review fixes, called
here with the ship heads (`8 Ship` and `8 ship fixes`; `5 Ship` and `5
implementer` in `/fix`). `fixes_retry_used`, which names the review heads
itself today, takes the two heads as arguments. Only lines after the start
count:

- `owed_ship_fixes` tells `next_step` (resume) that the fixes are still
  owed: no `8 ship fixes` or `5 implementer` line follows the start, or the
  last one that does is the retry line (its failures then go to the spawn).
- The retry is used when its line follows the start.

`tests/step` covers a resume right after `changed` at the ship gate, after
the retry line, and after a second `changed`, given at the `8 ship fixes`
gate: the implementer with the second answer's words, never the shipper;
and a failing check after that second `changed` gets its retry.

The two heads join the lists that already name `7 review fixes` and `4
implementer`: the shipper's and the tester's not verified items, and
`/fix` 3's check of a missing `Not verified:` line.

## No second review

`state.sh cycle` prints `after review fixes` when the Log, since the
latest `back to`, holds a `4 Code review` line (today) or a `5
implementer` line (new: phase 4 may have been skipped). `step.sh` then goes
from a `verified` phase 3 straight to ship, and a `failed` one is a hard
gate with no retry, as today.

## During a rebase

`rebase` runs outside `step.sh` and has no such gate: a blocked shipper
ends that PR with its `!` line, as today (FR-022).

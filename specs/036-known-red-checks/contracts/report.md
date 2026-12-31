# Contract: `Check errors` in reports

Written by the implementer (every mode), the `/fix` tester (test mode) and
the shipper (`PR: held`, and the file it passes to `step.sh … checks`). It
replaces the implementer's `Known red:`.

```text
Checks:
- mise run lint → fail (docs/a.md: broken link, "x" — not found)
- mise run test → pass
Check errors:
- check: mise run lint
- ended: yes
- base: compared on e286a82
- run error: docs/a.md:12: broken link, "x" — not found
- run error x2: src/b.sh:4: SC2086
- base error: docs/a.md:9: broken link, "x" — not found
- check: mise run test
- ended: yes
- base: before the first edit
- base test: pkg/foo::TestBar
```

## Items

One list field, optional. Each item is a label, `: `, and text that is free to
the end of the line.

| Label | Text | Times |
|---|---|---|
| `check` | the command, as the conventions name it, or as the record writes it when it is there | opens a block; first item |
| `ended` | `yes` or `no`; in doubt `no`; missing reads `no` | 0–1 per block |
| `base` | `before the first edit`, `compared on <sha, 7 to 64 hex>` or `not compared (<why>)`; left out when nothing new was learnt about the base | 0–1 per block |
| `run test`, `run error` | what the check shows now, on the run's tree | any |
| `base test`, `base error` | what it shows on the base | any, only with `before the first edit` or `compared on` |

` x<n>` after a `test` or `error` label (`run error x3: …`) is a count, `<n>`
from 2; without it, 1. The same error written on several lines adds up.

- A test: its name as the runner prints it, nothing else.
- Any other error: the tool's line as printed, `<file>:<line>: <message>` when
  it names a file, else the message; one spread over several lines is joined
  with single spaces. Never reworded.
- Every error of a failing check is listed, up to the ceiling below. A failing
  check with no `run` item is the run's own failure.
- **The ceiling**: more than 200 distinct errors, on the run's tree or on the
  base, and the block is `check`, `ended` and `base: not compared (too many
  errors)` alone, with no `run` or `base` item. When the run's own tree
  already shows more, the check is not rerun on the base. `step.sh` reads a
  block past the ceiling the same way.
- `base: compared on` counts only with the receipt `base-check.sh` left for
  that sha and command ([data-model.md](../data-model.md#receipt)).
- A block with no `run` item is allowed: a check that passes in the end, whose
  comparison must still be recorded.
- A check recorded up front and then compared has two blocks, one per `base`,
  in that order; its `run` items go in the last one.

Outside its format (one reformat turn, then the `unparsable:` gate, as for any
field): an unknown label, an item before the first `check:`, `ended` or `base`
twice in a block or with another value, `base test` or `base error` without a
base run, an empty text.

Which blocks make the up-front record, and when a report without any says that
nothing was broken: [data-model.md](../data-model.md#record), Merging.

## Schema changes in `step.sh`

| Agent | Before | After |
|---|---|---|
| implementer | `Known red` (list, optional) | `Check errors` (list, optional) |
| test | `Checks` (list, optional, free text) | `Checks` (list, optional, its items checked, below); `Check errors` (list, optional) |
| shipper | `PR`: a URL, `blocked`, `conflict` | also `held`; `Checks` and `Check errors` (lists, optional, read only with `held` or by `checks`) |

The implementer's `Checks` keeps `<command> → pass | fail (<first error
line>)`.

**The `/fix` tester's `Checks`**, one of:

```text
- <command> → pass
- <command> → fail (<first error line>)
- <command> → not run (<why>)
- other: <what was checked> → <result>
```

- A project command (tests, lint, build, a regression suite) takes one of the
  first three forms, `<command>` as the conventions name it and as its `check:`
  block writes it. Its `→ fail` item is judged whatever the verdict.
- Anything else the stage records (the reproduction, a not verified item, a
  manual step) is an `other:` item, whatever its result: never judged here.
  The reproduction and the not verified items keep their own fields, which
  decide as today.
- `validate` refuses an item in no form, and a `check:` block with `run` items
  whose command (compared as in data-model.md, Check) has no `→ fail` item in
  `Checks`: one reformat turn, then the `unparsable:` gate.

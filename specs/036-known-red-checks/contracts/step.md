# Contract: `step.sh`, `state.sh`, `ship.sh`

Terms (own, broken, waiting, held, to fix) are in
[data-model.md](../data-model.md).

## Spawn keys

| Key | Spawns | Value |
|---|---|---|
| `known red` | implementer (every mode), `/fix` tester, shipper | `record on <KRB>` while the tree equals the base and no up-front record exists (story, fix and bug mode only), else `on <KRB>` |
| `known red rules` | the same | `<skill>/references/known-red.md` |
| `base check script` | the same | `<skill>/scripts/base-check.sh` |
| `known red file` | the same, when the base has a record; code reviewers, when a check is accepted on the base | the record's path |
| `fix known red` | implementer (story, fix, bug, and rebase with `action: fix`), one line per check to fix | the check's command |

`accepted on <base>` and the `known red` list of the `inputs:` file are gone.
No base: none of the keys. A reformat block repeats the `known red` key of the
spawn it replaces. `rebase_spawn` gains `action: fix` (below).

- A call that prints `known red file` writes that file first, from the loaded
  record and the Log (data-model.md, Writing): it never names a missing file
  or an older answer, on a resume too.
- `fix known red` is what "have it fixed" becomes for the agent: without it,
  the rules tell it to leave an error of main alone.

A retry's `failures` list gets, per own check, its first 20 new errors as
`<command>: not on main's record: <error>`, or `<command>: not compared with
main (<why>)`.

## Lines printed

Rank 17, each one data after a fixed key. For each check in the verdict's
reasons, at soft retries too:

```text
known red: mise run docs
known red note: stopped before its end: it can't verify what the run broke behind its first error
known red error: docs/a.md: broken link
known red error: 2 x docs/b.md: REF_NOT_FOUND
known red error: … and 7 more
new error: mise run lint: src/b.sh: SC2086
not compared: npm test: node_modules is missing from the copy
```

`show_gate` prints them again on `resume`, as it does `design problem:`.

## A failing check in fixed words

Where a failing check is named outside its own list (the move's Log line, the
PR note of `rebase`, `Not verified:`), it is its command and one of three
fixed texts, never an error's text:

| Text | When |
|---|---|
| `already broken on main <base7>` | broken |
| `fails, not on main <base7>` | own, `not compared` aside |
| `fails, main not compared` | own, and the entry or the report's block is `not compared` |

`<base7>` is the base compared with. The command is in its canonical form.

## Reasons

| Reason | When |
|---|---|
| `known red on <base7>: <command>[, <command>]` | checks waiting for an answer |
| `main not compared: <command> (<why>)` | an own failure whose entry, or whose block in this report, is `not compared`, at the gate after its retry (`; ` in the why reads `, `) |
| `ship held: checks could not be matched` | a `PR: held` report with no own failure and no check waiting (a refused `checks` call, for example) |

Always hard: `gates:` has no key for any of them. `US<n>: ` precedes the first
two at a story, as for the other reasons.

## Boundaries

| Boundary | Own failure | Only broken checks, one waiting | `approved` | To have it fixed |
|---|---|---|---|---|
| `/feat` 6, 7-fixes, 8-fixes | one retry, then the gate | gate | as today | `changed`, as today |
| `/fix` 2 | gate, as today | gate | phase 3 | `back to 2`, as today |
| `/fix` 4-fixes, 5-fixes | to phase 3, as today, the waiting checks noted under the fixes' who-line | gate | phase 3 | `back to 2` |
| `/fix` 3 | verdict `failed`: its row, the waiting checks noted on a retry line or added to the gate. Another verdict: gate `checks fail: <commands>; verdict: <v>` | gate `known red on …; verdict: <v>` | the verdict's own row, as for `unaccounted items` | `back to 2` |
| 8 / 5 ship, `PR: held` | gate `checks fail: <commands>` with the other reason | gate; nothing pushed | ships again | `changed`: the ship fixes, then as today |
| `move`, kept | logged as today, the waiting checks noted | the move is logged and kept, then gate `move` | the phase's spawn, or the ship | `changed`: rebase-mode spawn, `action: fix` |
| 8 / 5 ship, `PR: <url>` | — | never a gate: `Not verified` lists them | | |

In the last column the next implementer's spawn has `fix known red:` for each
marked check.

Any other stop at a boundary (a blocker, a missing `Not verified:` line) also
carries the waiting checks' reason and marks.

- `do_answer` accepts the marked checks on `approved` and on `ship with …`. A
  gate marked by #152 (`known red: <base>`, no command) marks no check: its
  `approved` goes on and accepts nothing.
- At a ship gate `changed` is valid when the scan stopped on a file, or the
  gate has the `held` sub-line, which every gate opened by `PR: held` gets
  (known red, own failure or `ship held: …`). The ship fixes' spawn then has
  `secret hits: none`.
- At a held gate `approved` accepts the marked checks and spawns the shipper
  again. It doesn't wave an own failure through: the shipper tries again and
  holds again while it fails.
- At a `move` gate marked `known red`: `approved`, `changed`, `back to <N>`
  and `stop`; `stay` is refused.
- `action: fix`: the user's words in `instructions`; its report says `Move:
  nothing to do`, whose checks are now judged like a kept move's.
- `dec_fixes` logs `checks: <command> → pass|fail` without the error text, so
  no raw message reaches the committed file. The move's line is `checks pass`,
  or `checks fail: <command> — <fixed words>`.

## `step.sh <skill> <state file> checks <file> ['answer: approved (user: "…")']`

`<file>` is in the state file's `reports/` and holds at least `Checks:` and
`Check errors:` in the implementer's format; other fields are not checked.

| First line | Exit | Then |
|---|---|---|
| `checks: pass` | 0 | nothing failing, or every broken check accepted or held |
| `checks: own` | 0 | `new error:` and `not compared:` lines; then, when checks wait for an answer too, their `known red…` lines |
| `checks: ask` | 0 | the `known red…` lines; no own failure |
| `refused: <why>` | 0 | an answer while the run is not shipped (`Current phase` is not `done (PR #<n>)`), or with nothing waiting |

After the lines above, one line per failing check, the run's own first, ready
to be copied as Markdown (a backtick in the command reads `'`):

```text
failing check: `mise run lint` — fails, not on main 4457e8b
failing check: `mise run docs` — already broken on main 4457e8b
```

It writes the record and its Log lines; never a gate line, `Current phase` or
`last-step.md`, so the open boundary stays open. With the answer, it logs the
acceptance of every waiting check, writes the record again, and prints the
verdict that is left: `checks: pass`, or `checks: own` with no `known red`
line when the run has a failure of its own (one `approved` answers both, spec
assumption 6). The `Worktree:` header is not compared with the top level (a
shipped run may be checked out elsewhere). A report whose move was undone is
only recorded: `checks: pass`.

## `state.sh known-red <state file> <base>`

The checks accepted or held on `<base>`, from the Log; nothing when there is
none. Backticks of commands and errors become `'`.

```markdown
- `mise run docs` — stopped before its end: it can't verify this change
  - `docs/a.md: broken link`
  - 2 × `docs/b.md: REF_NOT_FOUND`
  - … and 7 more
```

A list or an acceptance logged by #152 prints nothing.

## `ship.sh`

- `prepare` prints `Base: <sha>` after `Notes:`.
- Ship and fix mode: the PR body gets, before `### Not verified`, `### Already
  broken on main`, one line (`These checks already fail on main at <base7>;
  the user chose to carry on:`) and `known-red`'s output for the handoff's
  base. No output, no section.
- Rebase mode: the same output, indented by two spaces, right after the
  `--pr-note` line.
- Both are inside the text `secret_rule` reads.
- `publish rebase … --checks-failed` (rebase mode only, else a usage error):
  pushes nothing, puts the branch back on the lease and prints `PR: conflict`
  with `Conflicts: none`, the way out `base_check` already has when main
  moved.

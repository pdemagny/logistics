# Contract: the test's report, gate and PR body

Extends the `3 Test` rows of `/fix`'s gates. What is not named here is
unchanged.

## Report fields (test mode)

```
Reproduction (post-fix): pass | fail | skipped | not-run — <command or note>
Missing for verified:
- <can't run here | needs approval | regression>: [item <n> — ]<the check, and what is missing or what got worse>
Not verified items:
- <n>. <check> → pass | fail | missing (<why>)
```

`Missing for verified: n/a` (or `none`) with no gap; `Not verified items: n/a`
when none was given. A reproduction `skipped` or `not-run` makes the first gap
`<kind>: symptom not checked after the fix — <what is missing>`.

Broken, each with the usual single reformat turn, then the `unparsable:` gate:

| Report | Key named | Why printed |
|---|---|---|
| text after `Missing for verified:` | `Missing for verified` | `text after a list header` (today's words) |
| a gap with no kind, an unknown one or no text | `Missing for verified` | `a gap with no kind (can't run here:, needs approval: or regression:)` |
| `partial`, no gap | `Missing for verified` | `partial with no gap` |
| `verified` with a gap | `Missing for verified` | `a gap under verified` |
| reproduction `skipped` or `not-run`, no symptom gap | `Missing for verified` | `the symptom was not checked and no gap says so` |
| an item `missing`, no gap with its number | `Not verified items` | `a missing item with no gap carrying its number` |
| an item with no number or another result | `Not verified items` | `an item outside its format` (today's words) |
| no `Reproduction (post-fix):`, or another value | `Reproduction (post-fix)` | today's words |

The reason never quotes the line; the line itself is printed to the
coordinator only (`unparsable line:`), as today.

## Decision, first match wins

1. The report check, `sections`, `slug mismatch` and a review or ship fixes'
   report without its `Not verified` line: as today.
2. A given number with no answer: hard, `unaccounted items: <checks>; verdict:
   <v>`, whatever the verdict, with no reformat turn.
3. `failed`: as today (one automatic retry in the first cycle, else hard,
   `failed: <still failing>`).
4. Otherwise these reasons, in this order; none: soft.

| Reason | When | Lifted by |
|---|---|---|
| `failed check: <item 2, items 2, 3, reproduction>; verdict: <v>` | a given item `→ fail`, known red included unless exempt (below), or the reproduction `fail` | nothing |
| `partial: <n> gap(s) (<counts>)` | first when `partial` stops for a reason below and there is no failed check; it counts every gap | — |
| `regression: <n>` | new `regression:` gaps | nothing |
| `needs approval: <n>` | new `needs approval:` gaps | `needs-approval: soft` |
| `needs-approval: hard`, `cant-run-here: hard` | new gaps of that kind and the key written `hard` | the key |
| `gates: hard` (`gates: hard; verdict: verified` alone on `verified`) | `size: hard`, on every verdict | `size` |

Known red: `<n>. <check> → fail (known red on <base>: <tests>)` is exempt only
when `<base>` is the run's, every named test is on the list recorded for it
(`kr_item`) and the user accepted that list (`KR_OK`). `fail_items` checks the
first two only and puts such an item in `KC`, not in `FAILS`: `test_rows`
counts each `KC` entry as a failed check unless `KR_OK`, its number read from
the `<n>. ` the entry starts with.

"New" is a gap that matches no accepted one; on a security bug every gap is
new. The leading `partial: <n> gap(s) (<counts>)` counts every gap, accepted
ones included, on soft and hard lines alike; `regression: <n>` and `needs
approval: <n>` count the new ones only. A soft `partial` goes where
`verified` goes: phase 4, or the ship after review or ship fixes. Its Log line
is `- [x] 3 Test [soft] — partial: <n> gap(s) (<counts>)`.

`<counts>` is `<n> <kind>` per kind present, in the order `can't run here`,
`needs approval`, `regression`, joined with `, `.

## Output

Rank 17, after the verdict, made from a parsed report with gaps:

```
gaps: 2 (1 can't run here, 1 needs approval)
gap: can't run here: item 1 — …
gap accepted: needs approval: …
```

- `gaps:` at every `3 Test` decision, soft or hard; it counts every gap.
- The `gap:` and `gap accepted:` lines at a hard gate only, and again on
  `resume` at it: every gap, the symptom one first. A soft decision prints the
  count alone: the lines are in the Log and will be in the PR.

The texts are printed on a security bug too: stdout and `reports/` are not
committed.

## Answers at `3 Test`

| Gate line starts | Takes, besides `back to N`, `skip 4`, `size <s>` and `stop` |
|---|---|
| `partial: ` | `ship with partial`, `changed` |
| `failed check: ` | `ship with failed`, `changed` |
| `failed: ` | `ship with failed` |
| `unaccounted items: ` | `approved` (then the rows above, without `gates: hard`), `changed` |

- `ship with partial` accepts every gap the gate listed; `ship with failed`
  accepts none.
- `approved` at `partial: `, `failed: ` or `failed check: ` is refused, naming
  the `ship with` to answer.
- `changed` with `approved: <command>` arguments logs each as `- [x] 3 Test —
  approved: <command>`; each later tester, and no other agent, has it in its
  `approved commands`.
- On a security bug the commands go to the private file (data-model.md) and
  the Log gets one line, `- [x] 3 Test — approved: <n> (security bug: text not
  logged)`, `<n>` being all those approved at this gate since the latest "back
  to 1". A file that is missing or doesn't hold `<n>` lines: none is approved,
  no error, and the gap stops the run again.
- `approved` when the report no longer parses: `refused: the test report does
  not parse (<why>): answer changed, back to 3 or stop`, nothing logged.

## `state.sh`

Both queries read one line, *the last test's*: the latest `3 Test` line with a
gate tag (`[soft]`, `[hard]`) since the latest back to 1 or 2.

`state.sh test-gaps <state file>`: the gaps under it, one line each, nothing
when it has none:

```
gap: <kind>: <text without its item part>
count: <kind>: <n> (security bug: text not published)
```

`state.sh shipped-verdict <state file>`, `<v>` being that line's verdict:

| The line, after `— `, starts with | `<v>` |
|---|---|
| `verified`, `partial: `, `failed: ` or `failed (retry ` | that word; the rest is not read, since the text after `failed: ` is the tester's |
| `failed check: ` | the word after the last `; verdict: `, then ` with a failed check` |
| `gates: hard; verdict: ` or `unaccounted items: ` | the word after the last `verdict: ` |
| anything else (`sections: …`, `slug mismatch: …`) | test.md's, as today; an earlier test's is never taken |

| Case | Prints |
|---|---|
| that gate was answered `ship with <x>` | `<v> — ship with <x> (user: "…")` |
| it has a `gap accepted: ` sub-line (never on a security bug) | `<v> — ship with partial (user: "…")`, the latest such answer |
| `partial`, soft, not overridden, and no approved `3 Test` gate right before it | `partial — not asked` |
| anything else | `<v>` |

`verified` with no failed check always prints `verified`. The older forms (`-
[x] ship with …` entries, untagged lines, test.md, `none`) answer as today.

## PR body (`ship.sh`, fix mode)

Verdict line:

| `shipped-verdict` | `**Shipped verdict:** …` |
|---|---|
| `<v> — ship with …` | `<that line>, shipped on the user's decision (logged)` (today's words) |
| `partial — not asked` | `partial: the run went on without asking, see "Not verified"` |
| `partial` | `partial, see "Not verified"` |
| other | as printed |

`### Not verified`, in this order:

1. every gap of the last test (`test-gaps`), as ``- <kind>: `<text>` ``, the
   text's backticks as `'`; a count line as it is. Nothing the shipper wrote is
   compared with them or removes one;
2. the lines of `--not-verified-file`, the implementers' items, as today;
3. the shipper's own items, as today.

`none` when `test-gaps` succeeded and all three are empty. When it fails, its
first line goes under "Points to look at", as a failed `shipped-verdict` does,
and the first item here is `- the last test's gaps could not be read: see
"Points to look at"`, before 2 and 3.

The closing line does not depend on any of this. Ship mode is unchanged.

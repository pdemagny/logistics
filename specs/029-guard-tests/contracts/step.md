# Contract: step.sh and tests/step

Forms and lines are defined in [data-model.md](../data-model.md).

## step.sh

### `red_run <item>`

Returns 0 when the item is in one of the four forms, with `RR_TEST` and
`RR_RES` set. For a guard, `RR_RES` is `guard (<why>)`. Returns 1 for:

- today's malformed items;
- `guard` with no why, or text after its closing parenthesis;
- a `red:` result that is `guard` or starts with `guard (`;
- an item matching both the `red:` and the `guard` pattern.

### `red_runs_want <mode>`

`validate` passes its mode. Order for each item: outside its format → reason
`an item outside its format` (today's); a guard item and mode not `story` →
reason `a guard item outside a story report (write red: passed first)`. Both
name `Red runs (tdd)` and its line, so today's reformat path applies.

### `log_who <head> <prefix>`

- `not run` items join the Not verified list, unchanged.
- `passed first` and `guard` items are counted only. When their sum is more
  than 0, the count sub-line follows the Not verified items (or the `not
  verified: none` who-line) and precedes the `wrote:` sub-lines.
- `IT`, which `dec_feat_6` counts, holds the Not verified items only.

### `who_items <i>`

Sets `NV` as today, minus the count sub-line and the old count line, and two
new globals with the counts those lines hold (0 when there is none). The
count sub-line is matched whole, digits only. An old line whose `<n>` is not
a number stays an item.

- `not_verified_lists` adds the two counts to its totals (`TF_PF` and a new
  guard total) and drops its own parsing of the old line.
- `latest_who` drops its arm for the old line; its `not run` arm stays.
- `nv_story_count` needs no change.

### `test_first_key`

`TF_NR red run(s) not run, TF_PF test(s) passed first, TF_G guard(s)`; no key
when all three are 0. `enter_ship` is unchanged.

### `dec_feat_6`

`guard failed:` is looked for in `Design problems:` before the chain that
decides between missing line, failing checks and pass. Only with TDD on.

| Checks | `guard failed:` | Reasons | Retry logged |
|---|---|---|---|
| pass | yes | `US<n>: guard failed` | no |
| fail, retry not used | yes | `US<n>: guard failed`, `US<n>: checks fail: <commands>` | no |
| fail, retry used | yes | `US<n>: guard failed`, `US<n>: checks fail after retry: <commands>` | no |
| pass | no, another problem | `US<n>: design problem` | no |
| fail | no | today's order | today's |

Known-red and size reasons are added as today. Answers at this gate are
today's: nothing in the answer code reads the reason's text.

The comments that describe the old behaviour (above `RR_RE`, `log_who`,
`not_verified_lists`, `test_first_key`, `latest_who`) change with the code.

## tests/step

Fixtures: `implementer/story-guard.md` (every check passes, `Not verified:
none`, items: one `red`, two `guard`, one `passed first`) and
`implementer/story-guard-failed.md` (every check passes, one `red` item, its
`guard failed:` entry). Variants by `sed` in the case, as the malformed
red-run cases do.

### New cases

| Case | Expected | Spec |
|---|---|---|
| story-guard | accepted; who-line `not verified: none`; one sub-line `test first: passed first 1, guard 2`; `tasks:` counts 0 not verified | US1.7, US1.8 |
| guard with no why; `guard ()`; `red: guard (<why>)`; an item matching both forms | reformat on `Red runs (tdd)`, `an item outside its format` | US1.9 |
| guard in `/feat` review fixes, in `/fix` 2, in `/fix` 4 review fixes | reformat on `Red runs (tdd)`, the outside-a-story reason | US1.10 |
| story-guard-failed, checks pass | hard, `US1: guard failed` | US2.3 |
| the same with a failing check | hard, both reasons; no `retry 1 of 1` line in the Log; no spawn | US2.4 |
| the same after the story's retry | hard, `checks fail after retry` as the second reason | US2.4 |
| two failed guards and another design problem on the line, a check failing | hard, `US1: guard failed` once | edge cases |
| another design problem with a failing check, TDD on | soft retry, as today | edge cases |
| `guard failed:` with a failing check, TDD off | soft retry, as today | FR-018 |
| feat 8: stories and review fixes with new sub-lines, `not run` items and one old line | the three sums in `test-first:`; no count line in the shipper's inputs | US4.1, US4.3 |
| feat 8: only guards | `0 red runs not run, 0 tests passed first, <g> guards`; no inputs file | US4.1 |
| `/fix` 3 with an old line in the Log | not in the tester's inputs; a report without it is `verified` | US4.3 |
| feat 6, last story, an old line under US1 | the phase's `not verified` total leaves it out | FR-010 |

### Changed cases (all TDD ones)

- The cases asserting `PF1` on a freshly logged line assert the new sub-line,
  and one Not verified item fewer. `PF1` stays as the old line in the cases
  that write it into the Log themselves.
- Every asserted `test-first:` value gains `, <g> guards`.
- The feat 8 and `/fix` 5 cases that log red-run lines without a `- TDD:`
  field call `tdd_on`: they stand for TDD runs, and FR-018 keeps the fixtures
  with no `tdd:` block unchanged.
- The section comment above the TDD phase 6 cases is updated.

After an `UPDATE=1` run, no golden outside `tdd-*` may differ.

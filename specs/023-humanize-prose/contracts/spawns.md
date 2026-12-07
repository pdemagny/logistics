# Contract: `step.sh` spawn blocks with and without humanize

The invariant (FR-003, SC-001): with no `- Humanize:` line (or `off`),
every line `step.sh` prints is what it prints today. Every existing
`tests/step` golden stays byte-identical; the fixture `sizes.tsv` gains
the `variant` column (`default` on every existing row line) and the
humanize rows and groups.

## Reading the setting

- `F_HUM=off` is initialised at the top of `step.sh`, beside
  `F_GATES=none` (line 170 today), so `tests/step/run.sh`, which sources
  `step.sh` and calls `row_get` with only `SDIR SKILL F_SIZE` set, and
  every call that reads no state file see a value.
- `read_state` resets it (`F_HUM=off`, beside its `F_GATES=none`) and
  reads `'- Humanize: '*` → `F_HUM` (`on` | `off`; another value:
  `step: error: Humanize: <v> is not on or off`). Missing: `off`.

## Rows and groups

- `row_get <row>`: tries the `humanize` row line first when `F_HUM` is
  `on`, then `default`; reads the new `variant` column.
- A variant helper: `/feat`: `humanize` when on, else `default`; `/fix`
  phase 4: `default` or `performance` (as `batch_groups` decides today),
  then `humanize` (`default` on) or `performance+humanize`
  (`performance` on). `groups_get` keeps its fallback to `default` (so
  `/feat` 4 is unchanged when on).
- `batch_groups`, `spawn_7e_block`, `review_respawn`, `review_boundary`
  and `review_premerge` use the second batch's key, `7-<lenses of the
  phase's last group>` under the run's variant (`7-7e` off, `7-7e+7f` on),
  wherever they name `7-7e` or test `lenses == 7e`, and only at medium and
  large. The boundary token stays `7e`.
- `lens_rows` (`/fix`): the row whose `row` line has that lens (7f → 4e).
- `key_ok`: `/feat` 7 keys `^7-7[a-f](\+7[a-f])*$`; `/fix` 4 keys
  `^4-7[a-df](\+7[a-df])*$`.

## The `skill humanizer:` key

- Printed right after `continue:` when `F_HUM` is `on`, in a reviewer
  group block whose lenses include 7f (`spawn_group`, review and reformat
  modes) and in the ship block (`enter_ship`), from a lookup of
  `<MAIN>/.claude/skills/humanizer/SKILL.md`, then
  `$HOME/.claude/skills/humanizer/SKILL.md`: the roots setup checked
  (FR-021, research R3). `<MAIN>` is the parent of `git -C "$TOP"
  rev-parse --git-common-dir` (a relative answer taken from `TOP`), made
  physical with `pwd -P`: the main checkout, never the worktree's `TOP`.
  None found:

  ```
  step: error: humanize is on and humanizer isn't installed (searched <MAIN>/.claude/skills and ~/.claude/skills): npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y
  ```

- Never looked up when off.

## Examples (on; the fixture's model and effort stand for `sizes.json`'s)

`/feat` 7, medium, the second batch after 7a–7d:

```
spawn: feat-code-reviewer
  row: 7e+7f
  mode: review
  lenses: 7e+7f
  model: sonnet
  effort: medium
  report: @TOP@/specs/x/reports/7-7e+7f.md
  continue: fresh
  skill humanizer: @HOME@/.claude/skills/humanizer/SKILL.md
  diff: git diff @SHA@
  diff file: @TOP@/specs/x/reports/review.diff
  cuts: @TOP@/specs/x/reports/7-7d.md
boundary:	7e	@TOP@/specs/x/reports/7-7e+7f.md	…
```

`/fix` 4, medium, a performance bug: groups `4a+4b+4c` (lenses
`7a+7b+7c`) and `4e` (lenses `7f`, sonnet · medium, with the skill line),
one `boundary:	4` line naming both reports.

`/feat` 8 (and `/fix` 5) ship:

```
spawn: feat-shipper
  row: 8
  mode: ship
  model: sonnet
  effort: medium
  report: @TOP@/specs/x/reports/8-ship.md
  continue: fresh
  skill humanizer: @HOME@/.claude/skills/humanizer/SKILL.md
  ship script: @SKILL@/scripts/ship.sh
  …
```

## The reviewer report

- `schema code-reviewer`: lens `7f` → `sk L 1 'Prose (7f)'`; `pstray` knows
  `Prose (7f)` (a 7f section in a report without 7f is unparsable: `a
  section of a lens not given (7f)`).
- `merge_code`: lenses `7a`…`7f`; 7f's section is `Prose`.
- `merge_ids`: group `W` after `R` (`B S P C R W std D`); `apply_ord` and
  `log_apply`: `B S [std] C P R W D`; `log_ids`: `^([BSPCRDW]|\[std\])[0-9]+$`.
- `check_dropped` unchanged (P or R cut by C).

## Tests (`tests/step`)

With `- Humanize: on` in the fixture state (and a humanizer `SKILL.md`
under the case's HOME):
- `/feat` 7 at small (`7a+7b`, `7c+7d+7e+7f` with the skill line), medium
  and large (7a–7d, then the `7e+7f` batch with cuts and the skill line;
  its boundary call accepted, a missing `7-7e+7f` report respawned once,
  the answer call before it ran refused as before 7e);
- a merged gate with `Prose (7f)` findings: `W1`… ids, `finding:` lines,
  Log sub-lines, the apply list order, a rejected `W` id passed back;
- a `Prose (7f)` section in a `7a+7b` report: unparsable;
- `/fix` 4 at small, medium and large, with and without the performance
  variant: the groups of the data model, 4e on sonnet · medium with the
  skill line; a reformat of `4-7f` spawns row `4e`;
- `/feat` 8 and `/fix` 5: sonnet · medium plus the skill line;
- humanizer missing with `Humanize: on`: the error line at the first
  spawn that needs it; `Humanize: maybe`: the error line;
- the state file in a linked worktree (`git worktree add` of the case's
  repo): humanizer only in the worktree's `.claude/skills` (not the main
  checkout, not HOME) → the not-installed error naming the main
  checkout; humanizer in the main checkout's `.claude/skills` → the skill
  line names that path;
- the sourced `row_get` reader test with only `SDIR SKILL F_SIZE` set
  reads the `default` row (`F_HUM` defaults to `off`);
- the same fixtures with the line removed (and `Humanize: off`): outputs
  identical to today's (existing goldens).

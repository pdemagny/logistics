# Contract: the `Tool use` table and section

The other lines of measure.py's output do not change; `--help` does not
change (no new option). Values below are the ones the `tool-use` fixtures
give ([quickstart.md](../quickstart.md)); the type order is the Agents
table's (cost share, then name), shown here only as an illustration.

## Default, `--all` and `--session` (`render_block`)

Right after the last Agents row, a blank line, then:

```text
Tool use
  type                      calls/task  multi-tool  bash reads/spawn  refused/spawn  classifier  guard  other
  feat-implementer                   3          0%               0.5              0           0      0      0
  feat-code-reviewer                           33%                 2              3           1      1      1
  feat-planner                                 50%                 0              0           0      0      0
  feat-shipper                                   -                 0              0           0      0      0
```

- Header: `f"  {'type':<24}{'calls/task':>12}{'multi-tool':>12}{'bash reads/spawn':>18}{'refused/spawn':>15}{'classifier':>12}{'guard':>7}{'other':>7}"`;
  rows the same widths, the type through `safe()`.
- No `runs` column, in every mode (the Agents table already gives it).
- `calls/task`: `fnum`, `-` for `feat-implementer` with no value; a blank
  cell (spaces) for any other type.
- `multi-tool`: `fpct`, `-` with no value.
- The five per-spawn columns: `fnum` (integer or one decimal); never `-`
  (0 when nothing was counted).
- In a median block the three causes are medianed separately from
  `refused/spawn`, so they need not add up to it.
- Then a blank line and the `Wall clock` block, as today.

## `--compare-since` (`render_compare`)

Right after the Agents section's last row, a blank line, then the same
head as the other sections and, per type in the Agents section's order,
the type line and one row per figure:

```text
Tool use                        before   since    diff
  feat-implementer
    calls/task                       3       -
    multi-tool                      0%      0%     0pp
    bash reads/spawn               0.5     0.5       0
    refused/spawn                    0       0       0
    classifier                       0       0       0
    guard                            0       0       0
    other                            0       0       0
  feat-code-reviewer
    multi-tool                     33%      0%   -33pp
    bash reads/spawn                 2       1      -1
    refused/spawn                    3       1      -2
    classifier                       1       1       0
    guard                            1       0      -1
    other                            1       0      -1
```

- Rows through the existing `line()` helper (indent 4, width `LABEL - 2`):
  `-` on a side with no value and no diff; `no runs` for a side with no
  run; diff `signed(fnum)`, `multi-tool` as `fpp`.
- `calls/task` row only under `feat-implementer`.

## What is never printed

No command, tool result or report text: only the counts above. The fixture
texts (commands, refused results, `Tasks done:` lines) hold `SECRET-`
sentinels that no output may contain.

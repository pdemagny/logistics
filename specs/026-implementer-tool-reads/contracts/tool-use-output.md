# Contract: measure's Tool use output

The only change to `measure.py`'s output is the Tool use table (normal,
`--all`, `--session`) and the Tool use section of `--compare-since`. Every
other line of every view stays byte for byte (checked by the full-golden
cases: only Tool use lines may differ in their diffs).

## Table (normal, `--all`, `--session`)

Format: `f"  {type:<24}{calls/task:>12}{cost/task:>11}{multi-tool:>12}{bash file reads/spawn:>23}{bash searches/spawn:>21}{refused/spawn:>15}{classifier:>12}{guard:>7}{other:>7}"`.

- `calls/task`: unchanged (implementer `fnum`, other types blank).
- `cost/task`: implementer `funits(cost_task)` (`-` when `None`); every
  other type `-`.
- `bash file reads/spawn`, `bash searches/spawn`: `fnum`; 0 for a type
  that never calls Bash.
- No `bash reads/spawn` column anywhere.

`tests/measure/expected/tool-use.txt` (`--session sess-tool-1`, with the
t13 commands of research R7) becomes:

```text
Tool use
  type                      calls/task  cost/task  multi-tool  bash file reads/spawn  bash searches/spawn  refused/spawn  classifier  guard  other
  feat-implementer                   3        540          0%                    0.5                  0.5              0           0      0      0
  feat-code-reviewer                            -         33%                      1                    1              3           1      1      1
  feat-planner                                  -         50%                      0                    0              0           0      0      0
  feat-shipper                                  -           -                      0                    0              0           0      0      0
exit 0
```

Derivation: implementer file reads (t11 `sed -n` + t13 `cat`) / 4 = 0.5,
searches (t11 `cd … && rtk grep` + t13 `find`) / 4 = 0.5, t11 `git
status` and t13 `awk`, `nl`, plain `sed` in neither; cost/task (10 + 5
calls × 180 units) / (3 + 2 tasks) = 540, t13 and t14 (no IDs) left out.
Reviewer t16: `cat` 1, `grep` 1.

Other tool-use goldens, implementer / reviewer / shipper / planner values
of the two new columns (file reads, searches) and `cost/task`:

| Case | implementer | code-reviewer | shipper | planner |
|------|-------------|---------------|---------|---------|
| `tool-use-na` (`--session sess-tool-2`) | 0, 0.5, `-` | 1, 0, `-` | 0, 0, `-` | absent |
| `tool-use-report` (median of both runs) | 0.2 (median 0.25, `.1f`), 0.5, 540 | 1, 0.5, `-` | 0, 0, `-` | 0, 0, `-` |

`tool-use-na`: t21 `ls` is a search, t22 `printf …` neither, t23 `head` a
file read.

## Compare section (`--compare-since`)

Per type, rows in this order, each `before since diff`:

```text
  feat-implementer
    calls/task                     …
    cost/task                      …
    multi-tool                     …
    bash file reads/spawn          …
    bash searches/spawn            …
    refused/spawn                  …
    classifier / guard / other     (unchanged)
```

`calls/task` and `cost/task` rows only under `feat-implementer`. `cost/task`
uses `funits` for its cells and its diff. `tool-use-compare`
(`--compare-since 2026-04-05`): implementer cost/task `540  -` (no diff),
file reads `0.5  0  -0.5`, searches `0.5  0.5  0`; reviewer file reads
`1  1  0`, searches `1  0  -1`; planner both `0  -`.

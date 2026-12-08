# Data model: measure's Tool use figures

All values are counts or ratios; no command, result or report text is
stored (FR-014).

## Agent (per spawn, from `parse_agent`)

| Field | Was | Now |
|-------|-----|-----|
| `bash_reads` | Bash calls whose first word is in `READ_WORDS` or `sed -n` | removed |
| `bash_file_reads` | - | Bash calls whose `bash_kind` is `file_read` (`cat`, `head`, `tail`, `sed -n`) |
| `bash_searches` | - | Bash calls whose `bash_kind` is `search` (`grep`, `rg`, `find`, `ls`, `wc`) |
| `tasks` | unchanged | task IDs of the last `Tasks done:` line, or `None` |
| `calls` | unchanged | the spawn's model calls (each with `tokens`, `model`) |

`bash_kind(command)`: strip leading whitespace, then any run of
`cd <dir> &&` and `rtk ` prefixes; the first word decides; `sed` counts as
a file read only when its second word is `-n`. A command in neither set
(`awk`, `nl`, plain `sed`, `git`, `printf`, …) returns `None`. A chained
command counts once.

## Type figures (per run, `run_figures` → `figs["types"][t]`)

| Key | Definition | Non-implementer |
|-----|------------|-----------------|
| `calls_task` | unchanged | `None` |
| `cost_task` | Σ `call_units` of the calls of the implementer spawns with `tasks` ≥ 1 / Σ their `tasks`; `None` when no such spawn | `None` |
| `file_reads` | mean of `bash_file_reads` over the run's spawns of the type (0 when none calls Bash) | same |
| `searches` | mean of `bash_searches` over the run's spawns of the type | same |
| `bash_reads` | removed | - |

## Aggregate (`aggregate`)

`TYPE_KEYS` = `spawns, calls, ctx_first, share, model_s, tool_s,
calls_task, cost_task, multi, file_reads, searches, refused,
classifier, guard, other`: each is the median over the runs with a
non-`None` value (`median` drops `None`), so a run without a task-listing
implementer spawn is left out of `cost_task`'s median as of
`calls_task`'s.

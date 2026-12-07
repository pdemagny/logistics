# Quickstart: validating the Tool use figures

## Prerequisites

Python 3.11 or later, git, mise. From the worktree root.

## Fixtures (`tests/measure/fixtures/tool-use/`)

Synthetic, never copied from a real transcript; every free-text field
(prompts, commands, file paths, result texts, report texts) holds a
`SECRET-` sentinel. Installed by `tests/measure/run.sh` like
`fixtures/edge`, under its own config dir (`$work/tool-use/projects`), with
cwds in the `app` repo, so no other case sees them. Each run is a `/feat`
run with a `feat-shipper` (finished).

**sess-tool-1** (before the compare date):

| Spawn | Calls | What it holds | Gives |
| --- | --- | --- | --- |
| implementer A | 10, each tool call alone | an early `Write` whose content has `Tasks done: T001`, then an `Edit` whose `new_string` holds `Tasks done: T010–T019 SECRET-e` (never read), a later `SubagentHandback` message with `Tasks done: T001–T003` (last wins: 3); Bash `cd SECRET-d && rtk grep SECRET-x` and `sed -n 1,5p SECRET-f` (reads), `git status SECRET-x` (not) | 10 calls, 3 IDs, 2 reads |
| implementer B | 5 | final text with `Tasks done: T004, T005, T005a (SECRET-note)` (`T005a` and the note count 0) | 5 calls, 2 IDs |
| implementer C | any | `Tasks done: n/a` | left out of calls/task |
| implementer D | any | `Tasks done: none` | left out of calls/task |
| feat-planner | 3 | [Read, Grep], [Read], text; no Bash | multi-tool 50%, bash reads 0 |
| feat-code-reviewer | 4 | [Bash `grep SECRET-a`, Bash `cat SECRET-b`] answered by a classifier refusal (`The server-side auto mode classifier gave no verdict for Bash: SECRET-…`) and a guard refusal wrapped in `<tool_use_error>` (`This session is isolated in the worktree SECRET-…`); [Bash `git status SECRET-c`] answered `Exit code 1` + SECRET text; [Read] answered by a tool input error, unrecognised (`<tool_use_error>File does not exist. SECRET-…`); text | multi-tool 33%, reads 2, refused 3 = 1/1/1 |
| feat-shipper | 1, text only | | multi-tool `-` |

Implementer calls carry at most one tool call each (multi-tool 0%);
bash reads/spawn = 2 / 4 spawns = 0.5. calls/task = (10 + 5) / (3 + 2) = 3.

**sess-tool-2** (since the compare date):

| Spawn | Calls | What it holds | Gives |
| --- | --- | --- | --- |
| implementer E | 3 | [Bash `ls SECRET-x`], [Edit], text with `Tasks done: n/a` | 1 read |
| implementer F | 3 | [Edit] whose `new_string` holds `Tasks done: T001 SECRET-g`, [Bash `printf 'Tasks done: T002 SECRET-h' > SECRET-f`] (not a read), text with no `Tasks done:` line | left out of calls/task: Edit and Bash inputs are never read |
| feat-code-reviewer | 2 | [Bash `head SECRET-y`] answered `Permission for this action was denied by the Claude Code auto mode classifier. SECRET-…`; text | reads 1, refused 1 (classifier) |
| feat-shipper | 1, text only | | multi-tool `-` |

calls/task `-` (no implementer spawn lists an ID in its own output; read
from F's Edit or Bash input it would be 3 / 1 = 3); implementer multi-tool
0/4 = 0%, reads (1 + 0) / 2 = 0.5.

## Cases (`mise run test:measure`)

Each new case runs with `CLAUDE_CONFIG_DIR=$work/tool-use`, checks no
output holds `SECRET-` and no traceback, then compares the `Tool use`
table or section only (from its title line to the next blank line or the
end) plus `exit <code>` with its golden file.

| Case | Command | Golden | Proves |
| --- | --- | --- | --- |
| `tool-use` | `--session sess-tool-1` | `expected/tool-use.txt` | SC-001, SC-002, SC-003, FR-006 (last line wins), FR-005 token rule (B's `T005a` and note count 0), FR-010 tool input error under `other` (reviewer's Read), US3 sc 3-4 |
| `tool-use-na` | `--session sess-tool-2` | `expected/tool-use-na.txt` | SC-004 (`calls/task` `-`), FR-006 (F's Edit and Bash inputs not read), US1 sc 6 |
| `tool-use-report` | default, from `app` | `expected/tool-use-report.txt` | medians: calls/task 3 (sess-tool-2 left out), shipper multi-tool `-`, reviewer refused (3 + 1) / 2 = 2 |
| `tool-use-compare` | `--compare-since <date between the runs>` | `expected/tool-use-compare.txt` | SC-005: before / since / diff per type, calls/task 3 / `-` with no diff, planner on one side only |

The existing goldens (`report`, `all`, `compare`, `compare-empty`,
`project`, `session`, `weights`, `weights-prices`, `left-out`) each gain the
table (or the compare section) with the existing fixtures' values: no
refusal, no Bash read (their commands start with `SECRET-`), no `Tasks
done:` line (`calls/task` `-` for the implementer, blank elsewhere),
`multi-tool` 0% for a type whose calls carry one tool, `-` for a type whose
calls carry none. `unknown-record` still matches `report.txt`.

The `docs` case also checks that `docs/use/configure/measure-your-runs.md`
names each of the seven columns and says that tool input errors count as
refusals under `other`.

## Run

```sh
mise run test:measure   # every case ok, no SECRET- in any output
mise run lint           # py_compile and the 3.11 syntax check of measure.py
mise run test:apm
mise run measure -- --session <a real /feat run id>   # eyeball: Tool use under Agents
```

Expected outcome: all cases `ok`; the eyeball run shows the table with no
traceback.

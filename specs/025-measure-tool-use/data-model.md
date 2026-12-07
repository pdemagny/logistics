# Data model: Tool use figures

All in `.apm/skills/feat/scripts/measure.py`. The new keys hold only
counts and flags; the command, result or report text a call is classified
from is never stored in them (FR-014). The agent dict's existing `recs`
(raw records) is unchanged: it stays until `_parse_session` pops it for the
first-request figures, as today.

## Agent (output of `parse_agent`), new keys

| Key | Type | From |
| --- | --- | --- |
| `bash_reads` | int | `Bash` tool_use blocks whose `command` is a read (research R4) |
| `refused` | dict `classifier`, `guard`, `other` -> int | `tool_result` blocks with `is_error: true`, classified (R1); `Exit code` results not counted; tool input errors under `other` |
| `tasks` | int or None | ID count (`id_list` tokens, unknown tokens 0) of the last `Tasks done:` line in the agent's text blocks, Write `content` and SubagentHandback `message`, never Edit or Bash inputs (R2, R3); None when no line |

Existing `calls` (each call's `tools` list of names) gives the tool calls
per model call. Set for every agent; only `feat-implementer` uses `tasks`.

Classification happens inside the record loop of `parse_agent` (assistant
records: after `calls.add`; user records: the `tool_result` blocks), so a
shape error there leaves the run out as `unexpected record shape`, like any
other.

## Per run, per type (`run_figures` -> `figs["types"][t]`), new keys

| Key | Value | None when |
| --- | --- | --- |
| `calls_task` | Σ len(calls) / Σ tasks over the type's spawns with `tasks` ≥ 1; only for `feat-implementer` | another type, or no spawn with an ID |
| `multi` | calls with ≥ 2 tools / calls with ≥ 1 tool, pooled over the type's spawns | no call of the type carries a tool |
| `bash_reads` | mean of the spawns' `bash_reads` | never (0 when no Bash) |
| `refused` | mean of the spawns' `classifier + guard + other` | never |
| `classifier`, `guard`, `other` | mean of the spawns' count of each cause | never |

## Aggregate (`aggregate` -> `agg["types"][t]`)

The seven keys are added to the keys medianed per type (`median()` drops
None, so a run with no value is left out of that figure's median, FR-011).
A median with no value left is None and prints `-`.

## Constants

- `IMPLEMENTER = "feat-implementer"` (the type after the `logistics:`
  prefix is cut, as the Agents table shows it).
- `READ_WORDS = ("grep", "rg", "cat", "head", "tail", "ls", "find", "wc")`
  plus `sed -n`.
- The refusal prefixes of research R1, in one tuple per cause.

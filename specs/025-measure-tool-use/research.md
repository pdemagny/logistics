# Research: measure reports calls per task, refused calls and how agents use their tools

All decisions below were checked against `measure.py` as of 77ad40b and,
for Claude Code's wording, against the error results in this machine's
agent transcripts (read-only, counts and prefixes only; nothing copied into
the fixtures).

## R1. What a refusal is, and its cause

**Decision**: an agent's `tool_result` block with `is_error: true` is
classified from the start of its text: the content string, or the text
blocks of a content list joined. Leading whitespace is dropped, then a
leading `<tool_use_error>`, then a leading `Error: `. Then:

| Text starts with | Counted as |
| --- | --- |
| `Exit code ` followed by a number | not counted: a Bash command that ran and exited non-zero |
| `The server-side auto mode classifier` | `classifier` (no verdict) |
| `Permission for this action was denied by the Claude Code auto mode classifier` | `classifier` (denied) |
| `This session is isolated in the worktree` or `This agent is isolated in the worktree` | `guard` |
| anything else | `other` |

`refused` is the sum of the three. Only the first 200 characters are
looked at; the text is a local variable of the classifier function and is
never stored or printed.

**Rationale**: the transcript gives no other signal: `toolUseResult` is a
string (`Error: <same text>`) for a refused call and for a failed command
alike, so only the text tells them apart. Bash's "ran and failed" form is
always `Exit code <n>`, the one form FR-010 excludes. The classifier and
guard wordings are the two most common error texts in agent transcripts
(about 1,100 and 850 here); the guard text also appears wrapped in
`<tool_use_error>`, hence the unwrapping. FR-010 asks that an unrecognised
refusal fall to `other` with no error: with this rule anything that is not
a command's exit falls there.

**Consequence**: tools that refuse their input (an Edit whose `old_string`
is not found, a Read of a missing file, a call to a tool that does not
exist, a Write before a Read) count under `other`: the call never ran.
Here they are about 250, against about 2,000 classifier and guard
refusals. Decided by the user at the design review (option (a)): they count
as refusals under `other`, stated in spec FR-010 and its Assumptions, and
said in `docs/use/configure/measure-your-runs.md`.

**Alternatives considered**:
- A closed list of "other" refusal wordings (user rejection, hook block,
  safety check), every other error not counted: an unrecognised refusal
  would be dropped, against FR-010.
- A list of tool input errors to exclude: an open list, worded by Claude
  Code and changing with it; and those calls are as wasted as a refused one.
- Using `toolUseResult`: same text for both cases, no structure.

## R2. Where the `Tasks done:` line is read

**Decision**: in each assistant record of an agent transcript: the text of
its `text` blocks, the `content` input of a `Write` tool_use and the
`message` input of a `SubagentHandback` tool_use (string values only). The
regex `(?m)^Tasks done:[ \t]*(.*)$` is applied to each, and the last match
in record order wins (FR-006). Edit and Bash inputs, every other tool
input, tool results and the prompt (user records) are never searched.

**Rationale**: the implementer writes its report with Write and hands back
its digest with SubagentHandback or as text; all are the agent's own
output, in order. Its prompt forbids writing files through the shell, so a
report never travels in a Bash heredoc. An Edit `new_string` or a Bash
command can hold a line starting `Tasks done:` when the implementer edits a
file that contains one (`feat-implementer.agent.md`, `step.sh`'s tests in
this repo), and as the last match it would override the real report line.
A Read of `tasks.md` or of an old report is a tool result and cannot be
taken for the agent's own report. A reformat writes the report again later,
so the last match is the current one.

**Alternatives considered**: every top-level string of every tool input
(the first plan; an edited file's line would win, design review D2); only
the final text message (misses a report handed back through a tool call);
only `Write` inputs (misses a report with no report path).

## R3. Counting task IDs

**Decision**: split the matched value on commas and whitespace
(`re.split(r"[ \t,]+", value)`, empty tokens dropped), as `id_list` does
(`${rest//,/ }` then word splitting). Each token is matched whole: first
`T([0-9]+)[–-]T?([0-9]+)`, counting `b - a + 1` (0 when `b < a`, as
`id_list`'s loop adds nothing), then `T([0-9]+)`, counting 1. Any other
token counts 0: `none` (which `id_list` skips), `n/a`, `T001a`, `T001.`,
the words of a trailing note (`T001 (and T002 partly)` counts `T001` and
`T002`, 2, since `(and` and `partly)` count 0), a spaced range
`T001 – T003` (counts 2: `T001`, `T003`, as `id_list` gives `1, ?–, 3`).
`id_list` keeps an unknown token as `?tok`; here it adds nothing. An empty
value or one with no ID gives 0, and a spawn with 0 is left out of
`calls/task` (FR-005). Only the count is kept.

**Rationale**: `step.sh`'s `id_list` reads the same line; using its tokens
and anchored patterns makes the count the run's own count of tasks done,
minus tokens it could not read, so the figure never disagrees with it on a
well-formed line.

**Alternatives considered**: a regex over the whole line,
`T(\d+)(?:\s*[–-]\s*T?(\d+))?` (the first plan; counts a `T` and digits
inside a word or note differently from `id_list`, design review D3);
comma-separated tokens counted as written (a range would count 1).

## R4. Bash read

**Decision**: for each `Bash` tool_use with a string `command`: strip
leading whitespace, then repeatedly drop a leading `cd <dir> &&`
(`<dir>` a word, or a single- or double-quoted string) or `rtk `, until
neither applies. The command is a read when its first word is `grep`,
`rg`, `cat`, `head`, `tail`, `ls`, `find` or `wc`, or its first two words
are `sed -n`. Matched literally: `/usr/bin/grep` and `command cat` are not
reads. Only the yes/no flag is kept (FR-014). A refused Bash read still
counts: it is a call made.

**Rationale**: FR-008 as written; the first word decides, so a chain counts
once.

## R5. Per-run figures and medians

**Decision**: per run and agent type:
- `calls/task` (feat-implementer only): sum of model calls of the spawns
  with at least one task ID / sum of their IDs; `None` when there is no
  such spawn.
- `multi-tool`: calls carrying 2+ tool calls / calls carrying 1+, pooled
  over the run's spawns of the type (a ratio of sums, as `calls/task`);
  `None` when no call carries a tool.
- `bash reads/spawn`, `refused/spawn`, `classifier`, `guard`, `other`: the
  mean over the run's spawns of the type; 0 when there is nothing to count.

Across runs: the existing `median()`, which drops `None` (FR-011). Each
column is medianed on its own, so `classifier + guard + other` need not add
up to `refused/spawn` in a median block; the docs say so.

**Rationale**: matches the Agents table (per run, then median over runs
holding the type) and the brief's rejection of a mean of per-spawn ratios.
A tool call count per call is already kept (`call["tools"]`); one record
per content block, no duplicated `tool_use` id across records (checked on
about 80,000 tool calls), so its length is the number of tool calls.

**Alternatives considered**: multi-tool as a mean of per-spawn shares
(weights a two-call spawn like a forty-call one).

## R6. Rendering

**Decision**: one `Tool use` table right after the Agents table in
`render_block` (so default, `--all` per repo and all repos, and `--session`
get it), types in the Agents order, no `runs` column. `calls/task` cell is
blank for any type but `feat-implementer`. In `render_compare`, a
`Tool use` section after Agents, same layout as Agents (type line, then one
row per figure, `calls/task` only for the implementer, `multi-tool` diff in
percentage points). See [contracts/tool-use-output.md](contracts/tool-use-output.md).

## R7. Tests

**Decision**: the new fixtures live in their own config dir,
`tests/measure/fixtures/tool-use/`, installed like `fixtures/edge`, so no
existing case selects them and the existing medians stay as they are. Four
new cases compare only the `Tool use` table or section (extracted from the
output) with a golden file; the existing goldens each gain the table with
the existing fixtures' values (0 refusals, 0 reads, `multi-tool` 0% or `-`,
blank or `-` `calls/task`).

**Rationale**: a full golden for the new runs would recompute wall clock,
first request and tokens that this feature does not touch; FR-016 asks for
goldens of the new table and section.

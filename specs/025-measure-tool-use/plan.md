# Implementation Plan: measure reports calls per task, refused calls and how agents use their tools

**Branch**: `measure-tool-use` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/025-measure-tool-use/spec.md` (issue #132)

## Summary

`measure.py` gains a `Tool use` table under the Agents table, one row per
agent type: `calls/task` (implementer only), `multi-tool`,
`bash reads/spawn`, `refused/spawn` and its split `classifier`, `guard`,
`other`. `parse_agent` classifies as it reads (each Bash command read or
not, each error result refused by cause or ran, tool input errors under
`other`, the last `Tasks done:` line of the agent's own report and its ID
count) and stores only counts in the new keys; `run_figures` turns them into
per-run figures per type, `aggregate` medians them like the Agents table,
and `render_block` / `render_compare` print the table and the compare
section. Tests add a separate fixture set with section-only goldens;
the existing goldens gain the table. The docs page describes each column.

## Technical Context

**Language/Version**: Python 3.11+ (`measure.py`), bash (`tests/measure/run.sh`), Markdown.

**Primary Dependencies**: none new; standard library only (`re`, `statistics` already imported).

**Storage**: N/A; reads Claude Code transcripts read-only.

**Testing**: `mise run test:measure` (synthetic fixtures, golden outputs, `SECRET-` sentinel check), `mise run lint` (py_compile, 3.11 syntax, shellcheck of `run.sh`), `mise run test:apm`.

**Target Platform**: any machine with Claude Code transcripts and Python 3.11+.

**Project Type**: a CLI script shipped with the `feat` skill.

**Performance Goals**: no measurable change: a prefix check per error result and per Bash call, one regex per assistant text.

**Constraints**: read-only, offline, no subprocess (constitution V, FR-015); the new keys hold no transcript text and none is ever printed (FR-014; the existing `recs` kept until the first-request figures are computed are unchanged); unknown shapes leave the run out, never crash.

**Scale/Scope**: one script (~150 lines added), one test runner, ~12 new fixture files, 4 new and 9 updated goldens, one docs page.

## Constitution Check

*GATE: checked before research and again after design.*

- **I. Thin coordinators**: not touched; no skill or agent prompt changes.
- **II. The user decides at gates**: not touched.
- **III. One source of truth**: the agent type name `feat-implementer` is a
  constant in `measure.py`, as `SHIPPER` is today; no size data involved.
- **IV. Fixed report formats**: no agent's report format changes; the
  script only reads the implementer's existing `Tasks done:` line, with
  `step.sh`'s `id_list` token rules (split on commas and whitespace, the
  same anchored `T<n>` and `T<a>–T<b>` patterns, ranges expanded); a token
  `id_list` marks unknown (`?tok`) counts 0 here.
- **V. Small and plain**: extends the one shipped Python script, standard
  library only, covered by its offline tests; no new script or file outside
  fixtures and goldens; the docs page is extended, not added.

Result: pass, before and after design.

## Design

Decisions and their reasons are in [research.md](research.md); the keys in
[data-model.md](data-model.md); the printed layout in
[contracts/tool-use-output.md](contracts/tool-use-output.md).

### measure.py

1. **Constants and classifiers** (near `SHIPPER`):
   - `IMPLEMENTER = "feat-implementer"`.
   - `bash_read(command) -> bool` (research R4): drop leading whitespace,
     then `cd <dir> &&` / `rtk ` prefixes in a loop; first word in
     `READ_WORDS`, or first two words `sed -n`.
   - `refusal(block) -> None | "classifier" | "guard" | "other"` (R1): text
     of the `tool_result` (string, or text blocks joined), first 200
     characters, whitespace / `<tool_use_error>` / `Error: ` stripped;
     `Exit code <n>` -> None; classifier and guard prefixes; else `other`,
     which takes tool input errors (Edit `old_string` not found, Read of a
     missing file, Write before Read) by decision (FR-010).
   - `task_count(text) -> int | None` (R2, R3): last `^Tasks done:` match in
     `text`, None when no match; else the value split with
     `re.split(r"[ \t,]+", value)`, each token `re.fullmatch`ed against
     `T([0-9]+)[–-]T?([0-9]+)` (counts `b - a + 1`, 0 when `b < a`) then
     `T([0-9]+)` (counts 1); any other token (`none`, `n/a`, `T001a`, a
     note's words) counts 0. Same patterns as `step.sh`'s `id_list`.
   The module docstring says the script reads the start of an error
   result, a Bash command's first words and the `Tasks done:` line to
   classify them, and stores only counts.
2. **`parse_agent`**: in its record loop, on an assistant record, for each
   `tool_use` returned by `calls.add`: a `Bash` with a string `command`
   adds to `bash_reads`. `task_count` runs on each `text` block, on the
   `content` input of a `Write` and on the `message` input of a
   `SubagentHandback` (string values only), and updates `tasks` when it
   matches; Edit, Bash and every other tool input are never searched
   (FR-006), so a `Tasks done:` line in a file the implementer edits is not
   read. On a user record, each `tool_result` block with `is_error: true`
   adds to `refused[cause]` when `refusal` gives a cause.
   `agent.update(...)` adds `bash_reads`, `refused`, `tasks`. Shapes go
   through `as_dict` / `as_str` / `blocks` as elsewhere, so an odd shape
   leaves the run out. The new keys hold only counts; the existing `recs`
   key is untouched (popped by `_parse_session`'s first-request step as
   today).
3. **`run_figures`**: per type, the seven keys of data-model.md
   (`calls_task` only for `IMPLEMENTER`, None otherwise).
4. **`aggregate`**: the seven keys join the medianed tuple.
5. **`render_block`**: after the Agents rows, `""`, `"Tool use"`, the
   header and one row per type in the Agents `order` (contract).
6. **`render_compare`**: after the Agents section, `head("Tool use")` and
   per type its line and rows through `line()`: `calls/task` (implementer
   only, `fnum`), `multi-tool` (`fpct`, diff `fpp`), then `bash reads/spawn`,
   `refused/spawn`, `classifier`, `guard`, `other` (`fnum`).

The coordinator's "failed tool calls" row and the Agents table are not
touched (FR-018).

### Tests (`tests/measure/`)

- `fixtures/tool-use/`: `sess-tool-1` and `sess-tool-2` with their agent
  transcripts and metas, as in [quickstart.md](quickstart.md), including
  `Tasks done:` lines inside Edit `new_string` and Bash inputs that must
  not be read, a malformed `Tasks done:` token, and a tool input error
  counted under `other`; installed
  under `$work/tool-use/projects` like `fixtures/edge`, made read-only.
- `run.sh`: a helper that runs a case under that config dir, fails on
  `SECRET-` or a traceback, extracts the `Tool use` table or section and
  diffs it, with `exit <code>`, against `expected/<case>.txt`; the four
  cases `tool-use`, `tool-use-na`, `tool-use-report`, `tool-use-compare`,
  each with its arithmetic in a comment like the existing cases. The
  `docs` case checks the page names the seven columns and says tool input
  errors count under `other`.
- `expected/`: the four new goldens; `report`, `all`, `compare`,
  `compare-empty`, `project`, `session`, `weights`, `weights-prices` and
  `left-out` gain the table or section with the existing fixtures' values
  (written from the fixtures, not from the script's output).
- `shellcheck` stays clean on `run.sh`.

### Docs (`docs/use/configure/measure-your-runs.md`)

Under "The figures", after **Agents**, a **Tool use** paragraph: one row
per type, figures per run then medians over runs holding the type; each
column defined (`calls/task` as a ratio of sums over implementer spawns
whose last `Tasks done:` lists IDs, read from the implementer's own report
(its text, Write content and handback message, never a file it edits),
ranges counted per task, tokens other than `T<n>` or a range counted 0,
`n/a`, `none` or absent left out; `multi-tool` pooled over the run's
spawns; `bash reads/spawn` with the prefix rule, the word list and its
accepted false positives `cat <<EOF > file`, `find … -exec`, `-delete`;
`refused/spawn` and the three causes, what each matches, a sentence that
tool input errors (an Edit whose `old_string` is not found, a Read of a
missing file, and similar) count as refusals under `other` because the
call never ran, that commands that ran and exited non-zero are not
counted, that the causes are medianed separately). `-` meaning. The
Comparing section mentions the `Tool use` section; Limits notes that the
refusal wording is Claude Code's and can change between versions
(unrecognised text counts as `other`). No new page, so no front matter or
index row.

## Project Structure

### Documentation (this feature)

```text
specs/025-measure-tool-use/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/tool-use-output.md
└── tasks.md             # next phase
```

### Source Code (repository root)

```text
.apm/skills/feat/scripts/measure.py
tests/measure/run.sh
tests/measure/fixtures/tool-use/app/sess-tool-1.jsonl (+ subagents/)
tests/measure/fixtures/tool-use/app/sess-tool-2.jsonl (+ subagents/)
tests/measure/expected/{tool-use,tool-use-na,tool-use-report,tool-use-compare}.txt   (new)
tests/measure/expected/{report,all,compare,compare-empty,project,session,weights,weights-prices,left-out}.txt   (updated)
docs/use/configure/measure-your-runs.md
```

**Structure Decision**: everything lives in the existing script, its
existing test runner and the existing docs page.

## Complexity Tracking

No constitution violation.

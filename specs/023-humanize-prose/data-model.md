# Data model: Humanize the prose logistics writes in a project

## Humanize setting (`.logistics.yml`)

- **Where**: the project's `.logistics.yml`, as committed on
  `origin/<default>` (read at setup by `preflight.sh`; `/tiny` reads the
  same blob with `git show`).
- **Form**: a column-0 line `humanize:` followed by a space or the end of
  the line, then a scalar. The first such line counts; indented lines
  never do.
- **Value**: on when the scalar, unquoted (`"…"` or `'…'`, an optional
  trailing ` # comment` after the closing quote) or with a trailing
  ` # comment` dropped, then trimmed, reads `on` in any case. Everything
  else is off: no file, no key, an empty value, `off`, `yes`, `true`, an
  unterminated quote, `humanize:on` (no space: not a key).
- **Accepted by `tracker.sh`**: a column-0 `humanize:` key with any value,
  repeated or not, is skipped by `parse_config` (no value check, no
  duplicate check). Nested `humanize:` stays an `unknown key` error
  (`unknown skill humanize (feat or fix)` under `gates:`), as any unknown
  nested key is today, so setup stops on it: it is never read, neither on
  nor off.

## State file field

- `- Humanize: on`, the header line after `- Gates:`, written by
  `state.sh init … 'Humanize=on'`. `Humanize=off` writes no line; another
  value is `state: error: Humanize must be on or off, not: <v>`. Not
  settable by `state.sh set` (fixed for the run, like `Gates`).
- `step.sh`: `F_HUM=off` at the top of the script (beside `F_GATES=none`)
  and again in `read_state`; `read_state` sets `F_HUM` = `on` for that
  line, `off` when the line is missing; any other value is `step: error:
  Humanize: <v> is not on or off`.

## `sizes.json` (source)

Row (both skills), new optional key:

| Key        | Type                                   | Rule |
| ---------- | -------------------------------------- | ---- |
| `humanize` | `{small, medium, large}` of `{model, effort}` | the row's spawn when humanize is on |

- A row holds `small`, `medium`, `large`, or `humanize`, or both. A row
  with only `humanize` is an **on-only row**: it runs only when on.
- New rows: `feat` `7f` (`Prose`, `feat-code-reviewer`, loads
  `humanizer`, `humanize` sonnet · medium at every size, no default
  sizes); `fix` `4e` (`Prose (lens 7f)`, `feat-code-reviewer`, `lens: 7f`,
  loads `humanizer`, the same `humanize` object).
- Ship rows (`feat` 8, `fix` 5) gain `humanize`: sonnet · medium at every
  size; their default sizes stay haiku · medium.
- `fix` lens set: `7a`–`7d` plus `7f`.

Groups, new optional variants:

| Skill.phase | Variant                | small                  | medium              | large                      |
| ----------- | ---------------------- | ---------------------- | ------------------- | -------------------------- |
| feat.7      | `humanize`             | `[7a,7b] [7c,7d,7e,7f]` | `[7a] [7b] [7c] [7d] [7e,7f]` | `[7a] [7b] [7c] [7d] [7e,7f]` |
| fix.4       | `humanize`             | `[4a,4b,4d,4e]`        | `[4a,4b] [4e]`      | `[4a] [4b] [4e]`           |
| fix.4       | `performance+humanize` | `[4a,4b,4d,4e]`        | `[4a,4b,4c] [4e]`   | `[4a] [4b] [4c] [4e]`      |

Validation (`sizes.py`):
- `feat` (strict): the default lists each row of the phase that has
  default sizes exactly once, and no on-only row; a `humanize` variant, when
  present, has all three sizes and lists each row of the phase exactly
  once.
- `fix` (loose): the default and `performance` list no on-only row;
  `humanize` and `performance+humanize`, when present, have all three
  sizes and list rows of the phase, each at most once.
- Allowed variant keys: `feat` `humanize`; `fix` `performance`,
  `humanize`, `performance+humanize`.

## `sizes.tsv` (generated)

```
# row	skill	row	agent	lens	size	variant	model	effort
# group	skill	phase	size	variant	rows	lenses	model	effort
```

- One `row` line per row, size and variant it has: `default` for the
  default sizes, `humanize` for the `humanize` object. Every existing row
  line gains `default` in the new column; nothing else in it changes.
- `group` lines: as today, plus the new variants; a group's model and
  effort are the strongest among its rows, each row's spawn taken from its
  `humanize` object under a humanize variant when it has one, else its
  default.

## Reviewer report section

- `Prose (7f):` a list section, present (`none` when empty) in every
  report whose lenses include 7f and absent from every other; items
  `"<first words of line a>": <tell> — at: <file>:<line or a-b> — fix:
  <the text replacing lines a-b> — rec: <rec>`. The quote is line a's
  first words as they stand in the diff, cut before any ` — `; `fix:` is
  one line, re-wrapped by the implementer to the surrounding lines'
  width.
- Merged ids `W1…`, printed after `R`, applied after `R` (last before
  `D`). The implementer re-finds lines a-b by the quote (at `at:` or
  within a few lines); when it no longer matches, the fix is not applied
  and the id is `reverted (quote not found)` in `Fixes (fix mode)`.

## Spawn block key

- `  skill humanizer: <absolute path to humanizer's SKILL.md>`, right after
  `continue:` in a reviewer group block whose lenses include 7f and in the
  ship block (`/feat` 8, `/fix` 5), only when `Humanize: on`. The path is
  in the main checkout's `.claude/skills` (the parent of the git common
  dir) or `~/.claude/skills`, never in the run's worktree (FR-021).

## State transitions

None new: the setting is fixed at `S init` and read on every `step.sh`
call; resume reads it from the state file.

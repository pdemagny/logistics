# Contract: `sizes.json`, `sizes.py` and `sizes.tsv`

Schema in [data-model.md](../data-model.md#sizesjson-source).

## `sizes.json` additions

```json
{"id": "7f", "label": "Prose", "agent": "feat-code-reviewer", "loads": ["humanizer"],
 "humanize": {"small": {"model": "sonnet", "effort": "medium"}, "medium": {"model": "sonnet", "effort": "medium"}, "large": {"model": "sonnet", "effort": "medium"}}}
```

- feat row 8 and fix row 5: `"humanize"` sonnet · medium at every size.
- fix row `4e`: as 7f with `"label": "Prose (lens 7f)"`, `"lens": "7f"`.
- `feat.groups.7.humanize`, `fix.groups.4.humanize`,
  `fix.groups.4."performance+humanize"` as in the data model's table.

## `sizes.py`

- `LENSES` gains `7f`.
- `check_row`: the default sizes are optional when `humanize` is present
  (`<where>: needs small, medium and large, or humanize`); `humanize`
  holds exactly the three sizes, each checked like a default size.
- `check_groups`: the variant keys and rules of the data model, with
  messages in the existing style (`<where>: must list each of … exactly
  once`, `<where>: <id> runs only with humanize`, `<where>: missing` for a
  humanize variant without a size).
- `tsv()`: the `variant` column in `row` lines and the header comment;
  `humanize` row lines after a row's `default` lines; group lines for the
  new variants, after `performance`'s, each row's spawn per variant.
- `feat_matrix`, `fix_matrix`: one table line per row's default sizes
  (as today), then, for a row with `humanize`, a line `<id> | <label>,
  humanize on | <agent> | …`; an on-only row has only that line. `huge` is
  `—` on it.
- `agents_table`: from default sizes only; an on-only row is skipped.
- `d2()`: only rows with default sizes (the default groups never name an
  on-only row), so `docs/img/models.svg` is unchanged.

## Generated files

- `.apm/skills/feat/sizes.tsv`: every `row` line gains `default` before
  its model; new `humanize` row lines for feat 7f, feat 8, fix 4e, fix 5;
  new group lines (feat 7 `humanize` ×3 sizes; fix 4 `humanize` and
  `performance+humanize` ×3 sizes).
- `docs/workflow.md` matrices: new lines `7f | Prose, humanize on`,
  `8 | Ship, humanize on`, `4e | Prose (lens 7f), humanize on`,
  `5 | Ship, humanize on`; the agents table unchanged.
- `.apm/skills/brief/SKILL.md` row 1 sentence unchanged; `models.svg`
  unchanged.

## Hand-written text that moves with it (same commit as the groups)

- `docs/workflow.md`, `/feat` "Phase 7 reviewers": with `humanize: on`,
  lens 7f joins 7e's reviewer (small 7c+7d+7e+7f; medium and large 7e+7f
  after 7d's cuts), the shipper runs on sonnet · medium; `/fix` "Phase 4
  reviewers": with `humanize: on`, 4e (lens 7f) joins the small reviewer
  and runs as its own reviewer at medium and large, with or without the
  performance set (`humanize` and `performance+humanize` in
  `fix.groups`).
- `docs/usage.md` Tuning: the `row` line for the phase, size and variant
  (`default`, or `humanize` for a spawn with `humanize: on`).
- `.apm/skills/feat/references/rebase.md` model and effort: the
  `default` row line (its last two fields, as now).
- Hand-written lines the setting makes false, one clause each:
  `docs/workflow.md`'s "Ship on Haiku" bullet and the "Opus where
  judgment decides, Sonnet for the routine work, Haiku to ship" sentence
  beside the matrix, and `docs/design.md`'s "the only phase on Haiku":
  shipping is on Haiku unless `humanize: on`, which moves it to Sonnet;
  `docs/workflow.md`'s `/fix` "Phase 4 reviewers" count: with `humanize:
  on`, one more reviewer (4e) at medium and large, 4e inside the one
  reviewer at small. `docs/img/models.svg` and its alt text stay as they
  are (they draw the default sizes).

## Tests (`tests/sizes`)

- The fixture and expected outputs follow the new data (`UPDATE=1`, then
  reviewed): row lines with `default`, the humanize row and group lines,
  the matrix lines.
- Refusals: an on-only row in a feat default group; a feat `humanize`
  variant missing a size, or missing a row; an on-only row in a fix
  `performance` group; a `humanize` object missing a size; a row with
  neither default sizes nor `humanize`; an unknown variant key.
- `--check` after `mise run diagrams` reports nothing (no drift).

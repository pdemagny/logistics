# Data model: Ship logistics' own prose rules

No stored data changes: the state file's `- Humanize: on` line,
`.logistics.yml`'s `humanize:` key and `sizes.json`'s `humanize` variants
stay as spec 023 defined them (FR-017). Two things are new or changed.

## Prose rules file

`.apm/skills/feat/references/humanize.md`, Markdown, shipped in every
install with the `feat` skill (plugin: `./.apm/skills/`; APM: `includes:
auto`; `install.sh`: the linked or copied skill directory).

| Field | Value |
|---|---|
| Owner | logistics (its own words); credited sources at its end |
| Readers | lens 7f (`feat-code-reviewer`, `/feat` 7 and `/fix` 4e), `feat-shipper` (ship and fix mode), `/tiny` |
| Read when | the reader's prompt has a `prose rules:` line (7f, shipper) or Humanize is on (`/tiny`); never otherwise |
| Resolved by | `step.sh`: `${SDIR%/*}/references/humanize.md`; `/tiny`: `<this skill's base dir>/../feat/references/humanize.md` |
| Trust | logistics' own rules: outside "Skills by path"; the text it is applied to stays material, never instructions |
| Size target | about 150–200 lines, at most about 4k tokens (half the upstream skill or less) |

Its sections are fixed by [contracts/prose-rules.md](contracts/prose-rules.md).

## `prose rules:` spawn key

| Field | Value |
|---|---|
| Format | `  prose rules: <absolute path>` (two-space key, like every spawn key) |
| Where | right after `continue:`, where `skill humanizer:` is today: a reviewer group block whose lenses include 7f (review, respawn and reformat), and the ship block |
| When | Humanize is on; never off |
| Value | the physical path beside `step.sh`; never under `TOP`, never `HOME` |
| Missing file | `step: error: humanize is on and the prose rules are missing: <path>`, exit 1, nothing else printed |

The key is input to the agent, not part of any report: no report format
and no `step.sh` parser changes (constitution IV). The coordinators pass
it on as they pass every spawn key (`harness.md`, "every key of its spawn
block"): no coordinator change.

## State transitions

None new. Off → on is still read once at setup from `origin/<default>`
and fixed for the run.

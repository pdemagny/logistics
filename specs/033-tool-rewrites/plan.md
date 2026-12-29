# Implementation Plan: A review puts back files that tools rewrite by themselves, and goes on

**Branch**: `tool-rewrites` | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md) | **Issue**: #168

**Input**: Feature specification from `specs/033-tool-rewrites/spec.md`

## Summary

A new `state.sh put-back <state file> <token>` compares the worktree with the
review's snapshot, puts back (or removes) each listed file that was clean when
the review started, and prints one line per file handled. `step.sh`'s
`snap_check` calls it right before `state.sh unchanged`, which stays as it is:
its second look at the worktree finds what is left (unlisted paths, listed
files that were already changed, failed put-backs) and stops the run exactly
as today. So a put-back that worked is indistinguishable from an unchanged
worktree, lens 7e included, and `unchanged`'s 10-path limit applies only after
the listed files are gone.

The list comes from `review:` `tool-rewrites:` in `.logistics.yml`, along the
path `tdd:` already takes: `tracker.sh` parses and refuses, `preflight.sh`
prints `tool rewrites: [...]` when the file sets it, the coordinator shows it
and passes it to `state.sh init`, which writes a `- Tool rewrites:` header
field. No field means the default, `[go.work.sum]`: that covers a project with
no setting and a run started before this feature.

## Technical Context

**Language/Version**: Bash 3.2 or later (`tracker.sh`, `preflight.sh`,
`state.sh`, `step.sh` and their tests); Markdown prompts and docs

**Primary Dependencies**: git, already required; none added

**Storage**: one optional state file header field, `- Tool rewrites: [...]`;
one Log line per file handled; one `<token>.absent` file beside each saved
manifest (the listed files not on disk at the snapshot)

**Testing**: `tests/tracker`, `tests/preflight`, `tests/state`, `tests/step`;
`mise run lint`, `mise run test:apm`

**Target Platform**: Claude Code on macOS and Linux; plugin, APM and
`install.sh` installs

**Project Type**: Claude Code skill package (prompts plus offline-tested
shell scripts)

**Performance Goals**: one more `git status` and hash pass per reviewer batch
(none when the list is `[]`)

**Constraints**: Bash 3.2, no jq, no Python, `shellcheck` clean; no new
coordinator command; `harness.md` free of `/feat`-only words; existing step,
state, tracker and preflight goldens unchanged, except the `tracker.sh` usage
line, which gains the new subcommand

**Scale/Scope**: 4 scripts, 2 skills, `harness.md`, 1 new docs page, 5 edited
docs pages, 4 test suites

## Constitution Check

*GATE: passed before Phase 0; re-checked after Phase 1: pass.*

| Principle | Check |
|---|---|
| I. Thin coordinators | Pass: the work is inside the existing `step.sh` call. The coordinators only show one more setup line and pass one more `init` argument, as for `tdd:`. |
| II. The user decides at gates | Pass: only listed files that were clean are handled, each is logged; every other change still stops the run. |
| III. One source of truth | Pass: the path rules live only in `tracker.sh`, the default list and the field's reading only in `state.sh`; the rule both skills share goes once in `harness.md`. |
| IV. Fixed report formats | Pass: no agent report changes. |
| V. Small and plain | Pass: no new script, file or dependency; a new `state.sh` subcommand with offline tests. |

## Design

Details: [contracts/setting.md](contracts/setting.md) (key, refusals, setup
output), [contracts/put-back.md](contracts/put-back.md) (the subcommand, its
safety rules, `step.sh`'s use of it), [data-model.md](data-model.md) (state
file field, Log line). Reasons: [research.md](research.md).

### `tracker.sh`

- `parse_config` learns `review:` (takes no value) and, under it,
  `tool-rewrites:`. The value is checked there, where the line number is
  known, so every subcommand that parses the file refuses a wrong one. Control
  and invisible format characters (the existing `INVISIBLE` array) are among
  the refusals, so the list setup shows is the list that is matched.
- `cmd_tool_rewrites`, subcommand `tool-rewrites` (config on stdin, no `gh`,
  no repo), prints `tracker: tool-rewrites default` or `tracker:
  tool-rewrites [<path>, <path>]`.
- The header comment and both usage lines name it.

### `preflight.sh`

- `step_rewrites`, called after `step_tdd` in the `brief` and `issue |
  symptom` branches: same shape as `step_tdd`, `CFG_TEXT` through
  `tracker.sh tool-rewrites`. `default` or no file prints nothing; a list
  prints `tool rewrites: [...]`, in `tdd:`'s slot, after it.

### `state.sh`

- `init` takes `Tool rewrites=<list>` and writes `- Tool rewrites: <list>`
  after the `TDD:` line, only when given. `set` refuses the field, like
  `Gates`, `Humanize` and `TDD`.
- `snapshot` also saves which listed files are not on disk, ignored or not:
  `put-back` deletes no other. `unchanged` removes it with the manifest.
- `put-back <state file> <token>`: see the contract. It never removes the
  saved manifest, since `unchanged` reads it next.

### `step.sh`

- `snap_check` first runs `st put-back "$SF" "$A_SNAP"`, turns each printed
  line into `- [!] tool rewrite: <line>`, queues those Log lines, then runs
  `unchanged` as today.
- `reformat_keys` steps over `- [!] tool rewrite: ` lines. Without this, a
  put-back during a reformatted batch would hide the `reformat 1 of 1` line
  before it, and the same report would get reformat turns without end.
- `die` writes the put-back lines not yet logged before its own `- [!] step:`
  line, and `commit` clears them once its `log` call succeeded. A later error
  in the same call (a missing diff base, a failed write) would otherwise lose
  them: the retry finds a clean worktree and has nothing to log.

### Skills and `harness.md`

- `harness.md`: a **Tool rewrites** paragraph after **TDD** (the line shown
  at setup, the `S init` argument, fixed for the run, what `step.sh` does
  after each batch of reviewers); the state file template's optional line;
  `put-back` in the list of commands a coordinator never runs.
- `feat/SKILL.md` and `fix/SKILL.md`: `tool rewrites:` among the kept keys,
  shown at the board check, passed to `S init` as `['Tool rewrites=<tool
  rewrites:>']`.

### Docs

- New `docs/use/configure/tool-rewrites.md`, "Files your tools rewrite"
  (weight 47): the key, the default, `[]`, what is put back and what is
  removed, what it never does (FR-005, FR-006), refused values, that an older
  logistics refuses `review:` and stops at setup, committing and pushing it.
  Written from the user's side (no script or agent names).
- `docs/use/configure/_index.md`: its table row, and the `**For**:` sentence.
- `docs/use/configure/board-tracking.md`: the sentence listing the other keys
  the file accepts.
- `docs/develop/workflow/_index.md`: the snapshot paragraph (a listed file is
  put back first) and the settings paragraph list.
- `docs/develop/workflow/state-file.md`: the field and the Log line.
- `docs/develop/design-notes.md`: the read-only reviewers bullet.

No diagram, `sizes.json` or agent file changes.

## Requirement coverage

| Requirement | Where |
|---|---|
| FR-001, FR-005, FR-006, FR-007 | `state.sh put-back` (rules 1 to 6 of the contract), then `unchanged` |
| FR-002 | `snap_check`'s Log lines, `die`'s flush |
| FR-003, FR-004, FR-008 | `put-back` works on whole manifests; `unchanged` runs after it |
| FR-009 | inside `snap_check` |
| FR-010, FR-011 | `tracker.sh` `parse_config` |
| FR-012 | `preflight.sh` `step_rewrites`; both skills; `harness.md` |
| FR-013 | the state file field; `state.sh`'s default when it is missing |
| FR-014 | nothing printed, written or logged without a key or a put-back |
| FR-015 | `docs/use/configure/` |

## Tests

- `tests/tracker`: each accepted form (bare, quoted, comment, spaces, `[]`,
  `[ ]`, no key, `review:` alone, beside the other sections), each refusal of
  the contract with its line and hint (one with an invisible format character,
  U+202E, printed as `?`), `check` accepting the section, usage.
- `tests/preflight`: the stub `tracker.sh` gains the subcommand, as for
  `tdd`; no file, default, a list, `[]`, a refused value; one case with the
  real `tracker.sh`.
- `tests/state`: `init` and `set` with the field; `put-back`: modified,
  staged, deleted, mode change, `git rm --cached`, created, created and
  staged, dirty before (modified, staged, deleted, untracked) and changed
  again, unlisted, more than 10 paths, `[]`, missing field, malformed field,
  unknown token, leaf symlink, leaf directory with a file in it, symlinked
  parent, `.git/index.lock` present with a modified listed file and with a
  created one (both left as they are, no line printed, named by
  `unchanged`), `.gitignore` changed, an ignored listed
  file there before (force-added, `.git/info/exclude` edited, a self-ignored
  `.gitignore` removed), a created one still removed, no missing record, a path
  listed after the snapshot, a `post-checkout` hook that must not run; the manifest is kept and
  `unchanged` gives the expected answer after each.
- `tests/step`: `/feat` small and medium code review (7, then 7e), 7e, design
  review, `/fix` code review; a created listed file (removed, logged, the run
  goes on) and a deleted one (restored, logged, the run goes on); listed and
  unlisted together (only the unlisted
  named); more than 10 listed and unlisted paths; dirty before; a put-back
  that fails; `[]`; no field; a list kept over `resume`; put-back with a
  reformat turn, and again on the reformatted call (hard, no second
  reformat); put-back with a failed report check; an error after the put-back
  whose retry leaves exactly one Log line per file.

## Project Structure

### Documentation (this feature)

```text
specs/033-tool-rewrites/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── setting.md
│   └── put-back.md
└── tasks.md             # phase 5
```

### Source Code (repository root)

```text
.apm/skills/feat/
├── SKILL.md
├── references/harness.md
└── scripts/
    ├── tracker.sh
    ├── preflight.sh
    ├── state.sh
    └── step.sh
.apm/skills/fix/SKILL.md
docs/use/configure/{tool-rewrites,_index,board-tracking}.md
docs/develop/design-notes.md
docs/develop/workflow/{_index,state-file}.md
tests/{tracker,preflight,state,step}/
```

**Structure Decision**: no new code file; each script keeps its role (parse,
set up, own the state file and the snapshot, decide).

## Suggested order

1. `state.sh` (`put-back`, the field) and `step.sh` with the default list:
   User Stories 1 and 2, testable with no setting.
2. `tracker.sh`, `preflight.sh`, the skills and `harness.md`: User Story 3.
3. Docs.

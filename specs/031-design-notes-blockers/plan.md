# Implementation Plan: Design problems are notes or blockers, and only blockers stop the run

**Branch**: `design-notes-blockers` | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/031-design-notes-blockers/spec.md` (issue #162)

## Summary

In story and fix mode the implementer's `Design problems:` becomes a list
whose items start with `note:` or `blocks:`; `step.sh`'s validator sends
anything else to the existing reformat turn. `dec_feat_6` and `dec_fixes`
read the list through one shared helper: a blocker adds the reason `design
problem` (or, after a story with TDD on, `guard failed`) before any retry;
notes never stop, unless a story has one and the new `gates:` cell
`feat.6.design-note` is `hard`. `step.sh` prints the count (`design notes:
<n>`) and each item (`design problem: …`), logs the notes of a report that
goes on under a `- [x] <N> notes — <source>: <n>` entry, and the notes a gate
shows as `note shown:` sub-lines. `state.sh review-summary` lists the first
kind minus the second under **Decided without asking**, also when code
review was skipped, each note's text as a code span. On a `/fix` security bug
only the source and the count are logged, and text logged before the bug was
known to be one is removed. `tracker.sh` accepts `design-note` under `gates.feat.implement`
only.

## Technical Context

**Language/Version**: Bash 3.2 or later (`step.sh`, `state.sh`,
`tracker.sh`); Markdown prompts and docs

**Primary Dependencies**: none new

**Storage**: the state file's Log (one new entry form, two sub-line forms)
and its `- Gates:` header (one new token); `.logistics.yml` on
`origin/<default>`

**Testing**: `tests/step`, `tests/state`, `tests/tracker`,
`tests/preflight`; then `mise run lint`, every `mise run test:*` and `mise
run test:apm` ([quickstart.md](quickstart.md))

**Target Platform**: Claude Code sessions running `/feat` and `/fix` (Linux,
macOS `/bin/bash` 3.2); the `check` workflow

**Project Type**: prompt package (skills and subagents) with helper scripts

**Performance Goals**: no extra coordinator turn, tool call or spawn; one
walk over the Log per story or review-fix boundary

**Constraints**: Bash 3.2, no jq, no Python, shellcheck clean; coordinators
stay thin; harness.md free of the words `mise run lint` bans; report text is
data, printed or logged only after a fixed key, on one line

**Scale/Scope**: `step.sh` (~130 lines), `state.sh` (~70), `tracker.sh`
(~20), one agent, `tdd.md`, harness.md, two skills, seven docs pages, four
test suites; ~35 tasks

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | stop, count, record and listing are decided in `step.sh` and `state.sh`; the coordinators only show the lines printed | pass |
| II. The user decides at gates | every `blocks:` line stops, now after review fixes too, and no setting lifts it; a note that passes is listed in the PR the user merges | pass |
| III. One source of truth | reason names once in `tracker.sh`; the canonical-token check in its two existing copies (`state.sh`, `step.sh`); the gate text both skills share once in harness.md | pass |
| IV. Fixed report formats | the implementer's format, `step.sh`, `tests/step`, `tdd.md` and the skills change in one commit | pass |
| V. Small and plain | no new file in `.apm/`; helpers inside existing scripts; offline tests for each path | pass |

Distribution: `plugin.json`, `apm.yml`, `install.sh` and `sizes.json`
unchanged. No diagram names the stop reason, so `docs/img` is unchanged.

Post-design re-check: pass. No service, dependency, permission or network
exposure added. Size trigger: none.

## Project Structure

### Documentation (this feature)

```text
specs/031-design-notes-blockers/
├── plan.md            # this file
├── research.md        # decisions R1–R13
├── data-model.md      # problem, note, blocker; live notes; Log lines
├── quickstart.md      # validation
├── contracts/
│   ├── gates.md       # report format, decisions, output, Log, PR list
│   ├── config.md      # design-note in .logistics.yml, tokens, refusals
│   └── prompts.md     # agent, tdd.md, harness, skills, docs
└── tasks.md           # phase 5
```

### Source code (repository root)

```text
.apm/skills/feat/scripts/step.sh       # schema/validate; problems helpers; dec_feat_6, dec_fixes, dec_fix_1, do_answer, show_gate; commit; reason_cell; canon_gates
.apm/skills/feat/scripts/state.sh      # canon_gates; review-summary's notes; redact-notes
.apm/skills/feat/scripts/tracker.sh    # design-note: phase_reasons, gate_reason, cmd_gates
.apm/agents/feat-implementer.agent.md  # labels, format block, reformat rule
.apm/skills/feat/references/tdd.md     # each story and review-fix case labelled
.apm/skills/feat/references/harness.md # design notes: and design problem: lines, blocker advice
.apm/skills/feat/SKILL.md              # phases 6 and 7 (review fixes)
.apm/skills/fix/SKILL.md               # phase 4, the review fixes' gate
docs/use/configure/gates.md            # the key, refusals, never configurable
docs/use/configure/write-tests-first.md # a guard that does not hold: blocks:
docs/use/run/answer-a-gate.md          # answering a blocker
docs/develop/workflow/_index.md        # phase 6 row, gates table, in the Log
docs/develop/workflow/feat-phases.md   # phases 6 and 7
docs/develop/workflow/fix.md           # review fixes
docs/develop/workflow/state-file.md    # Log lines, the token
tests/step/                            # run.sh, implementer fixtures, goldens
tests/state/run.sh, tests/tracker/run.sh, tests/preflight/run.sh
```

**Structure Decision**: no new file outside `specs/` and test fixtures.
`preflight.sh` and `ship.sh` need no change: the first passes `gates shown:`
through, the second already prints whatever `review-summary` gives.

## Design

Details: [contracts/gates.md](contracts/gates.md),
[contracts/config.md](contracts/config.md),
[contracts/prompts.md](contracts/prompts.md),
[data-model.md](data-model.md), [research.md](research.md).

- **Report (FR-001–FR-007; R1, R2)**: `schema implementer` makes `Design
  problems` type `L` in story and fix mode and leaves it type `1`, optional,
  in bug and rebase mode. `validate` calls `problems_want` in story and fix
  mode: an item is `note: <text>` or `blocks: <text>`, and a `note:` item that
  holds `guard failed` anywhere, in any case, is refused. A refused line takes `bad_reports` as today: one
  reformat, then the `unparsable:` hard gate.
- **Reading (R3)**: `problems_read <phase> <source>` sets the blockers, the
  failed-guard flag, the report's distinct notes and the **live** notes (the
  earlier attempt's first, then the new ones), using `live_notes`, which
  walks the Log (data-model.md, Live notes).
- **Story gate (FR-008–FR-011, FR-017, FR-020)**: `dec_feat_6` adds the
  blocker's reason first. With a blocker, failing checks add `checks fail: …`
  and no retry. Otherwise the retry is today's. Unless the verdict is that
  retry, a live note under a `hard` cell adds `US<n>: design-note: hard`.
- **Review fixes (FR-008, FR-009, FR-012)**: `dec_fixes` adds `design
  problem` in both skills, and `/feat`'s retry is skipped then. Notes add no
  reason. The gate's answers are unchanged.
- **Record (FR-013–FR-018; R4–R7)**: a verdict that goes on (retry included)
  logs a notes entry before its own line; a hard gate logs `note shown:`
  sub-lines for every live note, also when the report itself did not parse.
  An answer to an overridden soft gate logs them too. With `/fix` and
  `security_bug`, one count-only line replaces the text.
- **A bug that becomes a security bug (FR-018; R12)**: `dec_fix_1` reads the
  parsed report's risk area; when it names security or is missing, `commit`
  runs the new `state.sh redact-notes` before its Log lines.
- **Gate shown again (R8)**: `show_gate` prints the record's `design
  problem:` lines, so `resume` shows each blocker too.
- **PR list (FR-014–FR-018, FR-027; R6, R13)**: `review-summary` collects the
  notes entries, dedupes by text, removes the shown ones, and appends the rest
  to **Decided without asking**, each text as a code span, whatever `back to`
  follows; after `Code review was skipped.` the group follows a blank line.
- **Setting (FR-019–FR-022; R9)**: contracts/config.md. The token is
  `feat.6.design-note[.<size>]=<v>`; `gate_cfg` can't match it, so the size
  reason's cells are unaffected. `reason_cell` gains an optional phase.
- **Prompts and docs (FR-005, FR-007, FR-010, FR-011, FR-013, FR-023, FR-024,
  FR-028)**: contracts/prompts.md. The coordinator gives the blocker to the
  agent that redoes the work, never overrides because of a note, and names
  the source of each count.

## Testing

- `tests/step`: the cases of quickstart step 2. Fixtures `story-design.md`
  and `story-guard-failed.md` move to the list form; new `story-notes.md`,
  `fix-notes.md`, `fix-blocks.md`. Two existing cases change on purpose:
  "another design problem and a failing check" and "tdd off: … a guard
  failed line and a failing check" now stop at once (`design problem` and
  `checks fail`) instead of retrying.
- `tests/state`: `init` takes `feat.6.design-note=hard` and refuses it on
  any other phase, under `fix`, before `feat.6`, or plain beside a size;
  `review-summary` and `redact-notes` cases of quickstart step 3; existing
  goldens unchanged.
- `tests/tracker`: accepted forms; a refusal under each other `/feat` phase
  and each `/fix` phase; any other key under `implement` still refused.
- `tests/preflight`: `gates shown: implement.design-note=hard` through the
  real `tracker.sh`; one refusal with its line.

## Known limit

On a `/fix` security bug the Log holds no note text (FR-018), so `step.sh`
can't recognise a note repeated word for word after a `back to`: the new
report's distinct notes are counted as they are (R7), and the PR lists both
counts. For the same reason, a note removed by R12 still counts when a later
gate had shown it.

## Order

1. Report, decisions and record in `step.sh` with `tests/step`, together
   with the implementer, `tdd.md`, harness.md and both skills (principle IV).
2. `review-summary`, `redact-notes` with its call in `step.sh`, their tests.
3. `design-note`: `tracker.sh`, both `canon_gates`, the story reason, their
   tests and `tests/preflight`.
4. Docs, `mise run lint`, every suite.

Subjects start `feat`, written for users; `Closes #162` only in the PR body.

## Complexity Tracking

No constitution violation; nothing to justify.

# Implementation Plan: `/fix`'s assessment stops only for a real decision, and each project sets which reasons stop

**Branch**: `assess-reasons` | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/034-assess-reasons/spec.md` (issue #163)

## Summary

The assessor's report gains a required `Assumptions:` list and a reason on
`Preferred remediation:`. In `step.sh`, `assess_reasons` stops on a
question, a public behaviour change and a large size by default, no longer
on a medium size or several remediations; four new `gates: fix: assess:` keys
and `size` move those, and none lifts a safety reason. The boundary prints
what a gate shows and logs what was decided in #162's notes format, under `1
notes — assessment`. An answered gate resolves each `question:` against the
assumptions and questions shown, takes the recommended answer of the rest,
and logs the result, which `fix_lists` gives to every phase 2 spawn and to
the review fixes. `state.sh review-summary` lists what no gate showed since
the latest "back to 1". On a security bug the Log holds counts and the texts
stay in the git-ignored `reports/`.

## Technical Context

**Language/Version**: Bash 3.2 or later (`step.sh`, `state.sh`,
`tracker.sh`); Markdown prompts and docs

**Primary Dependencies**: none new

**Storage**: the state file's Log (one notes entry, two record lines) and its
`- Gates:` header (four new tokens on `fix.1`); `reports/1-answers.in.md`,
security bugs only, never committed; `.logistics.yml` on `origin/<default>`

**Testing**: `tests/step`, `tests/state`, `tests/tracker`,
`tests/preflight`; then `mise run lint`, every `mise run test:*` and `mise
run test:apm` ([quickstart.md](quickstart.md))

**Target Platform**: Claude Code sessions running `/fix` (Linux, macOS
`/bin/bash` 3.2); the `check` workflow

**Project Type**: prompt package (skills and subagents) with helper scripts

**Performance Goals**: no extra coordinator turn, tool call or spawn; one
turn and one wait fewer on a run with nothing to decide

**Constraints**: Bash 3.2, no jq, no Python, shellcheck clean; coordinators
stay thin; `harness.md` untouched; report and user text is data, printed or
logged only after a fixed key, on one line

**Scale/Scope**: `step.sh` (~190 lines), `state.sh` (~60), `tracker.sh`
(~15), three agents, `tdd.md`, `/fix`'s skill, six docs pages, four test
suites; ~40 tasks

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | reasons, matching, logging and listing are in `step.sh` and `state.sh`; `/fix` shows the lines printed | pass |
| II. The user decides at gates | every real decision still stops by default; every safety reason stops whatever is configured; what goes on is listed in the PR the user merges | pass |
| III. One source of truth | the key names once per script, the existing copies extended (scripts can't source each other); no size or model data changes | pass |
| IV. Fixed report formats | the assessor's format, `step.sh`, `tests/step`, the implementer and the skill change in one commit | pass |
| V. Small and plain | no new file in `.apm/`; #162's helpers reused; offline tests for each path | pass |

Distribution: `plugin.json`, `apm.yml`, `install.sh` and `sizes.json`
unchanged. No diagram names this gate, so `docs/img` is unchanged.

Post-design re-check: pass. No service, dependency, permission or network
exposure added. Size trigger: none.

## Project Structure

### Documentation (this feature)

```text
specs/034-assess-reasons/
├── plan.md            # this file
├── research.md        # decisions R1–R17
├── data-model.md      # items, entries, Log lines, matching, lists, tokens
├── quickstart.md      # validation
├── contracts/
│   ├── gates.md       # report fields, reasons, output, answers, state.sh
│   ├── config.md      # the keys in .logistics.yml, refusals, tokens
│   └── prompts.md     # agents, tdd.md, the skill, docs
└── tasks.md           # phase 5
```

### Source code (repository root)

```text
.apm/skills/feat/scripts/step.sh       # schema/validate; assess helpers; assess_reasons, dec_fix_1, do_answer, apply_answer; fix_lists, next_fix, spawn_fixes, spawn_row; show_gate; canon_gates
.apm/skills/feat/scripts/state.sh      # canon_gates; passed_notes; redact-notes
.apm/skills/feat/scripts/tracker.sh    # phase_reasons, gate_reason, cmd_gates
.apm/agents/feat-bug-assessor.agent.md # question or assumption; format, digest
.apm/agents/feat-implementer.agent.md  # bug and fix mode: assumptions and answers
.apm/agents/feat-shipper.agent.md      # fix mode summary on a security bug
.apm/skills/feat/references/tdd.md     # a refused deletion
.apm/skills/fix/SKILL.md               # phase 1 soft line, gate, answers; phases 2 and 4; Gate commands: the security warning
docs/use/configure/gates.md            # keys, defaults, never configurable
docs/use/run/fix-a-bug.md              # when the assessment stops
docs/use/run/answer-a-gate.md          # ok, correcting an assumption
docs/develop/workflow/_index.md        # gates table and reasons
docs/develop/workflow/fix.md           # phase 1, why these choices
docs/develop/workflow/state-file.md    # Log lines, tokens
tests/step/                            # run.sh, bug-assessor fixtures, goldens
tests/state/run.sh, tests/tracker/run.sh, tests/preflight/run.sh
```

**Structure Decision**: no new file outside `specs/` and test fixtures.
`preflight.sh` and `ship.sh` pass the new values through unchanged;
`measure.py` reads none of these lines.

## Design

Details: [contracts/gates.md](contracts/gates.md),
[contracts/config.md](contracts/config.md),
[contracts/prompts.md](contracts/prompts.md),
[data-model.md](data-model.md), [research.md](research.md).

- **Report (FR-001–FR-004; R1, R2)**: `schema assess` makes `Preferred
  remediation` required and adds `Assumptions` (`L`, required); `validate`
  checks both forms. A refused line takes `bad_reports` as today.
- **Reading**: `assess_read`, on the parsed report, sets the questions with
  their recommended answers, the assumptions, the remediation, the behaviour
  change and the entries. The boundary and the answer both call it.
- **Reasons (FR-005–FR-007, FR-012, FR-013; R3, R4)**: `assess_key` decides
  the four keys; the never configurable reasons are plain `reason` calls that
  read no cell. `reason_cell` gains an optional size, the proposed one. Only
  `size` adds `; gates: soft` to the soft line.
- **Showing (FR-008, FR-011; R14)**: `assess_out` prints the lines;
  `show_gate` prints the record's again. The soft Log line ends with
  `assumptions: <n>`.
- **Recording (FR-017, FR-018, FR-021; R5, R13)**: `dec_fix_1` fills #162's
  note arrays with the entries, then calls `notes_log 1 assessment` when the
  run goes on or `shown_log` after a gate line; `shown_override` learns `1
  Assess`.
- **Answers (FR-009, FR-010; R6–R9)**: `assess_answers` runs in `do_answer`
  before anything is logged, for `approved` at `fix:1`: it matches each
  `question:` argument, refuses what has no recommendation, and leaves the
  kept assumptions and the answers for `apply_answer` to log in place of
  `fix_args_lines`' answer lines.
- **Delivery (FR-016; R6, R10, R15)**: `fix_lists` reads the assumptions and
  answers back from the Log; `next_fix` adds the `assumptions` list. The
  "back to" and retry rules follow from where `fix_lists` starts. In `/fix`,
  `spawn_fixes` calls `fix_lists` itself (a decision reaches it without
  `next_step`) and lists both when they have items; the implementer reverts a
  finding that contradicts one. `spawn_row` prints `security bug:` on every
  bug-mode spawn, so the implementer knows when to name them by number only.
- **Security bug (FR-021, FR-026–FR-028; R10–R12, R15)**: counts in the Log,
  texts in the private file, checked against those counts by one helper that
  `next_fix` and `spawn_fixes` share, the gate's user words withheld,
  `redact-notes` extended to every line that can hold them, the shipper's
  summary without them. The skill warns at every later hard gate.
- **PR list (FR-017–FR-020; R5)**: `passed_notes` skips phase 1 entries, and
  what a `1 Assess` gate showed, before the latest "back to 1", and prints
  the kind before the code span.
- **Settings (FR-012–FR-015)**: contracts/config.md.
- **Prompts and docs (FR-001–FR-003, FR-016, FR-022, FR-023, FR-027; R17)**:
  contracts/prompts.md. The assessor lists only choices that matter to the
  fix; the implementer settles an open question that is in neither list,
  unless its options would lead to different behaviour for users.

## Testing

- `tests/step`: the table of quickstart step 2, new fixture
  `assess-assumptions.md`, every other `bug-assessor/assess-*` and
  `today-layout` fixture given the two fields. `fix1_reason` expects the
  `remediation:` line; the untagged-records check learns `1 notes —
  assessment: <n>` and `1 Assess — assumption(s): `; the "logged byte for
  byte" case moves to an ordinary bug. The bug-mode goldens with TDD off gain
  `security bug:`; the review-fix ones change only where the run has
  assumptions or answers.
- `tests/state`, `tests/tracker`, `tests/preflight`: quickstart steps 1 and 3.
- A loop over the never configurable reasons with all five keys `soft` pins
  SC-002; it includes each reason once.

## Known limit

On a security bug, the assumptions and answers exist only in `reports/` of
the run's worktree. If someone deletes that directory or cuts the file
between the gate and the last implementer's spawn (review fixes included),
the run ends in a `step: error:` instead of fixing without them, and the bug
has to be assessed again in a new run. The check compares counts: a line
reworded in place is not detected.

## Order

1. Report fields, reasons with their defaults and keys in `step.sh` (its
   `canon_gates` included), output, record, answers and delivery, with
   `tests/step`, the three agents, `tdd.md` and `/fix`'s skill (principle IV).
2. `review-summary`'s phase 1 entries and `redact-notes`, with `tests/state`
   and the security cases of `tests/step`.
3. The keys in `tracker.sh` and `state.sh`'s `canon_gates`, with
   `tests/tracker`, `tests/state` and `tests/preflight`.
4. Docs, `mise run lint`, every suite.

The change ships as one `feat` commit whose subject tells users that a medium
size no longer stops `/fix` after the assessment (FR-025); `Closes #163` only
in the PR body.

## Complexity Tracking

No constitution violation; nothing to justify.

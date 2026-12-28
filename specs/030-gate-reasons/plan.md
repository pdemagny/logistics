# Implementation Plan: Gates set per reason

**Branch**: `gate-reasons` | **Date**: 2026-12-28 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/030-gate-reasons/spec.md` (issue #161)

## Summary

The `gates:` section of `.logistics.yml` is rewritten to key phases by
name, each a mapping of reasons (`size` everywhere; on `code-review` the
eight section keys and the why keys `disagree`, `bug-skip`, `judgement`,
`criterion`), block or one flow line. `tracker.sh`'s parser maps names to
the numeric cells `step.sh` already reads (size tokens unchanged, finding
tokens `feat.7.<reason>[.<size>]`), refuses the old numeric and scalar
forms with the exact one-line replacement, and renders the cells by name
for setup's "Gates in force". The code reviewer's `rec` gains its leaning
(`user apply|skip (<why>)`). `step.sh` gives each merged finding a leaning
and a why (its own decisions included: disagreements, high-confidence bug
skips, not-met criteria as findings `A1…`), resolves it at the gate
(never-configurable kinds, then written `hard`, then written `soft`, then
the default), lets "ok" take every leaning but the two never-configurable
kinds, and logs each decision resolved `soft` on a `decided:` sub-line
(Security ones in today's form, no why), which `state.sh review-summary`
puts once in the PR body (marked `reverted (<why>)` when the fix was
reverted). Findings that agree on the leaning merge rather than
disagree, and a Security fix taken without a stop that comes back
reverted stops the review fixes.

## Technical Context

**Language/Version**: Bash 3.2 or later (`tracker.sh`, `preflight.sh`,
`state.sh`, `step.sh`); Markdown prompts and docs

**Primary Dependencies**: none new

**Storage**: the state file's `- Gates:` header (wider token set) and Log
sub-lines (`decided:`); `.logistics.yml` on `origin/<default>`

**Testing**: `tests/tracker`, `tests/preflight`, `tests/state`,
`tests/step` (goldens for the changed merge rules and the new cases;
`same_run`/`same_verdict` comparisons where a gate must read as another);
`mise run lint`, every `mise run test:*`, `mise run test:apm`;
[quickstart.md](quickstart.md)

**Target Platform**: Claude Code sessions running `/feat`, `/fix`, `/tiny`
(Linux, macOS `/bin/bash` 3.2); the `check` workflow

**Project Type**: prompt package (skills and subagents) with helper scripts

**Performance Goals**: no extra coordinator turn or tool call (the shown
value rides on preflight's call, the resolution on the review boundary's
`step.sh` call); a per-finding loop over at most twelve keys

**Constraints**: Bash 3.2, no jq, no Python, shellcheck clean; the
coordinators stay thin (principle I); harness.md free of `/feat`-only
words and of the phrases `mise run lint` bans from it and the skills;
`/tiny` at 200 lines or fewer; the design review's behaviour unchanged;
the config stays untrusted data (keys echoed only once matched, values
only once validated)

**Scale/Scope**: `tracker.sh` (~150 lines), `step.sh` (~150), `state.sh`
(~30), `preflight.sh` (~10), the code reviewer, harness.md, three skills
(a few sentences each), seven docs pages, four test suites; ~45 tasks

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | parsing and the name table in `tracker.sh`, setup lines in `preflight.sh`, the resolution, answers and record in `step.sh`, the PR part in `state.sh`; the coordinators carry one more setup value and read the reasons `step.sh` prints | pass |
| II. The user decides at gates | the default still stops on every decision; a Security finding left unfixed, a finding with no leaning, an unparsable report and a failed check stop whatever the configuration; only a project's written `soft` lets a decision through, and each one is listed in the state file and the PR, which the user merges | pass |
| III. One source of truth | the phase and reason names once, in `tracker.sh`; the canonical-token check in `state.sh` and `step.sh` (the existing two copies, scripts can't source each other); the review rules once in `step.sh`, the coordinators' part once in harness.md | pass |
| IV. Fixed report formats | the reviewer's `rec` format, `step.sh` (`REC_CODE_RE`, `merge_rules`), `tests/step`, harness.md, both skills and `/tiny` change together; tracker.sh's gates line and preflight's new key change with their tests | pass |
| V. Small and plain | no new script or file in `.apm/`; helpers inside the existing scripts; offline tests for every path | pass |

Distribution: nothing added to or removed from `.apm/`; `plugin.json`,
`apm.yml`, `install.sh`, `sizes.json` unchanged.

Post-design re-check: pass. No service, dependency, permission or network
exposure added. Size trigger: none.

## Project Structure

### Documentation (this feature)

```text
specs/030-gate-reasons/
├── plan.md            # this file
├── research.md        # decisions R1–R13
├── data-model.md      # phase, reason, cell; finding fields; resolution; record; Log lines
├── quickstart.md      # validation
├── contracts/
│   ├── config.md      # the notation, its errors, tracker.sh gates, preflight, canonical tokens
│   ├── review.md      # rec format, merge rules, resolution, reasons, Log, answers, review-summary
│   └── prompts.md     # reviewer, harness, skills, /tiny, docs
└── tasks.md           # phase 5
```

### Source code (repository root)

```text
.apm/skills/feat/scripts/tracker.sh    # RE_KEY with hyphens; indent 6; phase names → numbers; reason lines and flow lines (one nested size mapping); refusals with hints; gates line `<tokens> | <shown>`
.apm/skills/feat/scripts/preflight.sh  # step_gates splits the line: gates: and gates shown:
.apm/skills/feat/scripts/state.sh      # canon_gates with reason tokens; review-summary's decided group (ids once, reverted action)
.apm/skills/feat/scripts/step.sh       # canon_gates copy; REC_CODE_RE; lean_of; merge_rules 0 (rule 2 by leaning, rule 3 on splits, whys, record whys; rule 6 gone); A findings; merge_ids/apply_ord/log_ids/log_apply group A; reason_cell, resolve_code; review_gate reasons; mcount by leaning; soft_text and decided sub-lines (Security form per fsub); review_answers and review_outcome by leaning; dec_fixes stops on a reverted S id auto-applied
.apm/agents/feat-code-reviewer.agent.md
.apm/skills/feat/references/harness.md # Gates in force (gates shown:); Review findings (order, reverted security fix)
.apm/skills/feat/SKILL.md              # setup keeps and shows gates shown:; phase 7 Hard paragraph: the harness's order
.apm/skills/fix/SKILL.md               # same; phase 4 reasons bullet: new reasons, the harness's order
.apm/skills/tiny/SKILL.md              # Gate sentence: a user finding's leaning, a Security finding left unfixed, an invalid rec
docs/use/configure/gates.md            # rewritten (cuts/judgement soft covers deletions; /feat size reason hides finding reasons)
docs/develop/workflow/_index.md        # Configuring the gates; phase 7 row
docs/use/run/answer-a-gate.md          # Review findings
docs/develop/workflow/feat-phases.md, fix.md, state-file.md
docs/use/start/first-feature.md, docs/use/run/fix-a-bug.md
tests/tracker/run.sh, fixtures/gates.yml
tests/preflight/run.sh
tests/state/run.sh (+ fixtures, expected)
tests/step/run.sh (+ fixtures/agents/code-reviewer/*, expected/*)
```

**Structure Decision**: no new file outside `specs/` and test fixtures.

## Design

Details: [contracts/config.md](contracts/config.md),
[contracts/review.md](contracts/review.md),
[contracts/prompts.md](contracts/prompts.md), [data-model.md](data-model.md),
[research.md](research.md).

- **Notation (FR-005–FR-008, FR-018, FR-019; R3–R5)**: `parse_config`
  tracks the current phase at indent 4 (its number from the skill's name
  table; `fix` there is the Fix phase) and whether it had a flow line;
  indent 6 is a reason line. `gate_value` becomes a value parser for one
  reason (`<skill>.<n>[.<reason>]` token prefix, scalar or size mapping);
  a flow line is split at commas outside braces and each pair goes through
  it. Allowed reasons per phase; refusals per config.md's table, the
  numeric and scalar ones naming the replacement rendered from the parsed
  value. `cmd_gates` walks phases, then reasons in R2's order, then sizes,
  and prints `<tokens> | <shown>`.
- **Setup (FR-017; R6)**: `step_gates` emits `gates:` from the part before
  ` | ` and `gates shown:` from the rest (same slot). Both skills keep
  `gates shown:` and show it in "Gates in force"; `S init` still gets
  `Gates=`. `canon_gates` (state.sh, step.sh) accepts reason tokens
  (config.md, last section).
- **Leanings (FR-001, FR-014, FR-026; R7, R9, R10, R12)**: `merge_rules 0` per
  review.md's table: `lean_of` sets each leaning from the raw rec first;
  rule 2 drops a later finding with the same spot, section and leaning
  (for apply, the same fix), keeping the earlier one's why; rule 3 among
  valid recs, only on a leaning split or two applies with other fixes,
  with the earliest-apply
  leaning, rule 4 to `user skip`, rule 5 unchanged, rule 6 removed,
  reviewer `user apply|skip` as `judgement`; `M_LEAN`, `M_WHY`, `M_RWHY`
  set. `merge_code` adds `/feat`'s not-met criteria as `A` findings after
  the rules. `merge_rules 1` (design) untouched but for `M_LEAN`.
- **Resolution (FR-002–FR-004, FR-009–FR-013, FR-015; R8)**:
  `reason_cell <reason>` reads the cell for the review gate's number and
  `SC` (as `gate_cfg` does for the size). `resolve_code` classifies each
  finding (review.md, Resolution) and builds the reasons;
  `review_gate`'s code branch adds `need their own answer` always and the
  others where today's finding reasons were added (on `/feat` none of
  them while the size reason holds: the gate shows the `finding:` lines
  with their final recs, FR-015); the size reason and
  `gates: hard` stay `size_gate`'s. `mcount` counts by leaning;
  `MC_APPLY` is every apply-leaning finding.
- **Answers (FR-002, FR-003)**: `review_answers` requires `fix`/`leave`
  only for own findings at code review (every `user` one at design
  review); `review_outcome` picks and rejects by leaning.
- **Record (FR-016; R11)**: at a soft code-review gate, `soft_text` reads
  the why from either rec form, and `decided:` sub-lines follow the
  finding sub-lines, one per decision resolved soft only (a plain
  Security `apply` stays in `auto-applied`); a Security `decided:` line is
  `<id> <file | -> — <title> — fixed`, no why key or record why, as
  `fsub`. `log_apply`, `log_ids` and `rejected_lines` skip `decided:`
  sub-lines. `review-summary` skips them as finding text, prints the
  `**Decided without asking**` group when there is one, leaves its ids
  out of the Applied and Not applied groups, and writes `reverted
  (<why>)` for an id with a `→ reverted` fixes entry.
- **Reverted security fix (FR-025; R10)**: `dec_fixes`, when the latest
  code-review line is `[soft]`, reads the `S` ids of its `auto-applied`
  list that `Fixes (fix mode)` reports `reverted` and adds the reason
  `<ids> need their own answer`, so the review-fixes gate stops (both
  skills); its answers are today's (contracts/review.md, After the review
  fixes).
- **Prompts and docs (FR-020, FR-022)**: contracts/prompts.md: the
  reviewer; harness.md's order and the reverted-fix reason; feat's phase
  7 *Hard* paragraph and fix's phase 4 bullet point to the harness's
  order (`` `user` first `` and `S<n> security` go); `/tiny`'s Gate
  sentence names a Security finding left unfixed and an invalid rec (cap
  200 lines); gates.md says `cuts`/`judgement` `soft` covers cuts that
  delete a test, a check or a file, and that on `/feat` finding reasons
  are hidden while the size reason holds.

## Testing

- `tests/tracker`: the fixture `gates.yml` in the new notation (block and
  flow lines, quotes, comments, both skills); the brief's example; one
  case per error row of config.md (hints checked word for word; a key with
  spaces or capitals never echoed); `<tokens> | <shown>` output;
  `tracker.sh check` refuses a bad section before any gh call.
- `tests/preflight`: the stub's line split into `gates:` and `gates
  shown:` (slot after `board:`, before `default:`); with the real
  tracker.sh, each refused form of FR-018 stops setup with its line.
- `tests/state`: `init` accepts and refuses reason tokens (order,
  plain-and-size, `criterion` under `fix`, a reason on a phase but 7/4);
  a `review-summary` golden with `decided:` lines (their ids in no other
  group, one reverted item reading `reverted (<why>)`, a plain Security
  `apply` in the Applied group); the existing goldens unchanged.
- `tests/step`: the merge-rule goldens 3, 4, 5, 6 and the "user finding,
  criterion not met" case updated to the new recs and reasons; new cases
  for each spec acceptance bullet (quickstart step 3), each failing if its
  rule breaks (SC-004): US2 scenario 5 with `feat.7.large=soft
  feat.7.bugs.large=hard` (small soft, large `bugs: hard (B1)`); `feat.7=hard`
  showing no `<key>: hard`/`need you` reason; a rule-2 golden (two skips
  with other whys, `apply` and `user apply` with one fix: one finding; a
  leaning split: `disagree`); `security: soft` with a Security `user apply
  (<why>)`, the why in neither the Log nor `review-summary`'s output; a
  soft gate whose auto-applied `S1` comes back `reverted (x)`, the review
  fixes stopping with `S1 need their own answer`; case 15's non-canonical values extended; case
  16's `.logistics.yml` in the new notation; existing gates cases and
  goldens otherwise unchanged (size tokens are the same).

## Decisions beyond the spec

Recorded in research.md: R1 the cells, R2 their order, R3 the flow line,
R4 indentation and keys, R5 the messages, R6 the shown value, R7 `A`
findings, R8 the reasons, R9 disagreements (and rule 2 by leaning), R10
Security left unfixed (and reverted after the gate), R11 where the record
is written (soft decisions only), R12 design review, R13 earlier specs.
The review-fixes gate a reverted Security fix opens keeps that gate's
answers (`approved` leaves it unfixed, logged with the user's words).

## Order

`tracker.sh` and `tests/tracker` (the parser everything relies on);
`state.sh`'s `canon_gates` and `tests/state`; `preflight.sh` and
`tests/preflight`; `step.sh` (`canon_gates`, merge, resolution, answers,
record) with `tests/step`, the existing goldens first; `review-summary`
and its golden; the reviewer, harness.md and the three skills together
(principle IV); docs; `mise run lint` and every suite. The main commit is
`feat!` (FR-023); `Closes #161` only in the PR body.

## Complexity Tracking

No constitution violation; nothing to justify.

# Implementation Plan: A check already broken on main is recognised in any phase and asked about once

**Branch**: `known-red-checks` | **Date**: 2026-12-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/036-known-red-checks/spec.md` (issue #15)

## Summary

Agents report the errors a failing check shows on the run's tree and on the
base commit, one per line, in a new `Check errors:` list that replaces #152's
`Known red:`. `step.sh` normalises both, keeps a record per base in the
ignored `reports/` folder, and decides alone whether a check is only as broken
as main: every error on the record, occurrences included. If so, it asks once
per check and base at #152's gate, with no retry; anything else is the run's
own failure, handled as today. The base's errors come from the first
implementer's up-front run, or from `base-check.sh`, a new script that reruns
one check on a temporary clean worktree of the base, leaves a receipt that it
ran, and removes the copy; without the receipt the comparison doesn't count. A
new call form, `step.sh … checks <file>`, gives the shipper and `rebase` the
same verdict before anything is pushed. The Log and the PR list the accepted
checks with their first 20 errors, relative paths and no secret. A check with
more than 200 distinct errors is not matched and stops the run as today.

## Technical Context

**Language/Version**: Bash 3.2 or later (`step.sh`, `state.sh`, `ship.sh`, the
new `base-check.sh`); Markdown prompts and docs

**Primary Dependencies**: none new (`git`, `sed -E`, the existing `trail.sh
redact`)

**Storage**: `reports/known-red-<base>.in.md` per base (ignored by git); new
Log lines in the state file; one receipt line per comparison in the worktree's
own git dir

**Testing**: `tests/step`, `tests/state`, `tests/ship`, a new
`tests/base-check`; `mise run lint`, `mise run test:apm`
([quickstart.md](quickstart.md))

**Target Platform**: Claude Code sessions running `/feat` and `/fix` in a
worktree, auto mode included (Linux, macOS `/bin/bash` 3.2)

**Project Type**: prompt package (skills and subagents) with helper scripts

**Performance Goals**: a run whose checks pass runs none more (SC-003); at most
one comparison per check and base (SC-004), none when its result can't change
the verdict (FR-002); two `sed` calls and one `trail.sh` call per boundary,
only when a report lists errors; at most 200 errors a side to match per check
(FR-032)

**Constraints**: no jq, no Python, shellcheck clean; the comparison works under
the worktree guard; coordinators run no check; `/feat`-only words stay out of
`harness.md`, `rebase.md` and `move.md`; error text is data everywhere

**Scale/Scope**: `step.sh` (~450 lines added, ~100 removed), `base-check.sh`
(~130), `state.sh` (~50), `ship.sh` (~35), one rules file, four agents, three
references, two skills, eleven docs pages, four test suites; ~45 tasks

## Constitution Check

*GATE: passed before Phase 0; checked again after Phase 1.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | agents run and compare, `step.sh` matches and decides; `rebase` makes one more scripted call and reads its first line | pass |
| II. The user decides at gates | one hard gate per broken check, no setting softens it; an agent can't accept for the user (`checks` refuses an answer during a run) | pass |
| III. One source of truth | the agents' rules once, in `known-red.md`; the matching once, in `step.sh`; the redaction rules stay `secret-scan.sh`'s | pass |
| IV. Fixed report formats | `Check errors`, `step.sh`, `tests/step`, the agents and both skills change in one commit | pass |
| V. Small and plain | two new files, each justified (research R3, R11): a script the guard lets through in one call, and rules three agents would otherwise repeat; offline tests for the script | pass |

Distribution: `apm.yml`, `plugin.json`, `install.sh` and `sizes.json` don't
change (no agent, no third-party skill). `test:apm` checks the two new files.
`docs/img` doesn't change: no gate is added and no diagram names a reason.

Post-design re-check: pass. Size trigger: none (no service, dependency,
permission or network exposure).

## Project Structure

### Documentation (this feature)

```text
specs/036-known-red-checks/
├── plan.md
├── research.md          # R1–R12
├── data-model.md        # canonical form, receipt, record, judgement, acceptance, Log
├── quickstart.md        # validation cases
├── contracts/
│   ├── report.md        # Check errors
│   ├── base-check.md    # the comparison script
│   ├── step.md          # keys, lines, reasons, boundaries, checks, PR
│   └── prompts.md       # rules file, agents, skills, docs
└── tasks.md             # phase 5
```

### Source code (repository root)

```text
.apm/skills/feat/scripts/base-check.sh         # new
.apm/skills/feat/scripts/step.sh               # schema, validate; the known red section; dec_feat_6, dec_fixes, dec_ship, dec_fix_2, dec_fix_3, dec_move; answers; spawns; show_gate; checks form
.apm/skills/feat/scripts/state.sh              # known-red
.apm/skills/feat/scripts/ship.sh               # Base:, the PR section, the rebase note, --checks-failed
.apm/skills/feat/references/known-red.md       # new
.apm/skills/feat/references/{harness,move,rebase}.md
.apm/agents/feat-{implementer,bug-assessor,shipper,code-reviewer}.agent.md
.apm/skills/feat/SKILL.md, .apm/skills/fix/SKILL.md
tests/base-check/, tests/step/, tests/state/, tests/ship/
mise.toml, .github/workflows/check.yml         # lint, test:base-check, test:apm
.claude/CLAUDE.md
docs/                                          # contracts/prompts.md, Docs
```

**Structure Decision**: the new code stays beside what it extends: `step.sh`'s
existing known red section is rewritten in place, the script and the rules
file sit in the folders that already hold their kind.

## Design

- **Report** (FR-002–FR-004, FR-009, FR-012, FR-028, FR-032, FR-033; R1, R2;
  [report.md](contracts/report.md)): `schema` and `validate` take `Check
  errors`, and the `/fix` tester's `Checks` in a closed form; a small reader
  turns the blocks into parallel arrays and drops the items of one past 200
  errors.
- **Comparison** (FR-002, FR-003, FR-006–FR-008; R3, R4;
  [base-check.md](contracts/base-check.md)): one call by the agent, before any
  edit made to fix the failure, and none when every error off the record is in
  a file the run added. The copy is locked with the script's own reason, the
  only mark that lets it be removed; the receipt is what `step.sh` checks
  before it believes `compared on`.
- **Matching** (FR-009, FR-010, FR-013, FR-025; R5;
  [data-model.md](data-model.md#canonical-form)): the canonical form is one
  `sed` pass for the spaces, the redaction, then one `sed` pass for paths, line
  numbers and durations; then multisets are compared by kind and text.
- **Record** (FR-001, FR-003, FR-005, FR-013, FR-020, FR-027; R6): loaded once
  per call, from its file or from a complete list in the Log; merged with the
  report; written in `commit` after the Log, also by the calls that only change
  an acceptance or name the file. Entries carry the report's key, so a retried
  call changes nothing. #152's lists and acceptances are not read.
- **Decision** (FR-010, FR-011, FR-014–FR-017; R7;
  [step.md](contracts/step.md#boundaries)): one function, `kr_judge`, replaces
  `fail_items` at every boundary and gives the own failures (`FC`, `FAILS`) and
  the checks waiting for an answer; the decision functions keep their shape.
  Errors on the record stay there whatever the entry's source. "Have it fixed"
  reaches the next implementer as `fix known red: <command>`.
- **Ship** (FR-018, FR-019; R8, R9): the shipper asks `checks` before
  `publish`; `ask`, or `own` after one round of fixes, becomes `PR: held` and
  the ship gate, where `changed` is always valid. With nothing left to push it
  only lists.
- **Code review** (FR-020): reviewers get the record's path once a check is
  accepted, and one rule about it.
- **Moves** (FR-021–FR-023; R8, R10): the record is per base, so a move starts
  a new one; `held` carries an answer whose errors are all known. The question
  is asked at the `move` gate with the move kept, or by `rebase` before its
  push, a failure of the run's own beside it or not. A check that fails after
  main moved again during that push sends `rebase` back to the move
  (`--checks-failed`).
- **Publication** (FR-024–FR-026; R5, R8, R12): the shown form in the gate, the
  Log and the PR; code spans in the PR. Elsewhere a failing check is its
  command and fixed words, printed by `step.sh` for the PR note to copy.
- **Prompts and docs** (FR-020, FR-029, FR-031;
  [prompts.md](contracts/prompts.md)).

## Risks

- **An agent rewords an error between two phases.** It then doesn't match and
  is handled as the run's own failure: a needless stop, never a hidden error.
  The rules say copy, never reword, and the record shows the earlier text.
- **Two different errors with one canonical form** (they differ only by a line
  number, a duration or a temporary path). FR-009 asks for it; the count still
  catches an extra one.
- **Listing errors costs output tokens, and again at every phase.** A failing
  check's errors are copied twice at a comparison (run and base), then once
  more by every later story, fix, test and ship report where it still fails,
  accepted or not. Repeated errors share one line with a count, and the
  ceiling of 200 distinct errors (FR-032) bounds it: 200 lines of about 25
  tokens are some 5,000 tokens per report, twice that at a comparison.
- **A check above the ceiling is not recognised as broken on main.** It gets
  today's retry and gate at each phase, with the reason `too many errors`.
- **The receipt proves the rerun, not the copying.** An agent that ran the
  check on the base and then reports an error it didn't see there is not
  caught, nor one that writes the receipt itself. It covers the skipped rerun
  and a check's output that steers the agent away from it.
- **A run left open across this change** is asked once more about a check it
  had already accepted under #152.
- **`step.sh` is 6,263 lines.** The known red section grows by about 300; the
  decision functions change by a few lines each.

## Order

1. `base-check.sh`, its lock and its receipt, with its tests, lint line, task
   and workflow step.
2. The report, record, matching and decisions at stories, review fixes and
   `/fix` 2 and 3, `fix known red` included, with `known-red.md`, the agents,
   both skills and `tests/step` in the same commit (principle IV). US1, US2,
   US3.
3. The `checks` form, `PR: held`, `prepare`'s `Base:`, the shipper, the
   reviewers' key. US4.
4. Moves: `held`, the `move` gate, `action: fix`, `--checks-failed`,
   `move.md`, `rebase.md`. US5.
5. `state.sh known-red` and the PR section. US6.
6. Docs, `.claude/CLAUDE.md`, every suite.

Subjects start `feat` or `fix`, written for users; `Closes #15` only in the PR
body.

## Complexity Tracking

No constitution violation; nothing to justify.

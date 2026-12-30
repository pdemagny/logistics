# Implementation Plan: `/fix` goes on after its test when what's left can't be checked here

**Branch**: `test-gap-reasons` | **Date**: 2026-12-30 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/035-test-gap-reasons/spec.md` (issue #165; also resolves #180)

## Summary

The tester's `Missing for verified:` becomes a list of gaps, each starting
with its kind, and the not verified items are given and answered by number.
In `step.sh`, the test's boundary stops on a new `needs approval:` gap, on a
new `regression:` and on a failed check, and goes on otherwise; two keys
under `gates: fix: test:` move the first two kinds. Each `3 Test` Log line
carries its gaps as sub-lines. From those lines `step.sh` rebuilds the gaps
the user accepted (`ship with partial`) for each later tester, and `ship.sh`,
through `state.sh`, builds "Not verified" and the verdict line: every gap is
listed, whatever the shipper wrote. On a security bug the Log holds counts, no
accepted gap is carried, and the commands approved at the test's gate stay in
the git-ignored `reports/`. The implementers' items are read since the latest
"back to 1" or "back to 2" for the tester as for the shipper, which is the
#180 fix.

## Technical Context

**Language/Version**: Bash 3.2 or later (`step.sh`, `state.sh`, `ship.sh`,
`tracker.sh`); Markdown prompts and docs

**Primary Dependencies**: none new

**Storage**: the state file's Log (sub-lines of `3 Test`, one record line,
`3 Test — approved: `) and its `- Gates:` header (two new tokens on `fix.3`);
`reports/3-approved.in.md`, security bugs only, never committed;
`.logistics.yml` on `origin/<default>`

**Testing**: `tests/step`, `tests/state`, `tests/ship`, `tests/tracker`,
`tests/preflight`; then `mise run lint`, every `mise run test:*` and `mise
run test:apm` ([quickstart.md](quickstart.md))

**Target Platform**: Claude Code sessions running `/fix` (Linux, macOS
`/bin/bash` 3.2); the `check` workflow

**Project Type**: prompt package (skills and subagents) with helper scripts

**Performance Goals**: no extra coordinator turn, tool call or spawn; one
stop fewer on a run whose only gaps can't be checked here

**Constraints**: Bash 3.2, no jq, no Python, shellcheck clean; coordinators
stay thin; `harness.md`, `rebase.md` and `move.md` untouched; report text is
data, printed or logged only after a fixed key, on one line

**Scale/Scope**: `step.sh` (~200 lines), `state.sh` (~70), `ship.sh` (~30),
`tracker.sh` (~10), two agents, `/fix`'s skill, five docs pages, five test
suites; ~40 tasks

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | parsing, judging, logging and listing are in `step.sh`, `state.sh` and `ship.sh`; `/fix` shows the lines printed | pass |
| II. The user decides at gates | a regression, a failed check and a left-out item always stop; a fix that goes on unverified is called `partial` in the PR, never verified, with its gaps listed, and the user decides on the merge | pass |
| III. One source of truth | the key names once per script, beside the existing copies (scripts can't source each other); no size or model data changes | pass |
| IV. Fixed report formats | the tester's format, `step.sh`, `tests/step`, the shipper and the skill change in one commit | pass |
| V. Small and plain | no new file in `.apm/`; existing helpers reused; offline tests for each path | pass |

Distribution: `plugin.json`, `apm.yml`, `install.sh` and `sizes.json`
unchanged. No diagram names this gate, so `docs/img` is unchanged.

Post-design re-check: pass. No service, dependency, permission or network
exposure added. Size trigger: none.

## Project Structure

### Documentation (this feature)

```text
specs/035-test-gap-reasons/
├── plan.md            # this file
├── research.md        # decisions R1–R14
├── data-model.md      # gaps, items, accepted gaps, Log lines, lists, tokens
├── quickstart.md      # validation
├── contracts/
│   ├── gates.md       # report fields, reasons, output, answers, PR body
│   ├── config.md      # the keys in .logistics.yml, refusals, tokens
│   └── prompts.md     # agents, the skill, docs
└── tasks.md           # phase 5
```

### Source code (repository root)

```text
.apm/skills/feat/scripts/step.sh       # schema/validate (test); gaps; items and accepted gaps; test_rows, unaccounted, dec_fix_3; answers; next_step, reformat, enter_ship; show_gate; canon_gates; fix_lists
.apm/skills/feat/scripts/state.sh      # canon_gates; shipped-verdict; test-gaps (new query); redact-notes
.apm/skills/feat/scripts/ship.sh       # build_body: verdict line, Not verified
.apm/skills/feat/scripts/tracker.sh    # phase_reasons, gate_reason, cmd_gates
.apm/agents/feat-bug-assessor.agent.md # test mode: kinds, numbers, accepted gaps; format, digest
.apm/agents/feat-shipper.agent.md      # gaps are the script's to list; the Summary of a security bug
.apm/skills/fix/SKILL.md               # Shipping without verified; phase 3
docs/use/configure/gates.md            # the keys, never configurable, refusals
docs/use/run/fix-a-bug.md              # when the test stops, what the PR says
docs/develop/workflow/_index.md        # gates table and reasons
docs/develop/workflow/fix.md           # phase 3, why
docs/develop/workflow/state-file.md    # Log lines, tokens
tests/step/                            # run.sh, bug-assessor test fixtures, goldens
tests/state/run.sh, tests/ship/run.sh, tests/tracker/run.sh, tests/preflight/run.sh
```

**Structure Decision**: no new file outside `specs/` and test fixtures.
`preflight.sh` passes the new values through unchanged; `measure.py` and
`trail.sh` read none of these lines.

## Design

Details: [contracts/gates.md](contracts/gates.md),
[contracts/config.md](contracts/config.md),
[contracts/prompts.md](contracts/prompts.md),
[data-model.md](data-model.md), [research.md](research.md).

- **Report (FR-001–FR-006; R1–R3)**: `schema test` makes `Missing for
  verified` a list (`A`) and `Reproduction (post-fix)` required; `validate`
  checks the kinds, the verdict against the gaps, the symptom gap and each
  `missing` item's gap, from the report alone. A refused line takes
  `bad_reports` as today; the reformat spawn of phase 3 also gets the
  numbered lists.
- **Items (FR-005, FR-011, FR-026–FR-028; R4)**: `back_cut` takes several
  phases; `not_verified_lists` reads since the latest back to 1 or 2 and up to
  an optional Log index. Its list, numbered, is what the tester gets and what
  `unaccounted` checks. `latest_who` shrinks to the head it is still needed
  for.
- **Gaps (FR-003, FR-007, FR-010; R9)**: `gaps_read` parses the report's gaps,
  the symptom one first, and marks the accepted ones; `gaps_out` prints their
  count at every decision and their lines at a hard gate only; `gaps_log` logs
  them under every `3 Test` line, soft or hard.
- **Judging (FR-007–FR-009, FR-022–FR-024; R5, R6)**: `test_rows` adds the
  reasons of contracts/gates.md. A known-red answer (`KC`) counts as a failed
  check unless the user accepted the list (`KR_OK`), which `fail_items` alone
  does not check. `assess_key`'s cell rule moves to a helper that takes the
  gate and the size, used by both.
- **Accepted gaps (FR-012–FR-015; R7–R9)**: `accepted_gaps` rebuilds them from
  the `3 Test` gates answered `ship with partial` since the latest back to 1,
  back to 2 or automatic retry. A gap is accepted when its kind and text are
  the same, the item number aside.
- **Approved commands (FR-036, FR-037; R13)**: `changed` with `approved:
  <command>` at `3 Test` logs the command; `fix_lists` reads these into their
  own array, for the tester only. On a security bug the Log gets their count
  and `reports/3-approved.in.md` the commands; no match, none approved.
- **Security bug (FR-020; R10)**: counts and item numbers in the Log, no
  accepted gap carried; `redact-notes` covers the gap lines and the `3 Test —
  approved: ` lines; the shipper's `Summary:` names no check of test.md.
- **PR body (FR-016, FR-018, FR-019, FR-021; R11, R12)**: `ship.sh` lists every
  gap itself, from the Log (`state.sh test-gaps`), and says so when it can't
  read them. `enter_ship` gives the shipper only the implementers' items no gap
  covers. `shipped-verdict` reports the verdict of the latest tagged `3 Test`
  line and whether the user decided.
- **Settings (FR-022–FR-025)**: contracts/config.md.
- **Prompts and docs (FR-007, FR-029–FR-031, FR-034, FR-035)**:
  contracts/prompts.md. The skill tells the coordinator that gaps are no
  reason to override a soft test, and that approval is recommended only for
  the project's own commands.
- **#180 closing (FR-033)**: nothing in the code; `Fixes #180` is added to the
  PR body by hand once the PR is open.

## Testing

- `tests/step`: quickstart step 2. The four `bug-assessor/test-*` fixtures
  take the new format; new fixtures only where a `sed` on one of them is not
  enough. The untagged-records check learns `3 Test — approved: `;
  `inputs_check` learns `accepted gaps`.
- `tests/ship`, `tests/state`, `tests/tracker`, `tests/preflight`: quickstart
  steps 1 and 3.
- A loop with both keys `soft` over a regression, a failed item, a known-red
  item on a list nobody accepted, a failed reproduction and a left-out number
  pins SC-002.

## Order

1. Report format, items by number, gaps, reasons with their defaults, Log
   lines, accepted gaps and answers in `step.sh`, with `tests/step`, the
   tester and `/fix`'s skill (principle IV). The #180 cut comes first: the
   numbering builds on it.
2. `state.sh` (`test-gaps`, `shipped-verdict`, `redact-notes`), `ship.sh` and
   the shipper, with `tests/state`, `tests/ship` and the security cases of
   `tests/step`.
3. The keys in `tracker.sh` and both `canon_gates`, with `tests/tracker`,
   `tests/state`, `tests/step` and `tests/preflight`.
4. Docs, `mise run lint`, every suite.

The change ships as one `feat` commit whose subject tells users that `/fix`
goes on after a test whose gaps can't be checked here; `Fixes #165` only in
the PR body.

## Complexity Tracking

No constitution violation; nothing to justify.

# Implementation Plan: Guard tests, a TDD result for tests of behaviour that already holds

**Branch**: `guard-tests` | **Date**: 2026-12-26 | **Spec**: [spec.md](spec.md) | **Issue**: #153

**Input**: Feature specification from `specs/029-guard-tests/spec.md`

## Summary

The tasker marks a test task `(guard)`, the implementer reports a marked
test that holds as `<test> → guard (<what already held>)`, and a marked test
that does not hold adds a `guard failed:` entry to `Design problems:`.

In `step.sh`, four places change: the red-run item parser (the fourth form,
story reports only), the who-line writer (passed-first and guard tests leave
the Not verified list for one count sub-line), the who-line reader (it skips
and sums that sub-line and the old count line, for every caller), and `/feat`
phase 6's decision (a failed guard is a hard reason before the retry). The
rest is prompt and doc text: `tdd.md`, four agents, one paragraph of
`/feat`'s skill, five doc pages.

## Technical Context

**Language/Version**: Bash 3.2 or later (`step.sh`, `tests/step/run.sh`);
Markdown prompts, references and docs

**Primary Dependencies**: none added

**Storage**: the state file's Log gains one sub-line under an implementer's
who-line, `    - test first: passed first <p>, guard <g>`

**Testing**: `mise run test:step` (new cases and goldens), `mise run lint`,
`mise run test:apm`

**Target Platform**: Claude Code on macOS and Linux; plugin, APM and
`install.sh` installs

**Project Type**: Claude Code skill and agent package (prompts plus
offline-tested shell scripts)

**Performance Goals**: no extra agent, spawn or script call; `tdd.md` grows
by about 35 lines, read only when TDD is on

**Constraints**: no jq, no Python, shellcheck clean; no new gate, agent, size
row or reviewer; `harness.md`, `sizes.json` and the diagrams untouched; with
TDD off, no output or Log line changes

**Scale/Scope**: 1 rules file, 4 agents, 1 skill paragraph, 1 script, its
tests, 5 doc pages

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | parsing, counting and the gate reason are in `step.sh`; `/feat` gains one sentence on what to show for a reason it is given | pass |
| II. The user decides at gates | no new gate; a failed guard makes the story's existing gate hard; tests kept without a question are still listed in the PR's code review section | pass |
| III. One source of truth | the rules live in `tdd.md`; the agents keep only their short pointer; the counts are read in one function | pass |
| IV. Fixed report formats | the `Red runs (tdd)` form changes the implementer, `step.sh`, `tests/step` and the docs in one PR | pass |
| V. Small and plain | no new file outside the test fixtures; the implementer's digest gets shorter | pass |
| Distribution | no third-party skill and no agent added or removed | pass |

Post-design re-check: same result.

## Project Structure

### Documentation (this feature)

```text
specs/029-guard-tests/
├── plan.md               # this file
├── research.md           # decisions R1–R11
├── data-model.md         # the mark, the item, the sub-line, the counts
├── quickstart.md         # validation
├── contracts/
│   ├── step.md           # step.sh and tests/step
│   └── prompts-and-docs.md   # tdd.md, the agents, the skill, the docs
└── tasks.md              # phase 5
```

### Source Code (repository root)

```text
.apm/skills/feat/scripts/step.sh            # red_run, red_runs_want, log_who, who_items,
                                            # not_verified_lists, latest_who, test_first_key, dec_feat_6
.apm/skills/feat/references/tdd.md          # Tasker, Implementer, Code reviewer
.apm/skills/feat/SKILL.md                   # phase 6: a failed guard at the gate
.apm/agents/feat-tasker.agent.md            # TDD paragraph
.apm/agents/feat-implementer.agent.md       # TDD paragraph, digest, report format
.apm/agents/feat-code-reviewer.agent.md     # the 7a sentence
.apm/agents/feat-shipper.agent.md           # what test-first: counts
tests/step/run.sh                           # changed and new cases (contracts/step.md)
tests/step/fixtures/agents/implementer/     # story-guard.md, story-guard-failed.md
tests/step/expected/tdd-*                   # goldens
docs/use/configure/write-tests-first.md     # for users
docs/develop/workflow/feat-phases.md        # phase 6 TDD paragraph
docs/develop/workflow/fix.md                # TDD paragraph
docs/develop/workflow/_index.md             # feat.6 row's reasons, phase 6 gate cell, TDD paragraph
docs/develop/workflow/state-file.md         # the count sub-line
```

Not touched: `harness.md`, `/fix`'s skill, `ship.sh`, `state.sh`,
`story.sh` (it already accepts text after the `[US<n>]` marker),
`sizes.json`, `docs/diagrams/` (no phase or gate added),
`specs/028-tdd-opt-in/` (this spec replaces its points; it stays as the
record of that feature), CHANGELOG and versions.

**Structure Decision**: the existing layout; every change is in a file that
already holds the rule it changes.

## Implementation notes

Order, each step leaving `mise run test:step` green:

1. **Item form** (US1, FR-005, FR-009): `red_run` and `red_runs_want
   <mode>`, with the reformat cases for story, review-fix and `/fix`
   reports.
2. **Log and read back together** (US1, FR-010, FR-016, FR-017): `log_who`
   writes the sub-line, `who_items` reads it and the old line,
   `not_verified_lists` sums, `latest_who` loses its count arm. Do these in
   one task: writing the new sub-line before the reader knows it would make
   it a Not verified item, and would lose the shipper's count.
3. **Failed guard** (US2, FR-011): `dec_feat_6`.
4. **Third count** (US4, FR-014): `test_first_key`. It changes the text of
   every golden with a `test-first:` key.
5. **Prompts** (US1–US4), then **docs** (US5), from
   [contracts/prompts-and-docs.md](contracts/prompts-and-docs.md).

Regenerate goldens with `UPDATE=1 bash tests/step/run.sh`, then read `git
diff --stat tests/step/expected`: only `tdd-*` files may change (FR-018).

## Risks

- **The mark set by the wrong agent.** The implementer edits `tasks.md` to
  tick tasks and could mark its own test. `tdd.md` forbids it (FR-022);
  nothing checks it afterwards.
- **A failed guard approved while still red.** Its test then fails every
  later check run. The gate says so and recommends `changed` (FR-023).
- **A failed guard reported only as `red:`.** `step.sh` can't see it: it
  doesn't read `tasks.md` marks. The implementer's rules and its report
  format both name the `guard failed:` entry; lens 7a reads `tasks.md` and
  the reports, and is the second check. Cross-checking marks in `step.sh`
  isn't in the spec.
- **A run in progress at the upgrade.** Its Log may hold old count lines and
  new sub-lines, for different stories. Both are read by the same function
  and summed; one test covers the mix.

## Complexity Tracking

No constitution violation.

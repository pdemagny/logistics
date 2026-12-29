# Implementation Plan: The secret scan lets obvious fakes ship and lists them

**Branch**: `secret-scan-fakes` | **Date**: 2026-12-29 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/032-secret-scan-fakes/spec.md` (issue #118)

## Summary

`secret-scan.sh` keeps its strict matching and gains a second step: a line
that matched is judged, match by match, and is either a stop or let
through. `ship.sh` scans the whole ship once before its commits, blocks
with every stop on one line, and lists what was let through in the state
file and, up to 50 items, the PR body. Before the push it also scans each
commit of the branch, so a value a later commit removed isn't published. A
rebase applies the same rules and lists nothing. A project's `secret-scan:` / `test-paths:` goes
through `tracker.sh`'s parser and setup into the state file, where
`ship.sh` reads it. `step.sh` tells a block on a file from the others and
takes `changed` there: a fresh fix-mode implementer, then the shipper
(`/feat`) or the tester and the shipper (`/fix`). `/tiny` calls the same
two scripts.

## Technical Context

**Language/Version**: Bash 3.2 or later, POSIX `sed -E`; Markdown prompts
and docs

**Primary Dependencies**: none new

**Storage**: the state file (a `- Test paths:` header line, one listing
entry in the Log, `blocked:` sub-lines); `.logistics.yml` on the base branch

**Testing**: `tests/secret-scan`, `tests/tracker`, `tests/preflight`,
`tests/state`, `tests/ship`, `tests/step`; `tests/trail` unchanged;
`mise run lint`, `mise run test:apm`; [quickstart.md](quickstart.md)

**Target Platform**: Claude Code sessions running `/feat`, `/fix`, `/tiny`
(Linux, macOS `/bin/bash` 3.2 and BSD `sed`); the `check` workflow

**Project Type**: prompt package (skills and subagents) with helper scripts

**Performance Goals**: none set by the spec; a line that matches no rule
costs what it costs today, a judged value one or two `sed` calls, the
history scan one `git diff` per commit of the branch

**Constraints**: no jq, no Python, shellcheck clean; no value in any
output, argument or file; `/tiny` at 200 lines or fewer (198 today);
harness.md, rebase.md and move.md free of the words `mise run lint` bans;
the scripts and this feature's files pass their own scan

**Scale/Scope**: `secret-scan.sh` (~120 lines), `ship.sh` (~110),
`step.sh` (~100), `tracker.sh` (~50), `state.sh` (~40), `preflight.sh`
(~15), two agents, harness.md, three skills, one new docs page and nine
edited ones, six test suites

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | rules, listing, gate and routing are in the scripts; the coordinators carry one more setup value and show one more gate text | pass |
| II. The user decides at gates | anything that could be real still stops; what is let through is listed where the user reviews (except in a rebase, the user's decision at the design review); a fixture is rewritten only on `changed`; in `/fix` a tester that didn't write the change verifies it again | pass |
| III. One source of truth | rules, word lists and default paths only in `secret-scan.sh`; the setting parsed only in `tracker.sh`; the shared prompt rule once in harness.md | pass |
| IV. Fixed report formats | no agent's format changes; the shipper's `!` line may name several hits, and `step.sh`, `tests/step`, the agent and the skills change together | pass |
| V. Small and plain | no new script; one new subcommand each in `tracker.sh` and `state.sh`; `/tiny` stays under its cap; offline tests on both sides of each rule | pass |

Distribution: nothing added to or removed from `.apm/`; `plugin.json`,
`apm.yml`, `install.sh`, `sizes.json`, the diagrams and the release files
don't change.

Post-design re-check: pass. No service, dependency, permission or network
exposure added. Size trigger: none.

## Project Structure

### Documentation (this feature)

```text
specs/032-secret-scan-fakes/
├── plan.md            # this file
├── research.md        # decisions R1–R14
├── data-model.md      # match, outcome, setting, listing, gate states
├── quickstart.md      # validation
├── contracts/
│   ├── scan.md        # secret-scan.sh: command line, output, judging, test files
│   ├── config.md      # the setting, tracker.sh, preflight.sh, the state header
│   ├── ship.md        # ship.sh, the listing, state.sh let-through
│   ├── gate.md        # step.sh: the ship gate, changed, state.sh cycle
│   └── prompts.md     # agents, harness, skills, docs
└── tasks.md           # phase 5
```

### Source Code (repository root)

```text
.apm/skills/feat/scripts/secret-scan.sh  # secret_line_class, secret_split, secret_test_path; --test-paths; staged <commit>; (let through)
.apm/skills/feat/scripts/tracker.sh      # secret-scan section in parse_config; secret-scan subcommand
.apm/skills/feat/scripts/preflight.sh    # step_secret_scan: test paths:
.apm/skills/feat/scripts/state.sh        # init Test paths=; let-through; cycle
.apm/skills/feat/scripts/ship.sh         # scan, commit_notes, undo, pre_push (history), build_body, body checks, the setting in a rebase
.apm/skills/feat/scripts/step.sh         # dec_ship, answer_valid, apply_answer, the 8-fixes and 5-fixes boundary, fixes_retry_used, next_step
.apm/agents/feat-implementer.agent.md    # fix mode: instructions, secret hits, no way around the scan
.apm/agents/feat-shipper.agent.md        # a file or history hit is never the shipper's to fix
.apm/skills/feat/references/harness.md   # Secret scan paragraph; state file template
.apm/skills/feat/SKILL.md                # setup, S init, phase 8
.apm/skills/fix/SKILL.md                 # setup, S init, phase 5
.apm/skills/tiny/SKILL.md                # Frame 6, Ship 2 and 4
docs/use/configure/secret-scan.md        # new, with its line in _index.md
docs/use/run/answer-a-gate.md, troubleshooting.md, tiny-change.md
docs/develop/workflow/_index.md, feat-phases.md, fix.md, rebase.md, state-file.md, tiny.md
tests/{secret-scan,tracker,preflight,state,ship,step}/   # cases, fixtures, goldens
```

**Structure Decision**: the only new file outside `specs/` and test
fixtures is the docs page.

## Design

- **Judging (FR-001 to FR-009, FR-012; R1–R3;
  [scan.md](contracts/scan.md))**: `scan_report` calls
  `secret_line_class` on a line `secret_line_rule` matched. An always-stop
  rule stops first, whatever the file. Then every URL password and every
  key literal is judged; one that isn't fake, or a match the walk can't
  account for, stops the line; so does a URL password with a raw `@`, of
  which the pattern only sees the start. `test-paths` is only read to answer "is this
  a test file", so no pattern can reach the other rules.
- **Test files (FR-010, FR-011)**: default folders and project patterns go
  through one matcher; the default names are tried on the file name alone,
  so a folder called `x_test.d` doesn't make its files tests.
- **Setting (FR-013 to FR-015; R8, R10, R11;
  [config.md](contracts/config.md))**: parsed in `parse_config`, printed by
  `tracker.sh secret-scan` in a canonical one-line form, shown by setup,
  kept in the state file. A rebase reads the base it has just fetched;
  `/tiny` reads it before its first write.
- **Listing (FR-016 to FR-019; R4–R7, R13; [ship.md](contracts/ship.md))**:
  one scan of the index against the merge base before any commit gives
  every stop and the state file's listing; the last scan before the push
  gives the PR body's numbers, 50 items at most. `state.sh let-through`
  replaces the entry, so a retry lists a hit once. A rebase scans and stops
  as today, with the lenient rules, and lists nothing.
- **History (FR-029; R12)**: in ship and fix mode, `pre_push` then scans
  each commit against its parent. A stop there names the commit, and is an
  ordinary `ship blocked`.
- **The gate (FR-020 to FR-023, FR-030; R7, R9, R14;
  [gate.md](contracts/gate.md))**: the reason `ship blocked: secret scan on
  a file` and its `blocked:` sub-lines are what `answer_valid`, the spawn
  and `resume` read. The new boundary shares `dec_fixes` and
  `fixes_start`, so a second `changed`, at the `8 ship fixes` gate, starts
  the fixes and their retry again; `state.sh cycle` counts it, so `/fix`
  returns to ship from phase 3 without a review. The coordinators keep
  values out of the words they log.
- **The rewrite (FR-032; [prompts.md](contracts/prompts.md))**: with no
  second review, the implementer's prompt holds the limits: the stopped
  places and the lines that must follow them, the value itself replaced or
  removed, no way around the scan unless the user asked for that one.
- **Unchanged (FR-024, FR-025, FR-031)**: `secret_rule` and its callers.
  The one exception to the body and state scans is the listing's own lines
  (R6), held in `ship.sh` and checked field by field: a known rule name, a
  path of the branch.
- **Prompts and docs (FR-026, FR-027; [prompts.md](contracts/prompts.md))**.

## Security notes

- **Trust boundaries**: `.logistics.yml` of a repository the user didn't
  write, file names and lines of the diff, the fetched PR body. All stay
  data: patterns are validated, used in `case` with `set -f`, and
  single-quoted in commands.
- **What gets published**: the pushed files, every commit of the branch,
  the PR body, and the state file with the user's own words in it. The scan
  covers the first three; the last also relies on the gate's text and the
  coordinator (R14), since a bare value matches no rule.
- **Abuse cases that become tests**: a real value beside a fake one; a key
  nested in a value; a URL password that starts with a placeholder word and
  a raw `@`; a file name ending in the let-through suffix; a listing-shaped
  line in an ordinary file, and one in the state file that holds a value
  (both are scanned); a secret in a commit that a later one removes; a
  pattern of `*` with an always-stop value.
- **Accepted by the spec**: a random letters-only value after a fake word
  in a test file goes through, and is listed. `test-paths: ["*"]` makes
  every file a test file; the always-stop rules and the need for a fake
  word still hold. What a rebase lets through is listed nowhere.

## Build order

1. `secret-scan.sh` and its tests, with the default test paths and
   `--test-paths` (US1, US2, and the rules of US3).
2. `ship.sh` and `state.sh let-through`: one scan, all stops, both listings
   and the cap, the history scan (US1, US3).
3. `step.sh`, `state.sh cycle`, the two agents, the skills' ship sections
   (US4).
4. `tracker.sh`, `preflight.sh`, `state.sh init`, `ship.sh` reading the
   header, harness and skills' setup (US5).
5. Rebase mode in `ship.sh` (the setting, the fetched body's check), then
   `/tiny` (US6).
6. Docs, then `mise run lint`, every `test:*` task and `test:apm`.

Each step leaves the checks green.

## Complexity Tracking

No violation to justify.

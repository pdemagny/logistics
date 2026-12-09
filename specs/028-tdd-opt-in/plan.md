# Implementation Plan: Opt-in test-driven development for /feat and /fix

**Branch**: `tdd-opt-in` | **Date**: 2026-12-09 | **Spec**: [spec.md](spec.md) | **Issue**: #120

**Input**: Feature specification from `specs/028-tdd-opt-in/spec.md`

## Summary

A `tdd:` block in `.logistics.yml` (`enabled`, `command`) is parsed by
`tracker.sh` (its shape in the shared parser, its meaning in a new `tracker.sh
tdd` subcommand) and checked by a new `preflight.sh` `step_tdd`, which
resolves the command's first word without running it and prints `tdd:
<command>`. The coordinators pass it to `state.sh init` as `TDD=<command>`
(a `- TDD:` line, absent when off). `step.sh` then adds `tdd rules:` (a new
`references/tdd.md`) and `tdd command:` to the tasker, implementer
(not rebase), assessor and lens 7a spawns, parses three new report fields
(`Tests (tdd)`, `Red runs (tdd)`, `Repro test`), and turns `passed first` and
`not run` red runs into not-verified sub-lines on the existing path. Off, no
key, line or field appears: every existing golden stays as it is.

In `/fix`, the assessor runs the reproduction test in place under the bug
dir only (no worktree copy; a runner that can't is `Repro test: none`, and
the implementer writes the test in phase 2), appends a `## Reproduction
test` section to the assessment it just wrote, and deletes an earlier
assessment's test before a re-assess rotates it. A security bug's test is
never written to the bug dir (`Repro test: none — security bug: test
withheld`); `step.sh` adds the assess-gate reason `repro test on a security
bug` when an assessor writes one anyway. The implementer deletes the
bug-dir copy only after checking the path is a regular file strictly under
its bug dir.

## Technical Context

**Language/Version**: Bash 3.2 or later (`tracker.sh`, `preflight.sh`,
`state.sh`, `step.sh` and their tests); Markdown prompts, references and docs

**Primary Dependencies**: none added (the rules are inlined from
addyosmani/agent-skills' `test-driven-development`, MIT, already credited
for other checklists)

**Storage**: the state file gains one optional header field, `- TDD:
<command>`

**Testing**: `tests/tracker`, `tests/preflight`, `tests/state`, `tests/step`
(new cases and goldens; none changed); `mise run lint`, `mise run
test:apm`; one manual `/feat` run and one `/fix` run in another project,
recorded in the PR body

**Target Platform**: Claude Code on macOS and Linux; plugin, APM and
`install.sh` installs

**Project Type**: Claude Code skill and agent package (prompts plus
offline-tested shell scripts)

**Performance Goals**: off costs nothing (no key, no read); on, four agents
read one ~100-line rules file, and each new test costs one extra narrowed
run

**Constraints**: FR-019 (Bash 3.2, no jq or Python, shellcheck clean);
`harness.md` free of `/feat`-only words (lint); the six Last step
paragraphs identical (lint); no `sizes.json` change (no row, variant or
load); `preflight.sh` never runs the command

**Scale/Scope**: ~30 files: 1 new reference, 4 scripts, 4 agents, 3
coordinator files, 4 test scripts plus goldens, 9 docs and credit files
(the configure page and its table, state-file, troubleshooting, one or two
sentences each in feat-phases, fix and the workflow index, and the three
credit lines), `mise.toml`

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Thin coordinators | `/feat` and `/fix` only keep setup's `tdd:` line, pass it to `S init` and show digest fields at gates they already render; parsing, keys and conversion are in `tracker.sh`, `preflight.sh`, `step.sh` and the agents | pass |
| II. The user decides at gates | no new gate; red-run problems use the existing `Not verified:` path and the phase 5 line; a security bug's repro test adds one reason to the assess gate, already hard for a security bug | pass |
| III. One source of truth | one rules file for four readers; the TDD paragraph lives once in `harness.md`; `sizes.json` untouched; the setting is read once and fixed in the state file | pass |
| IV. Fixed report formats | three new fields change the agents, `step.sh`, `tests/step` and the skills in one commit | pass |
| V. Small and plain | one new file where the principle prefers an existing one (SHOULD): the brief fixes it, it is read only when on, and humanize set the pattern; scripts covered by offline tests | pass |
| Distribution | no third-party skill added; `tdd.md` ships under `feat/references/` in all three installs (`test:apm` checks it) | pass |

Post-design re-check: same result; the design adds no file beyond `tdd.md`
and the docs page.

## Project Structure

### Documentation (this feature)

```text
specs/028-tdd-opt-in/
├── plan.md                       # this file
├── research.md                   # R1–R11
├── data-model.md                 # setting, state field, keys, report fields
├── quickstart.md                 # validation
├── contracts/
│   ├── setup.md                  # tracker.sh, preflight.sh, state.sh, their tests
│   ├── spawns-and-reports.md     # step.sh and tests/step
│   └── tdd-rules.md              # tdd.md, the four prompts, coordinators, docs
└── tasks.md                      # phase 5
```

### Source Code (repository root)

```text
.apm/skills/feat/references/tdd.md          # NEW: the rules, one part per agent (contracts/tdd-rules.md)
.apm/skills/feat/scripts/tracker.sh         # tdd section in parse_config; cmd_tdd; `tdd` subcommand
.apm/skills/feat/scripts/preflight.sh       # step_tdd, slot, header
.apm/skills/feat/scripts/state.sh           # init TDD=<command>, `- TDD:` line
.apm/skills/feat/scripts/step.sh            # F_TDD, tdd_rules/tdd_keys, schemas, validate, log_who, assess_reasons
.apm/agents/feat-tasker.agent.md            # TDD paragraph, Tests (tdd) field
.apm/agents/feat-implementer.agent.md       # TDD paragraph (incl. red tests vs rules 1-3), Red runs (tdd) field
.apm/agents/feat-bug-assessor.agent.md      # TDD paragraph, Repro test field, bug-dir test, rewrite and delete exceptions
.apm/agents/feat-code-reviewer.agent.md     # one 7a sentence
.apm/skills/feat/references/harness.md      # **TDD** paragraph, state template line
.apm/skills/feat/SKILL.md                   # setup keeps/shows/passes tdd:; phase 5 shows Tests (tdd)
.apm/skills/fix/SKILL.md                    # setup keeps/shows/passes tdd:; gate 1 shows Repro test; security rules: repro test withheld, the new reason
tests/tracker/run.sh                        # contracts/setup.md
tests/preflight/run.sh                      # stub tracker answers tdd; cases
tests/state/run.sh                          # init: TDD field
tests/step/run.sh, tests/step/fixtures/…, tests/step/expected/…   # new cases and goldens
mise.toml                                   # test:apm: tdd.md
docs/use/configure/write-tests-first.md     # NEW page
docs/use/configure/_index.md                # table row, For line
docs/develop/workflow/state-file.md         # the TDD: field
docs/develop/workflow/{feat-phases,fix,_index}.md   # one or two sentences each
docs/use/run/troubleshooting.md             # three rows, one per setup stop message
docs/use/start/install.md, README.md, THIRD_PARTY_NOTICES.md   # credits (FR-008; the notice is MIT's)
```

Not touched: `sizes.json`/`sizes.tsv`, `apm.yml`, `install.sh`,
`.claude-plugin/plugin.json`, `/tiny`, `/brief`, the shipper, `ship.sh`,
`docs/diagrams/` (no phase or gate changes).

**Structure Decision**: the existing layout; `tdd.md` sits beside
`humanize.md` under `feat/references/`, reached by `step.sh` through its own
directory like `prose_rules`.

## Implementation notes

Order (each step leaves the tests green):

1. **tracker.sh and tests/tracker** (contracts/setup.md): the section in
   `parse_config` (empty values allowed for the two keys), `has_tdd`,
   `cmd_tdd`, the `tdd)` arm before the repo lookup, header and `USAGE`.
2. **state.sh and tests/state**: `TDD=<command>`, the line after Gates and
   Humanize.
3. **preflight.sh and tests/preflight**: the stub tracker's `tdd` answer
   first (so today's cases stay green), then `slot`, `step_tdd` and the
   cases. The first word is resolved in a child `BASH_ENV= bash -c` run from
   `$top`, with globbing off for the split (research R3).
4. **tdd.md** (contracts/tdd-rules.md): own words, condensed from
   `~/.claude/skills/test-driven-development/SKILL.md`; the credit line.
5. **step.sh, tests/step, the four prompts, harness.md and both SKILL.md**
   in one commit (principle IV): read `F_TDD`, `tdd_rules`/`tdd_keys` in
   `spawn_row` and `spawn_group`, the three schema entries, `validate`, the
   `log_who` conversion, and `assess_reasons`' `repro test on a security
   bug` reason (contracts/spawns-and-reports.md); new goldens with
   `UPDATE=1 bash tests/step/run.sh` and `git diff --stat
   tests/step/expected` showing only added files. `harness.md`: keep lint's
   word list out (no "phase N", no tasker or `/feat`). The prompts carry the
   bug-mode rules of contracts/tdd-rules.md: the assessor's security
   withholding, in-place run only, appended section and delete-before-rotate
   (research R9, R10); the implementer's checked delete and how a red test
   yields to its rules 1-3 (R11); the `<file>::<name>` test form in the
   implementer and reviewer parts.
6. **Docs and credits** (contracts/tdd-rules.md, Docs) and `mise.toml`
   `test:apm`.
7. **Checks**: `mise run lint`, `test:tracker`, `test:state`,
   `test:preflight`, `test:step`, `test:apm`; quickstart §2 by hand.
8. **Manual runs** (quickstart §3) in another project with a test runner:
   one `/feat` run and one `/fix` run, no second `/feat` run; results go in
   the PR body (SC-005, SC-006). `tdd:` stays off for logistics itself.

Commits (the workflow ships them; listed for the tasker): one `feat`
commit for the user-facing change (subject for the changelog, e.g. "opt-in
test-driven development for /feat and /fix with a tdd: block"), `docs` and
`test` changes folded in or split as the shipper's convention prefers;
`Closes #120` only in the PR body.

## Complexity Tracking

None: no violation.

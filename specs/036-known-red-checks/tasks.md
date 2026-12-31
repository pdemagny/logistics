---

description: "Task list: a check already broken on main is recognised in any phase and asked about once"
---

# Tasks: A check already broken on main is recognised in any phase and asked about once

**Input**: Design documents from `specs/036-known-red-checks/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: required by FR-030 and the constitution (principle V). Fixtures and
cases are written with the code they cover; the case list is
quickstart.md.

**Rules for every task**: scripts are Bash 3.2, no jq, no Python, shellcheck
clean. `/feat`-only words stay out of `harness.md`, `rebase.md` and `move.md`
(see the greps in `mise.toml`, task `lint`). No task commits, pushes or opens a
PR. `T`, `FR-` and `SC-` numbers are those of this file and spec.md.

## Format: `[ID] [P?] [Story] Description`

## Phase 1: Setup

- [x] T001 Create `tests/base-check/run.sh` (scratch repos, same harness style as `tests/trail/run.sh`, no case yet) and register it: `shellcheck tests/base-check/run.sh` and task `test:base-check` in `mise.toml`, `- run: mise run test:base-check` in `.github/workflows/check.yml`

## Phase 2: Foundational (blocks every story)

**Purpose**: the clean copy and the agents' rules. Each task leaves every
existing test passing.

- [x] T002 Write the `base-check.sh` cases of quickstart.md section 1 in `tests/base-check/run.sh`, per `contracts/base-check.md` (FR-006, FR-007): output and exit codes, base files only, tree, index, branch and worktree list unchanged, also on `TERM`; receipts; copy replaced and cleaned; anything not ours left alone; `not in the copy:`; offline switches; usage errors
- [x] T003 Implement `.apm/skills/feat/scripts/base-check.sh` (`run`, `clean`, ownership rule, receipt, trailer, offline switches of research.md R4) per `contracts/base-check.md` and `data-model.md` (Receipt, The clean copy) until T002 passes; add `test -f .claude/skills/feat/scripts/base-check.sh` to task `test:apm` in `mise.toml` (FR-003, FR-006, FR-007, SC-004)
- [x] T004 Write `.apm/skills/feat/references/known-red.md` with every rule of `contracts/prompts.md` (`references/known-red.md`: all agents, recording up front, after a move and at the ship) and the report format of `contracts/report.md`; add `test -f .claude/skills/feat/references/known-red.md` to task `test:apm` in `mise.toml` (FR-001, FR-002, FR-004, FR-007, FR-008, FR-012)

**Checkpoint**: the clean copy works on its own; nothing calls it yet.

## Phase 3: User Story 1 - Recognised when it fails, asked about once (P1) MVP

**Goal**: a check broken on main stops the run once, with its errors and no
retry; `approved` covers it in every later phase on that base.

**Independent Test**: first story with nothing red, later docs build failing
with an error the comparison also found, `approved`, further phases with the
same error.

The report format, `step.sh`, `tests/step`, the agents and both skills change
together (FR-029), so they are all in this phase: `mise run test:step` may fail
from T005 until T012, and passes at the end of the phase.

- [x] T005 [US1] In `.apm/skills/feat/scripts/step.sh` (`schema`, `validate`, `parse`) replace the implementer's `Known red` list by `Check errors` and close the `/fix` tester's `Checks` to its four forms with `check:` blocks matched to a `→ fail` item, per `contracts/report.md` (Items, Schema changes); add the reader that turns the blocks into parallel arrays, splitting only at the first `: ` and reading a block above 200 `run` or `base` items as `not compared (too many errors)` with no item (FR-012, FR-028, FR-032, FR-033)
- [x] T006 [US1] In `.apm/skills/feat/scripts/step.sh` implement the canonical form of `data-model.md` (Canonical form, steps 1 to 7 in that order: secrets by `trail.sh redact` before any path, line-number or duration rule; a changed line count is a `step: error:`), the shown form cut at 300 bytes, and command comparison (Check) (FR-009, FR-025, FR-026, SC-006); copy `trail.sh`, `secret-scan.sh` (which it sources) and `base-check.sh` into the scratch skill layout in `tests/step/run.sh`
- [x] T007 [US1] In `.apm/skills/feat/scripts/step.sh` rewrite the known red section for the record of `data-model.md` (Record): file `reports/known-red-<base12>.in.md` written through `state.sh inputs`, fields `Record.key`, `Record.source`, `Record.ended`, `Record.accepted`, `Record.test`, `Record.error` as defined there; Loading (file, else a complete Log list, else `shortened`), Merging (receipt checked for `compared on`), Writing in `commit` after the Log, and the `known red check` Log lines (Log lines); #152's lists and acceptances are not read (FR-001, FR-003, FR-005, FR-013, FR-027)
- [x] T008 [US1] In `.apm/skills/feat/scripts/step.sh` (spawns) print the keys of `contracts/step.md` (Spawn keys) on implementer, `/fix` tester and shipper spawns: `known red:` (`record on` or `on`), `known red rules:`, `base check script:`, `known red file:` (writing the file first), none of them without a base; drop `accepted on <base>` and the `known red` list of the `inputs:` file; a reformat block repeats the replaced spawn's `known red` key; run `base-check.sh clean` before a decision is committed when `<worktree>-base-copy` exists, ignoring its failure (FR-006, FR-020)
- [x] T009 [US1] In `.apm/skills/feat/scripts/step.sh` replace `fail_items` by `kr_judge` (`data-model.md`, Judgement of a report) giving the own failures (`FC`, `FAILS`) and the checks waiting for an answer, and apply it in `dec_feat_6`, `dec_fixes` (which logs `checks: <command> → pass|fail` with no error text), `dec_fix_2` and `dec_fix_3` per the boundaries table of `contracts/step.md`, one gate shared by all checks found broken at a boundary, including `checks pass but known red`; any other stop at a boundary also carries the waiting checks' reason and marks (FR-002, FR-011, FR-014, FR-016)
- [x] T010 [US1] In `.apm/skills/feat/scripts/step.sh` implement the gate and answers: reason `known red on <base7>: <commands>` with no `gates:` softening, `known red:` sub-line marks, lines `known red:`, `known red note:` and `known red error:` (20 then a count) printed at the gate, at soft retries and by `show_gate`; `do_answer` accepts exactly the marked checks on `approved` and `ship with …`, and a gate marked by #152 accepts nothing; acceptance per check and base (`data-model.md`, Acceptance) sets `Record.accepted` and rewrites the file (FR-014, FR-015, FR-016, SC-001)
- [x] T011 [US1] In `.apm/skills/feat/scripts/step.sh` print one `fix known red: <command>` line per check to fix (`data-model.md`, Acceptance, To fix) on every story, fix and bug implementer spawn until the next hard gate line, kept across a retry and `resume` (FR-015)
- [x] T012 [US1] Update `tests/step/run.sh`, `tests/step/fixtures/agents/implementer/*known-red*.md` and `tests/step/expected/*kr*` to the new report form, keeping each #152 case about tests (the two changed on purpose: the reason names the command, a gate with a new failure is marked), and add the US1 cases of quickstart.md section 2 with a receipt written into the scratch worktree's git dir: compared same error and one gate with no retry, `approved` then later story and review fixes, `changed` and `back to 2` with `fix known red`, second broken check, two at one boundary, no comparison for a passing check, `/fix` 2 and 3 per verdict, 4-fixes and 5-fixes (FR-027, FR-030)
- [x] T013 [P] [US1] In `.apm/agents/feat-implementer.agent.md` replace the *Known red* paragraph by the three lines pointing at the rules file (`fix known red:` included), make step 2 compare before it fixes, put `Check errors` and the `Checks` line of `contracts/report.md` in the format block and remove `known red` from the `inputs:` list, per `contracts/prompts.md` (Agents) (FR-002, FR-004, FR-015)
- [x] T014 [P] [US1] In `.apm/agents/feat-bug-assessor.agent.md` (test mode) point item 6 at the rules file, leave recorded or compared errors out of the verdict, write `Checks` in the closed form of `contracts/report.md` (`other:` for what is not a project command) and add `Check errors` to the format block (FR-002, FR-033)
- [x] T015 [US1] Update `.apm/skills/feat/references/harness.md` per `contracts/prompts.md` (Skills and references): printed lines shown as they are, gate content, recommendation, the Override rule with "check", marks, acceptance and `fix known red:` owned by `step.sh`; no `/feat`-only word (FR-014, FR-029)
- [x] T016 [US1] Update `.apm/skills/feat/SKILL.md` phases 6 and 7 and `.apm/skills/fix/SKILL.md` phases 2, 3 and 4: "check" for "tests", the errors shown, the gates of `contracts/step.md`; neither runs a check itself (FR-029)

**Checkpoint**: US1 works for stories, review fixes and `/fix`.

## Phase 4: User Story 2 - What the run broke is never hidden (P1)

**Goal**: any error outside the record, or beyond its count, is the run's own
failure: one retry, then a gate, with the reason main could not be compared.

**Independent Test**: accepted record of three errors, then a fourth, a
duplicate, shifted lines, other roots, no comparison.

- [x] T017 [US2] In `.apm/skills/feat/scripts/step.sh` complete the own-failure side per `contracts/step.md`: retry first with `known red to ask:` sub-lines (also under the `/fix` who-line), then one gate with both reasons where one `approved` accepts the broken checks only; retry `failures` items `<command>: not on main's record: <error>` (20 per check) or `not compared with main (<why>)`; lines `new error:` and `not compared:`; reason `main not compared: <command> (<why>)`; an up-front entry that becomes `not compared` keeps its errors (FR-008, FR-010, FR-011, FR-017, FR-032)
- [x] T018 [US2] Add the US2 cases of quickstart.md section 2 to `tests/step/run.sh` with fixtures under `tests/step/fixtures/agents/` and goldens under `tests/step/expected/`: fourth error, identical fourth, new file with no `base:` item, line, root, duration and temp path ignored, different numbers, `, ` and ` — ` kept whole, `ended: no`, broken plus own at one boundary (same and two checks), `not compared`, missing or wrong receipt and exit code 0, other sha and second comparison ignored, 201 items and 200 matched, secrets and home paths absent from stdout, Log and record (the cases of a URL password that starts with digits and of a token holding `/opt/`) (FR-030, SC-002, SC-006)

**Checkpoint**: US1 and US2 together are the MVP.

## Phase 5: User Story 3 - The up-front record covers every check (P2)

**Goal**: the first implementer records every check it already runs before its
first edit, of any kind.

**Independent Test**: a first report with build, lint and test errors, then
later failures showing them.

- [x] T019 [US3] In `.apm/skills/feat/scripts/step.sh` finish the up-front rules of `data-model.md` (Record, Merging): every failing check of one report recorded as `up front`, decided once per report; the `known red — on <base> (<key>): none` line when the spawn said `record on` and no `before the first edit` block came, also after a reformat turn, none with no step record; `record on` only while the tree equals the base (FR-001, SC-003)
- [x] T020 [US3] Add the US3 cases of quickstart.md section 2 to `tests/step/run.sh`, fixtures and goldens: three entries from one report and one later comparison, the three `none` line cases, first failure of a recorded check asked with no retry, up-front check then `not compared` (broken, then own), #152's test cases still passing (FR-001, FR-027, FR-030)
- [x] T021 [US3] In `.apm/agents/feat-implementer.agent.md` make the known red paragraph written by T013 say that `record on` covers every check run before the first edit, of any kind (build, lint and link check, not only tests), and no check the agent would not run anyway (FR-001, SC-003)

## Phase 6: User Story 4 - The ship and code review respect the answer (P2)

**Goal**: a newly broken check stops the ship before anything is pushed;
reviewers don't report accepted checks.

**Independent Test**: a ship report with a new broken check, a checks-only one
after the PR is open, a code review with an accepted check.

- [x] T022 [US4] In `.apm/skills/feat/scripts/step.sh` (`parse_args`) add `checks <file> ['answer: …']` per `contracts/step.md`: `checks: pass|own|ask|refused:`, its lines and `failing check:` fixed words (A failing check in fixed words), record and Log written, never a gate line, `Current phase` or `last-step.md`; an answer only when the run is shipped (FR-018, FR-023, FR-026)
- [x] T023 [US4] In `.apm/skills/feat/scripts/step.sh` accept `PR: held` with `Checks` and `Check errors` from the shipper and decide it in `dec_ship`: hard gate with the `held` sub-line, `checks fail: …` or `ship held: checks could not be matched`, `approved` ships again, `changed` always valid and goes through the ship fixes with `secret hits: none`; a `PR: <url>` report never gates (FR-018, FR-019)
- [x] T024 [US4] In `.apm/skills/feat/scripts/step.sh` give code reviewer spawns the `known red file:` line when a check is accepted on the base (FR-020)
- [x] T025 [P] [US4] In `.apm/skills/feat/scripts/ship.sh` make `prepare` print `Base: <sha>` after `Notes:`; add the case, and "prepare again after a held ship commits nothing twice", to `tests/ship/run.sh` (FR-018)
- [x] T026 [US4] Add the US4 cases of quickstart.md section 2 to `tests/step/run.sh`, fixtures and goldens: `PR: held` (`approved`, `changed`, own only, nothing to show), `PR: <url>` with a broken check, `checks` pass, own and ask with `last-step.md` unchanged, an answer during a run and once shipped, `failing check:` lines, reviewers' `known red file` after `approved`, `/fix` 5 held (FR-030)
- [x] T027 [P] [US4] In `.apm/agents/feat-shipper.agent.md` ship and fix mode, step 4: compare against `Base:`, write `reports/ship-checks.md`, call `step.sh … checks`, then pass, one round of fixes, or held with its own `PR: held` report; nothing left to push lists each `failing check:` under `Not verified:`; keep its *Last step* paragraph identical to the other agents' (FR-018, FR-019, FR-026)
- [x] T028 [P] [US4] In `.apm/agents/feat-code-reviewer.agent.md` add the `known red file:` rule of `contracts/prompts.md`: an `accepted: yes` check is neither a failed check nor a finding, an unlisted error in it still is unless `source` is `shortened` (FR-020)
- [x] T029 [US4] Update `.apm/skills/feat/SKILL.md` phase 8 and `.apm/skills/fix/SKILL.md` phase 5: the held gate, "nothing was pushed", `changed` recommended when the run has a failure of its own (FR-018)

## Phase 7: User Story 5 - A move onto a new main keeps the answer (P2)

**Goal**: same errors on the new base raise nothing; a new one is asked about,
with the move kept and before any push.

**Independent Test**: move outcomes with same, new and absent errors, in a run
and through `rebase`.

- [x] T030 [US5] In `.apm/skills/feat/scripts/step.sh` carry acceptance across bases (`data-model.md`, Acceptance, Held after a move): `held on <base> (move)` lines from the file or a complete Log list; a block for main's head while the base is older goes to that base's file with no Log line (FR-013, FR-021, SC-005)
- [x] T031 [US5] In `.apm/skills/feat/scripts/step.sh` (`dec_move`, `move_boundary`, `do_answer`, `rebase_spawn`) judge a kept move's checks: log the move with `checks pass` or `checks fail: <command> — <fixed words>`, then the `move` gate marked `known red` (`approved`, `changed`, `back to <N>`, `stop`; `stay` refused); `changed` spawns rebase mode with `action: fix`, the user's words and `fix known red:`, whose `Move: nothing to do` checks are judged like a kept move's (FR-015, FR-021, FR-022, FR-026)
- [x] T032 [US5] In `.apm/skills/feat/scripts/ship.sh` add `publish rebase … --checks-failed` (rebase mode only, else usage error): nothing pushed, branch back on the lease, `PR: conflict` with `Conflicts: none`; cases in `tests/ship/run.sh` (FR-023)
- [x] T033 [US5] Add the US5 cases of quickstart.md section 2 to `tests/step/run.sh`, fixtures and goldens: kept move with same errors (`held` line), earlier file missing (complete list, `more` line, cut error), new error and each answer, error absent from the new base, `checks` shipped with a waiting check and an own failure then `answer: approved`, record file deleted (complete and `shortened` entry), a move in `/fix`, a gate open from #152 (FR-021, FR-022, FR-027, FR-030)
- [x] T034 [P] [US5] In `.apm/agents/feat-implementer.agent.md` rebase mode: step 8 compares first and never makes an error of the new main a decision item; add `Action: fix` per `contracts/prompts.md` (FR-021, FR-022)
- [x] T035 [P] [US5] In `.apm/agents/feat-shipper.agent.md` rebase mode: a check failing after `Brought in:` runs `publish rebase … --checks-failed`, with no comparison, fix or note item (FR-023)
- [x] T036 [US5] Update `.apm/skills/feat/references/move.md` (gate on a kept move, `action: fix`, `<result>` format, how an answer holds instead of the dropped list) and `.apm/skills/feat/references/rebase.md` (step 4 keys, `checks` call, hard gate before the push and its answers, `Check fixes:` union, PR note text, the second `conflict`) per `contracts/prompts.md`; no `/feat`-only word (FR-022, FR-023, FR-026)

## Phase 8: User Story 6 - The reviewer and the user see what was accepted (P3)

**Goal**: the PR lists accepted checks in a short, safe form.

**Independent Test**: PR body from a record with more than 20 errors, secrets,
absolute paths and markup.

- [x] T037 [US6] Add `known-red <state file> <base>` to `.apm/skills/feat/scripts/state.sh` per `contracts/step.md` (checks accepted or held on that base, code spans with backticks as `'`, 20 errors then a count, `stopped before its end` note, nothing for #152's lists), with the `known-red` cases of quickstart.md section 3 in `tests/state/run.sh` (FR-024, FR-025, FR-026)
- [x] T038 [US6] In `.apm/skills/feat/scripts/ship.sh` put `### Already broken on main` before `### Not verified` in ship and fix mode, and the same output indented after the `--pr-note` line in rebase mode, inside the text `secret_rule` reads; cases (present, absent, rebase note) in `tests/ship/run.sh`, adding the scripts `state.sh known-red` needs to its scratch layout (FR-024, FR-025, SC-006)
- [x] T039 [US6] Add to `tests/step/run.sh` the case of quickstart.md section 2 with 23 errors (20 and `… and 3 more` in gate and Log, the 23rd matches) and the home, worktree and secret path cases at the gate (FR-013, FR-025, SC-006)

## Phase 9: Polish

- [x] T040 [P] Update `docs/develop/workflow/state-file.md`, `docs/develop/workflow/feat-phases.md`, `docs/develop/workflow/fix.md`, `docs/develop/workflow/_index.md` (outside the `sizes-start`/`sizes-end` blocks) and `docs/develop/workflow/rebase.md` per `contracts/prompts.md` (Docs) (FR-031)
- [x] T041 [P] Update `docs/use/configure/gates.md`, `docs/use/run/answer-a-gate.md` and `docs/use/run/when-main-moves.md` per `contracts/prompts.md` (Docs) (FR-031)
- [x] T042 [P] Add `base-check.sh`, `references/known-red.md` and `mise run test:base-check` to `docs/develop/architecture.md`, `docs/develop/contributing/setup.md`, `docs/develop/contributing/tests-and-lint.md` and `.claude/CLAUDE.md` (FR-031)
- [x] T043 Run `mise run lint`, `mise run test:apm`, `mise run docs` and every `mise run test:*` task in `mise.toml`, and fix what fails; `docs/img` must be unchanged (SC-007)
- [x] T044 Run the by-hand check of quickstart.md section 1 (`base-check.sh run` on this worktree and its base) and report whether auto mode and the worktree guard allowed it; quickstart.md section 5 (a real run in a scratch project) is listed as not verified if not done (FR-006)

## Dependencies & Execution Order

- Phase 1, then Phase 2 (T002 before T003; T003 and T004 both edit
  `mise.toml`).
- US1 (Phase 3) needs Phase 2. US2 needs US1's `kr_judge` and gate.
- US3 needs US1. US4 needs US1 and US2. US5 needs US4's `checks` form.
  US6 needs US1 (acceptance lines); T038 needs T025 only for the file it
  shares.
- Polish last.
- Tasks in `step.sh`, `tests/step/run.sh`, `ship.sh` or one agent file are
  never parallel with each other.

## Parallel Examples

- US1: T013 and T014 (two agent files) beside T009.
- US4: T025 (`ship.sh`), T027 (shipper) and T028 (code reviewer).
- US5: T034 (implementer) and T035 (shipper).
- Polish: T040, T041, T042.

## Implementation Strategy

MVP: Phases 1 to 4 (US1 and US2). US1 alone removes the stop but is not safe
to use without US2's cases. Then US3, US4, US5, US6 in order, each checked by
its own `tests/step`, `tests/ship` or `tests/state` cases, then the docs.

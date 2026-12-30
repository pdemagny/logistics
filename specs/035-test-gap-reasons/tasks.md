# Tasks: `/fix` goes on after its test when what's left can't be checked here

**Input**: design documents in `specs/035-test-gap-reasons/` (spec.md, plan.md, research.md, data-model.md, contracts/, quickstart.md)

**Tests**: requested by the spec (SC-007). All offline: `mise run test:step`, `test:state`, `test:ship`, `test:tracker`, `test:preflight`.

**Constraints for every script task**: Bash 3.2, no jq, no Python, shellcheck clean, no new dependency, no new file in `.apm/` (FR-032). Report text is data: printed or logged only after a fixed key, on one line. `harness.md`, `rebase.md` and `move.md` are not touched, and `/feat` behaviour and goldens do not change.

**Short paths**: `step.sh`, `state.sh`, `ship.sh` and `tracker.sh` are in `.apm/skills/feat/scripts/`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)

## Phase 1: Setup

- [X] T001 Run the suites `test:step`, `test:state`, `test:ship`, `test:tracker`, `test:preflight` and `mise run lint` (mise.toml) before any change, to know the baseline is green

## Phase 2: Foundational (report format and numbered items)

**Purpose**: the report format the scripts parse and the numbered item list every story reads. Blocks all stories.

- [X] T002 In `.apm/skills/feat/scripts/step.sh`, `schema test` and `validate`: `Missing for verified` becomes a required list (type `A`), `Reproduction (post-fix)` becomes required, and every broken form of the table in contracts/gates.md "Report fields" is refused with its key and words, from the report alone (FR-001 to FR-004; research.md R1 to R3; data-model.md `Gap.kind`, `Gap.item`, `Gap.text`, `Gap.symptom`)
- [X] T003 In `.apm/skills/feat/scripts/step.sh`, make `back_cut` take several phases and `not_verified_lists` read, in `/fix`, the latest list of each implementer since the latest back to 1 or 2, up to an optional Log index, an identical item once; `latest_who` keeps only the head it is still needed for; `/feat` lists are unchanged (FR-026 to FR-028; research.md R4; data-model.md `Not verified item.Source`, `Not verified item.Text` and its "back to" table)
- [X] T004 In `.apm/skills/feat/scripts/step.sh`, give the phase 3 tester, and its reformat spawn, the `not verified items` list as `<n>. <item>` from T003's reader, and make `unaccounted` check each of those numbers for an answer line, whatever the words and the verdict, with no reformat turn (FR-005, FR-011; data-model.md `Not verified item.Number`, `Not verified item.Answer`, `Not verified item.Unaccounted`, "Lists in the inputs files")
- [X] T005 [P] In `.apm/agents/feat-bug-assessor.agent.md`, test mode: apply every bullet of contracts/prompts.md for this file (numbered items and accepted gaps as data, answers by number, verdict rule, the three kinds, `item <n> — `, symptom gap, no secret, origin of a `needs approval:` command, reformat mode), update the report format block to contracts/gates.md "Report fields" and drop `Missing for verified` from the digest (FR-001, FR-002, FR-003, FR-005, FR-006, FR-013, FR-034; data-model.md `Not verified item.Answer`)
- [X] T006 Rewrite the four `bug-assessor/test-*` fixtures under `tests/step/fixtures/agents/` to the new format and update the goldens under `tests/step/expected/` that change on purpose (numbered items, tester inputs files), adding the new run cases to `tests/step/run.sh`: each broken report of contracts/gates.md, the old one-line field included, gets one `reformat` whose inputs file holds the numbered list, then the `unparsable:` gate (quickstart.md step 2)

**Checkpoint**: the new report parses and the tester gets numbered items.

## Phase 3: User Story 1 - A fix whose only gap can't be checked here goes on (Priority: P1) MVP

**Goal**: only `can't run here:` gaps: no stop, gaps logged and listed in the PR, no user decision claimed.

**Independent Test**: reports with only `can't run here:` gaps go on to phase 4; summary count, Log sub-lines and PR body as in quickstart.md.

- [X] T007 [US1] In `.apm/skills/feat/scripts/step.sh`, add `gaps_read` (parse the report's gaps, symptom gap moved first, control characters to spaces, an identical gap once), `gaps_log` (`    - gap: ` sub-lines under every `3 Test` line: soft, hard, retry, `unaccounted items`) and `gaps_out` (`gaps:` count at every `3 Test` decision; `gap:` lines at a hard gate only and on `resume` through `show_gate`) (FR-007, FR-010, FR-016; research.md R9; contracts/gates.md "Output"; data-model.md "Log lines", `Gap.kind`, `Gap.item`, `Gap.text`, `Gap.symptom`)
- [X] T008 [US1] In `.apm/skills/feat/scripts/step.sh`, `test_rows` `partial` row: the reasons `partial: <n> gap(s) (<counts>)`, `regression: <n>` and `needs approval: <n>` with their defaults; only `can't run here:` gaps is soft, logged `[soft] — partial: …`, and goes where `verified` goes (phase 4, or the ship after review or ship fixes), with `size: hard` still stopping (FR-007, FR-008, FR-010; contracts/gates.md "Decision, first match wins"; research.md R6)
- [X] T009 [US1] Add the soft cases to `tests/step/run.sh` with goldens: only `can't run here:`; reproduction `not-run` with its symptom gap first and second; the `/fix` `3 Test` goldens that change to `partial: 1 gap (…)` (quickstart.md step 2)
- [X] T010 [P] [US1] In `.apm/skills/feat/scripts/state.sh`, add `test-gaps` (the `gap:` and `gap accepted:` sub-lines of the last test's line, printed as `gap: <kind>: <text without its item part>`) and make `shipped-verdict` read the latest tagged `3 Test` line since the latest back to 1 or 2, with the verdict taken as in contracts/gates.md "`state.sh`" and `partial — not asked` for a soft `partial` nobody was asked about; that gate's `ship with <x>` answer is still printed and older forms answer as today (FR-016, FR-018; research.md R11, R12; usage text and header comment included)
- [X] T011 [US1] In `.apm/skills/feat/scripts/ship.sh` `build_body`, fix mode: list every gap from `state.sh test-gaps` first under "Not verified" as ``- <kind>: `<text>` `` with the text's backticks as `'`, symptom gap first, and write the verdict lines `partial: the run went on without asking, see "Not verified"` and `partial, see "Not verified"`; the closing line is unchanged (FR-016, FR-018, FR-019, FR-021; contracts/gates.md "PR body")
- [X] T012 [US1] Add cases to `tests/state/run.sh` (`test-gaps` normal and none, the last of two `3 Test` lines, a soft line followed by untagged entries; `partial — not asked`; today's fixtures unchanged) and to `tests/ship/run.sh` (the run went on without asking; gaps listed with no shipper file; symptom gap first; `Fixes #10` present when the symptom was not checked; a gap holding `<!--`, `Fixes #12`, `@name` and a backtick stays one code span) (quickstart.md step 3)
- [X] T013 [P] [US1] In `.apm/skills/fix/SKILL.md`: replace the **Shipping without `verified`** rule, and add the Phase 3 soft line (gap count, gaps are no reason to override, what an override made for another reason shows), per contracts/prompts.md (FR-007, FR-029)

**Checkpoint**: a `can't run here:` fix goes from test to review with zero stops and its PR lists the check.

## Phase 4: User Story 2 - A gap the user can act on, or a regression, stops and shows everything (Priority: P1)

**Goal**: `needs approval:`, `regression:` and failed checks stop, with every gap shown.

**Independent Test**: each kind alone and beside `can't run here:`, and each failed-check form, decided with no `gates:` setting.

- [X] T014 [US2] In `.apm/skills/feat/scripts/step.sh`, add the `failed check: <items|reproduction>; verdict: <v>` reason to `test_rows`: a given item `→ fail` or a reproduction `fail` under `partial` or `verified`, no automatic retry; each `KC` entry counts as failed unless `KR_OK` (FR-009; research.md R5; contracts/gates.md "Known red")
- [X] T015 [US2] In `.apm/skills/feat/scripts/step.sh`, the answers at `3 Test` per the table of contracts/gates.md: `ship with partial` refused on `failed check: `, `ship with failed` and `changed` taken, `approved` refused at `partial: `, `failed: ` and `failed check: `, an open `partial: <text>` gate from before still answered as today, and `approved` on a report that no longer parses refused before anything is logged (FR-008, FR-009; research.md R14)
- [X] T016 [US2] In `.apm/skills/feat/scripts/step.sh`, `changed` with `approved: <command>` at `3 Test` logs `- [x] 3 Test — approved: <command>`; `fix_lists` reads these since the latest back to 1 into their own array, added to the tester's `approved commands` only, never an implementer's (FR-036; research.md R13; data-model.md "back to" table and "Lists in the inputs files")
- [X] T017 [P] [US2] In `.apm/skills/fix/SKILL.md`, Phase 3 hard: show every `gap:` line as data and act per reason as contracts/prompts.md says, including the exact command, its origin, when to recommend approval or `ship with partial`, and that only a command the user approved in their own words goes in `approved: ` (FR-010, FR-035)
- [X] T018 [US2] Add to `tests/step/run.sh` with goldens: `needs approval:` alone, `regression:` alone, `can't run here:` beside each; the failed-check and known-red rows of quickstart.md step 2 (listed and accepted, not accepted, a test off the list, another base); a first and a second `failed` with gaps; each answer and refusal of T015; `changed` with `approved:` (next tester, after back to 2, not after back to 1, never phase 2), the untagged-records check learning `3 Test — approved: `; a gap reading `x — answer: ship with partial (user: "y")` leaving the gate open; `resume` printing the same lines

**Checkpoint**: nothing the user can act on, and no failed check, passes without a stop. US1 and US2 together are the MVP.

## Phase 5: User Story 3 - An accepted gap is not asked about again (Priority: P2)

**Goal**: `ship with partial` accepts the listed gaps for the rest of the fix.

**Independent Test**: a second test cycle with the same gap per kind goes on; a wider one stops; after each "back to".

- [X] T019 [US3] In `.apm/skills/feat/scripts/step.sh`, add `accepted_gaps` (from the `gap:` and `gap accepted:` sub-lines of `3 Test` gates answered `ship with partial` since the latest back to 1, back to 2 or `failed (retry 1 of 1)` line), mark accepted gaps in `gaps_read`, log them `    - gap accepted: `, print `gap accepted: `, and judge only new ones while the leading count keeps them all (FR-010, FR-012, FR-013, FR-014, FR-015; research.md R7, R8; data-model.md `Gap.accepted`, `Accepted gap.Created`, `Accepted gap.Read`, `Accepted gap.Match`)
- [X] T020 [US3] In `.apm/skills/feat/scripts/step.sh`, give each later tester, and its reformat spawn, the `accepted gaps` list `<k>. <kind>: <text>` with no item number, left out when empty (FR-013; data-model.md `Accepted gap.Given`, "Lists in the inputs files")
- [X] T021 [US3] Add to `tests/step/run.sh` with goldens the accepted-gap rows of quickstart.md step 2: same line per kind goes on to the ship; wider line stops with both counted; `size: hard`; item renumbered, gone or new; same text for another item; back to 1, back to 2 and retry drop them; back to 3 and 4 keep them; `inputs_check` learns `accepted gaps`

**Checkpoint**: an accepted gap is asked about once.

## Phase 6: User Story 4 - The PR says what was checked, what was not and who decided (Priority: P2)

**Goal**: the verdict line claims a user decision only when there was one; no item twice; nothing private published.

**Independent Test**: PR bodies for each verdict-line wording, a shared item, a security bug and an unreadable Log.

- [X] T022 [US4] In `.apm/skills/feat/scripts/state.sh` `shipped-verdict`, add the remaining rows of contracts/gates.md: `<v> — ship with <x> (user: "…")` for that gate's answer or a `gap accepted:` sub-line, ` with a failed check`, `verified` never claiming a decision (also `gates: hard; verdict: verified`), `unaccounted items:` verdicts, `failed: ` text not read, a line with no verdict falling back to test.md (FR-018; research.md R12)
- [X] T023 [US4] In `.apm/skills/feat/scripts/ship.sh` `build_body`, render those values per contracts/gates.md "PR body", and when `test-gaps` fails put its first line under "Points to look at" and the "could not be read" item first, never `none` (FR-016, FR-018)
- [X] T024 [US4] In `.apm/skills/feat/scripts/step.sh` `enter_ship`, give the shipper only the implementers' items that no gap of the last test covers (matched by number in that test's list, compared as whole lines), and no gap (FR-016; data-model.md "Lists in the inputs files", "Log lines")
- [X] T025 [US4] In `.apm/skills/feat/scripts/step.sh`, security bug: `gaps_log` writes the one `    - gaps: <counts>; items <n…|none> (security bug: text not logged)` line, no accepted gap is carried, `enter_ship` still leaves covered items out, and commands approved at `3 Test` are written to `reports/3-approved.in.md` through `state.sh inputs` before the `approved: <n> (security bug: text not logged)` record, read back only when the line count matches, else none with no error (FR-013, FR-020, FR-037; research.md R10, R13; data-model.md `Accepted gap.Security bug`, "The private file")
- [X] T026 [US4] In `.apm/skills/feat/scripts/state.sh`: `test-gaps` prints `count: <kind>: <n> (security bug: text not published)` from the `gaps:` line, and `redact-notes` removes the `gap:` and `gap accepted:` texts and the `3 Test — approved: ` commands, a second run changing nothing (FR-020; contracts/gates.md "`state.sh`"; data-model.md "Log lines")
- [X] T027 [P] [US4] In `.apm/agents/feat-shipper.agent.md`, fix mode: the gaps are the script's to list, never copied into the notes or `PR not verified:`, and `Summary:` never calls a `partial` verified and on a security bug gives only the verdict and the number of checks per result (FR-020, FR-021; contracts/prompts.md)
- [X] T028 [P] [US4] In `.apm/skills/fix/SKILL.md`: the security bug warning at the gate commands names a gap's text and an approved command, and the final message gives the last test's gap count as "listed in the PR" (FR-020; contracts/prompts.md)
- [X] T029 [US4] Add to `tests/state/run.sh` and `tests/ship/run.sh`: each `shipped-verdict` row and PR wording of quickstart.md step 3, `verified` after an accepted `partial`, `failed` shipped, a stub state script failing `test-gaps`, the security counts with no text, `redact-notes` twice; ship mode goldens unchanged
- [X] T030 [US4] Add to `tests/step/run.sh` the security-bug and ship rows of quickstart.md step 2 (counts only, no `accepted gaps` list, `approved: 1` then `2`, private file deleted, extended or after back to 1; the shipper's list with no gap and no covered item)

**Checkpoint**: the PR alone tells the person merging what was not checked and who decided.

## Phase 7: User Story 5 - Not verified items are matched by number and survive a "back to" (Priority: P2)

**Goal**: rewording never stops the run, a left-out number always does, and #180 is fixed.

**Independent Test**: reworded and left-out numbers; then back to 2, 3, 4 and 5.

- [X] T031 [US5] In `.apm/skills/feat/scripts/step.sh`, the `unaccounted items` gate logs and prints the gaps (T007), and `approved` there re-runs the verdict rows without `gates: hard` (FR-010, FR-011; contracts/gates.md "Decision", "Answers"; data-model.md `Not verified item.Unaccounted`)
- [X] T032 [US5] Add to `tests/step/run.sh` with goldens: a reworded item goes on; a number left out on `verified`, `partial` and `failed`, and `Not verified items: n/a` with items given, stop; `approved` there with each gap kind; lists of `2` and `4 implementer` across back to 2, 3, 4 and 5 for the tester and the shipper; a second list replacing the first (quickstart.md step 2; SC-004, SC-006)

**Checkpoint**: no implementer item is lost on back to 3 or later.

## Phase 8: User Story 6 - A project sets whether each kind stops (Priority: P3)

**Goal**: `cant-run-here` and `needs-approval` under `gates: fix: test:`.

**Independent Test**: parse accepted and refused places; decide the boundary with each key at its default and flipped.

- [X] T033 [P] [US6] In `.apm/skills/feat/scripts/tracker.sh` (`phase_reasons`, `gate_reason`, `cmd_gates`), add `TEST_REASONS="cant-run-here needs-approval"` with the values, tokens, shown values and refusals of contracts/config.md (FR-022, FR-025)
- [X] T034 [US6] In `.apm/skills/feat/scripts/step.sh` and `.apm/skills/feat/scripts/state.sh`, add `TEST_REASONS` beside `ASSESS_REASONS` and accept the tokens in both `canon_gates`, on `fix.3` only, after its size tokens, in order (FR-022; data-model.md "Gates: tokens")
- [X] T035 [US6] In `.apm/skills/feat/scripts/step.sh`, move `assess_key`'s cell rule to a helper taking the gate and the size, and make `test_rows` honour the keys: `<key>: hard` for a key written `hard` with new gaps of its kind, `needs-approval: soft` goes on and runs nothing, `regression:`, failed checks and unaccounted items untouched (FR-023, FR-024; research.md R6)
- [X] T036 [US6] Add to `tests/tracker/run.sh` and `tests/preflight/run.sh` the cases of quickstart.md step 1 (both keys in every value form, refusals with line and hint, other phases and `/feat`, existing fixtures unchanged, `gates shown:`)
- [X] T037 [US6] Add to `tests/state/run.sh` and `tests/step/run.sh`: `Gates:` values with the two tokens accepted and misplaced, misordered or doubled ones refused; `cant-run-here: hard`, `needs-approval: soft`, both per size; with both `soft`, a regression, a failed item, a known-red item on a list nobody accepted, a reproduction `fail` and a left-out number all stop (SC-002)

**Checkpoint**: all six stories work.

## Phase 9: Polish and cross-cutting

- [X] T038 [P] Update `docs/use/configure/gates.md` and `docs/use/run/fix-a-bug.md` per contracts/prompts.md "Docs" (`docs/use/` pages name no agent and no script; follow docs/develop/contributing/writing-docs.md) (FR-025, FR-029, FR-031)
- [X] T039 [P] Update `docs/develop/workflow/fix.md`, `docs/develop/workflow/_index.md` (outside the `sizes-start`/`sizes-end` blocks) and `docs/develop/workflow/state-file.md` per contracts/prompts.md "Docs" (FR-029, FR-030, FR-031)
- [X] T040 Run quickstart.md step 4: `mise run lint`, `mise run test:apm`, every `mise run test:*` suite, `mise run docs` with no `WARN`, `git diff --stat docs/img` empty, and `grep -rn "Missing for verified" .apm docs` showing no copy of the old one-line form (FR-030, FR-032, SC-007)
- [X] T041 Check that no file or commit of this change carries a closing reference for #165 or #180, and report that `Fixes #180` must be added to the PR body by hand once the PR is open (FR-033)

## Dependencies and execution order

- Phase 1, then Phase 2 (blocks every story).
- US1 (T007 to T013) first: its gap parsing and logging are what US2, US3 and US4 read.
- US2 needs US1. US3 needs US1 and US2 (answers). US4 needs US1 to US3 (accepted gaps, approved commands).
- US5 needs only Phase 2 and T007 (gaps logged at the `unaccounted items` gate); its `approved` case needs T015.
- US6 needs US1 and US2; T037's loop also needs US5.
- Polish last.
- Tasks editing `step.sh` or `tests/step/run.sh` run one after another, never in parallel.

## Parallel opportunities

- Phase 2: T005 (agent) beside T002 to T004 (`step.sh`).
- US1: T010 (`state.sh`) and T013 (skill) beside T007 to T009.
- US2: T017 (skill) beside T014 to T016.
- US4: T027 (shipper) and T028 (skill) beside the script tasks.
- US6: T033 (`tracker.sh`) beside T034 and T035.
- Polish: T038 and T039.

## Implementation strategy

- **MVP**: Phases 1 to 4 (T001 to T018): a `can't run here:` run goes on and its PR lists the gaps, while regressions, approvals and failed checks still stop. US1 alone is not shippable.
- Then US3, US4, US5, US6, docs, each checkpoint keeping the suites green.
- The change ships as one `feat` commit (plan.md "Order"): report format, `step.sh`, its tests, the shipper and the skill change together (constitution IV). Its subject tells users that `/fix` goes on after a test whose gaps can't be checked here.

# Tasks: Gates set per reason

**Input**: `specs/030-gate-reasons/` (spec.md, plan.md, research.md, data-model.md, contracts/config.md, contracts/review.md, contracts/prompts.md, quickstart.md)

**Prerequisites**: plan.md, spec.md

**Tests**: the plan lists the test suites to change (tests/tracker, tests/preflight, tests/state, tests/step); each task that changes behaviour updates the goldens it breaks in that task. The brief did not ask for TDD, so a test task sits beside the code it checks.

## Format: `- [ ] [ID] [P?] [Story] Description with file path`

- Paths are relative to the worktree root.
- All scripts: Bash 3.2, no jq, no Python, shellcheck clean.
- Same-file tasks are never `[P]`.
- Commit order (plan, Order): tracker + tests, state + tests, preflight + tests, step + tests, review-summary, reviewer/harness/skills together, docs. The main commit is `feat!`; `Closes #161` only in the PR body.

## Phase 1: Setup

- [X] T001 Run `mise run lint` and every `mise run test:*` on the untouched worktree to record the green baseline (no file changes)

## Phase 2: Foundational (the notation every story reads)

**Purpose**: the parser maps names to numeric cells and the canonical token set widens; nothing else works before it.

- [X] T002 Extend `parse_config` in `.apm/skills/feat/scripts/tracker.sh`: keys match `^[a-z0-9][a-z0-9-]*$`, indent 6 allowed under a gates phase, phase-name table per skill (`fix` at indent 4 is the Fix phase), a flow line `{ <reason>: <value>, … }` split at commas outside braces (contracts/config.md, Grammar)
- [X] T003 Rewrite `gate_value` in `.apm/skills/feat/scripts/tracker.sh` as a one-reason value parser (`<skill>.<n>[.<reason>]` token prefix; scalar or one-line size mapping; today's size-mapping messages with path `gates.<s>.<p>.<k>`)
- [X] T004 Update `cmd_gates` in `.apm/skills/feat/scripts/tracker.sh` to walk phases, reasons in R2's order (research.md), then sizes, and print `<tokens> | <shown>` (shown: `plan.size=hard code-review.bugs.large=hard`), `none` unchanged
- [X] T005 [P] Widen `canon_gates` in `.apm/skills/feat/scripts/state.sh` to accept reason tokens (`<skill>.<n>.<reason>[.<size>]`, reasons only on `feat.7`/`fix.4`, `criterion` only on `feat.7`, R2 order, plain or size tokens per reason never both; contracts/config.md, last section)
- [X] T006 [P] Apply the same `canon_gates` change to its copy in `.apm/skills/feat/scripts/step.sh` (data-model.md, Gates field)
- [X] T007 Migrate `tests/tracker/fixtures/gates.yml` and every gates case in `tests/tracker/run.sh` to the new notation (block and flow lines, quotes, comments, both skills, the brief's example, `<tokens> | <shown>` output, size tokens unchanged)
- [X] T008 [P] Add `init` accept/refuse cases for reason tokens (order, plain-and-size for one reason, `criterion` under `fix`, a reason on a phase but 7/4) in `tests/state/run.sh`
- [X] T009 [P] Extend `tests/step/run.sh` case 15's non-canonical `Gates:` values with reason-token cases

**Checkpoint**: `mise run test:tracker test:state` pass; `tracker.sh gates` prints cells for the new notation.

## Phase 3: User Story 3 - One notation by phase name, with refusals that say the fix (Priority: P1)

**Goal**: any old or invalid form is refused at setup with its line and exact replacement; "Gates in force" shows names.

**Independent Test**: `mise run test:tracker` and `mise run test:preflight` cover each refused and accepted form.

- [X] T010 [US3] Add the refusal rows of contracts/config.md (phase number with and without a name, unknown phase, scalar on a phase, sizes-only flow line, finding reason off `code-review`, `criterion` under `fix`, unknown key, bad value, malformed or empty flow line, duplicate reason, indent-6 after a flow line or outside a phase, bad indentation) with hints rendered from the parsed value to `parse_config` in `.apm/skills/feat/scripts/tracker.sh`; echo a key only once it matched the pattern (FR-018, FR-019)
- [X] T011 [US3] Add one case per error row (hints word for word; a key with spaces or capitals never echoed; `7: hard` under `feat`, `4: hard` under `feat` and `fix`, `6: { large: soft }`) and check `tracker.sh check` refuses a bad section before any gh call in `tests/tracker/run.sh`
- [X] T012 [US3] Split the line in `step_gates` of `.apm/skills/feat/scripts/preflight.sh` into `gates: <tokens>` and, when not `none`, `gates shown: <shown>` (after `board:`, before `default:`)
- [X] T013 [US3] Update `tests/preflight/run.sh`: the stub's line split into `gates:` and `gates shown:`, `gates: none` without `gates shown:`, and with the real tracker.sh each refused form stopping setup with `stop: origin/main:.logistics.yml line <n>: <message>` and no `gates:` line
- [X] T014 [US3] Update Setup in `.apm/skills/feat/SKILL.md` and `.apm/skills/fix/SKILL.md` to keep and show `gates shown:` (FR-017); `S init` still gets `Gates=<gates: value>`; keep the banned phrases out (contracts/prompts.md)

**Checkpoint**: US3 acceptance scenarios 1-5 hold; `mise run test:tracker test:preflight` pass.

## Phase 4: User Story 1 - Fewer, clearer stops at code review with no configuration (Priority: P1) MVP

**Goal**: every finding ends with a leaning, "ok" takes every leaning but the two own-answer kinds, a Security `apply` goes without a stop.

**Independent Test**: `mise run test:step` on fixture reports with no `Gates:` field.

- [X] T015 [US1] Add `REC_CODE_RE` (`apply | skip (<why>) | user apply|skip (<why>)`) and `lean_of` in `.apm/skills/feat/scripts/step.sh`; set `M_LEAN`, `M_WHY`, `M_RWHY` arrays (data-model.md, Finding)
- [X] T016 [US1] Rewrite `merge_rules 0` in `.apm/skills/feat/scripts/step.sh` per contracts/review.md's table: rule 2 by leaning (earlier kept with its why), rule 3 only on a leaning split or two applies with other fixes (earliest-apply leaning), rule 4 to `user skip`, rule 5 unchanged, rule 6 removed; `merge_rules 1` untouched but for `M_LEAN`
- [X] T017 [US1] Add `/feat`'s not-met criteria as `A<n>` Acceptance findings (`user apply (criterion not met)`) in `merge_code` after the rules, and group `A` in `merge_ids`, `apply_ord`, `log_ids` (`^([ABSPCRDW]|\[std\])[0-9]+$`), `log_apply` in `.apm/skills/feat/scripts/step.sh` (FR-014)
- [X] T018 [US1] Make `mcount` count by leaning (`MC_APPLY` every apply-leaning finding) and print `counts:` and `finding:` lines with final recs (incl. the `A` form) in `.apm/skills/feat/scripts/step.sh`
- [X] T019 [US1] Add `resolve_code` for the default path in `.apm/skills/feat/scripts/step.sh`: own findings (no leaning, or Security leaning skip) → reason `<ids> need their own answer` always; a decision → `<ids> need you`; a plain finding (Security `apply` included, listed in `auto-applied`) goes on; wire it into `review_gate`'s code branch with `/feat` hiding `need you` while the size reason holds and `/fix` always listing it (contracts/review.md, Resolution)
- [X] T020 [US1] Update `review_answers` and `review_outcome` in `.apm/skills/feat/scripts/step.sh`: "ok" picks every apply-leaning finding not left and rejects every skip-leaning one; `fix`/`leave <id>` override; an own finding not named is `refused: <ids> need an answer` at every size; design gates unchanged
- [X] T021 [US1] Update `tests/step` fixtures (`tests/step/fixtures/agents/code-reviewer/*`) and goldens (`tests/step/expected/*`) for merge goldens 3, 4, 5, 6 and the "user finding, criterion not met" case; add cases for: plain `apply`/`skip` plus Security `apply` → soft with no `decided:` line; `user apply` → hard `need you`, `approved` alone fixes it; invalid rec or Security `skip` → `need their own answer`, `approved` refused; rule-2 golden (two skips with other whys, `apply` and `user apply` with one fix → one finding; a leaning split → `disagree`); a not-met criterion → `A1`
- [X] T022 [P] [US1] Update the *Recommendation* and *Report* parts of `.apm/agents/feat-code-reviewer.agent.md` to the four `rec` values and the Security wording (contracts/prompts.md)
- [X] T023 [US1] Update `.apm/skills/feat/references/harness.md` *Review findings* (final recs, order: own-answer first, then `user` with their lean, then others; "ok" takes every leaning; the `S` notice) and the phase 7 *Hard* paragraph in `.apm/skills/feat/SKILL.md` and phase 4's reasons bullet in `.apm/skills/fix/SKILL.md` to point at that order; keep `/feat`-only words and the banned phrases (`reviewers disagree`, `same spot`, `no valid recommendation`) out of harness.md
- [X] T024 [P] [US1] Update the Gate sentence in `.apm/skills/tiny/SKILL.md` (a `user` finding, a Security finding left unfixed, a `rec:` outside the four values; at most one line added, 200 lines cap)

**Checkpoint**: US1 acceptance scenarios 1-5 hold on fixtures; `mise run test:step` and `mise run lint` pass.

## Phase 5: User Story 2 - A project marks finding reasons soft or hard (Priority: P1)

**Goal**: section and why keys decide findings by the FR-009 order.

**Independent Test**: `mise run test:step` cases with a `Gates:` field per scenario.

- [X] T025 [US2] Add `reason_cell <reason>` (token `<skill>.<n>.<r>.<size>`, else `<skill>.<n>.<r>`, else `auto`; n=7 `feat`, 4 `fix`) to `.apm/skills/feat/scripts/step.sh`, as `gate_cfg` reads the size
- [X] T026 [US2] Extend `resolve_code` in `.apm/skills/feat/scripts/step.sh` with the order own → written `hard` (section key any finding, why key decisions; reason `<key>: hard (<ids>)` once per key in R2 order, `M_HK`) → written `soft` (section key decisions only, why key any section; leaning taken, `M_RES=soft`) → default; disagreements get `disagree`, high-confidence bug skips `bug-skip` (FR-009–FR-014)
- [X] T027 [US2] Make `review_gate` add the `<key>: hard` reasons per FR-015 in `.apm/skills/feat/scripts/step.sh`: `/feat` lists none of `<key>: hard`/`need you` while the size reason holds, `/fix` always, `need their own answer` always; reason order per contracts/review.md
- [X] T028 [US2] Add `tests/step` cases (fixtures, goldens): `prose: soft` + `judgement` finding soft, with `judgement: hard` added hard `judgement: hard (W1)`; `readability: soft disagree: hard` + disagreement → hard `disagree: hard`; `security: hard` + Security `apply` → hard `security: hard (S1)`; `security: soft` + Security skip → still `need their own answer`; `feat.7.large=soft feat.7.bugs.large=hard` small soft, large `bugs: hard (B1)`; `feat.7=hard` shows no `<key>: hard`/`need you` reason and `fix.4=hard` lists them; `criterion=soft` sent as a fix; a per-size cell with a size left out is `auto`; `same_run`/`same_verdict` where a gate must read as another
- [X] T029 [US2] Update `.apm/skills/feat/SKILL.md` phase 7 and `.apm/skills/fix/SKILL.md` phase 4 text for the new reasons (`<key>: hard (<ids>)`, `<ids> need their own answer`) and `.apm/skills/feat/references/harness.md`'s reason list (contracts/prompts.md); keep banned phrases out
- [X] T030 [US2] Update case 16's `.logistics.yml` in `tests/step/run.sh` to the new notation

**Checkpoint**: US2 acceptance scenarios 1-6 hold; `mise run test:step` passes.

## Phase 6: User Story 4 - The PR shows what was decided without the user (Priority: P2)

**Goal**: each decision resolved soft is recorded once in the Log and the PR body; a reverted Security fix stops the review fixes.

**Independent Test**: `mise run test:step` (Log lines) and `mise run test:state` (`review-summary` golden).

- [X] T031 [US4] Add `soft_text` (why from either rec form) and the `decided:` sub-lines in `.apm/skills/feat/scripts/step.sh`: `    - decided: <id> <Section> — <why key> — <fixed|left> — <record why>`, Security form `<id> <file|-> — <title> — fixed` with no why (as `fsub`), only for decisions resolved soft, after the finding sub-lines; fixed wording for the step's own decisions (FR-016, research R9, R11)
- [X] T032 [US4] Make `log_apply`, `log_ids` and `rejected_lines` in `.apm/skills/feat/scripts/step.sh` skip `decided:` sub-lines
- [X] T033 [US4] Make `dec_fixes` in `.apm/skills/feat/scripts/step.sh` read the `S` ids of the latest `[soft]` code-review line's `auto-applied` list that `Fixes (fix mode)` reports `reverted`, and add the reason `<ids> need their own answer` so the review-fixes gate stops, for both skills (FR-025)
- [X] T034 [US4] Add `decided:` printing to `review-summary` in `.apm/skills/feat/scripts/state.sh`: skip `decided:` as finding text, print `**Decided without asking**` once after the Applied group's items when there is one, leave those ids out of Applied and Not applied, write `reverted (<why>)` for an id with a `→ reverted` fixes entry, leave `dropped:` ids out
- [X] T035 [US4] Add a `review-summary` golden with `decided:` lines (ids in no other group, one reverted reading `reverted (<why>)`, a plain Security `apply` still in Applied) in `tests/state/run.sh` and `tests/state/expected/`; existing goldens unchanged
- [X] T036 [US4] Add `tests/step` cases: `feat.7.security=soft` + Security `user apply (<why>)` logs the Security-form `decided:` line and the why is in neither the Log nor `review-summary`'s output; `prose: soft` `decided:` example from contracts/review.md; a soft gate with `S1` auto-applied and `S1 → reverted (x)` stops the review fixes with `S1 need their own answer`, `approved` leaves it unfixed
- [X] T037 [US4] Update `.apm/skills/feat/references/harness.md` *Review findings* with the reverted-fix reason and that a soft gate's `decided:` lines are listed in the PR body (no `/feat`-only words)

**Checkpoint**: US4 scenarios 1-5 hold; `mise run test:step test:state` pass.

## Phase 7: Polish and cross-cutting

- [X] T038 [P] Rewrite `docs/use/configure/gates.md` per contracts/prompts.md (notation, tables, resolution order, `cuts`/`judgement` soft covering deletions, `/feat` finding reasons hidden while the size reason holds, never-configurable kinds, migration table, refusals, "Gates in force", repos you didn't write)
- [X] T039 [P] Rewrite *Configuring the gates*, the gate table and phase 7 row in `docs/develop/workflow/_index.md` (outside the `sizes-start`/`sizes-end` markers)
- [X] T040 [P] Update *Review findings* in `docs/use/run/answer-a-gate.md`
- [X] T041 [P] Update the code review part of `docs/develop/workflow/feat-phases.md` and rows in `docs/develop/workflow/fix.md` ("a security finding left unfixed")
- [X] T042 [P] Update `docs/use/start/first-feature.md` and `docs/use/run/fix-a-bug.md` ("a security finding left unfixed")
- [X] T043 [P] Update `docs/develop/workflow/state-file.md`: the `Gates:` reason tokens and the `decided:` sub-line
- [X] T044 Migrate every remaining numeric or scalar `gates:` example in `docs`, `README.md` and `tests` (only the refusal cases in `tests/tracker` and `tests/preflight` may keep them); verify with the grep of quickstart.md step 4
- [X] T045 Run `mise run lint`, `mise run test:apm` and every `mise run test:*`; fix drift (never edit `sizes.tsv`; run `mise run diagrams` only if a source changed); walk quickstart.md steps 1-4; the main commit's subject is marked breaking (`feat!`, FR-023) and carries no `Closes #161` (it goes in the PR body)

## Dependencies

- Phase 1 then Phase 2 (T002→T003→T004→T007 in tracker.sh order; T005, T006, T008, T009 parallel to each other).
- US3 (T010–T014) needs Phase 2; T013 needs T012; T014 needs T012.
- US1 (T015–T024) needs T006; T015→T016→T017→T018→T019→T020→T021 (same file step.sh); T022, T024 parallel; T023 after T020.
- US2 (T025–T030) needs US1's `resolve_code` (T019).
- US4 (T031–T037) needs US2 (T026); T034 and T035 are independent of step.sh tasks.
- Polish needs all stories; T038–T043 are parallel (different files).
- Independence note: US1 runs without any `gates:` section, so it is the MVP; US3's refusals and US2's keys ship in the same `feat!` commit.

## Parallel examples

- Phase 2: T005 `state.sh`, T006 `step.sh`, T008 `tests/state/run.sh`, T009 `tests/step/run.sh` after T002–T004 are fixed.
- US1: T022 (reviewer agent) and T024 (`/tiny`) alongside the step.sh chain.
- Polish: T038–T043.

## Implementation strategy

- MVP: Phase 1, Phase 2 and US1 (T001–T009, T015–T024): the default behaviour works with no `gates:` section and the canonical tokens accept the new notation.
- Then US3 (refusals, so the old forms never reach step.sh), US2 (keys), US4 (record), Polish.
- Commit order follows plan.md's Order; the main commit is `feat!`.

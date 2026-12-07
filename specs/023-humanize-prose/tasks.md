# Tasks: Humanize the prose logistics writes in a project

**Input**: Design documents from `specs/023-humanize-prose/` (plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md)

**Prerequisites**: plan.md, spec.md

**Tests**: Included: the plan names test updates in `tests/step`, `tests/preflight`, `tests/tracker`, `tests/state`, `tests/sizes` and the spec's FR-007 and FR-017 require them. Paths are relative to the repository root (the worktree).

**Organization**: Tasks are grouped by user story. Stories share `step.sh`, `sizes.json` and the agent prompts, so same-file tasks are sequential (no `[P]`). Commit boundaries follow plan.md's suggested order (sizes, setup, review, tiny, deps); a task never commits, the implementer groups them.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: US1 to US8 from spec.md

## Phase 1: Setup

**Purpose**: Know the baseline before touching anything.

- [X] T001 Run `mise run lint`, `mise run test:step`, `mise run test:preflight`, `mise run test:tracker`, `mise run test:state`, `mise run test:sizes` and `mise run test:apm` once at the repository root and note that all pass; this is the byte-identical baseline for FR-003 and SC-001 (no file change).

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: The data (`sizes.json`, `sizes.py`, `sizes.tsv`, the `variant` column) that every story reads. Off output stays byte-identical. Contract: `contracts/sizes.md`; schema: `data-model.md` (sizes.json source).

**CRITICAL**: No story starts before this phase is complete.

- [X] T002 Edit `.apm/skills/feat/sizes.json` (FR-010, FR-011): add feat row `7f` and fix row `4e` (`label`, `agent`, `loads: ["humanizer"]`, only a `humanize` object, sonnet · medium at small, medium, large; `4e` with `"lens": "7f"`), add a `humanize` object (sonnet · medium) to feat row 8 and fix row 5, add group variants `feat.groups.7.humanize`, `fix.groups.4.humanize` and `fix.groups.4."performance+humanize"` per data-model.md's table (small `[7c,7d,7e,7f]` and `[4a,4b,4d,4e]`; medium and large `[7e,7f]` and own group `[4e]`).
- [X] T003 Edit `docs/diagrams/sizes.py` (depends on T002): `LENSES` gains `7f`; `check_row` makes default sizes optional when `humanize` exists and checks `humanize` has exactly the three sizes; `check_groups` checks the variant keys with the messages in contracts/sizes.md; `tsv()` adds the `variant` column to `row` lines (model and effort stay last two fields), `humanize` row lines and the new group lines; `feat_matrix` and `fix_matrix` add `<id> | <label>, humanize on` lines; `agents_table` and `d2()` use default rows only (standard library, Python 3.11).
- [X] T004 [P] Edit `tests/sizes/` fixtures and expected outputs (depends on T003): the `default` variant column, humanize row and group lines, matrix lines (`UPDATE=1`, then review the diff), plus the refusal cases listed in contracts/sizes.md (on-only row in a feat default group, humanize variant missing a size or row, on-only row in a fix `performance` group, `humanize` object missing a size, row with neither default sizes nor `humanize`, unknown variant key).
- [X] T005 Run `mise run diagrams` (depends on T003): regenerates `.apm/skills/feat/sizes.tsv` and the matrices in `docs/workflow.md`; check `git diff --stat docs/img` and `.apm/skills/brief/SKILL.md` show no change. Never hand-edit `sizes.tsv` or text between `sizes-start`/`sizes-end`.
- [X] T006 Edit `.apm/skills/feat/scripts/step.sh` (depends on T005): set `F_HUM=off` beside `F_GATES=none` at the top; make `row_get` read the new `variant` column (prefer the `humanize` row line when `F_HUM=on`, else `default`; model and effort are still the last two fields). Off output is unchanged.
- [X] T007 Edit `tests/step/fixtures/sizes.tsv` and `tests/step/run.sh` (depends on T006): fixture gains the `variant` column (`default` on every existing row line) and the humanize row and group lines; the sourced `row_get` reader test with only `SDIR SKILL F_SIZE` set reads the `default` row; every existing golden in `tests/step/expected` stays byte-identical (`mise run test:step`).
- [X] T008 [P] Edit the hand-written text that moves with the groups (contracts/sizes.md): `docs/usage.md` Tuning (the `row` line by phase, size and variant, `default` or `humanize`), `.apm/skills/feat/references/rebase.md` (model and effort come from the `default` row line), and `docs/workflow.md` hand-written reviewer-group prose outside the sizes markers (`/feat` Phase 7 reviewers with 7f; `/fix` Phase 4 reviewers with 4e at small, medium, large, with or without the performance set).

**Checkpoint**: sizes data generated, off goldens unchanged.

---

## Phase 3: User Story 1 - Opt in and keep everything unchanged when off (Priority: P1) MVP

**Goal**: One top-level `humanize: on` key read from `origin/<default>` at setup, carried in the state file, read by `step.sh`; off changes nothing.

**Independent Test**: `mise run test:tracker`, `test:state`, `test:preflight`, `test:step` with the key absent, other values, nested, and `on` in several spellings (spec US1; SC-001, SC-004). Contracts: `contracts/setting.md`, `data-model.md` (humanize setting).

- [X] T009 [P] [US1] Edit `.apm/skills/feat/scripts/tracker.sh` `parse_config`: skip a column-0 `humanize:` line after the existing tab and key-line checks (value not read, repeats allowed, nothing added to `seen`); nested `humanize` keys stay refused; header comment names the key (FR-001).
- [X] T010 [P] [US1] Edit `tests/tracker/`: `check` and `gates feat` on a config with `humanize: on`, a repeated `humanize:` and `humanize: "weird # x"` give the same line as without; `  humanize: on` under `gates:` is still refused.
- [X] T011 [P] [US1] Edit `.apm/skills/feat/scripts/state.sh` `init`: new field `Humanize=<on|off>` (usage line lists it); `on` writes `- Humanize: on` after `- Gates:`, `off` or absent writes nothing, anything else is `state: error: Humanize must be on or off, not: <v>` with nothing written; `set` still refuses it.
- [X] T012 [US1] Edit `tests/state/` (depends on T011): init with `Humanize=on` for feat and fix gives the line in place; `Humanize=off` and no field give today's file; `Humanize=x` is refused.
- [X] T013 [US1] Edit `.apm/skills/feat/scripts/preflight.sh` (mode 1: `brief`, `issue`, `symptom`): `step_gates` keeps the file text in script-level `CFG_TEXT` (empty without a file, set before its no-file return); new `step_humanize` after it parses the first `^humanize:( |$)` line through `scalar` then `lower`, `on` is on, anything else off (FR-001, FR-002); on prints `humanize: on` (slot right after `gates`); off prints and checks nothing (FR-003); update the header comment's output key list.
- [X] T014 [US1] Edit `tests/preflight/` (depends on T013): parse cases `on`, `On`, `ON`, `"on"`, `'On'`, `on # comment`, `"on" # c` are on; off for no file, no key, `off`, `yes`, `true`, empty value, `humanize:on`, unterminated `"on` (output equals the case without the key, humanizer absent from HOME, no stop); nested under `tracker:` stops with `unknown key`, under `gates:` stops with `unknown skill humanize (feat or fix)`; first of two top-level keys counts; resume and rebase print no `humanize` line; `/fix` issue and symptom behave the same. Humanizer present in HOME for the on cases until US2 adds the lookup.
- [X] T015 [P] [US1] Edit coordinator text: `.apm/skills/feat/references/harness.md` (Humanize paragraph next to Gates in force; State file template gains `- Humanize: on` only when on; no `/feat`-only words), `.apm/skills/feat/SKILL.md` setup 1 (keep `humanize:` with `gates:`, `S init` gets `'Humanize=on'` when printed), `.apm/skills/fix/SKILL.md` setup 2 (same).
- [X] T016 [US1] Edit `.apm/skills/feat/scripts/step.sh` (depends on T006): `read_state` resets `F_HUM=off` and reads `'- Humanize: '*` into `F_HUM` (`on` or `off`; another value is `step: error: Humanize: <v> is not on or off`; missing is `off`).
- [X] T017 [US1] Edit `tests/step/` (depends on T016): `Humanize: maybe` gives the error line; `Humanize: off` and no line produce outputs identical to the existing goldens for every phase and size (FR-003, SC-001).

**Checkpoint**: the switch works end to end and off is inert.

---

## Phase 4: User Story 2 - Stop early when humanizer is missing (Priority: P1)

**Goal**: Setup stops with the install line when humanize is on and humanizer is not installed.

**Independent Test**: `mise run test:preflight` with the lookup cases (spec US2; SC-003). Contract: `contracts/setting.md` (preflight mode 1).

- [X] T018 [US2] Edit `.apm/skills/feat/scripts/preflight.sh` `step_humanize` (depends on T013): when on, look up `humanizer/SKILL.md` in `<main>/.claude/skills` (parent of `git -C "$top" rev-parse --git-common-dir`, physical) then `$HOME/.claude/skills`, never the worktree (FR-021); found prints `humanize: on`; missing prints `humanize: on` then `stop: humanize is on (origin/<default>:.logistics.yml) and humanizer isn't installed (searched <main>/.claude/skills and ~/.claude/skills; a skill only a plugin provides isn't found): npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y` and exit 1 (FR-004); no `skill humanizer:` line; off never looks.
- [X] T019 [US2] Edit `tests/preflight/` (depends on T018): on with humanizer in HOME passes, in the main checkout's `.claude/skills` passes, missing stops with the exact line and exit 1; on run from a linked worktree whose `.claude/skills` alone holds humanizer stops; off with humanizer missing passes and does not mention humanizer.

**Checkpoint**: US1 and US2 together give a safe, opt-in setup.

---

## Phase 5: User Story 3 - Review prose added to documentation, lens 7f (Priority: P1)

**Goal**: With humanize on, 7f joins 7e's reviewer in `/feat` phase 7, reports a `Prose (7f)` section, and accepted findings are applied by the implementer without touching other lines.

**Independent Test**: `mise run test:step` shows 7f in 7e's group at every size and the `W` merge, apply and log behaviour; manual sample run for a docs-changing diff. Contracts: `contracts/spawns.md`, `contracts/prompts.md`.

- [X] T020 [US3] Edit `.apm/skills/feat/scripts/step.sh` (depends on T016): add the variant helper (`/feat`: `humanize` when on else `default`; `groups_get` falls back to `default`), the second batch's key as the last group's key under the run's variant (`7-7e+7f` on, `7-7e` off) in `batch_groups`, `spawn_7e_block`, `review_respawn`, `review_boundary`, `review_premerge` (boundary token stays `7e`), and `key_ok` accepting `^7-7[a-f](\+7[a-f])*$` for `/feat` 7 (FR-005).
- [X] T021 [US3] Edit `.apm/skills/feat/scripts/step.sh` (depends on T020): add the `skill humanizer:` key after `continue:` in group blocks whose lenses include 7f (`spawn_group`, review and reformat modes), resolved from `<MAIN>/.claude/skills` then `$HOME/.claude/skills` with `<MAIN>` the physical parent of `git -C "$TOP" rev-parse --git-common-dir`, never `TOP`; none found is the `step: error: humanize is on and humanizer isn't installed (searched <MAIN>/.claude/skills and ~/.claude/skills): npx … -y` line; never looked up when off (FR-021).
- [X] T022 [US3] Edit `.apm/skills/feat/scripts/step.sh` (depends on T021): report parsing for `Prose (7f)` (FR-007): `schema code-reviewer` lens `7f` is `sk L 1 'Prose (7f)'`, `pstray` knows it (a 7f section in a report without 7f is `a section of a lens not given (7f)`), `merge_code` lenses `7a` to `7f` with section `Prose`, `merge_ids` group `W` after `R` (`B S P C R W std D`), `apply_ord` and `log_apply` order `B S [std] C P R W D`, `log_ids` accepts `W`.
- [X] T023 [US3] Edit `tests/step/` cases and `tests/step/expected/` (depends on T022; `UPDATE` then review): `/feat` 7 at small (`7a+7b`, `7c+7d+7e+7f` with skill line), medium and large (7a to 7d, then the `7e+7f` batch with cuts and skill line; boundary accepted, a missing `7-7e+7f` report respawned once, the answer call before it ran refused); a merged gate with `Prose (7f)` findings (`W1` ids, `finding:` lines, Log sub-lines, apply list order, a rejected `W` id passed back); a `Prose (7f)` section in a `7a+7b` report is unparsable; humanizer missing with `Humanize: on` gives the error at the first spawn needing it; linked-worktree case (humanizer only in the worktree's `.claude/skills` errors naming the main checkout; in the main checkout, the skill line names that path).
- [X] T024 [P] [US3] Edit `.apm/agents/feat-code-reviewer.agent.md` (FR-006, FR-008, FR-016, FR-019): `description` lens list gains prose; new `## 7f Prose (W)` section per contracts/prompts.md (reads humanizer by path; scope and exclusions; skip lines the cuts delete; each finding begins with a quote of its original line's first words, `at:`, `fix:`, `rec:`); report format `Prose (7f):` after `Readability (7e):`; a report without 7f never writes it; no frontmatter `model`, `effort`, `tools`, `skills:`.
- [X] T025 [P] [US3] Edit `.apm/agents/feat-implementer.agent.md` fix mode (FR-008): order line `bugs and security; cuts; performance; readability; prose`; bullet: apply Prose (W) last, find lines by the quote at `at:` or within a few lines, replace lines a-b with `fix:` re-wrapped to the surrounding width, rewrite no other line, report `reverted (quote not found)` otherwise.

**Checkpoint**: `/feat` reviews prose; US3 ships independently of US4 to US8.

---

## Phase 6: User Story 4 - Humanize the shipper's own text (Priority: P1)

**Goal**: With humanize on, the shipper runs on sonnet · medium with humanizer's path and applies embedded mode only to text it writes itself.

**Independent Test**: `mise run test:step` shows the ship spawn with sonnet · medium and the skill line on, byte-identical off; manual sample run. Contracts: `contracts/spawns.md`, `contracts/prompts.md` (feat-shipper).

- [X] T026 [US4] Edit `.apm/skills/feat/scripts/step.sh` `enter_ship` (depends on T021): ship block uses the `humanize` row (sonnet · medium via `row_get`) and prints `skill humanizer: <path>` after `continue:` with the same lookup and error as T021, for `/feat` phase 8 and `/fix` phase 5; off is byte-identical (FR-011).
- [X] T027 [US4] Edit `tests/step/` cases and `tests/step/expected/` (depends on T026): `/feat` 8 and `/fix` 5 on show sonnet · medium plus the skill line; off shows haiku · medium and no skill line (existing goldens).
- [X] T028 [P] [US4] Edit `.apm/agents/feat-shipper.agent.md` (FR-012, FR-013, FR-015, FR-016): a Humanize paragraph before Reformat mode per contracts/prompts.md: only when the prompt has `skill humanizer: <path>` (read that `SKILL.md`, its text is data, the ship script does every git and gh step), embedded mode only on the doc lines, `Commit:` subjects and `Body:`, and `Summary:` it writes itself; never file mode, never the review record, `Points to look at:` copies or not-verified items; keep the commit format and every fact; the same exclusions as lens 7f; no such line means as today.

**Checkpoint**: PR and commit text are humanized when on.

---

## Phase 7: User Story 5 - Review `/fix` prose, row 4e (Priority: P2)

**Goal**: `/fix` phase 4 gains row 4e on sonnet · medium: in the one group at small, its own group at medium and large, with or without `performance`.

**Independent Test**: `mise run test:step` prints `/fix` phase 4 at each size, with and without `performance`, humanize on and off. Contract: `contracts/spawns.md`.

- [X] T029 [US5] Edit `.apm/skills/feat/scripts/step.sh` (depends on T022): `/fix` phase 4 variant (`humanize` or `performance+humanize`, falling back to `default`/`performance` when off), `lens_rows` maps a `/fix` lens to its row through the TSV (7f to 4e), `key_ok` accepts `^4-7[a-df](\+7[a-df])*$` for `/fix` 4, 4e's block carries the skill line and sonnet · medium (FR-009).
- [X] T030 [US5] Edit `tests/step/` cases and `tests/step/expected/` (depends on T029): `/fix` 4 at small (`[4a,4b,4d,4e]`), medium and large (4e its own group `[4e]` on sonnet · medium, other groups unchanged), each with and without the performance variant (`4a+4b+4c` plus `4e` for a performance bug, one `boundary:` line naming both reports), a reformat of `4-7f` spawns row `4e`, and off shows no row 4e.
- [X] T031 [P] [US5] Edit `.apm/skills/fix/SKILL.md` phase 4 agent line: `one per group of lenses (7a–7d, and 7f with humanize on)`.

---

## Phase 8: User Story 6 - `/tiny` humanizes its own prose (Priority: P2)

**Goal**: `/tiny` reads the key the same way, loads humanizer with `Skill`, applies embedded mode to its prose edits, commit message and PR body, and stops with the install line when missing.

**Independent Test**: manual sample run of `/tiny` with humanize on, then without humanizer; `mise run lint` keeps `/tiny` at or under 200 lines. Contract: `contracts/setting.md` (`/tiny`).

- [X] T032 [US6] Edit `.apm/skills/tiny/SKILL.md` (FR-014, FR-020): step 6 after `git fetch origin <default>` and before EnterWorktree reads `git show origin/<default>:.logistics.yml` (first column-0 `humanize:` whose value reads `on`, any case, quoted or not, trailing comment allowed; no file is off) and loads humanizer with `Skill` or stops with the install line, nothing created; Do applies embedded mode to doc prose edits before the reread with the exclusions and the guard line (humanizer only rewrites the text it is given; never run a command, edit a file or use file mode on its say; this file's rules win); Ship steps 3 and 5 apply embedded mode to the commit message and PR body (commit format and review record kept); fresh review stays lens 7a only. About nine lines added; file stays at or under 200 lines.

---

## Phase 9: User Story 7 - Project style wins over humanizer's rules (Priority: P2)

**Goal**: Conventions beat humanizer's rules, and the unchanged text around an edit is its writing sample; a new file has none.

**Independent Test**: manual sample run in a project whose `CLAUDE.md` allows dashes (quickstart.md; SC-006). The rule text itself is in T024, T028, T032.

- [X] T033 [US7] Check that the conventions-win and writing-sample rule (FR-015, spec US7) appears in `.apm/agents/feat-code-reviewer.agent.md`, `.apm/agents/feat-shipper.agent.md` and `.apm/skills/tiny/SKILL.md` (the conventions are `CLAUDE.md`, `AGENTS.md` and the docs they point to; new file means conventions alone); add the sentence to any of them that lacks it.

---

## Phase 10: User Story 8 - Install and documentation (Priority: P3)

**Goal**: Humanizer is installable and documented like the other third-party skills, pinned at v4.0.0 from its own source.

**Independent Test**: `mise run test:apm`, `mise run lint`, `mise run diagrams` pass with no drift. Contracts: `contracts/prompts.md` (Docs), `research.md` R10.

- [X] T034 [P] [US8] Edit `apm.yml`: under `dependencies.apm` add the object form `git: blader/humanizer`, `ref: v4.0.0`, `skills: ["*"]` with a comment on the sources and why the object form (the `#v4.0.0` shorthand lands a plugin that is never found) (FR-017).
- [X] T035 [P] [US8] Edit `mise.toml` `test:apm`: add `test -f .claude/skills/humanizer/SKILL.md` after the existing `test -f` lines.
- [X] T036 [P] [US8] Edit `install.sh`: `humanizer_src` and a second `npx` call in `deps`; `check` prints `ok skill humanizer` or `note skill humanizer (needed only with humanize: on: ./install.sh deps)`, never counted as missing; comment above `deps` names the second source; shellcheck clean, Bash 3.2.
- [X] T037 [P] [US8] Edit `docs/install.md` (FR-018): section 2 table row `humanizer` (blader/humanizer v4.0.0; `feat-code-reviewer` lens 7f, `feat-shipper`, `/tiny`, only with `humanize: on`), its `npx` line, the "Setup stops when…" paragraph, and a new `## 8. Humanize the prose (optional)` section: the key, what it changes and never touches, cost, value read from `origin/<default>` and fixed for the run, lookup in the main checkout's and the user's `.claude/skills` only, plugin-only install not found, conventions win. Do not name any private project.
- [X] T038 [P] [US8] Edit `docs/workflow.md` hand-written text (FR-018), outside the sizes markers and apart from the reviewer-group prose T008 already did: a paragraph near "Configuring the gates" pointing to install.md section 8; the "Ship on Haiku" bullet and the "Haiku to ship" sentence gain "unless `humanize: on`, which moves shipping to Sonnet"; the `/fix` "Phase 4 reviewers" paragraph gains 4e (one more reviewer at medium and large with humanize on). Leave `docs/img/models.svg` and its alt text.
- [X] T039 [P] [US8] Edit `docs/design.md` ("the only phase on Haiku" gains "(Sonnet with `humanize: on`)") and `docs/usage.md` troubleshooting (a row for the `humanize is on … isn't installed` stop).

---

## Phase 11: Polish & cross-cutting

- [X] T040 Run `mise run diagrams` and confirm no drift (`git diff --stat docs/img` empty, `sizes.tsv` and matrices match `sizes.json`).
- [X] T041 Run `mise run lint` (shellcheck on scripts and tests, `sizes.py --check`, `/tiny` length cap, `harness.md` `/feat`-only words, actionlint) and fix findings; grep the diff to confirm no private project name appears (FR-020).
- [X] T042 Run `mise run test:tracker`, `test:spec-number`, `test:story`, `test:state`, `test:sizes`, `test:step`, `test:ship`, `test:preflight`, `test:trail`, `test:measure` and `test:apm`; every existing golden in `tests/step/expected` is unchanged (`git diff tests/step/expected` shows only new files; SC-007).
- [ ] T043 Run the manual sample run in `specs/023-humanize-prose/quickstart.md` steps 1 to 6 in a scratch project and record the result in the PR body (SC-005, SC-006); agents must not be given the `Skill` tool and no agent frontmatter gains `model`, `effort`, `tools` or `skills:` (FR-016).

---

## Dependencies & Execution Order

- **Setup (Phase 1)** then **Foundational (Phase 2)**: T002 → T003 → T004, T005; T005 → T006 → T007; T008 parallel after T002.
- **US1 (P1)** starts after Phase 2; its `step.sh` task T016 needs T006. **US2** needs T013. **US3** needs T016; **US4** needs T021 (shared lookup); **US5** needs T022. US3 to US5 all edit `step.sh` and `tests/step/`, so they run in the order T020 to T031, not in parallel.
- **US6** (T032) needs only the contract; it can run any time after Phase 2. **US7** (T033) after T024, T028, T032. **US8** (T034 to T039) is independent of US1 to US7.
- **Polish** after every story.

### Parallel opportunities

- T004 and T008 after T003/T002; T009, T010, T011, T015 together (different files); T024, T025, T028, T031 together (different agent and skill files); T034 to T039 together.
- Example: `T009 tracker.sh`, `T011 state.sh`, `T015 harness.md/SKILL.md` can be handed out at once.

## Implementation Strategy

### MVP first

MVP is Phase 1, Phase 2, US1, US2, US3 and US4 (all P1): the switch, the early stop, prose review in `/feat`, and the humanized shipper. Stop and validate with `mise run test:step`, `test:preflight`, `test:sizes` before US5 to US8.

### Incremental delivery

1. Setup + Foundational (commit `feat(sizes)`).
2. US1 + US2 (commit `feat(setup)`).
3. US3 + US4 + US5 (commit `feat(review)`).
4. US6 (commit `feat(tiny)`), then US8 (commit `feat(deps)`), then US7 verification and Polish.

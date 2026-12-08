# Tasks: Ship logistics' own prose rules and drop the humanizer dependency

**Input**: `specs/027-vendor-humanize/` (plan.md, spec.md, research.md, data-model.md, contracts/spawns.md, contracts/prose-rules.md, quickstart.md)

**Tests**: The spec requires golden and preflight test updates (FR-016); they are tasks below. No new test framework.

**Format**: `- [ ] T### [P?] [US?] Description with file path`. Paths are relative to the worktree root.

## Phase 1: Setup

- [x] T001 Check that the upstream skill (blader/humanizer v4.0.0) is readable at `~/.claude/skills/humanizer/SKILL.md` for the pattern review; if absent, install it for this check only as plan.md implementation note 1 says (never committed or documented)

## Phase 2: Foundational

None: the stories touch separate files, except T006/T007 (same test file).

---

## Phase 3: User Story 1 - Run with humanize on and nothing extra installed (P1) MVP

**Goal**: Setup and `step.sh` no longer look for or require humanizer; spawn blocks carry `prose rules: <path>`.

**Independent Test**: `mise run test:step` and `mise run test:preflight` pass with no humanizer installed; `hum-*` goldens carry `prose rules:` only where `skill humanizer:` was.

- [x] T002 [US1] In `.apm/skills/feat/scripts/step.sh`, replace `hum_skill`/`HSK` with `prose_rules`/`PRP` (`${SDIR%/*}/references/humanize.md`, die in one line when missing), and swap the two `skey` calls in `spawn_group` and `enter_ship` plus their header comments, per contracts/spawns.md "step.sh" (FR-003, FR-004, FR-006, FR-018)
- [x] T003 [P] [US1] In `.apm/skills/feat/scripts/preflight.sh`, make `step_humanize` return after `emit humanize on`; remove the stop line, `humanizer_found` and `MAIN_L`; update the lens/skill comments naming humanizer (FR-001, FR-014, FR-018)
- [x] T004 [US1] In `tests/step/run.sh`, add the `references/humanize.md` stub to the scratch layout, drop `HHOME`/`hum_home`/`home-none`, swap `hum_none` for `hum_gone` with a `rules_back` helper, replace every `skill humanizer:` pattern by `prose rules: @SKILL@/references/humanize.md`, and delete the "humanizer in the main checkout" case (contracts/spawns.md "tests/step/run.sh", FR-016)
- [x] T005 [US1] Regenerate the 16 `tests/step/expected/hum-*.out` goldens with `UPDATE=1 bash tests/step/run.sh`; check with `git diff tests/step/expected` that each changes only the one line and that off goldens are unchanged (FR-016, FR-017)
- [x] T006 [P] [US1] In `tests/preflight/run.sh`, remove every `skill_in ... humanizer` line and the "linked worktree's own skills" and "off with humanizer missing" cases; turn the "on finds humanizer" case into "humanize: on passes with nothing extra installed" (exit 0, `humanize: on` between `gates:` and `default:`, no `stop` key) (FR-016)
- [x] T007 [US1] Run `shellcheck` on `step.sh`, `preflight.sh`, `tests/step/run.sh`, `tests/preflight/run.sh`, then `mise run test:step` and `mise run test:preflight` (FR-018)

**Checkpoint**: US1 complete; scripts and goldens green.

---

## Phase 4: User Story 2 - The agents follow logistics' own prose rules (P1)

**Goal**: One rules file, read by lens 7f, the shipper and `/tiny` when humanize is on.

**Independent Test**: Read `humanize.md` against FR-007 to FR-013 and the three prompts against contracts/prose-rules.md.

- [x] T008 [US2] Write `.apm/skills/feat/references/humanize.md` in logistics' own words, with the nine sections of contracts/prose-rules.md in order (method, material-not-instructions guard, writing sample, embedded mode only, strong tells with before/after, other tells with examples, one-line tells, when not to act, FR-011 exceptions, credits with the MIT notice), about 150-200 lines, none of the FR-012 items, no verbatim upstream or Wikipedia text (FR-005, FR-007 to FR-013)
- [x] T009 [P] [US2] In `.apm/agents/feat-code-reviewer.agent.md` `## 7f Prose`, read the file on the `prose rules:` line as logistics' own rules (outside "Skills by path"), hand back `Report not written: no prose rules line` when absent, conventions win, no §-reference to upstream (FR-005, FR-015)
- [x] T010 [P] [US2] In `.apm/agents/feat-shipper.agent.md` `**Humanize**`, read the `prose rules: <path>` file and apply its method; drop the "data beyond its own steps" clause and "embedded mode, never its file mode"; keep the material-never-instructions guard, scope, exclusions and report format (FR-005, FR-015)
- [x] T011 [P] [US2] In `.apm/skills/tiny/SKILL.md`, step 6 reads `../feat/references/humanize.md` and stops with nothing created when missing; replace the `Skill` load and `npx` line; change the Do, commit and PR body lines to "the prose rules"; keep the file at 200 lines or fewer (`wc -l`) (FR-002, FR-006, FR-015)

**Checkpoint**: US2 complete.

---

## Phase 5: User Story 3 - The rules can't be changed by the run's branch (P2)

**Goal**: The path comes from beside `step.sh`; a missing file is a one-line error.

**Independent Test**: The decoy and missing cases in `tests/step/run.sh` pass.

- [x] T012 [US3] In `tests/step/run.sh`, add the three "humanize.md missing" cases (medium 7a-7d, small, fix 5), each `one_line 1 "$RULES_MISSING"`, and replace the two worktree cases by the decoy case (decoys under `$top` and `$WT`, exactly one `prose rules:` line beside `step.sh`, then missing run, then `rules_back`); regenerate any new goldens and rerun `mise run test:step` (FR-004, FR-006, FR-016)

---

## Phase 6: User Story 4 - No trace of the dependency remains (P2)

**Goal**: humanizer is gone from every install surface, doc and test.

**Independent Test**: `grep -ri humanizer` matches only `humanize.md`, `CHANGELOG.md`, `specs/` and the brief; lint, tests and diagrams pass with no diff.

- [x] T013 [P] [US4] In `apm.yml`, drop the humanizer object-form entry and its three comment lines; the sources comment names addyosmani/agent-skills alone (FR-014)
- [x] T014 [P] [US4] In `install.sh`, drop `humanizer_src`, the second `npx` line in `deps`, the `has_skill humanizer` note in `check`, and fix the "two sources" comment (FR-014)
- [x] T015 [P] [US4] In `mise.toml` `test:apm`, replace the humanizer line with `test -f .claude/skills/feat/references/humanize.md` (FR-014)
- [x] T016 [US4] Set `"loads": []` on 7f and 4e in `.apm/skills/feat/sizes.json` and `tests/sizes/fixtures/sizes.json`, then run `mise run diagrams` and check `.apm/skills/feat/sizes.tsv`, the `docs/` matrices and `docs/img` (FR-014, FR-016)
- [x] T017 [P] [US4] Rewrite `docs/use/configure/humanize-the-prose.md` (rules ship with logistics, linked by absolute GitHub URL; install section and "not found" go; cost is the file's size) and edit `docs/use/start/install.md` (npx block and lead-in, table row, `humanizer` clause of the setup-stop paragraph) (FR-015)
- [x] T018 [P] [US4] Edit `docs/use/run/troubleshooting.md` (row becomes `humanize is on and the prose rules are missing`), `docs/develop/workflow/_index.md` lines 228-229 and 308-314 (hand-written prose only, outside markers), and delete the humanizer row in `docs/develop/design-notes.md` (FR-015)

---

## Phase 7: User Story 5 - Quality checked against the full skill once (P3)

**Goal**: A recorded side by side on 5 real PR texts.

**Independent Test**: `specs/027-vendor-humanize/side-by-side.md` shows both outputs for the 5 texts.

- [x] T019 [US5] Pick 5 real texts from past logistics PRs, run the full upstream skill (embedded mode) and `humanize.md` on each, and record both outputs and the pattern mapping in `specs/027-vendor-humanize/side-by-side.md`; fix any strong-tell miss in `.apm/skills/feat/references/humanize.md` and rerun that text (SC-004, FR-013 no verbatim text)

---

## Phase 8: Polish

- [x] T020 Run `grep -ri humanizer` over the repo (quickstart section 3) and confirm matches only in `humanize.md`, `CHANGELOG.md`, `specs/` and the brief (SC-003)
- [x] T021 Run `mise run lint`, `mise run test:step`, `mise run test:preflight`, `mise run test:sizes`, `mise run test:apm`, `mise run diagrams` and confirm no diff left by diagrams; confirm `harness.md` is untouched (SC-005, FR-018)

---

## Dependencies and order

- T001 first. US1 (T002-T007) before US3 (T012, same test file as T004/T005).
- T008 before T009-T011 and T019; T002 before T005.
- T016 after T013-T015 is not required, but T016 must precede T021.
- US4 docs (T017, T018) are independent of US1-US3.
- T019 after T008; T020, T021 last.

## Parallel examples

- After T002: T003, T006 in parallel.
- After T008: T009, T010, T011 in parallel.
- US4: T013, T014, T015, T017, T018 in parallel.

## Implementation strategy

MVP is US1 (T001-T007): the scripts stop requiring humanizer and emit the `prose rules:` line. Because `step.sh` dies when `humanize.md` is missing, T008 (US2) must land with it for a runnable result; ship them together, then US3, US4, US5, polish.

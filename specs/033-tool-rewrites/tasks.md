# Tasks: A review puts back files that tools rewrite by themselves, and goes on

**Input**: Design documents from `specs/033-tool-rewrites/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: included, the brief's Acceptance asks for them.

**Rules for every task**: scripts stay Bash 3.2, no jq, no Python, `shellcheck` clean. Existing goldens under `tests/*/expected` stay unchanged, except the `tracker.sh` usage line. No task commits, pushes or opens a PR. Never edit `CHANGELOG.md`, versions, `sizes.tsv` or between `sizes-start` and `sizes-end`.

Short paths: `scripts/` is `.apm/skills/feat/scripts/`.

## Phase 1: Setup

No setup task: no new file, directory or dependency is needed before the foundation.

## Phase 2: Foundational (blocks all stories)

- [X] T001 In `.apm/skills/feat/scripts/state.sh`, add the `Tool rewrites` header field (data-model.md, "Tool-rewrite list", state file field): `init` accepts `Tool rewrites=<list>` and writes `- Tool rewrites: <list>` after the `TDD:` line, only when given; it refuses a value that does not start with `[` and end with `]` with `Tool rewrites must be a [..] list, not: <value>`; `set` keeps refusing the field; add one reader that returns the header's list, `[go.work.sum]` when the field is missing, with items split at `, ` and the same error on a malformed field. Add the name to `init`'s unknown-field message and update the assertion on that message in `tests/state/run.sh` (it expects `Humanize, TDD)`).
- [X] T002 Add `tests/state/run.sh` cases for the field: written after `TDD:` and without it, `[]`, several items, absent when not given, malformed value refused by `init`, `set` refused.

**Checkpoint**: the list can be stored and read.

## Phase 3: User Story 1 - A tool's rewrite no longer stops the run (P1, MVP)

**Goal**: a clean listed file (default `go.work.sum`) that a review changed, deleted or created is put back or removed, logged, and the run goes on.

**Independent Test**: from a clean worktree, snapshot, rewrite `go.work.sum`, run the review's boundary: file restored, one Log line, same output as an unchanged worktree.

- [X] T003 [US1] Add `state.sh put-back <state file> <token>` in `.apm/skills/feat/scripts/state.sh`, implementing every rule of `contracts/put-back.md` (rules 1 to 6, guards and `core.hooksPath=/dev/null` included, see also research.md R2 and R3): output lines, exit codes, saved manifest never removed; name it in the header comment, `SYN_ALL` and the dispatch.
- [X] T004 [US1] In `.apm/skills/feat/scripts/step.sh` `snap_check`, run `st put-back "$SF" "$A_SNAP"` before `st unchanged`, and queue each printed line as the Log line `- [!] tool rewrite: <line>` ahead of the decision's own lines (contracts/put-back.md, "Contract: `step.sh`"); the printed output never mentions a put-back.
- [X] T005 [US1] In `.apm/skills/feat/scripts/step.sh`, keep the put-back lines not logged yet in a pending list: `die` logs them in the same `log` call as its `- [!] step:` line and before it, `commit` drops them once its `log` call returned, and no retry writes one twice (research.md R5).
- [X] T006 [US1] In `.apm/skills/feat/scripts/step.sh` `reformat_keys`, step over `- [!] tool rewrite: ` Log lines, so the one reformat turn and the one fresh spawn of a report stay one each.
- [X] T007 [P] [US1] Add `tests/state/run.sh` `put-back` cases for what is handled: modified, staged, deleted, mode change, `git rm --cached` (one line), created, created and staged, default list with no field, nothing when the token matches or the manifest is missing, lines in path order, unknown token, bad token; after each, the manifest is kept and `unchanged` answers as expected.
- [X] T008 [P] [US1] Add `tests/step` fixtures and goldens (`tests/step/run.sh`, `tests/step/expected/`) where the run goes on after a put-back: `/feat` small code review, medium code review going on to lens 7e, lens 7e, design review, `/fix` code review; a created listed file (removed) and a deleted one (restored); a state file with no field; a put-back with a reformat turn and again on the reformatted call (hard, no second reformat); a put-back with a failed report check; an error after the put-back whose retry leaves exactly one Log line per file.
- [X] T009 [US1] In `.apm/skills/feat/references/harness.md`, add `put-back` to the list of commands a coordinator never runs at a boundary (no `/feat`-only words).
- [X] T010 [P] [US1] Document the behaviour for developers: `docs/develop/workflow/_index.md` snapshot paragraph (a listed file is put back first), `docs/develop/design-notes.md` read-only reviewers bullet, and the `- [!] tool rewrite:` Log line in `docs/develop/workflow/state-file.md`.

**Checkpoint**: the reported false stop is gone with no setting. Ship only with User Story 2.

## Phase 4: User Story 2 - Any other change still stops the run (P1)

**Goal**: unlisted paths, listed files already changed before the review and failed put-backs stop the run, their content untouched.

**Independent Test**: run a boundary with an unlisted change, a mix, a listed file dirty before the review, and a put-back that fails.

- [X] T011 [P] [US2] Add `tests/state/run.sh` `put-back` cases for what is never touched, fixing `.apm/skills/feat/scripts/state.sh` where one fails: dirty before (modified, staged, deleted, untracked), left alone and changed again; unlisted; more than 10 paths; leaf symlink (link replaced, target untouched); leaf directory with a file in it; symlinked parent; `.git/index.lock` present with a modified and with a created listed file (both left, no line, named by `unchanged`); one failure not stopping the other files; `.gitignore` changed (nothing removed); ignored listed file; a `post-checkout` hook that must not run; a `[]` list (a `go.work.sum` rewrite is left and named); a malformed `Tool rewrites:` field (error, nothing touched); each checks content and `unchanged`'s answer.
- [X] T012 [P] [US2] Add `tests/step` fixtures and goldens where the run stops: unlisted only; listed and unlisted together (listed put back and logged, only the unlisted path named); more than 10 listed and unlisted paths; a listed file dirty before the review (content untouched); a put-back that fails (the file named).

**Checkpoint**: User Stories 1 and 2 are complete and safe to ship.

## Phase 5: User Story 3 - A project sets its own list (P2)

**Goal**: `review:` `tool-rewrites:` in `.logistics.yml` sets or empties the list, setup shows it, a wrong value stops the run before it starts.

**Independent Test**: run setup with no key, a list, `[]` and each refused value, then a review boundary under the resulting list.

- [X] T013 [US3] In `.apm/skills/feat/scripts/tracker.sh`, teach `parse_config` the `review:` section and `tool-rewrites:` with the accepted forms and every refusal of `contracts/setting.md` (same order and messages, invisible characters through the `INVISIBLE` array), add `cmd_tool_rewrites` and the `tool-rewrites` subcommand (stdin, no `gh`, no repo), and name it in the header comment and both usage lines.
- [X] T014 [P] [US3] Add `tests/tracker/run.sh` cases: every accepted form, every refusal with its line and hint (one with U+202E printed as `?`), `check`, `gates` and `tdd` with the section, the usage line.
- [X] T015 [US3] In `.apm/skills/feat/scripts/preflight.sh`, add `step_rewrites` shaped like `step_tdd`, called after it in the `brief` and `issue | symptom` branches: `tool rewrites: <list>` only when the file sets the key, the stop messages of `contracts/setting.md` ("`preflight.sh`, mode 1").
- [X] T016 [US3] In `tests/preflight/run.sh`, give the stub `tracker.sh` the `tool-rewrites` subcommand (as for `tdd`) and add cases: no file, default, a list, `[]`, a refused value, unexpected parser output, no line on `resume` and `rebase`, one case with the real `tracker.sh`.
- [X] T017 [US3] In `.apm/skills/feat/references/harness.md`, add the **Tool rewrites** paragraph after **TDD** (setup line shown as `Files put back after reviews (from origin/<default>:.logistics.yml): <list>`, `S init` argument `'Tool rewrites=<list>'` only when printed, fixed for the run, what `step.sh` does after each batch of reviewers) and the optional `- Tool rewrites:` line in the state file template (no `/feat`-only words).
- [X] T018 [P] [US3] In `.apm/skills/feat/SKILL.md`, keep `tool rewrites:` from setup, show it at the board check and pass it to `S init` as `['Tool rewrites=<tool rewrites:>']`.
- [X] T019 [P] [US3] In `.apm/skills/fix/SKILL.md`, do the same as T018.
- [X] T020 [P] [US3] Add `tests/step` fixtures and goldens: a list without `go.work.sum` (rewrite stops), `[]` (stops, file left), a second listed file put back, a list kept over `resume`.
- [X] T021 [P] [US3] Write `docs/use/configure/tool-rewrites.md` ("Files your tools rewrite", weight 47, a `**For**:` line, following `docs/develop/contributing/writing-docs.md`, no script or agent names): the key, default, `[]`, what is put back and what is removed, what it never does (FR-005, FR-006), refused values, that an older logistics refuses `review:` and stops at setup, committing and pushing it.
- [X] T022 [P] [US3] Link it: the table row and `**For**:` sentence in `docs/use/configure/_index.md`, and the list of other keys in `docs/use/configure/board-tracking.md`.
- [X] T023 [P] [US3] Document the setting for developers: the settings paragraphs of `docs/develop/workflow/_index.md` and the `Tool rewrites:` header field in `docs/develop/workflow/state-file.md`.

**Checkpoint**: all stories work.

## Phase 6: Polish

- [X] T024 Run `mise run test:state`, `test:step`, `test:tracker`, `test:preflight`, `lint` and `test:apm`; check that `git diff` on `tests/*/expected` shows only new files apart from the `tracker.sh` usage line (FR-014), and walk the by-hand checks of `specs/033-tool-rewrites/quickstart.md` in a scratch repo.

## Dependencies

- T001 before T002 and everything else.
- US1: T003, then T004, then T005 and T006 (all in `step.sh`, one at a time); T007 after T003; T008 after T004 to T006.
- US2: after US1's T003 to T006. T011 after T007 and T012 after T008 (same test files).
- US3: after Foundational and T003. T013 before T014 and T015; T015 before T016; T017 before T018 and T019; T020 after T012; T023 after T010.
- T024 last.

## Parallel examples

- US1: T007 (`tests/state`) with T008 (`tests/step`) and T010 (developer docs).
- US2: T011 with T012.
- US3: T018, T019, T021 and T022 together after T017.

## Implementation strategy

MVP is Foundational plus User Stories 1 and 2 (T001 to T012): the default list, safe, with no setting. User Story 3 adds the setting and its docs; then T024.

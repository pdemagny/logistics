# Tasks: The secret scan lets obvious fakes ship and lists them

**Input**: Design documents from `specs/032-secret-scan-fakes/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: requested by FR-028 (offline, both sides of each rule).

**Rules for every task**

- Scripts under `.apm/skills/feat/scripts/` are Bash 3.2, no jq, no Python, shellcheck clean.
- Secret-looking samples in tests are built by concatenation; samples in docs and prompts pass today's strict scan ([contracts/prompts.md](contracts/prompts.md), Docs).
- No matched value in any output, argument or file (`data-model.md` `Match.value`).
- Each phase ends with its suites and `mise run lint` green. A task that changes behaviour updates the existing cases and goldens it breaks.
- No generated file is edited by hand, and no agent report format changes.

## Phase 1: Setup

No setup task: no new dependency, script or test suite.

## Phase 2: Foundational (blocks every story)

**Purpose**: judge each matched line, match by match. With no fake rule yet, every match is still a stop.

- [X] T001 In `.apm/skills/feat/scripts/secret-scan.sh`, add `secret_line_class <line> <0|1 test file>`, setting `SECRET_CLASS` and `SECRET_RULES` as in `contracts/scan.md` "Judging a line": any vendor rule but `url-credentials` stops; walk every `url-credentials` and `key-literal` match (restart after key and separator; bare pattern handled as a suffix); no match found stops; until T004 and T012 add the fake rules every walked match stops. `scan_report` calls it only on a line `secret_line_rule` matched and prints `<file>:<line>: <rule>` for a stop, one `<file>:<line>: <rule> (let through)` per distinct rule otherwise; exit 1 only on a stop (`data-model.md` `Match.file`, `Match.line`, `Match.rule`, `Match.value`). `secret_line_rule` and `secret_rule` stay as they are; new names start `secret_`, `SECRET_` or `scan_`
- [X] T002 In `tests/secret-scan/run.sh`, add cases: each always-stop rule stops, a line with two rules prints one stop with the first rule that stops, no value in any output, and the script and suite pass their own scan

**Checkpoint**: `mise run test:secret-scan`, `test:ship`, `test:trail` and `test:tracker` pass unchanged in behaviour.

## Phase 3: User Story 1 - Placeholders no longer stop a ship, and are listed (P1) - MVP

**Goal**: placeholder URL passwords and values repeating their name ship, listed in the state file and the PR body.

**Independent Test**: ship a change holding only such hits in ordinary files; it completes, each hit is listed, no value appears.

- [X] T003 [US1] In `tests/secret-scan/run.sh`, add the URL table of `contracts/scan.md` (each placeholder word in any case; `password1`, `testpass`, a placeholder word plus a raw `@` and more stop) and the name-rule rows of its Words table (both sides), plus two URLs and two literals on one line with one not fake (stop)
- [X] T004 [US1] In `.apm/skills/feat/scripts/secret-scan.sh`, add `secret_split` (one `sed -nE`, text on stdin; `SECRET_MARK`, `SECRET_REST`), the closed lists of FR-003 and FR-006, the URL-password rule with the raw-`@` check and the name rule, as in `contracts/scan.md` "Words"; update the header comment
- [X] T005 [P] [US1] In `tests/state/run.sh`, add `let-through` cases: written, replaced, dropped with no hit, no write with nothing to drop, and the other readers of Log lines (gate lines, `cycle`, `review-summary`) unaffected by the entry
- [X] T006 [US1] In `.apm/skills/feat/scripts/state.sh`, add `let-through <state file> [<file>:<line>: <rule>]...` as in `contracts/ship.md` (`data-model.md` `Listing.Form`, `Listing.Life`), with its usage line
- [X] T007 [US1] In `.apm/skills/feat/scripts/secret-scan.sh`, add `staged <commit>` (lines the index adds over `<commit>`), its usage line and header, with its case in `tests/secret-scan/run.sh`
- [X] T008 [US1] In `.apm/skills/feat/scripts/ship.sh`, ship and fix mode, per `contracts/ship.md`: `scan()` sorts output into `STOPS` and `LET`, drops the state file's listing lines (form, known rule name, path in index, `HEAD` or merge base), and blocks with every stop on one `!` line; `commit_notes` stages all notes paths, backs up the state file, drops the old listing, scans `staged <base>` once (the `staged <commit>` form is T007), writes `state.sh let-through`, then commits with no scan of its own; a block restores backups last to first. Rebase mode's two `scan staged` calls stay, list nothing (`data-model.md` `Listing.Numbers`)
- [X] T009 [US1] In `.apm/skills/feat/scripts/ship.sh`, `build_body` builds `### Let through by the secret scan` between `Points to look at` and `Not verified` from `pre_push`'s `LET` (50 items, then `- … and <n> more, all listed in the state file` in the form of `contracts/ship.md`; backtick in a path written `'`), and `secret_rule` checks the body without that section (`data-model.md` `Listing.Numbers`)
- [X] T010 [US1] In `tests/ship/run.sh` (goldens in `tests/ship/expected/`), add cases: fakes only ships and is listed in state file and PR body; no hit adds nothing; a retry lists each hit once; 51 hits give 50 items plus 1 more and 51 state lines; a listed path looking like a vendor prefix doesn't stop; a listing-shaped state line with a key and value for its path stops, so does an unknown rule name; check fixes between the calls keep or rebuild the listing as `contracts/ship.md` says

**Checkpoint**: US1 works; `mise run test:secret-scan test:state test:ship` pass.

## Phase 4: User Story 2 - Fake values in test files ship (P1)

**Goal**: in a default test path, a value with a fake word and no random rest ships and is listed.

**Independent Test**: scan the nine values of the spec's table in a test file and in an ordinary file.

- [X] T011 [US2] In `tests/secret-scan/run.sh`, add the nine values of the spec's table in a test file and in an ordinary file, `test-1234567` and `abcTest123` (stop), a `testpass` URL password in a test file (stop), each default folder at root and nested, each default name, a folder named `x_test.d` (not a test file), an always-stop value under `tests/` (stop), and a line with a fake and a real value of two rules (stop)
- [X] T012 [US2] In `.apm/skills/feat/scripts/secret-scan.sh`, add `secret_test_path <path>` with the default folders and file-name patterns (case-sensitive `case`, `extglob` off, names tried on the file name only) and the fake-word rule, used by `secret_line_class` when the file is a test file, as in `contracts/scan.md`; update the header comment

**Checkpoint**: SC-001 and SC-002 hold.

## Phase 5: User Story 3 - A real-looking value still stops, and every blocking hit is shown (P1)

**Goal**: one block names every stop, and a value left only in the branch's history blocks the push.

**Independent Test**: ship two blocking hits in different files plus a mixed line; the gate names all of them.

- [X] T013 [US3] In `tests/ship/run.sh` (goldens in `tests/ship/expected/`), add cases: two stops in two notes commits both named on one `!` line, nothing committed and tree as before; a mixed fake and real line stops; a secret added by a commit made before the ship and removed later blocks with the `history:` line naming that commit, nothing pushed; no value in any output
- [X] T014 [US3] In `.apm/skills/feat/scripts/ship.sh`, after `pre_push`'s range scan, in ship and fix mode only, scan each commit of `<base>..HEAD` oldest first against its parent and block with the `! secret scan: history: commit <hash7> holds <file>:<line> (<rule>)...` line of `contracts/ship.md`
- [X] T015 [P] [US3] In `.apm/agents/feat-shipper.agent.md`, say that a `! secret scan:` file hit (one line, possibly several hits) or `history:` line is the result as it is: never edit the file or the history to get past it (`contracts/prompts.md`)

**Checkpoint**: SC-003 (default paths), SC-004 and SC-005 hold.

## Phase 6: User Story 4 - Have the fixture rewritten from the gate (P2)

**Goal**: `changed` at a `ship blocked` gate caused by a file hit spawns a fix-mode implementer, then ships again.

**Independent Test**: answer `changed` at such a gate in `/feat` and `/fix` and check the spawns and their order.

- [X] T016 [US4] In `tests/state/run.sh`, add the `cycle` case: a `5 implementer` line since the latest `back to` gives `after review fixes`
- [X] T017 [US4] In `.apm/skills/feat/scripts/state.sh`, `cycle` also counts a `5 implementer` line as after review fixes (`contracts/gate.md`, No second review)
- [X] T018 [US4] In `tests/step/run.sh` (fixtures in `tests/step/fixtures/`, goldens in `tests/step/expected/`), add the cases of `contracts/gate.md` and `quickstart.md`: file block writes the reason and `blocked:` sub-lines; `changed` in `/feat` (implementer, shipper) and `/fix` (implementer, tester, shipper), no reviewer; refused after a commit-message block, a history block, a push failure and a scan that could not run; `resume` right after `changed`, after the retry line, and after a second `changed` at `8 ship fixes` (implementer with the new words, never the shipper); a failing check after that gets its retry; the `8 ship fixes` hard gate and its answers (`data-model.md` "Ship gate states")
- [X] T019 [US4] In `.apm/skills/feat/scripts/step.sh`, implement the gate of `contracts/gate.md`: `dec_ship` recognises a file-hit-only `! secret scan:` line and writes `ship blocked: secret scan on a file` with `blocked:` sub-lines; `answer_valid` and `apply_answer` take `changed` there only; add tokens and report keys `8-fixes` and `5-fixes` (gate heads, `allowed_tokens`, spawn row 6 or 2 in fix mode, inputs `instructions`, `secret hits`, `known red`, `failures`), with `dec_fixes` shared but no `sec_reverted`
- [X] T020 [US4] In `.apm/skills/feat/scripts/step.sh`, make `fixes_retry_used` take the two gate heads, start the ship fixes with `fixes_start` on the ship heads, add `owed_ship_fixes` to `next_step` for resume, and add `8 ship fixes` and `5 implementer` to the lists that name `7 review fixes` and `4 implementer` (not verified items, `/fix` 3's missing `Not verified:` check) (`data-model.md` "Ship gate states")
- [X] T021 [P] [US4] In `.apm/agents/feat-implementer.agent.md`, add `instructions` and `secret hits` to its inputs and the fix-mode paragraph of `contracts/prompts.md` (FR-032: listed places and lines that must follow, replace or remove the value, no way around the scan unless asked, `<value>`, `reverted (why)`, no value in the report)
- [X] T022 [US4] In `.apm/skills/feat/SKILL.md` phase 8 and `.apm/skills/fix/SKILL.md` phase 5, add the file-hit gate (one hit per line, `changed` / `approved` / `stop`, name hits by file and line, never type the value, write `<value>` for one typed anyway), keep other blocks without `changed`, the `history:` line, and in `/feat` the `8 ship fixes` gate, per `contracts/prompts.md` Skills

**Checkpoint**: SC-006 holds; `mise run test:state test:step` and `lint` pass.

## Phase 7: User Story 5 - A project adds its own test paths (P2)

**Goal**: `secret-scan:` / `test-paths:` widens where the test-file rule applies, shown at setup and kept for the run.

**Independent Test**: set the example list on the base branch and check which files get the test-file rule.

- [X] T023 [US5] In `tests/secret-scan/run.sh`, add the pattern table of `contracts/scan.md` (match and non-match), `--test-paths` given empty (usage error), `*` with an always-stop value and with a value with no fake word (both stop)
- [X] T024 [US5] In `.apm/skills/feat/scripts/secret-scan.sh`, add `--test-paths '<patterns>'` (space-separated, `set -f`, never evaluated) and the project patterns in `secret_test_path`, with usage line and header (`data-model.md` `Setting.test-paths`)
- [X] T025 [P] [US5] In `tests/tracker/run.sh` (fixtures in `tests/tracker/fixtures/`), add `secret-scan` cases for every row of the table in `contracts/config.md`, a refused entry never echoed, and a bad section refused by `check` and `gates`
- [X] T026 [US5] In `.apm/skills/feat/scripts/tracker.sh`, read the `secret-scan:` section in `parse_config` and add the `secret-scan` subcommand with the outputs, errors and canonical form of `contracts/config.md` (`data-model.md` `Setting.test-paths`)
- [X] T027 [US5] In `tests/preflight/run.sh` (goldens in `tests/preflight/expected/`), teach the stub tracker the `secret-scan` subcommand and add cases: `test paths:` printed after `tdd`, not printed for none, a bad value stops, `resume` and `rebase` print no line
- [X] T028 [US5] In `.apm/skills/feat/scripts/preflight.sh`, add `step_secret_scan` after `step_tdd` for `brief`, `issue` and `symptom`, as in `contracts/config.md`
- [X] T029 [US5] In `.apm/skills/feat/scripts/state.sh` and `tests/state/run.sh`, `init` takes `Test paths=<patterns>` and writes `- Test paths:` after `- TDD:`; empty or a control character is an error; `set` refuses the field
- [X] T030 [US5] In `.apm/skills/feat/scripts/ship.sh` and `tests/ship/run.sh`, ship and fix mode read `- Test paths:` from the state file and pass `--test-paths` on every scan; cases: a listed path lets a fake value through, no header uses the defaults, a setting changed on the run's branch doesn't apply
- [X] T031 [US5] Add the **Secret scan** paragraph and the `- Test paths:` template line to `.apm/skills/feat/references/harness.md`, and the setup and `S init` `'Test paths=<test paths:>'` wording to `.apm/skills/feat/SKILL.md` and `.apm/skills/fix/SKILL.md` (no banned `/feat` word in harness.md)

**Checkpoint**: US5 scenarios pass; `mise run test:tracker test:preflight test:state test:ship` pass.

## Phase 8: User Story 6 - `/tiny` and `rebase` follow the same rules (P2)

**Goal**: the same fixture passes or stops the same way in every workflow.

**Independent Test**: run the same fixtures through `/tiny` and a `rebase`.

- [X] T032 [US6] In `tests/ship/run.sh` (goldens in `tests/ship/expected/`), add the rebase cases of `contracts/ship.md`: a fake value pushed and listed nowhere; a `test-paths` changed on the base applies; a bad one stops before any push; every stop named; a fetched body with CR line ends listing a path that looks like a vendor prefix pushes; a listing-shaped body line whose path is not in the branch and matches a rule blocks; no history scan
- [X] T033 [US6] In `.apm/skills/feat/scripts/ship.sh`, rebase mode: read the setting from the fetched `origin/<default>` in `prepare` and from the handoff's `Base:` in `publish` through the `tracker.sh` next to `--secret-scan` (header line ignored), and leave the listing's own items out of the `secret_rule` check of the edited body, per `contracts/ship.md` "Rebase mode"
- [X] T034 [US6] In `.apm/skills/tiny/SKILL.md`, add Frame step 6 (read the setting from `origin/<default>`, stop on an error before any edit, show the line), Ship step 2 (`--test-paths`, show only stops), Ship step 4 (range scan and the `### Let through by the secret scan` section, past 50 one count per file) and Ship step 5 (section copied as is), per `contracts/prompts.md`; rewrap elsewhere to stay at 200 lines or fewer

**Checkpoint**: US6 scenarios pass; `mise run test:ship` and `lint` pass.

## Phase 9: Polish and cross-cutting

- [X] T035 [P] Add `docs/use/configure/secret-scan.md` (`title`, `weight: 47`, `**For**:`) with the content listed in `contracts/prompts.md` Docs, and its line in the "I want to | See" table and opening sentence of `docs/use/configure/_index.md`
- [X] T036 [P] Update `docs/use/run/answer-a-gate.md`, `docs/use/run/troubleshooting.md` and `docs/use/run/tiny-change.md` per `contracts/prompts.md` Docs
- [X] T037 [P] Update `docs/develop/workflow/_index.md` (outside the sizes markers), `feat-phases.md`, `fix.md`, `rebase.md`, `state-file.md` and `tiny.md` per `contracts/prompts.md` Docs
- [X] T038 Run `quickstart.md`: `mise run lint`, `mise run test:apm`, every `test:*` task it names, the by-hand setting check, `secret-scan.sh worktree .apm docs tests specs/032-secret-scan-fakes` (no stop) and, in a scratch project, the commands of the `/tiny` by-hand check (the setting read, the scan with `--test-paths` on a value under `e2e/` and under `src/`); check the existing commit-message, PR body, new issue and redaction cases pass with no edit (SC-007)

## Dependencies and order

- Foundational (T001, T002) blocks every story.
- US1 (T003 to T010): T004, T006 and T007 before T008; T009 after T008.
- US2 (T011, T012) needs T004.
- US3 (T013 to T015) needs T008.
- US4 (T016 to T022) needs US3's `!` line forms; T017 before T019's `/fix` cases pass; T020 after T019.
- US5 (T023 to T031) needs US2; T026 before T028 and T030; T029 before T030.
- US6 (T032 to T034) needs US5.
- Polish after the stories.

Tasks on the same file run in ID order (`ship.sh`, `secret-scan.sh`, `step.sh`, `tests/ship/run.sh`).

## Parallel examples

- US1: T005 beside T003.
- US3: T015 beside T013 and T014.
- US4: T021 beside T018 and T019.
- US5: T025 beside T023.
- Polish: T035, T036 and T037 together.

## Implementation strategy

MVP is Foundational plus US1 (T001 to T010). Then US2 and US3 (both P1) before shipping, since they complete the rules and the guard on history; then US4, US5, US6 and Polish. All stories ship in one PR.

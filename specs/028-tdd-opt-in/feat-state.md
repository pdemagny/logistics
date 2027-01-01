# /feat state: opt-in test-driven development for /feat and /fix

- Branch: tdd-opt-in Worktree: /home/pierre/Projects/logistics/.claude/worktrees/brief-tdd-opt-in
- Size: medium
- Agents: specifier a70780997ab806648, planner ab5cfb4f26824ddbf, tasker ac9ec610bdb014da2 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): short message, one logical change per commit, concise; the user is the only author: no Co-Authored-By trailer. Git: call /usr/bin/git directly, one plain command per call, no heredocs/pipes/globs. rm/cp/mv are interactive aliases: use command rm -f, command cp -f, command mv -f. Checks: mise run lint and mise run test:apm, plus the test:* tasks of mise.toml (step, preflight, state, tracker, ship, trail, sizes, story, spec-number, measure). sizes.json is the source of models/efforts/loads: edit it then mise run diagrams, never hand-edit sizes.tsv or sizes-start/end blocks. Agent frontmatter: no model/effort/tools/color. Agent report format changes go with step.sh, tests/step and the skills together. Keep /feat-only words out of harness.md, rebase.md, move.md. shellcheck clean; step.sh/ship.sh/preflight.sh/trail.sh: Bash 3.2, no jq, no Python. New docs page: title and weight front matter, a For line, a line in its folder table. CHANGELOG is generated: never edit. Never edit release versions. PR body says Closes #N, never a commit message. Never name private projects from outside this repo.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #120
- Gates: none

## Brief

- Size: medium — ~40 tasks expected: a new `.logistics.yml` key read by `preflight.sh`, a state-file field, a rules reference passed by path like humanize's, four agents, a new implementer and assessor report field parsed by `step.sh` with tests, and a configure page.
- Short name: tdd-opt-in
- Kind: feat
- Issue: #120

## Why
Runs already write tests, but nothing shows they are good ones: a test written after its code can be fitted to that code and would pass whether the code is right or not. The maintainer, and any project using logistics, wants better tests, not more: each new test written from the spec before its code, seen failing for the expected reason, then passing. Not every project wants this, or has a test runner, so it must be the project's choice.

## Today
- The tasker runs `speckit-tasks` unchanged (`.apm/agents/feat-tasker.agent.md:25`); it writes test tasks only "if explicitly requested in the feature specification or if user requests TDD" (`speckit-tasks` `SKILL.md:147`). Its "tests before code" order in `speckit-implement` applies only when those tasks exist.
- The implementer touches nothing outside its tasks (`feat-implementer.agent.md:25`), runs the checks after each task group (`:28`), never weakens a test (`:37`). Its report (`:317`) has no field for a test's failing run; `step.sh` checks its keys at `step.sh:1054` and item formats at `:1305`.
- In `/fix`, the assessor's reproduction test is a scratch file under the system temp dir (`feat-bug-assessor.agent.md:48`), dropped after phase 1; `speckit-bug-fix` adds the assessment's tests after the fix, so nothing shows them failing on the unfixed code.
- Lens 7a marks each acceptance criterion met, not met or untested (`feat-code-reviewer.agent.md:80`); nothing checks that a test can fail.
- The pattern to copy: `humanize: on` in `.logistics.yml` is read by `preflight.sh` (`step_humanize`, `preflight.sh:499`), recorded in the state file, and `step.sh` hands the agents `references/humanize.md` by path only when it is on (`step.sh:1732`).

## Behaviour
- A project opts in with a `tdd:` block in `.logistics.yml`, shaped like `gates:` and `tracker:`:
  ```yaml
  tdd:
    enabled: on                  # off keeps the command for later
    command: mise run test-fast  # the working suite the agents fall back to
  ```
  `command` is the suite the agents fall back to while working (the fast one when the project has one), not the ship gate: the shipper keeps running the full checks the conventions name.
- No `tdd:` block, or `enabled: off` (any case), is off: the default; `command` is then ignored. `enabled: on` with no `command` stops preflight with `tdd.enabled is on and tdd.command is missing`. A block without `enabled` stops it with `tdd needs enabled: on or off`: writing a command never turns TDD on by itself.
- Off: `/feat` and `/fix` behave exactly as today (Spec Kit and the project's own rules); no agent receives the TDD rules, so off costs nothing.
- On: `preflight.sh` checks that `command`'s first word resolves (`command -v`) without running it, skipping leading `VAR=value` words; only that word is checked (for `mise run test` it proves mise is installed, not that the task exists), and the docs say so. When it doesn't resolve, the run stops before its first phase with `tdd is on and <command> isn't found`. The state file records the setting; `step.sh` passes the rules file (`references/tdd.md`) by path to the tasker, the implementer, the bug assessor and the code reviewer.
- Like humanize, the setting is fixed for the run: read once at setup from `origin/<default>:.logistics.yml`, then taken from the state file on resume. Review-fix rounds (`/feat` phase 7, `/fix` phase 4) get the rules, and a test they add reports a red run the same way; rebase mode doesn't get them.
- On, `/feat` phase 5: every user story has its test tasks before its implementation tasks, overriding Spec Kit's "tests are optional". A story with no behaviour to test (docs, config, a pure refactor) gets no test task and is reported `tests: none — <why>`; it shows at the phase 5 gate and never stops the run.
- On, `/feat` phase 6 and `/fix` phase 2: for each new test the implementer runs it before writing the code and reports, per test, one of `red: <the failure it saw>`, `red: passed first (<why>)`, `red: not run (<why>)`; then makes it pass, then refactors with the checks green. It runs the new test narrowed the way the project's conventions narrow tests (e.g. `go test -run '^TestX$' ./pkg/...`), otherwise the whole `tdd.command`; when neither can run it (a test needing a service that isn't up), it reports `red: not run (<why>)`. `passed first` and `not run` become `Not verified:` items and show at the gate after the phase; they never stop the run on their own.
- On, `/fix` phase 1: the assessor may write the reproduction test into the bug dir (`.specify/bugs/<slug>/`), besides its scratch files under the system temp dir; it still never edits source. It names the test in `assessment.md` with its red run on the unfixed code, and reports `Repro test: <path> → red: <failure seen>`, or `Repro test: none — <why>` when a test can't reach the bug. In phase 2 the implementer moves it (no copy left in the bug dir) to where the project's conventions put tests of that module, reports the new path under `Files changed`, runs it red again on the unfixed code, then applies the fix.
- On, lens 7a: each new behaviour in the diff has a test, and each new test has a red run in the implementer's report; a `passed first` test is judged a weak test.
- A run that writes no new test (every story `tests: none`, a bug no test can reach) has no red run to report and goes on as today.
- A configure page documents the key, what it changes and what it costs, next to humanize's.

## Out of scope
- `/tiny` and `/brief`: no TDD rules there.
- Picking or installing a test framework: a project that wants TDD brings its own runner.
- Turning `tdd:` on for logistics' own repo.
- Measuring test quality beyond the red run (coverage targets, mutation testing).
- Running the test command in preflight.

## Alternatives rejected
- Add `test-driven-development` (addyosmani/agent-skills) as a dependency preloaded in the implementer — most of its ~330 lines don't apply (TypeScript examples, browser testing, the test pyramid), each agent needs a different part, and it adds an install step; its rules are inlined instead, like `code-simplification`, `ponytail-review` and `code-review` were.
- A new test-writer agent — a spawn per story in the phase that is already about half a run's cost; in `/fix` the assessor already is the separate agent the skill recommends for the reproduction test.
- TDD always on — a project without a runner, or one that doesn't want TDD, must be left alone.
- A mechanical check after the fact (run the new tests against the source without the change; they must fail) instead of the red run — needs a write or a second tree inside the read-only reviewer, doesn't cover changed code, and doesn't make the implementer write the test from the spec first.
- A hard gate for every test without a proper red run — a stop per test, on gates that already take about a third of a `/feat` run's time; `Not verified:` at the existing gate shows it.
- Guessing the runner in `preflight.sh` (package.json `test`, pytest config, `go.mod`, …) — false positives and misses; the project names its command.
- Letting the planner or assessor find the test command and stopping there — the stop would come after the brief, spec and plan.
- `enabled: on` with no `command`, falling back to the conventions' test command — `preflight.sh` would have to guess it from CLAUDE.md.
- `tdd: <command>` as one scalar (off when absent or `off`) — one value meaning both "on/off" and "the command" reads oddly, turning it off loses the command, and it leaves no room for more keys; the block matches `gates:` and `tracker:`. Humanize stays a bare `humanize: on` since it has nothing to configure.
- `tdd: on` plus a separate top-level `tdd-command:` key — two keys for one setting; YAML can't hold `tdd: on` and `tdd.command` as a nested key together.
- The assessor writing the reproduction test straight into the project's tests — phase 1 would edit the tree, and a rejected bug would leave a stray test.
- The implementer writing the reproduction test itself in bug mode — simpler, but loses the test written blind to the fix.

## Acceptance
- With no `tdd:` block, `tests/step` and `tests/preflight` fixtures for today's runs pass unchanged, and no spawn block carries the TDD rules path.
- `enabled: on` with a `command` whose first word doesn't resolve stops preflight with `tdd is on and <command> isn't found`; `enabled: on` without `command` stops it with `tdd.enabled is on and tdd.command is missing`; a block without `enabled` stops it with `tdd needs enabled: on or off`; `command: CI=1 <cmd>` checks `<cmd>`'s first word; `enabled: OFF` is off whatever `command` says; one that resolves records the setting in the state file (`tests/preflight`, and `tests/tracker` for the parser).
- With `tdd:` on, the tasker, implementer, assessor and code reviewer spawn blocks carry the rules path (`tests/step`).
- `step.sh` parses the implementer's per-test red-run items, turns `passed first` and `not run` into `Not verified:` items, and asks for a reformat on a malformed item (`tests/step`); the assessor's `Repro test:` field likewise.
- Manual check, results in the PR body: on two `/feat` runs with `tdd:` on, every story's tasks.md section has its test tasks before its implementation tasks, or a `tests: none — <why>` in the tasker's report (which counts as a pass), and the implementer's reports show a red run for each new test.
- Manual check, results in the PR body: on one `/fix` run with `tdd:` on, the reproduction test is in the PR under the project's tests, not in the bug dir, and its red run on the unfixed code is reported by both the assessor and the implementer.
- `mise run lint`, `mise run test:step`, `mise run test:preflight` and `mise run test:apm` pass.

## Constraints / decisions already made
- Opt-in, modelled on humanize: a `tdd:` block in `.logistics.yml` (`enabled`, `command`), parsed by the same `tracker.sh` parser as `gates:` (one more section, covered by `tests/tracker`) and checked by `preflight.sh`, a state-file field, rules in `.apm/skills/feat/references/tdd.md` passed by path; off by default and identical to today.
- Rules inlined from addyosmani/agent-skills' `test-driven-development` (MIT), each agent getting only its part; credited with an "(Adapted from …, MIT)" line in `tdd.md`, and in the credits of `docs/use/start/install.md` and the README. Leave out what the implementer already says (never weaken a test, use the project's own commands). No change to `apm.yml`, `install.sh`, `preflight.sh`'s skill checks or `loads`.
- No new agent and no new gate; red-run problems go through the existing `Not verified:` path.
- No `sizes.json` variant or row: tdd changes spawn blocks only (unlike humanize, it adds no reviewer).
- The first-word check stays generic (`command -v`); a mise-aware check that the task exists was considered and left out, since logistics serves projects on other runners.
- Report changes touch the agent, `step.sh`, `tests/step` and the skills together (`.claude/CLAUDE.md`); `step.sh` and `preflight.sh` stay Bash 3.2, no jq, no Python.
- Docs: a new page in `docs/use/configure/` (title, weight, `**For**:` line, a row in that folder's table), plus `docs/develop/workflow/feat-phases.md`, `fix.md`, `state-file.md` and `docs/use/run/troubleshooting.md` for the preflight stop.

## Log

- [x] 0 Setup — brief ok, install ok, board users/pdemagny/projects/2, #120 set to In progress, gates none, no hooks blocked; worktree already isolated, reused
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 A project turns TDD on or leaves it off (P1); US2 /feat plans tests first and the implementer shows red runs (P1); US3 /fix reproduces the bug with a red test that ships (P2); US4 The code reviewer checks the tests can fail (P2); US5 A configure page documents the key (P3)
    - Requirements: 20; opt-in tdd block with exact preflight stop messages; first-word check without running; rules passed by path to four agents; red-run items parsed into Not verified; Repro test line parsed; no new gate or agent
    - Spec assumptions: 1. Gate after phase 6 already shows Not verified items (recommended: keep as written); 2. First-word check stays runner-agnostic (recommended: keep as written)
    - Unchecked checklist items: none
- [x] move — 03d71a5 → 9028386 (before 3 Plan): checks pass; not verified: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [hard] — D1, D4, D11 need you
    - D1 plan.md: Implementation notes (step 5); contracts/tdd-rules.md: items 4 and 5 — A security bug's reproduction test (a working exploit) now ships in the PR: with TDD on, the implementer moves the assessor's repro test into the project's tests, and the `## Reproduction test` section (path, command, failure line) is added to the committed `assessment.md`. Today the scratch test is dropped after phase 1 and `/fix`'s security-bug gate says "the shipper leaves the reproduction steps out of the PR body", so on a public repo this publishes a proof of concept in an open PR before the fix is merged and released, and nothing in the design mentions it
    - D2 contracts/tdd-rules.md: item 4 (Bug mode); research.md: R9 — The implementer's `rm -f '<path>'` deletes a path it reads from `assessment.md`, which is LLM-written. `step.sh` checks that the assessor's report path is under the bug dir, but nothing ties the deleted path to that checked value or requires that it sits under the bug dir when it is deleted
    - D3 contracts/tdd-rules.md: item 5; research.md: R9 — The "scratch copy of the worktree under the system temp dir" is not defined. A recursive copy brings along untracked secrets (`.env`, local credentials) and leaves them in `/tmp` if it isn't cleaned up. It also copies the worktree's `.git` file, which points at the shared git dir, so git commands or hooks run by the test inside the copy act on the real repository. In effect the read-only assessor would be writing to the repo
    - D4 plan.md: Implementation notes step 8; spec.md: SC-005, SC-006 — Two manual /feat runs plus one /fix run in another project are the most expensive step, and their results are only recorded in the PR body — rec: user (changes a spec acceptance criterion, SC-005)
    - D5 plan.md: Source Code, docs lines; spec.md: FR-020 — Docs spread over about ten files (four workflow pages, troubleshooting with five rows, install.md, README, THIRD_PARTY_NOTICES, configure page and table) — rec: apply
    - D6 plan.md: Source Code (docs/use/run/troubleshooting.md) — The plan says troubleshooting gets "five rows" while US5 acceptance lists three stop messages — rec: apply
    - D7 contracts/tdd-rules.md: item 4 Implementer, against `.apm/agents/feat-implementer.agent.md` rules 1-3 — The new test tasks sit red between the test task group and the implementation tasks, but the implementer prompt says to tick a task only once its checks ran and passed, to run the checks after each task group and "fix what fails", and never to weaken a test. The Implementer part of `tdd.md` does not say how these rules yield, so an implementer will either fix or skip its own red test, or leave test tasks unticked. — rec: apply
    - D8 research.md: R9; contracts/tdd-rules.md: item 5; `.apm/agents/feat-bug-assessor.agent.md` rules, both modes — R9 and the assessor part have the assessor rewrite `assessment.md` whole after the stage wrote it, but the assessor prompt says "Never edit an existing `assessment.md`" (the trail keeps every attempt through `rotate`). The rewrite also asks the agent to retype a long stage-written report from memory with one section added, which can drift from the stage's text and from the `Slug:` value the `slug` call checks. — rec: apply
    - D9 spec.md: Edge Cases (rejected bug leaves no stray test); contracts/tdd-rules.md: items 4 and 5 — On a re-assess (`rotate` renames only `assessment.md`), the first assessment's reproduction test stays in the bug dir. The second assessor writes another file, and phase 2 deletes only the one named in the latest `assessment.md`. The stale test is then committed with the `.specify/bugs/<slug>/` trail, which is the stray-test outcome the spec's edge case claims cannot happen. — rec: apply
    - D10 research.md: R9; contracts/tdd-rules.md: item 5 — R9's "else in a scratch copy of the worktree under the system temp dir" names no mechanism (`cp -R`, `git worktree add`, rsync) and has a flaw: a copy lacks gitignored dependencies and build state (`node_modules`, venvs, generated code), so the test would fail for an unrelated reason and the "red for the expected reason" rule breaks. A `git worktree add` copy also writes to `.git`, against "never edits source". It is also a per-bug full-tree copy. — rec: apply
    - D11 spec.md: User Story 1 scenario 1; FR-005 — The spec says (US1 scenario 1) the state file "records TDD as off", but the design writes no `- TDD:` line when off (plan Summary, R4, data-model.md) so that goldens and old state files stay unchanged. A tester following the spec would look for an off marker that does not exist — rec: user (changes a spec acceptance criterion)
    - D12 data-model.md: Report fields; contracts/tdd-rules.md: items 4 and 6 — Lens 7a matches each new test in the diff to a `Red runs (tdd)` item through `<test>`, but no document defines what `<test>` holds (a name, file path, `file::name`). The reviewer and the implementers will pick different forms and the match will fail or be guessed. The `n/a → red run of <test>` sub-line carries it into the log and the PR too — rec: apply
    - D13 spec.md: Edge Cases; research.md: R3; contracts/tdd-rules.md: Docs (the new page) — The first-word check splits `command` on spaces, so a quoted environment value with a space (`PYTEST_ADDOPTS="-x -q" pytest`) makes the quoted tail `-q"` the first word and stops with a misleading `isn't found`. A command beginning `cd sub && npm test` resolves `cd` and passes vacuously. Neither case is in the spec's edge cases or the docs list. — rec: apply
    - answer: changed (user: "D1: never ship a reproduction test for a security bug D4: apply D11: apply; ok")
    - answer: fix D1 (user: "D1: never ship a reproduction test for a security bug")
    - answer: fix D4 (user: "D4: apply")
    - answer: fix D11 (user: "D11: apply")
    - answer: leave D3 (user: "ok")
    - outcome: picked D1, D2, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13; rejected D3 (user: "ok")
- [x] 3 Plan — amended (D1, D2, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13); assumptions needing you: 1; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 43 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: .apm/skills/feat/references/tdd.md
    - wrote: specs/028-tdd-opt-in/tasks.md
- [x] 6 US2 — not verified: none
    - wrote: specs/028-tdd-opt-in/tasks.md
    - wrote: tests/step/fixtures/agents/implementer/story-tdd.md
    - wrote: tests/step/fixtures/agents/implementer/story-tdd-nv-none.md
    - wrote: tests/step/fixtures/agents/tasker/tdd-match.md
    - wrote: tests/step/expected/tdd-feat5-amend.log
    - wrote: tests/step/expected/tdd-feat5-amend.out
    - wrote: tests/step/expected/tdd-feat5-first.log
    - wrote: tests/step/expected/tdd-feat5-first.out
    - wrote: tests/step/expected/tdd-feat5-hard.log
    - wrote: tests/step/expected/tdd-feat5-hard.out
    - wrote: tests/step/expected/tdd-feat5-soft.in
    - wrote: tests/step/expected/tdd-feat5-soft.log
    - wrote: tests/step/expected/tdd-feat5-soft.out
    - wrote: tests/step/expected/tdd-feat6-redruns-nv-none.in
    - wrote: tests/step/expected/tdd-feat6-redruns-nv-none.log
    - wrote: tests/step/expected/tdd-feat6-redruns-nv-none.out
    - wrote: tests/step/expected/tdd-feat6-redruns.in
    - wrote: tests/step/expected/tdd-feat6-redruns.log
    - wrote: tests/step/expected/tdd-feat6-redruns.out
    - wrote: tests/step/expected/tdd-feat6-story.in
    - wrote: tests/step/expected/tdd-feat6-story.log
    - wrote: tests/step/expected/tdd-feat6-story.out
    - wrote: tests/step/expected/tdd-fmt-red-1.log
    - wrote: tests/step/expected/tdd-fmt-red-1.out
    - wrote: tests/step/expected/tdd-fmt-red-2.log
    - wrote: tests/step/expected/tdd-fmt-red-2.out
    - wrote: tests/step/expected/tdd-fmt-red-3.log
    - wrote: tests/step/expected/tdd-fmt-red-3.out
    - wrote: tests/step/expected/tdd-fmt-red-missing.log
    - wrote: tests/step/expected/tdd-fmt-red-missing.out
    - wrote: tests/step/expected/tdd-fmt-tasker-item.log
    - wrote: tests/step/expected/tdd-fmt-tasker-item.out
    - wrote: tests/step/expected/tdd-fmt-tasker-missing.log
    - wrote: tests/step/expected/tdd-fmt-tasker-missing.out
- [x] 6 US3 — not verified: none
    - wrote: specs/028-tdd-opt-in/tasks.md
    - wrote: tests/step/fixtures/agents/bug-assessor/assess-tdd.md
    - wrote: tests/step/expected/tdd-feat7-fixes-redruns.in
    - wrote: tests/step/expected/tdd-feat7-fixes-redruns.log
    - wrote: tests/step/expected/tdd-feat7-fixes-redruns.out
    - wrote: tests/step/expected/tdd-fix1-none.log
    - wrote: tests/step/expected/tdd-fix1-none.out
    - wrote: tests/step/expected/tdd-fix1-repro.log
    - wrote: tests/step/expected/tdd-fix1-repro.out
    - wrote: tests/step/expected/tdd-fix1-sec-repro.log
    - wrote: tests/step/expected/tdd-fix1-sec-repro.out
    - wrote: tests/step/expected/tdd-fix1-sec-withheld.log
    - wrote: tests/step/expected/tdd-fix1-sec-withheld.out
    - wrote: tests/step/expected/tdd-fix1-spawn.log
    - wrote: tests/step/expected/tdd-fix1-spawn.out
    - wrote: tests/step/expected/tdd-fix2-redruns.in
    - wrote: tests/step/expected/tdd-fix2-redruns.log
    - wrote: tests/step/expected/tdd-fix2-redruns.out
    - wrote: tests/step/expected/tdd-fix2-spawn.log
    - wrote: tests/step/expected/tdd-fix2-spawn.out
    - wrote: tests/step/expected/tdd-fix4-redruns.in
    - wrote: tests/step/expected/tdd-fix4-redruns.log
    - wrote: tests/step/expected/tdd-fix4-redruns.out
    - wrote: tests/step/expected/tdd-fmt-red-bug-missing.log
    - wrote: tests/step/expected/tdd-fmt-red-bug-missing.out
    - wrote: tests/step/expected/tdd-fmt-repro-malformed.log
    - wrote: tests/step/expected/tdd-fmt-repro-malformed.out
    - wrote: tests/step/expected/tdd-fmt-repro-missing.log
    - wrote: tests/step/expected/tdd-fmt-repro-missing.out
    - wrote: tests/step/expected/tdd-fmt-repro-outside.log
    - wrote: tests/step/expected/tdd-fmt-repro-outside.out
- [x] 6 US4 — not verified: none
    - wrote: specs/028-tdd-opt-in/tasks.md
    - wrote: tests/step/expected/tdd-feat7-small.log
    - wrote: tests/step/expected/tdd-feat7-small.out
    - wrote: tests/step/expected/tdd-feat7-medium.log
    - wrote: tests/step/expected/tdd-feat7-medium.out
    - wrote: tests/step/expected/tdd-feat7-large.log
    - wrote: tests/step/expected/tdd-feat7-large.out
    - wrote: tests/step/expected/tdd-feat7-fixes-spawn.in
    - wrote: tests/step/expected/tdd-feat7-fixes-spawn.log
    - wrote: tests/step/expected/tdd-feat7-fixes-spawn.out
    - wrote: tests/step/expected/tdd-fix4-small.log
    - wrote: tests/step/expected/tdd-fix4-small.out
    - wrote: tests/step/expected/tdd-fix4-medium.log
    - wrote: tests/step/expected/tdd-fix4-medium.out
    - wrote: tests/step/expected/tdd-fix4-large.log
    - wrote: tests/step/expected/tdd-fix4-large.out
    - wrote: tests/step/expected/tdd-fix4-small-hum.log
    - wrote: tests/step/expected/tdd-fix4-small-hum.out
    - wrote: tests/step/expected/tdd-fix4-fixes-spawn.in
    - wrote: tests/step/expected/tdd-fix4-fixes-spawn.log
    - wrote: tests/step/expected/tdd-fix4-fixes-spawn.out
- [x] 6 US5 — not verified:
    - T043 → quickstart.md section 3: one /feat run and one /fix run with tdd: on in another project (SC-005, SC-006) → no other project with a test runner reachable from this subagent; needs a person to start the runs
    - wrote: docs/use/configure/write-tests-first.md
    - wrote: specs/028-tdd-opt-in/tasks.md
- [x] 6 Implement [soft] — tasks done: 43 (1 not verified); checks pass
- [x] 7 Code review [hard] — B3, S2, [std]1 need you; S1 security; S2 security
    - B1 .apm/agents/feat-bug-assessor.agent.md:77-82 — With TDD on, the assessor has no rule for the `Repro test:` line on an `invalid` verdict or a `stop:` (it says only "writes no new test"), yet step.sh requires the line whenever TDD is on, so a correct invalid or stop report can be sent back for a reformat — rec: apply
    - B2 THIRD_PARTY_NOTICES.md:42 — THIRD_PARTY_NOTICES lost its list punctuation: "(from the scope check of `spec-driven-development`) the readability checklist … (from `code-simplification`) and the TDD rules" has no comma between the first two items — rec: apply
    - B3 .apm/agents/feat-implementer.agent.md:136-150, .apm/skills/feat/references/tdd.md:391-407, .apm/skills/feat/scripts/step.sh:4165-4167 — wrong: the never-ship rule for a security bug is enforced only by the assess gate's recommendation. If the user answers the hard gate without "back to 1", the phase 2 implementer moves the test named in the `## Reproduction test` section into the project's tests, because its rules never check the risk area. If the test can't be placed, it stays in the bug dir, which the trail commits — rec: user (two valid enforcement points, a choice between gate strictness and the implementer prompt)
    - S1 .apm/skills/feat/references/tdd.md — Reproduction-test delete guard does not exclude the run's own state file and other trail files
    - S2 .apm/skills/feat/references/tdd.md — Exploit test still moves into the project's tests if the user lets the assess gate pass despite `repro test on a security bug`
    - C1 .apm/skills/feat/scripts/step.sh:4166 — delete: redundant `pget 'Risk area'; v=$V` after the TDD block; `v` is a copy taken before `pget 'Repro test'` changes `V`, so it is already correct — rec: apply
    - R1 .apm/skills/feat/scripts/step.sh:4161-4167 — Name the security test and split the long condition in `assess_reasons` (keep `v` as 7d leaves it, the copy taken before `pget 'Repro test'`): `sec=0; [[ ,${v// /}, == *,security,* ]] && sec=1`, reused by the two `security` checks — rec: skip (a shrink of a few lines; the existing code already repeats the pattern)
    - R2 .apm/skills/feat/scripts/step.sh:1341-1347 — Explain the dot-segment guard in `repro_want`: `case /${p##*/}/ in /./ | /../) PP= ;; esac` has no comment and reads as a trick — rec: apply
    - R3 .apm/skills/feat/references/tdd.md:67 — "A test red on purpose against your rules 1-3" does not say whose rules 1-3 are; the reader of tdd.md alone can't resolve it — rec: apply
    - [std]1 .apm/agents/feat-implementer.agent.md:136-150, .apm/agents/feat-bug-assessor.agent.md:77-82, .apm/skills/feat/references/tdd.md:391-417 — judgement: the reproduction-test deletion check (a regular file strictly under the bug dir, resolved with realpath or `pwd -P`, not assessment.md/test.md/a report, equal to the section's path) is spelled out three times: in the implementer agent, in the assessor agent and in tdd.md, and each agent is also told to read tdd.md. The three copies can drift apart on a safety rule — rec: user (repeating the check in the prompt may be deliberate hardening)
    - answer: approved (user: "ok")
    - answer: fix B3 (user: "ok")
    - answer: fix S2 (user: "ok")
    - answer: fix [std]1 (user: "ok")
    - outcome: picked B1, B2, B3, S1, S2, C1, R2, R3, [std]1; rejected R1 (as recommended)
- [x] 7 review fixes — B1 → applied; B2 → applied; B3 → applied (option b: implementer, via a `security bug:` key from step.sh; assess gate unchanged); S2 → applied (with B3); S1 → applied; [std]1 → applied (check kept only in tdd.md); C1 → applied; R2 → applied; R3 → applied; R1 → skipped (user); performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:story → pass, mise run test:state → pass, mise run test:sizes → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:measure → pass, mise run test:secret-scan → pass, mise run test:ship → pass; not verified: none
- [x] 8 Ship

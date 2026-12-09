# Research: Opt-in test-driven development for /feat and /fix

No `NEEDS CLARIFICATION` was left in the Technical Context. Each entry below
settles a design choice the spec left open, against the code it touches.

## R1. Where the `tdd:` block is parsed and checked

- **Decision**: `tracker.sh`'s `parse_config` learns the section's shape
  (`0:tdd`, `2:enabled`, `2:command`; `tdd` takes no value; duplicates
  refused; both values may be empty). A new subcommand, `tracker.sh tdd`
  (config on stdin, no gh, no repo, like `gates`), applies the meaning and
  prints one line: `tracker: tdd off` or `tracker: tdd on <command>`, or
  dies with `.logistics.yml: tdd needs enabled: on or off` or
  `.logistics.yml: tdd.enabled is on and tdd.command is missing`.
  `preflight.sh` gets a `step_tdd` after `step_humanize` that pipes the same
  `CFG_TEXT` through it.
- **Rationale**: the brief fixes "the same parser as `gates:`, covered by
  `tests/tracker`". The shape has to live in `parse_config` because every
  `tracker.sh` call (`check`, `set-status` from `/brief` and `/tiny`) parses
  the whole file: today a `tdd:` block fails them all with `unknown key`.
  The meaning (on/off, the command) lives only in `cmd_tdd`, so a half-written
  block stops `/feat` and `/fix` setup, which read it, and never `/brief` or
  `/tiny` board moves, which don't.
- **Alternatives considered**: reading the block in `preflight.sh` with its
  own line reader, as `step_humanize` does (a second YAML subset reader, and
  the brief names `tracker.sh`); printing a second line from `tracker.sh
  gates` (its contract is one line); putting the on/off rules in
  `parse_config` (a TDD mistake would block `/tiny`'s board moves).

## R2. The stop messages carry the file they came from

- **Decision**: `preflight.sh` prints a parser error as `stop:
  origin/<default>:.logistics.yml: <message>`, exactly as `step_gates` does
  today, so the three spec messages appear whole after the source prefix.
  The command check stops with `stop: tdd is on and <command> isn't found`
  (no prefix: the command is the subject).
- **Rationale**: one shape for every config error at setup; the spec's
  messages are kept verbatim inside it.

## R3. The first-word check

- **Decision**: split the command on spaces with globbing off (`set -f`),
  skip leading words matching `^[A-Za-z_][A-Za-z0-9_]*=`, take the next word;
  none left → the not-found stop. Resolve it with `BASH_ENV= bash -c 'command
  -v -- "$1"' _ <word>`, run from the main checkout's top level (`$top`).
- **Rationale**: `command -v` inside `preflight.sh` would find the script's
  own functions (`stop`, `trim`, `join`…); a child `bash -c` sees only PATH,
  builtins and keywords, the same as the agents' shells, and reads no
  startup file once `BASH_ENV` is empty. Nothing in the command is run or
  evaluated: the word is an argument. Running from `$top` makes a relative
  first word (`./scripts/test`) resolve in the checkout (the docs say it is
  the checkout's file, not origin's).
- **Alternatives considered**: a mise-aware check (rejected in the brief);
  `type -P` (misses builtins and differs from `command -v`, which the brief
  names); a shell-aware split (quotes, `&&`): a parser for a check the brief
  keeps generic.
- **Known limits** (spec edge cases, the configure page): a quoted value
  with a space (`PYTEST_ADDOPTS="-x -q" pytest`) yields the first word
  `-q"` and a misleading `isn't found`; `cd sub && npm test` checks `cd`,
  which always resolves. The docs advise putting env settings or a `cd` in
  a script or task and naming that as the command. No parser change.

## R4. The state file field

- **Decision**: `state.sh init` takes `TDD=<command>` and writes `- TDD:
  <command>` after the `Gates:` line (after `Humanize:` when present); no
  argument, no line. `step.sh` reads it into `F_TDD` (empty = off). `set`
  refuses it (unknown field), so it is fixed for the run.
- **Rationale**: the Humanize pattern: off writes nothing, so every state
  file and golden of today reads the same (FR-006), and a run started before
  the field existed is off. One field holds both facts: present means on,
  its value is the command.
- **Alternatives considered**: `- TDD: off` written always (changes every
  init golden and old state files); two fields `TDD:` and `TDD command:`
  (two lines for one setting, the alternative the brief rejected for the
  config).

## R5. Which spawns carry the rules

- **Decision**: two spawn keys, `tdd rules: <path>` (`references/tdd.md`
  beside `step.sh`, the `prose_rules` pattern, a `step: error` when missing)
  and `tdd command: <command>`, after `continue:`. In `spawn_row` for
  `feat:5`, `feat:6`, `fix:1`, `fix:2`, every mode except `rebase` and a
  reformat of a `move` report; in `spawn_group` for a group whose lenses
  hold `7a` (`/feat` 7, `/fix` 4, reformats included).
- **Rationale**: one place per spawn kind covers first, amend, story, fix
  (review-fix rounds), bug and reformat spawns (FR-007); the rows exclude the
  specifier, planner, tester (`fix:3` is the assessor in test mode), and
  shipper. A reformat agent gets the rules so it keeps the TDD fields it is
  rewriting. The command rides along because the implementer and assessor
  fall back to it and the state file, not `.logistics.yml`, is the run's
  source (FR-005).

## R6. Report fields

- **Decision**: three new fields, each present only when the spawn has a
  `tdd rules:` line, and required then (a missing one is a reformat):
  - tasker: `Tests (tdd):` list, items `US<n>: tests: none — <why>`, or `none`;
  - implementer (story, fix, bug mode): `Red runs (tdd):` list, items `<test>
    → red: <failure seen>`, `<test> → red: passed first (<why>)`, `<test> →
    red: not run (<why>)`, or `none`;
  - assessor (assess mode): `Repro test: <absolute path> → red: <failure
    seen> | none — <why>`, the path under the bug dir.
  `<test>` is `<project-relative file>::<test name as the runner prints
  it>`, or the file alone when the runner has no test names (e.g.
  `tests/test_cart.py::test_total_skips_removed_items`): the form lens 7a
  matches against the diff, defined in both the implementer and reviewer
  parts of `tdd.md` (FR-021). `step.sh` keeps its loose `^(.+) → red: (.+)$`
  check: test names may hold spaces, so the form is the agents' rule.
  `step.sh`'s `log_who` turns each `passed first` and `not run` item into a
  not-verified sub-line `n/a → red run of <test> → passed first (<why>)`
  (or `not run (<why>)`), so they reach the existing gate, the counts and
  the PR's list with no new gate (FR-012, FR-017).
- **Rationale**: the `(… mode)` suffix convention marks a conditional field;
  `n/a` as the task keeps the implementer's "a task no check covers unticks
  nothing" rule, since the test did pass later. Off, the schema keeps the
  fields optional and nothing reads them: today's reports and goldens are
  unchanged.
- **Alternatives considered**: putting `tests: none` in `Per story:` items
  (their value is compared ID for ID with `story.sh`); having the
  implementer copy the items to `Not verified:` itself (the brief puts the
  conversion in `step.sh`); a new gate reason (rejected in the brief).

## R7. How the gates show them

- **Decision**: phase 5: the tasker's digest carries `Tests (tdd)`; `/feat`
  shows its items under the phase 5 line, soft or hard. Phase 6 and the
  review fixes: the converted items are already in each story's `Not
  verified:` list the gate shows. `/fix` phase 1: the assessor's digest
  carries `Repro test`; the assess gate shows it.
- **Rationale**: the coordinators already show digest lists at these gates
  (phase 6's not-verified lists); nothing new for `step.sh` to print.

## R8. How lens 7a finds the red runs

- **Decision**: with a `tdd rules:` line, lens 7a reads every implementer
  report in `<feature dir>/reports/` (`6-*.md` and `7-fixes*.md` in
  `/feat`; `2-fix*.md` and `4-fixes*.md` in `/fix`) for their `Red runs
  (tdd):` items. Its findings go in the existing sections: a new behaviour
  without a test is `Standards (7a)` `hard`; a new test with no red run in
  any report is `judgement`, rec `user`; a `passed first` test is
  `judgement` "weak test", rec `apply` when a stronger assertion is clear,
  else `user`. Each cites `standard: tdd rules`.
- **Rationale**: reports sit beside the state file and are never committed;
  the reviewer already gets the feature dir. No new reviewer field means no
  parser change for the reviewer.
- **Alternatives considered**: `step.sh` listing report paths in the
  reviewer's inputs file (more plumbing for a glob the agent can do);
  logging every red run in the Log (`who_items` would read them as
  not-verified items).

## R9. The reproduction test in `/fix`

- **Decision**:
  - Assessor (assess mode), after the stage wrote `assessment.md` and
    before the `slug`, `redact` and `sections` calls, unless the verdict is
    `invalid` or the risk area names security (R10): write the test into
    the bug dir with Write and run it red there, in place, when the runner
    takes a path to it. When the runner can't (it needs the test beside its
    package, e.g. Go), report `Repro test: none — runner needs the test
    beside its package` and leave no file. With a test, Read the report
    just written and write it again with Write: the stage's text copied
    unchanged from that Read result, a `## Reproduction test` section (path,
    command, failure line) appended at its end, no `rotate`. This is the one
    exception to "Never edit an existing `assessment.md`", written into
    that rule.
  - Re-assess, and an `invalid` verdict: before `rotate '<bug dir>'
    assessment`, the assessor deletes the test the existing
    `assessment.md`'s `## Reproduction test` section names (one plain `rm -f
    '<path>'` call, under the implementer's checks below); an `invalid`
    verdict writes no test. A prompt line in the rotate rule holds it:
    `tests/step` can't see the bug dir's files.
  - Implementer (bug mode), before `speckit-bug-fix`, when `assessment.md`
    has the section: write the test at the path the conventions give tests
    of that module, then delete the bug-dir copy only when its resolved
    path (`realpath`, or `pwd -P` from its directory) is a regular file
    strictly under the bug dir it was given (the spawn's, not the
    section's text), is not `assessment.md`, `test.md` or a report, and
    equals the section's path; else delete nothing and write a `Design
    problems:` line naming the refused path. Run it red, then the fix. No
    section (none written, withheld, or the runner couldn't): the tests the
    fix adds are written first and run red like any new test.
- **Rationale**: the assessor has no Edit tool and never edits source.
  Re-reading and appending keeps the stage's text and its `Slug:` intact,
  and running `slug`, `redact` and `sections` after the rewrite checks the
  final file (a failure line may hold a secret). A copy of the worktree was
  dropped: it lacks gitignored dependencies and build state (a red run for
  the wrong reason), a `git worktree add` writes to `.git`, and it costs a
  tree per bug. The implementer writing the test in that one case brings
  back a brief alternative only as a fallback: the test written blind to the
  fix stays the rule wherever the runner allows. `trail.sh sections` checks
  required parts only, so the extra section passes. The path checks stop an
  LLM-written section from deleting outside the bug dir. The implementer
  already reads `assessment.md` first in bug mode: no `step.sh` key needed.
- **Alternatives considered**: a scratch copy of the worktree (above); the
  assessor writing the section in a second file (one more trail file for
  `sections` and the shipper); a `tests/step` case for the stale test
  (`step.sh` never lists the bug dir).

## R10. A security bug's reproduction test

- **Decision** (the user's choice at the design gate): with TDD on, a bug
  whose risk area names security never ships a reproduction test. The
  assessor writes none into the bug dir and no `## Reproduction test`
  section, and reports `Repro test: none — security bug: test withheld`
  (it still reproduces as today, a scratch test under the system temp dir
  included). Phase 2 then finds no section and moves nothing. As a
  mechanical check, `step.sh`'s `assess_reasons` adds the reason `repro
  test on a security bug` when the report's `Risk area` names security and
  its `Repro test:` names a path; `/fix`'s security rules recommend a
  re-assess there, which deletes the test (R9).
- **Rationale**: today the scratch test is dropped after phase 1 and the
  shipper leaves the reproduction steps out of a security bug's PR body; a
  shipped test would publish a working exploit in an open PR before the fix
  is released. A reason, not a reformat: a reformat rewrites only the
  report, so the file would stay and phase 2 would move it in. The assess
  gate is already hard for a security bug, so the reason adds no gate.
- **Alternatives considered**: the user choosing at the security gate to
  ship or withhold the test (the review's recommendation, not picked); a
  `security bug:` key on the implementer's spawn so it withholds the test
  in phase 2 (more plumbing for a test that should never reach the bug
  dir).

## R11. Red tests against the implementer's rules 1-3

- **Decision**: the implementer part of `tdd.md` and the prompt's TDD
  paragraph say: while a new test is red on purpose, the check run after
  its task group leaves it out (narrowed or deselected the way the
  conventions allow) and rule 2's "fix what fails" does not apply to it; a
  test task is ticked when its test is green, together with its
  implementation task; a test still red after its code is written is a
  `Design problems:` line, never a weakened test (rule 3).
- **Rationale**: without it, rules 1-3 make the implementer fix or skip its
  own red test, or leave test tasks unticked.

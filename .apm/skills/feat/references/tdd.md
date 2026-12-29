# TDD rules

Rules for writing each new test before its code. Read *All agents*, your
own part and the parts it names, nothing else. The spawn's `tdd command:` is the working suite for the loop;
the shipper still runs the full checks the project's conventions name.

## All agents

- The cycle: red, green, refactor. Write the test, run it and see it fail
  (red), write the least code that makes it pass (green), then clean up
  with every check still green (refactor).
- Write a test from the behaviour the spec states (in `/fix`, from the
  assessment's symptom), never from the code you have or plan to write. A
  test fitted to its code passes whether the code is right or not.
- A red run fails for the expected reason: an assertion about the missing
  behaviour, or the missing symbol the task adds. A typo, a broken import,
  a missing fixture or a failure in another test is no red run: fix the
  test and run it again.
- Good tests:
  - assert on state and outcomes, not on which calls were made inside;
  - one concept per test, so a failure names one behaviour;
  - a name that reads as the behaviour it checks;
  - real implementations over fakes, fakes over stubs, stubs over mocks,
    where the real one is cheap; mock only at a slow or non-deterministic
    boundary;
  - arrange, act, assert, in that order;
  - DAMP over DRY: each test readable alone, even if that repeats setup.
- The project's conventions win over every rule here: where tests live,
  how they are named, how one test is run.

## Tasker

- In each user story's section, put each test task right before the
  implementation task it drives: test, its code, next test, its code. A
  test task is never `[P]` with any other task of the same package or
  module: in a compiled or type-checked language a package's tests build
  as one unit, so a test written early for another task's symbol stops
  every other test there from running red. This overrides the
  tasks template's "tests are optional" and its "all tests before code"
  order.
- A test of behaviour that already holds before the story's code, and that
  the story must not break (a case that must never happen, an existing
  refusal the change routes around), is a guard: `- [ ] T012 [US1] (guard)
  <the behaviour it pins> in <test file>`. Mark only a test that can build
  and run against the code as it stands before the story; one that needs a
  symbol, parameter or signature the story adds is an ordinary test task.
- Guard tasks come first in their story, before any test task that must run
  red, and drive no implementation task.
- A test task never comes after a code task that already builds what it
  checks: that test can only pass first. Guard tasks are the exception: an
  earlier story may have built the behaviour. When one implementation task
  would build several behaviours, split it so each behaviour's test comes
  right before its code; when it can't be split, put all its tests right
  before it.
- A task that changes existing behaviour (a rename, a removed or reworded
  flag, a new message) updates, in that same task, the existing tests,
  goldens and snapshots that assert the old behaviour. Never leave them to
  a later story or the polish phase: each story ends with its checks
  green.
- Each test task names the acceptance scenario it covers and the test file
  it writes.
- A story with no behaviour to test (docs, config, a pure refactor) gets no
  test task and one `Tests (tdd)` item: `US<n>: tests: none — <why>`. A
  pure refactor gets no guard task either.

## Implementer

- For each new test: write it; run it before the code, narrowed the way the
  conventions narrow tests (for example `go test -run '^TestTotal$'
  ./cart/...`), else with the whole `tdd command`; note what the run
  showed; write the code; run the test green; refactor with the checks
  green. Follow tasks.md's order, not `speckit-implement`'s "tests before
  code" phase.
- A red run that cannot build because another task's symbol is not written
  yet (a tasks.md listing all tests first, a fix adding several tests to
  one package) is not a red run and not `not run`: write that task's code
  first, or set the blocking test aside until its task, then run this test
  red. `not run` stays for an environment that cannot run tests.
- Report each new test once under `Red runs (tdd):`, in one of four forms:
  - `<test> → red: <the failure seen>`: it failed for the expected reason;
  - `<test> → red: passed first (<why>)`: it passed before the code
    existed (say why: the behaviour already held, the assertion is weak…);
  - `<test> → red: not run (<why>)`: neither the narrowed run nor the
    command could run it (a service not up, no runner on this machine);
  - `<test> → guard (<what already held>)`: a guard that holds.
  Each `not run` item becomes a Not verified item at the gate; `passed
  first` and `guard` items are only counted.
- Guards. "Before the story's code" means before the story's first
  implementation task; setup and foundational tasks do not count.
  - Run the guard tasks first. A guard task is ticked when its test passes.
  - Only a test task marked `(guard)`, whose first run was before the
    story's code and passed, is reported `guard`. First run after that code,
    or no mark (every `/fix` test, a review fix's test, a test you add
    beyond the tasks): `passed first`.
  - Never add, move or remove a `(guard)` mark in tasks.md, unless the
    user's `changed` instructions at a gate say the mark is wrong.
  - A guard that fails on a mistake in the test itself: fix it and run it
    again. When the behaviour does not hold, report `red: <the failure seen>`
    and, under `Design problems:`, `- blocks: guard failed: <test> —
    <behaviour that did not hold>`, one item per failed guard. Leave the test as written and its task
    unticked, write no code only to make it pass, and finish the other tasks.
  - A marked test that can't build or run without something the story adds
    is not a failed guard: run it once that exists; when it passes, `red:
    passed first (needs <symbol>)`. When the behaviour does not hold, it is a
    failed guard like any other.
  - Run again after a `changed` answer on a failed guard: apply the user's
    decision to the test and its task line, removing the `(guard)` mark when
    the user says the mark is wrong.
- `<test>` is `<project-relative file>::<test name as the runner prints
  it>`, the file alone when the runner has no test names. Example:
  `tests/test_cart.py::test_total_skips_removed_items → red: AssertionError: 30 != 20`.
- A test red on purpose, before its code exists: the check run after its
  task group leaves it out (narrowed or deselected the way the conventions
  allow), and "fix what fails" does not apply to it. Tick a test task when
  its test is green, together with its implementation task. A test still
  red after its code is written is a `blocks:` item of `Design problems:`
  (bug mode: its one unlabelled line), never a weakened test.
- Red on purpose covers only a new test written in this story, before
  its implementation task, and never a guard. An existing test, golden or snapshot your
  change breaks is not: fixing it is part of the task that broke it, and
  "fix what fails" applies, even when tasks.md lists that update in a
  later task. Bring it to the behaviour as it stands after your task and
  leave the later task to its owner. One you can't update without that
  later task's behaviour is a `blocks:` item of `Design problems:`.
- Review fixes: the same for each test a fix adds. A test for code already
  written usually passes first; report it as `passed first` and say so.
- Bug mode, before `speckit-bug-fix`:
  - `security bug: yes` in your spawn block: a reproduction test of a
    security bug never reaches the project's tests or the trail, whatever
    the assess gate's answer was. Move nothing; when `assessment.md` has a
    `## Reproduction test` section anyway, delete its bug-dir copy
    (*Deleting a reproduction test* below), then go on as with no section.
  - Otherwise, `assessment.md` has a `## Reproduction test` section: write
    that test where the conventions put tests of that module, then delete
    the bug-dir copy (*Deleting a reproduction test* below).
  - Run the moved test red on the unfixed code, then apply the fix. Its
    new path goes under `Files changed`, its red run under `Red runs (tdd)`.
  - A test you can't place by the conventions: a `Design problems:` line,
    the copy left where it is.
  - No section (none written, a security bug's test withheld, a runner
    that can't run it from the bug dir): write the tests the fix adds
    first, from the assessment's symptom, and run them red like any new
    test. Several tests in one package: write and run them one at a time,
    and after each red run set that test aside (moved out of the package
    or excluded the way the conventions allow) so its missing symbol does
    not block the next one's build. Apply the fix only after every red
    run, then restore them all and run them green.

## Deleting a reproduction test

The bug implementer and the bug assessor delete a reproduction test from
the bug dir only this way, the one copy of this check. Use one plain `rm -f
'<path>'` call, and only when all of these hold:

- its resolved path (`realpath`, or `pwd -P` from its directory) is a
  regular file strictly under the bug dir you were given (your prompt's,
  never the section's text);
- it is none of the trail's files: `feat-state.md`, `assessment*.md`,
  `test*.md`, `fix*.md`, or anything under `reports/`;
- it equals the path the `## Reproduction test` section names.

Otherwise delete nothing and name the refused path: the implementer on a
`Design problems:` line, the assessor as an `Assumptions:` item (`<path> →
left in place — why: <the condition that failed>`).

## Bug assessor

Assess mode only.

- Re-assess (an `assessment.md` exists) or an `invalid` verdict: before
  `rotate '<bug dir>' assessment`, delete the test the existing
  `assessment.md`'s `## Reproduction test` section names (*Deleting a
  reproduction test* above). An `invalid` verdict writes no new test.
- An `invalid` verdict, or a stop before a test is written (no assessment,
  a slug mismatch, `needs approval`): `Repro test: none — <the verdict or
  the stop's reason>`.
- Decide the risk area first. A risk area naming security: write no test
  into the bug dir and no section, and report `Repro test: none — security
  bug: test withheld`. Reproduce as you do today (a scratch test under the
  system temp dir included); the test would be a working exploit in an
  open PR.
- Otherwise, after the stage wrote `assessment.md` and before the `slug`,
  `redact` and `sections` calls: write the reproduction test into the bug
  dir with Write, and run it red there, in place, with the runner given its
  path. Never edit source and never copy the worktree to run it.
  - The runner can't run it from the bug dir (it needs the test beside its
    package): `Repro test: none — runner needs the test beside its
    package`, no file left.
  - No test can reach the bug, or it can't be run red: `Repro test: none —
    <why>`, no file left.
  - A red test: Read the assessment just written, then Write it again with
    the stage's text copied unchanged from that Read and a `## Reproduction
    test` section appended at its end (the test's path, the command run,
    the failure line); no `rotate`. Report `Repro test: <absolute path> →
    red: <the failure seen>` and list the test on `Wrote:`.

## Code reviewer

Lens 7a only.

- Read every implementer report in `<feature dir>/reports/` (`6-*.md`,
  `7-fixes*.md`; in `/fix`, `2-fix*.md`, `4-fixes*.md`) for its `Red runs
  (tdd):` items. Read `<feature dir>/tasks.md` too, for the `(guard)` marks
  (`/fix` has none).
- Match each new test in the diff to an item by `<test>`: `<project-relative
  file>::<test name as the runner prints it>`, the file alone when the
  runner has no test names.
- In `Standards (7a)`, never in `Bugs (7a)`, with `standard: tdd rules`:
  - a new behaviour in the diff with no test: `hard`, rec `apply`;
  - a `guard` item marked in `tasks.md` and pinning a real behaviour of the
    spec: no finding; any other `guard` item is treated as `passed first`;
  - a `passed first` test, or a new test with no red run in any report:
    `judgement: weak test`, or `judgement: no red run reported`, with
    `<test>` in the finding's title; rec `apply` when a stronger assertion
    is clear (the fix names it), else `skip (<why>)`, never `user`; the test
    is kept.

(Adapted from addyosmani/agent-skills' test-driven-development, MIT.)

---
title: Writing tests first
weight: 45
---

# Writing tests first

**For**: anyone who wants runs to write each new test before its code and show it failing first. It answers how to turn TDD on, what it changes and what it costs.

Runs already write tests, but a test written after its code can be fitted
to that code and pass whether the code is right or not. With TDD on, the
agents write each new test from the spec (or the bug's symptom) before its
code, run it and report what the failing run showed, then make it pass.
The rules they follow ship with logistics
([`tdd.md`](https://github.com/pdemagny/logistics/blob/main/.apm/skills/feat/references/tdd.md)),
each agent reading only its part. A project turns them on with a `tdd:`
block in `.logistics.yml`, beside `tracker:` and `gates:` or alone:

```yaml
tdd:
  enabled: on                  # off keeps the command for later
  command: mise run test-fast  # the working suite the agents fall back to
```

`command` is the suite the agents run while they work, the fast one when
the project has one. It is not the ship gate: the shipper still runs the
full checks your conventions name. A test is run narrowed the way your
conventions narrow tests (`go test -run '^TestX$' ./pkg/...`, say); the
agents fall back to `command` when there is no such way.

## On or off

Off is the default: no `tdd:` block, or `enabled: off` in any case. `command`
is then ignored, and `/feat` and `/fix` run exactly as before: no agent
reads the rules, no spawn changes.

Setup stops the run before its first phase in three cases:

| `.logistics.yml` | Setup says |
| --- | --- |
| `enabled: on` with no `command` | `tdd.enabled is on and tdd.command is missing` |
| a `tdd:` block with no `enabled` (writing a command never turns TDD on by itself) | `tdd needs enabled: on or off` |
| `enabled: on` and `command`'s first word isn't a command on this machine | `tdd is on and <command> isn't found` |

## What setup checks, and what it doesn't

Setup never runs `command`. It checks only that its first word resolves
(`command -v`), skipping leading `VAR=value` words, so `CI=1 pytest -q`
checks `pytest`. A relative path is resolved from the checkout's top level.
That check is thin:

- `mise run test` proves mise is installed, not that the `test` task
  exists; a wrong task name shows up on the first red run.
- A quoted value with a space, such as `PYTEST_ADDOPTS="-x -q" pytest`, is
  split on its space: the check looks up `-q"` and stops with a misleading
  `isn't found`.
- `cd sub && npm test` checks only `cd`, which always resolves.

For either of the last two, put the environment settings or the `cd` in a
script or a task runner entry, and name that as the command.

## What it changes

When on:
- `/feat` phase 5: in each user story, each test task comes right before
  the implementation task it drives (test, its code, next test), and test
  tasks of one package are not marked parallel. In a compiled language a
  package's tests build together, so writing them all first would stop
  each from failing for its own reason. A test never comes after code
  that already does what it checks, since it could only pass first. The
  one exception is a guard: a test of something that already works and
  must keep working (a case that must never happen, a refusal the change
  goes around). It is marked `(guard)` in the tasks before any code, and
  written first in its story, even when an earlier story built that
  behaviour. A test that needs something the story adds is not a guard. A
  task that changes existing behaviour (a rename, a removed flag) updates
  the existing tests and goldens it breaks in that same task, so each
  story ends with its checks green. A story with nothing to test
  (docs, config, a pure refactor) gets none and is shown at the gate as
  `US<n>: tests: none — <why>`; that never stops the run.
- `/feat` phase 6: each new test is reported in one of four forms:
  - `red: <the failure it saw>`: it failed before the code, as expected;
  - `red: passed first (<why>)`: it passed before the code existed;
  - `red: not run (<why>)`: it could not be run;
  - `guard (<what already held>)`: a test marked `(guard)` that passed
    before the story's code. A marked test first run after that code, or
    unmarked, is `passed first`.

  Only `not run` tests are Not verified items at the gate after the
  story; guards and `passed first` tests are only counted, and none of the
  three stops the run on its own. A guard that does not hold, meaning the
  behaviour it was to protect is not there, is a `blocks:` line of the
  report (`blocks: guard failed: <test> — <behaviour>`) and does stop the
  run: either the mark or the plan is wrong, and you are asked what to
  change. Approving
  with that test still failing makes later checks fail (the next stories,
  the review fixes, the ship).

  A red run can't be repeated once the code exists, so `not run` items stay
  at the gates: the PR's Not verified section leaves them out, and its
  summary gets one line with the three counts, such as `Test first: 0 red
  runs not run, 2 tests passed first, 9 guards.` (no line when all three
  are 0). A test is named `<file>::<test name>`. When a test can't build
  because another task's code isn't written yet (an older tasks.md
  listing all tests first), the implementer writes that code or sets the
  blocking test aside, then runs the test red; `not run` is only for an
  environment that can't run tests (a service not up, no runner).
- `/feat` phase 7: the correctness and spec reviewer checks that each new
  behaviour has a test and each new test has a red run, and that each
  guard is marked and protects real behaviour. A test that passed first,
  or has no red run, is strengthened or kept, never turned into a question
  for you; the PR's code review section lists the kept ones with the
  reason. Review fixes report the red run of any test they add; nothing is
  marked there, so such a test that passes first shows as `passed first`.
- `/fix` phase 1: the assessor writes the reproduction test into the bug
  dir, runs it red there on the unfixed code, and names it in
  `assessment.md`; the gate shows `Repro test: <path> → red: <failure>`,
  or `Repro test: none — <why>` when no test can reach the bug.
- `/fix` phase 2: the implementer moves that test to where your
  conventions put tests of that module (no copy left in the bug dir), runs
  it red again on the unfixed code, then applies the fix. The test ships
  in the PR.
- `/fix` phase 4: as `/feat` phase 7. Nothing is marked `(guard)` in
  `/fix`, so a test that passes first shows as `passed first`.
- A security bug's reproduction test never ships: it would be a working
  exploit in an open PR. The assessor reproduces the bug as before and
  reports `Repro test: none — security bug: test withheld`. If one is
  kept anyway, the phase 2 implementer moves nothing and deletes it from
  the bug dir.

What never changes: the shipper's full checks, the gates (no new one),
`/tiny`, `/brief` and moving a run onto a new main. The specifier, planner,
tester and shipper never get the rules.

## What it costs

The rules file is read by four agents: the tasker, each implementer, the
bug assessor and the reviewer holding lens 7a. Each new test costs one
extra run before its code. Off, none of this happens.

## Turning it on

Commit and push the block: setup reads it from `origin/<default>`, shows
`TDD on: <command> (from origin/<default>:.logistics.yml)`, and the run
keeps it to its end, `resume` included (an edit takes effect on the next
run).

The rules file ships with logistics, beside the scripts. If it is missing,
the run stops with `tdd is on and the TDD rules are missing`: the install
is incomplete, so reinstall or update logistics.

The rules are adapted from Addy Osmani's `test-driven-development`
([addyosmani/agent-skills](https://github.com/addyosmani/agent-skills), MIT).

# Quickstart: validating guard tests

Run from the repository root.

## Offline checks

```bash
mise run test:step
mise run lint
mise run test:apm
```

Expected: `step: all cases pass`, and no lint or install error. The cases are
listed in [contracts/step.md](contracts/step.md).

## With no `tdd:` block, nothing changes (SC-005)

```bash
git diff --stat main -- tests/step/expected
```

Expected: only `tdd-*` files are listed.

## No question is left for a passed-first test (SC-001)

Read the *Code reviewer* part of `.apm/skills/feat/references/tdd.md`.
Expected: no `user` recommendation for a `passed first` test or a test with
no red run.

## The same four forms everywhere (FR-020)

```bash
grep -rln 'passed first' .apm docs
```

Read each file listed against [data-model.md](data-model.md). Expected: every
description of the report forms names all four, none says that a passed-first
test is a Not verified item, and none calls it a question for the user.

## On a real run

Not needed to merge; worth doing on the next `/feat` run of a project with
TDD on, for a story that must keep an existing behaviour:

1. After phase 5, `tasks.md` has a `(guard)` task first in that story.
2. After phase 6, the story's report has a `→ guard (…)` item, the state
   file's Log has `not verified: none` (or only real items) and a `test
   first:` sub-line.
3. The code review does not ask about that test.
4. The PR has one `Test first:` line with three counts.

# Contract: prompts and docs

`tdd.md` holds the rules. The agents keep a short pointer plus what their
report format needs. Wording below is what each text must say; keep it at
least this short.

## `references/tdd.md`

### Tasker

- New rule: a test task whose test checks behaviour that already holds before
  the story's code, and that the story must not break (a case that must never
  happen, an existing refusal the change routes around), is a guard:
  `- [ ] T012 [US1] (guard) <the behaviour it pins> in <test file>`. Mark
  only a test that can build and run against the code as it stands before
  the story; one that needs a symbol, parameter or signature the story adds
  is an ordinary test task. (FR-001)
- Guard tasks come first in their story, before any test task that must run
  red, and drive no implementation task. (FR-002)
- The "never after a code task that already builds what it checks" rule names
  its exception: guard tasks, since an earlier story may have built the
  behaviour. (FR-003)
- A pure refactor gets no guard task and keeps `tests: none — <why>`.
  (FR-004)

### Implementer

- "one of three forms" becomes four, with `<test> → guard (<what already
  held>)`. (FR-005)
- "Before the story's code" is before the story's first implementation task;
  setup and foundational tasks do not count. (FR-006)
- Never add, move or remove a `(guard)` mark in tasks.md, unless the user's
  `changed` instructions at a gate say the mark is wrong. (FR-022)
- Only a test task marked `(guard)`, whose first run was before the story's
  code and passed, is reported `guard`. First run after that code, or no
  mark (every `/fix` test, a review fix's test, a test you add beyond the
  tasks): `passed first`. (FR-006)
- Run the guard tasks first. A guard task is ticked when its test passes.
  (FR-002)
- A guard that fails: a mistake in the test itself is fixed and the test run
  again. (FR-007) When the behaviour does not hold, report `red: <the failure
  seen>` and, on the one `Design problems:` line, `guard failed: <test> —
  <behaviour that did not hold>`, one entry per failed guard, joined by `; `,
  before any other problem. (FR-008) Leave the test as written and its task
  unticked, write no code only to make it pass, and finish the other tasks.
- A marked test that can't build or run without something the story adds is
  not a failed guard: run it once that exists; when it passes, `red: passed
  first (needs <symbol>)`. When the behaviour does not hold, it is a failed
  guard like any other. (FR-021)
- Run again after a `changed` answer on a failed guard: apply the user's
  decision to the test and its task line, removing the `(guard)` mark when
  the user says the mark is wrong. (FR-024)
- The sentence on Not verified: each `not run` item becomes a Not verified
  item at the gate; `passed first` and `guard` items are only counted. (FR-010)
- The "red on purpose" rules do not cover a guard.

### Code reviewer

- Read `<feature dir>/tasks.md` too, for the `(guard)` marks (`/fix` has
  none).
- In `Standards (7a)`, `standard: tdd rules`, never in `Bugs (7a)`:
  - a new behaviour with no test: unchanged (`hard`, `apply`);
  - a `guard` item marked in `tasks.md` and pinning a real behaviour of the
    spec: no finding; else treat it as `passed first`; (FR-012)
  - a `passed first` test, or a new test with no red run in any report:
    `judgement: weak test`, or `judgement: no red run reported`, then
    `<test>` in the finding's title; rec `apply` when a stronger assertion is
    clear (the fix names it), else `skip (<why>)`, never `user`; the test is
    kept. (FR-013)

No `user` recommendation is left in this part.

## Agents

| File | Change |
|---|---|
| `feat-tasker.agent.md`, TDD paragraph | a `(guard)` task comes first in its story and is the one test task allowed after the code it checks |
| `feat-implementer.agent.md`, TDD paragraph | a marked `(guard)` test that holds is reported `guard`; one that does not is `red:` plus `guard failed:` on `Design problems:`; never set or change a mark yourself |
| the same, digest | the `Red runs (tdd)` items: only the `not run` ones (research R7) |
| the same, field rules | `passed first` and `guard` items are only counted; `guard` only in story mode |
| the same, format block | `- <test> → red: <the failure seen> \| red: passed first (<why>) \| red: not run (<why>) \| guard (<what already held>)`; `Design problems:` shows `guard failed: <test> — <behaviour that did not hold>` as an alternative |
| `feat-code-reviewer.agent.md`, 7a | the parenthesis: a new behaviour with no test, a new test that passed first or has no red run, never `user` for the last two; the guards' marks |
| `feat-shipper.agent.md` | the `test-first:` key counts the red runs not run, the tests that passed first and the guards; still one line, as given, no list under it |

The six **Last step** paragraphs stay identical (lint).

## `/feat`'s SKILL.md, phase 6

In the sentence that lists the hard reasons: a failed guard (`US<n>: guard
failed`) gates at once, failing checks included. Show each `guard failed:`
entry. Either the mark or the plan is wrong: recommend `changed` (the story
runs again, and its implementer applies the user's decision to the test and
its mark), or `back to 5` or `back to 3` to redo the tasks or the plan. Say
that `approved` keeps the story as built, and that a guard still failing then
fails the checks of the next stories, the review fixes and the ship.
(FR-023, FR-024)

`/fix`'s SKILL.md: no change (a `/fix` report can't hold a guard).

## Docs

| Page | Must say |
|---|---|
| `use/configure/write-tests-first.md` | phase 5: a guard is a test of something that already works and must keep working; it is marked before the code and written first. Phase 6: the four forms; only `not run` tests are Not verified items; a guard that does not hold stops the run and asks you what to change; approving with the test still failing makes later checks fail. Phase 7: a test that passed first is strengthened or kept, never a question; the PR lists the kept ones with the reason. The PR's one `Test first:` line with the three counts (example from the spec), absent when all are 0. In `/fix` and review fixes nothing is marked, so such tests show as `passed first`. No `step.sh` detail |
| `develop/workflow/feat-phases.md` | the phase 6 TDD paragraph: the mark, the four forms, who may use `guard`, the failed guard before the retry, the counts kept in the Log and handed over in `test-first:`, lens 7a's `apply` or `skip` |
| `develop/workflow/fix.md` | the TDD paragraph: no guard in `/fix`; a test that passes first is `passed first`, counted, and never a question at the code review |
| `develop/workflow/_index.md` | `feat.6`'s always-hard column and the phase 6 gate cell gain the failed guard; the TDD paragraph: only `not run` red runs show as Not verified items |
| `develop/workflow/state-file.md` | the count sub-line and what it is for |

Pages follow `docs/develop/contributing/writing-docs.md`; no page is added,
so no table changes.

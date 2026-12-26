# Research: guard tests

No unknown was left in the technical context. These are the design decisions
the spec leaves open, checked against the code.

## R1. Where the passed-first and guard counts live

**Decision**: one sub-line of the implementer's who-line, after its Not
verified items and before its `wrote:` lines, written when at least one
count is not 0:

```text
- [x] 6 US1 — not verified: none
    - test first: passed first 2, guard 9
```

**Rationale**: the shipper's counts must be read back from the Log (FR-016)
and `wrote:` is already a sub-line there that is not a Not verified item. A
Not verified item always has the form `<task> → <check> → <why>`, so it can
never be mistaken for this line when the whole line is matched.

**Alternatives considered**: reading the reports again at ship time (reports
can be replaced by a retry, and the brief fixes the Log as the source); text
on the who-line itself (`— not verified: none` is matched as a whole in
several places).

## R2. One reader for both the new sub-line and the old count line

**Decision**: `who_items` recognises both, leaves them out of `NV` and sets
two counts. Its three callers (the shipper's lists, the `/fix` tester's list,
phase 6's total of Not verified items) then need no pattern of their own.

**Rationale**: today two callers filter the old line and the third counts it.
FR-010 says passed-first tests are never counted as Not verified, so a run
that crosses the upgrade should not count the old line in its phase 6 total
either.

**Alternatives considered**: adding the new pattern to each caller (three
copies of one rule).

## R3. What makes a `guard` item malformed

**Decision**: the item is `<test> → guard (<why>)`, the why not empty. These
ask for a reformat too:

- `<test> → red: guard` and `<test> → red: guard (<why>)`: the other two
  special results come after `red:`, so this is the likely slip, and it
  would otherwise be read as a failure text;
- an item that matches both the `red:` and the `guard` form, whose meaning
  can't be told;
- any `guard` item when the report's mode is not `story`, with the reason `a
  guard item outside a story report (write red: passed first)`, so the
  reformat knows what to write.

**Rationale**: a reformat costs one short spawn; a miscounted guard hides a
weak test.

## R4. How a failed guard is recognised

**Decision**: with TDD on, `guard failed:` anywhere in the `Design problems:`
value.

**Rationale**: the field is one line that may hold several entries in any
order. Matching the bare words fails on the safe side: a false match stops
for the user, a missed one would retry and hide the problem. With TDD off
nothing changes (FR-018).

## R5. The gate's reasons

**Decision**: `US<n>: guard failed`, in place of `US<n>: design problem`.
With failing checks, a second reason: `US<n>: checks fail: <commands>` when
the retry was not used, today's `checks fail after retry` when it was. No
retry line is logged.

**Rationale**: `approved` at this gate accepts the story as it is, so the
user must see that checks fail as well.

## R6. What the implementer does after a failed guard

**Decision**: it leaves the test as written and the guard task unticked,
finishes the story's other tasks, and never adds code only to make the guard
pass. A check that fails on that test is reported as a plain failure.

**Rationale**: the user decides at the end of the story, on complete work.
Stopping in the middle of the story would leave a tree that is harder to
judge, and there is no way to ask during a story.

A story approved with its guard still failing keeps a red test in the tree.
Known red covers only failures of the base commit, so every later check run
fails on it. The gate therefore recommends `changed` and says what `approved`
leads to; on `changed` the story's next implementer applies the user's
decision to the test and its mark.

## R7. The implementer's digest

**Decision**: of the red-run items, only the `not run` ones are handed back
to the coordinator; `passed first` and `guard` items stay in the report file.

**Rationale**: the digest feeds the gate's Not verified list, which no longer
holds them. The coordinator keeps its context for the whole run, and runs
with dozens of guards are common.

## R8. Lens 7a's findings stay under Standards

**Decision**: the passed-first and no-red-run findings stay in `Standards
(7a)` with `standard: tdd rules`, never in `Bugs (7a)`.

**Rationale**: `step.sh` turns a high-confidence bug the reviewer would skip
into a question for the user. Under Standards, `skip (<why>)` stays a skip,
and the PR's code review section already prints a skipped finding's title and
why. The title therefore holds the `<test>`.

## R9. A report with no `Not verified:` line

**Decision**: unchanged. Its who-line is `Not verified line missing`, its
gate is hard, and no count is logged for it.

**Rationale**: the report is broken and the user is told; the `not run` items
of such a report are not logged either today.

## R10. Who may change a mark

**Decision**: the tasker sets it; the implementer never touches it, except to
carry out the user's `changed` answer. This is a rule of `tdd.md`, not a
check in `step.sh`.

**Rationale**: the mark is worth something because the agent that writes the
test did not set it, and that agent already edits `tasks.md` to tick tasks.

## R11. A marked test that can't run before the story's code

**Decision**: the tasker marks only tests that can run against the code as it
stands before the story. If one slips through, it runs once the missing
symbol exists and is `passed first (needs <symbol>)`, not a failed guard.

**Rationale**: a build failure says nothing about the behaviour, so stopping
the run on it would ask the user a question with no content. `passed first`
is the honest result: the run came after some of the story's code.

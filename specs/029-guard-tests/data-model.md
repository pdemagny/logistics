# Data model: guard tests

Everything below exists only when the state file has a `- TDD:` field.

## Guard mark (tasks.md, written by the tasker)

```text
- [ ] T012 [US1] (guard) <the behaviour it pins> in <test file>
```

`(guard)` comes right after the `[US<n>]` marker. Set by the
tasker only, on a test that can run against the code as it stands before the
story; the implementer changes a mark only when the user's `changed` answer
says it is wrong. Guard tasks come before any test task of the story that must
run red. Ticked when the test passes; left unticked when it shows the behaviour
does not hold.

## Red-run item (implementer's report, `Red runs (tdd):`)

| Form | Who may use it | Not verified item | Counted as |
|---|---|---|---|
| `<test> → red: <the failure seen>` | every implementer mode with red runs | no | — |
| `<test> → red: passed first (<why>)` | every implementer mode with red runs | no (was one counted item) | passed first |
| `<test> → red: not run (<why>)` | every implementer mode with red runs | yes, one each, as today | not run |
| `<test> → guard (<what already held>)` | story mode only, a test marked in `tasks.md`, first run before the story's code | no | guard |

The story's code starts at its first implementation task: setup and
foundational tasks, which the first story's implementer also does, come
before it.

A marked test ends in one of four ways:

- passes, first run before the story's code: `guard`;
- passes, first run after the story's code: `passed first`;
- can't build without something the story adds, passes once that exists:
  `passed first (needs <symbol>)`;
- shows the behaviour does not hold: `red: <the failure seen>` and a guard
  failure.

## Guard failure (implementer's report, `Design problems:`)

```text
Design problems: guard failed: <test> — <behaviour that did not hold>[; guard failed: …][; <another problem>]
```

One line. It holds every failed guard of the story, then any other design
problem.

## Count sub-line (state file's Log)

```text
    - test first: passed first <p>, guard <g>
```

- Under the who-line of a story, of `/feat`'s review fixes, of `/fix`'s
  implementer or of its review fixes.
- Written when `<p>` + `<g>` is more than 0; both numbers always present.
- `<g>` is always 0 outside a story.
- Never a Not verified item.

The old line, still read and never written:

```text
    - n/a → red runs → <n> test(s) passed first (<any text>)
```

It counts `<n>` passed first and 0 guards.

## Test-first counts (the shipper's `test-first:` key)

Summed over the latest who-line of each story and of the review fixes
(`/fix`: since the latest `back to`):

- not run: the `n/a → red run of <test> → not run (…)` items;
- passed first and guard: the count sub-lines and the old lines.

```text
test-first: <n> red run(s) not run, <p> test(s) passed first, <g> guard(s)
```

Each noun is singular for 1. The key is absent when all three are 0.

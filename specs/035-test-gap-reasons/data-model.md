# Data model: gaps, items and accepted gaps

Everything is rebuilt from the state file's Log at each call; the one other
store is the private file of a security bug's approved commands.

## Not verified item

A line an implementer reported as Not verified, read by `not_verified_lists`.

- **Source**: the latest list of each `/fix` implementer line (`2`, `4` and `5
  implementer`) since the latest `- [x] back to 1 ` or `- [x] back to 2 `, up
  to a Log index when one is given. The red-run items stay out, as today.
- **Text**: the whole line, `n/a → <check> → <why>`. "The same item" always
  compares whole lines. The check part alone is only what `unaccounted items:
  <checks>` names, as today.
- **Number**: its 1-based position in that list, an identical item once. It
  holds for one test: the list of test `i` is the one read up to its gate line.
- **Answer** (tester): `<n>. <check> → pass | fail | missing (<why>)`.
- **Unaccounted**: a number of the list with no answer line.

| Answered | Drops the lists? | Drops the accepted gaps? | Drops the commands approved at `3 Test`? |
|---|---|---|---|
| back to 1 | yes | yes | yes |
| back to 2 | yes | yes | no |
| back to 3, back to 4, back to 5 | no | no | no |
| automatic retry (`failed (retry 1 of 1)`) | no (the new fix's list replaces the old one) | yes | no |

## Gap

| Field | Value |
|---|---|
| kind | `can't run here`, `needs approval`, `regression` |
| item | the number of the given item it comes from, or none |
| text | the rest, control characters replaced by spaces; it names the check and what is missing, and for `needs approval` the command and its origin |
| symptom | its text starts `symptom not checked after the fix — ` (no item then); listed first |
| accepted | it matches an accepted gap (below) |

Rules from the report alone: `partial` has at least one, `verified` none; a
reproduction `skipped` or `not-run` needs a symptom gap; each item answered
`missing` needs a gap with its number. An identical gap counts once.

## Accepted gap

- **Created** by `ship with partial`: every gap the gate listed.
- **Read** by `accepted_gaps` from the `gap:` and `gap accepted:` sub-lines of
  the gates so answered, since the latest back to 1, back to 2 or retry line:
  kind, and text without its `item <n> — ` part.
- **Match** with a reported gap: same kind and same text. The item numbers are
  not compared and no earlier list is read.
- **Given** to each later tester as `<k>. <kind>: <text>`, with no item number.
- **Security bug**: none. The Log holds no text to rebuild them from, so each
  test's gaps are new and the user is asked again.

## Log lines

```markdown
- [x] 3 Test [soft] — partial: 1 gap (1 can't run here)
    - gap: can't run here: item 1 — a live run of the workflow, no token here
- [x] 3 Test [hard] — partial: 2 gaps (1 can't run here, 1 needs approval); needs approval: 1
    - gap: can't run here: symptom not checked after the fix — no device
    - gap: needs approval: the integration suite, once `docker compose up` runs
    - answer: ship with partial (user: "fine")
- [x] 3 Test [soft] — partial: 1 gap (1 needs approval)
    - gap accepted: needs approval: the integration suite, once `docker compose up` runs
- [x] 3 Test [hard] — partial: 2 gaps (2 needs approval); needs approval: 1
    - gap accepted: needs approval: the integration suite, once `docker compose up` runs
    - gap: needs approval: the browser suite, `make e2e`
- [x] 3 Test [hard] — failed check: item 2; verdict: partial
- [x] 3 Test — approved: docker compose up -d
```

The leading count is every gap; the count of each cause is the new ones.

On a security bug (its risk area names security, or is missing) one sub-line
replaces the gaps, and the approved commands are counted:

```markdown
    - gaps: 1 can't run here, 1 needs approval; items 1, 3 (security bug: text not logged)
- [x] 3 Test — approved: 1 (security bug: text not logged)
```

`items none` when no gap has a number; a kind with no gap is left out of the
counts. The item numbers are there so the shipper's list can leave those items
out. No `gaps:` line when the report has no gap.

`redact-notes` turns the text of `gap:` and `gap accepted:` sub-lines and of
`- [x] 3 Test — approved: ` lines into `(security bug: text removed)`.

## The private file

`reports/3-approved.in.md`, security bugs only: after the fixed first line,
one command approved at `3 Test` per line, all those approved since the latest
back to 1. It is written whole through `state.sh inputs`, the commands read
back plus the new ones, before its record line is logged. It is read only
when its number of lines is the `<n>` of the latest `approved: <n> (security
bug: …)` record since the latest back to 1; otherwise, or with no such record,
no command counts as approved at `3 Test`, with no error. `reports/` is git
ignored.

## Lists in the inputs files

| Spawn | List | Items |
|---|---|---|
| tester, and its reformat | `not verified items` | `<n>. <item>` |
| tester, and its reformat | `accepted gaps` (left out when none) | `<k>. <kind>: <text>` |
| tester | `approved commands` | the assessment's, then those approved at `3 Test` |
| phase 1 and 2 agents | `approved commands` | the assessment's only, as today |
| shipper | `not verified items` | the implementers' items no gap of the last test covers; no gap |

The last test's gaps are the sub-lines of the latest `3 Test` gate line. The
covered items are those behind a gap's number in that test's list, compared as
whole lines with the current list.

## Gates: tokens

`fix.3.cant-run-here[.<size>]=<v>`, then `fix.3.needs-approval[.<size>]=<v>`,
after `fix.3`'s size tokens and nowhere else.

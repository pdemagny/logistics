# Data model: design notes and blockers

## Design problem (a report item)

| Field | Value |
|---|---|
| label | `note` or `blocks` |
| text | everything after `<label>: `, one line, control characters replaced by spaces |
| failed guard | a `blocks` text starting `guard failed: ` |

Items exist in story reports (`6-US<n>*.md`) and review-fix reports
(`7-fixes*.md`; `/fix` `4-fixes*.md`). Two notes are the same note when their
texts are identical after cleaning.

## Source

| Boundary | Phase `<N>` | Source |
|---|---|---|
| `/feat` `6` | 6 | `US<n>`, from the report's key |
| `/feat` `7-fixes` | 7 | `review fixes` |
| `/fix` `4-fixes` | 4 | `review fixes` |

## Log lines

```markdown
- [x] 6 US1 — not verified: none
- [x] 6 notes — US1: 2
    - note: <text>
    - note: <text>
- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh
…
- [x] 6 Implement [hard] — US1: design problem
    - note shown: <text>
    - answer: changed (user: "…")
```

- **Notes entry** `- [x] <N> notes — <source>: <n>`: a report that went on
  (soft pass or automatic retry). It holds the report's distinct notes that
  the live list did not hold yet, `<n>` of them; no entry when there is none.
- **Shown note** `    - note shown: <text>`: under a hard gate line, after
  its `known red:` sub-line, one per live note; or under an overridden soft
  gate, before its `answer:`.
- **Security bug (`/fix`)**: `- [x] 4 notes — review fixes: <n> (security
  bug: text not logged)` with no sub-line; at a gate `    - notes shown: <n>
  (security bug: text not logged)`.
- **Redacted note (`/fix`)**: when a `1 Assess` boundary finds a security
  bug, the text of every earlier `    - note: ` and `    - note shown: ` line
  becomes `(security bug: text removed)`, in the commit of that decision
  (research.md, R12). The entry and its `<n>` stay.
- A blocker's text is never logged; its gate line holds the reason only.

A note's text always follows a fixed prefix on one line, so it can't start a
gate line, an `answer:` or a `decided:`.

## Live notes of a source

The notes a boundary counts, shows and applies `design-note` to. Walk the Log
in order with an empty list:

1. Under a notes entry of this phase and source, add each `note:` text not
   already in the list.
2. Empty the list at `    - answer: back to <M> …` with `<M>` ≤ the phase.
3. Empty the list at any other `    - answer: …` under a gate of this source:
   the nearest tagged line above is `6 Implement` or `6 <source>` (stories),
   `7 review fixes`, or `4 implementer`.

Then append the new report's notes not in the list. A retry has no answer
between the attempts, so the earlier notes stay; after `changed` only the new
report's count. A `move` gate's answer empties nothing.

## Notes that passed (the PR list)

Over the whole Log, for every source:

1. Collect the notes entries' items in order, with their source.
2. Keep the first item of each text.
3. Remove every text that has a `note shown:` line anywhere in the Log.

An `answer: back to <M>` drops nothing here: it discards no code, so a note
no gate showed stays listed whatever it follows. It empties only the live
list (above).

A count-only entry is one item with its count and no text; rules 2 and 3
don't apply to it. An entry with redacted `note:` lines is read as a
count-only one, its count being the number of those lines; a redacted
`note shown:` line is skipped.

## `design-note` cell

`feat.6.design-note=<v>` or `feat.6.design-note.<size>=<v>` in `- Gates:`;
`<v>` is `soft` or `hard`, `auto` writes nothing. Only `hard` has an effect.

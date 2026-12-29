# Contract: labels, decisions, output, record

`step.sh` and `state.sh`. Terms: [data-model.md](../data-model.md).

## Report field

Story and fix mode (required):

```
Design problems: none
```

or

```
Design problems:
- note: <what the plan got wrong> — <what was done> — <why>
- blocks: <what can't be done or decided> — <why>
- blocks: guard failed: <test> — <behaviour that did not hold>
```

Bug mode and rebase mode: `Design problems: none | <text>`, optional,
unlabelled, not read.

Refused (one `reformat` turn, then the `unparsable:` hard gate):

| Item or value | Why (fixed words, never the text) |
|---|---|
| text on the header line | `text after a list header` (existing) |
| an item that is not `note: <text>` or `blocks: <text>` | `a problem with neither note: nor blocks: (write blocks:)` |
| a `note:` item that holds `guard failed` anywhere, in any case (`note: T012 guard failed: …`, `note: Guard failed: …`) | `a failed guard as a note (write blocks:)` |

## Story boundary (`/feat` `6`)

`B` = blockers, `L` = live notes, `cell` = `feat.6.design-note` for the run's
size. Reasons in this order:

| Condition | Reason |
|---|---|
| `B`, TDD on, one starts `guard failed: ` | `US<n>: guard failed` (alone for all blockers) |
| `B` otherwise | `US<n>: design problem` |
| no `Not verified:` line | `US<n>: Not verified line missing` |
| else failing checks, retry used | `US<n>: checks fail after retry: <cmds>` |
| else failing checks, `B` | `US<n>: checks fail: <cmds>` |
| else failing checks | none: soft, retry 1 of 1 |
| else (checks pass) | known red, `US<n>: large`, `US<n>: gates: hard`, as today |
| `L`, `cell` hard, verdict not the retry | `US<n>: design-note: hard` |

The `story.sh:` reason and the report-check reasons are as today. Answers are
unchanged: `approved` ends the story as built and ticks nothing; `changed`
runs it again.

## Review-fix boundary (`/feat` `7-fixes`, `/fix` `4-fixes`)

- `B` → `design problem`, with or without failing checks, never a retry. On
  `/feat`, failing checks are then listed too (`checks fail: <cmds>`, or
  `checks fail after retry: <cmds>`).
- Notes add no reason, whatever `design-note` says.
- Every other rule and the answers are as today (`/fix` takes `approved`,
  `back to` and `stop`, no `changed`).

## Output lines

After `tasks:`, before `stories:` (rank 17), on soft and hard verdicts:

- `design notes: <n>`: the number of live notes, when above 0;
- `design problem: blocks: <text>`: one per blocker;
- `design problem: note: <text>`: one per live note.

`resume` on an unanswered gate prints the record's `design problem:` lines
with the reasons, when the record is that gate's. On a security bug the text
is printed (the decision record is in `reports/`, never committed).

## Log

| Verdict | Written |
|---|---|
| soft (pass, or automatic retry) | the notes entry, after the who-line and before the soft or retry line |
| hard | the gate line, `known red:`, then `note shown:` per live note (earlier ones too, also when this report did not parse) |
| an answer to an overridden soft gate of phase 6 or `7-fixes` | `note shown:` per live note of that gate's source, before the `answer:` line |

The source of an overridden `6 Implement` line is the story of the latest
`6 US<n> —` line above it.

At a `/fix` `1` boundary whose report parsed with a risk area that names
security or is missing, soft or hard, the commit first runs `state.sh
redact-notes`, before its own Log lines (research.md, R12).

## `state.sh redact-notes <state file>`

Replaces what follows `    - note: ` and `    - note shown: ` on the Log's
lines with `(security bug: text removed)`, in one write through the script's
temp file; prints nothing. Every other line is left as it is.

## `state.sh review-summary <state file> <phase>`

- The notes that passed follow the code review's decisions in the one
  `**Decided without asking**` group, in Log order:
  - ``- US1 — note: `<text>` ``, ``- review fixes — note: `<text>` ``: each
    backtick of the text printed as `'` and the text in one pair of
    backticks, so that nothing in it is live Markdown. Duplicates are found
    on the Log's text;
  - security bug, and an entry whose notes were redacted: `- review fixes — 2
    notes (security bug: text not published)`, or `1 note`.
- A note no gate showed is listed whatever `back to` follows it.
- The group is printed when it has a decision or a note.
- Code review skipped: `Code review was skipped.`, and when there are notes a
  blank line, then the group.
- Its reader of finding sub-lines skips `note:`, `note shown:` and `notes
  shown:` lines.
- Without notes in the Log the output is byte for byte today's.

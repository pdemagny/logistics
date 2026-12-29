# Contract: the assess boundary (`/fix` `1`)

`step.sh` and `state.sh`. Terms and Log lines:
[data-model.md](../data-model.md).

## Report fields

```
Remediations: <N>
Preferred remediation: none | <remediation> — why: <reason>
Alternatives: none | <one line each, "; "-separated>
Open questions:
- <question> — recommended: <answer, or none>
Assumptions:
- <choice> → <answer taken> — why: <reason>
```

`Preferred remediation:` and `Assumptions:` are required on every verdict
(`none` when empty). Refused, with one `reformat` turn then the
`unparsable:` gate:

| Value | Why (fixed words) |
|---|---|
| either field missing | the existing `no <Key>: line` |
| text on the `Assumptions:` header, items under `none` | existing |
| an assumption outside its form, or with a blank part | `an item outside its format` |
| `Preferred remediation:` with no reason, or a blank one | `a value outside its format` |
| `none — …` or `n/a — …`, in any case | `a reason beside none (write none alone)` |

## Reasons

In today's order; *cell* is the key's value for the proposed size.

| Condition | Reason | Lifted by |
|---|---|---|
| sections, slug, author, needs approval, security risk area, repro test on a security bug, issue to create, needs reproduction, several bugs, confidence, reproduction | as today | never |
| an open question | `open questions: <n>` | `question` cell soft |
| the same, cell hard | also `question: hard` | |
| questions with no recommended answer | `open questions with no recommended answer: <n>` | never |
| proposed size large | `proposed size large` | `size` cell soft |
| proposed size medium, cell hard | `proposed size medium` | |
| `size` cell hard, any size | `gates: hard` | |
| no remediation | `remediations: 0` | never |
| one or more, `Preferred remediation: none` | `no remediation recommended` | never |
| several, one recommended, `remediations` cell hard | `remediations: hard` | |
| a public behaviour change | `public behaviour change` | `behaviour-change` cell soft |
| the same, cell hard | also `behaviour-change: hard` | |
| an assumption, `assumptions` cell hard | `assumptions: hard` | |

No reason: soft, `Size` and title set, phase 2 entered, as today. Only a
`size` cell that lifted its reason adds `; gates: soft` to the soft line; a
`soft` on `question`, `behaviour-change`, `remediations` or `assumptions`
adds nothing to it.

## Output lines

Rank 17, in this order, each on one line:

| Line | Hard | Soft |
|---|---|---|
| `question: <item>` | each | each |
| `remediation: <value>` | always, `none` included | several remediations |
| `alternatives: <value>` | when not `none` | several remediations, when not `none` |
| `behaviour change: <what>` | when there is one | when there is one |
| `assumptions: <n>` | when above 0 | when above 0 |
| `assumption: <item>` | each | each |

A soft assessment with one remediation, no question, no behaviour change and
no assumption prints what it prints today. The text of a security bug is
printed (the decision record is never committed). `resume` at the unanswered
gate prints the record's lines again. None when the report did not parse.

## Answers

| Answer | Effect |
|---|---|
| `approved` (or `size <s>` alone) | data-model.md, Matching; then the Log lines, phase 2 |
| `approved`, a question with no recommended answer unanswered | `refused: question <n> has no recommended answer: answer it (question: <question> → <answer>)` |
| `approved`, `no remediation recommended`, no argument starting `remediation → ` | `refused: no remediation is recommended: name one (question: remediation → <which>)` |
| `approved`, the assessment does not parse | `refused: the assessment does not parse (<file, line, key>): answer back to 1 or stop` |
| `approved`, security risk area, no `security:` | refused, as today |
| `back to 1`, `stop` | as today |

A refusal logs nothing and leaves the gate open. `question: remediation →
<which>` also overrides a recommended remediation; it travels as a plain
answer.

## The implementer's spawns and their inputs file

- **Bug mode**: `approved commands`, then `answers`, as today, then
  `assumptions` when there is one. On every spawn of phase 2: first, retry,
  `back to 2`, `resume`, and after `back to 3` when the retry fix runs.
- **Fix mode, `/fix`'s review fixes**: `apply` and `failures` as today,
  then `answers` and `assumptions`, each only when it has an item. On every
  such spawn: from phase 4's soft verdict, its answered gate and `resume`.
- **Fix mode, `/fix`'s ship fixes**: `instructions` and `secret hits` as
  today, then the same two lists by the same rule. On every such spawn:
  `changed` at the ship gate, `back to 5` and `resume`.

`/feat`'s spawns are unchanged.

`security bug: yes|no` is printed on every bug-mode spawn, with TDD on or off
(today only with TDD on), at the place it has today.

With a security bug, all take the two lists from the private file. The call
ends in an error, with no spawn and only the usual `- [!] step:` line logged:

| File | Error |
|---|---|
| missing, unreadable or a symlink | `step: error: reports/1-answers.in.md is missing: the answers of a security bug are kept only there` |
| its `assumption: ` or `answer: ` lines are not as many as the Log line says, or a line after the first has neither prefix (`none` with both counts 0 aside) | `step: error: reports/1-answers.in.md does not match the state file's counts: the answers of a security bug are kept only there` |

Neither message quotes the file.

## `state.sh redact-notes <state file>`

Same trigger as today (a report whose risk area names security), before the
call's own Log lines. Besides `note:` and `note shown:`, it replaces with
`(security bug: text removed)`:

- what follows `- [x] 1 Assess — assumption: ` and `- [x] 1 Assess —
  answer: `;
- the words between `(user: "` and the final `")` of the `    - answer: `
  sub-lines of a tagged `1 Assess` line (`sub_lines`, so an overridden soft
  gate's too);
- what follows `    - override: hard — ` under a `1 Assess` line;
- whatever the gate, the words of every `    - answer: back to 1 (user: "…")`
  sub-line and what follows `- [x] back to 1 — ` on every such entry;
- the words in `- [x] 1 Assess — no issue (user: "…")`.

The rest of each line stays, so `gate_passed`, `has_sub` and `back_cut` read
it as before. Idempotent; prints nothing; any other line is untouched.

## `state.sh review-summary <state file> <phase>`

- An entry of phase 1 is printed ``- assessment — <kind>: `<text>` ``, the
  kind being one of the four; the text as a code span, each backtick a `'`,
  as for notes. Any other `note:` text prints as today.
- The "back to 1" rule, for the entries and for what a `1 Assess` gate
  showed: data-model.md, What the PR lists.
- Everything else, the skipped-review form included, is unchanged. Without a
  phase 1 entry the output is byte for byte today's.

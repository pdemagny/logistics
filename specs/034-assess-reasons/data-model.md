# Data model: assessment reasons and assumptions

Every text is one line, control characters replaced by spaces. Decisions:
[research.md](research.md).

## Report items (`1-assess*.md`)

| Item | Form | Parts |
|---|---|---|
| Open question | `<question> — recommended: <answer>` | question; recommended answer: what follows the last ` — recommended: `, absent when there is none, it is blank or it reads `none` |
| Assumption (a choice that changes what gets built or tested and that a reviewer could reasonably want otherwise) | `<choice> → <answer taken> — why: <reason>` | choice: what precedes the first ` → ` |
| Preferred remediation | `none` or `<remediation> — why: <reason>` | |
| Behaviour change | `no` or `yes (<what changes>)` | what changes |

Identical assumptions or questions count once.

## Entries: what was decided when the run goes on

| Kind | When | Text |
|---|---|---|
| `assumption` | each assumption | the item |
| `question` | each question with a recommended answer | `<question> → <answer> — why: the assessor's recommendation` |
| `remediation` | more than one remediation, one recommended | the `Preferred remediation:` value |
| `behaviour change` | a public behaviour change | what changes |

In that order. An entry's text in the Log is `<kind>: <text>`.

## Log lines

A run that goes on:

```markdown
- [x] 1 notes — assessment: 3
    - note: assumption: <choice> → <answer> — why: <reason>
    - note: question: <question> → <answer> — why: the assessor's recommendation
    - note: remediation: <remediation> — why: <reason>
- [x] 1 Assess [soft] — gate: …; performance bug no; assumptions: 1
```

No entry, no `notes` line; no assumption, no `; assumptions: <n>` segment.
That segment goes before `; gates: soft`, which only `size` adds (research.md
R4).

A gate, then "ok" with one correction:

```markdown
- [x] 1 Assess [hard] — open questions: 1
    - note shown: assumption: <choice 1> → … — why: …
    - note shown: assumption: <choice 2> → … — why: …
    - note shown: question: <question> → … — why: the assessor's recommendation
    - answer: approved (user: "ok, but choice 2 is X")
    - passed: gate: …
- [x] 1 Assess — approved: <command>
- [x] 1 Assess — assumption: <choice 1> → … — why: …
- [x] 1 Assess — answer: <choice 2> → X
- [x] 1 Assess — answer: <question> → <recommended> (as recommended)
```

An overridden soft gate: its `notes` entry stays; `note shown:` lines go
before the `answer:` line, then the lines above.

A security bug (always a gate):

```markdown
- [x] 1 Assess [hard] — security risk area; open questions: 1
    - notes shown: 3 (security bug: text not logged)
    - answer: approved (user: "(security bug: text not logged)")
    - passed: gate: …
- [x] 1 Assess — assumptions: 1, answers: 2 (security bug: text not logged)
- [x] 1 Assess — security: advisory (user: "(security bug: text not logged)")
```

The counts line is always written, zeros included. Approved commands are
logged as today.

## The private file (security bug only)

`reports/1-answers.in.md`, ignored by git: `state.sh inputs`' fixed first
line, then `assumption: <text>` and `answer: <text>` lines, or the one line
`none`. Rewritten whole at each approved security gate.

It is valid when, after the fixed first line, it holds exactly the `<n>`
`assumption: ` and `<m>` `answer: ` lines of the Log's latest `- [x] 1 Assess
— assumptions: <n>, answers: <m>` line and no other line, `none` allowed only
when both are 0. Checked at each read; anything else is a `step: error:`
([contracts/gates.md](contracts/gates.md)).

## Matching a `question:` argument

Candidates, each followed by ` → `, compared with the start of the argument:

| For | Candidates |
|---|---|
| an assumption | the item; the item without ` — why: …`; the choice |
| a question | the item; the question |

1. The longest candidate that matches wins; every item it belongs to is
   matched.
2. A matched assumption is dropped from the assumptions; `<choice> → <rest>`
   joins the answers. A matched question is answered: `<question> → <rest>`.
3. No match: the argument joins the answers as typed.
4. Each question not answered then gives `<question> → <recommended> (as
   recommended)`.

## What the implementer gets (`fix_lists`)

Walk the Log after the latest `- [x] back to 1 `:

| Line | Effect |
|---|---|
| `- [x] 1 Assess — approved: <x>` | adds a command |
| under `- [x] 1 notes — assessment: `, `    - note: assumption: <x>` | adds an assumption |
| under it, `    - note: question: <x>` | adds an answer |
| `    - passed: ` | empties the assumptions and the answers |
| `- [x] 1 Assess — assumption: <x>`, `— answer: <x>` | adds one |
| `- [x] 1 Assess — assumptions: … (security bug: text not logged)` | the bug-mode, review-fix and ship-fix spawns read the private file |

A later `back to 2` or `back to 3` changes nothing.

| Spawn of the implementer | Lists |
|---|---|
| bug mode: first, retry, redone | `approved commands`, `answers`, then `assumptions` when there is one |
| fix mode, `/fix`'s review fixes | `apply`, `failures` when there is one, then `answers` and `assumptions`, each when there is one |
| fix mode, `/fix`'s ship fixes | `instructions`, `secret hits`, then `answers` and `assumptions`, each when there is one |

An item's number is its position in its list; it stays the same until the
next "back to 1".

## What the PR lists (`passed_notes`)

#162's rules (order of the Log, one per text, minus the texts with a `note
shown:` line), plus one for what comes before the latest `- [x] back to 1 `:

- an entry of phase 1 there is skipped, before duplicates are looked for;
- the `note shown:` sub-lines of a `1 Assess` gate there subtract nothing, so
  a text the new assessment repeats and no later gate shows is listed.

Other entries, and the `note shown:` sub-lines of every other gate (design
notes), ignore every `back to`, as today.

## Tokens of `- Gates:`

`fix.1.<key>[.<size>]=soft|hard`, `<key>` in the order `remediations`,
`behaviour-change`, `question`, `assumptions`, after `fix.1`'s size tokens;
on `fix.1` only.

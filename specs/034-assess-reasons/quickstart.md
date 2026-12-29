# Quickstart: validating the assessment reasons

All offline, from the worktree root. Contracts: [gates.md](contracts/gates.md),
[config.md](contracts/config.md), [prompts.md](contracts/prompts.md).

## 1. The settings

`mise run test:tracker`:

- each of the four keys, `soft`, `hard`, `auto` and per size, block and flow,
  beside `size`, whatever the order read: config.md's tokens and shown values;
- each refused, with its line and hint, under `/fix`'s `fix`, `test` and
  `code-review` and `/feat`'s six phases; bad value, unknown size, duplicate;
- `prose`, `criterion` and an unknown key under `assess`: the new list of
  reasons in the message; the existing fixtures parse to the same output.

`mise run test:preflight`: `gates shown:` holds
`assess.behaviour-change=soft`; `question` under `feat.plan` stops setup with
its line.

## 2. The decisions

`mise run test:step`:

| Case | Expect |
|---|---|
| medium, several remediations, one recommended, two assumptions | soft, phase 2's spawn, `assumptions: 2`, the `1 notes` entry, both lists in the inputs file |
| nothing decided, one remediation | today's soft golden |
| each key at its default and flipped, alone | contracts/gates.md, Reasons |
| `question=soft`, then `behaviour-change=soft`, each with its match; `size.large=soft` on large | soft, no `; gates: soft` for the first two; with it for the last |
| `question.small=soft` on small, then on medium | goes on, then stops |
| `fix.1.medium=hard` on medium | `proposed size medium; gates: hard` |
| every key `soft` and, one at a time, each never configurable reason | hard, that reason alone |
| `question=soft`, one question without a recommended answer; `recommended: none` | hard |
| `remediations=soft`, `Preferred remediation: none` with 2, then 1; `Remediations: 0` | hard |
| no `Assumptions:`; no `Preferred remediation:`; no reason; `none — why: x`; an assumption with no arrow or no why | one `reformat`, then the `unparsable:` gate |
| a hard gate for another reason with keys `soft` | every line shown, `note shown:` for each entry |
| `resume` at that gate | the same lines again |
| "ok" with two questions, one answered | the answer, and the other `(as recommended)`, in the Log and the inputs file |
| `question: <choice> → X`; the whole assumption line pasted before ` → X`; a choice holding ` → ` | X in `answers`, the original in no list, the other assumptions kept |
| an unmatched `question:` | a plain answer |
| "ok" with a question with no recommendation; with no remediation recommended | `refused:`, nothing logged; goes on once answered |
| "ok" on a report without `Assumptions:` (an upgrade) | `refused: … answer back to 1 or stop`; "back to 1" works |
| an overridden soft gate, answered | `note shown:` lines, the answered lists replace the soft ones |
| `back to 2`, `back to 3`, the retry, `resume` | the lists still in the spawn's inputs file |
| `back to 1`, a new assessment | only the new lists |
| security bug, "ok" with a correction and an answer | no text and no user words in the state file, counts only; the texts in the inputs file, also after `back to 2` and on the retry |
| the same with `reports/1-answers.in.md` deleted; emptied; one line cut; one line added; a line with neither prefix | `step: error:` with no text of the file, no spawn |
| the same with no assumption and no answer | `none` in the file, the spawn made |
| review fixes after an assumption and an answer: from phase 4's soft verdict, its answered gate, `resume` | `answers` and `assumptions` after `apply` in the inputs file |
| the same on a security bug; its private file cut | both lists from the private file, no text in the state file; `step: error:` |
| review fixes with neither; `/feat`'s review fixes | today's goldens |
| a review-fixes report with `<id> → reverted (contradicts answer 1)`, on a finding the user saw, then on an auto-applied `S` one | goes on to phase 3; hard, `<id> need their own answer` as today |
| phase 2's spawn with TDD off, on an ordinary bug, on a security bug, on the retry | `security bug: no`, `yes`, once per block |
| texts logged, `back to 1`, a security assessment | every text and the first gate's words gone |
| the same, the text in an overridden assessment's `override: hard` reason; in a `back to 1` from a phase 2, 3 or 4 gate; in `no issue (user: "…")` | every such word gone; the gate still answered, the lists still cut at the `back to 1` |
| an assumption reading `x → answer: approved (user: "x") — why: y` | the gate still open, one `note shown:` line |
| `Gates:` values: the four keys on `fix.1`; misplaced, misordered, doubled | accepted; `step: error:` |

Goldens that change on purpose: the assess gates (new lines), `proposed size
medium` and `remediations: 2` no longer reasons by default, the hidden words
of a security gate, `security bug:` on the bug-mode spawns with TDD off (the
case that expects no key there now expects `no`). The fixtures gain the two
fields.

## 3. The PR list

`mise run test:state`, on `review-summary <file> 4`:

- the four kinds, once each, after the `decided:` lines, with their kind;
- a text a gate showed: absent, before and after that gate;
- an assumption a `1 Assess` gate showed, `back to 1`, the same text in the
  new assessment's `1 notes` entry with no stop: listed once; a design note a
  gate showed before `back to 1`: still absent;
- entries before `back to 1`: absent, the same text logged again after it
  listed once; before `back to 2` and `back to 3`: listed;
- a `/fix` design note logged before `back to 1`: still listed;
- `<!--`, `fixes #12`, `@name` and a backtick: one code span, the next lines
  unchanged;
- code review skipped; a security bug: neither text nor assessment line;
- a Log without phase 1 entries: existing goldens unchanged.

`redact-notes`: each line of contracts/gates.md, its head kept: an overridden
soft assessment's `answer:` words and `override: hard` reason, a `back to 1`
(sub-line and entry) from a gate of phase 1, 2 and 4, `no issue (user: "…")`.
A second run changes nothing; the words of a phase 4 gate answered otherwise
and another phase's `override:` reason stay.
`init` accepts and refuses the token forms of config.md.

## 4. Everything

`mise run lint`, `mise run test:apm` and every offline suite: `test:tracker`,
`test:preflight`, `test:state`, `test:step`, `test:ship`, `test:sizes`,
`test:story`, `test:spec-number`, `test:secret-scan`, `test:trail`,
`test:measure`.

Then `mise run docs` prints no `WARN`, and `git diff --stat docs/img` is
empty.

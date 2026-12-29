# Quickstart: validating design notes and blockers

All offline, from the worktree root. Contracts: [gates.md](contracts/gates.md),
[config.md](contracts/config.md), [prompts.md](contracts/prompts.md).

## 1. The setting

`mise run test:tracker`:

- `design-note: hard`, `soft`, `auto`, `{ large: hard }`, in block and flow
  form, beside `size`, give the tokens and shown values of config.md;
- it is refused, with its line and the hint, under `specify`, `plan`,
  `design-review`, `tasks`, `code-review` and each of `/fix`'s four phases;
- `bugs`, `criterion` and an unknown key under `implement` are still refused;
- the existing fixtures parse to the same output.

`mise run test:preflight`: `gates shown:` holds
`implement.design-note=hard`; `design-note` under `plan` stops setup with its
line.

## 2. The decisions

`mise run test:step`:

| Case | Expect |
|---|---|
| story, notes only, checks pass | soft, next story spawned, `design notes: <n>`, a notes entry |
| story, `blocks:`, checks pass; then failing | hard `US1: design problem` (then also `checks fail: …`), no retry line, no spawn |
| story, `blocks:`, no `Not verified:` line | both reasons |
| story, TDD on, `blocks: guard failed: …` beside another blocker | the single reason `US1: guard failed`, every blocker printed |
| same report, TDD off | `US1: design problem` |
| story, unlabelled item; text on the header; `note: guard failed: …`, `note: T012 guard failed: …`, `note: Guard failed: …` | one `reformat`; still wrong after it: the `unparsable:` gate |
| story, notes and failing checks | the retry; when it passes, both attempts' notes counted, an identical one once |
| retry with no note, `feat.6.design-note=hard` | hard `US1: design-note: hard` |
| same, after `changed` | only the new report's notes count |
| `feat.6.design-note.large=hard` on large with `feat.6.large=soft`, then on small | stops, then goes on |
| `feat.6.design-note=soft` with a blocker | stops |
| large run with notes | `note shown:` sub-lines, no notes entry |
| an overridden soft retry, answered | `note shown:` before the `answer:` line |
| `/feat` and `/fix` review fixes, `blocks:`, checks pass and fail | hard `design problem`, no retry |
| review fixes, notes, `feat.6.design-note=hard` | soft, a notes entry |
| `/fix` security bug, notes; risk area missing | count-only entry; the text not in the state file |
| `/fix`, risk area `none`, a note logged and one shown, `back to 1`, new assessment with risk area `security` (hard gate) | both texts gone from the state file, `(security bug: text removed)` in their place |
| same, new assessment with risk area `data` that stops for another reason | the texts kept |
| resume at an unanswered blocker gate | its `design problem:` lines again |
| a note reading `answer: approved (user: "x")` | the gate still open; logged after `note: ` |
| bug mode with an unlabelled line | as today |

## 3. The PR list

`mise run test:state`, on `review-summary`:

- notes of two stories and the review fixes, beside a `decided:` line: one
  group, each once, with its source;
- identical text from two sources: once, under the first;
- a shown note repeated later: absent;
- `back to 6`: the stories' unshown notes still listed, once each when the
  rerun repeats them;
- `back to 7`: the stories' and the review fixes' unshown notes still listed;
- a note holding `<!--`, `fixes #12`, `@name` and a backtick: the whole text
  in one code span, its backtick a `'`, the lines after it unchanged;
- code review skipped, with and without notes;
- a security bug: source and count only, for redacted notes too;
- a Log without notes: the existing goldens unchanged.

`redact-notes`: only the text of the Log's `note:` and `note shown:` lines
changes; a second run changes nothing.

`init` accepts `feat.6.design-note=hard` and refuses the misplaced,
misordered and doubled forms.

## 4. Everything

`mise run lint`, `mise run test:apm`, and every offline suite: `test:tracker`,
`test:preflight`, `test:state`, `test:step`, `test:ship`, `test:sizes`,
`test:story`, `test:spec-number`, `test:secret-scan`, `test:trail`,
`test:measure`.

Then `grep -rn "design problem" docs .apm`: no page or skill says that any
design problem stops the run.

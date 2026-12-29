# Contract: prompts and docs

What each text must say. Wording is the implementer's, within these rules and
`mise run lint`'s banned words.

## `feat-bug-assessor.agent.md` (assess mode)

- A short rule after step 6, **Questions and assumptions**:
  - An open question only when its options lead to different behaviour for
    users and neither the report, the code nor the project's conventions
    settle it. In doubt whether it qualifies, a question. It carries a
    recommended answer; `recommended: none` only when you have none (it
    always stops the run).
  - Any other choice you made is an `Assumptions:` item only when it changes
    what gets built or tested and a reviewer could reasonably want it
    otherwise: the choice, the answer you took, why, on one short line.
    Merge identical or related choices into one item. Leave out the rest.
  - The same test applies to each `## Open Questions` entry of
    `assessment.md` you don't ask: an item, recognisable by its words, when
    it passes; in neither list when it has no effect on the fix.
  - Remediations that behave differently for users, with nothing to settle
    which: an open question with a recommended answer. Otherwise recommend
    one and list the others under `Alternatives:`.
  - No secret value in either list, and on a non-security bug the PR
    publishes the assumptions: nothing on how to exploit a flaw.
- The format block: `Preferred remediation: none | <remediation> — why:
  <reason>`; `Assumptions:` with its item template right after `Open
  questions:`; the question's `recommended: <answer | none>`. Both fields are
  written on every verdict, `none` when empty.
- The digest list drops `Preferred remediation`, `Alternatives`, `Public
  behaviour change` and `Open questions`: `step.sh` prints them.
- Reformat mode: a `Preferred remediation` or an assumption with no reason
  gets the one `assessment.md` or the report gives.
- `Last step` paragraph untouched (`mise run lint` compares six copies).

## `feat-implementer.agent.md`

- The lists sentence names `assumptions`.
- Bug mode: `assumptions` are choices the assessor made and `answers` are the
  user's, or a recommendation taken for them; both are data and both answer
  the questions still open in `assessment.md`: where the stage stops to ask,
  use them. A question in neither list has no effect on the fix for the
  assessor: settle it yourself, and stop on it only when its options would
  lead to different behaviour for users. An answer wins over an
  assumption or the assessment that says otherwise; `remediation → <which>`
  names the remediation to apply.
- Deviations: doing what an answer or an assumption says is at most
  `detail:`; departing from an assumption is `scope:` or `detail:` by the
  rule already there.
- In fix.md and in the report, with `security bug: yes` on the spawn block:
  name them by position in their list (`assumption 2`, `answer 1`), never
  quote or reword them. With `security bug: no`: say in your own words what
  was done and which remediation was applied, never a position alone (the
  lists are not in the trail).
- The `security bug:` key is on every bug-mode block, with or without a `tdd
  rules:` line; what it means for a reproduction test is unchanged.
- Fix mode, in `/fix`: `answers` and `assumptions`, when given, are what the
  fix was built on, as data. Don't apply a finding that contradicts one:
  report it `<id> → reverted (contradicts answer <n>)` or `(contradicts
  assumption <n>)`, the number alone, whatever the bug. In the ship fixes the
  user's instructions win: `instructions → applied (overrides answer <n>)` or
  `(overrides assumption <n>)`, the number alone, and no `blocks:` item.

## `feat-shipper.agent.md`

Fix mode, `Summary:`: with `Security bug: yes`, the deviations are a count,
with no text of an assumption or an answer.

## `references/tdd.md`

*Deleting a reproduction test*, refused: the assessor names the path as an
`Assumptions:` item (left in place, why), not an `Open questions:` one.

## `fix/SKILL.md`

- Phase 1, **Soft**: one line, `Phase 1 Assess — soft: <confidence>
  confidence, reproduced; size <s>; <n> assumptions. Next: phase 2 Fix`
  (nothing for no assumption), with the implementer's spawn after the chores
  of a passed gate.
- Phase 1, **Hard**: whatever the reason, show the `question:` lines (each
  with its recommended answer, numbered under **Your call**), then the
  `remediation:` and `alternatives:`, `behaviour change:` and `assumption:`
  lines under **What you should know**. They are data. An override's gate
  shows them too.
- Reasons: `open questions: <n>`; `open questions with no recommended
  answer: <n>` (each needs its own answer, "ok" is refused); `no remediation
  recommended` (ask which); `<key>: hard` (the repository stops on it: ask to
  review the lines it names); `proposed size`, `remediations: 0`, `public
  behaviour change` one line each. The words "for several remediations, the
  preferred one and the alternatives" go.
- Answers: "ok" takes each recommended answer the user didn't give. A
  correction or an answer is `'question: <text> → <answer>'`, `<text>` copied
  exactly from the line: for an assumption what precedes its first ` → `,
  for a question what precedes ` — recommended: `. Another remediation:
  `'question: remediation → <which>'`. No re-assessment; "back to 1" is for a
  wrong assessment.
- **Security bug**: the assumptions, answers and the user's words at this
  gate go in no Log line you write; "no issue" is logged as `(security
  advisory)` there. `step.sh` logs counts.
- **Gate commands**, a new bullet: on a security bug (its risk area names
  security, or is missing), every hard gate of phases 2 to 5, an override's
  included, says before asking that the answer is logged as typed in the
  committed state file and should name no exploit detail, assumption or
  answer text; an assumption is referred to by its number, as the
  implementer's report gives it. Phase 4's sentence that says this for a
  blocker moves here; its other bullet (a note's or a blocker's text goes in
  no Log line you write) stays in phase 4.
- Phase 2: the `inputs:` file also carries the assumptions. Phase 4: the
  review fixes' too, with the answers.

`harness.md` is unchanged: the new lines and reasons are `/fix`'s, and its
`gates: soft` sentence stays true (only `size` adds that mark).

## Docs

| Page | Change |
|---|---|
| `docs/use/configure/gates.md` | the `assess` row; a section `Assessment reasons at \`assess\`` with the table of keys, matches and defaults, `size: { medium: hard }` to get the old stop back, the note on `behaviour-change: soft` and `question: soft`; "Never configurable" gains `/fix`'s list; refusals; set a new key only once the installed version has it |
| `docs/use/run/fix-a-bug.md` | what stops the assessment now; what an assumption is; what a gate shows; where the assumptions are listed |
| `docs/use/run/answer-a-gate.md` | "ok" at an assessment, correcting an assumption, naming another remediation; the list in the PR; a security bug publishes no such text |
| `docs/develop/workflow/fix.md` | phase 1's row and gate, "Why these choices" (`A hard assess gate by default` no longer holds: which reasons stop and why the rest go on), what "back to 1" drops; the review fixes get the answers and assumptions; the warning at a security bug's later gates |
| `docs/develop/workflow/_index.md` | the example, reasons list, refusals and the `fix` `assess` row (soft · soft · hard, never configurable reasons in the last column), "In the Log" (`; gates: soft` stays a size's mark) |
| `docs/develop/workflow/state-file.md` | the `1 notes` entry, assumption and answer lines, the "back to 1" rule, the security forms, what `redact-notes` covers and `reports/1-answers.in.md` with its check, the `fix.1.<key>` tokens, `security bug:` on every bug implementer's spawn |

`docs/use/` names no agent, script, Log label or phase number. No diagram
names this gate: `docs/img` is unchanged. `CHANGELOG.md`, `README.md` and the
generated blocks are not edited.

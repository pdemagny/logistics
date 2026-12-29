# Contract: prompts and docs

What each text must say. Wording is the implementer's, within these rules and
`mise run lint`'s banned words.

## `feat-implementer.agent.md`

- A short **Design problems** paragraph (story and fix mode): one item per
  problem, `note:` or `blocks:`.
  - `note:` the plan was wrong or incomplete, you found a way within the
    spec, and the checks pass. Say what was done and why. It is published in
    the PR: no secret value, nothing on how to exploit a security flaw. A
    note about an `S<n>` or `[sec]` finding gives only the id, the file and
    what was changed, never the weakness or how it is reached.
  - `blocks:` the work can't be finished as specified, or finishing it would
    change behaviour the spec or the user's answers decided. It stops the
    run; leave the task it blocks unticked.
  - Always `blocks:`: a failed guard, a test still red after its code is
    written, an existing test that needs a later task's behaviour, a report
    whose Write failed. In doubt, `blocks:`.
  - Bug and rebase mode: one unlabelled line, as before.
- Steps 1 and 3 ("stop and report"), the **TDD** paragraph and the report
  file paragraph name `blocks:` for their cases.
- **Reformat mode**: a problem with neither label becomes `blocks:`; so does
  a `note:` item that holds `guard failed` anywhere, in any case. Any other
  labelled one keeps its label.
- The format block shows the header alone and its item template, with the
  one-line form for the bug and rebase modes in the prose above it.
- The `Last step` paragraph is untouched (`mise run lint` compares six
  copies).

## `references/tdd.md`

| Case | Label |
|---|---|
| a failed guard | `blocks: guard failed: <test> — <behaviour>`, one item per guard |
| a test still red after its code is written | `blocks:` |
| an existing test that needs a later task's behaviour | `blocks:` |
| bug mode: a test you can't place, a deletion refused | unlabelled, unchanged |

## `references/harness.md` (shared; no `/feat`-only words)

- `design notes: <n>`: its count goes on the soft line; notes never need an
  answer by themselves.
- In the **Override** bullet itself: a `design problem: note:` line is never
  a reason to override, though its rule names "a decision no artifact called
  for"; only the script stops on notes (`design-note`).
- At any gate, an override's included, show each `design problem:` line under
  "What you should know", blockers first.
- Reason `design problem`: recommend `changed` with the user's decision where
  the gate takes it, or going back to the step whose output is wrong; never a
  fresh implementer with the same instructions. `approved` keeps the work as
  built, its unfinished tasks unticked. This advice wins when failing checks
  are listed beside it. On `changed` (and on `/fix`'s "back to 2") put each
  `design problem: blocks:` line, marked as data, in the spawn prompt beside
  the user's decision: no spawn block carries it. On a security bug the
  prompt may hold it, the Log may not.
- Notes that passed without a stop are listed in the PR body by the scripts.

## `/feat` `SKILL.md`

- Phase 6: "on a design problem" leaves the sentence that recommends a fresh
  implementer. `US<n>: design problem` stops at once: `changed`, `back to 5`
  (tasks wrong) or `back to 3` (plan wrong). The `guard failed` text stays,
  with `blocks: guard failed:` items.
- Phase 6: `US<n>: design-note: hard` is a story gate like `US<n>: large`;
  recommend `approved` unless a note is wrong.
- Phase 6: a story's `soft` block that holds `design notes: <n>` gets one
  line naming the story, in the same turn as the next spawn: `US<n> — soft:
  <step.sh's tasks:>; <n> design notes`. The phase's own soft line, after the
  last story, names the story its count belongs to (`…; US<n>: <n> design
  notes`): the count is that story's, not a total.
- Phase 7, review fixes: `design problem` is a hard stop, with the harness's
  advice. When they go on with notes, the line reads `review fixes: <n>
  design notes`.

## `/fix` `SKILL.md`

- Phase 4: after the review fixes, `design problem` recommends "back to 2"
  (the fix) or "back to 1" (the assessment); the gate takes no `changed`.
- On a security bug, the text of a note or a blocker goes in no Log line you
  write (an override's reason included).
- On a security bug, before asking for the answer to a `design problem` gate,
  say that the answer is logged as typed in the committed state file and
  should name no exploit detail.
- When the review fixes go on with notes, the line reads `review fixes: <n>
  design notes`, as in `/feat`.
- Phase 2's use of `Design problems` is unchanged.

## Docs

| Page | Change |
|---|---|
| `docs/use/configure/gates.md` | `design-note` in the phase table, a short section (values, stories only, reason), refusals, `blocks:` under Never configurable |
| `docs/use/configure/write-tests-first.md` | a guard that does not hold is a `blocks:` line |
| `docs/use/run/answer-a-gate.md` | what a blocker asks and how to answer it; notes are in the PR |
| `docs/develop/workflow/_index.md` | phase 6 row and the `implement` gate row: a blocker, not any design problem; the key; the review fixes' stop; the Log line |
| `docs/develop/workflow/feat-phases.md` | phases 6 and 7: notes and blockers |
| `docs/develop/workflow/fix.md` | review fixes: a blocker stops, notes are listed (count only on a security bug) |
| `docs/develop/workflow/state-file.md` | the notes entry, `note shown:`, the security form, the text removed when a bug becomes a security one, the `feat.6.design-note` token |

`CHANGELOG.md`, `README.md`, the generated blocks and the diagrams are not
edited.

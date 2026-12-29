# Research: assessment reasons and assumptions

Decisions beyond the spec, each with its reason. Nothing was left `NEEDS
CLARIFICATION`.

## R1. Formats of the two report fields

- **Decision**: `Assumptions:` is parser type `L`, required, each item
  `<choice> → <answer taken> — why: <reason>`. `Preferred remediation:`
  becomes required: `none` alone, or `<remediation> — why: <reason>`; `none —
  why: …` (or `n/a — …`) is refused.
- **Rationale**: `L` already refuses a missing field, text on the header and
  items under `none`, each with the reformat turn. The arrow gives the
  `<assumption>` part that `question: <assumption> → <answer>` names.
  Without the last check, `none — why: they tie` would read as a remediation
  called "none" and let several remediations pass.
- Both fields are required on every verdict, `invalid` included: `none`.

## R2. What counts as "no recommended answer"

- **Decision**: a question's recommendation is the text after its last ` —
  recommended: `. No such part, an empty one, or `none` is a question with no
  recommended answer: a reason, not a format error.
- **Rationale**: FR-007 lists it as a stop. A reformat turn would push the
  agent to invent a recommendation.

## R3. One helper decides the four new keys

- **Decision**: `assess_key <key> <stops by default> <reason|->` reads the
  cell for the proposed size: `soft` adds nothing, `auto` adds the reason
  when the default stops, `hard` adds the reason and `<key>: hard`. It never
  sets `SOFTENED`: a `soft` that removes a default stop (`question`,
  `behaviour-change`) leaves no `; gates: soft` on the soft line (R4).
- **Rationale**: the same shape as today's `proposed size large; gates:
  hard`, and FR-013 holds for every key with one rule. The default reasons
  keep their words (`open questions: <n>`, `public behaviour change`).
- `reason_cell` gains an optional size argument: `Size:` is still `not set`
  at this gate, and the cell is the proposed size's.
- **Alternatives**: a case per key (four copies of one rule).

## R4. `size` on medium

- **Decision**: `proposed size medium` is a reason only when the medium cell
  is written `hard`, beside `gates: hard`, as today. A written `soft` on
  medium removes nothing any more, so the soft line has no `; gates: soft`.
- **Rationale**: US4 scenario 1 asks for today's stop back; the mark means
  "a setting removed a size stop". Only `size` sets it, so `harness.md`,
  which says the repository softened a size gate, stays true and untouched.
  What the other keys let through is in the `1 notes` entry and the PR.

## R5. The design notes' Log format, with phase 1 and source `assessment`

- **Decision**: a passed assessment logs `- [x] 1 notes — assessment: <n>`
  with `    - note: <kind>: <text>` sub-lines, `<kind>` being `assumption`,
  `question`, `remediation` or `behaviour change`. A gate logs `    - note
  shown: <kind>: <text>`. `notes_log`, `shown_log`, `live_notes` and
  `shown_override` are reused.
- **Rationale**: the brief asks for #162's format and list. The head `1
  notes` tells `state.sh` which entries follow the "back to 1" rule.
- The PR line shows the kind outside the code span: ``- assessment —
  assumption: `<text>` ``.
- The "back to 1" rule covers both sides of the subtraction: the entries of
  phase 1 before it are skipped, and the `note shown:` lines of a `1 Assess`
  gate before it subtract nothing. Else an assumption shown, sent "back to
  1", repeated by the new assessment and passed would be listed nowhere
  (SC-003). Design notes' `note shown:` lines keep today's rule.
- **Alternatives**: one sub-line label per kind (a second reader and a second
  redaction rule).

## R6. What the implementer gets is logged at the answer, once and whole

- **Decision**: an approved gate logs, after `    - passed: …`, one `- [x] 1
  Assess — assumption: <item>` per assumption kept and one `- [x] 1 Assess —
  answer: <q → a>` per answer, a recommended one ending ` (as recommended)`.
  `fix_lists` empties its answers and assumptions at each `passed:` line, so
  an answered gate's list replaces that of the soft line it overrode; after a
  soft pass it reads the `1 notes` entry.
- **Rationale**: `fix_lists` already rebuilds the lists from the Log after
  the latest "back to 1", so "back to 2", "back to 3", the retry and
  `resume` work with nothing new.
- **The review fixes get them too** (FR-016): `/fix`'s `spawn_fixes` lists
  `answers` and `assumptions` after `apply` and `failures`, each only when it
  has an item, so a run without any prints what it prints today. Without
  them, a finding judged against assessment.md alone could undo a correction
  or the `remediation → <which>` the user chose. The implementer reports such
  a finding `reverted (contradicts answer <n>)`; an auto-applied security
  finding reverted that way stops the run by today's rule.
- **Alternatives**: rebuild from the report at each spawn (the user's
  corrections are not in it).

## R7. Matching a `question:` argument

- **Decision**: compare the argument with the known texts followed by ` → `,
  longest first: the whole item, the item without its `why` or
  `recommended` part, the bare choice or question. What follows the match is
  the answer; it is logged as `<choice or question> → <answer>`. No match: a
  plain answer, as today.
- **Rationale**: splitting at the first ` → ` breaks on a text that holds an
  arrow. Rewriting the left side keeps the original answer out when the
  coordinator pasted the whole line (FR-009).
- Two assumptions with the same choice text are both replaced: the original
  must not travel beside the correction.

## R8. "ok" is refused while something has no recommendation to take

- **Decision**: `approved` gives `refused:` while a question with no
  recommended answer is unanswered, or several remediations (or one) have
  none recommended and no `question: remediation → <which>` came with it.
- **Rationale**: FR-010 has nothing to take there. Today the run would go to
  the fix, whose stage stops on the open question, or picks a remediation
  the user never saw. The same mechanism as `refused: security: advisory or
  issue needed`; the harness already turns it into one follow-up.

## R9. An assessment that no longer parses at its answer

- **Decision**: `approved` on it is refused with "answer back to 1 or stop",
  not the `step: error` of today.
- **Rationale**: an upgrade during a wait at this gate makes this a normal
  case; the spec's answer is "back to 1", and an error gate does not take it.
  No old format is read.

## R10. A security bug's texts live in `reports/` only

- **Decision**: with a security bug the Log gets `- [x] 1 Assess —
  assumptions: <n>, answers: <m> (security bug: text not logged)`, and the
  texts go to `reports/1-answers.in.md`, written by `state.sh inputs`, one
  `assumption: <text>` or `answer: <text>` per line, rewritten whole at each
  approved security gate. `next_fix` and `/fix`'s `spawn_fixes` read it when
  that Log line follows the latest "back to 1".
- **Rationale**: `reports/` ignores itself, so nothing reaches a commit, and
  the file outlives the spawn: the retry, "back to 2" and the review fixes
  need it again. `state.sh inputs` already guards the path and writes
  atomically.
- A missing file is a `step: error:`. Going on would send the implementer
  without the user's corrections, and it would follow the original. So is a
  file that does not match the Log (FR-028): its `assumption: ` and `answer: `
  lines are counted and compared with the Log line's `<n>` and `<m>`, and any
  other line is refused. An emptied or cut file would otherwise read as "no
  correction". The counts are the check because the Log may hold no text;
  they don't detect a line reworded in place.
- **Alternatives**: read the previous spawn's `2-fix*.in.md` (which one
  depends on reformats and retries); rebuild from the report (no typed
  answers there).

## R11. The user's words at a security assess gate

- **Decision**: when the gate line holds `security risk area`, every quoted
  `(user: "…")` of that answer, the `security:` line's and the `back to`
  line's included, is logged as `(security bug: text not logged)`.
- **Rationale**: "ok, but answer 1 is the strict parser" is answer text
  (FR-021). The kinds stay, and no script reads the words.
- Later gates keep today's rule: logged as typed, with a warning first
  (FR-027). `fix/SKILL.md` gives it today only for a blocker in the review
  fixes; it moves to one place, **Gate commands**, for every hard gate of
  phases 2 to 5 of a security bug. At a phase 2 or 3 gate the user answers
  about deviations from an assumption, so "assumption 2 should be Y" is what
  they would type: the warning asks for the number, without the text.

## R12. `redact-notes` covers the new lines

- **Decision**: it also replaces the text of `- [x] 1 Assess — assumption: `
  and `- [x] 1 Assess — answer: ` lines, and the user's words wherever they
  can speak of one (FR-026): the `answer:` sub-lines and the `override: hard`
  reason of `1 Assess` gates, every "back to 1", sub-line and entry, whatever
  the gate, and `- [x] 1 Assess — no issue (user: "…")`.
- **Rationale**: the trigger, the place in `commit` and the idempotence exist
  already (#162's R12); only the set of lines grows. A "back to 1" from phase
  2 to 5 is where a user typically writes why the bug is a security one. The
  line heads stay, so `gate_passed`, `has_sub` and `back_cut` read them as
  before.

## R13. The security test at the assess gate reads the report

- **Decision**: `dec_fix_1` sets a variable from the report's risk area, and
  `notes_hidden` uses it when set, else `security_bug`.
- **Rationale**: the pass text isn't logged yet at that point, and
  `security_bug` takes a missing risk area for a security bug: every gate
  would log counts only.

## R14. `step.sh` prints what the gate shows

- **Decision**: `question:`, `remediation:`, `alternatives:`, `behaviour
  change:`, `assumptions: <n>` and `assumption:` lines, on hard for
  everything present, on soft only for what was decided. `resume` prints
  them again, as `design problem:` lines are.
- **Rationale**: FR-022: the coordinator shows what the scripts print. On
  soft an override needs them. So the assessor's digest drops the fields
  now printed, and the coordinator reads each text once.

## R15. Implementer and shipper keep the texts out

- **Decision**: on a security bug, the implementer names assumptions and
  answers by position (`assumption 2`) in fix.md and its report, never by
  quoting, and the shipper's summary gives the number of deviations only. On
  any other bug fix.md says in its own words what was done and which
  remediation was applied.
- **Rationale**: the shipper writes the PR's summary from fix.md, a way into
  the PR body that no script filters (SC-004). A position resolves only in
  the git-ignored inputs file: where nothing has to be hidden, a reader of
  fix.md or the PR could not follow it.
- `spawn_row` prints `security bug: yes|no` on every bug-mode spawn, no longer
  only with TDD on: the implementer has to know which case it is in.
- In the review fixes, `reverted (contradicts answer <n>)` holds a number and
  no text on every bug, so that spawn needs no such key: on an ordinary bug
  the Log's lists give the text, on a security bug it stays out.

## R16. A reproduction test the assessor may not delete

- **Decision**: with TDD on, a refused deletion is an `Assumptions:` item
  (left in place, and why), no longer an `Open questions:` one.
- **Rationale**: it has no option that changes behaviour for users (FR-001),
  but it leaves a file in the trail that a reviewer could want gone (FR-002).
  A security bug always stops and shows it.

## R17. What is worth an assumption

- **Decision**: a choice that changes what gets built or tested and that a
  reviewer could reasonably want otherwise, one short line each, identical or
  related choices merged. An unasked `## Open Questions` entry of
  assessment.md with no effect on the fix goes in neither list.
- **Rationale**: the list is shown at gates, sent to every implementer spawn
  and printed in the PR. A long list of trivia is approved unread, which is
  what the feature removes.
- An entry in neither list must not stop the fix stage either: the
  implementer settles it itself, and stops only when its options would lead to
  different behaviour for users, FR-001's bar for a question.
- **Alternatives**: a maximum number of items (it would drop choices that
  matter).

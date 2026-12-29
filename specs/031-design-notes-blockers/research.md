# Research: design notes and blockers

Decisions beyond the spec, each with its reason. Nothing was left `NEEDS
CLARIFICATION`.

## R1. The labelled field is a list in story and fix mode only

- **Decision**: `Design problems:` is parser type `L` (`none`, or the header
  alone and `- ` items) in story and fix mode. In bug and rebase mode it
  stays type `1`, optional, unlabelled and unread.
- **Rationale**: `L` already gives "text after a list header", "an item under
  none" and the empty-field refusals, each with its reformat turn. The spec
  leaves bug and rebase mode as they are.
- **Alternatives**: one line split at `; ` (a note's own text may hold `; `).

## R2. A failed guard labelled `note:` is refused

- **Decision**: a `note:` item that holds `guard failed` anywhere, in any
  case, is outside the format, so it gets the reformat turn and becomes
  `blocks:`. Bash 3.2 has no `${x,,}`: match with `[Gg][Uu]…` classes, or
  `shopt -s nocasematch` restored right after.
- **Rationale**: FR-004 makes a failed guard always a blocker. Today the
  script catches `guard failed:` anywhere on the line; a check of the item's
  start only would let `note: T012 guard failed: …` or `note: Guard failed:
  …` pass. A note that merely mentions one stops too: a needless stop costs
  less than a missed guard.
- **Alternatives**: treat it as a blocker silently (the report and the gate
  would then disagree).

## R3. The guard reason belongs to stories

- **Decision**: `guard failed` is given only after a story with TDD on, when
  a blocker starts `guard failed: `. After review fixes, or with TDD off,
  every blocker gives `design problem`.
- **Rationale**: `tdd.md` allows guards in stories only, and `step.sh`
  already refuses a `guard` red run elsewhere. The reason's advice (fix the
  mark or the plan) is about a story's tasks.

## R4. Notes get their own Log entry, not sub-lines of the who-line

- **Decision**: `- [x] 6 notes — US1: 2` with `    - note: <text>`
  sub-lines, right after the implementer's who-line.
- **Rationale**: every reader of a who-line takes its sub-lines as Not
  verified items (`who_items`, and the implementer's "Earlier lists"). The
  head `6 notes` matches none of the existing patterns (`6 US…`, `7 review
  fixes`, `4 implementer`), so no reader or golden changes.
- **Alternatives**: `decided:` sub-lines (they belong to a soft code review
  line, which a skipped review doesn't have, and start with a finding id).

## R5. A shown note is written at the gate that shows it

- **Decision**: a hard gate logs `    - note shown: <text>` for each live
  note. "Passed without a stop" is then a set difference: `note:` texts minus
  `note shown:` texts.
- **Rationale**: whether a gate showed a note is known when `step.sh` decides
  it. Rebuilding that at ship time would need the source of each gate line,
  which `story.sh:` and report-check reasons don't name. The set difference
  is also exactly "a note already shown stays off the list when a later
  report repeats it word for word".
- **Alternatives**: derive it from gate lines (above); a `notes shown: US1`
  mark (it hides which texts were shown from a human reader).

## R6. `back to N` empties the live list, never the PR list

- **Decision**: `    - answer: back to <M> …` empties the live notes (the
  count and `design-note`) of phases `<N>` ≥ `<M>`, so `back to 7` leaves the
  stories' alone. The PR list ignores it: every note no gate showed stays
  listed. Both skills log this sub-line.
- **Rationale**: "back to" only moves `Current phase`; no code is reset. A
  rerun implementer that finds its tasks written may report `none`, so
  dropping the first run's notes would ship a deviation nobody was told
  about (SC-003). A note whose work the rerun did change may be listed too:
  the reader of the PR can tell, and one line too many hides nothing.
- **Alternatives**: drop the notes of the phases redone (loses the notes
  above).

## R7. A security bug's notes are counted per report

- **Decision**: on `/fix` when `security_bug` holds, the entry is `- [x] 4
  notes — review fixes: <n> (security bug: text not logged)`, `<n>` being
  the report's distinct notes, and a gate logs one `notes shown: <n> …`
  sub-line. A repeat across a `back to` can't be recognised: each report's
  entry is listed with its own count.
- **Rationale**: `/fix`'s review fixes have no retry and no `changed`, so one
  live report is the normal case. Recognising a repeat would need the text or
  a hash of it in the committed file, against FR-018, or `step.sh` reading
  old reports.
- `security_bug` is asked only when the skill is `/fix`: it reads a missing
  risk area as security, which every `/feat` run would match.

## R8. `step.sh` prints the count and the items

- **Decision**: `design notes: <n>` when there are live notes, and one
  `design problem: <item>` line per blocker, then per live note, on soft and
  hard verdicts. `resume` prints the open gate's `design problem:` lines
  again from the decision record.
- **Rationale**: after a retry the hand-back's digest lacks the first
  attempt's notes, and the coordinator never reads reports, so the script
  must give them. Printing them on a soft verdict lets an override show them.
  The key `note:` is taken (`note: plan amended after gate 3`).
- **Alternatives**: the count on the `tasks:` line (review fixes have none).

## R9. `design-note` is a reason token of phase 6

- **Decision**: `feat.6.design-note[.<size>]=soft|hard`, after the phase's
  size tokens; shown as `implement.design-note…`. A wrong place gets one
  message naming the right one.
- **Rationale**: the same notation and lookup as #161's finding reasons.
  Sizes and reason names are disjoint, so `gate_cfg` can't confuse them.

## R10. An overridden soft gate counts as a stop

- **Decision**: when the coordinator turned a soft story or review-fix line
  into a gate, `step.sh` logs the source's live notes as shown with the
  user's answer.
- **Rationale**: the user saw them there (harness.md says to show them), and
  the spec keeps notes shown at a gate off the PR list.

## R11. Failing checks beside a blocker after `/fix`'s review fixes

- **Decision**: they are not an extra reason there; the who-line logs the
  checks and the digest shows them, as today.
- **Rationale**: `/fix` never stopped on them at this boundary: the test
  phase that follows judges them. The blocker stops either way.

## R12. A bug that becomes a security bug loses its logged note text

- **Decision**: at a `/fix` `1 Assess` boundary whose report parsed and whose
  risk area passes `security_bug`'s test (names security, or is missing), the
  commit first runs `state.sh redact-notes <state file>`: the text of every
  `    - note: ` and `    - note shown: ` line of the Log becomes `(security
  bug: text removed)`. `review-summary` never prints or compares such a line;
  a notes entry holding them is listed as a count-only entry.
- **Rationale**: notes logged while the risk area was `none` or `data` stay
  in a file the PR commits (FR-018, SC-004). Nothing is committed to git
  before the ship phase, so rewriting the file is enough. `state.sh` is the
  Log's only writer, hence a subcommand there. The count stays because the PR
  list keeps every note no gate showed (R6).
- The risk area is read from the report, not by calling `security_bug`: the
  Log gets the assessment's facts only when the gate passes, so before that
  the function would take every hard assess gate for a security one.
- The redaction goes before the new Log lines and is idempotent: a write
  that fails after it leaves no text behind, and the retry does it again.

## R13. A note is a code span in the PR body

- **Decision**: `review-summary` replaces each backtick of a note's text with
  `'` and puts the text between one pair of backticks. The Log keeps the
  text as it is, and duplicates are found on the Log's text.
- **Rationale**: GitHub reads no HTML comment, closing keyword or `@name`
  inside a code span, and without inner backticks the text can't end it.
- **Alternatives**: escape each construct (a list that is never complete).

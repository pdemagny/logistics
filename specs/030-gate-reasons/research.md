# Research: gates set per reason

Decisions beyond the spec, each with its reason. Nothing was left
`NEEDS CLARIFICATION`.

## R1. The Gates field keeps numeric cells; finding reasons extend them

- **Decision**: the state file's `- Gates:` tokens stay
  `<skill>.<n>[.<size>]=<v>` for the size reason (unchanged), and gain
  `<skill>.<n>.<reason>[.<size>]=<v>` for a finding reason, `<n>` being the
  code-review gate (`feat` 7, `fix` 4). The parser maps phase names to
  numbers; nothing downstream reads a name.
- **Rationale**: the spec's constraint (FR-024: the parser keeps mapping
  names to the numeric cells `step.sh` reads; `canon_gates` gains the
  finding-reason cells). Size tokens unchanged means `gate_cfg`,
  `in_force`, `size_gate`, `gate3_stops`, `phase2-mode` and every existing
  `tests/step` gates case keep working, and a running state file stays
  valid. Sizes and reason names are disjoint, so `feat.7.large=hard` and
  `feat.7.bugs=hard` can't be confused, and `gate_cfg`'s `" feat.7="`
  lookup never matches a reason token.
- **Alternatives**: an explicit `feat.7.size=hard` token (rewrites every
  size-gate path and fixture for nothing); names in the field
  (`feat.code-review.prose=soft`: `step.sh` would need the name table,
  against FR-024).

## R2. Canonical order of the tokens

- **Decision**: phases ascending; within a phase the size reason first
  (one plain token, or size tokens small, medium, large), then the finding
  reasons in the fixed order `bugs spec standards security performance
  cuts readability prose disagree bug-skip judgement criterion`, each one
  plain token or size tokens in size order; `auto` left out; `none` when
  nothing is left. Reason tokens only on `feat.7` and `fix.4`; `criterion`
  only on `feat.7`.
- **Rationale**: one value per configuration, so `state.sh init` and
  `step.sh` can refuse anything else (the 020 rule), and the tests compare
  strings.

## R3. The phase line takes a block of reasons or one flow line

- **Decision**: a phase line (`<phase>:`, indent 4) has no value and its
  reasons on the lines below (indent 6), or a one-line flow mapping of
  reasons, `code-review: { size: hard, prose: soft }`, whose values are a
  word or one nested size mapping (`implement: { size: { large: soft } }`).
  Pairs split at the commas outside braces. Both forms on one phase are
  refused.
- **Rationale**: the spec's refusal hint must make the migration a
  one-line edit (`feat: { 7: hard }` → "write `code-review: { size: hard
  }`"; `6: { large: soft }` → `implement: { size: { large: soft } }`): the
  replacement line must parse. One nesting level is all the hints need.
- **Alternatives**: block form only (the hint would be a two-line edit,
  against the spec); a general flow parser (YAML beyond what the spec
  allows).

## R4. Indentation 6, and hyphenated keys

- **Decision**: indentation 0, 2, 4 or 6; 6 only for a reason line under a
  gates phase (anywhere else: `<key> outside a gates phase`). `RE_KEY`
  becomes `^( *)([a-z0-9][a-z0-9-]*):(.*)$` so `code-review`,
  `design-review` and `bug-skip` are keys; the tracker and tdd keys are
  unaffected.
- **Rationale**: the brief's example nests four levels; the parser reads
  only fixed indents today.

## R5. Refusal messages and their hints

- **Decision**: one message per row of [contracts/config.md](contracts/config.md),
  after `.logistics.yml line <n>: `. A phase number names its replacement
  per skill with the line's value moved under `size:`, rendered from the
  parsed value (`hard`, `{ large: soft }`), never echoed raw; a value that
  doesn't parse shows `<value>`. Keys are echoed only after matching
  `RE_KEY` (lowercase letters, digits, hyphens), values only once
  validated: the config stays untrusted data.
- **Rationale**: FR-018/FR-019 and tracker.sh's existing rule (nothing
  from inside a value echoed but a validated key).

## R6. "Gates in force" by phase name: tracker.sh renders it, preflight carries it

- **Decision**: `tracker.sh gates <skill>` prints one line, `tracker:
  gates none` or `tracker: gates <tokens> | <shown>`, `<shown>` being the
  same cells by phase name with the size reason written: `plan.size=hard
  implement.size.large=soft code-review.prose=soft
  code-review.bugs.large=hard`. `preflight.sh` emits `gates: <tokens>`
  (unchanged, for `S init`) and a new `gates shown: <shown>` line right
  after it, only when not `none`. The coordinators show `gates shown:` in
  the "Gates in force" line.
- **Rationale**: FR-017. The name table lives once, in tracker.sh (the
  parser); preflight splits one line; the coordinators carry two values
  as they carry one today.
- **Alternatives**: preflight maps numbers to names (a second copy of the
  table); the coordinator translates (it never reads data, principle I).

## R7. Not-met acceptance criteria become findings `A1…`

- **Decision**: on `/feat`, each `not met` criterion of lens 7a becomes a
  merged finding with id `A<n>`, section `Acceptance`, rec `user apply
  (criterion not met)` and why `criterion`; it is printed, logged, picked,
  left (`fix A1`, `leave A1`) and sent to the fix-mode implementer like any
  finding. The `criterion not met: <criterion>` gate reason goes. Print
  order `B S A P C R W [std] D`; apply order `B S A [std] C P R W D`.
  `/fix` collects none (it has no spec criteria; `criterion` is refused
  there).
- **Rationale**: FR-014 sends a criterion to the implementer as a fix and
  FR-002 has "ok" take its leaning, which needs a handle the answer, the
  Log and the owed-fixes reader (`log_apply`) already use: an id. Without
  one, `log_apply` could not rebuild the fixes on resume.
- **Alternatives**: keep the reason line and append the criteria to the
  fixes on "ok" (no `leave`, no resume path).

## R8. Stop reasons at code review

- **Decision**: three finding reasons replace `<ids> need you`, `<id>
  security` and `criterion not met: <c>`:
  - `<ids> need their own answer`: the never-configurable kinds (a Security
    finding leaning `skip`, a finding with no valid recommendation);
    always added, whatever the size reason;
  - `<key>: hard (<ids>)`: one per written `hard` key that matched, in key
    order, a finding listed under each key it matched;
  - `<ids> need you`: decisions the default stops.
  The last two, as today's finding reasons, only when the size reason is
  not in force on `/feat` (on `/fix` always).
- **Rationale**: the coordinator must know which findings "ok" covers;
  the reason tells it without reading the rules. The words avoid the
  phrases `mise run lint` bans from the skills and harness.

## R9. Disagreements: the earliest apply wins

- **Decision**: rule 2 compares leanings first: on the same spot and
  section, the same leaning (and, for apply, the same fix) is one finding,
  the later dropped and the earlier kept with its why (FR-026). Rule 3
  then pairs, among findings with a valid rec, only a leaning split or two
  applies with other fixes. Each is a `disagree` decision. A finding leans `apply` when its
  own rec leans apply and no earlier partner (collection order: lens 7a…7f,
  then report order) leans apply; every other one leans `skip`. Recs:
  `user apply (reviewers disagree)` / `user skip (reviewers disagree)`.
  The record's why (FR-016 wording): the taken finding and its partners
  read `reviewers disagree: apply taken over <lens>'s skip (<its why>)`
  (partner leaned skip) or `reviewers disagree: <lens>'s fix taken,
  <lens>'s not` (partner leaned apply). A cluster always holds an apply
  (two skips merge under rule 2), so there is no all-skip wording.
- **Rationale**: FR-014 for a pair, extended to three or more on one spot
  without a precedence table. Reviewers that agree on the outcome add no
  stop (the feature removes stops, it doesn't add them). Each lens has one
  report in today's groups, so a code-review disagreement is rare (the
  existing fixture forces it with a third report); "earlier lens" is
  collection order.
- **Alternatives**: comparing raw recs as today (two skips with other
  whys, or `apply` and `user apply` with one fix, would stop as a
  disagreement).

## R10. A Security finding is "left unfixed" when it leans skip

- **Decision**: any Security finding whose leaning is `skip` (its own
  `skip`, a `user skip`, a disagreement's not-taken half) needs its own
  answer; rule 6 (Security `skip` → `user`) goes, the finding keeps its
  `skip (<why>)`.
  A Security fix taken without a stop that the fix-mode implementer
  reports `reverted` is left unfixed too: `dec_fixes` stops the review
  fixes on it with `<ids> need their own answer` (FR-025).
- **Rationale**: FR-003/FR-013, read conservatively: never a silent skip
  of a security finding, at the gate or after the fixes.

## R11. The record is written at a soft gate

- **Decision**: at a soft code-review gate, one `    - decided: …` sub-line
  per decision resolved `soft`, after the finding sub-lines; a plain
  Security `apply` gets none (its `auto-applied` entry and finding
  sub-line already list id, file and title). Every Security `decided:`
  line has today's Security form, no why (as `fsub`). `state.sh
  review-summary` prints the `decided:` ids once, in a `**Decided without
  asking**` group after `**Applied without asking**`, only when there is
  one (existing goldens unchanged), and leaves them out of the Applied and
  Not applied groups; a reverted one reads `reverted (<why>)`. At a hard
  gate the user's answer and the `outcome:` sub-line are the record, as
  today.
- **Rationale**: FR-016 lists what was decided *without the user*; at a
  hard gate the user saw every finding. The PR body's code review part is
  `review-summary`'s output (ship.sh), so one reader covers it. A
  `decided:` line for a plain Security `apply` would repeat the Applied
  list for the same id. `log_apply`, `log_ids`, `rejected_lines` and
  `review-summary` skip `decided:` sub-lines (both forms) as finding
  lines.

## R12. Design review unchanged

- **Decision**: `merge_rules 1` keeps today's rules, the old rec pattern
  (`apply | skip (<why>) | user (<why>)`) and `user (reviewers disagree)`;
  a design `user` finding still needs its own answer.
- **Rationale**: spec Out of scope. `user (<why>)` from a code reviewer is
  now an invalid rec (no leaning): it needs its own answer.

## R13. Earlier specs' contracts unedited

- **Decision**: `specs/013-…`, `specs/020-…` stay as written; this
  feature's contracts amend them, as 020 amended 013.

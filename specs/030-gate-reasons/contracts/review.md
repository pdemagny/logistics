# Contract: the code-review gate (step.sh, state.sh review-summary)

Amends 013's merged-list rules (data-model.md, Merged list) and gate table
for `/feat` 7 and `/fix` 4. `/feat` 4 (design review) is unchanged.

## The reviewer's `rec` (feat-code-reviewer)

`apply` | `skip (<why>)` | `user apply (<why>)` | `user skip (<why>)`,
last on the finding line. `step.sh`: `REC_CODE_RE='^(apply|skip
\(.+\)|user (apply|skip) \(.+\))$'`; the design pattern stays `REC_RE`.

## Merging (`merge_rules 0`), per kept finding

| Rule | When | Final rec | Why | Record why |
|---|---|---|---|---|
| 2 | same spot and section, and either the same raw rec and fix as today, or other report or lens and the same leaning (for `apply`, also the same fix); a high-confidence Bugs skip is never dropped under a finding that is not one | (the later dropped; the earlier kept with its rec and why) | | |
| 3 | same spot and section, other report or lens, both recs valid, leanings split (one apply, one skip) or both apply with other fixes | `user apply (reviewers disagree)` for the earliest apply-leaning one of its pairs, `user skip (reviewers disagree)` for the others | `disagree` | research R9 |
| 4 | Bugs, `confidence: high`, `skip (<w>)` | `user skip (<w>)` | `bug-skip` | `bug-skip: reviewer's skip kept (<w>)` |
| 5 | rec not matching, missing or not last | `user (no valid recommendation)` | (none: no leaning) | |
| — | `user apply (<w>)` / `user skip (<w>)` as written | as written | `judgement` | `<w>` |
| — | each `not met` criterion (`/feat`, lens 7a) | `user apply (criterion not met)`, id `A<n>`, section `Acceptance` | `criterion` | `criterion not met: sent to the implementer` |
| — | anything else | as written | (plain) | |

Rule 6 is gone: a Security `skip (<w>)` stays as written. Leaning: `apply`
and `user apply` lean apply, `skip` and `user skip` lean skip, rule 5
none. A finding with a why is a **decision**.

Across reports or lenses, rule 2 compares leanings, not raw recs:
`merge_rules 0` computes each finding's leaning from its raw rec
(`lean_of`) before rule 2, so `skip (a)` and `skip (b)`, or `apply` and
`user apply (<w>)` with one fix, on one spot from two reviewers are one
finding (the earlier, with its why), never a `disagree`. Within one
report, and for two findings with no leaning, they merge only on
identical rec and fix (today's rule 2): two distinct findings from one
reviewer stay two, and a Security skip or a bug-skip is never dropped
under a finding of another kind. A golden covers both merges, the split
that stays a disagreement, and two distinct same-report skips.

## Resolution at the gate (`resolve_code`)

Cell of reason `r`: token `<skill>.<n>.<r>.<size>`, else
`<skill>.<n>.<r>`, else `auto`; `<n>` 7 (`feat`) or 4 (`fix`), `<size>`
the run's size. Section key of a finding: its section lowercased (none for
`Acceptance`); why key: its why.

Per finding, first match wins:

1. **own**: no leaning, or section Security leaning skip → reason
   `<ids> need their own answer`, always (whatever the size reason or any
   key).
2. **hard**: its section key's cell is `hard`, or (a decision) its why
   key's cell is `hard` → reason `<key>: hard (<ids>)`, one per key in R2's
   order, the finding listed under each key it matched.
3. **soft**: a decision whose section or why cell is `soft` → its leaning
   is taken; recorded on a `decided:` line.
4. **default**: a decision → reason `<ids> need you`; a plain finding goes
   on (a plain Security `apply` is listed in `auto-applied`, no `decided:`
   line).

Reasons of 2 and 4 are added as today's finding reasons were: on `/feat`
only when the size reason is not in force, on `/fix` always. So on `/feat`,
while the size reason holds (`size: hard`, `gates: hard`, a large run),
no `<key>: hard` or `need you` reason is listed: the gate shows each
`finding:` line with its final rec and no resolution reason (FR-015);
`need their own answer` is still listed. Order of the
reasons: `/fix`'s risk-area reasons, the size reason and `gates: hard`
(`size_gate`, unchanged: `size: hard` = `7: hard` / `4: hard` of 020),
`need their own answer`, `need you`, the `<key>: hard` ones.

## Lines printed and logged

- `counts: <n> findings, <a> to apply, <s> skipped[; untested: …]`: `<a>`,
  `<s>` count the leanings.
- `finding: <id> <Section> — <body> — rec: <final rec>`; an `A` finding:
  `finding: A1 Acceptance — <criterion> — not met (<why>) — rec: user
  apply (criterion not met)`.
- Soft gate: `- [x] <N> Code review [soft] — auto-applied <apply-leaning
  ids | none>[; skipped <id> (reviewer: "<why>"), …][; untested: …][;
  gates: soft]`, `<why>` the rec's parenthesis (`user skip (x)` → `x`);
  the finding sub-lines as today; then, in print order, one `decided:`
  sub-line per decision resolved `soft` (rule 3 of the resolution) and for
  nothing else (a plain Security `apply` is in `auto-applied` with its
  finding sub-line, which is its record):
  - `    - decided: <id> <Section> — <why key> — <fixed | left> — <record why>`
  - every `decided:` line for a Security finding (only a decision can be
    resolved soft, and a Security one leaning skip is own, so it is always
    `fixed`): `    - decided: <id> <file | -> — <title> — fixed`, no why
    key, no record why, the same rule `fsub` applies to the finding
    sub-lines (FR-016: no exploit detail).
- Hard gate: `- [x] <N> Code review [hard] — <reasons>`, sub-lines as
  today, no `decided:` line.

Example (small, `prose: soft` and `security: soft`, nothing else
written; S1 a plain `apply`, S2 a `user apply (<why>)`):

```text
- [x] 7 Code review [soft] — auto-applied B1, S1, S2, W1
    - B1 src/a.sh:3 — off by one — rec: apply
    - S1 src/b.sh — token logged
    - S2 src/c.sh — secret in argv
    - W1 docs/x.md:4 — "Seamlessly": filler — rec: user apply (the wording is the author's voice)
    - decided: S2 src/c.sh — secret in argv — fixed
    - decided: W1 Prose — judgement — fixed — the wording is the author's voice
```

A tests/step case runs exactly this `security: soft` and Security `user
apply (<why>)` and checks the why text is in neither the Log nor the
`review-summary` output.

## After the review fixes (`dec_fixes`)

When the latest code-review line is `[soft]` and the fix-mode
implementer's `Fixes (fix mode)` reports an `S` id of its `auto-applied`
list (a plain Security `apply` or a Security decision resolved soft)
`reverted (<why>)`, `dec_fixes` adds the reason `<ids> need their own
answer` and the review-fixes gate stops (hard), for both skills. An `S` id
the user picked at a hard gate adds nothing (the user saw it). The answers
are that gate's today: `approved` leaves it unfixed, logged with the
user's words; `changed` (`/feat`) reruns the fixes; `back to`, `stop`.
One tests/step case: a soft gate with `S1` auto-applied, the implementer
reports `S1 → reverted (x)`, the gate stops with `S1 need their own
answer`.

## Answers at a code-review gate

- `approved` / `changed` ("ok"): picks every apply-leaning finding not
  left, rejects every skip-leaning one not picked `(as recommended)`.
- `fix <id>` / `leave <id>` override one finding; `picked <ids>` as today.
- An own finding (rule 1) not named by `fix`/`leave` → `refused: <ids>
  need an answer` (main answers but `back to`, `skip`, `stop`), at every
  size. No other finding needs its own answer.
- Design gates: unchanged (every `user` finding needs its own answer).

## `state.sh review-summary <state file> <phase>`

`decided:` sub-lines of the outcome line are skipped as finding text and
printed, after `**Applied without asking (reviewer's recommendation)**`'s
items and only when there is one, as below. Their ids are printed once,
in that group: they are left out of the Applied and Not applied groups
(`auto-applied` and `skipped` items), so a plain Security `apply` (no
`decided:` line) stays in the Applied group. A `decided:` item whose id
has a `<id> → reverted (<why>)` entry in the fixes lines reads `reverted
(<why>)` in place of `fixed`, as g1 items move to g3r today.

```text
**Decided without asking**
- S2 src/c.sh — secret in argv — fixed
- W1 Prose — judgement — fixed — the wording is the author's voice
```

A `dropped:` id is left out there too. Everything else is unchanged. One
tests/state golden has a reverted `decided:` item.

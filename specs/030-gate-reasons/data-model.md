# Data model: gates set per reason

| Entity | Where it lives | Written by | Read by |
|---|---|---|---|
| Gate setting | `.logistics.yml`, `gates.<skill>.<phase>.<reason>: <value>` (block) or `gates.<skill>.<phase>: { <reason>: <value>, … }` | the user, pushed to `origin/<default>` | `tracker.sh gates <skill>` at setup |
| Setup lines | `gates: <tokens> \| none`, `gates shown: <shown>` | `preflight.sh` (from tracker.sh's one line) | the coordinator: shows `gates shown:`, passes `gates:` to `S init` |
| Gates field | state header `- Gates: <tokens> \| none` | `state.sh init` | `step.sh` |
| Finding (merged) | `step.sh` arrays, per call | `merge_code` | `review_gate`, `review_answers`, `review_outcome` |
| Decision record | `    - decided: …` sub-lines under a soft code-review gate line | `step.sh` | the user (state file), `state.sh review-summary` (PR body) |

## Phase, reason, cell

- **Phase**: `feat` `specify` 2, `plan` 3, `design-review` 4, `tasks` 5,
  `implement` 6, `code-review` 7; `fix` `assess` 1, `fix` 2, `test` 3,
  `code-review` 4. Ship is no phase of the notation.
- **Reason**: `size` (every phase); on `code-review` the section keys
  `bugs spec standards security performance cuts readability prose` and the
  why keys `disagree bug-skip judgement criterion` (`criterion`: `feat`
  only). This is also the canonical order (research R2).
- **Value**: `soft`, `hard`, `auto` or a size mapping; a size left out is
  `auto`.
- **Cell**: (skill, phase number, reason, size). Token `<skill>.<n>[.<reason>][.<size>]=<soft|hard>`, the size reason
  written without a reason part (`feat.3=hard`, unchanged from 020).

```text
Gates: none
Gates: feat.3=hard feat.6.large=soft
Gates: feat.7=hard feat.7.prose=soft feat.7.disagree=hard
Gates: feat.7.bugs.large=hard feat.7.readability=soft feat.7.prose=soft
Gates: fix.1=soft fix.4.security=hard
```

## Finding (code review)

Per kept finding `i` (arrays beside 013's `M_SEC`, `M_LENS`, `M_REC`…):

| Field | Values |
|---|---|
| `M_LEAN` | `apply`, `skip`, empty (no valid recommendation) |
| `M_WHY` | empty (plain), `disagree`, `bug-skip`, `judgement`, `criterion` |
| `M_RWHY` | the record's why (contracts/review.md, Merging) |
| `M_RES` | `own`, `hard`, `soft`, `stop`, `go` (set by `resolve_code` at a gate) |
| `M_HK` | the written `hard` keys it matched |

- Section `Acceptance`, id `A<n>`: a not-met criterion (`/feat`).
- A **decision** has a why. **Own** findings (no leaning; Security leaning
  skip) need their own answer whatever the configuration.
- Design findings (`merge_rules 1`) keep 013's fields; their `M_LEAN` is
  `apply` for `apply`, `skip` for `skip (…)`, empty for `user (…)`, so the
  answer rules read one field.

### Resolution (state of one finding at a gate)

```text
lean empty, or Security and lean skip   → own   (stop; fix/leave required)
any matched key written hard            → hard  (stop; "ok" takes the leaning)
decision, a matched key written soft    → soft  (leaning taken; decided: line)
decision                                → stop  (need you; "ok" takes the leaning)
plain                                   → go    (Security apply: in auto-applied, no decided: line)
```

Before rule 2, `lean_of` sets each finding's leaning from its raw rec, so
rule 2 drops a later finding on the same spot and section from another
report or lens with the same leaning (and, for apply, the same fix), or
with the same rec and fix; rule 3 pairs only leaning splits
and applies with other fixes (contracts/review.md, Merging).

## Decision record

Only for a decision resolved `soft`: `<id>`, section, why key, what was
done (`fixed` for an apply leaning, `left` for skip) and the record why;
a Security item (any Security decision resolved soft) is id, file and
title and `fixed`, with no why key and no record why. Written at a soft
gate only; on resume and at ship it is read back from the Log, never
recomputed. A plain Security `apply` has no record: its `auto-applied`
entry and finding sub-line list it. In the PR body, `review-summary`
prints a record's action as `reverted (<why>)` when the fixes lines say
`<id> → reverted (<why>)`, and prints its id only in the Decided group.

## Log lines (new or changed)

| Line | When |
|---|---|
| `- [x] <N> Code review [hard] — …; <ids> need their own answer…` | an own finding |
| `- [x] <N> Code review [hard] — …; <key>: hard (<ids>)` | a written hard key matched |
| `- [x] <N> Code review [hard] — …; <ids> need you` | a default decision (now including `A` ids) |
| `    - decided: <id> <Section> — <why> — <fixed\|left> — <record why>` | a decision resolved soft, at a soft gate |
| `    - decided: <id> <file> — <title> — fixed` | a Security decision resolved soft, at a soft gate (never a plain Security apply) |
| `- [x] <N> review fixes [hard] — …; <ids> need their own answer` (`/fix`: `<N> implementer`) | an `S` id auto-applied at a soft code-review gate comes back `reverted` |

Gone: the reasons `<id> security` and `criterion not met: <criterion>`
on code-review gates. Readers: `log_ids` takes `A` ids
(`^([ABSPCRDW]|\[std\])[0-9]+$`); `log_apply`, `apply_ord`, `merge_ids`
know group `A`; `review-summary` skips `decided:` as finding text, prints
it once in its own group (leaving those ids out of Applied and Not
applied) and marks reverted ones.

# Quickstart: validating gates set per reason

All offline, from the worktree root. Contracts:
[config.md](contracts/config.md), [review.md](contracts/review.md),
[prompts.md](contracts/prompts.md).

## 1. The parser and its refusals

`mise run test:tracker`. Expect:

- the brief's example (`plan: size: hard`, `implement: size: { large: soft
  }`, `code-review` with `prose`, `readability`, `bugs` per size,
  `disagree`; `fix` `assess`, `code-review`) gives `tracker: gates
  feat.3=hard feat.6.large=soft feat.7.bugs.small=soft … | plan.size=hard …`;
- the flow line `code-review: { size: hard }` and `implement: { size: {
  large: soft } }` parse to the same cells as their block form;
- each row of config.md's error table refused with its line: `7: hard`
  under `feat` names `code-review: { size: hard }`, `4: hard` names
  `design-review` under `feat` and `code-review` under `fix`, `6: { large:
  soft }` names `implement: { size: { large: soft } }`; a scalar on a
  phase, a finding key under `design-review` or `plan`, `criterion` under
  `fix`, an unknown key, an unknown value each refused.

## 2. Setup

`mise run test:preflight`: `gates:` and `gates shown:` from the stub's
line; with the real tracker.sh, each refused form stops setup with
`stop: origin/main:.logistics.yml line <n>: <message>` and no `gates:`
line; no file on origin still gives `gates: none` and no `gates shown:`.

`mise run test:state`: `state.sh init` takes `Gates=feat.7=hard
feat.7.prose=soft`, refuses `feat.6.prose=soft`, `fix.4.criterion=soft`,
reasons out of order, a plain and a size token for one reason;
`review-summary` prints the `**Decided without asking**` group from
`decided:` sub-lines, those ids in no other group, a reverted one as
`reverted (<why>)`, and nothing new without them.

## 3. The review gate

`mise run test:step`. Expect, each on a fixture of reports and a `Gates:`
field:

- no field: plain `apply`/`skip` and a Security `apply` → soft, the
  Security fix in `auto-applied` with its finding sub-line, no `decided:`
  line;
- `feat.7.security=soft` and a Security `user apply (<why>)` → soft, its
  `decided:` line in the Security form; the why text in neither the Log
  nor `review-summary`'s output;
- a soft gate with `S1` auto-applied and the implementer's `S1 → reverted
  (x)` → the review fixes stop with `S1 need their own answer`;
- a `user apply` finding → hard, `<id> need you`; `answer: approved`
  alone fixes it;
- a finding with an invalid rec, or a Security `skip` (also with
  `feat.7.security=soft`) → hard, `<id> need their own answer`;
  `approved` alone refused (`need an answer`) until `fix`/`leave` names
  it;
- `feat.7.prose=soft` and a `judgement` Prose finding → soft, decided and
  logged; with `feat.7.judgement=hard` added → hard, `judgement: hard
  (W1)`;
- `feat.7.readability=soft feat.7.disagree=hard` and a disagreement in
  Readability → hard, `disagree: hard (…)`;
- `feat.7.security=hard` and a Security `apply` → hard, `security: hard
  (S1)`;
- `feat.7.large=soft feat.7.bugs.large=hard` and a plain bug: small
  soft, large hard with `bugs: hard (B1)`;
- disagreements: `apply` vs `skip` → the apply one `user apply (reviewers
  disagree)`; two `apply` with other fixes → the earlier one's fix taken,
  the record why naming both lenses; two `skip` with other whys, or
  `apply` and `user apply (<why>)` with one fix → one finding (the
  earlier), no `disagree`;
- `feat.7=hard` on small → hard with `gates: hard`, every finding with its
  final rec, no `<key>: hard` or `need you` reason (a `need their own
  answer` one still listed); `fix.4=hard` lists them;
- a not-met criterion → `A1`, `A1 need you`; `approved` sends it to the
  fix-mode implementer; `feat.7.criterion=soft` → soft and sent.

## 4. Everything else

`mise run lint`, `mise run test:apm` and every `mise run test:*` pass; no
fixture or doc example writes a phase number or a phase scalar:
`grep -rnE "^ {4}[0-9]+:|'    [0-9]+:" docs README.md tests` finds only
`tests/tracker`'s and `tests/preflight`'s refusal cases.

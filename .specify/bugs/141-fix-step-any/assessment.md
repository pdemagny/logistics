# Bug Assessment: /fix phase 2 turns every deviation into a size-increase gate

- **Slug**: 141-fix-step-any
- **Created**: 2026-12-08
- **Source**: pdemagny/logistics#141 (https://github.com/pdemagny/logistics/issues/141, read with `gh issue view`; host github.com, allowlisted)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

pdemagny/logistics#141, "fix(step): any /fix phase 2 deviation raises the size, so most runs stop at a size gate the user declines".

Summary: `/fix` phase 2 stops at a hard gate `size increase: <size> → <next> (deviations)` whenever the implementer's report lists any item under `Deviations (bug mode)`. Across 25 `fix.md` trails, 13 list deviations and none called for a larger size: a different technique, reshaped tests or goldens, a doc or CI line outside the assessment's file list, choices the user already made. Expected: only a deviation that changes the bug's scope raises the size and stops; implementation details are counted in the soft phase 2 line and the run goes on to phase 3. The report proposes labelling each deviation `scope:` or `detail:` in the implementer's report, raising the size only for `scope:` items, and treating an unlabelled item as unparsable (reformat path).

## Symptom

After a fix that differs from the assessment in any way, however small, `step.sh` makes phase 2 a hard gate with a one-step size increase (or `deviations` at large), and the user almost always answers "keep the size". Expected: implementation details keep phase 2 soft; only a scope change raises the size.

## Reproduction

1. Copy `tests/step/` into a scratch tree under the temp dir with `.apm` linked to the worktree's (so `run.sh` drives the worktree's `step.sh`).
2. In the scratch copy, replace `Deviations (bug mode): none` in `fixtures/agents/implementer/bug-pass.md` with one detail-level item (`- reshaped the golden instead of adding a new case (a detail, no scope change)`); everything else stays passing (status `applied`, checks pass, slug ok).
3. Run `bash <scratch>/tests/step/run.sh`.
4. Observed: case `fix 2 soft` fails; `step.sh` prints `hard:` / `- size increase: small → medium (deviations)` instead of the soft line and phase 3's spawn.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:4082` `dec_fix_2()` — lines 4089-4093: any item under `Deviations (bug mode)` adds `size increase: $F_SIZE → $RS (deviations)` (or `deviations` at large); there is no distinction between kinds of deviation. Line 4104's soft log line hard-codes `no deviations`.
- `.apm/skills/feat/scripts/step.sh:1066` — the implementer schema's `Deviations (bug mode)` list field; `validate()` (~1306-1309) checks the bug-mode fields but sets no item format for deviations, so an unlabelled item cannot reach the reformat path today.
- `.apm/skills/feat/references/harness.md:252` *Size changes* — a size increase is always a hard gate, so a gate config that makes `fix.2` soft cannot soften it.
- `.apm/agents/feat-implementer.agent.md:324-325` — the report template's `Deviations (bug mode):` / `- <deviation from the assessment>` gives no rule for what belongs there; `speckit-bug-fix` (its `## Deviations from Assessment`) asks for "any places where the actual fix departed from the proposed remediation", so every small choice is listed.
- `.apm/skills/fix/SKILL.md:334-343` — phase 2's soft line (`applied; no deviations; checks pass`) and the `size increase: … (deviations)` hard reason.
- `docs/develop/workflow/fix.md:74,101` and `docs/develop/workflow/_index.md:278` — describe phase 2 as hard on any deviation.

## Root Cause Hypothesis

`dec_fix_2` treats the presence of any `Deviations (bug mode)` item as a scope change and turns it into a size increase, which the harness makes a hard gate; the implementer's report format carries no information to tell a scope change from an implementation detail, so `step.sh` cannot do better without a format change. An assessment that is actually wrong (wrong root cause, a remediation that does not work) is already caught separately by `Status (bug mode): partial | not-applied` → the `status <value>` hard reason. Confidence: high (code read and reproduced with the step tests).

## Proposed Remediation

**Preferred**: Label each deviation. In `feat-implementer.agent.md` (bug mode), each item under `Deviations (bug mode)` starts with `scope:` or `detail:`; `scope:` only for a fix that changes behaviour or a component that neither the assessment nor the user's answers covered; a different technique, reshaped tests or goldens, an extra doc or CI line, or anything done per the user's answers is `detail:`. In `step.sh`, add `pitem_want 'Deviations (bug mode)' '^(scope|detail): .+$'` to `validate()` (an unlabelled item is unparsable → reformat), and in `dec_fix_2` add the size-increase reason (or `deviations` at large) only when at least one item starts with `scope:`; `detail:` items keep the verdict soft and the soft log line counts them (`applied; <n> deviations (detail); checks pass`, keeping `no deviations` when there are none). Update `fix/SKILL.md` phase 2's soft line and hard reason, the two workflow docs, and `tests/step`.

**Alternatives** (optional):
- Drop the deviations reason from `dec_fix_2` entirely and rely on the `status` reason and phase 3: no format change, but a real scope widening by the implementer would pass silently to test and review.
- Let the gate config (`fix.2` soft) override the size-increase reason: contradicts harness.md's rule that a size increase is always hard, and still stops on every deviation by default.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `.apm/agents/feat-implementer.agent.md`
- `.apm/skills/fix/SKILL.md`
- `docs/develop/workflow/fix.md`
- `docs/develop/workflow/_index.md`
- `tests/step/run.sh`
- `tests/step/fixtures/agents/implementer/bug-hard.md` (its item becomes `scope: …`, keeping the `fix2-hard` goldens)
- new fixtures under `tests/step/fixtures/agents/implementer/` and goldens under `tests/step/expected/`

**Tests to add or update**:
- detail-only deviations → soft, log line `applied; <n> deviations (detail); checks pass`, phase 3's spawn printed;
- one `scope:` item → hard `size increase: small → medium (deviations)` (and `deviations` at large);
- an unlabelled deviation item → unparsable, reformat 1 of 1;
- existing `fix2-hard`, `gates-fix2-hard*` keep passing with the relabelled fixture.

## Risks & Considerations

- Report format change: the agent, `step.sh`, `tests/step`, `fix/SKILL.md` and the docs must change together (project convention). A coordinator or implementer from an older install produces unlabelled items, which now go to the reformat path rather than a gate.
- The `scope:`/`detail:` split relies on the implementer's judgement; a scope change mislabelled `detail:` passes to phase 3 soft. Phase 3 (test) and phase 4 (review) still see fix.md's full deviations list.
- The soft log line's wording changes; `tests/state` fixtures hold historic `no deviations` lines, which stay valid since the no-deviation wording is unchanged.

## Open Questions

- [NEEDS CLARIFICATION: should the `scope:`/`detail:` label also be written in fix.md's `## Deviations from Assessment` section, or only in the implementer's report?] Recommended: only in the report; fix.md stays in the extension's own format.
- [NEEDS CLARIFICATION: when a report mixes `scope:` and `detail:` items, should the hard gate name only the scope items?] Recommended: the reason stays `size increase: … (deviations)`; the gate summary names the `scope:` items and counts the `detail:` ones.

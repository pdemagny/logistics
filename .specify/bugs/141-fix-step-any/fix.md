# Bug Fix: /fix phase 2 turns every deviation into a size-increase gate

- **Slug**: 141-fix-step-any
- **Fixed**: 2026-12-08
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

The implementer now labels each `Deviations (bug mode)` item in its report `scope:` or `detail:`. `step.sh` raises the size at `/fix` phase 2 only for a `scope:` item. `detail:` items keep the gate soft and are counted in the soft Log line. An unlabelled item is unparsable, so the report goes to the reformat path.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `validate()`: `pitem_want 'Deviations (bug mode)' '^(scope\|detail): .+$'`; `dec_fix_2`: size increase (or `deviations` at large) only when an item starts with `scope:`; soft line `applied; <n> deviations (detail); checks pass`, still `no deviations` when there are none |
| `.apm/agents/feat-implementer.agent.md` | modified | bug mode step 4: what `scope:` and `detail:` mean (fix.md's section stays unlabelled); report template item `- <scope \| detail>: <deviation from the assessment>` |
| `.apm/skills/fix/SKILL.md` | modified | phase 2: the soft line's `<n> deviations (detail)` form; the hard reason names each `scope:` deviation and counts the `detail:` ones |
| `docs/develop/workflow/fix.md` | modified | the phase table and the Fix gate: hard on a scope deviation only, with what the labels mean |
| `docs/develop/workflow/_index.md` | modified | `fix.2` row: `` `scope:` deviations (size increase) `` (outside the sizes markers) |
| `tests/step/run.sh` | modified | four new cases (detail only, scope at small, scope at large, unlabelled item) |
| `tests/step/fixtures/agents/implementer/bug-hard.md` | modified | its item becomes `scope: touched a second file`; the `fix2-hard` and `gates-fix2-hard*` goldens are unchanged |
| `tests/step/fixtures/agents/implementer/bug-detail.md` | added | two `detail:` items, otherwise passing |
| `tests/step/fixtures/agents/implementer/bug-scope.md` | added | one `detail:` and one `scope:` item, otherwise passing |
| `tests/step/fixtures/agents/implementer/bad-deviation.md` | added | one unlabelled item |
| `tests/step/expected/fix2-detail.{in,out,log}`, `fix2-scope.{out,log}`, `fix2-scope-large.{out,log}`, `fmt-impl-bad-deviation.{out,log}` | added | goldens for the new cases |

## Diff Highlights (optional)

```bash
pitems 'Deviations (bug mode)'
for v in ${IT[@]+"${IT[@]}"}; do
  if [[ $v == scope:* ]]; then ns=$((ns + 1)); else nd=$((nd + 1)); fi
done
if (( ns )); then
  size_rank "$F_SIZE"
  ...
```

## Tests Added or Updated

- `tests/step/run.sh` "fix 2 soft: detail deviations only" (`fix2-detail`): soft, Log `- [x] 2 Fix [soft] — applied; 2 deviations (detail); checks pass`, phase 3's spawn printed
- `tests/step/run.sh` "fix 2 hard: a scope deviation raises the size" (`fix2-scope`): hard, the only reason is `size increase: small → medium (deviations)`
- `tests/step/run.sh` "fix 2 hard: a scope deviation at large" (`fix2-scope-large`): hard, reason `deviations`
- `tests/step/run.sh` "format: a deviation with no scope: or detail: label" (`fmt-impl-bad-deviation`): reformat turn, `unparsable: 2-fix.md: line 11 (Deviations (bug mode)) — an item outside its format`, `reformat 1 of 1` logged
- the existing `fix2-hard`, `gates-fix2-hard` and `gates-fix2-hard-approved` cases pass unchanged with the relabelled `bug-hard` fixture. "every gate-row fixture parses" covers the new `bug-*` fixtures.

## Local Verification

- Commands run: `UPDATE=1 bash tests/step/run.sh` → wrote only the new goldens, no existing one changed (reviewed by hand); `mise run test:step` → all cases pass; `shellcheck .apm/skills/feat/scripts/step.sh tests/step/run.sh` → clean; `mise run lint` → pass
- Manual checks: read every new golden against the assessment's expected outputs

## Deviations from Assessment

## Follow-ups

- The checked-out install's `step.sh` (outside this worktree) keeps the old rule until this ships. A report with labelled items still parses there, and any item still raises the size.

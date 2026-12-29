# Bug Fix: /fix ship fixes get the assessment's answers and assumptions

- **Slug**: 185-fix-step-fix
- **Fixed**: 2026-12-29
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

The implementer that applies the user's changes at a blocked `/fix` ship now gets the assessment's answers and assumptions, like every other implementer of the run. The user's instruction wins over them; the report names what it overrides by number, and that is no blocker. This is the preferred remediation.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `spawn_ship_fixes` reads both lists in `/fix`; `kept_lists` prints them for it and for `spawn_fixes` |
| `.apm/agents/feat-implementer.agent.md` | modified | the Ship fixes rule: instructions win, reported as `applied (overrides …)` |
| `.apm/skills/fix/SKILL.md` | modified | phase 5: what the inputs carry and what to tell the user |
| `docs/develop/workflow/fix.md`, `docs/use/run/fix-a-bug.md` | modified | the ship fixes follow the lists, the user's words win |
| `specs/034-assess-reasons/` (`spec.md`, `data-model.md`, `contracts/gates.md`, `contracts/prompts.md`) | modified | the contract no longer limits the lists to the review fixes |
| `tests/step/run.sh` | added tests | see below |

## Tests Added or Updated

- `tests/step/run.sh`, "assess: the ship fixes": both lists beside the instructions and the hits after `changed`, a resume, `back to 5` and a resume again; a report that overrides an assumption goes on to phase 3 and is logged.
- `tests/step/run.sh`, "a security bug's ship fixes": the same from the private file, with no text in the state file.
- `tests/step/run.sh`, "a security bug's ship fixes, the private file: …": deleted or one line cut gives the existing error and no spawn.

## Local Verification

- Before the fix, the first new test failed: the implementer's answers were missing. The run stops at its first failure, so the security cases were not run on the unfixed script.
- Commands run after the fix: `mise run lint`, `test:apm`, `test:step`, `test:state`, `test:ship`, `test:preflight`, `test:trail`, `test:sizes`, `test:tracker`, `test:spec-number`, `test:story`, `test:measure` → all pass.
- No golden file changed, `/feat`'s included.

## Deviations from Assessment

- `specs/034-assess-reasons/contracts/prompts.md` was updated too: it states the implementer's rule on these lists.

## Follow-ups

- None.

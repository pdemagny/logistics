# Bug Fix: TDD tasker's all-tests-first order loses red runs in compiled languages

- **Slug**: 149-fix-tdd-all
- **Fixed**: 2026-12-11
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

The TDD *Tasker* rule now interleaves each test task right before the implementation task it drives and drops `[P]` between test tasks of one package, so in a compiled language one test's missing symbol no longer blocks the others' red runs. The *Implementer* rules gain a recovery for older or hand-written tasks.md files (write the blocking task's code first or set the blocking test aside; `not run` stays for an environment that cannot run tests), and bug mode writes several tests in one package one at a time.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/references/tdd.md` | modified | *Tasker*: interleaved order, no `[P]` within a package, overrides the template's all-tests-first order; *Implementer*: follow tasks.md's order, recovery rule for a build blocked by another task's symbol; bug mode: one test at a time |
| `.apm/agents/feat-tasker.agent.md` | modified | TDD paragraph restates the interleaved order |
| `docs/use/configure/write-tests-first.md` | modified | Phase 5 and phase 6 bullets describe the new order and the recovery |
| `docs/develop/workflow/feat-phases.md` | modified | TDD paragraph describes the interleaved order |

## Tests Added or Updated

- None: no automated test covers prompt wording; `tests/step` checks only the `Tests (tdd)` item format, which is unchanged.

## Local Verification

- Commands run: `mise run lint` → pass; `mise run test:apm` → pass; `mise run test:step` → pass (all cases).
- Manual checks: none (a TDD `/feat` run on a Go project is out of reach here).

## Deviations from Assessment

- `.apm/agents/feat-implementer.agent.md` left unchanged: its TDD paragraph already points at the *Implementer* rules, where the recovery rule now lives.
- Spec 028 left unchanged, per the user's answer.

## Follow-ups

- Manual check from the assessment: a TDD `/feat` run on a Go project with a story adding several tests to one package should show interleaved tasks and a `red: <failure>` for each new test.

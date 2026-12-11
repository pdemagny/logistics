# Bug Verification: TDD tasker's all-tests-first order loses red runs in compiled languages

- **Slug**: 149-fix-tdd-all
- **Tested**: 2026-12-11
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

After the rebase onto main (db57dae) and the code-review fixes B1 to B3, the rules still no longer produce the order that caused the symptom: the Tasker interleaves each test with the code it drives, a test task is never `[P]` with any other task of its package or module, and the Implementer has a recovery for a build blocked by another task's symbol, in /feat and in bug mode. Lint and every offline suite pass on a fresh run. The end-to-end reproduction (a TDD `/feat` run on a compiled-language project) could not be run here, so the verdict stays partial.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | Read the diff of `tdd.md`, `feat-tasker.agent.md` and the two docs pages against the assessment's symptom and root cause | not-run | A TDD `/feat` run on a compiled-language project is out of reach here; the rules were read instead. Not a run of the symptom |
| Rule review: Tasker (B2) | Read `tdd.md` *Tasker*, `feat-tasker.agent.md` TDD paragraph | pass | "test, its code, next test, its code"; "a test task is never `[P]` with any other task of the same package or module" in `tdd.md`; the agent file says "any other task of its package"; overrides the template's "all tests before code" |
| Rule review: Implementer | Read `tdd.md` *Implementer* | pass | Follows tasks.md order, not `speckit-implement`'s; a build blocked by another task's symbol is neither a red run nor `not run`; `not run` kept for an environment that cannot run tests |
| Rule review: bug mode (B1) | Read the bug-mode "No section" bullet | pass | Several tests in one package: one at a time, each set aside after its red run (moved out or excluded as the conventions allow), fix applied only after every red run, then all restored and run green. The bullet itself no longer says "write that task's code first" |
| Docs (B3) | Read `write-tests-first.md` and `feat-phases.md` diffs | pass | Both describe the interleaved order and the recovery; `not run` is only for an environment that can't run tests (a service not up, no runner) |
| Stale rule text | `grep -rniE` for "all tests first", "tests before code/impl", "test tasks before" over `.apm`, `docs`, `README.md` | pass | Only the new rule text and the recovery note match; shipped spec 028 left as history |
| Lint | `mise run lint` | pass | exit 0 |
| APM | `mise run test:apm` | pass | exit 0 |
| Step tests | `mise run test:step` | pass | "step: all cases pass" |
| Other offline tests | `mise run test:tracker`, `test:ship`, `test:preflight`, `test:trail`, `test:state`, `test:sizes`, `test:story`, `test:spec-number`, `test:measure` | pass | each exit 0 |
| manual TDD /feat run on a Go project (assessment's manual check) | none | not-run | needs a full `/feat` run on a compiled-language project, out of reach in this phase |

## Output Excerpts

```
step: all cases pass
all preflight tests passed
all trail tests passed
all state tests passed
sizes: all cases pass
all spec-number tests passed
all measure tests passed
ship tests: 65 cases in 22s
```

## Residual Risks

- No automated test covers prompt wording, so whether a tasker and implementer follow the new rules on a Go project is unverified.
- The general *Implementer* recovery bullet still says "a fix adding several tests to one package ... write that task's code first, or set the blocking test aside". In bug mode that first option (code before the fix is applied) sits beside the bug-mode bullet's set-aside procedure, which is the specific rule; a reader could take either. Minor wording overlap, not a failure.
- `docs/develop/workflow/feat-phases.md` has a short, oddly wrapped line ("package),") in the TDD paragraph; cosmetic only.
- Tasks.md order and `[P]` markers change for every language under TDD, and parallelism between tests of one package is lost.
- `speckit-tasks` and `speckit-implement` still carry "tests before code" text; the fix relies on the rules overriding it.

## Recommendation

Merge on the strength of the rule review and the green checks, and run the manual check from the assessment (a TDD `/feat` run on a Go project whose story adds several tests to one package) on a later run; it should show interleaved tasks and a `red: <failure>` for each new test.

# Bug Verification: TDD tasker's all-tests-first order loses red runs in compiled languages

- **Slug**: 149-fix-tdd-all
- **Tested**: 2026-12-11
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: partial

## Summary

The new rules no longer produce the order that caused the symptom: the Tasker now interleaves each test with the code it drives, drops `[P]` between tests of one package, and the Implementer has a recovery for a build blocked by another task's symbol, in both /feat and bug mode. Lint and every offline suite pass on a fresh run. The end-to-end reproduction (a TDD `/feat` run on a compiled-language project) could not be run here, so the verdict is partial.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | Read the diff of `tdd.md`, `feat-tasker.agent.md` and the two docs pages against the assessment's symptom and root cause | not-run | A TDD `/feat` run on a compiled-language project is out of reach here; the rules were read instead. Not a run of the symptom |
| Rule review: Tasker | Read `tdd.md` *Tasker*, `feat-tasker.agent.md` TDD paragraph | pass | "test, its code, next test, its code"; test tasks of one package not `[P]`; overrides the template's "all tests before code" |
| Rule review: Implementer | Read `tdd.md` *Implementer* and bug-mode bullets | pass | Follows tasks.md order, not `speckit-implement`'s; a build blocked by another task's symbol is neither a red run nor `not run`; several tests in one package in bug mode go one at a time; `not run` kept for an environment that cannot run tests |
| Docs | Read `write-tests-first.md` and `feat-phases.md` diffs | pass | Both describe the interleaved order and the recovery |
| Stale rule text | `grep -rniE` for "all tests first", "tests before code/implementation" over `.apm`, `docs`, `README.md` | pass | Only the new rule text and the recovery note match; shipped spec 028 left as history |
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
ship tests: 65 cases in 23s
```

## Residual Risks

- No automated test covers prompt wording, so whether a tasker and implementer follow the new rules on a Go project is unverified.
- Tasks.md order and `[P]` markers change for every language under TDD, and parallelism between tests of one package is lost.
- `speckit-tasks` and `speckit-implement` still carry "tests before code" text; the fix relies on the rules overriding it.

## Recommendation

Merge on the strength of the rule review and the green checks, and run the manual check from the assessment (a TDD `/feat` run on a Go project whose story adds several tests to one package) on a later run; it should show interleaved tasks and a `red: <failure>` for each new test.

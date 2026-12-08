# Bug Verification: /fix phase 2 turns every deviation into a size-increase gate

- **Slug**: 141-fix-step-any
- **Tested**: 2026-12-08
- **Assessment**: ./assessment.md
- **Fix**: ./fix.md
- **Result**: verified

## Summary

With the worktree's own step.sh, a detail-only deviation now gives a soft gate, a scope: item a hard gate (size increase, or `deviations` at large), and an unlabelled item the reformat path. The step suite and lint pass.

## Checks Performed

| Check | Command / Action | Result | Notes |
|-------|------------------|--------|-------|
| Reproduction (post-fix) | `mise run test:step` cases fix2-detail, fix2-scope, fix2-scope-large, fmt-impl-bad-deviation (step.sh run on the fixtures) | pass | goldens match the expected soft, hard and reformat outputs |
| New / updated tests | `mise run test:step` | pass | `step: all cases pass` |
| Regression suite | `mise run test:step` | pass | fix2-hard and gates-fix2-hard* goldens unchanged |
| Lint / type-check | `mise run lint` | pass | exit 0, includes shellcheck |

## Output Excerpts

- fix2-detail.log: `- [x] 2 Fix [soft] — applied; 2 deviations (detail); checks pass`
- fix2-scope.out: `- size increase: small → medium (deviations)`
- fix2-scope-large.out: `- deviations`
- fmt-impl-bad-deviation.out: `unparsable: 2-fix.md: line 11 (Deviations (bug mode)) — an item outside its format`

## Residual Risks

- The main checkout's installed step.sh keeps the old rule until this ships (noted in fix.md).

## Recommendation

Close the bug: verified.

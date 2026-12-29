# /fix state: /fix ship fixes don't get the assessment's answers and assumptions

- Branch: fix-185-fix-step-fix Worktree: /home/pierre/Projects/logistics/.claude/worktrees/185-fix-step-fix
- Size: medium
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: conventional commits type(scope): short message, one logical change per commit, concise, user-facing feat/fix subjects (CHANGELOG is generated); never co-author commits or add attribution to them; stage only task files; shell is zsh: quote variables, use command rm -f / cp -f / mv -f; in the worktree call /usr/bin/git directly, one plain command per call (no heredocs, pipes, globs); checks: mise run lint, mise run test:apm and the offline mise run test:* tasks (test:step, test:state, test:ship, test:preflight, test:trail, test:sizes, test:tracker, test:measure); run independent slow checks in parallel; step.sh, state.sh, ship.sh, preflight.sh, trail.sh stay Bash 3.2, no jq, no Python, shellcheck clean; agent report formats, step.sh, tests/step and the skills change together; never hand-edit sizes.tsv, sizes marker blocks, CHANGELOG.md or versions; sizes or diagram changes need mise run diagrams; docs live in README.md and docs/; Closes/Fixes #N in the PR body only, never in a commit message; never name private repos
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #185
- Gates: none

## Report

#185

## Log

- [x] 0 Setup — tracker: ok users/pdemagny/projects/2 (Brief, In progress, In review); slug 185-fix-step-fix; bug extension 1.0.2; report author OWNER
- [x] 1 notes — assessment: 4
    - note: assumption: an instruction at the ship gate contradicts an earlier answer or assumption → the instruction is applied, reported as `instructions → applied (overrides answer <n>)` or `(overrides assumption <n>)`, and is no blocker — why: it is the user's latest word and the issue leans that way
    - note: assumption: the tests' "retry of the ship fixes" → the re-run by `back to 5` — why: /fix has no automatic retry of the ship fixes, their failing checks go to phase 3
    - note: assumption: the shipped spec 034, whose FR-016 and contracts limit the lists to the review fixes → updated with the fix — why: comments in step.sh point to it as the current contract
    - note: remediation: fill `answers` and `assumptions` in `spawn_ship_fixes` as `spawn_fixes` does, for /fix only, and tell the implementer that the user's instruction wins over them and that its report names what it overrides by position — why: it reuses the working code path, and the instruction is the user's latest word
- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 3 remediation(s); size medium; risk area none; performance bug no; assumptions: 3
- [x] 2 implementer — not verified: none
    - wrote: .specify/bugs/185-fix-step-fix/fix.md
- [x] known red — on 5f35ec428f0f7f65a23dd65ab35c5082eee05e40 (2-fix): none
- [x] 2 Fix [soft] — applied; 1 deviation (detail); checks pass
- [x] 3 Test [soft] — verified
- [x] 4 Code review [soft] — auto-applied B2; skipped B1 (reviewer: "narrow case already named in test.md's residual risks; the override is in the Log and a restored stopped value stops the next ship"); untested: The implementer applies an instruction that contradicts a list item, names it by number only and raises no `blocks:` item
    - B1 .apm/skills/feat/scripts/step.sh:3861-3862 — An override made at the ship gate is not carried forward: a later implementer of the run (a second round of ship fixes, or a fix redone by "back to 2") gets the original list again and may restore the overridden choice — rec: skip (narrow case already named in test.md's residual risks; the override is in the Log and a restored stopped value stops the next ship)
    - B2 specs/034-assess-reasons/spec.md:106 — missing: the edge case of spec 034 still names the review fixes as the last spawn that keeps the lists, while FR-016 now adds the ship fixes — rec: apply
- [x] 4 implementer — B2 → applied; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:state → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:sizes → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:story → pass, mise run test:measure → pass; not verified: none
- [x] 3 Test [soft] — verified
- [x] move — 5f35ec4 → e25b05d (before 5 Ship): checks pass; not verified: none
- [x] 5 Ship

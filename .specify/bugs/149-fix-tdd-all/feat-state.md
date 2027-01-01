# /fix state: TDD tasker's all-tests-first order loses red runs in compiled languages

- Branch: fix-149-fix-tdd-all Worktree: /home/pierre/Projects/logistics/.claude/worktrees/fix-149-fix-tdd-all
- Size: medium
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): short message, one logical change per commit, never co-author; zsh: quote variables; rm/cp/mv are -i aliases: use command rm -f etc; in the worktree call /usr/bin/git directly, one plain command per call; checks: mise run lint and mise run test:apm plus the offline tests (test:step, test:tracker, test:ship, test:preflight, test:trail, test:state, test:sizes, test:story, test:spec-number, test:measure); shellcheck clean; step.sh/ship.sh/preflight.sh/trail.sh are Bash 3.2, no jq, no Python; an agent report format change updates the agent, step.sh, tests/step and the skills together; sizes.json changes need mise run diagrams; CHANGELOG is generated, never edit it; never name private projects from outside this repo
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #149
- Gates: none

## Report

#149

## Log

- [x] 0 Setup — board users/pdemagny/projects/2; slug 149-fix-tdd-all; bug extension 1.0.2; report author OWNER
- [x] 1 Assess [hard] — open questions: 2; proposed size medium; not reproducible here; remediations: 3; public behaviour change
    - answer: approved (user: "ok")
    - passed: gate: valid, high confidence, not reproducible here, 3 remediation(s); size medium; risk area none; performance bug no
- [x] 1 Assess — answer: Ship the Implementer recovery rule with the Tasker change? → yes, as a fallback for older or hand-written tasks.md files
- [x] 1 Assess — answer: Amend spec 028's FR-009 all-tests-first wording? → no, leave shipped specs as history; rules and docs carry the new order
- [x] 2 implementer — not verified:
    - n/a → manual TDD /feat run on a Go project (assessment's manual check) → needs a full /feat run on a compiled-language project, out of reach in this phase
    - wrote: .specify/bugs/149-fix-tdd-all/fix.md
- [x] 2 Fix [soft] — applied; 2 deviations (detail); checks pass
- [x] 3 Test [hard] — unaccounted items: manual TDD /feat run on a Go project (assessment's manual check); verdict: partial
    - answer: changed (user: "ok")
- [x] 3 Test [hard] — partial: a manual TDD /feat run on a Go project whose story adds several tests to one package, showing interleaved tasks and a red run for each new test
    - answer: ship with partial (user: "ok")
- [x] move [hard] — undone (a943e02 → a943e02)
    - answer: approved (user: "ok")
- [x] move — a943e02 → db57dae (before 4 Code review): checks pass; not verified: none
    - resolved: docs/develop/workflow/feat-phases.md — auto-merged: this fix's interleaved test-task order and main's red-run items/Test first sentence both kept
    - asked: docs/use/configure/write-tests-first.md — kept main's red-run/Test first wording (items stay at the gates, PR shows one Test first line) and this fix's interleaved-order and can't-build wording (user: "ok")
- [x] 4 Code review [soft] — auto-applied B1, B2, B3; untested: Manual check: a TDD /feat run on a Go project shows interleaved tasks and a red run per test
    - B1 .apm/skills/feat/references/tdd.md:93-95 — Bug-mode "one at a time" does not stop the block it claims to stop: there are no tasks before `speckit-bug-fix`, so test 1 stays in the package after its red run, and if it uses a symbol the fix adds, test 2's build still fails. The fallback "write that task's code first" would also mean applying the fix early, so every later test would pass first — rec: apply
    - B2 .apm/skills/feat/references/tdd.md:34-36 — The `[P]` rule only covers a test task against other tests and the code it precedes. A later test task can still be `[P]` with an earlier test's implementation task in the same package (test1, code1 [P] test2), and then test2's red run is blocked by test1's missing symbol, the same failure as #149 — rec: apply
    - B3 docs/use/configure/write-tests-first.md:83-84 — wrong: the user doc narrows `not run` to "a machine that can't run tests", but the rules keep it for any environment, including "a service not up" (tdd.md:64) — rec: apply
- [x] 4 implementer — B1 → applied; B2 → applied; B3 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:tracker → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:state → pass, mise run test:sizes → pass, mise run test:story → pass, mise run test:spec-number → pass, mise run test:measure → pass; not verified: none
- [x] 3 Test [hard] — partial: a TDD /feat run on a compiled-language project (for example Go) whose story adds several tests to one package, showing interleaved tasks and a red run per new test
    - answer: ship with partial (user: "ok")
- [x] 5 Ship

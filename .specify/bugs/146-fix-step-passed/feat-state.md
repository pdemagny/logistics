# /fix state: passed-first red runs and stale items fill the PR's Not verified list

- Branch: fix-146-fix-step-passed Worktree: /home/pierre/Projects/logistics/.claude/worktrees/fix-146
- Size: medium
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): msg, one logical change per commit, concise; never co-author commits (no Co-Authored-By); in worktrees call /usr/bin/git directly, one plain command per call; zsh: quote variables, use command rm/cp/mv -f; step.sh/ship.sh/preflight.sh/trail.sh are Bash 3.2, no jq, no Python, shellcheck clean; change agent report formats, step.sh and tests/step together; checks: mise run lint and the offline tests (mise run test:step, test:state, test:ship, test:preflight, test:trail, test:tracker, test:sizes, test:story, test:spec-number, test:measure) and mise run test:apm; never edit sizes.tsv or sizes-start/end blocks by hand; CHANGELOG is generated; PR body says Fixes/Closes #N, never a commit message; never name private projects from outside this repo
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #146
- Gates: none

## Report

#146

## Log

- [x] 0 Setup — tracker: ok users/pdemagny/projects/2 (Brief, In progress, In review); slug 146-fix-step-passed; bug extension 1.0.2; report author OWNER
- [x] 1 Assess [hard] — open questions: 2; several bugs; proposed size medium; remediations: 3; public behaviour change
    - answer: approved (user: "ok, all three, as recommended")
    - passed: gate: valid, high confidence, reproduced, 3 remediation(s); size medium; risk area none; performance bug no
- [x] 1 Assess — answer: Fold passed-first runs into one counted line, or drop them entirely? → one counted line
- [x] 1 Assess — answer: Should the shipper name dropped items in a new step.sh-parsed report field or only in its prose? → a plain report list the coordinator shows, no step.sh parsing
- [x] 1 Assess — answer: Several bugs: fix which one? → all three parts in this run, as one bug (one symptom, the issue asks for one fix)
- [x] 2 implementer — not verified: none
    - wrote: .specify/bugs/146-fix-step-passed/fix.md
- [x] 2 Fix [soft] — applied; 3 deviations (detail); checks pass
- [x] 3 Test [soft] — verified
- [!] tracker: error: could not set #146 to "In review" (Something went wrong while executing your query on 2026-12-1); set it by hand
- [x] 4 Code review [hard] — B1 need you
    - B1 .apm/skills/feat/scripts/step.sh:1605-1610 — /fix phase 3 hands the tester the counted line `n/a → red runs → 1 test passed first (…)` as a not verified item; the tester must account for each item as pass, fail or missing (feat-bug-assessor.agent.md:156-162, step.sh `unaccounted` matches on the check `red runs`), and the line names no test it can run, so it ends up `missing` and the verdict `partial`. The old per-test item could at least be run. This leads to more `partial` verdicts, not fewer as the assessment expected (tests/step/expected/tdd-fix2-redruns.in shows the tester's list) — rec: user (which of the two designs; both change how /fix accounts for the item)
    - B2 .apm/agents/feat-shipper.agent.md:68-71 — The shipper is told to rewrite `<artifact dir>/reports/ship-not-verified.md` after step 4, but in ship mode `prepare` (step 3) may have numbered the artifact dir and moved it (ship.sh:728-736 `move_dir`). If the shipper writes to the old path, Write creates a stray unnumbered dir. `publish --not-verified-file` with the old path then resolves to that real file (ship.sh:159 `resolve_path` returns on `-e`) and `in_reports` exits with a usage error (ship.sh:201-202), so the rewrite is lost — rec: apply
    - answer: approved (user: "ok, fix B1 (a)")
    - answer: fix B1 (user: "fix B1 (a): leave the counted line out of the list step.sh gives the /fix phase 3 tester, keep it for the shipper")
    - outcome: picked B1, B2
- [x] 4 implementer — B1 → applied (design a); B2 → applied; performance: none; checks: mise run test:step → pass, mise run lint → pass, mise run test:ship → pass, mise run test:state → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:tracker → pass, mise run test:sizes → pass, mise run test:story → pass, mise run test:spec-number → pass, mise run test:measure → pass, mise run test:apm → pass; not verified: none
    - wrote: tests/step/expected/tdd-fix3-passed-first-verified.out
    - wrote: tests/step/expected/tdd-fix3-passed-first-verified.log
- [x] 3 Test [soft] — verified
- [x] 5 Ship

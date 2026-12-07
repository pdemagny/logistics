# /fix state: /fix ship spawn block says mode: ship, so the shipper calls ship.sh in ship mode

- Branch: fix-122-fix-step-fix Worktree: /home/pierre/Projects/logistics/.claude/worktrees/fix-122-fix-step-fix
- Size: medium
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): short message, one logical change per commit, no co-author or attribution line; a PR says Closes/Fixes #N in its body, never in a commit message. In the worktree call /usr/bin/git directly, one plain command per call. zsh: rm/cp/mv are aliased to -i, write command rm -f. step.sh, ship.sh and the other scripts: Bash 3.2, no jq, no Python, shellcheck clean; tests/step is fixtures in, expected output out. A change to an agent report or spawn contract updates the agent, step.sh, tests/step and the skills together; /feat and /fix stay thin. Before committing: mise run lint and mise run test:apm (and the mise test:* tasks). Never edit CHANGELOG.md or release versions by hand. Never name the user private downstream projects in any file, commit or PR.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #122
- Gates: none

## Report

#122

## Log

- [x] 0 Setup — board users/pdemagny/projects/2; slug 122-fix-step-fix; bug extension 1.0.2; report author OWNER
- [x] 1 Assess [hard] — open questions: 1; proposed size medium; remediations: 2
    - answer: approved (user: "ok, medium, preferred, and yes reword the shipper")
    - passed: gate: valid, high confidence, reproduced, 2 remediation(s); size medium; risk area none; performance bug no
- [x] 1 Assess — answer: Should the shipper prompt also be reworded (opening line and step 3) to name the mode from the spawn block? → yes, reword the shipper (opening line and step 3); remediation: the preferred one (enter_ship passes fix for /fix), size medium
- [x] 2 implementer — not verified: none
    - wrote: .specify/bugs/122-fix-step-fix/fix.md
- [x] 2 Fix [soft] — applied; no deviations; checks pass
- [x] move — 0b49df9 → 4d4720e (before 3 Test): checks pass; not verified: none
- [x] 3 Test [soft] — verified
- [x] 4 Code review [soft] — auto-applied none
- [x] 5 Ship

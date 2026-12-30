# /fix state: The task count overrides the size chosen in the brief

- Branch: fix-166-fix-step-the Worktree: /home/pierre/Projects/logistics/.claude/worktrees/166-fix-step-the
- Size: medium
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: conventional commits type(scope): short message, one logical change per commit, feat/fix subjects written for users; never co-author or attribution trailers in commits; stage only files of this task; call /usr/bin/git directly, one plain command per call (cd <worktree> && /usr/bin/git ..., no heredocs, pipes or globs); zsh: quote variables, use command rm -f / cp -f / mv -f; checks: mise run lint, mise run test:apm and the test:* task of each script touched (test:step for step.sh); step.sh, ship.sh, preflight.sh, trail.sh: Bash 3.2, no jq, no Python, shellcheck clean; sizes.json is the source, regenerate with mise run diagrams, never edit sizes.tsv or marker blocks by hand; change agent prompts, step.sh, tests/step and the skills together; docs in docs/develop/workflow/ follow behaviour changes; never edit CHANGELOG.md or versions; Closes/Fixes #N in the PR body only, never in a commit message
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #166
- Gates: none

## Report

#166

## Log

- [x] 0 Setup — tracker: ok users/pdemagny/projects/2 (Brief, In progress, In review); slug 166-fix-step-the; bug extension 1.0.2; report author OWNER
- [x] 1 Assess [hard] — open questions: 2; public behaviour change
    - note shown: assumption: Size proposed once the margin is passed → the one the ordinary 30/60 bands give, so small with 61 or more tasks proposes large — why: the margin decides when to ask, the bands still say which size fits
    - note shown: assumption: When a declined increase counts as settled → an earlier gate with the same old size, new size and cause, answered with anything but stop or back to, even if the count has grown since — why: the issue asks that nothing raises it again for the same reason
    - note shown: assumption: Large runs with few tasks → stay large and keep their default stops — why: a lower count never changes the confirmed size
    - note shown: question: How far past the brief's size must the task count be before phase 5 stops to propose a larger size? → half as much again, so more than 45 tasks on small and more than 90 on medium — why: the assessor's recommendation
    - note shown: question: Does the plan's size trigger (new service, permissions, exposure or dependency) still raise a small feature to medium? → yes, as a hard gate asked once, with the trigger named as the reason — why: the assessor's recommendation
    - note shown: behaviour change: /feat phase 5 no longer lowers the size, stops for a larger one only well past the band, and does not ask again about an increase the user declined
    - answer: approved (user: "ok")
    - passed: gate: valid, high confidence, reproduced, 1 remediation(s); size medium; risk area none; performance bug no
- [x] 1 Assess — assumption: Size proposed once the margin is passed → the one the ordinary 30/60 bands give, so small with 61 or more tasks proposes large — why: the margin decides when to ask, the bands still say which size fits
- [x] 1 Assess — assumption: When a declined increase counts as settled → an earlier gate with the same old size, new size and cause, answered with anything but stop or back to, even if the count has grown since — why: the issue asks that nothing raises it again for the same reason
- [x] 1 Assess — assumption: Large runs with few tasks → stay large and keep their default stops — why: a lower count never changes the confirmed size
- [x] 1 Assess — answer: How far past the brief's size must the task count be before phase 5 stops to propose a larger size? → half as much again, so more than 45 tasks on small and more than 90 on medium (as recommended)
- [x] 1 Assess — answer: Does the plan's size trigger (new service, permissions, exposure or dependency) still raise a small feature to medium? → yes, as a hard gate asked once, with the trigger named as the reason (as recommended)
- [x] 2 implementer — not verified: none
    - wrote: tests/step/expected/feat5-size-holds.in
    - wrote: tests/step/expected/feat5-size-holds.log
    - wrote: tests/step/expected/feat5-size-holds.out
    - wrote: .specify/bugs/166-fix-step-the/fix-1.md
    - wrote: .specify/bugs/166-fix-step-the/fix.md
- [x] known red — on 90a3b0ddaddea2203abe35c1b9f7965c4a2cc0b2 (2-fix): none
- [x] 2 Fix [soft] — applied; 1 deviation (detail); checks pass
- [x] 3 Test [soft] — verified
- [!] 2 Fix — the first implementer stalled with no report (no progress for 600s); a fresh one reviewed its draft and finished the fix
- [x] 4 Code review [soft] — auto-applied [std]1; skipped [std]2 (reviewer: "two adjacent functions, and the boundary tests at 45/46, 60/61 and 90/91 catch a drift")
    - [std]1 .apm/skills/feat/references/harness.md:312-314 — hard: the shared harness now names causes only `/feat` has (the task count, the plan's size trigger); `/fix` reads the same paragraph and has neither, and lint misses it because it greps only the plural "size triggers" — rec: apply
    - [std]2 .apm/skills/feat/scripts/step.sh:4699-4748 — judgement: the bands 30 and 60 are written in both `size_for_tasks` and `size_from_tasks`, so a change to one can miss the other — rec: skip (two adjacent functions, and the boundary tests at 45/46, 60/61 and 90/91 catch a drift)
- [x] 4 implementer — [std]1 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass; not verified: none
- [x] 3 Test [soft] — verified
- [x] 5 Ship

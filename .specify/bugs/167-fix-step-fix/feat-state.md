# /fix state: /fix forgets the risk area after "back to N" and treats the bug as security

- Branch: fix-167-fix-step-fix Worktree: /home/pierre/Projects/logistics/.claude/worktrees/fix-167-fix-step-fix
- Size: small
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: conventional commits, type(scope): short message, one logical change per commit, fix subjects written for users (they become CHANGELOG entries); never co-author commits, no attribution trailer; stage only files of this task; Closes/Fixes #N in the PR body, never in a commit message; call /usr/bin/git directly, one plain command per call; rm, cp and mv are aliased to -i, write command rm -f; step.sh is Bash 3.2, no jq, no Python; checks: mise run lint, mise run test:step (tests/step: fixtures in, expected output out), mise run test:apm before committing; change step.sh, tests/step and the skills or agents together; never hand-edit CHANGELOG.md, versions, sizes.tsv or sizes-start/sizes-end blocks
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #167
- Gates: none

## Report

#167

## Log

- [x] 0 Setup — tracker: ok users/pdemagny/projects/2 (Brief, In progress, In review); slug 167-fix-step-fix; bug extension 1.0.2; report author OWNER
- [x] 1 Assess [hard] — open questions: 1
    - answer: approved (user: "ok")
    - passed: gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no
- [x] 1 Assess — answer: Should the commands approved and the questions answered at the assess gate (fix_lists) also survive "back to 2" and later, though the issue names only the facts? → yes, same cause and same small change; leave the not verified items lost after "back to 3" (latest_who, not_verified_lists) to a follow-up issue
- [x] 2 implementer — not verified: none
    - wrote: .specify/bugs/167-fix-step-fix/fix.md
- [x] known red — on 8a1ab696a042797e99d32894dfa7027150683b72 (2-fix): none
- [x] 2 Fix [soft] — applied; no deviations; checks pass
- [x] 3 Test [soft] — verified
- [!] 4 Code review — unparsable: 4-7a+7b+7d.md: line 12 (Performance (7c)) — a section of a lens not given (7c); reformat 1 of 1
- [x] 4 Code review [soft] — auto-applied none
- [x] 5 Ship

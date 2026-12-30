# /fix state: a move onto a new main stops when auto mode refuses its temporary commit

- Branch: fix-164-fix-rebase-a Worktree: /home/pierre/Projects/logistics/.claude/worktrees/fix-164-fix-rebase-a
- Size: large
- Agents: none (every spawn is fresh)
- Current phase: done (shipping)
- Conventions: conventional commits type(scope): short message, one logical change per commit, never a co-author or attribution trailer; stage only the files of this task; call /usr/bin/git directly, one plain command per call (no pipes, heredocs or globs); rm/cp/mv are aliased to -i: write command rm -f etc.; shell is zsh, quote variables; checks: mise run lint and the mise run test:* tasks (see .claude/CLAUDE.md); step.sh, ship.sh, preflight.sh, trail.sh stay Bash 3.2, no jq, no Python; keep /feat-only words out of harness.md, rebase.md, move.md; change agent, step.sh, tests/step and skills together; diagrams: edit the sources then mise run diagrams; never edit CHANGELOG.md, versions or sizes.tsv by hand
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #164
- Gates: none

## Report

#164

## Log

- [x] 0 Setup — tracker: ok users/pdemagny/projects/2 (Brief, In progress, In review); slug 164-fix-rebase-a; bug extension 1.0.2; report author OWNER
- [x] 1 Assess [hard] — proposed size large; not reproducible here; public behaviour change
    - note shown: assumption: When setup prints the reminder → on each run that can move, unless a user, project or project-local Claude Code settings file already holds a rule containing `logistics-wip:` — why: the user should hear of it once, and a text search can't prove more; a needless reminder stops nothing
    - note shown: assumption: What the agent does after a refusal → it stops the move, puts the index back and tries no other way to save the work — why: the issue rules out getting around the refusal, and one earlier run did so on its own
    - note shown: assumption: Which rule the gate names → one built from the refused command as typed, up to `logistics-wip: ` — why: rules match the command text, and some projects call git by another path
    - note shown: assumption: A conflict at ship under `move: ship` → handled as today: the agent resolves what keeps both sides and stops for the rest — why: the issue says a real conflict at ship still stops and changes nothing else there
    - note shown: assumption: `/feat rebase` and `/fix rebase` under `move: ship` → they still move the PR — why: the setting covers moves during a run, and `rebase` is the user asking for one
    - note shown: remediation: report a refused commit as its own move outcome with its own gate (the rule to add, `ok` or `stay`), print the rule at setup, and add `move: auto | ship` — why: it is what the issue asks for, it leaves the permission to the user, and it puts the index back without a hard reset
    - note shown: behaviour change: a new gate for a refused commit, a reminder line at setup, a new `move:` key in .logistics.yml; without the key, runs still move as today
    - answer: approved (user: "ok")
    - passed: gate: valid, high confidence, not reproducible here, 3 remediation(s); size large; risk area data; performance bug no
- [x] 1 Assess — assumption: When setup prints the reminder → on each run that can move, unless a user, project or project-local Claude Code settings file already holds a rule containing `logistics-wip:` — why: the user should hear of it once, and a text search can't prove more; a needless reminder stops nothing
- [x] 1 Assess — assumption: What the agent does after a refusal → it stops the move, puts the index back and tries no other way to save the work — why: the issue rules out getting around the refusal, and one earlier run did so on its own
- [x] 1 Assess — assumption: Which rule the gate names → one built from the refused command as typed, up to `logistics-wip: ` — why: rules match the command text, and some projects call git by another path
- [x] 1 Assess — assumption: A conflict at ship under `move: ship` → handled as today: the agent resolves what keeps both sides and stops for the rest — why: the issue says a real conflict at ship still stops and changes nothing else there
- [x] 1 Assess — assumption: `/feat rebase` and `/fix rebase` under `move: ship` → they still move the PR — why: the setting covers moves during a run, and `rebase` is the user asking for one
- [x] 2 implementer — not verified:
    - n/a → a run in auto mode where the temporary commit is refused, then retried with the rule added → needs an interactive run and the permission check's own verdict
    - n/a → lint and test:apm with the pinned claude 2.1.337 and apm 0.39.4 → not installed and not downloadable at the time; both ran with the installed 2.1.358 and 1.0.2
    - wrote: .specify/bugs/164-fix-rebase-a/fix.md
    - wrote: docs/use/configure/moves.md
    - wrote: tests/step/fixtures/agents/implementer/rebase-refused.md
    - wrote: tests/step/expected/move-refused.out
    - wrote: tests/step/expected/move-refused.log
    - wrote: tests/step/expected/move-refused-again.out
    - wrote: tests/step/expected/move-refused-again.log
    - wrote: tests/step/expected/move-refused-approved.out
    - wrote: tests/step/expected/move-refused-approved.log
    - wrote: tests/step/expected/move-refused-stay.out
    - wrote: tests/step/expected/move-refused-stay.log
    - wrote: tests/step/expected/move-ship.out
    - wrote: tests/step/expected/move-ship.log
    - wrote: tests/step/expected/move-ship-shipping.out
    - wrote: tests/step/expected/move-ship-shipping.log
    - wrote: tests/step/expected/ship-conflict-refused.out
    - wrote: tests/step/expected/ship-conflict-refused.log
- [x] known red — on 90a3b0ddaddea2203abe35c1b9f7965c4a2cc0b2 (2-fix): none
- [x] 2 Fix [soft] — applied; 6 deviations (detail); checks pass
- [x] 3 Test [hard] — partial: an interactive run in auto mode where the permission check refuses the temporary commit, the agent stops and reports it, and the move goes through once the user has added the rule
    - answer: ship with partial (user: "ship with partial")
- [x] 4 Code review [hard] — large
    - B1 .apm/skills/feat/scripts/step.sh:5930 — At a ship conflict, `stay` is refused only after the first refusal: `approved` prints a plain `move` boundary, so a second refusal is logged as `commit refused (…)` without `at ship`, `stay` is then accepted and the ship runs again into the same conflict (reproduced in a scratch copy) — rec: apply
    - S1 .apm/skills/feat/scripts/step.sh — The check on the refused command accepts more than the documented commit: any words before `git` and any words between `git` and `commit` pass, so a wrong or influenced report can put another program or extra git config into the permission rule shown to the user
    - S2 .apm/skills/feat/references/rebase.md — `rebase` builds the same rule from prose that is as loose as the script's check ("one git command that ends with …"), with no script behind it
    - S3 docs/use/configure/moves.md — The docs overstate how narrow the rule is: its final `*` also covers any options typed after the message start (such as `--amend`), and the page offers the user-wide settings file on the same footing as the project's
    - answer: approved (user: "ok")
    - outcome: picked B1, S1, S2, S3; untested: By hand: a run in auto mode where the commit is refused, then retried with the rule added
- [x] 4 implementer — B1 → applied; S1 → applied; S2 → applied; S3 → applied; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:state → pass, mise run test:story → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:secret-scan → pass, mise run test:sizes → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:measure → pass; not verified:
    - n/a → a run in auto mode where the temporary commit is refused, then retried with the rule added → needs an interactive run and the permission check's own verdict
- [x] 3 Test [hard] — failed: S1 — the refused-command check in .apm/skills/feat/scripts/step.sh (REFUSED_RE, REFUSED_BAD, line 1481) accepts a tab where it means a space, and quotes in the git and -C paths, so a permission rule is still shown for a leading program, for an extra -c setting, and for a form whose * can be any git subcommand: both paths must hold no whitespace and no quote, with a tab and a quote case in tests/step/run.sh; B1 — ship_waits (same file, line 5905) looks only at the latest move line, so after an undone move at ship, approved, then a refused commit, stay is accepted and ships into the same conflict. The original symptom does not reproduce in the scripts
    - answer: back to 2 (user: "back to 2")
- [x] back to 2 — back to 2
- [x] move — 90a3b0d → 90581bf (before 2 Fix): checks pass; not verified: n/a → a run in auto mode where the temporary commit is refused, then retried with the rule added → needs an interactive run and the permission check's own verdict; this move's temporary commit was not refused
- [x] 2 implementer — not verified:
    - n/a → a run in auto mode where the temporary commit is refused, then retried with the rule added → needs an interactive run and the permission check's own verdict
    - wrote: .specify/bugs/164-fix-rebase-a/fix.md
    - wrote: .specify/bugs/164-fix-rebase-a/fix-1.md
- [x] 2 Fix [hard] — deviations
    - answer: size large (user: "go on")
- [x] 3 Test [hard] — partial: an interactive run in auto mode where the permission check refuses the temporary commit, the agent stops and reports it, and the move goes through once the user has added the rule
    - answer: ship with partial (user: "ship with partial")
- [x] 4 Code review [hard] — large
    - B1 .apm/skills/feat/references/harness.md:154-155 — After a `resume` in a fresh session, a gate that prints `refused command:` has no guidance: `show_gate` prints no `read:` line, its reason is the Log's `commit refused (…)` and not `move stopped: …`, and harness.md's output list maps only `permission rule:` to move.md, so the coordinator isn't told to name no rule for that command — rec: apply
    - B2 .apm/skills/feat/scripts/step.sh:2133 — Under `move: ship`, resuming after a ship conflict whose move was stopped, interrupted or repaired spawns the shipper again instead of the move: `base_check` returns "left for the ship" without asking `ship_waits`, so the ship meets the known conflict once more before the move is made — rec: skip (nothing is lost: it costs one extra shipper run in a rare case, and the conflict then starts the move as documented)
    - S1 .apm/skills/feat/references/move.md — The rule may name a program called `git` in any directory, one inside the worktree included, and fix.md leaves that path "for the user to read", but neither the gate nor the docs page tells the user to check it
    - answer: approved (user: "ok")
    - outcome: picked B1, S1; rejected B2 (as recommended); untested: By hand: a run in auto mode where the commit is refused, then retried with the rule added
- [x] 4 implementer — B1 → applied; S1 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:state → pass, mise run test:story → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:secret-scan → pass, mise run test:sizes → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:measure → pass; not verified:
    - n/a → a run in auto mode where the temporary commit is refused, then retried with the rule added → needs an interactive run and the permission check's own verdict
- [x] 3 Test [hard] — partial: an interactive run in auto mode where the permission check refuses the temporary commit, the agent stops and reports it, and the move goes through once the user has added the rule
    - answer: ship with partial (user: "ship with partial")
- [x] 5 Ship

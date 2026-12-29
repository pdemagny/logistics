# /feat state: /fix's assessment stops only for a real decision, and each project sets which reasons stop

- Branch: assess-reasons Worktree: /home/pierre/Projects/logistics/.claude/worktrees/assess-reasons
- Size: medium
- Agents: specifier a166d37ad9de63ca4, planner a14cf40c03fd2f758, tasker a7b537388bbb2ce65 (for SendMessage)
- Current phase: done (shipping)
- Conventions: conventional commits, type(scope): short message, one logical change per commit, never a co-author line in a commit (the user is the only author); Closes #163 in the PR body only, never in a commit message; feat and fix subjects are changelog entries written for users, never edit CHANGELOG.md or versions by hand; call /usr/bin/git directly, one plain command per call; shell is zsh with rm, cp and mv aliased to -i (write command rm -f, command cp -f, command mv -f); shell scripts are Bash 3.2 with no jq and no Python; checks: mise run lint, mise run test:apm and the mise run test:* tasks of what changed; sizes.json is the source, regenerate with mise run diagrams and commit docs/diagrams and docs/img together; an agent report format, step.sh, tests/step and the skills change together; rules shared by /feat and /fix live in harness.md with no /feat-only words; docs in docs/ and README.md follow docs/develop/contributing/writing-docs.md; read .claude/CLAUDE.md in the worktree for the rest
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #163
- Gates: none

## Brief

- Size: medium — ~40 tasks expected: one report field, five gate reasons, the config parser and its copies, logging, PR body, tests and docs
- Short name: assess-reasons
- Kind: feat
- Issue: #163

## Why
Someone running `/fix` is stopped after the assessment every time, almost always to approve what was recommended. Over 145 `/feat` and `/fix` runs (2026-11-23 to 2026-12-26), phase 1 stopped 52 times, at least once in each of the 49 `/fix` runs; the user took the recommendation 49 times. A gate that is always approved costs a wait and teaches the user to approve without reading. Part of epic #169; built on #161 (the `gates:` notation) and #162 (design notes), both merged.

## Today
- `assess_reasons` in `step.sh` stops the run on any open question, a proposed size of medium or large, a remediation count other than 1, any public behaviour change, and the safety reasons on the never configurable list below.
- `feat-bug-assessor.agent.md` never says what deserves a question. 48 of the 52 gates had open questions, 87 in all, each with a recommended answer; many are details the implementer could settle.
- The report has no field for a choice the assessor made alone, so every doubt becomes a question.
- `gates: fix: assess:` in `.logistics.yml` takes only `size`.

## Behaviour
Assessor:
- It asks an open question only when the options lead to different behaviour for users and neither the report, the code nor the project's conventions settle it. In doubt whether something qualifies, it is a question.
- Anything else it had to choose goes on a new `Assumptions:` list, one item each: the answer it took and why. The field is always present, `none` when empty.
- When remediations would behave differently for users and nothing settles which to take, that is an open question. It carries a recommended answer like any other question, which `question: soft` takes. Otherwise it recommends one and lists the others as alternatives, as today.
- `Preferred remediation:` gains its reason (`<remediation> — why: <reason>`), and reads `none` when the assessor recommends none.

Gate after the assessment, by default:
- These no longer stop the run on their own: a medium size, several remediations with one recommended, assumptions.
- These still stop it: an open question, any public behaviour change (also one the report asks for), a large size, and every reason on the never configurable list.
- When the run stops for any reason, the gate message shows every open question with its recommended answer, the preferred remediation and its alternatives, the behaviour change and the assumptions, also those a `soft` key would have let through.
- The user corrects an assumption there with the answer a question takes (`question: <assumption> → <answer>`): it replaces the assumption for the implementer, with no re-assessment. "back to 1" remains for a wrong assessment.
- "ok" (`approved`) takes the recommended answer of each question the user didn't answer; it is logged and sent to the implementer. Nothing shown at the gate is listed as decided without the user.
- When it doesn't stop, the soft line counts the assumptions, and the run goes on to phase 2.

Settings, in #161's notation (each `soft`, `hard`, `auto` or a per-size mapping, the size being the proposed one):

| Key under `gates: fix: assess:` | Matches | Default |
|---|---|---|
| `size` (exists) | the proposed size | medium soft (was hard), large hard |
| `remediations` | more than one remediation, one recommended | soft |
| `behaviour-change` | a public behaviour change | hard |
| `question` | an open question; soft takes its recommended answer | hard |
| `assumptions` | at least one assumption; hard stops to review them | soft |

- `size: { medium: hard }` brings back today's stop on medium.
- Never configurable, always stops: several bugs; confidence that isn't high; a bug not reproduced, not reproducible here or needing reproduction; a security risk area (and a reproduction test kept for one); an outside or missing report author; a command needing approval; an issue to create; a slug mismatch or missing section; a question with no recommended answer; several remediations with none recommended.
- `tracker.sh` refuses a bad value, or one of the four new keys under any other phase, with its line and a hint. Setup shows the keys in force.

What was decided without the user:
- The implementer receives the assumptions and the answers taken by `question: soft`, as data. They count as answers to the questions still open in `assessment.md`, so the fix stage doesn't stop on those. Doing what an assumption says is at most a `detail:` deviation; departing from one is `scope:` or `detail:` by today's rule.
- The state file and the PR body list what no gate showed, under **Decided without asking** beside the code review's decisions and design notes: each assumption, each question answered by its recommendation, the remediation taken out of several, and a behaviour change let through by `behaviour-change: soft`. Each says what was taken and why (a behaviour change only what changes), as inert text.
- Only the entries after the latest "back to 1" are listed, since the assessment ran again; "back to 2" or "back to 3" keeps them.

## Out of scope
- `gates: fix: test:` reasons (#165) and losing the risk area after "back to N" (#167).
- Asking code review to check the assumptions.
- Any change to `/feat`'s spec assumptions or to how `/fix` stops in phases 2 to 5.
- Setting `behaviour-change: soft` in logistics' own `.logistics.yml`, or any other repo's: an installed version that doesn't know the key refuses the file, so it follows the release.
- Editing Spec Kit's `speckit-bug-assess` skill or the format of `assessment.md`.

## Alternatives rejected
- Stop only on a behaviour change the report didn't ask for (the assessor labels each change "asked for" or "beyond the report") — it rests on the label of the agent that wants to go on, and its gain can't be measured from past reports.
- Never stop on a behaviour change by default — an unrequested change would first be seen in the PR; a project opts in with `behaviour-change: soft`. Accepted cost: of 55 past stops replayed from the logged gate lines (more than the 52 above because a re-assessed bug counts again), at least 41 remain by default and at least 16 with that setting; both assume every question becomes an assumption.
- Ship only the keys that remove stops (`behaviour-change`, `question`) and add `remediations` and `assumptions` when someone asks — this change removes stops for every project, so a project needs a way to bring them back, as `design-note: hard` does.
- Only soften the reasons and leave the questions as they are — 48 of the 52 stops would remain.
- Give the assumptions to code reviewer 7a as claims to check — #162 left the same check out for design notes.

## Acceptance
- A reproduced bug with high confidence, a small or medium size, one recommended remediation out of several, no public behaviour change and only assumptions goes from phase 1 to phase 2 with no gate, on a trusted report with its issue already there.
- The same bug with a public behaviour change stops by default and goes on with `behaviour-change: soft`; the change is then in the PR body.
- `tests/step` covers each of the five keys at its default and flipped, each reason that still stops, and a never configurable reason that stops with every key set to `soft`.
- With `question: soft`, a question goes on with its recommended answer, which reaches the implementer, the state file and the PR body; one with no recommended answer stops, and so do several remediations with `Preferred remediation: none`.
- At a gate that stopped for another reason, a corrected assumption reaches the implementer in place of the original, and on "ok" an unanswered question's recommended answer reaches it too.
- On a security bug, the state file and the PR body hold no assumption or answer text.
- `tests/state` covers the PR body: assumptions that passed are listed once, those a gate showed are not, those from before a "back to 1" are not, and those from before a "back to 2" still are.
- `tests/tracker` and `tests/preflight` cover the new keys, their refusals and the line setup shows.
- `docs/use/configure/gates.md` documents the keys, their defaults and the never configurable list; the `/fix` pages match the new gate.
- `mise run lint` and the existing tests pass; expected outputs change only where the new defaults change them.

## Constraints / decisions already made
- The assessor's report format, `feat-implementer.agent.md`, `step.sh` (with `tests/step`) and `fix/SKILL.md` change together; `step.sh` parses the new field and refuses a report without it like any other broken report.
- No compatibility code for old reports: a run waiting at the assess gate during an upgrade is answered "back to 1".
- The gate reason names are copied in `tracker.sh`, `step.sh` and `state.sh` (scripts can't source each other); all copies change.
- Reuse #162's Log format for notes and its PR list rather than adding a second one. Its reader keeps notes across every "back to"; these entries need the "back to 1" rule above.
- A written `hard` stops with its own reason, like `design-note: hard`.
- A security bug always stops, so its assumptions are always shown at the gate and never published in the PR body. The state file is committed with the PR, so its Log holds only counts of assumptions and answers taken, never their text; the implementer still gets the text in its inputs file.
- Coordinators stay thin: `/fix` shows what `step.sh` prints and decides nothing itself.
- Scripts stay Bash 3.2, no jq, no Python; no new dependency.
- It changes a default (a medium size no longer stops): the commit subject says so for users, and the docs show how to restore it.

## Log

- [x] 0 Setup — brief assess-reasons, medium, #163 moved to In progress; no hooks, no gates in force
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 A run with nothing to decide goes straight to the fix (P1); US2 A gate that stops shows everything, and "ok" or a correction reaches the implementer (P1); US3 The PR lists what was decided without asking (P2); US4 A project sets which reasons stop (P2)
    - Requirements: 25; new Assumptions field, refused when missing; medium size and several remediations no longer stop by default; five keys under gates fix assess; never configurable list; PR list restarts only at "back to 1"; security bug publishes no assumption or answer text
    - Spec assumptions: 1. On a security bug, "no answer text" in the state file also covers answers the user types, which are logged today; they still reach the implementer (recommended: keep as written); 2. A Preferred remediation line that is missing, or has no reason, is a broken report (recommended: keep as written); 3. No remediation at all, or a single one with Preferred remediation none, still stops and no key lifts it (recommended: keep as written); 4. The why of a question answered by its recommendation is that it was the recommendation; the question format gains no reason (recommended: keep as written); 5. A question answer matching nothing shown is passed to the implementer as a plain answer (recommended: keep as written); 6. "Security bug" means a risk area naming security, or missing (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [!] move — git fetch failed (fatal: unable to access 'https://github.com/pdemagny/logistics.git/': Could not resolve host: github.com)
- [x] 4 Design review [hard] — D4 need you
    - D1 contracts/gates.md: `state.sh redact-notes <state file>` (and research.md R12) — When a re-assessment makes the bug a security one, `redact-notes` misses places where the user's words about an assumption or an answer are already logged: the `    - override: hard — <reason>` sub-line of an overridden soft `1 Assess` (only `answer:` sub-lines are listed); the `answer: back to 1 (user: "…")` sub-line and the `- [x] back to 1 — <words>` entry of a gate in phases 2 to 5 (only the entry right after a `1 Assess` answer is listed), which is where a user typically writes why the bug is a security one; and `- [x] 1 Assess — no issue (user: "<words>")`, written by the coordinator. The state file is committed and pushed, so FR-021 and SC-004 fail there
    - D2 contracts/prompts.md: `fix/SKILL.md` (and research.md R11) — R11 leaves later gates of a security bug logging the user's words as typed "with `/fix`'s warning", but `fix/SKILL.md` gives that warning only in phase 4, for a blocker in the review fixes. At a phase 2 or 3 gate (`scope:` deviations from an assumption, `back to 2` with what to change) the user is not told, and "assumption 2 should be Y" lands in the committed state file
    - D3 contracts/gates.md: The bug-mode spawn's inputs file — The private file `reports/1-answers.in.md` is trusted whenever it can be read: if it was emptied, truncated or rewritten between the gate and a retry or "back to 2", the implementer fixes a security bug without the user's corrections, the failure R10's `step: error:` exists to prevent
    - D4 spec.md: FR-002; contracts/prompts.md: `feat-bug-assessor.agent.md` (assess mode) — Assumption lists have no bound or bar for inclusion: FR-002 takes "any other choice", and prompts.md also sends every unasked `## Open Questions` entry of assessment.md there, so trivia is printed to the coordinator on each run, shown in full at gates, logged, sent to every phase 2 spawn and listed in the PR body, where a long list gets approved unread (the problem the feature removes) — rec: user (narrows FR-002, so fewer choices are shown to the user and the PR reviewer)
    - D5 research.md: R15; contracts/prompts.md: `feat-implementer.agent.md` — "Name them by position (`assumption 2`), never quote them" applies to every bug, but positions resolve only in the git-ignored inputs file: fix.md (committed), its deviations, the PR summary built from it and the reviewers who read it get references nobody can follow (the PR list is unnumbered, and a correction typed at a gate appears nowhere in the PR); R15's only reason is the security bug — rec: apply
    - D6 plan.md: Design, Delivery (FR-016); data-model.md: What the implementer gets — The assumptions and answers go to phase 2 spawns only, but phase 4's review-fix spawn is the same implementer (`spawn_fixes`, `<who>` implementer) and gets just `apply` and `failures`; a finding judged against assessment.md can undo a correction or a `remediation → <which>` the user chose, and FR-016 ("the implementer MUST receive") does not say whether that spawn counts — rec: apply
    - D7 research.md: R3, R4; contracts/gates.md: Reasons — Whether `question: soft` or `behaviour-change: soft` removing a default stop adds `; gates: soft` to the soft line is undecided: R3 says `assess_key`'s `soft` "adds nothing", R4 says the mark means "a setting removed a stop", while harness.md and docs/develop/workflow/_index.md describe it as a softened size gate only; the soft goldens depend on the answer — rec: apply
    - D8 data-model.md: What the PR lists (`passed_notes`) — `passed_notes` (state.sh) subtracts every `note shown:` text of the whole Log, and the new "back to 1" rule only says "an entry of phase 1 before it is skipped": an assumption shown at a gate, answered "back to 1", then repeated by the new assessment and passed with no stop would be left out of the PR list, against SC-003 — rec: apply
    - answer: approved (user: "apply the narrower assumption definition, ok for the rest")
    - answer: fix D4 (user: "apply the narrower assumption definition, ok for the rest")
    - outcome: picked D1, D2, D3, D4, D5, D6, D7, D8
- [x] 3 Plan — amended (D1, D2, D3, D4, D5, D6, D7, D8); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 36 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/034-assess-reasons/tasks.md
    - wrote: tests/step/fixtures/agents/bug-assessor/assess-assumptions.md
    - wrote: tests/step/expected/assess-all-soft.in
    - wrote: tests/step/expected/assess-all-soft.log
    - wrote: tests/step/expected/assess-all-soft.out
    - wrote: tests/step/expected/assess-assumptions.in
    - wrote: tests/step/expected/assess-assumptions.log
    - wrote: tests/step/expected/assess-assumptions.out
    - wrote: tests/step/expected/assess-assumptions-resume.in
    - wrote: tests/step/expected/assess-assumptions-resume.log
    - wrote: tests/step/expected/assess-assumptions-resume.out
- [x] known red — on 2f5a3844050c590c22e200931cea5a62d587e8d4 (6-US1): none
- [x] 6 US2 — not verified: none
    - wrote: specs/034-assess-reasons/tasks.md
    - wrote: tests/step/fixtures/agents/bug-assessor/assess-decisions.md
    - wrote: tests/step/expected/assess-gate.out
    - wrote: tests/step/expected/assess-gate.log
    - wrote: tests/step/expected/assess-gate-resume.out
    - wrote: tests/step/expected/assess-gate-resume.log
    - wrote: tests/step/expected/assess-gate-ok.out
    - wrote: tests/step/expected/assess-gate-ok.log
    - wrote: tests/step/expected/assess-gate-ok.in
    - wrote: tests/step/expected/assess-gate-override.out
    - wrote: tests/step/expected/assess-gate-override.log
    - wrote: tests/step/expected/assess-gate-override.in
    - wrote: tests/step/expected/assess-gate-security.out
    - wrote: tests/step/expected/assess-gate-security.log
    - wrote: tests/step/expected/assess-gate-security.in
    - wrote: tests/step/expected/assess-review-fixes.out
    - wrote: tests/step/expected/assess-review-fixes.log
    - wrote: tests/step/expected/assess-review-fixes.in
    - wrote: tests/step/expected/fix1-hard-approved.in
- [x] 6 US3 — not verified: none
    - wrote: specs/034-assess-reasons/tasks.md
- [x] 6 US4 — not verified:
    - T036 → commit messages checked against plan.md, Order → the branch has no commit yet, the shipper writes them in phase 8
    - wrote: specs/034-assess-reasons/tasks.md
- [x] 6 Implement [soft] — tasks done: 36 (1 not verified); checks pass
- [x] 7 Code review [soft] — auto-applied B1, S1, C1, R1, R2, R3, R4, R5; skipped C2 (reviewer: "saves a few lines per copy, and the two parallel branches read clearly as they are"); untested: US1.5 what is a question and what is an assumption (assessor prompt), US1.6 identical or related choices merged, choices with no effect left out (assessor prompt), US2.5 answers and assumptions settle the questions still open in `assessment.md`; deviation labels (implementer prompt)
    - B1 .apm/skills/feat/scripts/step.sh:4964-4968 — An open question whose recommendation is `none` with a note (`recommended: none (needs the user)`) or `n/a` is read as having a recommended answer: `assess_read` blanks only the exact word `none`, so `open questions with no recommended answer` is not raised, "ok" is accepted and logs `<question> → none (needs the user) (as recommended)`, and `question: soft` lets the run go on, against FR-007's never configurable reason; `Preferred remediation:` has a guard for a note after `none —` but accepts `none (they tie) — rec: apply
    - S1 .apm/skills/feat/scripts/step.sh — A never configurable stop fails open: only a bare `none` counts as "no recommended answer", so `recommended: none — <reason>`, `none (…)`, `None.` or `n/a` is read as a real answer; `question: soft` then goes on with it and "ok" accepts it, against FR-007 (`Preferred remediation:` already guards this form in `remediation_want`)
    - C1 .apm/skills/feat/scripts/state.sh:488-493 — shrink: the loop collecting the sub-lines of the `1 Assess` gates is written twice (`own` in cmd_redact_notes, `old` in passed_notes) — rec: apply
    - C2 .apm/skills/feat/scripts/step.sh:308-321 — shrink: canon_gates gains a second key-rank loop identical to the GATE_REASONS one, in both copies — rec: skip (saves a few lines per copy, and the two parallel branches read clearly as they are)
    - R1 .apm/skills/feat/scripts/step.sh:5081-5084 — in assess_answers, `i` holds an item's text in the longest-match loop and an array index in the loops around it — rec: apply
    - R2 .apm/skills/feat/scripts/step.sh:5134-5147 — assess_key takes a 0|1 flag and a reason that is always `-` when the flag is 0 — rec: apply
    - R3 .apm/skills/feat/scripts/step.sh:5063-5093 — in assess_answers, `sh` does not say what it holds and `rest` means first the assumption's text after its choice, later the user's answer — rec: apply
    - R4 .apm/skills/feat/scripts/step.sh:5010-5029 — `ok` in dec_fix_1 means the assessment report parsed — rec: apply
    - R5 .apm/skills/feat/scripts/step.sh:2880 — the rewritten shown_log header comment is one line well past the width of the comments around it — rec: apply
- [x] 7 review fixes — B1 → applied; S1 → applied; C1 → applied; R1 → applied; R2 → applied; R3 → applied; R4 → applied; R5 → applied; checks: mise run test:step → pass, mise run test:state → pass, mise run test:preflight → pass, mise run test:tracker → pass, mise run lint → pass, mise run test:apm → pass; not verified: none
- [x] 8 Ship
- [x] move — 2f5a384 → 3d5cf99 (PR #184): checks pass; not verified: none
    - resolved: .apm/agents/feat-implementer.agent.md — inputs list keeps instructions and secret hits (main) and assumptions (run)
    - resolved: .apm/skills/feat/scripts/state.sh — header comment keeps redact-notes (run) and let-through lines (main)
    - resolved: .apm/skills/feat/scripts/step.sh — shown_override keeps the ship fixes case (main) and the assessment case (run)
    - resolved: .apm/skills/fix/SKILL.md — phase 2 keeps the inputs file sentence (run) and the list of implementers (main)
    - resolved: docs/develop/workflow/_index.md — gates table keeps the ship row (main) and the assess row (run)
    - resolved: tests/step/run.sh — inputs_check and the untagged-records pattern keep both sides
    - resolved: docs/develop/workflow/state-file.md — secret scan part moved back after the design notes, text unchanged
    - resolved: docs/develop/workflow/fix.md — answers and assumptions go to every later implementer but the ship fixes one

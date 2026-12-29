# /feat state: Design problems are notes or blockers, and only blockers stop the run

- Branch: design-notes-blockers Worktree: /home/pierre/Projects/logistics/.claude/worktrees/brief-design-notes-blockers
- Size: medium
- Agents: specifier a9816548cebf07beb, planner ac0698180c0150a4e, tasker a39bde783ec6438e6 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional Commits, type(scope): short message, one logical change per commit, never a co-author or attribution line in commits; the PR body (not a commit message) says Closes #162; call /usr/bin/git directly, one plain command per call; run mise and gh as `rtk mise …` and `rtk gh …`, each in a response of its own; zsh: quote variables, use command rm -f / command cp -f / command mv -f; checks: mise run lint, mise run test:apm and the offline mise run test:* tasks (test:step, test:state, test:sizes, test:preflight, test:ship, test:tracker, …); step.sh, state.sh, ship.sh and preflight.sh are Bash 3.2, no jq, no Python, shellcheck clean; change an agent report format together with step.sh, tests/step and the skills; sizes.json then mise run diagrams, never edit generated blocks or CHANGELOG.md; docs live in docs/ and .claude/CLAUDE.md (docs/develop/contributing/writing-docs.md); never name private projects from outside this repo
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #162
- Gates: none

## Brief

- Size: medium — ~35 tasks expected: a report format, two step decisions, the PR record, one `gates:` key, their tests and docs
- Short name: design-notes-blockers
- Kind: feat
- Issue: #162

## Why
Someone running `/feat` is stopped after a story each time the implementer
writes anything under `Design problems:`, even "done differently, all checks
pass". Over 145 `/feat` and `/fix` runs (2026-11-23 to 2026-12-26, 391 hard
gates), 30 gates stopped on `design problem`. It was the only reason in 28 of
them, and the user overruled none. A stop should mean the user has something
to decide.

## Today
- `Design problems:` is one free-text line in the implementer's report.
  `dec_feat_6` in `step.sh` makes the story's gate hard on any value but
  `none`. With failing checks, the one automatic retry comes first.
- A failed TDD guard (`guard failed: <test> — <behaviour>`, on that same
  line) stops at once, failing checks included.
- Review fixes (`/feat` phase 7, `/fix` phase 4) must fill the field in too,
  but `step.sh` never reads it there: a real blocker goes on unseen by the
  script.
- #161 (merged) records decisions taken without the user as `decided:`
  sub-lines in the state file's Log and under **Decided without asking** in
  the PR body. That PR group is built from the code review's Log lines only.
- `gates:` in `.logistics.yml` accepts only `size` under `implement`.

## Behaviour
Labels:
- In story and review-fix reports, `Design problems:` is `none` or a list, one
  problem per line, each starting with `note:` or `blocks:`.
  - `note:` the plan was wrong or incomplete, the implementer found a way
    within the spec, and the checks pass. It says what was done and why.
  - `blocks:` the work can't be finished as specified, or finishing it would
    change behaviour that the spec or the user's answers decided.
- A failed TDD guard is always a blocker, written `blocks: guard failed:
  <test> — <behaviour>`. Its gate keeps its own reason (`guard failed`) and
  its advice.
- A line with neither label takes the existing reformat path. In reformat
  mode the implementer labels it `blocks:`, so a doubt stops the run instead
  of passing silently.
- `tdd.md` says for each of its story and review-fix `Design problems:` cases
  whether it is a note or a blocker. Its bug-mode cases stay unlabelled.
- These cases are `blocks:`: a test still red after its code is written, an
  existing test that can't be updated without a later task's behaviour, and a
  report whose Write failed.

Stops:
- A story with only notes goes on to the next story with no stop.
- A `blocks:` line always stops the run, after a story and after the review
  fixes, in `/feat` and `/fix`. It stops at once, failing checks included: no
  automatic retry first. The gate shows each blocker.
- A blocker's gate reason stays `design problem` (`US<n>: design problem` after
  a story, no prefix after review fixes).
- At a blocker gate the recommended answer is `changed` with the user's
  decision, or going back to the plan or the tasks when they are what's wrong,
  not a fresh implementer with the same instructions. `approved` keeps the work
  as built, its unfinished tasks unticked. The same holds after review fixes,
  with the answers that gate takes.
- A story with notes and failing checks gets its one retry, as today.

Record:
- The soft line counts the notes. The state file's Log lists each one.
- Notes that passed without a stop, from stories and from review fixes, are
  listed in the PR body under **Decided without asking**, beside #161's
  decisions: where it comes from (the story or the review fixes), what was
  done and why. There is no second list. They are listed when code review was
  skipped, too.
- Notes shown at a gate that stopped anyway are shown there and logged, but
  not listed as decided without asking.
- After an automatic retry, which builds on the same tree, the earlier
  attempt's notes are kept, and they count for `design-note`. After a `changed`
  answer only the new report's notes count: the gate showed the earlier ones.
  "Back to" drops the notes of the work it discards.
- Each note is listed once, "once" meaning identical text. A note already shown
  at a gate stays off the PR list when a later report repeats it word for word.
- In a `/fix` run on a security bug, the Log and the PR body carry only where
  the notes come from and how many there are. The state file is committed with
  the PR, so the text stays in the uncommitted report.

Setting:
- `implement` gains one reason key beside `size`: `design-note`, `soft`
  (the default), `hard`, `auto` or a value per size (`{ large: hard }`).
  `hard` stops after each story that has a note, with the reason `US<n>:
  design-note: hard`.
- `design-note` covers stories only. Notes from review fixes never stop.
- `design-note` under any other phase, or under `fix`, is refused with its
  line and a hint. Any other key but `size` under `implement` is still
  refused.
- Setup shows the key in its "Gates in force" line.

## Out of scope
- `/fix`'s bug fix step (phase 2): it already stops on a `scope:` deviation
  and on any status but `applied`. Its report keeps `Design problems:` as it
  is, unlabelled.
- Rebase mode, `/tiny` and `/brief`.
- A setting that softens a `blocks:` line or the reformat path.
- The number of automatic retries (#175).

## Alternatives rejected
- Labels for stories only, as the issue is written — a `blocks:` line written
  during review fixes would be silently ignored, while the label promises a
  stop.
- Labels in every mode, `/fix`'s bug fix step included — it would put a second
  label set beside `scope:` and `detail:` in one report.
- Give the notes to code reviewer 7a as claims to check — left to today's code
  review: 7a already compares the whole diff with the spec, no such stop was
  overruled, and `design-note: hard` is there for anyone who wants to see each
  note.
- Retry a blocker with failing checks before stopping — a second implementer
  with the same spec would most likely hit the same wall, one spawn later.
- A separate list of notes in the PR — the reader would have two places to
  check for decisions taken without the user.

## Acceptance
- A story whose report has only notes and passing checks goes on to the next
  story; the soft line has the count and the Log has each note.
- After an automatic retry, a note from the first attempt is still recorded,
  and a note both attempts word the same way is listed once.
- In a `/fix` run on a security bug, no note's text is in the Log or the PR
  body.
- A `blocks:` line makes the gate hard after a story and after the review
  fixes of `/feat` and `/fix`, with passing checks and with failing ones (no
  retry spawned).
- A failed guard still stops at once, with its own reason.
- An unlabelled line gives one reformat spawn, in story and in review-fix
  mode.
- Under `design-note: hard` a story with only notes stops; under `{ large:
  hard }` it stops on a large run and not on a small one. Under `design-note:
  soft` a `blocks:` line still stops.
- The PR body lists each note that passed without a stop once, under
  **Decided without asking**, also when code review was skipped.
- `tests/step`, `tests/state`, `tests/tracker` and `tests/preflight` cover the
  above. `tests/tracker` refuses `design-note` under every other phase.
- `docs/use/configure/` documents the key, and the workflow docs no longer say
  that any design problem stops the run.
- `mise run lint` and every offline test pass.

## Constraints / decisions already made
- Built on #161's notation and record, both merged.
- A repo the user didn't write can set `design-note`, but no value lifts the
  stop on a `blocks:` line or the reformat of an unlabelled one.
- A note is published in the PR: it never holds a secret value or how to
  exploit a security flaw (on a `/fix` security bug, only the count is
  published).
- `step.sh` decides, and the coordinators stay thin. The agent, `step.sh` and
  its tests, and the skills change together.
- Shell rules: Bash 3.2, no jq, no Python, shellcheck clean.
- `design-note` is a new optional key: an existing `.logistics.yml` stays valid.
- `Closes #162` goes in the PR body, never in a commit message.

## Log

- [x] 0 Setup — brief design-notes-blockers (medium), issue #162 moved to In progress; no Spec Kit hooks; run in the existing worktree, at origin/main 8a1ab69
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 A blocker always stops the run (P1); US2 A story with only notes goes on (P1); US3 The PR lists the notes nobody was asked about (P2); US4 A project stops on notes when it wants to (P3)
    - Requirements: 26; a `blocks:` line stops at once with no retry (FR-008); unlabelled line gets one reformat to `blocks:` (FR-006); passed notes listed under Decided without asking, also with code review skipped (FR-014); `/fix` security bug publishes source and count only (FR-018); `design-note` accepted only under `feat` `implement` (FR-019, FR-021)
    - Spec assumptions: 1. "Security bug" keeps today's meaning, risk area names security or is missing (recommended: keep as written); 2. `/fix`'s gate after review fixes gains no `changed` answer, so it recommends going back to the fix or the assessment (recommended: keep as written); 3. On a `/fix` security bug, blocker text is shown at the gate but not copied into the state file or PR body (recommended: keep as written); 4. A failed guard plus another blocker gives the single reason `guard failed`, the gate showing every blocker (recommended: keep as written); 5. A note worded identically by two sources is listed once under the first, and a security bug's count counts distinct notes (recommended: keep as written); 6. The "soft line" is the line reporting the story or review fixes as passed without a stop (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [hard] — D6 need you
    - D1 contracts/gates.md: Report field — A failed guard can pass as a note: `dec_feat_6` today stops on `guard failed:` anywhere in the value, but the plan refuses only an item that starts `note: guard failed:`, so `note: T012 guard failed: …` or `note: Guard failed: …` goes on silently, against FR-004
    - D2 contracts/gates.md: `state.sh review-summary <state file> <phase>` — Note text enters the PR body as live Markdown: `<!--` in a note hides the rest of the body (later notes, Not verified), `fixes #12` closes an unrelated issue on merge, `@name` notifies someone. The spec's edge case says a note cannot change how the PR body is read; `clean` only replaces control characters, and `ship.sh` checks closing keywords in commit messages only
    - D3 data-model.md: Log lines — A `/fix` bug reclassified as security keeps note text in the committed state file: `security_bug` reads only the assessment after the latest `back to`, so notes logged with their text while the risk area was `none` or `data` stay as `note:` and `note shown:` lines once a blocker sends the run `back to 1` and the new assessment says `security`. The PR list drops them, the Log does not, so FR-018 and SC-004 fail
    - D4 contracts/prompts.md: `/fix` `SKILL.md` — A user's answer at a blocker gate on a security bug is logged word for word (`answer: back to 2 (user: "…")` and `back to 2 — <words>`), and this new gate asks them to answer a blocker about the flaw; the contract only bars the text from lines the coordinator writes, so the detail can reach the committed trail through the user's words
    - D5 contracts/prompts.md: `feat-implementer.agent.md` — In `/feat`, a review-fix note about a security finding publishes free text that the existing record withholds: `fsub` and `decided_subs` keep an `S<n>` finding to its file and title, while its note goes whole to the Log and the PR with only a general prompt rule as a control
    - D6 research.md: R6; data-model.md: Notes that passed, rule 2; spec.md: FR-017 — "Back to" does not discard any code (`do_answer` only moves Current phase; nothing resets the tree), so R6's "going back to phase M redoes M and everything after it" loses notes whose work still ships: at a US2 blocker the recommended "back to 3" or "back to 5" drops US1's unshown notes, and the rerun US1 implementer, finding its tasks written, may report `none`, so the deviation is in the PR's code but not under Decided without asking (against SC-003) — rec: user (changes FR-017 and the brief's "back to drops the notes of the work it discards")
    - D7 contracts/prompts.md: `/feat` `SKILL.md` — Where the count appears is undecided: `/feat` SKILL.md defines a soft line only after the last story, and `design notes: <n>` counts one source, so a non-last story's count has no line to go on and the phase 6 soft line would show the last story's count as if it were the total (FR-013, US2 scenario 1) — rec: apply
    - D8 contracts/prompts.md: `references/harness.md` — harness.md's Override rule tells the coordinator to turn a soft verdict into a gate for "a decision no artifact called for", which is what a `note:` is; "notes never need an answer by themselves" does not amend that rule, so a coordinator can stop on the last story or a retry line because of a note (SC-001), and the override then keeps that note off the PR list — rec: apply
    - D9 contracts/prompts.md: `references/harness.md`, the Reason `design problem` bullet — Nothing says the agent redoing the work receives the blocker the user's decision answers: `next_story` and `spawn_fixes` pass no `design problem:` line, so a fresh implementer may get only words such as "take the second option" and hit the same wall (FR-010) — rec: apply
    - answer: approved (user: "apply all the findings, keep the assumptions as written")
    - answer: fix D6 (user: "apply all the findings, keep the assumptions as written")
    - outcome: picked D1, D2, D3, D4, D5, D6, D7, D8, D9
- [x] 3 Plan — amended (D1, D2, D3, D4, D5, D6, D7, D8, D9); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 40 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/031-design-notes-blockers/tasks.md
    - wrote: tests/step/fixtures/agents/implementer/fix-blocks.md
    - wrote: tests/step/expected/feat6-blocks-changed.in
    - wrote: tests/step/expected/feat6-blocks-changed.log
    - wrote: tests/step/expected/feat6-blocks-changed.out
    - wrote: tests/step/expected/feat6-blocks-checks.log
    - wrote: tests/step/expected/feat6-blocks-checks.out
    - wrote: tests/step/expected/feat6-blocks-no-nv.log
    - wrote: tests/step/expected/feat6-blocks-no-nv.out
    - wrote: tests/step/expected/feat6-blocks-resume.log
    - wrote: tests/step/expected/feat6-blocks-resume.out
    - wrote: tests/step/expected/fixes-blocks-checks-feat.log
    - wrote: tests/step/expected/fixes-blocks-checks-feat.out
    - wrote: tests/step/expected/fixes-blocks-checks-fix.log
    - wrote: tests/step/expected/fixes-blocks-checks-fix.out
    - wrote: tests/step/expected/fixes-blocks-feat.log
    - wrote: tests/step/expected/fixes-blocks-feat.out
    - wrote: tests/step/expected/fixes-blocks-fix-back.log
    - wrote: tests/step/expected/fixes-blocks-fix-back.out
    - wrote: tests/step/expected/fixes-blocks-fix.log
    - wrote: tests/step/expected/fixes-blocks-fix.out
    - wrote: tests/step/expected/fmt-problems-unlabelled-hard.log
    - wrote: tests/step/expected/fmt-problems-unlabelled-hard.out
    - wrote: tests/step/expected/fmt-problems-unlabelled.log
    - wrote: tests/step/expected/fmt-problems-unlabelled.out
    - wrote: tests/step/expected/tdd-feat6-guard-failed-two.log
    - wrote: tests/step/expected/tdd-feat6-guard-failed-two.out
- [x] known red — on 8a1ab696a042797e99d32894dfa7027150683b72 (6-US1): none
- [x] 6 US2 — not verified: none
    - wrote: specs/031-design-notes-blockers/tasks.md
    - wrote: tests/step/fixtures/agents/implementer/story-notes.md
    - wrote: tests/step/fixtures/agents/implementer/fix-notes.md
    - wrote: tests/step/expected/feat6-notes-blocks.log
    - wrote: tests/step/expected/feat6-notes-blocks.out
    - wrote: tests/step/expected/feat6-notes-hard.log
    - wrote: tests/step/expected/feat6-notes-hard.out
    - wrote: tests/step/expected/feat6-notes-last.log
    - wrote: tests/step/expected/feat6-notes-last.out
    - wrote: tests/step/expected/feat6-notes-pose.in
    - wrote: tests/step/expected/feat6-notes-pose.log
    - wrote: tests/step/expected/feat6-notes-pose.out
    - wrote: tests/step/expected/feat6-notes-retried.in
    - wrote: tests/step/expected/feat6-notes-retried.log
    - wrote: tests/step/expected/feat6-notes-retried.out
    - wrote: tests/step/expected/feat6-notes-retry.in
    - wrote: tests/step/expected/feat6-notes-retry.log
    - wrote: tests/step/expected/feat6-notes-retry.out
    - wrote: tests/step/expected/feat6-notes.in
    - wrote: tests/step/expected/feat6-notes.log
    - wrote: tests/step/expected/feat6-notes.out
    - wrote: tests/step/expected/fixes-notes-feat.log
    - wrote: tests/step/expected/fixes-notes-feat.out
    - wrote: tests/step/expected/fixes-notes-fix.log
    - wrote: tests/step/expected/fixes-notes-fix.out
    - wrote: tests/step/expected/fixes-notes-retry.in
    - wrote: tests/step/expected/fixes-notes-retry.log
    - wrote: tests/step/expected/fixes-notes-retry.out
- [x] 6 US3 — not verified: none
    - wrote: specs/031-design-notes-blockers/tasks.md
    - wrote: tests/step/expected/feat6-notes-large.log
    - wrote: tests/step/expected/feat6-notes-large.out
    - wrote: tests/step/expected/feat6-notes-override.in
    - wrote: tests/step/expected/feat6-notes-override.log
    - wrote: tests/step/expected/feat6-notes-override.out
    - wrote: tests/step/expected/fixes-notes-security.log
    - wrote: tests/step/expected/fixes-notes-security.out
    - wrote: tests/step/expected/fixes-notes-security-hard.log
    - wrote: tests/step/expected/fixes-notes-security-hard.out
- [x] 6 US4 — not verified: none
    - wrote: specs/031-design-notes-blockers/tasks.md
- [x] 6 Implement [soft] — tasks done: 40 (0 not verified); checks pass
- [x] move — 8a1ab69 → 7d559f8 (before 7 Code review): checks pass; not verified: none
- [x] 7 Code review [soft] — auto-applied B1, B2, C1, R1, R2, R3, R4, R5
    - B1 tests/step/run.sh:4633-4636 — missing: no test covers the review-fix notes of an ordinary `/fix` bug after `back to 2`, the answer this feature recommends at a blocker gate; both `/fix` note paths tested start from a Log with no `back to`, so a return of the old behaviour (an ordinary bug read as a security one, its notes reduced to a count) would pass every suite — rec: apply
    - B2 docs/develop/workflow/fix.md:152 — wrong: the page lists the review fixes' gate answers as only `back to 2`, `back to 1`, `approved` or `stop`, but `answer_valid` takes `back to` 1 to 4 there; 2 and 1 are only the recommended ones — rec: apply
    - C1 .apm/skills/feat/scripts/state.sh:723-785 — shrink: `passed_notes` keeps three parallel arrays (`n_src`, `n_txt`, `n_cnt`), a `known` list beside `shown` and a second loop to build `NTS` — rec: apply
    - R1 .apm/skills/feat/scripts/step.sh:2702-2707 — Rewrite the `own` paragraph of the `live_notes` header comment as plain sentences — rec: apply
    - R2 .apm/skills/feat/scripts/step.sh:2736-2739 — Untangle the `problems_read` header comment — rec: apply
    - R3 .apm/skills/feat/scripts/step.sh:2692-2693 — Fix the elliptical sentence in the design problems section comment — rec: apply
    - R4 .apm/skills/feat/scripts/step.sh:4687 — Say in `dec_feat_6` what `retry` holds and why its Log line is queued late — rec: apply
    - R5 .apm/skills/feat/scripts/step.sh:5589 — Reword the comment on the `design problem:` collection in `show_gate` — rec: apply
- [x] 7 review fixes — B1 → applied; B2 → applied; C1 → applied; R1 → applied; R2 → applied; R3 → applied; R4 → applied; R5 → applied; checks: mise run lint → pass, mise run test:step → pass, mise run test:state → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:tracker → pass, mise run test:sizes → pass, mise run test:apm → pass, mise run docs → pass; not verified: none
- [x] 8 Ship

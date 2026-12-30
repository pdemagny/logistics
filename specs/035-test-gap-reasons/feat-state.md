# /feat state: /fix goes on after its test when what's left can't be checked here

- Branch: test-gap-reasons Worktree: /home/pierre/Projects/logistics/.claude/worktrees/test-gap-reasons
- Size: medium
- Agents: specifier abbfa4851f04ce35e, planner a28ccaa767a5021de, tasker a5936b949f258a0c3 (for SendMessage)
- Current phase: done (shipping)
- Conventions: conventional commits type(scope): short message, one logical change per commit, never a co-author or attribution line in commits; Closes #165 in the PR body only, never in a commit; stage only files of this task; call /usr/bin/git directly, one plain command per call (cd <worktree> && /usr/bin/git …, no heredocs, pipes or globs); rm/cp/mv are aliased to -i, write command rm -f; follow .claude/CLAUDE.md (sizes.json is the source, never edit sizes.tsv or sizes-start/end blocks by hand, mise run diagrams regenerates and docs/img is committed with docs/diagrams; agents, step.sh, tests/step and skills change together; Bash 3.2, no jq, no Python in step.sh/ship.sh/preflight.sh/trail.sh; /feat-only words stay out of harness.md, rebase.md, move.md); checks: mise run lint, mise run test:apm and the mise run test:* tasks in mise.toml; never edit CHANGELOG.md or versions by hand; docs pages follow docs/develop/contributing/writing-docs.md; never name private projects
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #165
- Gates: none

## Brief

- Size: medium — ~40 tasks expected; same shape as #163 (36 tasks): the tester's report, `step.sh`, `tracker.sh`, the PR body, docs, plus the #180 fix
- Short name: test-gap-reasons
- Kind: feat
- Issue: #165

## Why
A `/fix` run stops after its test on every `partial` verdict, whatever the
cause. Counted over 145 `/feat` and `/fix` runs (2026-11-23 to 2026-12-26),
phase 3 stopped 24 times, 22 of them for the verdict alone, and the user
overruled the recommendation twice. Most often nothing on the machine could
have closed the gap (a live service, a real workflow run) and the answer was
"ship with partial". A gate that is always approved costs a wait and teaches
the user to approve without reading. Part of epic #169.

## Today
- `test_rows` in `step.sh` makes every `partial` a hard gate. The report's
  `Missing for verified:` is one free-text line, so the script can't tell a
  live check from a regression.
- `unaccounted` in `step.sh` compares the tester's items with the given ones
  word for word. A tester that did the check but reworded the item causes a
  gate, even on `verified`.
- After the review fixes or a move a fresh tester runs, and a second
  `partial` asks again about a gap the user already accepted. Testers word
  the same gap differently each time.
- The PR's "Not verified" section holds the implementers' and the shipper's
  items, not the gaps the tester found. For any verdict but `verified`,
  `ship.sh` writes "shipped on the user's decision (logged)".
- `gates: fix: test:` in `.logistics.yml` takes only `size`.
- #180: after "back to 3" or later, `latest_who` and `not_verified_lists`
  read the Log only from the "back to" entry on, so the implementer's not
  verified items reach neither the new tester nor the PR.

## Behaviour
**Kinds of gap**
- With a `partial` verdict, the tester lists each gap on its own line under
  `Missing for verified:`, starting with its kind:
  - `can't run here:` nothing the user could approve or start would let the
    check run on this machine (live credentials, a real run of the workflow,
    a symptom that never reproduced). The line says what is missing.
  - `needs approval:` the check could run here once the user approves a
    command or starts something. The line names it.
  - `regression:` the symptom is fixed, but the fix broke, or changed for the
    worse, something that worked before.
- When the symptom still shows, or a check fails for another reason than a
  regression, the verdict is `failed`, as today. A `failed` report lists its
  gaps too, and they reach the PR if the user ships it.
- When the reproduction was not run after the fix (`Reproduction (post-fix)`
  is `skipped` or `not-run`), the first gap says so in a fixed form:
  `<kind>: symptom not checked after the fix — <what is missing>`.
- Broken reports, which get the usual single reformat turn, then a gate:
  - a gap with no kind, or an unknown one;
  - `partial` with no gap, or `verified` with one;
  - a reproduction not run and no gap that says so.

**What stops**
- Only `can't run here:` gaps and no failed check: the run goes on without
  asking. The one-line summary counts the gaps and the Log lists them.
- This holds even when the original symptom could never be checked after the
  fix. That gap is then the first item under "Not verified" in the PR.
- `needs approval:` stops by default, `regression:` always, with no automatic
  retry. The gate lists every gap, those that would not have stopped the run
  included.
- A failed check (the verdict `failed`, or any item reported `→ fail`) always
  stops or goes back to the fix: a first `failed` still gets its one
  automatic retry. Tests already red on the base that the user accepted don't
  count as failed.

**Not verified items by number**
- The tester gets the not verified items numbered and answers each by its
  number; `step.sh` matches the numbers, never the words. Rewording an item
  no longer stops the run.
- A number left out stops the run (`unaccounted items`), whatever the
  verdict, with no reformat turn.
- A gap that comes from a given item carries that item's number.

**Accepted gaps**
- `ship with partial` accepts every gap the gate listed.
- Each later tester of the run gets the accepted gaps as a numbered list. It
  copies the line exactly when the gap is the same; when it is wider or
  different it writes a new line. Only new lines are judged. This covers all
  three kinds, whatever the settings.
- "back to 1" and "back to 2" drop the accepted gaps, since the fix is
  redone. "back to 3" and later keep them.
- After the review fixes, the run goes on to the ship when the verdict is
  `verified`, or `partial` with only accepted gaps and gaps that don't stop.

**PR body**
- "Not verified" lists the last test's gaps with their kind, beside today's
  items. An item both the implementer and the tester report, matched by its
  number, appears once, as the tester's line.
- The shipper drops a gap only when it ran that check itself and it passed. It
  never drops a `regression:`.
- The verdict line shows the last test's verdict, so `verified` after an
  earlier accepted `partial` reads `verified`.
- It says the user decided only when that test's gaps include one the user
  accepted, also after "back to 3" or later, or the user answered `ship with
  failed`. When no gate asked, it says the run went on without asking and
  points to "Not verified".
- The closing line for the issue stays, even when the symptom was not checked.
- For a security bug, the Log and the PR give the number of gaps per kind,
  not their text.

**Settings**
```yaml
gates:
  fix:
    test:
      cant-run-here: hard      # default soft
      needs-approval: soft     # default hard
```
- Both take `soft`, `hard`, `auto` or a value per size, like every reason key.
- `needs-approval: soft` never runs the command: the run goes on with the
  check not done, listed in the PR.
- No setting lifts a `regression:`, a failed check, or an unaccounted item.

**#180**
- Only "back to 1" and "back to 2" drop the implementers' not verified items.
  After "back to 3", "back to 4" or "back to 5" the tester, the shipper and
  the PR still get them.
- The tester gets the latest list of each implementer since the last "back to
  1" or "back to 2", as the shipper does, not only the newest list.
- The review fixes' list also survives "back to 4": that code is still in the
  tree. A newer list from the same implementer line replaces it, as today.

## Out of scope
- `/feat`: its gates and its not verified items don't change.
- The first `failed` verdict's automatic retry, and the gate after it.
- Running a command that needs approval without asking.
- Closing two issues from one state file: `ship.sh` keeps one closing line.
- The other stops of epic #169 and the settings of #177.

## Alternatives rejected
- Go on with an unchecked symptom only when a new test covers the cause — the
  tester would have to judge what "covers" means.
- Always stop when the symptom check didn't run — a bug that isn't reproduced
  already stops at the assessment, which no setting lifts, and a person still
  merges the PR.
- Carry over only `can't run here` and `needs approval` gaps — the user would
  answer the same regression twice; a wider one is a new line and stops.
- Carry over by kind (accept one, all later ones pass) — a new gap would go
  through without being seen as new.
- Compare the gaps' text between two reports — testers reword them.
- Ship #180 as its own `/fix` first — the user wants both together: same
  functions, same tests, one run.
- A reformat turn for unaccounted items, as the issue says — matching by
  number removes the rewording problem itself, and the turn could push a
  tester to invent a result for a check it skipped. The cost: a tester that
  forgets a number stops the run at once.
- Leave the closing line out of the PR when the symptom was not checked — the
  PR says `partial` and lists the gap first, and the person merging decides.

## Acceptance
- A fix whose only gap is a live check goes from phase 3 to phase 4 without a
  gate, and its PR lists that check under "Not verified" without claiming a
  user decision.
- `tests/step` covers:
  - each kind alone, and `can't run here:` beside each of the other two;
  - an unchecked symptom, listed first;
  - `can't run here:` with an item reported `→ fail` (stops);
  - each broken report above (reformat turn, then a gate);
  - a first `failed` that lists gaps (goes back to the fix);
  - a reworded item with its number (goes on), and a number left out (stops)
    for `verified` and `partial`;
  - a second cycle with the same accepted gap (goes on), for each kind, and
    with a wider one (stops);
  - `cant-run-here: hard` (stops) and `needs-approval: soft` (goes on,
    logged), and a regression that stops under both;
  - "back to 2", "back to 3" and "back to 4", for the accepted gaps and for
    the implementers' items (#180).
- `tests/ship` covers both wordings of the verdict line, `verified` after an
  accepted `partial`, the tester's gaps in "Not verified" (one shared with an
  implementer listed once), and a security bug.
- `tests/tracker` and `tests/preflight` cover the two keys: parsed, shown in
  force at setup, a bad value or a wrong phase refused with its line and a
  hint.
- `docs/use/configure/gates.md`, `docs/use/run/fix-a-bug.md` and
  `docs/develop/workflow/` describe the new behaviour.
- `mise run lint` and `mise run test:apm` pass.

## Constraints / decisions already made
- Builds on #161's `gates:` notation and #163's reason keys, both on main.
- Replaces the rule "Shipping without `verified`" in `fix/SKILL.md` and its
  copies in `docs/use/run/fix-a-bug.md` and `docs/develop/workflow/fix.md`:
  gaps that don't stop now ship without the user's explicit decision. A
  `regression:` or `failed` still needs it.
- Constitution principle II (a fix is not called fixed until verified) holds:
  the PR gives the verdict as `partial`, never as verified, and the user
  decides on the merge.
- The agent, `step.sh`, its tests and the skills change together: the report
  format is parsed. `/fix`'s coordinator stays thin.
- `step.sh`, `ship.sh` and `state.sh`: Bash 3.2, no jq, no Python.
- `state.sh`, `step.sh` and `tracker.sh` each hold a copy of the reason
  lists.
- A run started before this ships can hold a report with no kinds: it gets
  the reformat turn, not a crash.
- An older logistics refuses a `.logistics.yml` with the new keys; the docs
  say so, as for #163's.
- PR #188 (open, #164) changes `step.sh`, `state.sh`, `tracker.sh`,
  `fix/SKILL.md` and the gates docs too: expect a rebase.
- The PR also resolves #180. The shipper writes only the closing line for
  #165, so `Fixes #180` is added to the PR body by hand.

## Log

- [x] 0 Setup — brief test-gap-reasons, medium, board on, no repository gates, no hooks allowed
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 A fix whose only gap can't be checked here goes on (P1); US2 A gap the user can act on, or a regression, stops and shows everything (P1); US3 An accepted gap is not asked about again (P2); US4 The PR says what was checked, what was not and who decided (P2); US5 Not verified items are matched by number and survive a "back to" (P2); US6 A project sets whether each kind stops (P3)
    - Requirements: 33; gap kinds and broken-report forms (FR-001 to FR-006); only can't-run-here gaps go on, regression and failed checks always stop (FR-007 to FR-009); accepted gaps carried until "back to 1" or "back to 2" (FR-012 to FR-015); PR "Not verified" and verdict line (FR-016 to FR-021); keys cant-run-here and needs-approval (FR-022 to FR-025); #180 (FR-026 to FR-028)
    - Spec assumptions: 1. A given item answered `missing` with no gap carrying its number is a broken report, one form beyond the brief's list, following the tester's existing rule (recommended: keep as written); 2. A post-fix reproduction reported `fail` with a verdict other than `failed` counts as a failed check and stops (recommended: keep as written); 3. A `partial` or `verified` report with a given item `→ fail` stops with no automatic retry (recommended: keep as written); 4. The automatic retry after a `failed` test drops the accepted gaps, as "back to 2" does (recommended: keep as written); 5. Only `ship with partial` accepts gaps, not `ship with failed` (recommended: keep as written); 6. `gates: fix: test: size: hard` still stops on every verdict (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] move — e286a82 → 4457e8b (before 4 Design review): checks pass; not verified: none
- [x] 4 Design review [hard] — D8, D9, D10 need you
    - D1 contracts/gates.md: Answers at `3 Test` (also research.md R13, data-model.md Log lines) — On a security bug, a command approved at the test's gate is logged in clear (`- [x] 3 Test — approved: <command>`), and that command is what the `needs approval:` gap's text names, so the committed state file publishes gap text against FR-020
    - D2 contracts/gates.md: PR body (`ship.sh`, fix mode) — A gap the shipper rewords fails open twice: `ship.sh` finds no exact match, so it treats the original gap as dropped, and prints the reworded line with "the file's other lines, as today", which is live Markdown (a `<!--`, `Fixes #12` or `@name` in it works), against FR-017 and FR-021
    - D3 contracts/prompts.md: `feat-shipper.agent.md`, fix mode — The shipper's `Summary:` for a security bug can still publish gap text: the current agent tells it to give "the results of test.md's checks table" with no security exception, and that table records each check not run with its reason; the planned "gives no gap's text" line contradicts it without replacing it
    - D4 contracts/prompts.md: `fix/SKILL.md`, Phase 3, hard, `needs approval: <n>` — The gate recommends approving any command a `needs approval:` gap names, but that command can come from the bug report of an untrusted author, or fetch from the network, which are the cases the tester's rules refuse to run without approval; the user gets a recommendation to run it with no word on its origin
    - D5 research.md: R5. What a failed check is — The known-red exemption lets a tester's own label turn a failure into a non-failure, and no validation case covers a label naming a test that is not on the accepted list or another base
    - D6 data-model.md: The private file — The private file is matched against "the latest `accepted gaps:` record" with no lower bound, so read literally a security bug's accepted gaps, a `regression:` included, survive "back to 1", "back to 2" or the automatic retry
    - D7 research.md: R13. A command approved at the test's gate — `fix_lists` also fills the `approved commands` of phase 2's implementer (`next_fix`), so a command approved for a re-test is also given to a later fix agent, though data-model.md lists it for the tester only
    - D8 spec.md: FR-017; plan.md: Design "PR body"; research.md: R11 — FR-017's shipper drop rule can almost never apply, yet it is built end to end: a `can't run here:` gap is by definition not runnable on this machine, a `needs approval:` command is one the shipper is told never to run, and a `regression:` is never dropped; the plan still puts the gaps in the shipper's inputs, adds prompt lines read on every run, has `ship.sh` match the shipper's file against `test-gaps` line by line (a reworded or forgotten line silently removes a gap from the PR) and adds test cases for it — rec: user (removes a requirement and an acceptance scenario)
    - D9 plan.md: Design "Security bug"; research.md: R10; data-model.md: The private file — A second storage path exists only for a rare case (a security bug, an accepted `partial`, then another test cycle): `reports/3-accepted.in.md` written through `state.sh inputs`, the `accepted gaps: <n>` record, the count check, `item:` lines, a changed untagged-records check and tests for a deleted or edited file — rec: user (removes a requirement of the spec)
    - D10 research.md: R8; data-model.md: Accepted gap — Matching accepted gaps also by the item's text makes `accepted_gaps` rebuild the numbered item list of every earlier accepted test on each call, and adds item lines, renumbering rules and test cases, although the gap text is already required to name the check and read alone without its number — rec: user (loosens which gaps pass as already accepted)
    - D11 contracts/gates.md: Output — Every gap's full text is printed to the coordinator on soft decisions too, although it only shows the count there and the lines are already in the Log and the PR — rec: apply
    - D12 research.md: R5. What a failed check is — R5 is false about the code: `fail_items` does not require the known-red list to be accepted, since `kr_item` returns a match whenever a list is recorded on the base (KR_HAS) and only `kr_reason` reads KR_OK, so reusing it as described lets an unaccepted known-red `→ fail` pass the test without a stop (against FR-009 and SC-002) — rec: apply
    - D13 contracts/gates.md: PR body (ship.sh, fix mode) — ship.sh decides that a gap was dropped by the exact absence of its line in the shipper's LLM-written file, so a line copied with one changed character drops the gap and then prints the altered copy among "the file's other lines" raw, not as a code span, where a `Fixes #12` or `@name` in it is live (FR-021), with its kind rule (a regression is never dropped) bypassed for that copy — rec: apply
    - D14 contracts/gates.md: `state.sh` — `shipped-verdict` reads "the latest `3 Test` line with a verdict" but only says where the verdict is for leading-word and `failed check:` lines, while `gates: hard; verdict: verified` (or `failed`) and `unaccounted items: …; verdict: <v>` lines carry it after `verdict: `, so with `size: hard` a verified re-test can be skipped and an earlier accepted `partial` printed; for a security bug it also does not say how "its gaps include an accepted one" is read — rec: apply
    - D15 data-model.md: Accepted gap — "The item's own text", which decides whether an accepted gap is the same (R8), is not defined as the whole item line or its check part; with the whole line, a later implementer list that rewords only the why of the same check makes the accepted gap look new once the tester adds the item's number — rec: apply
    - D16 contracts/prompts.md: `fix/SKILL.md` — A soft `partial` with gaps is new, and the harness lets the coordinator override a soft verdict that holds something surprising, such as "a check that can't pass without a design change"; nothing in the planned skill text says a gap is no such reason, so the coordinator can bring back the stop this feature removes — rec: apply
    - D17 contracts/gates.md: Decision, first match wins — Which gaps the leading `partial: <n> gap(s) (<counts>)` counts is not said: the data-model example counts an accepted gap, while R6 says the counts per cause are the new gaps only and the quickstart says "only the new gap counted" — rec: apply
    - D18 contracts/gates.md: PR body (ship.sh, fix mode) — What the PR body does when the new `state.sh test-gaps` call fails is not said, and ignoring it would print `Not verified: none` under a partial verdict — rec: apply
    - answer: approved (user: "apply all")
    - answer: fix D8 (user: "apply all")
    - answer: fix D9 (user: "apply all")
    - answer: fix D10 (user: "apply all")
    - outcome: picked D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18
- [x] 3 Plan — amended (D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 41 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/035-test-gap-reasons/tasks.md
    - wrote: tests/step/expected/gap-cant-ship.in
    - wrote: tests/step/expected/gap-cant-ship.log
    - wrote: tests/step/expected/gap-cant-ship.out
    - wrote: tests/step/expected/gap-cant.log
    - wrote: tests/step/expected/gap-cant.out
    - wrote: tests/step/expected/gap-reformat.in
    - wrote: tests/step/expected/gap-reformat.log
    - wrote: tests/step/expected/gap-reformat.out
    - wrote: tests/step/expected/gap-regression.log
    - wrote: tests/step/expected/gap-regression.out
    - wrote: tests/step/expected/gap-symptom.log
    - wrote: tests/step/expected/gap-symptom.out
- [x] known red — on 4457e8bd85c8db9cb82aa1957feab34333831536 (6-US1): none
- [x] 6 notes — US1: 1
    - note: the plan splits the verdict's reading and the PR body's fallback between US1 and US4 — `shipped-verdict` already reads the verdict on every form of the last test's line, and `build_body` already renders the whole verdict table and says when the gaps can't be read back (part of T022, T023 and T029) — T010 and T011 cite the same contract tables, and half a table would have printed a wrong line in between
- [x] 6 US2 — not verified: none
    - wrote: specs/035-test-gap-reasons/tasks.md
    - wrote: tests/step/expected/gap-approval.log
    - wrote: tests/step/expected/gap-approval.out
    - wrote: tests/step/expected/gap-approved.in
    - wrote: tests/step/expected/gap-approved.log
    - wrote: tests/step/expected/gap-approved.out
    - wrote: tests/step/expected/gap-failed.log
    - wrote: tests/step/expected/gap-failed.out
- [x] 6 US3 — not verified: none
    - wrote: tests/step/expected/gap-accepted.in
    - wrote: tests/step/expected/gap-accepted.log
    - wrote: tests/step/expected/gap-accepted.out
    - wrote: tests/step/expected/gap-wider.log
    - wrote: tests/step/expected/gap-wider.out
    - wrote: specs/035-test-gap-reasons/tasks.md
- [x] 6 notes — US3: 1
    - note: quickstart.md's accepted-gap row asks for a second test "with every key hard", but the two keys only exist from US6 on — the row is tested with the default settings and with `size: hard`; the same case with `cant-run-here: hard` and `needs-approval: hard` is left for T037 to add — US3 is built before the keys
- [x] 6 US4 — not verified: none
    - wrote: specs/035-test-gap-reasons/tasks.md
    - wrote: tests/step/expected/gap-security.out
    - wrote: tests/step/expected/gap-security.log
- [x] 6 notes — US4: 2
    - note: contracts/gates.md says a `count:` line of `test-gaps` goes in the PR body as it is — ship.sh leaves out the leading `count: ` key, so the item reads `- can't run here: 2 (security bug: text not published)` — the key is for the scripts, as `gap: ` is, and means nothing to the PR's reader
    - note: data-model.md does not say whether `redact-notes` keeps a gap's kind — it keeps the kind and removes the rest, the item number included — a redacted line then still parses as a gap, and the kind is no private text
- [x] 6 US5 — not verified: none
    - wrote: specs/035-test-gap-reasons/tasks.md
    - wrote: tests/step/expected/gap-unaccounted.out
    - wrote: tests/step/expected/gap-unaccounted.log
- [x] 6 notes — US5: 1
    - note: T031 asks for `step.sh` code that T007 and T015 had already brought — no line of `step.sh` was changed for it; T032's cases check that the `unaccounted items` gate logs and prints the gaps and that `approved` there re-runs the verdict rows without `gates: hard` — the gate and its answer share the functions those tasks wrote
- [x] 6 US6 — not verified: none
    - wrote: specs/035-test-gap-reasons/tasks.md
- [x] 6 notes — US6: 1
    - note: T041 asks that no file carries a closing reference for the two issues, but the design documents of this feature (spec.md, plan.md, tasks.md, the state file) name them in prose — nothing was changed there; no commit exists yet and no file under .apm, docs or tests holds one — GitHub closes an issue from a commit message or a PR body only, so the line for issue 180 still has to be added to the PR body by hand once the PR is open
- [x] 6 Implement [soft] — tasks done: 41 (0 not verified); checks pass
- [x] 7 Code review [hard] — A1 need you
    - B1 .apm/skills/feat/scripts/state.sh:856 — `test-gaps` prints nothing and succeeds when the last test's line says `partial` but has no gap sub-line under it, so the PR reads "Not verified: none" beside a `partial` verdict; a run whose `partial` was accepted before this version ships reaches it (reproduced: `state.sh test-gaps tests/state/fixtures/tagged-fix-10.md` prints nothing, exit 0, while `shipped-verdict` prints `partial — ship with partial`), against FR-016 "it MUST say so and MUST NOT read `none`" — rec: apply
    - S1 .apm/skills/feat/scripts/state.sh — `redact-notes` removes the approved command and the gaps' text at the test's gate but keeps the user's quoted words there, which can repeat them, when a bug is later found to be a security one (FR-020)
    - A1 - — US4.7 gaps that can't be read back are said so, never `none` — rec: user apply (criterion not met)
    - C1 .apm/skills/feat/scripts/step.sh:2422-2423 — shrink: the two identical `gap:` / `gap accepted:` case arms, written out in three places — rec: apply
    - C2 .apm/skills/feat/scripts/step.sh:5746-5750 — shrink: `failed_checks` runs `fail_items` over the items and then looks each one up in `FAILS`, only to learn what `kr_item` says directly — rec: apply
    - R1 .apm/skills/feat/scripts/state.sh:778-801 — In `cmd_shipped_verdict`, stop skipping the older loop with `R0=${#G[@]} ship=` — rec: apply
    - R2 .apm/skills/feat/scripts/state.sh:837-842 — In `cmd_test_gaps`, the counts arm reuses `l`, the current Log line, as its own loop variable — rec: apply
    - R3 .apm/skills/feat/scripts/state.sh:712-728 — `test_unasked` returns 0 by falling off the end of its loop — rec: apply
    - R4 .apm/skills/feat/scripts/step.sh:2476-2479 — In `uncovered`, `i` is the integer index of the loops above and then holds an item's text — rec: apply
    - R5 .apm/skills/feat/scripts/step.sh:5789-5790 — The `elif (( TR_GATES ))` branch of `test_rows` writes `verdict: verified` without showing why only a verified gets there — rec: apply
    - R6 .apm/skills/feat/scripts/step.sh:1526-1531 — `gaps_want` reads `Missing for verified` again after each other field with a bare `pget "$k"` — rec: apply
    - [std]1 .apm/skills/feat/scripts/step.sh:2422-2423 — judgement: the same pair of case arms stripping `    - gap: ` and `    - gap accepted: ` before `gap_split` is written in `accepted_gaps` and in `uncovered` — rec: skip (two short arms in loops that otherwise differ; a helper saves about two lines)
    - answer: approved (user: "ok")
    - outcome: picked B1, S1, A1, C1, C2, R1, R2, R3, R4, R5, R6; rejected [std]1 (as recommended)
- [x] 7 review fixes — B1 → applied; S1 → applied; A1 → applied; C1 → applied; C2 → applied; R1 → applied; R2 → applied; R3 → applied; R4 → applied; R5 → applied; R6 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:state → pass, mise run test:step → pass, mise run test:ship → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:measure → pass, mise run test:secret-scan → pass, mise run test:story → pass, mise run test:sizes → pass, mise run test:preflight → pass, mise run test:trail → pass; not verified: none
- [x] 7 notes — review fixes: 2
    - note: S1 names the answer, override and "back to" lines of the test's gate — .apm/skills/feat/scripts/state.sh: `redact-notes` also covers the `3 Test — unaccounted:` line — that gate logs it from the same answer
    - note: B1's error covers the last test as `test-gaps` finds it, a tagged `3 Test` line — a Log with untagged gate lines only (an older format) still prints no gap and no error, as the existing test in tests/state expects — the accepted fix names the last test's line, and nothing else was changed
- [x] 8 Ship

# /feat state: a check already broken on main is recognised in any phase and asked about once

- Branch: known-red-checks Worktree: /home/pierre/Projects/logistics/.claude/worktrees/known-red-checks
- Size: medium
- Agents: specifier adc12ed9c004c34d9, planner a8ea0381007ec8685, tasker a38460a641fc273e1 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Follow .claude/CLAUDE.md and AGENTS.md. Conventional commits type(scope): short message, one logical change per commit, feat/fix subjects written for users; never a Co-Authored-By line (the user is the only author); Closes #N only in the PR body, never in a commit. Call /usr/bin/git directly, one plain command per call (no heredocs, pipes or globs); zsh: quote variables; rm/cp/mv are interactive aliases, use command rm -f / command cp -f / command mv -f; never bare git stash. Checks: mise run lint, mise run test:apm and the offline mise run test:* tasks (test:step for step.sh). step.sh, ship.sh, preflight.sh, trail.sh: Bash 3.2, no jq, no Python, shellcheck clean. Change agents, step.sh, tests/step and the skills together; keep /feat-only words out of harness.md, rebase.md, move.md. sizes.json is the source, then mise run diagrams; never hand-edit sizes.tsv, sizes-start/end blocks, docs/img, CHANGELOG.md or versions. Update docs/ (Hugo pages, relative links) and gates.d2/chain.d2 when gates change. Never name private projects in the repo.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #15
- Gates: none

## Brief

- Size: medium — ~45 tasks expected: four agents, the record, matching and gate in `step.sh`, its fixtures, both skills and the docs
- Short name: known-red-checks
- Kind: feat
- Issue: #15

## Why
A project check that already fails on main (docs build, lint, link check)
stops a `/feat` or `/fix` run as if the run had broken it. The run can't fix
it by retrying, so the user is asked to carry on with something that has
nothing to do with the feature. The user wants to be asked at most once per
broken check, without the run hiding what it broke itself.

## Today
#152 handles **tests** already red on the run's base commit (the merge base
of the branch and `origin/<default>`):
- The first implementer, while the tree still equals the base, runs the
  checks before its first edit and lists the failing tests (`Known red:`).
  `step.sh` logs the list, asks once, and passes the accepted list to later
  implementers, the `/fix` tester and the shipper. A check whose only
  failures are on it is reported `fail (known red on <base7>: <test>, …)`.

What it misses:
- Its wording covers tests only, not a build, a lint or a link check.
- The record is taken once, at the first story. In two runs that story
  recorded `known red: none`, then a docs build broken on main failed at the
  last story, which got a retry that couldn't help and a stop. A third run
  stopped on the same build.
- Code reviewers never get the accepted list.
- After a move onto a new main the list is dropped, and every failing check
  counts as the run's own.

## Behaviour
- **Up front**: the first implementer's record covers every check it runs
  before its first edit, not only tests. It runs no more checks than today.
- **On failure**: when a check fails with an error that is not on the
  record, in any phase that runs the project's checks (a story, the review
  fixes, `/fix`'s fix and test, the ship and its fixes, the checks after a
  move), that check alone is rerun on a clean copy of the base commit. An
  error that also appears there is already broken on main and joins the
  record. A healthy check is never rerun.
  - The comparison comes before any edit made to fix the failure, so an
    agent never repairs main by accident. A failure the run expects (a test
    it just wrote, or one its change is meant to update) is not compared.
  - One rerun per check and per base: later failures of that check use its
    result.
- **Error by error**: a test is identified by its name; any other error by
  its file and message, without its line number, or by its message alone
  when it names no file. A check passes as already broken only when every
  error it shows is on the record. One error that isn't is the run's own
  failure, handled as today (one retry, then a gate).
  - Occurrences count: more errors with the same file and message than the
    base shows is the run's own failure.
  - Paths are compared relative to the root of the tree checked, and the
    parts of a message that change at every run (durations, temporary
    paths) are ignored.
- **A check that stops at its first error** (a build) can't show what the
  run broke behind that error. The agent marks a check that stopped before
  its end, and treats it as such when unsure. The gate says so before the
  user answers, and the PR lists the check as unable to verify this change.
- **One question per broken check**: the first time a check turns out to be
  broken on main, the run stops at the gate #152 added, with no retry before
  it, and shows the check and all the errors it has on the base. `approved`
  carries on, and covers all of them in every later phase on that base: the
  same check is not asked about again there. The user can also have it fixed
  in the run, as today. A second broken check found later gets its own
  question. Checks found broken at the same boundary share one stop.
- **Together with the run's own failure** (in the same check or another):
  the run's own failure gets its retry first; the question about the broken
  check comes at the next stop, or at the next boundary where the run has no
  failure of its own.
- **At the ship**, a newly found broken check stops before anything is
  pushed. `approved` ships; having it fixed ships again afterwards. A ship
  spawn that only reruns the checks, once the PR is open, compares it and
  lists it as not verified.
- **Code review** gets the accepted list: a check accepted as already broken
  is neither a failed check nor a finding there.
- **After main moves**: a check that fails is compared with the new base.
  Same errors there: the earlier answer holds, with no stop, and the Log
  says so. An error there that wasn't accepted: the user is asked. An error
  that is not on the new base is the run's own failure.
  - An error already on the new base never undoes the move: the move is kept
    and the question is asked at that boundary.
  - `/feat rebase` and `/fix rebase`, on a PR already shipped, ask before
    they push.
- **When the comparison can't be made** (the clean copy fails for its own
  reasons, such as missing dependencies, or the rerun is killed or times
  out), the failure counts as the run's own, as today, and the gate says why
  main could not be compared.
  - The run installs nothing in the clean copy; it only reuses what is
    already on the machine. An error caused by something missing in the copy
    is never evidence that main is broken, even when the run's own check
    shows the same one.
- The PR lists each check accepted as already broken, with its errors: paths
  relative to the repository, secret values redacted, the first 20 per check
  then a count. The gate and the state file, which is committed, follow the
  same rule. Matching uses the full list, kept where it is not published.

## Out of scope
- Fixing the broken check, or filing an issue for it without being asked.
- Remembering an answer from one run to the next.
- Naming the project's checks in `.logistics.yml` (#171). This works with
  the checks the conventions name today, and doesn't wait for #171.
- A new setting in `.logistics.yml` for this behaviour.
- `/tiny`.

## Alternatives rejected
- Only record up front, running every check at the first story — every run
  pays for all the checks, and it still misses the checks only the ship runs
  and anything after main moves.
- Only compare on failure, dropping #152's record — one rule instead of two,
  but it reworks a mechanism that shipped two weeks ago and is tested.
- Accept the whole command once it is red on main — hides every new error in
  that check for the rest of the run.
- Compare the number of errors — fix one, add one, and the new one is hidden.
- Let the first answer cover every check later found broken on main — the
  user loses the choice for the second one. For the same broken build the
  user carried on in two runs and had it fixed in a third.
- Never ask, only list it in the PR — same reason, and a broken main gets
  easy to ignore.
- Ask again when an accepted check shows another error of the same base —
  one question per check: the gate already showed all its errors there.
- Install dependencies in the clean copy — slower, and it uses the network.
  The cost is accepted: where nothing can be reused, the comparison often
  can't be made and the run stops as it does today.
- Ask again after every move — repeats a question whose answer hasn't
  changed when the errors are the same.

## Acceptance
- First story records nothing red, a later story's docs build fails with an
  error that is also on the base: no retry, one gate naming the check. After
  `approved`, later stories, code review, review fixes and the ship don't
  stop on it.
- Lint red on the base with 3 errors, accepted, then the run adds a fourth:
  the fourth is the run's failure, with a retry and then a gate.
- The same with a fourth error that has the same file and message as one of
  the three: still the run's failure.
- An accepted error whose line number changed still matches, and so does one
  whose path differs only by the root of the tree.
- A check that stopped at its first error says so at the gate and in the PR.
- A broken check and a failure of the run's own at the same boundary: the
  retry comes first, then one question about the broken check.
- A check first found broken at the ship stops with nothing pushed.
- A second check found broken after the first was accepted gets its own gate.
- After a move, the same errors on the new base raise no gate and leave a Log
  line; a new error there raises one; an error absent there is the run's own.
  The move is kept in the first two cases.
- A comparison that couldn't be made, a dependency missing from the clean
  copy included, leaves today's retry and gate, with the reason shown.
- A check with more than 20 errors shows 20 and a count in the PR and the
  state file, and an error past the 20th still matches.
- `tests/step` covers each case above for `/feat`, the shared ones for
  `/fix`, and one case at code review. #152's cases still hold for tests.
- `mise run lint` and every `mise run test:*` task pass.

## Constraints / decisions already made
- The comparison uses a clean copy of the base commit, never the run's tree:
  #152 refused to record on a tree holding the run's work, because a
  regression could then be shown as already red. The copy leaves nothing in
  the worktree, the review diff or the commits, and is removed afterwards.
- A claim that an error is already on main needs that rerun (or the up-front
  record) behind it; an agent's opinion is not enough.
- The gate stays #152's; there is no new kind of answer. `gates:` can't
  soften it, as for every failed check.
- State files written before this change still resume.
- `known red` items are parsed today as a list split on `, ` with ` — `
  between fields; error messages can hold both, so the report format needs a
  form that survives them.
- The report format, `step.sh`, `tests/step` and both skills change
  together. `step.sh` stays Bash 3.2, with no jq and no Python; `/feat` and
  `/fix` stay thin and never run a check themselves.
- Agents work inside Claude Code's worktree guard and auto mode, which
  refuse some git commands and `$(…)`: the way to make the clean copy has to
  work there.
- The docs that describe known red change too (`state-file.md`,
  `feat-phases.md`, `fix.md`, `_index.md`, `move.md`, `gates.md` and the
  page on when main moves).

## Log

- [x] 0 Setup — brief known-red-checks, size medium, issue #15 set to In progress; no hook gate, gates none
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 A check broken on main is recognised when it fails and asked about once (P1); US2 What the run broke itself is never hidden (P1); US3 The up-front record covers every check the first implementer runs (P2); US4 The ship and code review respect the answer (P2); US5 A move onto a new main keeps the answer when nothing changed (P2); US6 The reviewer and the user see what was accepted (P3)
    - Requirements: 31; one comparison per failing check and per base on a clean copy, nothing installed there; error-by-error matching with occurrences; one gate per broken check, after the run's own retry; nothing pushed on a new broken check at ship or rebase; report format survives ", " and " — "
    - Spec assumptions: 1. A check is identified by the command the conventions name, a narrowed rerun included (recommended: keep as written); 2. The up-front record is not a comparison, so a later unrecorded error is still compared once (recommended: keep as written); 3. A comparison that could not be made is not retried on that base (recommended: keep as written); 4. An answer other than approved accepts nothing, so a still broken check is asked about again (recommended: keep as written); 5. An acceptance logged by #152 keeps covering its tests (recommended: keep as written); 6. One approved at the run's own failure gate also answers the broken check shown with it (recommended: keep as written); 7. After an approved rebase the accepted check is listed on the PR with the move's note (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] move — e286a82 → 4457e8b (before 4 Design review): checks pass; not verified: none
- [x] 4 Design review [hard] — D5, D6, D7, D15, D16 need you
    - D1 contracts/base-check.md: `run`; data-model.md: Merging — `step.sh` takes `base: compared on <sha>` and its `base error` items on the agent's word: nothing shows that `base-check.sh` ran, so an agent that skips the rerun, or is steered by text in the check's output, can put its own regression on the record, against FR-003
    - D2 data-model.md: Canonical form — Secrets are redacted last (step 7), after steps 3 to 6 have rewritten the text the secret rules must recognise: a URL with a user and a password that starts with digits fits step 5's `<file>:<n>` as written (the part before the colon holds a `/`, and no boundary after the number is required), loses the colon and those digits, no longer matches `url-credentials`, and the rest of the password reaches the gate, the committed Log and the PR (SC-006)
    - D3 contracts/prompts.md: Agents (`feat-shipper`, rebase mode) and Skills and references (`rebase.md`, `move.md`) — After a move or a rebase, raw error text still has a way out beside the canonical form: `rebase.md` step 5 builds the PR note from the implementer's `checks <result>` and `not verified: <items>` as live Markdown, and the rebase-mode shipper is told to write "the failure" under `Not verified:`; neither gets the code span, path and redaction rules of FR-025 and FR-026 (`ship.sh` only blocks on a secret in the note)
    - D4 contracts/base-check.md: `run` step 2 and `clean` — `run` and `clean` remove whatever detached worktree of this repository sits at `<worktree>-base-copy`; the name and the detached state are a shape check, not proof that the script made it, so a user's own detached worktree there loses its uncommitted work
    - D5 plan.md: Risks ("A check with hundreds of errors") and contracts/report.md: Items ("Every error of a failing check is listed") — Error transcription has no bound and repeats: a failing check's errors are copied line by line by the agent (run and base, so twice at a comparison), and again by every later story, fix and ship report where an accepted check still fails; step.sh then matches them in Bash 3.2 (no associative arrays, so nested loops). The plan's Risks only counts one long report, so a lint with hundreds of errors costs thousands of output tokens in each later spawn — rec: user (a ceiling means a very broken check is not recognised, which limits FR-002 and FR-013)
    - D6 spec.md: FR-002 and contracts/prompts.md: known-red.md "All agents" ("When a check fails") — A full rerun of the check on the clean copy (up to 10 minutes or more) is made even when its result cannot change the verdict: when every error off the record is in a file the run created (absent on the base), for example the usual lint error or failing test in a new file, those errors are the run's own whatever the base shows — rec: user (changes FR-002's "that check alone MUST be rerun")
    - D7 spec.md: Assumptions ("An acceptance already logged by #152"), data-model.md: Acceptance ("From #152") and Record ("Not available"), contracts/step.md: `state.sh known-red` — Carrying a #152 acceptance forward adds a second acceptance rule, an old-form Log reader used as `up front` entries, an old-form printer in `state.sh known-red` and their fixtures, for runs left open across this one upgrade of a feature that shipped two weeks ago; the brief only asks that such state files still resume — rec: user (overturns a spec assumption)
    - D8 contracts/step.md: `checks` form table, and contracts/prompts.md: `rebase.md` — In `rebase` a broken check is pushed without asking when the run also has a failure of its own: `checks` prints `checks: ask` only with no own failure, rebase.md lets `own` "go on as today", and an `answer:` with an own failure is refused. At ship the shipper fixes and calls again, but `rebase` has no later boundary, which breaks FR-023 and US5.4 — rec: apply
    - D9 contracts/prompts.md: `references/known-red.md`, All agents, and contracts/step.md: Boundaries, "To have it fixed" — "Have it fixed" conflicts with the agents' rule: known-red.md tells every agent "Never fix, skip or weaken an error that is on main", with exceptions written only for ship fixes and `Action: fix`. After `changed` at a story or review-fixes gate, or `back to 2` in /fix, the next implementer gets the same `known red` keys and would refuse what the user asked (US1.5, FR-015) — rec: apply
    - D10 data-model.md: Judgement of a report — `not compared` overlaps the definition of broken: the entry of an up-front check whose later comparison fails keeps its errors, so a run showing only those errors is "Broken" (every error in K) and also "Own" (`not compared`). Read as Own, an accepted or up-front check stops again on errors already known to be on main (SC-001, US1.2) — rec: apply
    - D11 data-model.md: Record, Merging, and contracts/report.md: Items — The up-front record's rules are incomplete: Merging creates an `up front` entry "only when no up-front record exists for the base", which applied block by block drops the second failing check of the same report; and nothing says when `step.sh` writes `known red — on <base> (<key>): none`, or what counts as "an up-front record exists" for the `record on` key, now that the list field is optional and `Known red: none` is gone — rec: apply
    - D12 contracts/report.md: Schema changes in `step.sh` — The /fix tester's `Checks` stays free text (`- <check> → <result>`, no item validation in `step.sh`'s test schema), yet its `→ fail` items now gate even a `verified` verdict. `→ failed` would be ignored, and a check named in other words than its `check:` block is judged own and stops the run — rec: apply
    - D13 contracts/step.md: Boundaries and the bullets under it, and contracts/prompts.md: `feat-shipper` — A held ship is half defined: the boundaries table offers `changed` (ship fixes) on the `PR: held` row, own failure included, but `changed` is valid at a ship gate only when the scan stopped or the gate is marked `known red`, so a held gate with only an own failure refuses it. It is also unsaid when the shipper gives up on `checks: own` and holds, and what `step.sh` does with a `held` report that judges to nothing waiting and nothing own (a refused `checks` call) — rec: apply
    - D14 contracts/prompts.md: `rebase.md` — After `changed` at the `rebase` gate the fix is never handed to the shipper: the `Action: fix` spawn reports `Move: nothing to do` and lists its files as `check fix:`, while rebase.md step 5 takes `Check fixes:` from the move's report and treats `nothing to do` as "next PR". `ship.sh` rebase mode commits only the `--check-fix` paths, so the fix could stay unpushed — rec: apply
    - D15 contracts/prompts.md: `feat-shipper`, Rebase mode, and research.md: R8 — `rebase` can still push a new broken check unasked: the rebase-mode shipper's `prepare` rebases again, runs checks only when main moved once more (`Brought in:`), and then only lists failures under `Not verified:`. In that window the pushed base is not the one `checks` judged (FR-019 lists, FR-023 asks first) — rec: user (decides between FR-019 and FR-023 for a main that moves during the push)
    - D16 data-model.md: Acceptance, "Held after a move" — A move asks again about unchanged errors when the old base's record file is gone (rebase.md adds a fresh worktree when none exists, and `reports/` is ignored): "That record missing: asked", although the Log holds the whole list whenever it has no `… and <n> more` and no cut line (SC-005, US5.1) — rec: user (relaxes the plan's ask-when-missing fallback)
    - D17 data-model.md: Record, and contracts/step.md: Spawn keys — When the record file is written is unsaid: the `accepted` field must change on an `approved` answer call, and a list #152 logged lives only in the Log, so `known red file` may name a stale file or none; code reviewers would then report an accepted check (FR-020) and later agents of a resumed old run would get no list, since the `known red` inputs list is removed — rec: apply
    - D18 data-model.md: Log lines, sub-lines table — /fix 4-fixes and 5-fixes with an own failure go to phase 3 "the waiting checks noted", but `known red to ask` sub-lines are defined only under a retry line or a kept move, and that path logs neither — rec: apply
    - D19 research.md: R5 — R5 says a test name "only loses roots and secrets", while the canonical form table also applies step 4 (other machine paths) to tests — rec: apply
    - answer: approved (user: "apply all")
    - answer: fix D5 (user: "apply all")
    - answer: fix D6 (user: "apply all")
    - answer: fix D7 (user: "apply all")
    - answer: fix D15 (user: "apply all")
    - answer: fix D16 (user: "apply all")
    - outcome: picked D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19
- [x] 3 Plan — amended (D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 44 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: .apm/skills/feat/references/known-red.md
    - wrote: .apm/skills/feat/scripts/base-check.sh
    - wrote: tests/base-check/run.sh
    - wrote: tests/step/expected/feat6-kr-changed.in
    - wrote: tests/step/expected/feat6-kr-changed.log
    - wrote: tests/step/expected/feat6-kr-changed.out
    - wrote: tests/step/expected/feat6-kr-compared-approved.log
    - wrote: tests/step/expected/feat6-kr-compared-approved.out
    - wrote: tests/step/expected/feat6-kr-compared-fixes.in
    - wrote: tests/step/expected/feat6-kr-compared-fixes.log
    - wrote: tests/step/expected/feat6-kr-compared-fixes.out
    - wrote: tests/step/expected/feat6-kr-compared-resume.log
    - wrote: tests/step/expected/feat6-kr-compared-resume.out
    - wrote: tests/step/expected/feat6-kr-compared.log
    - wrote: tests/step/expected/feat6-kr-compared.out
    - wrote: tests/step/expected/feat6-kr-second.log
    - wrote: tests/step/expected/feat6-kr-second.out
    - wrote: tests/step/expected/feat6-kr-two.log
    - wrote: tests/step/expected/feat6-kr-two.out
    - wrote: tests/step/expected/fix2-kr-back.log
    - wrote: tests/step/expected/fix2-kr-back.out
    - wrote: tests/step/expected/fix2-kr-compared.log
    - wrote: tests/step/expected/fix2-kr-compared.out
    - wrote: tests/step/expected/fix3-kr-failed-hard.log
    - wrote: tests/step/expected/fix3-kr-failed-hard.out
    - wrote: tests/step/expected/fix3-kr-failed.log
    - wrote: tests/step/expected/fix3-kr-failed.out
    - wrote: tests/step/expected/fix3-kr-own.log
    - wrote: tests/step/expected/fix3-kr-own.out
    - wrote: tests/step/expected/fix3-kr-partial-approved.log
    - wrote: tests/step/expected/fix3-kr-partial-approved.out
    - wrote: tests/step/expected/fix3-kr-partial.log
    - wrote: tests/step/expected/fix3-kr-partial.out
    - wrote: tests/step/expected/fix3-kr-verified-approved.log
    - wrote: tests/step/expected/fix3-kr-verified-approved.out
    - wrote: tests/step/expected/fix3-kr-verified.log
    - wrote: tests/step/expected/fix3-kr-verified.out
    - wrote: tests/step/expected/fix4-kr-fixes.log
    - wrote: tests/step/expected/fix4-kr-fixes.out
    - wrote: tests/step/expected/fix5-kr-fixes.log
    - wrote: tests/step/expected/fix5-kr-fixes.out
    - wrote: specs/036-known-red-checks/tasks.md
- [x] known red — on 4457e8bd85c8db9cb82aa1957feab34333831536 (6-US1): none
- [x] 6 notes — US1: 1
    - note: the task order leaves the shipper's text behind step.sh between US1 and US4 — step.sh already gives the shipper the new known red keys (T008) while feat-shipper.agent.md still describes the dropped accepted list, left as it is — T027 (US4) rewrites that text, so US1 alone is not shippable
- [x] 6 US2 — not verified: none
    - wrote: tests/step/expected/feat6-kr-both-asked.log
    - wrote: tests/step/expected/feat6-kr-both-asked.out
    - wrote: tests/step/expected/feat6-kr-both.in
    - wrote: tests/step/expected/feat6-kr-both.log
    - wrote: tests/step/expected/feat6-kr-both.out
    - wrote: tests/step/expected/feat6-kr-fourth-hard.log
    - wrote: tests/step/expected/feat6-kr-fourth-hard.out
    - wrote: tests/step/expected/feat6-kr-fourth.in
    - wrote: tests/step/expected/feat6-kr-fourth.log
    - wrote: tests/step/expected/feat6-kr-fourth.out
    - wrote: tests/step/expected/feat6-kr-not-compared-hard.log
    - wrote: tests/step/expected/feat6-kr-not-compared-hard.out
    - wrote: tests/step/expected/feat6-kr-not-compared.in
    - wrote: tests/step/expected/feat6-kr-not-compared.log
    - wrote: tests/step/expected/feat6-kr-not-compared.out
    - wrote: tests/step/expected/fix4-kr-both.log
    - wrote: tests/step/expected/fix4-kr-both.out
    - wrote: tests/step/expected/fix5-kr-both.log
    - wrote: tests/step/expected/fix5-kr-both.out
    - wrote: tests/step/expected/fixes-kr-both-hard.log
    - wrote: tests/step/expected/fixes-kr-both-hard.out
    - wrote: tests/step/expected/fixes-kr-both.in
    - wrote: tests/step/expected/fixes-kr-both.log
    - wrote: tests/step/expected/fixes-kr-both.out
    - wrote: specs/036-known-red-checks/tasks.md
- [x] 6 notes — US2: 3
    - note: no task of US1 or US2 gives harness.md the new error: and not compared: lines that contracts/prompts.md asks for — one bullet for them was added to harness.md — step.sh prints them from this story on, and the prompts change with it (FR-029)
    - note: the contract reads as if a retry's failures item is either a new error or the reason main was not compared — a check that was not compared gets the reason and its errors — the implementer who retries needs both
    - note: T018 asks for fixtures under tests/step/fixtures/agents/ — the cases build their reports from the existing fixtures with put_checks, as the US1 cases do, and no new fixture file was added — the cases differ only by their Checks and Check errors lines
- [x] 6 US3 — not verified: none
    - wrote: tests/step/expected/feat6-kr-up-front.out
    - wrote: tests/step/expected/feat6-kr-up-front.log
    - wrote: specs/036-known-red-checks/tasks.md
- [x] 6 notes — US3: 2
    - note: most of T019 was already in step.sh from US1 (T007, T008) — the rules were checked against data-model.md and covered by the new cases, and only one gap was fixed — the record's merging could not be written in US1 without them
    - note: data-model.md does not say what the Log gets when one report records a check up front and then says it could not be compared — step.sh now logs the up-front line with its errors, once — without it the errors were in the uncommitted record file only, so a resume without that file and the PR's list would miss them
- [x] 6 US4 — not verified: none
    - wrote: tests/step/fixtures/agents/shipper/held.md
    - wrote: tests/step/expected/checks-answered.log
    - wrote: tests/step/expected/checks-answered.out
    - wrote: tests/step/expected/checks-ask-again.log
    - wrote: tests/step/expected/checks-ask-again.out
    - wrote: tests/step/expected/checks-ask.log
    - wrote: tests/step/expected/checks-ask.out
    - wrote: tests/step/expected/checks-own.log
    - wrote: tests/step/expected/checks-own.out
    - wrote: tests/step/expected/feat8-held-approved.log
    - wrote: tests/step/expected/feat8-held-approved.out
    - wrote: tests/step/expected/feat8-held-both.log
    - wrote: tests/step/expected/feat8-held-both.out
    - wrote: tests/step/expected/feat8-held-changed.in
    - wrote: tests/step/expected/feat8-held-changed.log
    - wrote: tests/step/expected/feat8-held-changed.out
    - wrote: tests/step/expected/feat8-held-own.log
    - wrote: tests/step/expected/feat8-held-own.out
    - wrote: tests/step/expected/feat8-held-resume.log
    - wrote: tests/step/expected/feat8-held-resume.out
    - wrote: tests/step/expected/feat8-held.log
    - wrote: tests/step/expected/feat8-held.out
    - wrote: tests/step/expected/fix5-held-changed.in
    - wrote: tests/step/expected/fix5-held-changed.log
    - wrote: tests/step/expected/fix5-held-changed.out
    - wrote: tests/step/expected/fix5-held.log
    - wrote: tests/step/expected/fix5-held.out
    - wrote: specs/036-known-red-checks/tasks.md
- [x] 6 notes — US4: 3
    - note: no US4 task names the implementer's rule for ship fixes with `secret hits: none`, though contracts/prompts.md asks for it — added it to Ship fixes in feat-implementer.agent.md — without it the implementer spawned by `changed` at a held ship has only the secret-scan instructions
    - note: the contracts give the ship fixes the user's words and the `fix known red:` keys, but nothing names a failing check of the run's own — the ship fixes' `failures` list now names the checks of the held gate, on a resume too — otherwise the implementer would have to guess which check to fix
    - note: contracts/step.md says the file of the `checks` form holds `Check errors:` — a file without that line is accepted and read as no errors listed, so a failing check in it is the run's own — an implementer's report may leave the line out
- [x] 6 US5 — not verified: none
    - wrote: specs/036-known-red-checks/tasks.md
    - wrote: tests/ship/expected/rebase-checks-failed.out
    - wrote: tests/step/expected/fix-move-kr.log
    - wrote: tests/step/expected/fix-move-kr.out
    - wrote: tests/step/expected/move-kr-approved.log
    - wrote: tests/step/expected/move-kr-approved.out
    - wrote: tests/step/expected/move-kr-changed.in
    - wrote: tests/step/expected/move-kr-changed.log
    - wrote: tests/step/expected/move-kr-changed.out
    - wrote: tests/step/expected/move-kr-fixed.log
    - wrote: tests/step/expected/move-kr-fixed.out
    - wrote: tests/step/expected/move-kr-gate.log
    - wrote: tests/step/expected/move-kr-gate.out
    - wrote: tests/step/expected/move-kr-held.log
    - wrote: tests/step/expected/move-kr-held.out
    - wrote: tests/step/expected/move-kr-own.log
    - wrote: tests/step/expected/move-kr-own.out
    - wrote: tests/step/expected/ship-move-kr.log
    - wrote: tests/step/expected/ship-move-kr.out
- [x] 6 notes — US5: 2
    - note: the contracts give no Log line for a report that answers `action: fix` — step.sh logs `- [x] move — fix (<report key>, <where>): checks <result>; not verified: …` — the report key lets a call retried after a failed write log it once, and the line is not read as a kept move
    - note: the contract for `publish rebase … --checks-failed` doesn't say what happens when git can't put the branch back on the lease — it reports `PR: blocked` with git's first line and pushes nothing — a `PR: conflict` there would claim a reset that did not happen
- [x] 6 US6 — not verified:
    - n/a → quickstart.md section 5 (a real run in a scratch project) → not done: it needs a full interactive run in another project
    - wrote: specs/036-known-red-checks/tasks.md
- [x] 6 notes — US6: 2
    - note: the plan doesn't say what the ship does when `state.sh known-red` fails — `ship.sh publish` stops before any push with the script's first error line — a PR body silently missing the checks broken on main would mislead its reviewers
    - note: T038 asks to add the scripts `known-red` needs to the ship tests' scratch layout — nothing was added — the ship tests already run `state.sh` in place, and the Log's texts need no other script
- [x] 6 Implement [soft] — tasks done: 44 (1 not verified); checks pass
- [x] 7 Code review [hard] — B4, A1, A2 need you
    - B1 .apm/skills/feat/scripts/ship.sh:1463-1466 — `rebase` forgets an answer when the branch is put back on the lease: `prepare rebase` commits the state file (so the `known red check — accepted on …` and `— on …` lines `checks` just logged), then `git reset --keep <lease>` drops that commit, and the second move finds no acceptance (`kr_held` and `kr_accs` read only the Log), so the user is asked again about the same errors, on the same base when `--checks-failed` ran with main unmoved — rec: apply
    - B2 .apm/skills/feat/scripts/step.sh:499-502 — `step.sh … size <s>` can delete the clean copy under a running comparison: `commit` calls `base-check.sh clean` for every call kind, and harness.md lets the user's `size` come while an agent works; the check then fails on vanished files, a receipt is still written, and the one comparison allowed for that base is spoiled (main's errors then count as the run's own) — rec: apply
    - B3 .apm/skills/feat/scripts/step.sh:3614-3617 — A passing check is not recognised as passing when its command holds a machine path: with no failing check and no block, `kr_read` normalises commands with `cmd_key` (roots only), while the `known red to ask:` line holds the canonical form (`/usr/bin/make` reads `<path>/make`), so `kr_judge` still asks about a put-off check that now passes; the raw path also reaches the committed `checks:` Log line of the review fixes — rec: apply
    - B4 .apm/skills/feat/scripts/step.sh:3795-3813 — wrong: a question put off by a move with a failure of the run's own is not asked at the next stop when that stop is a design review, tasks or code review gate (no `kr_reason` there), and any gate line, soft ones included, then ends `kr_to_ask`'s range, so it is forgotten until a later phase runs the check again (the ship at the latest) — rec: user skip (nothing broken is hidden and the check is asked about when it next fails; asking at review gates too would make a pick there read as "have it fixed", so the fuller fix is a design choice)
    - S1 .apm/skills/feat/scripts/base-check.sh — The clean copy's ownership test takes a stale git registration for the directory: when a killed run's copy was deleted by hand and the user put a directory of their own at that path, `drop_copy` makes its read-only folders writable before `git worktree remove` refuses it (reproduced in a scratch repo with `clean`: exit 3, a 555 folder became 755, no file lost), against "anything else at the path is never touched"
    - A1 - — US2-5 own failure first, main's question at the next stop — rec: user apply (criterion not met)
    - A2 - — US5-1 same errors after a move: no stop, Log says the answer held — rec: user apply (criterion not met)
    - C1 .apm/skills/feat/scripts/step.sh:1181-1189 — reuse: the `checks` schema repeats the implementer's whole key list by hand, so a new implementer key must be added in two places — rec: apply
    - C2 .apm/skills/feat/scripts/step.sh:3598-3603 — shrink: the global `KR_K` is read only on the line after it is set — rec: apply
    - C3 .apm/agents/feat-implementer.agent.md:91-95 — delete: the implementer prompt restates two rules of `references/known-red.md` ("Recording up front" and "What to fix"), the file it is told to read and which `.claude/CLAUDE.md` names as the one place for them — rec: apply
    - R1 .apm/skills/feat/scripts/step.sh:3375-3383 — Rename the record arrays `RE_*`, `RX_E/K/N/T` and the line regex `KF_RE` — rec: apply
    - R2 .apm/skills/feat/scripts/step.sh:3824-3916 — Split `kr_judge`, which does four jobs in about 90 lines — rec: apply
    - R3 .apm/skills/feat/scripts/step.sh:3860-3866 — Name the two cases of the held-after-a-move condition — rec: apply
    - R4 .apm/skills/feat/scripts/step.sh:3518-3550 — Make `kr_had` a subshell function — rec: apply
    - R5 .apm/skills/feat/scripts/step.sh:3692-3703 — Give the flags of `kr_merge` names that say what they mean — rec: apply
    - R6 .apm/skills/feat/scripts/step.sh:6549-6585 — Rename `vd` in `dec_fix_3` — rec: apply
    - [std]1 .apm/skills/feat/scripts/step.sh:3919-3932 — judgement: `own_errors` repeats `kr_errors`' loop (first 20, `<n> x `, `shown`, `… and <n> more`) over other arrays — rec: skip (Bash 3.2 has no namerefs: sharing it needs eval or copied arrays, worse than ten repeated lines)
    - answer: approved (user: "ok, fix B4")
    - answer: fix B4 (user: "ok, fix B4")
    - outcome: picked B1, B2, B3, B4, S1, A1, A2, C1, C2, C3, R1, R2, R3, R4, R5, R6; rejected [std]1 (as recommended); untested: US2-7 an error from something missing in the copy is no evidence, US3-2 no more checks than today up front, US4-2 PR already open, nothing to push: compared and listed as not verified, US5-5 the fix asked for there is part of the push
- [x] 7 review fixes — B1 → applied; B2 → applied; B3 → applied; B4 → applied; S1 → applied; A1 → applied; A2 → applied; C1 → applied; C2 → applied; C3 → applied; R1 → applied; R2 → applied; R3 → applied; R4 → applied; R5 → applied; R6 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:ship → pass, mise run test:base-check → pass, mise run test:state → pass, mise run test:story → pass, mise run test:sizes → pass, mise run test:trail → pass, mise run test:preflight → pass, mise run test:secret-scan → pass, mise run test:spec-number → pass, mise run test:tracker → pass, mise run test:measure → pass; not verified: none
- [x] 7 notes — review fixes: 3
    - note: B1 names two resets to the PR's head in ship.sh, but a rebase conflict and a refused push drop the same Log lines — all four now go through one function that logs them again — the same answer was lost in each, and the new ship test failed for all four before the fix
    - note: C1's fix as written would also have made `Wrote` required in the file the `checks` form reads — the implementer's format is reused with every key but `Checks` made optional — that file holds only its two lists of checks when the shipper writes it
    - note: a check whose question was put off and that then passes is not marked as settled in the Log — left as it is — with B4 the question stays open longer, so a later report that doesn't name that check at all has it asked once although it passed; a report that lists it as passing doesn't
- [x] 8 Ship
- [x] 8 Ship [hard] — ship blocked: secret scan on a file
    - blocked: specs/036-known-red-checks/data-model.md:32: url-credentials
    - blocked: specs/036-known-red-checks/feat-state.md:204: url-credentials
    - blocked: specs/036-known-red-checks/quickstart.md:62: url-credentials
    - blocked: specs/036-known-red-checks/research.md:129: url-credentials
    - blocked: specs/036-known-red-checks/tasks.md:75: url-credentials
    - blocked: tests/step/run.sh:8726: url-credentials
    - answer: changed (user: "changed")
- [x] 8 ship fixes — instructions → applied; performance: none; checks: bash /home/pierre/.claude/skills/feat/scripts/secret-scan.sh worktree . → pass, mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:ship → pass, mise run test:state → pass, mise run test:story → pass, mise run test:spec-number → pass, mise run test:tracker → pass, mise run test:sizes → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:base-check → pass, mise run test:measure → pass; not verified: none
- [!] move — unparsable: move-2.md: line 19 (Checks) — not a "- " item at column 0; reformat 1 of 1
- [x] move — 4457e8b → 8a220ff (before 8 Ship): checks pass; not verified: none
    - resolved: .apm/skills/feat/scripts/step.sh — both sides kept in the report schema, the /fix test gate, the spawn keys, the answers and the resumed gate; at a test with a waiting known red check or a failing check of the run's own, that gate comes first and approved then goes to main's gap or failed check row, so two stops can follow each other
    - resolved: .apm/skills/feat/scripts/step.sh — main let a given item fail on accepted known red tests through a list this run removed; same exemption, new form: the item says `fail (known red: <command>)` and counts as no failed check only when the record shows that check broken on main and nothing else (new known_item and kr_known)
    - resolved: .apm/agents/feat-bug-assessor.agent.md — main's numbered items, verdict and gap rules kept, this run's comparison and closed Checks rules after them, the item form above, the dropped known red list left out
    - resolved: .apm/skills/fix/SKILL.md — both sets of test gate reasons listed
    - resolved: .apm/skills/feat/scripts/state.sh — both new subcommands in the usage line
    - resolved: .apm/skills/feat/scripts/ship.sh — the PR body has main's gaps under Not verified and this run's Already broken on main section
    - resolved: docs/develop/workflow/_index.md, docs/develop/workflow/fix.md, docs/develop/workflow/state-file.md — both sides' text merged
    - resolved: docs/use/configure/gates.md — no conflict, one stale sentence of main about tests already red reworded for checks accepted as broken on main
    - resolved: tests/state/run.sh — both blocks of cases kept
    - resolved: tests/step/fixtures/agents/bug-assessor/test-failed.md — main's gap and this run's `fail (…)` form
    - resolved: tests/step/run.sh — records pattern merged; main's cases for a known red item (accepted, not accepted, off the list, another base) and its both-soft one replaced by cases on the record: accepted, not accepted, another command named, an error main lacks, the tester's word alone
    - resolved: tests/step/expected/ — 11 golden files regenerated with UPDATE=1 and read: gaps added to the fix3-kr ones, known red keys to the gap ones
- [x] 8 Ship

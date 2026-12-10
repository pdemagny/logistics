# Bug Assessment: passed-first red runs and stale items fill the PR's Not verified list

- **Slug**: 146-fix-step-passed
- **Created**: 2026-12-10
- **Source**: pdemagny/logistics#146 (https://github.com/pdemagny/logistics/issues/146, host github.com, allowlisted; fetched with `gh issue view`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

pdemagny/logistics#146, "fix(step): passed-first red runs and stale items fill the PR's Not verified list" (summarized):

With TDD on, the PR body's "Not verified" section of a `/feat` run fills with `n/a → red run of <test> → passed first (…)` lines. A downstream project's PR shipped with 21 such lines plus one stale item while every check had passed (lint, the full test suite, the docs build); the user asked whether TDD had failed. It had not:

- 19 lines were tests that passed on their first run (an earlier story had built the behaviour, or the test guards a case that must never happen). The code reviewer had already raised them as weak-test findings, the user left them at the phase 7 gate, and the PR's code review section listed them again under "Not applied".
- 2 lines were the one real TDD gap: a golden test rewritten with `-update` after the code, never red.
- 1 line was stale: `T039 → mise run test → not run in this phase … (full suite left to the shipper)`, written by the last story's implementer. The shipper then ran `mise run test` and it passed, but the item was still copied into the PR body.

The coordinator's final message said `Not verified: none` (the shipper's own list), so the PR body and the final message disagreed.

Expected: the PR body's "Not verified" section lists only what is really unverified at ship time (a check nobody ran; a test that never had a red run, `not run`). A passed-first test is a weak-test question the code review already asks; at most one counted line. An item covered by a check the shipper ran is dropped. The final message shows the same list as the PR body.

The report's "Likely fix" and "Evidence" sections point at `step.sh` `log_who`, `feat-shipper.agent.md` step 2, `feat-code-reviewer.agent.md` lens 7a and `feat/SKILL.md`'s final message; all four were confirmed in the code (below).

## Symptom

With TDD on, every new test reported `red: passed first (…)` (and every `red: not run (…)`) is appended by `step.sh` to the implementer's not verified list, travels to the shipper's `not verified items`, and is printed in the PR body's "Not verified" section; items a story left to the shipper are copied unchanged even after the shipper's full checks pass; the final message shows only the shipper's own list. Expected: the PR body lists only what is still unverified at ship time, and the final message matches it.

## Reproduction

1. In the worktree, run `mise run test:step` (offline, fixtures only).
2. The case "tdd: feat 6 red runs, two sub-lines" (`tests/step/run.sh` ~:3690) feeds `step.sh` an implementer report (`tests/step/…/implementer/story-tdd`) with one `passed first` and one `not run` red run.
3. Its expected state (`tests/step/expected/tdd-feat6-redruns.log`) and assertions show the `passed first` item logged as a not verified sub-line: `    - n/a → red run of tests/a_test.sh::empty cart → passed first (the behaviour already held)`, and the gate's count reads `3 not verified`. That who-line is what `not_verified_lists` passes to the shipper as `not verified items`.
4. The stale-item and final-message parts are prompt behaviour (`feat-shipper.agent.md`, `feat/SKILL.md`, `fix/SKILL.md`); confirmed by reading the prompts, not by a run.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:1599` (`log_who`) — with `F_TDD` set, `case $RR_RES in 'passed first ('* | 'not run ('*) who_nv+=("n/a → red run of $RR_TEST → $RR_RES")`: passed-first runs join the not verified list.
- `.apm/skills/feat/scripts/step.sh:2113` (`not_verified_lists`) and `:2151` (`enter_ship`) — the latest who-line of each implementer becomes the shipper's `not verified items`, unfiltered. In `/fix`, `:2464` passes the same list to phase 3's tester, where each item must be accounted for, so a passed-first item can also push the test verdict to `partial`.
- `.apm/agents/feat-shipper.agent.md:65-68` — `ship-not-verified.md` gets "one `- <item>` line per item, copied as the file gives it"; no step drops an item its own step 4 checks cover.
- `.apm/agents/feat-implementer.agent.md:340` — documents "a `passed first` or `not run` item becomes a not-verified item at the gate".
- `.apm/agents/feat-code-reviewer.agent.md:83` and `.apm/skills/feat/references/tdd.md:145` — a `passed first` test is already a lens 7a weak-test finding, so it reaches the PR twice.
- `.apm/skills/feat/SKILL.md:361` and `.apm/skills/fix/SKILL.md:447` — the final message shows "the shipper's `Not verified:` list", not the list the PR body carries (copied items first, then the shipper's own; `ship.sh` ~:1123).

## Root Cause Hypothesis

Three causes behind one symptom. (1) `log_who` treats `passed first` like `not run`, though a passed-first test did run and its weakness is already a code review question; (2) the shipper copies the implementers' items verbatim, with no rule to drop an item whose check it ran and passed in step 4; (3) both coordinators' final message names the shipper's own `Not verified:` list instead of the PR body's full list. Confidence: high (code read directly; the step.sh behaviour is pinned by an existing test).

## Proposed Remediation

**Preferred**: In `step.sh` `log_who`, keep only `not run (…)` red runs as not verified items; fold the passed-first ones into one counted line, `n/a → <n> tests passed first (see the code review's weak-test findings)` (or leave them out). In `feat-shipper.agent.md` step 2, before writing `ship-not-verified.md`, drop each item whose check the shipper ran and passed in step 4 (for example the full suite), and name the dropped items in its report. In `feat/SKILL.md` and `fix/SKILL.md`, the final message shows the list the PR body carries (the copied items still listed plus the shipper's own). Update `feat-implementer.agent.md:340` and `tdd.md` to match, and `tests/step` (fixtures and assertions: a passed-first red run is not a not verified item, a `not run` one is; the gate count) and `tests/ship` as needed.

**Alternatives**:
- Drop passed-first items entirely, with no counted line: simpler, but the PR body no longer hints that some tests never failed; the code review section already carries them.
- Have `step.sh` (or `ship.sh`) drop stale items mechanically instead of the shipper agent: deterministic, but step.sh cannot know which checks the shipper ran; the shipper's step 4 is the only place that knows.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `.apm/agents/feat-shipper.agent.md`
- `.apm/agents/feat-implementer.agent.md`
- `.apm/skills/feat/SKILL.md`
- `.apm/skills/fix/SKILL.md`
- `.apm/skills/feat/references/tdd.md`
- `tests/step/run.sh` and `tests/step/expected/tdd-*-redruns*.log` / `.in`
- `tests/ship/run.sh` (only if the shipper's report format gains a dropped-items field parsed by step.sh)

**Tests to add or update**:
- `tests/step`: "tdd: feat 6 red runs" and the `fix2`/`fix4`/`feat7` red-run cases: a passed-first run yields no per-test sub-line (or one counted line), a `not run` one still does; the gate count changes accordingly.
- `tests/step`: the ship spawn's `not verified items` excludes passed-first runs.
- If the shipper report gains a field (dropped items), its step.sh parsing and a `tests/step` case.

## Risks & Considerations

- Report formats: if the shipper report gains a "Dropped" field, the agent, `step.sh` and `tests/step` change together (project rule).
- `/fix` phase 3: the tester is given the same list; dropping passed-first items there changes what the tester accounts for (fewer `partial` verdicts).
- Gate counts (`tasks: … N not verified`) shift in existing expected outputs.
- No security, data or concurrency exposure: these are workflow prompts and a Bash state script.

## Open Questions

- Fold passed-first runs into one counted line, or drop them entirely? Recommended: one counted line, as the report suggests.
- Should the shipper name dropped items in a new report field (parsed by step.sh) or only in its prose? Recommended: a plain report list the coordinator shows, no step.sh parsing, to keep the change small.

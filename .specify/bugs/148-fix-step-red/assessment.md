# Bug Assessment: red-run results fill the PR's Not verified list

- **Slug**: 148-fix-step-red
- **Created**: 2026-12-11
- **Source**: pdemagny/logistics#148 (https://github.com/pdemagny/logistics/issues/148, host github.com, allowlisted; read with `gh issue view`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

pdemagny/logistics#148, "fix(step): red-run results still fill the PR's Not verified list after #146" (author OWNER).

After #146, a TDD `/feat` run shipped a PR whose "Not verified" section held 14 `n/a → red run(s) …` lines out of 15, although every check passed: 5 counted `n/a → red runs → <n> tests passed first (see the code review's weak-test findings)` lines (one per implementer report, pointing at a weak-test finding the PR already shows as decided under "Not applied"), and 9 `n/a → red run of <test> → not run (…)` lines for tests that ran and passed afterwards. The leading `n/a` is an empty task slot. A red run can't be repeated once the code exists, so no shipper check can ever cover these items and every one reaches the PR.

Expected: the PR's "Not verified" section lists code or behaviour no check verified at ship time; the test-first history stays at the phase 6 gate (and the code review), and takes at most one summary line in the PR, or none.

Likely fix (from the report): amend 028's FR-012/FR-017; `not_verified_lists` skips the `n/a → red run(s) …` items and hands the shipper one aggregate count as its own input key; update `tests/step`, `tests/ship` if the shipper's inputs change, `feat-shipper.agent.md`, `docs/use/configure/write-tests-first.md`, `docs/develop/workflow/feat-phases.md` and `fix.md`.

## Symptom

With TDD on, every implementer report's `not run` red runs and its counted `passed first` line are logged in its who-line's not verified list, and `not_verified_lists` copies them all into the shipper's `not verified items`, so they land in the PR body's "Not verified" section, where no ship-time check can clear them. Expected: red-run facts stay on the phase 6 gate's who-line (and the code review) and leave the shipper's list, with at most one aggregate line in the PR.

## Reproduction

1. `bash tests/step/run.sh` (the project's `mise run test:step`): all cases pass.
2. Case "tdd: feat 7 review fixes, red runs" (tests/step/run.sh ~:4020-4030) writes a review-fixes report with `tests/a_test.sh::guard → red: passed first (…)`; its golden ship spawn input `tests/step/expected/tdd-feat7-fixes-redruns.in` holds `not verified items: - n/a → red runs → 1 test passed first (see the code review's weak-test findings)`, and the case asserts the ship spawn carries that count line. This is the reported symptom, locked in by the current tests.
3. By code reading (no ship fixture covers it yet): a `not run` red run logged as `n/a → red run of <test> → not run (…)` (case "tdd: fix 4 review fixes, red runs") is a who-line sub-item, and `not_verified_lists` copies every sub-item, so it reaches the shipper too. One counted line is added per implementer report, so a run with N stories gets up to N+1 such lines.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:1581-1620` `log_who()` — appends `n/a → red run of $RR_TEST → $RR_RES` for each `not run` item and one `n/a → red runs → <n> test(s) passed first (…)` line per report into the who-line's not verified list (correct for the phase 6 gate).
- `.apm/skills/feat/scripts/step.sh:2123-2147` `not_verified_lists()` — gathers every who-line's sub-items (via `who_items`) with no filter, so the red-run items become the shipper's `not verified items`.
- `.apm/skills/feat/scripts/step.sh:2156-2162` `enter_ship()` — `slist 'not verified items' ${NVL[@]}` hands them to the shipper.
- `.apm/skills/feat/scripts/step.sh:2485-2507` `latest_who()` — /fix phase 3 tester list: already drops the passed-first count line but keeps `not run` red-run items (the tester can't run a red run either; see Open Questions); its comment states the shipper's list keeps the count line.
- `.apm/agents/feat-shipper.agent.md:65-72` — copies the list into `ship-not-verified.md`, dropping only items a ship check covers; a red run can never be covered.
- `specs/028-tdd-opt-in/spec.md` FR-012, FR-017, SC-004 and `contracts/spawns-and-reports.md:63-64` — specify the current routing.
- `tests/step/run.sh:4026-4030`, `tests/step/expected/tdd-feat7-fixes-redruns.in` — assert the current behaviour.

## Root Cause Hypothesis

By design (028 FR-012/FR-017), red-run problems reuse the implementer's `Not verified:` path. That path serves two consumers: the phase 6/7 gate (where the facts belong) and, through `not_verified_lists`, the shipper's PR body (where items are supposed to be things a ship-time check could still verify). #146 only collapsed passed-first items into one count per report; nothing filters red-run items out of the shipper's list. Confidence: high.

## Proposed Remediation

**Preferred**: in `not_verified_lists` (step.sh), skip the items matching `n/a → red run of * → *` and `n/a → red runs → * passed first (*)` while counting them (not run tests, passed-first tests summed over the latest list of each who), and, when any were counted with TDD on, hand the shipper one aggregate key in its spawn block or inputs (for example `test-first: <n> red runs not run, <m> tests passed first`). The shipper writes it as one line in the PR body (or ship.sh adds it after the Not verified items), or drops it; the who-lines and the phase 6 gate stay unchanged. Amend 028 FR-012/FR-017/SC-004 and the contract to say red runs stay at the gate and leave the shipper's list. Update `latest_who`'s comment.

**Alternatives** (optional):
- Drop the red-run items from the shipper's list with no aggregate at all: smallest change (step.sh, its tests, docs), no shipper or ship.sh input change; the PR loses the test-first summary, which the code review section partly covers for passed-first tests only.
- Filter in the shipper agent (drop `n/a → red run…` items as uncoverable): no step.sh change but relies on prompt compliance and leaves the parser feeding noise; not recommended.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `tests/step/run.sh`
- `tests/step/expected/tdd-feat7-fixes-redruns.in` (and any other ship-spawn golden with red-run items)
- `.apm/agents/feat-shipper.agent.md` (if an aggregate key is added)
- `.apm/skills/feat/scripts/ship.sh` and `tests/ship/` (only if ship.sh writes the aggregate line)
- `specs/028-tdd-opt-in/spec.md`, `specs/028-tdd-opt-in/contracts/spawns-and-reports.md`
- `docs/use/configure/write-tests-first.md`, `docs/develop/workflow/feat-phases.md`, `docs/develop/workflow/fix.md`

**Tests to add or update**:
- tests/step: a ship spawn after several TDD who-lines with `not run` and `passed first` items: `not verified items` holds only the non-red-run items (`none` when only red-run ones), plus the aggregate key with the summed counts.
- tests/step: the phase 6 / review-fixes who-lines still show the red-run items (unchanged goldens).
- tests/ship, only if ship.sh renders the aggregate line.

## Risks & Considerations

- The shipper's inputs change (agent prompt, step.sh and tests change together per the repo's conventions).
- A spec amendment to 028 is needed so the code and FR-012/FR-017/SC-004 agree.
- /fix phase 3: the tester still receives `not run` red-run items via `latest_who`, which it cannot run either; leaving that unchanged keeps a similar partial-verdict noise in /fix.

## Open Questions

- Should the PR carry one aggregate test-first line, or nothing? — recommended: one line from step.sh's counts, omitted when both counts are 0.
- Should /fix's phase 3 tester list (`latest_who`) also drop `not run` red-run items? — recommended: yes, same reasoning (a red run can't be re-run after the fix), in this fix.

# Bug Assessment: A test already red on main gets a retry and a gate in every story

- **Slug**: 152-fix-step-a
- **Created**: 2026-12-15
- **Source**: pdemagny/logistics#152 (https://github.com/pdemagny/logistics/issues/152, host: github.com, allowlisted; read through `gh issue view`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

Title: "fix(step): a test already red on main stops every story with a retry and a gate".

Summary: when a test already fails on the base commit, every story's implementer reports it as a failed check. `step.sh` reads that as a story failure and prints a retry (`checks failed (retry 1 of 1)`), which can't fix a test the feature never touched. The coordinator then overrides the verdict to hard and asks the user, once per story. Across 19 TDD `/feat` runs on one project, 25 check failures led to a retry and 21 of those were overridden to a gate; about 13 of the 21 were a test already red on main, re-asked in every story of a run (one run asked six times). The user's "carry on" only stuck because the coordinator improvised a "standing approval". `/fix` and runs without TDD hit it the same way.

The report's proposal: (1) record the known-red tests once per run, before the first implementer, in the state file; (2) the implementer reports a check whose only failures are known red in a distinct form (for example `→ fail (known red on <base sha>: <test>)`); (3) `step.sh` doesn't retry such a check, asks the user once per run (fix it here, file it, or carry on) and logs the answer; a new failure still gets the retry and the gate; (4) the known-red list is refreshed when main moves. It notes this is a report-format change: the implementer agent, `step.sh`, `tests/step` and both skills change together.

## Symptom

Observed: a check that fails only because of a test already red on the base commit makes `step.sh` print a soft retry for each story, then a hard gate after the retry, and the same question comes back at the next story even after the user said to carry on. Expected: a failure that is red on the base commit is recognised as such, gets no retry, is asked about once per run, and the answer holds for every later story; only new failures retry and gate.

## Reproduction

Run against the worktree's `step.sh` (base 69f8280) with the `tests/step` harness (scratch script reusing `tests/step/run.sh` lines 1-236, the `implementer/story-fail` fixture whose `Checks` holds `bash tests/a.sh → fail (expected 2, got 3)`):

1. State at `6 Implement`, size medium; report `6-US1` with the failing check: `step.sh feat <state> 6 <report>` prints `soft` and logs `- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh`.
2. Retry report `6-US1-2` with the same failing check: prints `hard:` / `- US1: checks fail after retry: bash tests/a.sh`.
3. Answer call `answer: approved (user: "already red on main, carry on")`: prints `answered`, spawns US2.
4. Report `6-US2` with the same failing check: prints `soft` again and logs `- [x] 6 US2 [soft] — checks failed (retry 1 of 1): bash tests/a.sh`.
5. Retry report `6-US2-2`: prints `hard:` / `- US2: checks fail after retry: bash tests/a.sh` again.

The user's approval at US1 does not carry to US2: each story spends a retry spawn and a gate on the same pre-existing failure. The existing goldens `tests/step/expected/feat6-retry*.{out,log}` pin this behaviour for one story.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:2596` `fail_items()` — any `Checks` item matching `^(.+) → fail( \(.*\))?$` counts as a failure; there is no form for a failure already present on the base commit.
- `.apm/skills/feat/scripts/step.sh:4005` `dec_feat_6()` — a non-empty `FC` gives a soft `checks failed (retry 1 of 1)` line and a retry spawn, then `checks fail after retry` as a hard reason; nothing consults earlier answers about the same check.
- `.apm/skills/feat/scripts/step.sh:3988` `story_retry_used()` — the retry is tracked per story only, so each new story starts with a fresh retry for the same red test.
- `.apm/skills/feat/scripts/step.sh:3502` `dec_fixes()` — `/feat` 7 review fixes: the same retry-then-hard path for a failing check.
- `.apm/skills/feat/scripts/step.sh:4250` `dec_fix_2()` — `/fix` phase 2: every failing check is a hard reason `check fails: <cmd>`; a red-on-base test gates the fix (and its retry after a failed test) the same way.
- `.apm/skills/feat/scripts/step.sh:~4745` (move/rebase report) — a failing check after a move is logged as `checks fail: <cmd>`; the place a refresh of the known-red list would hook into.
- `.apm/agents/feat-implementer.agent.md:~350` — the report format `- <command> → pass | fail (<first relevant error line>)`, with no way to say the failure is already on the base commit.
- `.apm/skills/feat/references/harness.md:168` — the coordinator's `override: hard — <reason>` path, which is how the "standing approval" was improvised.

## Root Cause Hypothesis

`step.sh` has no notion of a failure that predates the run: the implementer's `Checks` format only distinguishes `pass` and `fail`, `fail_items` turns every `fail` into a failing check, and the story/fix deciders treat any failing check as the story's own failure (retry, then hard gate), with retry state scoped per story and no run-level record of the user's answer about that check. A test already red on the base commit therefore costs a retry spawn and a gate in every story, and in `/fix` a hard gate at phase 2. Confidence: high (reproduced against the worktree's `step.sh`).

## Proposed Remediation

**Preferred**: Add a run-level known-red record and a distinct report form, as the report proposes. The first implementer of a run (story mode in `/feat`, bug mode in `/fix`) runs the story checks on the untouched tree before editing and reports a new `Known red:` field (`- <test> — <check command> — <failure line>`, or `none`); `step.sh` stores it in the state file's Log as known-red lines tagged with the base sha. Later implementers get the list in their inputs file and report a check whose only failures are known red as `<command> → fail (known red on <sha>: <test>, …)`. `fail_items` splits those into a separate list; `dec_feat_6`, `dec_fixes` and `dec_fix_2` don't retry them; the first time one appears, `step.sh` raises a single hard gate for the run (fix it here, file an issue, or carry on) and logs the answer; later stories and phases read that answer and pass. A check with any new failure keeps today's retry and gate. A move (rebase) clears the base sha's list so the next implementer records it again.

**Alternatives**:
- Run-level memory of the user's answer only: when the user approves a story's `checks fail after retry` for a check, later stories with the same failing check command and first error line skip the retry and the gate. No report-format change, but it still spends one retry at the first story, can't tell a pre-existing failure from a new one in the same command, and keys on an error line that may vary.
- Have the coordinator (or preflight) run the checks on the base commit before phase 6. Simpler for the implementer, but coordinators never run code, and preflight doesn't know the story checks yet.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `.apm/skills/feat/scripts/state.sh` (if the known-red lines need a reader)
- `.apm/agents/feat-implementer.agent.md`
- `.apm/skills/feat/SKILL.md`
- `.apm/skills/fix/SKILL.md`
- `.apm/skills/feat/references/harness.md` (gate wording, the once-per-run answer)
- `.apm/skills/feat/references/move.md` (refresh on a move)
- `tests/step/run.sh`, new fixtures under `tests/step/fixtures/agents/implementer/`, goldens under `tests/step/expected/`
- `docs/develop/workflow/state-file.md` and the phase docs that describe the retry

**Tests to add or update**:
- `tests/step`: a first implementer report with a `Known red:` item logs the known-red line.
- `tests/step`: a story report whose only failing check is `→ fail (known red on <sha>: …)` gets no retry; the first one gates once; after `carry on`, the next story with the same item goes on with no gate.
- `tests/step`: a check with a known-red failure plus a new failure still retries and gates as today.
- `tests/step`: the same for `/fix` phase 2 and `/feat` 7 review fixes.
- `tests/step`: after a move, the known-red list is asked for again.
- Existing `feat6-retry*` goldens stay unchanged for plain `→ fail`.

## Risks & Considerations

- Report-format change across modules: the implementer agent, `step.sh`, `tests/step` and both coordinator skills must change together, and the reformat path must accept the new form.
- A wrongly marked known-red failure would hide a regression: `step.sh` should only accept a `known red` item whose tests are all on the recorded list for the current base sha, and treat anything else as a plain failure.
- A flaky test may be red on base in one run and not in another; the list is per run and per base sha, not persistent.
- Bash 3.2, no jq, no Python, shellcheck clean.

## Open Questions

- [NEEDS CLARIFICATION: who records the known-red list — the first implementer on the untouched tree, or a separate step before phase 6?] Recommended: the first implementer, before its first edit, as a new report field.
- [NEEDS CLARIFICATION: is the once-per-run question a hard gate with three named answers, or the existing approved/changed answer?] Recommended: the existing hard gate and answer call, with the answer logged once and read by later stories.
- [NEEDS CLARIFICATION: does `/fix` record its own list at phase 2, or reuse the assessor's reproduction run?] Recommended: phase 2's implementer records it, the same way as `/feat`'s first story.

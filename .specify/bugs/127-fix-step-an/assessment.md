# Bug Assessment: approved answer on an overridden phase 6 story retry still runs the retry

- **Slug**: 127-fix-step-an
- **Created**: 2026-12-07
- **Source**: pdemagny/logistics#127 (GitHub issue, fetched with `gh issue view`; host github.com, allowlisted)
- **Verdict**: valid
- **Severity**: low

## Report (verbatim or summarized)

pdemagny/logistics#127, "fix(step): an approved override of a story's soft retry is logged, but the retry runs anyway" (author association OWNER).

Summary: in a `/feat` run (PR #126), story US3's checks failed, `step.sh` gave a soft verdict with the one retry (`- [x] 6 US3 [soft] — checks failed (retry 1 of 1): …`). The coordinator overrode it to hard (harness *Override* rule) and the user answered `approved`. `step.sh` printed `answered` and then the same US3 retry spawn; the retry ran (about 45k tokens, 3.5 minutes) and ended at the hard `checks fail after retry` gate, where a second `approved` moved the run on. Expected: an answer on an overridden soft verdict decides the next step like the same answer at a hard gate (`approved` marks the story done and prints the next story's spawn), or `step.sh` refuses the answer. The report also suspects the same gap for the review fixes' retry (`fixes_retry_used`).

## Symptom

At `/feat` phase 6, after a story's soft `checks failed (retry 1 of 1)` verdict is overridden to hard and answered `approved`, `step.sh` logs the answer, prints `answered`, and then prints the same story's retry spawn instead of marking the story done and moving to the next story (or phase 7). Expected: `approved` ends the story.

## Reproduction

Run with a scratch script under the system temp dir that evals the helper part of `tests/step/run.sh` (lines 1-238) and drives the repo's `step.sh`:

1. New `feat` case, Size medium, Current phase `6 Implement`, Log `- [x] 5 Tasks [soft] — 6 tasks; story.sh: match; analyze ran`.
2. `step.sh feat <state> 6 <report>` with fixture `implementer/story-fail` as `6-US1.md` → `soft`, logs `- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh`, prints the US1 retry spawn (`6-US1-2.md`) and an `answer call:`.
3. `state.sh log '    - override: hard — a retry cannot fix this'`, then the answer call words plus `'answer: approved (user: "ok")'`.
4. Observed: `answered`, followed by the same `feat-implementer` spawn for US1 with report `6-US1-2.md`. The Log holds the override and the answer under the soft line. Reproduced.

Review fixes check (same scratch script, `tests/step/run.sh` lines 1-1577, which ends at the `fixes-retry` soft verdict): overriding `- [x] 7 review fixes [soft] — checks failed (retry 1 of 1): …` and answering `approved` prints `answered`, `base: same` and the `feat-shipper` spawn (phase 8). The review fixes' retry does **not** have this gap: `apply_answer`'s `feat:7-fixes` branch sends `approved` to `enter 8`.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:2092-2117` (`story_state`) — a story counts as done only through an answer on a hard `- [x] 6 Implement — US<n>: …` line or a `not verified:` line after it; when the story's latest line is the soft retry line it sets `ST_RETRY=1` and never reads the override or the answer under it.
- `.apm/skills/feat/scripts/step.sh` `apply_answer`, branch `feat:6` — `approved` goes to `enter 7` only when the gate text starts `tasks done: `; any other phase 6 gate (here `checks failed (retry 1 of 1): …`) goes to `enter 6`, so `next_story` runs, calls `story_state`, finds `ST_RETRY=1` and prints the retry spawn again.
- `.apm/skills/feat/scripts/step.sh:3829-3844` (`story_retry_used`) — reads the retry line after the latest answer on a hard `6 Implement — US<n>` line; with the fix it is unaffected (the story is done, so no further retry is decided for it).
- `.apm/skills/feat/scripts/step.sh` `apply_answer` branch `feat:7-fixes` and `fixes_retry_used` (`:3313-3318`) — checked, no gap: `approved` enters 8.
- `tests/step/run.sh` — covers overrides at phases 2, 3 (`/fix`), 1 (`/fix`), but none on a phase 6 story retry.

## Root Cause Hypothesis

`do_answer` logs the answer and `apply_answer` sends a phase 6 `approved` at a non-`tasks done:` gate back to `enter 6`, relying on `story_state` to count the story done. `story_state` only recognises a done story through a hard `6 Implement — US<n>:` gate's answer or a later `not verified:` line; the overridden soft retry line `- [x] 6 US<n> [soft] — checks failed (retry 1 of 1): …` (held untagged in `LG`, tagged `soft` in `LT`) is read only as "retry pending", so its `approved` answer is ignored and the retry spawn is printed again. Confidence: high (reproduced, and the code path is direct).

## Proposed Remediation

**Preferred**: in `story_state`, when the story's latest line is the soft retry line, read its answer (`answer_of` on that index, which already runs the soft gate's sub-lines): when it carries an `override: hard — ` sub-line and the answer kind is one that goes on (`approved`, or any kind other than `''`, `changed`, `back to …`, `stop`, matching the hard-gate case just above), set `ST_DONE=1` and return. `changed` keeps meaning "run the retry" (`ST_RETRY=1`); `back to` and `stop` are already handled in `do_answer` before `apply_answer`. With that, `apply_answer`'s `enter 6` → `next_story` skips the story and prints the next story's spawn, and when it was the last story, `dec_feat_6`-style completion needs checking: `next_story` with every story done should enter phase 7 the way the post-approval path of a hard `6 Implement — US<n>` gate does (verify in the test; if `next_story` does not handle "all done", route `apply_answer feat:6` through the same completion as the hard-gate approval).

**Alternatives**:
- Handle it in `apply_answer`'s `feat:6` branch: when the open gate is an overridden soft retry (`OG_OVR=1`, gate text `checks failed (retry 1 of 1): …`) and the answer is `approved`, log a marker line (e.g. a `- [x] 6 US<n> — not verified: …` equivalent or a dedicated `retry waived` line) that `story_state` already reads as done. Trade-off: adds a new Log line kind to the grammar; the preferred fix reads what is already logged.
- Refuse `approved` at an overridden phase 6 retry (`refused: …`), as the issue's fallback suggests. Trade-off: contradicts the harness *Override* rule, which promises the answer is taken.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `tests/step/run.sh`
- `tests/step/expected/<new case>.out`, `tests/step/expected/<new case>.log` (new goldens)

**Tests to add or update**:
- A `tests/step` case: two stories, US1 fails (`implementer/story-fail`) → soft retry; override hard; `answer: approved` → `answered` and the US2 spawn (not `6-US1-2.md`); Log has no new US1 retry.
- The same with US1 as the only remaining story (US2 done first) → `approved` enters phase 7.
- `answer: changed` on the overridden retry still prints the US1 retry spawn.
- Optionally, a regression case for the review fixes' retry override (`approved` → phase 8), which passes today, so the issue's suspicion stays locked down.

## Risks & Considerations

- `story_state` is also called by `dec_feat_6` (the `stories: …; next …` line and `done_all`) and `next_story`; marking the story done there changes those outputs only for the overridden-and-approved case.
- `story_retry_used` and `nv_story_count` read the same Log region; check that a story done through an approved retry line is still counted correctly in the phase 6 summary (`tasks done: N (M not verified)`).
- No public interface change: `step.sh` will print what the harness's *Override* rule already promises. The step.sh change goes with tests/step; harness.md and the skills need no wording change (the rule already reads correctly).
- The review fixes' retry part of the report is not a bug (checked: `approved` enters 8).

## Open Questions

- When an overridden retry is approved for the last undone story, should phase 6 close with the usual `- [x] 6 Implement [soft] — tasks done: …` line and enter 7 directly, or stop at a hard gate? Recommended: close phase 6 as when the last story passes (the user's `approved` already accepted the failing checks).

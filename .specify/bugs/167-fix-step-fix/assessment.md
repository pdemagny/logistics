# Bug Assessment: /fix forgets the risk area after "back to N" and treats the bug as security

- **Slug**: 167-fix-step-fix
- **Created**: 2026-12-29
- **Source**: pasted text, pdemagny/logistics#167 (https://github.com/pdemagny/logistics/issues/167; host github.com, allowlisted, read with `gh issue view`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

Title: "fix(step): /fix forgets the risk area after "back to N" and treats the bug as security"

> In `/fix`, going back to a later phase than the assessment loses the assessment's facts. The next gates then say that the risk area is missing, and the bug is handled as a security bug. This added a reason to 6 gates, and was the only reason for 3 of them.
>
> Expected: "back to 1" drops the assessment's facts, since the assessment runs again. Going back to any later phase keeps them.
>
> Proposal: give `assess_facts` and `assess_passed` a cut that only counts `back to 1`. Keep the fail-safe for a risk area that is really missing. Add `tests/step` cases for "back to 1" and "back to 2".

The gate counts come from the reporter's 145 runs and were not checked here.

## Symptom

After "back to 2" or "back to 3" in a `/fix` run assessed with `risk area none`, the code review gate is hard with `fact missing: risk area` and `security risk area`, where it would have been soft. The assessment's facts should survive any "back to N" with N of 2 or more.

## Reproduction

1. Take a `/fix` run at `3 Test` whose Log holds `- [x] 1 Assess [soft] — gate: …; risk area none; performance bug no`.
2. Answer the `3 Test` gate with `back to 2` (or `back to 3`).
3. Go on to `4 Code review` and give `step.sh` a review report with no findings.

Reproduced with a scratch script outside the repo that uses the helpers and fixtures of `tests/step/run.sh`:

| Case | `resume` prints | Code review boundary with no findings |
| ---- | --------------- | ------------------------------------- |
| no "back to" | `assess gate: passed` | `soft`, then the shipper |
| back to 1 | `assess gate: open` (right) | not applicable |
| back to 2 | `assess gate: open` (wrong) | `hard:` `fact missing: risk area`, `security risk area` |
| back to 3 | `assess gate: open` (wrong) | `hard:` `fact missing: risk area`, `security risk area` |

The same lost facts were seen to have other effects after "back to 2" and "back to 3":

- the shipper's block says `security bug: yes` instead of `no`;
- a medium bug gets the performance reviewer groups (`7a+7b+7c` instead of `7a+7b`), as a missing performance flag reads as `yes`;
- the commands approved and the questions answered at the assess gate are no longer given to the implementer, nor the approved commands to the tester.

## Suspected Code Paths

All in `.apm/skills/feat/scripts/step.sh`:

- `back_cut` (line 818): sets `R0` after the latest `- [x] back to ` entry, whatever phase it names.
- `assess_facts` (line 996): reads the risk area and the performance flag from `R0` on, so the `1 Assess` line before the entry is not seen.
- `assess_passed` (line 1011): same cut; `resume` prints `assess gate: open`, and `/fix resume` then makes no building move on the board.
- `security_bug` (line 3614), `review_gate` (3755), `risk_gate` (4881), `enter_ship` (2237), `batch_groups` (2391) and the `skip 4` branch (5036): read a missing fact as the strict value. They are right as they are; they are given a wrong "missing".
- `fix_lists` (line 2250): same cut for the `1 Assess — approved:` and `1 Assess — answer:` lines.

Callers for which any "back to N" is the right cut: `next_fix` (retry count), `latest_gate`, `rejected_lines`, `dec_fix_3` and the answered-gate loop of `risk_gate`. `state.sh` has its own cut for `cycle` and `retry-used`, which is right too.

`latest_who` and `not_verified_lists` also use the cut: after "back to 3", with no new implementer run, the tester lost its not verified items in the scratch run. That is a phase 2 fact, not an assessment fact, so it is a separate defect of the same kind.

## Root Cause Hypothesis

One cut serves two needs. "back to N" must reset the test cycle and the retry count for every N, but it only makes the assessment's facts stale when N is 1. `assess_facts` and `assess_passed` use the general cut, so after "back to 2" or later they start reading after the only `1 Assess` line there is, and the fail-safe for a missing fact applies. No `tests/step` case takes a `/fix` run through "back to 2" or later, so it was not noticed. The cut has been there since `a9e5817`, when `step.sh` was added. Confidence: high.

## Proposed Remediation

**Preferred**: let `back_cut` take an optional phase, and have the readers of phase 1 lines ask for phase 1: `back_cut 1` counts only `- [x] back to 1 ` entries, `back_cut` alone keeps today's meaning. Use `back_cut 1` in `assess_facts` and `assess_passed`, and in `fix_lists`, whose lines come from the same gate (see Open Questions). Leave `security_bug`, `risk_gate` and the other readers unchanged, so a risk area that is really missing still reads as security. `risk_gate` calls `assess_facts` and then `back_cut` for its own loop: keep that second call, as `R0` is shared. Update the comments above the changed functions.

**Alternatives** (optional):
- Have `back to N` with N of 2 or more log the assessment's facts again after its entry: runs already past a "back to" stay broken, and the Log holds the facts twice.
- Drop the cut from `assess_facts` and take the latest `1 Assess` line: simpler, but after "back to 1" the old facts would be used until the new assessment passes, and `assess_passed` would say `passed` too early.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `tests/step/run.sh`
- `docs/develop/workflow/fix.md` (the sentence on "back to N": only "back to 1" drops the assessment's facts)

New goldens go under `tests/step/expected/` if the new cases use `check`.

**Tests to add or update**:
- "back to 2" and "back to 3" from `3 Test`, risk area `none`: the next code review with no findings is soft, `resume` prints `assess gate: passed`, the shipper gets `security bug: no`, a medium bug keeps the default groups.
- "back to 2" with risk area `security`: still `security risk area`, without `fact missing: risk area`.
- "back to 1": the facts are dropped (`assess gate: open`), and the new assessment's facts win.
- "back to 1", a new assessment, then "back to 2": the new assessment's facts are kept.
- A `1 Assess` line without a risk area, then "back to 2": still `fact missing: risk area` and `security risk area`.
- If `fix_lists` is included: after "back to 2" the implementer still gets the approved commands and answers; after "back to 1" they are cut as today.

## Risks & Considerations

- The fail-safe must stay: a fact that is really missing reads as security. The change only stops hiding a fact that is in the Log.
- A bug assessed as security stays one after "back to N": its own line is read again.
- `back_cut` alone must keep its meaning: the `log-readers-agree` test compares it with `state.sh`.
- Bash 3.2: an optional argument needs `${1-}` under `set -u`.
- The change applies to runs in progress too, as the facts are still in their Log.

## Open Questions

- [NEEDS CLARIFICATION: should `fix_lists` (the commands approved and the questions answered at the assess gate) also survive "back to 2" and later? The issue names only `assess_facts` and `assess_passed`. Recommended: yes, same cause, same gate and same one-word change; leave the not verified items lost after "back to 3" (`latest_who`, `not_verified_lists`) to a follow-up issue.]

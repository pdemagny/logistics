# Bug Assessment: /feat phase 7 gate before lens 7e refuses every going-on answer when a finding needs the user

- **Slug**: 159-fix-step-phase
- **Created**: 2026-12-26
- **Source**: pasted text, pdemagny/logistics#159 (https://github.com/pdemagny/logistics/issues/159, host github.com, read with `gh`, policy branch: allowlisted)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

Title: "fix(step): phase 7 gate before lens 7e refuses every answer when a finding needs the user"

> On a medium or large `/feat` run, phase 7 can stop at a gate that no going-on answer passes. It needs two things in the first review batch (7a–7d): the batch's own check fails, for example `files changed outside the reports`, so the gate opens before lens 7e has run; at least one finding has `rec: user`.
>
> `step.sh` then refuses both forms of the answer: `approved` alone → `refused: S1, [std]2 need an answer`; `approved` with `fix S1` / `leave [std]2` → `refused: approved is not valid before lens 7e ran: answer approved, back to or stop`. Only `back to <N>` and `stop` are left, so the four reviewers have to run again on unchanged code.
>
> The gate also doesn't print the findings, so the coordinator can't show what the first refusal asks about without opening the reports.

Expected, per the report: before lens 7e has run, `approved` alone goes on to lens 7e; the `user` findings are asked at the gate after it, where the merged list is printed and `fix` and `leave` are accepted.

## Symptom

At a `/feat` phase 7 hard gate opened by the 7a–7d batch (medium or large), `approved` is refused both with and without per-finding answers as soon as one finding is `rec: user`. `approved` alone should go on to lens 7e, and the findings be asked at the gate after it.

## Reproduction

1. Put a `/feat` run of size medium (or large) at phase 7 and let 7a–7d report, one of them with a `rec: user` finding.
2. Change a tracked file outside the reports before the batch's boundary call.
3. Make the boundary call: it prints `hard:` with `files changed outside the reports`, and no `finding:` line.
4. Answer `approved`: `refused: B2 need an answer`.
5. Answer `approved` with `fix B2` or `leave B2`: `refused: approved is not valid before lens 7e ran: answer approved, back to or stop`.

Reproduced with a scratch test built on the helpers and fixtures of `tests/step` (reports `7a-plain`, `7b-sec`, `7c-zero`, `7d-zero`; B2 is the `user` finding).

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:3776` (`review_answers`) — refuses when a `user` finding has no answer, whatever `NO7E` is.
- `.apm/skills/feat/scripts/step.sh:3740-3743` (`review_answers`) — with `NO7E = 1`, refuses any `fix` or `leave` answer. It names the main answer, so the message says `approved` is not valid and asks for `approved`.
- `.apm/skills/feat/scripts/step.sh:3586-3591` (`review_boundary`) — opens this gate without merging or printing the findings.
- `.apm/skills/feat/scripts/step.sh:4764-4767` (`apply_answer`) — already goes on to lens 7e when `NO7E` is set; it is never reached here.
- `tests/step/run.sh:3412-3422` — the only test answering a gate made before lens 7e uses reports with no findings, so it misses this case.

## Root Cause Hypothesis

`review_answers` treats the gate made before lens 7e as having no list in two places (no `fix` or `leave`, no comparison with the logged ids) but still requires an answer for each `user` finding of the merged list. The two rules exclude each other, so no going-on answer passes. Confidence: high (reproduced; the one-condition change removes the refusal).

## Proposed Remediation

**Preferred**: in `review_answers`, skip the unanswered-findings check while `NO7E` is set (`if (( ! NO7E && ${#need[@]} ))`). `approved` alone then reaches the existing `NO7E` branch of `apply_answer`, which spawns lens 7e. The gate after it merges all the reports, prints the list and still refuses `approved` without an answer for each `user` finding.

Checked on a scratch copy with this one change: at medium and large, `approved` printed lens 7e's spawn; the next gate listed the `user` finding, refused `approved` alone, and accepted it with `fix B2`.

**Alternatives** (optional):
- Print the merged list at the gate made before lens 7e and accept `fix` and `leave` there. Much larger: the answers have to be carried to the gate after 7e, whose list can differ.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `tests/step/run.sh`
- `tests/step/expected/` (goldens of the new case)

**Tests to add or update**:
- `/feat` 7 at medium: failed check and a `user` finding in the first batch; `approved` with `fix` or `leave` stays refused; `approved` alone prints lens 7e's spawn.
- The same run's gate after 7e: hard, B2 listed, `approved` alone refused, `approved` with `fix B2` accepted.

## Risks & Considerations

- A `user` finding must not slip through: the check stays in force at every gate where `NO7E` is 0 (after 7e, small, `/feat` 4, `/fix` 4).
- Do not weaken the refusal of `picked`, `fix` and `leave` before 7e: nothing would record those answers.
- `step.sh` stays Bash 3.2 and shellcheck clean.

## Open Questions

- [NEEDS CLARIFICATION: should the refusal of `fix` or `leave` before lens 7e name that answer instead of `approved`? Recommended: yes, a one-line change in the same function, since the message contradicts itself.]

# Bug Assessment: The task count overrides the size chosen in the brief

- **Slug**: 166-fix-step-the
- **Created**: 2026-12-30
- **Source**: https://github.com/pdemagny/logistics/issues/166 (host github.com, allowlisted; read with `gh`)
- **Verdict**: valid
- **Severity**: medium

Severity rationale: no data loss and `size <s>` works around it, but a silent decrease moves every later step to weaker models and fewer reviewers, and small overshoots stop the run for a question users mostly decline.

## Report (verbatim or summarized)

pdemagny/logistics#166, "fix(step): the task count overrides the size the user chose in the brief". Condensed:

- After phase 5, `size_from_tasks` in `step.sh` sets the size from the number of tasks: small up to 30, medium up to 60, large above.
- Drops: a medium brief that gives 28 to 30 tasks becomes small without a gate. The coordinator paused to ask in 5 runs; the user put medium back all 5 times.
- Increases: 63, 65 and 73 tasks each raised medium to large and stopped the run. The user kept medium in 2 of the 3.
- Expected: the size the user confirmed in the brief holds. The task count is information.
- Proposal: a lower count never changes the size; a higher count stops only when it is well past the brief's size; an answer that keeps the size is logged, so nothing raises it again for the same reason.
- Questions: the margin for an increase (half as much again, 90 tasks for medium, would have avoided all three stops), and whether the plan's size trigger still raises a small feature to medium.

## Symptom

At `/feat` phase 5, `step.sh` replaces the confirmed size with the one the task count gives: it lowers it silently, and opens a hard gate as soon as the count is one task over the band. The confirmed size should hold, and only a count well past it should stop the run. A size the user already chose to keep is also asked again.

## Reproduction

Run with a scratch harness under the system temp dir, built from the functions of `tests/step/run.sh` (a throwaway repo, a state file, a tasker report with N tasks, then `step.sh feat <state> 5 <report>`):

1. Size medium, 28 or 30 tasks: `soft`, `size: medium → small`, Size set to small.
2. Size medium, 63, 65 or 73 tasks: `hard:`, `size increase: medium → large (N tasks)`.
3. Size medium, 73 tasks, gate answered `changed` with the size kept, tasker amended, still 73 tasks: the same hard reason again.
4. Size small, 10 tasks, plan trigger `service`, increase already declined at gate 4: `hard:`, `size increase: small → medium (10 tasks)`. It is asked again, and the reason names the task count although the trigger caused it.
5. Size large, 40 tasks: `soft`, `size: large → medium`.

The golden `tests/step/expected/feat5-decrease.*` locks in the decrease today. The existing suite (`bash tests/step/run.sh`) passes on the unmodified code.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:4699` `size_for_tasks()` — the bands 30 and 60, with no margin.
- `.apm/skills/feat/scripts/step.sh:4705` `size_from_tasks()` — sets a smaller size, and raises any larger one without reading earlier answers.
- `.apm/skills/feat/scripts/step.sh:4848` `dec_feat_5()` — its only caller.
- `.apm/skills/feat/scripts/step.sh:3970` `plan_rows()` — the plan trigger's increase at gate 4 (small only).
- `.apm/skills/feat/references/harness.md:309` *Size changes* — documents the soft decrease.
- `.apm/skills/brief/SKILL.md:131` — tells the brief to pick the smaller size because phase 5 checks it.

## Root Cause Hypothesis

`size_from_tasks` treats the count as the authority on the size rather than as a check on it. It recomputes the rank from the bare bands (raised to medium by the plan's trigger), then applies any difference from `Size`: lower is written straight away, higher is always a reason. It never looks in the Log for an answered gate that already kept the size. Confidence: high (read in the code and reproduced).

## Proposed Remediation

**Preferred**: in `size_from_tasks`:

- Remove the decrease branch: a lower count never changes `Size`. The `5 Tasks [soft]` Log line already states the count.
- Raise on the count only when it is past the current size's band plus half: more than 45 tasks on small, more than 90 on medium, never on large. The size proposed is then the one the ordinary bands give (small with 46 to 60 tasks → medium, small with 61 or more → large, medium with 91 or more → large).
- Keep the plan's trigger raising small to medium, with its own reason text, `size increase: small → medium (<trigger>)`, as at gate 4.
- Before adding either reason, look in the Log for an earlier gate that held the same increase (same old and new size, same cause: tasks or that trigger) and was answered with anything but `stop` or `back to`. When there is one, the size was kept: don't raise it again. Use the same check for the trigger row in `plan_rows`. The answer is already logged under its gate, so no new Log line is needed.
- Keep the `fact missing: size trigger` reason as it is.

**Alternatives**:
- Never raise on the count at all, only show it: simplest, but a small brief that turns into 100 tasks would run on the small models with no warning.
- Keep the bands and only drop the decrease: smaller change, but the 63, 65 and 73 task stops stay.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `tests/step/run.sh`
- `tests/step/expected/` (`feat5-decrease.*` replaced, new goldens)
- `.apm/skills/feat/references/harness.md` (*Size changes*)
- `.apm/skills/brief/SKILL.md` (the "pick the smaller" reason)
- `docs/develop/workflow/feat-phases.md` (*Size changes*)
- `docs/develop/workflow/_index.md` (line 315, the decrease)
- `docs/use/run/answer-a-gate.md` (line 43)
- `docs/use/configure/sizes-and-models.md` (what the count does after the brief)

**Tests to add or update**:
- Medium with 6, 28 and 30 tasks, and large with 40: the size is unchanged, with no `size:` line.
- Boundaries: small with 45 (soft) and 46 (hard, medium); medium with 63, 73 and 90 (soft) and 91 (hard, large).
- Small with more than 60 tasks: the increase names large.
- An increase answered `changed` with the size kept, then the tasker's amend with the same count: not asked again.
- A trigger declined at gate 4: not asked again at gate 5. A trigger first seen at gate 5 still stops, and its reason names the trigger.
- Cases that rely on the decrease or on the 60 line: the comment above `feat5-small-hard-on-medium`, and the full large run, which has 62 tasks at size large.

## Risks & Considerations

- A run on large with few tasks now stays large, so its default stops (tasks and each story) stay too. That follows from the confirmed size holding.
- The bands stay the brief's sizing guide; only phase 5's check gets the margin, so the docs must keep the two apart.
- `step.sh` must stay Bash 3.2 (integer arithmetic, no jq) and shellcheck clean.
- `specs/013-step-command` and `specs/020-configurable-gates` describe the old decrease. They are records of past features and stay as they are.
- `/fix` phase 2's `size increase: … (deviations)` has another cause and is not touched.

## Open Questions

- [NEEDS CLARIFICATION: what margin for an increase? Recommended: half as much again (more than 45 tasks on small, more than 90 on medium)]
- [NEEDS CLARIFICATION: does the plan's size trigger still raise a small feature to medium? Recommended: yes, as a hard gate asked once]

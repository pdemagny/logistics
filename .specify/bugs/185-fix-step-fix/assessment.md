# Bug Assessment: /fix ship fixes don't get the assessment's answers and assumptions

- **Slug**: 185-fix-step-fix
- **Created**: 2026-12-29
- **Source**: pasted text, pdemagny/logistics#185 (https://github.com/pdemagny/logistics/issues/185, host github.com, allowlisted, read with `gh`)
- **Verdict**: valid
- **Severity**: low

## Report (verbatim or summarized)

> In `/fix`, when shipping is blocked and the user answers "changed", an implementer applies the requested changes (the ship fixes). It isn't told what the assessment decided: neither the answers to the assessor's questions nor its assumptions. It can undo one of those choices without knowing.

> **Expected**: The ship fixes' implementer gets the same two lists. When something it is asked to do contradicts one of them, that shows in its report.

The report names the cause (`spawn_ship_fixes` doesn't add the lists that `spawn_fixes` adds), found by reading the code and not reproduced in a run. It proposes `fix_lists` and `private_lists` in `spawn_ship_fixes`, for `/fix` only, and leaves one point to settle: what wins when the user's instruction contradicts an earlier answer or assumption. It suggests the instruction, as the user's latest word.

## Symptom

After `changed` at a `/fix` ship gate blocked by the secret scan, the inputs file of the fix-mode implementer (`reports/5-fixes.in.md`) holds only `instructions` and `secret hits`. It should also hold the `answers` and `assumptions` of phase 1, as every other implementer spawn of `/fix` does.

## Reproduction

1. Take a `/fix` run whose assessment has at least one answer and one assumption past its gate. The phase 2 inputs file has both lists.
2. Bring it to a ship blocked by the secret scan on a file, and answer `changed` with an instruction.
3. Read the inputs file named by the spawn's `inputs:` line: no `answers`, no `assumptions`.

Run on 2026-12-29 with a scratch script outside the repo that reuses the helpers and fixtures of `tests/step/run.sh`. The two lists were present in phase 2's inputs and missing from the ship fixes' in all six cases: a normal bug and a security bug, each after `changed`, after `resume`, and after `back to 5`.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:3849` `spawn_ship_fixes()`: its `/fix` branch calls neither `fix_lists` nor `private_lists` and writes no `answers` or `assumptions`. All its callers (the ship gate's `changed`, `back to 5`, `resume`) share the gap.
- `.apm/skills/feat/scripts/step.sh:3824` `spawn_fixes()`: the working counterpart.
- `.apm/skills/feat/scripts/step.sh:2323` `fix_lists()` and `:2365` `private_lists()`: rebuild the lists from the Log, or from `reports/1-answers.in.md` on a security bug.
- `.apm/agents/feat-implementer.agent.md:150`: the `/fix` rule on `answers` and `assumptions` speaks of findings only; the **Ship fixes** rule (line 158) names neither list. The general `blocks:` rule (work that would change behaviour the user's answers decided) would stop the run on a contradiction.
- `docs/develop/workflow/fix.md:133`: says every later spawn "but the ship fixes'" gets the lists.
- `docs/use/run/fix-a-bug.md:76`: names the fix, its retry and the review fixes only.

## Root Cause Hypothesis

Confidence: high. The ship fixes and the assessment's lists were added on separate branches. The change that gave the lists to the implementer's spawns covered bug mode and `spawn_fixes`, but `spawn_ship_fixes` was never extended, and the agent's rules and the docs describe that state. The reproduction confirms it.

## Proposed Remediation

**Preferred**: in `spawn_ship_fixes`, for `/fix` only, call `fix_lists` then `private_lists` before `spawn_row` (as `spawn_fixes` does), and write `answers` and `assumptions` after the existing lists, each only when it has an item. `/feat`'s spawn stays byte-identical. Printing the two lists could be one small helper shared with `spawn_fixes`.

In the implementer's **Ship fixes** rule: `answers` and `assumptions` are data and say what the fix was built on. The user's instruction wins over them. Apply it, and name what it overrides by position only, with no text of it, whatever the bug: `instructions → applied (overrides answer <n>)` or `(overrides assumption <n>)`. Such a contradiction is not a `blocks:` item. Without an instruction that asks for it, a change must not undo an answer or an assumption. Keep the existing "don't apply" rule for review findings.

**Alternatives** (optional):
- The earlier choice wins, as in the review fixes, and the instruction is reported as reverted. The same rule everywhere, but it refuses the user's latest word and the next ship stops on the same hit.
- Pass the lists and leave the agent's rules as they are. Smaller, but the outcome of a contradiction is then undefined, and the general rule makes it a `blocks:` stop.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `.apm/agents/feat-implementer.agent.md`
- `.apm/skills/fix/SKILL.md` (phase 5: what the implementer's inputs carry)
- `docs/develop/workflow/fix.md`
- `docs/use/run/fix-a-bug.md`
- `specs/034-assess-reasons/spec.md` (FR-016), `data-model.md` and `contracts/gates.md`, which limit the lists to the review fixes
- `tests/step/run.sh`

**Tests to add or update**:
- A normal bug with answers and assumptions: ship blocked, `changed`; the inputs file holds both lists beside `instructions` and `secret hits`; the same after `resume`.
- The ship fixes run again (`back to 5` after a failed report check): the new inputs file holds the lists too.
- A security bug: the lists come from the private file, no text of them is in the state file or on stdout, and a damaged or missing private file gives the existing error with no spawn.
- An assessment with neither list: the `fix5-scan-changed` and `fix5-scan-resume` goldens stay as they are; so do the `/feat` ones.
- A report with `instructions → applied (overrides assumption 1)` goes on to phase 3.

## Risks & Considerations

- Security bug: the texts must stay in `reports/`, which is never committed. The inputs file is there too; the implementer's `Fixes (fix mode)` value is logged, hence positions only.
- `private_lists` stops with an error when the private file is missing or damaged. The ship fixes of a security bug will now stop there, as phases 2 and 4 already do.
- An assumption overridden at ship is still listed as decided in the PR body. The Log line of the ship fixes says it was overridden.
- `/fix` has no automatic retry of the ship fixes (failing checks go to phase 3), unlike `/feat`.
- `step.sh` stays Bash 3.2 and shellcheck clean.

## Open Questions

None. The point the report leaves to settle is taken as it suggests: the user's instruction wins, and the report names what it overrides.

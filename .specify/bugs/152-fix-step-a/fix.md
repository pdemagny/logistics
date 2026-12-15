# Bug Fix: A test already red on main gets a retry and a gate in every story

- **Slug**: 152-fix-step-a
- **Fixed**: 2026-12-15
- **Assessment**: ./assessment.md
- **Status**: applied

## Summary

`step.sh` now keeps a run-level record of the tests already red on the run's base commit. The first implementer on a base records them before its first edit (a new `Known red:` report field), `step.sh` logs the list with the base sha, and a check whose only failures are on it (`→ fail (known red on <base7>: <test>, …)`) gets no retry and one hard gate per base, whose approved answer is logged once and holds for later stories (`dec_feat_6`), the `/feat` review fixes (`dec_fixes`) and `/fix` phase 2 (`dec_fix_2`). New failures keep today's retry and gate; a move onto a new base leaves the list behind, so it is recorded and asked about again.

## Changes

| File | Change | Notes |
|------|--------|-------|
| `.apm/skills/feat/scripts/step.sh` | modified | `default_name` (the non-fatal half of `default_branch`); the known-red section (`kr_base`, `kr_list`, `kr_item`, `kr_record`, `kr_key`, `kr_reason`, `kr_accept`); `fail_items` splits known-red checks into `KC`/`KT`; the implementer schema gains an optional `Known red` list (items `<test> — <command> — <failure>`); `next_story`, `next_fix` and `spawn_fixes` print `known red: record on <base>` or `known red: on <base>` with the list in the inputs file; `dec_feat_6`, `dec_fixes` and `dec_fix_2` record the list and gate on it once; `do_answer` logs the acceptance |
| `.apm/agents/feat-implementer.agent.md` | modified | the `known red` list, a **Known red** paragraph (record before the first edit, report the known-red form, never list a test its own edits broke), the `Checks` and `Known red` lines of the report format |
| `.apm/skills/feat/SKILL.md` | modified | phase 6 and review fixes: the known-red gate, its answers, never carried forward by the coordinator |
| `.apm/skills/fix/SKILL.md` | modified | phase 2: the `known red on <base7>: <tests>` reason and its answers |
| `.apm/skills/feat/references/harness.md` | modified | never override to carry an earlier answer forward |
| `.apm/skills/feat/references/move.md` | modified | a move leaves the list and the answer with the old base |
| `docs/develop/workflow/state-file.md` | modified | the known-red Log records |
| `docs/develop/workflow/feat-phases.md` | modified | phase 6: known red is not the story's failure |
| `docs/develop/workflow/fix.md` | modified | the Fix gate: known red asked once per base |
| `docs/develop/workflow/_index.md` | modified | the gates table's always-hard column for `feat.6` and `fix.2` |
| `tests/step/run.sh` | modified | the known-red cases; the tags check accepts the two known-red records |
| `tests/step/fixtures/agents/implementer/{story-known-red,story-known-red-later,story-known-red-off-list,bug-known-red,fix-known-red}.md` | added | fixtures |
| `tests/step/expected/{feat6-kr-*,fix2-kr*,fixes-kr*}.{out,log,in}` | added test | goldens of the new cases |
| `tests/step/expected/*` (36 goldens) | modified | one added line each, `  known red: record on @SHA@`, on every story, bug and fix-mode spawn |

## Diff Highlights (optional)

```bash
# fail_items: a known-red item counts only when its base is the run's and
# every test it names is on the recorded list; anything else is a plain fail
fail_items() {
  local it
  FC=() FAILS=() KC=() KT=()
  kr_list
  for it in "$@"; do
    if kr_item "$it"; then continue; fi
    if [[ $it =~ ^(.+)\ →\ fail( \(.*\))?$ ]]; then FC+=("${BASH_REMATCH[1]}") FAILS+=("$it"); fi
  done
}
```

Log records:

```
- [x] known red — on <base>:
    - test: tests/a.sh — bash tests/a.sh — expected 2, got 3
- [x] 6 Implement [hard] — US1: known red on <base7>: tests/a.sh
    - answer: approved (user: "carry on")
- [x] known red — accepted on <base> (user: "carry on")
```

## Tests Added or Updated

- `tests/step/run.sh` "known red: the first story records the list, one gate, the next story goes on" (`feat6-kr-record`, `feat6-kr-approved`, `feat6-kr-later`) — the first story is asked to record, its list is logged with the base, its known-red check gets no retry and one gate; the approved answer is logged once and the next story's known-red check passes with no gate.
- "known red: a failure off the list still retries, then gates" (`feat6-kr-new-fail`, `feat6-kr-new-fail-hard`) — a plain failure keeps the retry and the gate with a list recorded.
- "known red: an item naming a test off the list is a plain failure" — a known-red item whose test is not on the list retries, even with the list accepted.
- "known red: a list on another base is not used, the next spawn records again" (`feat6-kr-other-base`) — after a move the old list and answer are left behind and the spawn says `record on <base>`.
- "known red: a Known red item outside its format is unparsable" — the reformat turn.
- "known red: fix 2 records the list, one gate, approved" (`fix2-kr`, `fix2-kr-approved`) and "fix 2 after the list was accepted, soft" (`fix2-kr-accepted`).
- "known red: feat 7 review fixes, no retry, one gate" (`fixes-kr-spawn`, `fixes-kr`, `fixes-kr-approved`) and "after the list was accepted, soft" (`fixes-kr-accepted`).
- The existing `feat6-retry*` goldens keep their plain-`fail` behaviour; they gain only the spawn's `known red:` line.

## Local Verification

- Commands run: `mise run lint` → pass; `mise run test:step` → pass ("step: all cases pass"); `mise run test:state`, `test:tracker`, `test:story`, `test:sizes`, `test:ship`, `test:preflight`, `test:trail`, `test:spec-number`, `test:measure`, `test:apm` → pass.
- Manual checks: reviewed `git diff tests/step/expected`: the only change to an existing golden is the added `known red: record on @SHA@` line.

## Deviations from Assessment

- The list is keyed by the base sha, so "a move clears the list" needs no clearing step: after a move `git merge-base HEAD origin/<default>` is a new sha with no list, and the next spawn says `known red: record on <new base>`. The accepted answer is keyed the same way, so a move asks once more.
- The record key carries the base (`known red: record on <base>`), so the first implementer can write the known-red form of its own checks.
- `Known red:` is optional in the report: an implementer that leaves it out records nothing, and the next spawn is asked to record.
- `dec_move` is unchanged: a rebase-mode implementer gets no list and its move changes the base anyway.

## Follow-ups

- `/fix` phase 3's tester gets no known-red list: a test red on main can still read as `failed` there. A follow-up could pass the list to the test mode.
- A list recorded after a move (or by a retry spawn whose first attempt left `Known red:` out) is taken on a tree that already holds the run's work; the agent is told never to list a test its own edits broke, but nothing checks it against the base commit itself.
- The installed copy of `step.sh` predates the `Known red:` field: runs on the old copy keep today's behaviour until the plugin updates.

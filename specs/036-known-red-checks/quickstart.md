# Quickstart: validating the feature

From the worktree. Formats and outputs are in [contracts/](contracts/).

## 1. The clean copy

`mise run test:base-check` (scratch repos). Cases:

- a passing and a failing command: output, `exit <n>`, exit code 0;
- the check sees the base's files, not the run's edits or untracked files;
- `git status`, the index, the branch and `git worktree list` are the same
  before and after, also when the call gets `TERM` during the check;
- one receipt line per check that ended (full sha, exit code, command), in the
  worktree's git dir; none after `TERM`, a usage error or a refused path;
- a copy left behind is replaced by `run` and removed by `clean`, also when
  its directory is gone;
- left alone, exit 3, one case each for `run` and `clean`: a plain directory
  of that name, a symlink to a copy of ours, a detached worktree without the
  lock, one locked with another reason, a worktree on a branch; its
  uncommitted file is still there afterwards;
- `not in the copy:` lists an ignored folder; the offline switches are set;
- usage errors make nothing.

By hand, in a worktree session in auto mode:

```bash
bash '<skill dir>/scripts/base-check.sh' run '<worktree>' '<base sha>' 'mise run lint'
```

Expected: allowed without a prompt, the lint output, then the trailer.

## 2. The decisions

`mise run test:step`. One case per line, `/feat` unless it says otherwise. A
fixture that says `compared on` comes with its receipt in the scratch
worktree's git dir, unless the case is about a missing one.

| Case | Expected |
|---|---|
| first story `none`, later story's docs build compared, same error on the base | no retry line; one gate naming the check and its errors |
| … `approved`, then a story, code review, review fixes, `checks` at the ship | no stop; reviewers get `known red file`, whose entry says `accepted: yes` |
| … `changed`, or `back to 2` in `/fix` | the next implementer spawn has `fix known red: <command>`, on its retry and on `resume` too; not after the next hard gate |
| lint accepted with 3 errors, a fourth | retry, then gate |
| … the fourth identical to one of the three | the same |
| a new error in a file the run added, no `base:` item | retry, then gate; no `main not compared`, no entry; a later comparison of that check counts |
| another line number; the copy's root; another duration, another temp path | broken, no stop |
| `expected 2, got 3` against `expected 2, got 4` | own failure |
| messages with `, ` and ` — ` | recorded, logged and matched whole |
| `ended: no`, or no `ended` | `known red note:` at the gate |
| a broken check and an own failure, same check, then two checks | retry with `known red to ask`; then one question |
| … the own failure again after the retry | one gate, both reasons; `approved` accepts the broken one only |
| second broken check after the first was accepted | its own gate |
| two broken checks at one boundary | one gate, two marks; `approved` accepts both |
| `not compared (…)` | retry, then a gate with `main not compared: …` |
| an up-front check, then `not compared (…)`, showing only recorded errors; then one more | broken (no stop once accepted); then own, with `main not compared: …` |
| `compared on` with no receipt; with one for another command or sha; with one whose exit code is 0 and `base` items | `not compared (no base run recorded)` twice; no error on the record |
| `base: compared on` another sha; a second comparison of the same check | ignored |
| 23 errors | 20 and `… and 3 more` in the gate and the Log; the 23rd matches |
| 201 `run` items, 201 `base` items, `not compared (too many errors)` | the same three times: retry, then a gate with that reason |
| 200 errors on both sides | matched, in a time close to the other cases |
| a secret, a home path, a worktree path in a message | none of them in stdout, the Log or the record |
| a URL with a user and a password that starts with digits, after a file name; a token value holding `/opt/` | no part of either value in stdout, the Log or the record |
| the record file deleted, the check accepted, 3 errors in the Log | entry rebuilt from the Log, `accepted: yes`, no question |
| … 23 errors in the Log | entry `shortened`, compared again, no question |
| up front: a build, a lint and a test check; then an error outside it | three entries from one report; the check is still compared once |
| `record on`, no `before the first edit` block; the same after a reformat turn; the same with no step record | the `none` line; the `none` line; no line |
| `PR: held` | gate, `Current phase: 8 Ship`; `approved` ships, `changed` spawns ship fixes then ships |
| … with only an own failure; with nothing own or waiting | `checks fail: …`, `ship held: checks could not be matched`; `changed` valid at both |
| `PR: <url>` with a broken check under `Not verified` | done, no gate |
| kept move, same errors on the new base | no stop, a `held` line, the move logged |
| … the earlier base's file missing: its Log list complete, then with a `more` line, then with a cut error | `held`; asked; asked |
| kept move, a new error there | move logged, then gate; `approved` goes on, `changed` spawns `action: fix` with `fix known red`, `stay` refused |
| kept move, an error not on the new base | as today; the Log line has the command and `fails, not on main <base7>`, no error text |
| `checks`: pass, own, ask; an answer during a run; an answer once shipped | as the contract; `last-step.md` unchanged |
| `checks`, shipped: a broken check waiting and an own failure; then `answer: approved` | `own` with the `known red` lines; then `own` without them, the acceptance logged and in the record |
| `checks`: `failing check:` lines | command and fixed words, the run's own first, no error text |
| a gate open from #152's version, answered `approved`; a list accepted there | the run goes on; the check is compared and asked about once more |
| `/fix`: 2, 3 (each verdict), 4-fixes, 5-fixes, 5 `held`, a move | the boundaries table; 4-fixes and 5-fixes with an own failure put `known red to ask` under the who-line, asked at 3 |
| `/fix` 3 `Checks`: `→ failed`; a `check:` block under another command; `other: … → fail` with `verified` | reformat turn; reformat turn; no gate |

#152's cases stay, their fixtures in the new report form, those about its old
lists aside. Two change on purpose: the reason names the command, and a gate
with a new failure is marked for the broken check beside it.

## 3. The PR

- `mise run test:state`: `known-red` with none, one, two checks, an old-form
  list (nothing printed), a held check, more than 20 errors, backticks,
  `<!--`, `Closes #1` and `@name` in a message.
- `mise run test:ship`: `Base:` in `prepare`'s output; the section present,
  absent, and under the rebase note; a held ship prepared again; `publish
  rebase … --checks-failed`: nothing pushed, the branch on the lease, `PR:
  conflict`; the flag refused in the other modes.

## 4. Everything

```bash
mise run lint
mise run test:apm
mise run test:step && mise run test:state && mise run test:ship && mise run test:trail && mise run test:base-check
mise run docs
```

## 5. A real run

In a scratch project whose lint fails on main, `/feat` a one-story change:
one gate, `approved`, no other stop, and the PR lists the check. Then add a
lint error in the story: it is retried, not hidden.

`/feat rebase` on that PR, once main has a second broken check and the branch
a failing test of its own: one gate before the push, with both. `changed`: the
pushed commits hold the fix.

# Research: checks already broken on main

Decisions behind [plan.md](plan.md). "The guard" is Claude Code's worktree
guard; "the base" is the run's base commit.

## R1 Who decides that an error is already on main

**Decision**: agents only copy what a check printed, on the run's tree and on
the base; `step.sh` normalises both lists and matches them, occurrences
included.

**Rationale**: FR-003 rules out an agent's opinion, and SC-002 must hold for
a duplicate or a fourth error, which a reader misses easily. The step
decision is also the only part the offline tests can feed (FR-030).

That a comparison ran at all is not taken on the agent's word either:
`base-check.sh` leaves a receipt (sha, exit code, command) in the worktree's
own git dir, and `step.sh` drops a `compared on` without one. It catches a
skipped rerun and an agent steered by a check's output; it doesn't prove that
the errors were copied well, nor stop an agent that forges the file.

**Alternatives**: the agent matches and reports `known red` (today's form):
the claim is then its opinion. The script saving the check's whole output for
`step.sh` to look the errors up in: raw text with secrets on disk, and lines
an agent rightly joined would not be found. A script that parses check output: every tool
prints differently, so it can't be general.

## R2 The report format

**Decision**: a list field `Check errors:` replaces `Known red:`. Each item
is `<label>: <text>`, the labels a closed set and the text free to the end of
the line; a `check:` item opens a block
([contracts/report.md](contracts/report.md)). `Checks:` items go back to
`<command> → pass | fail (<first error>)`.

**Rationale**: only the first `: ` after a fixed label separates, so `, ` and
` — ` in a message are never split (FR-028). It stays one `- ` line per item,
which `parse` already reads.

**Alternatives**: escaping `, ` and ` — ` (agents forget it); JSON (no jq);
a second report file (one more path to check and lose).

`fail (known red on …)` and `Known red:` are dropped, not kept beside the new
form: reports live for one boundary, only state files must keep resuming.

**A ceiling of 200 distinct errors per check** (decided at the design review):
above it the agent lists nothing and writes `not compared (too many errors)`.
Each listed error costs output tokens, twice at a comparison and once in every
later report where the check still fails. The cost of the ceiling: a check
that broken is not recognised, and stops the run as today.

**The `/fix` tester's `Checks`** gets a closed form too, with `other:` for
what is not a project command: its failing items now gate, so `→ failed`, or a
command written in other words than on its `check:` item, must be refused and
not misread.

## R3 The clean copy

**Decision**: one new script, `base-check.sh`, does everything in one call:
`git worktree add --detach` at `<worktree>-base-copy`, the check there, then
the removal, also when it is stopped by a signal
([contracts/base-check.md](contracts/base-check.md)).

**Rationale**, tried in this session, with the guard and auto mode on:

- `bash '<script>' '<worktree>' '<sha>' '<command>'` was allowed; the copy ran
  `mise run test:trail` in 2 s, and `git status` and `git worktree list` were
  unchanged afterwards. `ship.sh` already relies on the guard looking at the
  call and not inside the script.
- A real worktree keeps `git ls-files`, `git merge-base` and history working
  for checks that use them; an exported tree doesn't.
- Beside the run's worktree, tools find what they find for the run by looking
  upwards (a `node_modules` of the main checkout, `mise`'s trusted paths):
  the only reuse FR-007 allows, with nothing to link or copy.
- Outside the worktree, so nothing shows in its status, diff or commits.

**Alternatives**: separate make, run and remove calls (three calls the guard
may refuse, and an agent that dies leaves the copy); `git archive | tar` (no
git in the copy, a pipe); `git clone --shared` (its `origin` is the local
repo, so `origin/main` differs); the system temp directory (no upward reuse,
and tools that trust paths refuse it); a dot name (several test runners skip
dot directories); linking the run's `node_modules` (the run may have changed
its dependencies, and tools write caches through the link).

**A copy left by a killed session**: the path is fixed, so the next
`base-check.sh` call and every `step.sh` decision remove it. The name and a
detached state don't prove the script made it (a user's own worktree there
would lose its work), so the copy is locked with a reason of its own when it
is made, and nothing without that reason is ever removed. Tried in this
session with git 2.53: `git worktree add --lock --reason` sets both at once,
`git worktree list --porcelain` shows the reason, `git worktree remove --force
--force` removes the copy in one step, its directory already gone or not.

**When no copy is made** (decided at the design review): every error off the
record names a file the run added. The result can't change the verdict, and
the rerun can take ten minutes. A generated file that git ignores is also
absent from the base commit, but main's own check can fail in it: such an
error is compared.

## R4 Nothing installed, and errors the copy causes

**Decision**: the script sets the package managers' offline switches
(`MISE_AUTO_INSTALL=false`, `npm_config_offline=true`, `UV_OFFLINE=1`,
`CARGO_NET_OFFLINE=true`, `GOPROXY=off`, `PIP_NO_INDEX=1`) and prints which
git-ignored paths the run's tree has and the copy lacks. The rules tell the
agent never to compare a check whose command installs, and that **one** error
caused by something missing makes the whole comparison `not compared`.

**Rationale**: a check may fetch by itself (`mise run`, `go test`), which the
agent can't see beforehand. Whether an error comes from something missing
can't be told from its text by a rule (`No such file` is also a dead link), so
the agent decides, with the list of missing paths in front of it, and in doubt
the answer is today's behaviour (FR-008).

**Alternatives**: dropping only the errors caused by what is missing: the
others may be its consequences.

## R5 The canonical form

**Decision**: one form serves for matching, the record, the gate, the Log and
the PR: secrets redacted first by `trail.sh redact`, then tree roots, line
numbers, durations and temporary paths removed, other machine paths cut to
`<path>/<name>` ([data-model.md](data-model.md#canonical-form)). A test name
only loses roots, machine paths and secrets.

**Rationale**: with one form, what the user approved is what is matched, and
no secret value is stored even in `reports/`. Secrets go first because the
other steps can break the text the secret rules look for: when a URL's
password starts with digits, that start reads like a line number, and once it
is cut the rest is no longer a URL with credentials. Both sides go
through the same steps; the one difference redaction can leave (a secret
that holds a tree root) makes an error the run's own, never a hidden
one. Occurrences still count two errors that become identical. The rules were
prototyped with `sed -E` over 17 sample messages (Markdown, TypeScript, shell,
Hugo, Go), including `trail.sh redact` with a blank line between messages,
which keeps its multi-line rules from joining two of them; that prototype ran
the redaction last, so the order above is what `tests/step` has to cover.

**Alternatives**: a raw form for matching and a safe one for display: two
lists to keep in step, and secret values on disk.

## R6 Where the record lives

**Decision**: `reports/known-red-<first 12 of the base>.in.md`, one per base,
written by `step.sh` through the existing `state.sh inputs`. The Log holds
the first 20 errors of each check and a count.

**Rationale**: `reports/` ignores itself, so it is never committed (FR-013).
`private_write` already stores a list this way for security bugs. Agents read
the file by its path, so no list is copied into each spawn, and an agent that
changes base alone (a move, the ship) finds the new base's record by name.

**When it is written**: by every call that merges a report's block, names the
file on a spawn or changes an acceptance, from the record loaded and the Log.
A file written at reports only would show agents an acceptance one answer old.

**A missing file** (a resume elsewhere, a fresh worktree for `rebase`): the
Log's list of a check stands in for it when it is complete (at most 20 errors,
none cut), for the run's base and for an earlier one; `rebase` often has only
that. A cut list is never matched on: the check is compared again, and after a
move the user is asked. Acceptances are in the Log.

**#152's list and acceptance are not read** (decided at the design review).
Carrying them needs a second acceptance rule, a second Log reader and a second
printer, for the runs left open across one upgrade. Those runs still resume;
a check that still fails is compared and asked about once more.

## R7 Asking, and the retry

**Decision**: the gate stays #152's reason, `known red on <base7>:
<commands>`, marked with one `    - known red: <base> <command>` sub-line per
check. `approved` accepts exactly the marked checks. When the run's own
failure goes to its retry, the broken checks wait in `    - known red to ask:`
sub-lines of that retry line.

**Rationale**: the marks keep a forged command text from accepting anything
(#152's own test), and a check leaves the waiting list only at an answered
gate marked with it, so a gate that doesn't ask can't lose the question
(FR-017).

**Changed on purpose**: #152 left a gate with a new failure unmarked, so its
`approved` accepted nothing. The spec's assumption 6 says one `approved`
answers both.

**Having it fixed**: the rules forbid an agent to fix an error of main, so the
user's answer has to reach it as an exception it can check. `step.sh` names
the marked checks on a `fix known red:` key, read from the Log's last hard
gate, so a retry or a resume keeps it. Leaving it to the user's words in the
prompt: nothing tells the agent that they lift the rule, or for which check.

## R8 The ship and `rebase` need the verdict before the boundary

**Decision**: a new call form, `step.sh <skill> <state file> checks <file>`,
runs the same judgement on a file holding `Checks:` and `Check errors:` and
prints `checks: pass`, `checks: own` or `checks: ask`. The shipper calls it
between its checks and `publish`; `rebase`, which runs outside the
boundaries, calls it after a move.

**Rationale**: FR-018 and FR-023 forbid a push before the question, and the
shipper's own boundary comes after the push. Letting the shipper match by eye
would bring back R1's problem at the one step that publishes.

**Alternatives**: the shipper always stops on a red check (an accepted check
would stop every ship); a check inside `ship.sh publish` (it doesn't know the
errors, and the matching would exist twice).

An `answer:` is taken only when the run is shipped (`rebase`): during a run
the answer belongs to the gate, and an agent must not accept for the user.

`checks: own` also prints the checks waiting for an answer. At the ship they
can wait, since the shipper fixes and calls again; `rebase` has no later
boundary, so it asks there, before its push, and one `approved` answers both.

It also prints each failing check as fixed words, which the PR note and the
move's Log line copy: a first error line taken from a report would be raw text
in the PR, outside the canonical form.

**Main moving again during `rebase`'s push** (decided at the design review):
the rebase-mode shipper then runs the checks on a base nobody has judged. When
one fails, `publish rebase … --checks-failed` puts the branch back on the
lease and reports `PR: conflict`, so `rebase` moves again, compares and asks
before any push. The shipper has no comparison to make in that mode. *Rejected*:
listing the failure as not verified (a new broken check pushed unasked); the
shipper resetting the branch itself (it runs no git that changes the branch,
and the script already has this way out).

## R9 A held ship

**Decision**: `checks: ask` makes the shipper write its report itself with a
new value, `PR: held`, and the two lists. `step.sh` opens the ship gate;
`approved` ships again, `changed` goes through the existing ship fixes. The
shipper holds the same way when a check is still `own` after one round of
fixes, or when it got no verdict. The gate has a `held` sub-line, which is
what makes `changed` valid there whatever the reason is, and a report that
judges to nothing gets a reason of its own rather than an empty gate.

`approved` doesn't publish a failure of the run's own: as today, it ships
again, and the shipper holds again while the check fails. A way to push it
anyway would be a new kind of answer.

Only a ship with nothing left to push (spawned again after its push) lists a
failing check instead of holding (FR-019): the question comes too late there.

**Rationale**: `prepare` run twice on the same branch commits nothing twice
(`tests/ship`, "prepare twice commits nothing twice"), so shipping again needs
nothing new.

`prepare` rebases onto the latest main, so the base can change inside the
ship: it prints `Base: <sha>`, which the shipper compares against.

## R10 After a move

**Decision**: the new base gets its own record. When every error it holds for
a check was accepted on an earlier base, the acceptance is carried and logged
(`held`); otherwise the user is asked, at the `move` gate, with the move kept.
Having it fixed there is a rebase-mode spawn with a new `action: fix`.

**Rationale**: the comparison is against the errors of the new base, not only
those the run shows: accepting covers all of them (FR-015), so an unseen new
one would be accepted silently. `action: fix` serves the move gate and
`rebase` with an agent mode that already leaves check fixes for the shipper.
In `rebase` that spawn's `Move: nothing to do` doesn't end the PR's turn: the
original move goes on, with the fix files of both reports, or the fix would
stay in the worktree.

**Alternatives**: a new phase or token for the fix (more states to resume);
no fix offered at a move (FR-014 says the user can always choose it).

## R11 A shared rules file

**Decision**: `references/known-red.md`, named on a `known red rules:` key,
read by the implementer, the `/fix` tester and the shipper.

**Rationale**: three agents need the same twenty-odd rules; written three
times they drift (principle III). `tdd.md` is the precedent. It is read only
when the spawn asks to record or a check fails, so a green run pays for the
keys alone.

## R12 The PR

**Decision**: `state.sh known-red <state file> <base>` prints the accepted
checks of that base as Markdown; `ship.sh` puts it under `### Already broken
on main`, and under the note in rebase mode.

**Rationale**: like `review-summary`, the text comes from the Log and not from
an agent. Each error is a code span with its backticks replaced: GitHub gives
no meaning there to a mention, a closing keyword, a link or an HTML comment
(FR-026). Only the shipped base is listed: a check accepted on an older base
that main has since repaired is no longer broken.

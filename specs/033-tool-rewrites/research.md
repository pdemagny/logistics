# Research: put back files that tools rewrite

## R1. Where the put-back happens

**Decision**: a new `state.sh put-back`, called by `step.sh`'s `snap_check`
just before the unchanged `state.sh unchanged`.

**Rationale**: `state.sh` already owns the snapshot, its manifest format and
the state file, so it has both the list and the "was clean at the start"
answer. `unchanged` then looks at the worktree again and names whatever is
left, so a failed put-back (FR-007), a listed file that was already changed
(FR-005) and unlisted paths (FR-004) all stop through today's code, and its
10-path limit is applied after the listed files are out (first edge case).

**Alternatives considered**: `unchanged` doing the put-back itself (a query
that changes the worktree under that name, and its saved manifest is deleted
on exit); `step.sh` reading `unchanged`'s output (cut at 10 paths, which the
brief forbids relying on). The cost of the choice is a second `git status`
per reviewer batch.

## R2. How "clean when the review started" is known

**Decision**: a path is clean at the start when the saved manifest has no
record for it. The manifest holds every path `git status` listed at the
snapshot: modified, staged, deleted, untracked.

No saved manifest for the token (the retry of a call that failed after
`unchanged` consumed it): nothing is put back, and `unchanged` answers as
today.

**One trap**: an ignored file is not in the manifest either. A review that
force-adds it, edits `.gitignore` or `.git/info/exclude`, or removes a
`.gitignore` that ignored itself makes a listed file that existed all along
show up as new, and removing it would destroy earlier content. So the snapshot
also saves which listed files are not on disk, ignored or not
(`<token>.absent`, beside the manifest), and only those are ever removed. With
no such record (a snapshot taken by an older version) nothing is removed and
`unchanged` stops the run.

**Alternatives considered**: looking at the ignore rules at the put-back
(`git check-ignore`, or comparing `.gitignore` records), which misses the rules
that have no record and the ones the review removed; the record inside the
manifest (the token would then differ from the one `unchanged` computes).

## R3. Restoring and removing safely

**Decision**: `git -c core.hooksPath=/dev/null --literal-pathspecs checkout -q
HEAD -- <path>` to put back; `git rm --cached` then `rm -f` to remove; both
only after the guards in [contracts/put-back.md](contracts/put-back.md).

**Rationale**: checked in a scratch repo with git 2.53:

| Case | What `git checkout HEAD -- <path>` does | So |
|---|---|---|
| staged, unstaged, mode change, `git rm --cached` | restores index and file | use it |
| the file became a symlink | replaces the link, its target untouched | allowed |
| a parent directory became a symlink | deletes the link and makes a real directory | guard: it changes an unlisted path |
| the file became a directory | deletes the directory and what is in it | guard: it deletes unlisted files |
| `.git/index.lock` present | fails, file untouched (`git rm --cached` fails too) | the run stops, naming it; a created file is deleted only after `git rm --cached` succeeded |
| a `post-checkout` hook | runs it, unless `core.hooksPath` is overridden | override it |

**Alternatives considered**: `git restore --source=HEAD --staged --worktree`
(same effect, needs git 2.23); `git show HEAD:<path> > <path>` (writes through
a symlink, skips filters and the file mode, leaves the index).

## R4. The Log line

**Decision**: `- [!] tool rewrite: <path> put back` or `- [!] tool rewrite:
<path> removed (created during the review)`.

**Rationale**: the readers of the Log already step over `- [!] ` entries that
do not start with a phase number: `open_gate`'s search for failed checks
around a gate, and the sub-line readers of both scripts. A `- [x] ` line would
end those searches. `reformat_keys` is the one reader that stops at any other
line, so it gets one more pattern.

## R5. Not losing a Log line when the call fails later

**Decision**: `die` logs the put-back lines still pending with its own error
line; `commit` clears them after its `log` call.

**Rationale**: the put-back is done before the decision, and the Log is
written last. An error in between leaves a clean worktree, so the retry would
log nothing and SC-003 would not hold.

**Alternatives considered**: `state.sh put-back` logging by itself (it changes
the state file under `step.sh`, whose commit refuses a file that changed since
it was read).

## R6. The list's form from the setting to the state file

**Decision**: one canonical text everywhere, `[a, b]` or `[]`, items split at
`, `. `tracker.sh` refuses paths holding a comma, a quote, a backslash, `$`, a
backtick, a brace, `]`, a control character or an invisible format character
(its `INVISIBLE` array: `[[:cntrl:]]` misses those under `LC_ALL=C`).

**Rationale**: the list crosses a coordinator's shell command and a one-line
field. Refusing those characters makes the text safe to quote and split
without an escape syntax, and no known tool rewrites a file with such a name. The list
setup shows is the user's protection against a list set by someone else's
repo, so it must not be able to display something other than what is matched.
Spaces are allowed.

**Where the path rules live**: only in `tracker.sh`. `state.sh` checks the
shape alone, because a listed path is only compared for equality with a path
git itself reported, and tested for existence at the snapshot: an absolute path
or one with `..` in a hand-edited state file matches nothing.

## R7. The default

**Decision**: `[go.work.sum]` is written once, in `state.sh`, and applies when
the field is missing. Setup writes no field when the project sets nothing.

**Rationale**: a run started before this feature and a project with no setting
are the same case, and a state file without the setting stays byte for byte
what it is today (FR-014).

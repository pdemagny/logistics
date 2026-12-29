# Contract: `state.sh put-back`

```text
state.sh put-back <state file> <token>
```

`<token>` is the one `state.sh snapshot` printed before the review (12
lowercase hex characters). Handles the run's listed files, then exits 0,
whatever it could or could not put back. Prints one line per file handled, in
path order, and nothing when there is none:

```text
<path> put back
<path> removed (created during the review)
```

Exit 1 with `state: error: …` as `unchanged` does (not a state file, not in a
repo, `git status` failed) and on a malformed `Tool rewrites:` field; exit 2
on a bad token or argument count.

## Rules

Let *start* be the saved manifest and *now* a fresh one, both whole.

Beside the manifest, `state.sh snapshot` saves the *missing* record,
`<token>.absent`: the listed paths with nothing on disk at that moment, ignored
or not (an ignored file has no manifest record). It is written at every
snapshot, is no part of the token, and `unchanged` removes it with the
manifest. A malformed `Tool rewrites:` field records none.

1. Nothing happens when the list is `[]`, the token matches the worktree, or
   the saved manifest is missing. Neither saved file is deleted here:
   `unchanged` still needs the manifest.
2. A path is handled only when it equals a list item, has a record in *now*
   and none in *start*. A path with a record in *start* had uncommitted
   changes: it is never touched.
3. Guards, checked per path right before acting. When one fails, the path is
   left alone and nothing is printed for it:
   - every parent directory of the path under the worktree's top level is a
     real directory or does not exist (never a symlink or a file);
   - the path itself is not a directory (a symlink to one is a symlink).
4. `HEAD` holds the path as a file or a symlink (`git ls-tree`, mode `100…` or
   `120000`): it is put back, index and worktree, with
   `git -c core.hooksPath=/dev/null --literal-pathspecs checkout -q HEAD --
   <path>`.
5. `HEAD` has no entry for the path, and the missing record names it: it is
   taken out of the index
   (`git --literal-pathspecs rm -q --cached --force --ignore-unmatch --
   <path>`), then, only if that succeeded, deleted with `rm -f`, never
   recursively. When the first command fails (a held `.git/index.lock`), the
   file stays and `unchanged` names it. A path the record does not name may
   have been there all along, ignored: neither is done, whether the review
   force-added it or changed an ignore rule. So too with no record (a snapshot
   taken by an older version) and for a path listed after the snapshot. A file
   created during the review is removed even when an ignore rule matches it.
   Any other entry (a directory, a submodule) or a failing `ls-tree`: left
   alone.
6. A command that fails is silent, ends the work on that path, prints no line
   for it, and does not stop the other paths. So a file is never deleted or
   put back without its line.

Paths come from git's NUL-separated output and are passed after `--`; a path
read from the list is only tested for existence, at the snapshot, never written
or deleted by itself. A path with two records
in *now* (`git rm --cached` gives a deleted and an untracked one) is handled
once.

# Contract: `step.sh`

`snap_check`, for every reviewer batch (`/feat` 4, 7 and 7e; `/fix` 4):

1. `st put-back "$SF" "$A_SNAP"`; each line printed becomes the Log line
   `- [!] tool rewrite: <line>`, queued before the decision's own lines.
2. `st unchanged "$SF" "$A_SNAP"`, its output read as today.

So:

| After the put-back | Verdict |
|---|---|
| nothing else differs | the one an unchanged worktree gives, with the same output |
| something still differs | hard: `files changed outside the reports`, then `changed: <path>` for what is left only |

- A `reformat` verdict or a hard gate for another cause still puts back and
  logs. The next snapshot is taken after it, at commit.
- `reformat_keys` skips `- [!] tool rewrite: ` lines: the one reformat turn
  and the one fresh spawn of a report stay one each.
- `die` logs the put-back lines not logged yet, in the same call as its
  `- [!] step:` line and before it. `commit` drops them from that pending list
  once its own `log` call returned. A retry adds none twice.
- The printed output never mentions a put-back; the Log does.

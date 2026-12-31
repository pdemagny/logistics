# Contract: `base-check.sh`

`.apm/skills/feat/scripts/base-check.sh`, called by an agent. Bash 3.2, no jq,
no Python, shellcheck clean; offline tests in `tests/base-check`.

```text
base-check.sh run <worktree> <base sha> <command>
base-check.sh clean <worktree>
```

## `run`

1. `<worktree>` is absolute, a git top level and not a symlink; `<base sha>` is
   40 or 64 hex and a commit there; `<command>` is one non-empty line.
2. The copy is `<worktree, resolved>-base-copy`. A copy of ours there is
   removed (Ownership); anything else at that path: exit 3, nothing touched.
3. `git worktree add --detach --lock --reason 'logistics base-check'` with
   hooks off.
4. `<command>` in the copy with `bash -c`, stdin closed, stdout and stderr to
   stdout as they come, with the offline switches set (research R4).
5. The receipt: once the check has ended by itself, one line, `<base sha,
   full> <exit code> <command>`, appended to the file `git rev-parse
   --git-path logistics-base-check` names in `<worktree>`
   ([data-model.md](../data-model.md#receipt)). None when the check was
   stopped by a signal sent to the script. A receipt that can't be written:
   exit 3.
6. The copy removed, on every way out: end, error, `TERM`, `INT`, `HUP` (the
   check is stopped first).
7. The trailer, after a blank line:

```text
base-check: exit 1 on e286a82
base-check: not in the copy: node_modules/
base-check: not in the copy: … and 4 more
```

`not in the copy:` lists the git-ignored paths of `<worktree>`, directories
folded, the artifact folders' `reports/` left out, 20 at most.

| Exit | When |
|---|---|
| 0 | the check ran, whatever its own exit code (it is on the trailer) |
| 2 | one `base-check: usage: …` line; nothing made |
| 3 | one `base-check: error: <why>` line: no copy could be made, or its receipt not written; nothing left |

## Ownership

A path is removed only when all of these hold; the name and the detached state
alone are not proof that the script made it:

- it is not a symlink;
- `git worktree list --porcelain` lists that exact path;
- that entry is `detached` and `locked logistics base-check`.

Then `git worktree remove --force --force`, which removes a locked worktree in
one step: unlocking first would leave, after a kill between the two, a copy
nobody recognises. Tried in this session, also with the directory already
gone.

A git too old for `worktree add --reason` refuses step 3: exit 3, the
comparison can't be made.

## `clean`

Removes a copy left behind, under the same ownership rule. Prints nothing;
exit 0 when there is none, exit 3 (one `base-check: error:` line, nothing
touched) when the path isn't ours. `step.sh` calls it before each decision it
commits, only when the path exists; a failure there is ignored.

## Guarantees

- Nothing is written in `<worktree>`, its index or its branch. The one trace a
  run leaves is its receipt, in the worktree's own git dir.
- No network fetch is asked for, nothing is installed.
- The command comes from the agent's own call, where Claude Code's permission
  check sees it. Nothing read from a file is executed, the receipts included.

# Quickstart: check that it works

Prerequisites: a clone with `mise install` done.

## Offline tests

```sh
mise run test:state
mise run test:step
mise run test:tracker
mise run test:preflight
mise run lint
mise run test:apm
```

Expected: all pass, and `git diff tests/*/expected` shows new files only.

## By hand: the put-back alone

In a scratch repo with a committed `go.work.sum` and a state file (copy one
from `tests/state/fixtures/`), with `S` the path of the worktree's
`.apm/skills/feat/scripts/state.sh`:

1. `bash "$S" snapshot <state file>` prints a token.
2. Add a line to `go.work.sum`.
3. `bash "$S" put-back <state file> <token>` prints `go.work.sum put back`.
4. `bash "$S" unchanged <state file> <token>` prints `unchanged`.

Again from step 1, also editing another file in step 2: step 4 prints
`changed` and that file only, still edited.

Again with `go.work.sum` edited before step 1: step 3 prints nothing, step 4
names it and its content is untouched.

## By hand: the setting

```sh
printf 'review:\n  tool-rewrites: [go.work.sum, poetry.lock]\n' |
  bash .apm/skills/feat/scripts/tracker.sh tool-rewrites
```

prints `tracker: tool-rewrites [go.work.sum, poetry.lock]`. With `[go/*]` it
prints an error naming line 2, exit 1. The other forms are in
[contracts/setting.md](contracts/setting.md).

## In a real run

In a Go workspace, with this version installed, run `/feat` on a small brief
and have a `go` command touch `go.work.sum` while the code review runs. The
run goes on without asking, `git status` does not list the file, and the state
file's Log has one `- [!] tool rewrite: go.work.sum put back` line.

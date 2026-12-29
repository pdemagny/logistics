# Quickstart: checking the feature

From the worktree's top level. Everything is offline.

## The automated checks

```sh
mise run test:secret-scan
mise run test:tracker
mise run test:preflight
mise run test:state
mise run test:ship
mise run test:step
mise run test:trail
mise run lint
mise run test:apm
```

All pass. `test:trail`, and in `test:tracker` and `test:ship` the cases for
issues, commit messages and PR bodies, pass with no edit to them (SC-007).

## What each suite must show

| Suite | Cases to look for |
|---|---|
| `secret-scan` | the nine values in a test file and in another; each placeholder password and a near miss, `testpass` in a test file included; a URL password that is a placeholder word, a raw `@` and more; a value repeating its name and one that doesn't; every always-stop rule under `tests/` and under a listed path; a line with a fake and a real value of one rule, and of two; the pattern table of [contracts/scan.md](contracts/scan.md); no value in any output |
| `tracker`, `preflight` | a valid list, an unknown key, a bad value, no section; `test paths:` printed or not |
| `state` | `Test paths=`; `let-through` written, replaced, dropped; `cycle` after a `5 implementer` line |
| `ship` | fakes only: shipped, listed in the state file and the PR body; two stops in two commits: both named, tree as before; a retry lists once; a listed path that looks like a vendor prefix doesn't stop, a listing-shaped line with a value does; the PR body's cap; a secret only in an earlier commit; rebase: a fake value pushed and listed nowhere, a changed setting, a bad one, a body that already has the section (the whole list is in [contracts/ship.md](contracts/ship.md)) |
| `step` | `changed` after a file block in `/feat` and `/fix`: spawns in order, no reviewer; refused after a commit-message block, a history block and a push failure; `resume` while the fixes are owed, after a second `changed` too; the retry after each `changed` |

## By hand: the setting

```sh
printf 'secret-scan:\n  test-paths: ["e2e/", "*.stories.ts", "**/mocks/**"]\n' | bash .apm/skills/feat/scripts/tracker.sh secret-scan
```

Prints `tracker: secret-scan test-paths e2e/ *.stories.ts **/mocks/**`.
With `test-path` for the key, it prints `… line 2: unknown key in
secret-scan (test-paths)` and exits 1.

## By hand: the feature's own files

```sh
bash .apm/skills/feat/scripts/secret-scan.sh worktree .apm docs tests specs/032-secret-scan-fakes
```

Exit 0. A line ending `(let through)` is allowed, a stop isn't.

## By hand: `/tiny`

In a scratch project with the setting above on its default branch, ask
`/tiny` for a change that adds `example-0123` as a quoted value to a file
under `e2e/`. Setup shows the patterns, the ship goes on, and the PR body
lists the file, line and rule. The same value in `src/` stops it.

# Quickstart: validating opt-in TDD

Run from the repository root (the worktree). Shapes and messages are in
[data-model.md](data-model.md); test cases in [contracts/](contracts/).

## 1. Offline checks (SC-001 to SC-004, SC-007)

```sh
mise run lint
mise run test:tracker      # the tdd section and `tracker.sh tdd`
mise run test:preflight    # stops, first-word check, nothing run, off unchanged
mise run test:state        # the TDD field
mise run test:step         # spawn keys, red-run parsing, reformats, off unchanged
mise run test:apm          # tdd.md ships
```

Expected: all pass; `git diff --stat tests/*/expected` shows only new
goldens, none changed (off is identical to today).

## 2. Setup by hand (US1)

In a scratch clone whose `origin/<default>` has `.logistics.yml`:

| `.logistics.yml` | `bash <skill>/scripts/preflight.sh feat <brief>` |
|---|---|
| no `tdd:` | no `tdd:` line, exit 0 |
| `tdd:` / `  enabled: on` / `  command: CI=1 git status` | `tdd: CI=1 git status`, exit 0, nothing run |
| `  enabled: on` / `  command: nosuchtool x` | `stop: tdd is on and nosuchtool x isn't found`, exit 1 |
| `  enabled: on` only | `stop: origin/main:.logistics.yml: tdd.enabled is on and tdd.command is missing` |
| `  command: x` only | `stop: origin/main:.logistics.yml: tdd needs enabled: on or off` |
| `  enabled: OFF` / `  command: nosuchtool` | no `tdd:` line, exit 0 |

## 3. Manual runs (SC-005, SC-006), results in the PR body

In a project with a test runner and `tdd:` on (not logistics itself):

1. One `/feat` run: each story's section in tasks.md lists its test tasks
   before its implementation tasks, or the phase 5 gate shows `US<n>:
   tests: none — <why>`; each story report's `Red runs (tdd):` has one item
   per new test; any `passed first` / `not run` shows in that story's `Not
   verified:` list at the phase 6 gate.
2. One `/fix` run on a bug a test can reach: the assess gate shows `Repro
   test: <bug dir>/… → red: …`; after phase 2 the test sits under the
   project's tests, the bug dir has no copy, and the implementer's `Red runs
   (tdd):` shows it red on the unfixed code, named `<file>::<test name>`;
   the PR contains it.
3. On either run, the spawn blocks of the specifier, planner, tester and
   shipper carry no `tdd rules:` line.

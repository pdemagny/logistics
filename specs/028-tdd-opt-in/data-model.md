# Data model: Opt-in test-driven development

## TDD setting (`.logistics.yml`, origin's default branch)

```yaml
tdd:
  enabled: on                  # on | off, any case, quoted or not
  command: mise run test-fast  # the working suite; a trailing # comment is dropped
```

| Input | Result (`tracker.sh tdd`) | Setup |
|---|---|---|
| no file, or no `tdd:` key | `tracker: tdd off` (not called without a file) | nothing printed |
| `enabled: off` (any case), any `command` | `tracker: tdd off` | nothing printed |
| `enabled: on`, `command` non-empty | `tracker: tdd on <command>` | first-word check, then `tdd: <command>` |
| `enabled: on`, `command` missing or empty | error `.logistics.yml: tdd.enabled is on and tdd.command is missing` | `stop: origin/<default>:.logistics.yml: tdd.enabled is on and tdd.command is missing` |
| `enabled` missing, empty or not on/off | error `.logistics.yml: tdd needs enabled: on or off` | `stop: origin/<default>:.logistics.yml: tdd needs enabled: on or off` |
| `tdd: <value>`, an unknown key under `tdd:`, `enabled`/`command` outside it, a duplicate | `parse_config`'s line error, as for `gates:` | `stop: origin/<default>:.logistics.yml line <n>: …` |
| on, first word unresolved (or only `VAR=value` words) | — | `stop: tdd is on and <command> isn't found` |

Validation: the first word is the first space-separated word not matching
`^[A-Za-z_][A-Za-z0-9_]*=`; it is resolved with `command -v` in a child
bash run from the checkout's top level, never run.

## State file field

- `- TDD: <command>`: present only when setup printed `tdd:`; after
  `- Gates:` (after `- Humanize: on` when present). Missing = off, also for
  runs started before the field existed.
- Written once by `state.sh init` (`TDD=<command>`, non-empty, one line);
  `set` refuses it. `step.sh` reads it as `F_TDD` (empty = off).

## Spawn keys (when `F_TDD` is set)

| Spawn | Rows / lenses | Modes |
|---|---|---|
| `spawn_row` | `/feat` 5 (tasker), 6 (implementer); `/fix` 1 (assessor), 2 (implementer) | all but `rebase` and a reformat of a `move` report |
| `spawn_group` | a group whose lenses hold `7a` (`/feat` 7, `/fix` 4) | all |

Keys, after `continue:` (and after `prose rules:` when both):

```
  tdd rules: <skill dir>/references/tdd.md
  tdd command: <command>
```

Missing `tdd.md`: `step: error: tdd is on and the TDD rules are missing: <path>`.

## Report fields (present only with a `tdd rules:` line; required then)

| Agent | Field | Form |
|---|---|---|
| tasker | `Tests (tdd):` | list: `- US<n>: tests: none — <why>`, or `none` |
| implementer (story, fix, bug) | `Red runs (tdd):` | list: `- <test> → red: <failure seen>`, `- <test> → red: passed first (<why>)`, `- <test> → red: not run (<why>)`, or `none` |
| assessor (assess) | `Repro test:` | one line: `<absolute path in the bug dir> → red: <failure seen>` or `none — <why>`; a risk area naming security reads `none — security bug: test withheld`; a runner that can't run it from the bug dir, `none — runner needs the test beside its package` |

`<test>` is `<project-relative file>::<test name as the runner prints it>`,
or the file alone when the runner has no test names. Example:
`- tests/test_cart.py::test_total_skips_removed_items → red: AssertionError: 30 != 20`.

Malformed (any of): an item without ` → red: `; `passed first` or `not
run` without ` (<why>)` closing the item; a `Tests (tdd)` item not `US<n>:
tests: none — <why>`; a `Repro test` path not absolute or outside the bug
dir. Each is unparsable → the usual reformat turn.

Assess gate reason (not a reformat): `Risk area` naming security and
`Repro test:` naming a path → `repro test on a security bug`.

## Red-run item → not-verified sub-line (`log_who`)

| Report item | Log sub-line under the who-line |
|---|---|
| `<test> → red: <failure seen>` | none |
| `<test> → red: passed first (<why>)` | `    - n/a → red run of <test> → passed first (<why>)` |
| `<test> → red: not run (<why>)` | `    - n/a → red run of <test> → not run (<why>)` |

The sub-lines follow the report's own `Not verified:` items; `not
verified: none` becomes the list form when any red-run item converts.
Counts (`tasks: n done, k not verified`, phase 6's soft line) include them.

## Reproduction test (`/fix`)

- Phase 1: `<bug dir>/<test file>`, run in place, named in an appended
  `## Reproduction test` section of `assessment.md` (path, the command run,
  the failure line), on the assessor's `Wrote:`. Not written for an
  `invalid` verdict, a security bug, or a runner that can't run it from the
  bug dir.
- Re-assess or `invalid`: the test the existing `assessment.md` names is
  deleted before `rotate` (same checks as phase 2).
- Phase 2: moved to the project's test location; the bug-dir copy deleted
  only when it is a regular file whose resolved path is strictly under the
  given bug dir, is not `assessment.md`, `test.md` or a report, and equals
  the section's path (else nothing deleted, a `Design problems:` line); the
  new path on `Files changed` and `Wrote:`; its second red run in `Red runs
  (tdd):`. No section: the tests the fix adds are written first and run red
  like any new test.

# Contract: step.sh's spawn keys and report fields, and tests/step

Bash 3.2, no jq, no Python, shellcheck clean (FR-019). Shapes in
[data-model.md](../data-model.md).

## Reading the setting

- `F_TDD=''` beside `F_HUM`, reset in `read_state`; `'- TDD: '*)
  F_TDD=${line#'- TDD: '} ;;`. Empty = off.

## The rules file and the keys

```bash
# tdd_rules: TRP = references/tdd.md beside this script (SDIR, symlinks
# resolved), never under TOP; missing is a step: error. Only when TDD is on
TRP=
tdd_rules() {
  TRP=${SDIR%/*}/references/tdd.md
  [[ -f $TRP ]] || die "tdd is on and the TDD rules are missing: $TRP"
}
# tdd_keys: the two keys of a spawn that gets the TDD rules
tdd_keys() { tdd_rules; skey 'tdd rules' "$TRP"; skey 'tdd command' "$F_TDD"; }
```

- `spawn_row <row> <mode> <key> [<continue id>]`, after `skey continue`:
  `[[ -n $F_TDD && $2 != rebase && $3 != move ]]` and `$SKILL:$1` is one of
  `feat:5 feat:6 fix:1 fix:2`, or the review-fix spawn of a review row
  (`feat:7 fix:4`, fix mode; spec US4 scenario 4) → `tdd_keys`.
- `spawn_group`: a group whose lenses hold `7a` and `F_TDD` set → `tdd_keys`
  after the `prose rules` key.
- Off: neither function runs; no key, no file test.

## Schemas (`schema <agent> <mode>`)

- tasker: `sk L "$t" 'Tests (tdd)'`, `t=1` when `F_TDD` is set, else 0.
- implementer: `sk L "$t" 'Red runs (tdd)'`, `t=1` when `F_TDD` is set and
  the mode is `story`, `fix` or `bug`.
- assess: `sk 1 "$t" 'Repro test'`, `t=1` when `F_TDD` is set.
- Placed before `Skipped hooks` in each, the order of the agents' formats.

## validate

- tasker: `pitem_want 'Tests (tdd)' '^US[0-9]+: tests: none — .+$'`.
- implementer: each `Red runs (tdd)` item must match `^(.+) → red: (.+)$`;
  when the part after `red: ` starts `passed first` or `not run`, it must be
  exactly `^(passed first|not run) \(.+\)$`; else `pbad … 'an item outside
  its format'`.
- assess: `pwant 'Repro test' '^(none — .+|/.+ → red: .+)$'`; a path that is
  not under the bug dir (`SFDIR`, compared physically with `phys`) →
  `pbad … 'a path outside the bug dir'`. Item forms beyond ` → red: ` (the
  `<file>::<name>` test name) are the agents' rule, not checked here.

## assess_reasons (the assess gate)

After the `security risk area` reason, with `F_TDD` set: `pget 'Repro
test'`; when the risk area names security and the value is not `none — …`,
`reason 'repro test on a security bug'`. A reason, not a reformat: a
reformat rewrites the report only and would leave the file in the bug dir.
Off: the line never runs.

## log_who

After its `Not verified` items, `pitems 'Red runs (tdd)'`; each item whose
result is `not run (…)` adds `n/a → red run of <test> → <result>` to the
list, and the `passed first (…)` ones add one counted line, `n/a → red runs
→ <n> test(s) passed first (see the code review's weak-test findings)`
(#146). The who-line, its sub-lines and `IT` (which the callers count) hold
the merged list; `NV_SEEN` still follows the report's own `Not verified:`
line. A `red: <failure>` item adds nothing.

## not_verified_lists and latest_who (#148)

The red-run items stay at the gate: no ship-time check and no `/fix`
phase 3 re-test can repeat a red run once the code exists.
`not_verified_lists` (the shipper's `not verified items`) leaves out every
`n/a → red run of … → not run (…)` and `n/a → red runs → <n> … passed first
(…)` item, counting them (`TF_NR` not run, `TF_PF` the summed `<n>`); when
either count is above 0 the shipper's block carries one key, `test-first:
<TF_NR> red run(s) not run, <TF_PF> test(s) passed first`, which the
shipper writes as one `Test first:` line in the PR summary. Both 0: no key.
`latest_who` (the `/fix` phase 3 tester's list) leaves out both forms.

## tests/step/run.sh

- Scratch layout: a `references/tdd.md` stub beside the `humanize.md` one;
  helpers `tdd_on` (adds `- TDD: CI=1 mise run test-fast` to the fixture
  state file), `tdd_gone` (removes the stub), `tdd_back`.
- Off: no existing golden changes; a check over every spawn golden that no
  `tdd rules:` line appears in a run with no `TDD:` field.
- On, spawn blocks (new goldens): `/feat` 5 first and amend, 6 story, 7
  review fixes, 7 reviewer groups at small/medium/large (only the `7a`
  group carries the keys); `/fix` 1 assess, 2 bug, 4 fixes, 4 reviewers;
  none on `/feat` 2, 3, 8, `/fix` 3, 5, a move or repair spawn, or the
  reformat of a move report; a reformat of a tasker or implementer report
  carries them.
- On, reports:
  - a story report with `Red runs (tdd):` holding a `red:`, a `passed
    first (…)` and a `not run (…)` item → the who-line lists two `n/a → red
    run of …` sub-lines and `tasks: n done, k not verified` counts them;
  - the same in fix mode (`7 review fixes`) and bug mode (`2 implementer`);
  - malformed items (`red:` missing, `passed first` with no `(…)`, `not
    run` with no `(…)`) → reformat with the `Red runs (tdd)` key;
  - field missing with TDD on → reformat (`no Red runs (tdd): line`);
    present with TDD off → ignored;
  - tasker `Tests (tdd)` items valid and malformed, missing when on;
  - assessor `Repro test:` with a bug-dir path, `none — <why>`, a path
    outside the bug dir, a malformed line, missing when on;
  - `Risk area: security` with a bug-dir `Repro test:` path → the assess
    gate lists `repro test on a security bug`; with `none — security bug:
    test withheld` → it doesn't (SC-008); `Risk area: data` with a path →
    it doesn't;
- `tdd.md` missing with TDD on → `step: error: tdd is on and the TDD rules
  are missing: @SKILL@/references/tdd.md` at the first spawn that needs it.

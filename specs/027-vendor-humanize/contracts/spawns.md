# Contract: the `prose rules:` key, setup and their tests

Replaces spec 023's "The `skill humanizer:` key" (its
`contracts/spawns.md`) and setup's humanizer check (its
`contracts/setting.md`). Everything else in those contracts stands.

## step.sh

- `hum_skill` and `HSK` go. In their place:

  ```bash
  # prose_rules: PRP = references/humanize.md beside this script (SDIR,
  # symlinks resolved), never under TOP: the run's branch can't change the
  # rules; missing is a step: error. Only called when Humanize is on
  PRP=
  prose_rules() {
    PRP=${SDIR%/*}/references/humanize.md
    [[ -f $PRP ]] || die "humanize is on and the prose rules are missing: $PRP"
  }
  ```

- `spawn_group`: `hum=1; prose_rules` where it calls `hum_skill`, and
  `skey 'prose rules' "$PRP"` where it prints `skill humanizer`. Its
  header comment says "with the prose rules' path".
- `enter_ship`: the same two swaps; its comment says "the prose rules'
  path".
- Off: `prose_rules` is never called; no line, no file test.
- Bash 3.2, no jq, no Python, shellcheck clean (FR-018).

Example (`/feat` 7 medium, second batch; test layout):

```
spawn: feat-code-reviewer
  row: 7e+7f
  …
  continue: fresh
  prose rules: @SKILL@/references/humanize.md
```

Missing (one line on stdout, exit 1):

```
step: error: humanize is on and the prose rules are missing: @SKILL@/references/humanize.md
```

## preflight.sh

- `step_humanize`: after `emit humanize on`, `return 0`. The stop line,
  `humanizer_found` and `MAIN_L` go. Off: unchanged (nothing printed).
- Setup never checks for `humanize.md` (R2).

## tests/step/run.sh

- Scratch layout: `printf '# humanize.md stub\n' >"$skill/references/humanize.md"`
  beside the `move.md` stub; the header comment names it.
- `HHOME` goes from `new_case`, `run()` and its comment; `hum_home` and
  `home-none` go.
- `hum_on`: `hum_field on`. `hum_none` becomes `hum_gone`: `hum_field on`
  and remove the stub; a `rules_back` helper writes the stub again after
  each missing case's check.
- `NOT_INSTALLED` becomes
  `RULES_MISSING='step: error: humanize is on and the prose rules are missing: @SKILL@/references/humanize.md'`.
- Every `skill humanizer: @HOME@/.claude/skills/humanizer/SKILL.md`
  pattern becomes `prose rules: @SKILL@/references/humanize.md`; the off
  check's regex `skill humanizer:` becomes `prose rules:`.
- Missing cases (FR-016): "humanize.md missing, medium: 7a-7d run",
  "humanize.md missing, small", "fix 5, humanize.md missing": each
  `one_line 1 "$RULES_MISSING"`.
- The two worktree cases become one decoy case, "a decoy humanize.md
  under TOP and in the worktree is never used": `hum_wt`, decoys at
  `$top/humanize.md`, `$top/.apm/skills/feat/references/humanize.md` and
  the same two under `$WT`; run → exit 0 and exactly one line
  `  prose rules: @SKILL@/references/humanize.md`; then remove the stub,
  run again → `one_line 1 "$RULES_MISSING"`; `rules_back`.
- "humanizer in the main checkout" goes (no lookup).
- Goldens: the 16 `expected/hum-*.out` files swap the one line and change
  nothing else. `hum-feat7e-missing` and `hum-fix4-missing` are
  review-report-missing cases: swap only. Every off golden is unchanged.

## tests/preflight/run.sh

- Every `skill_in home|project humanizer` line goes.
- `HUM_STOP` and the case "on finds humanizer in HOME or the main
  checkout, else stops" become "humanize: on passes with nothing extra
  installed": on, no skill installed, for each of `HUM_ARGS`: exit 0,
  `humanize: on` between `gates:` and `default:`, `expect_no_key stop`.
- The case "a linked worktree's own .claude/skills is never searched"
  goes (nothing is searched).
- The case "off with humanizer missing passes and never mentions it" goes
  (the "off for every other value prints and checks nothing" case covers
  it).

## tests/sizes/fixtures/sizes.json

`"loads": ["humanizer"]` → `"loads": []` on 7f and 4e. No test
substitutes on that string.

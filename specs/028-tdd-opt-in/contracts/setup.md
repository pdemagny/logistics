# Contract: the `tdd:` block at setup (tracker.sh, preflight.sh, state.sh)

Bash 3.2, no jq, no Python, shellcheck clean (FR-019). Values in
[data-model.md](../data-model.md).

## tracker.sh

- Header comment and `USAGE`: `tracker.sh tdd (the config text on stdin; no
  gh, no repo)`; the file "holds the `tracker`, `gates` and `tdd` sections,
  and a top-level `humanize:`".
- `parse_config`:
  - `0:tdd` → `path=tdd top=tdd skill="" section=""`; `no_value`.
  - `2:enabled | 2:command` (before the `2:* | 4:*` arm) → `path=tdd.$key`,
    `[ "$top" = tdd ] || cfg_err "$n" "$key outside tdd"`; the value through
    `parse_value` with empty allowed (a fourth argument, e.g. `empty`), into
    `tdd_enabled` / `tdd_command`.
  - `has_tdd=1` once `tdd` is seen (global, like `has_tracker`).
  - Duplicates refused by the existing `seen` check (`duplicate tdd.command`).
  - Any other key under `tdd:` → `unknown key`, as today.
- `cmd_tdd`:
  - `has_tdd` 0 → `say "tdd off"`.
  - `enabled` lower-cased: `off` → `say "tdd off"`; `on` with an empty
    command → `die ".logistics.yml: tdd.enabled is on and tdd.command is missing"`;
    `on` → `say "tdd on $tdd_command"`; anything else (missing, empty,
    `yes`…) → `die ".logistics.yml: tdd needs enabled: on or off"`.
- Main: `tdd)` takes no argument (else usage); `config=/dev/stdin`,
  `parse_config`, `cmd_tdd`, `exit 0`, before the repo lookup, like `gates)`.
- `check`, `set-status`, `read-issue`, `create-issue`: unchanged; a
  well-formed `tdd:` block no longer fails them; `cmd_tdd`'s rules never run
  there.

## tests/tracker/run.sh

A `tdd <args> < <text>` helper beside `gates`. Cases:

- no block (empty text, tracker only, gates only) → `tracker: tdd off`;
- `enabled: on` + command (plain, quoted, with `# comment`, `CI=1 …`) →
  `tracker: tdd on <command>` as written, comment dropped, quotes stripped;
- `enabled: OFF`, `Off`, `"off"` with and without a command → `tdd off`;
- `enabled: on` with no command and with `command:` empty → the missing error;
- no `enabled`, `enabled:` empty, `enabled: yes` → the `needs enabled` error;
- `tdd: on` → `tdd takes no value`; `tdd:` + `  runner: x` → `unknown key`;
  `enabled:` at column 0 or under `gates:` → refused; `duplicate tdd.command`;
- `check` with a full tracker config plus a `tdd:` block still reaches the
  board (one existing case gains the block); `tdd` with an extra argument →
  usage.

## preflight.sh

- `slot`: `tdd) S=22`, the keys after it shift by one (`default` 23 …
  `flag` 35); the header's key-order lists name `tdd` after `humanize`.
- `step_tdd`, called right after `step_humanize` for `brief` and `issue |
  symptom` (never `resume` or `rebase`):

  ```bash
  # step_tdd: the tdd: section of CFG_TEXT through tracker.sh's parser. Off
  # (or no file): nothing printed. On: the command's first word (leading
  # VAR=value words skipped) must resolve, never run.
  step_tdd() {
    local o rc=0 cmd w first=
    [ -n "$CFG_TEXT" ] || return 0
    o="$(printf '%s\n' "$CFG_TEXT" | bash "$SDIR_L/tracker.sh" tdd 2>&1)" || rc=$?
    first_line "$o"
    [ "$rc" = 0 ] || stop "origin/$DEF:${L#tracker: error: }"
    case "$L" in
      'tracker: tdd off') return 0 ;;
      'tracker: tdd on '?*) cmd="${L#tracker: tdd on }" ;;
      *) stop "origin/$DEF:.logistics.yml: tracker.sh tdd printed no tdd line" ;;
    esac
    set -f
    for w in $cmd; do
      [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] && continue
      first="$w"; break
    done
    set +f
    [ -n "$first" ] && (cd "$top" && BASH_ENV= bash -c 'command -v -- "$1"' _ "$first") >/dev/null 2>&1 ||
      stop "tdd is on and $cmd isn't found"
    emit tdd "$cmd"
  }
  ```

  (Shape, not final code: the loop's word split must not glob; the check
  sees no function of preflight.sh.)

## tests/preflight/run.sh

- The stub `tracker.sh` answers `tdd` like `gates`: args to `tdd-args`,
  stdin to `tdd-stdin`, `tdd-line` (default `tracker: tdd off`), `tdd-exit`.
- Cases (brief, issue, symptom each where the humanize cases loop):
  - no file, no block, `enabled: off` → no `tdd` key, exit 0, today's output;
  - on with a command whose first word resolves (a stub on PATH) → `tdd:
    <command>` between `humanize`/`gates` and `default:`; the stub command
    never ran (it writes a marker file when run);
  - `CI=1 FOO=bar <stub> x` → checks `<stub>`; only `VAR=value` words →
    not-found stop;
  - first word missing from PATH → `stop: tdd is on and <command> isn't
    found`, exit 1;
  - the real tracker.sh: on without command, block without `enabled`,
    `enabled: OFF` with an unresolvable command (off: no check) → the
    messages with the `origin/main:.logistics.yml: ` prefix;
  - resume and rebase never call `tracker.sh tdd`.
- Existing goldens under `tests/preflight/expected/` unchanged.

## state.sh

- `cmd_init`: `v_TDD=''`, `TDD) v_TDD=$value; has_tdd=1 ;;`; the unknown
  field message lists `TDD`; given empty → `die "TDD needs a command"`; a
  control character → `die "TDD must be one line"`.
- Writes `- TDD: <command>` after the Gates line and the Humanize line.
- `set` refuses `TDD` (not in its field list).

## tests/state/run.sh

- `init: TDD field`: with `TDD='CI=1 mise run t'` the line is line 12 (13
  after a Humanize line) and nothing else differs from the run without it;
  `TDD=` empty refused; `set … TDD x` refused as an unknown field.

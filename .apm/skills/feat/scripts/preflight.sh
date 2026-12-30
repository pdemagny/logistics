#!/usr/bin/env bash
# Setup checks for /feat and /fix, before and after EnterWorktree (contract:
# setup-trail-scripts).
#
#   preflight.sh <feat|fix> [<argument>] [slug=<words>]   mode 1, before EnterWorktree
#   preflight.sh feat worktree <short-name> <on|off>        after EnterWorktree
#   preflight.sh fix worktree <slug> <on|off>
#
# <argument> is $ARGUMENTS as one word (lines joined with spaces); none, or
# an empty one, is kind `empty`. slug=<words> gives a /fix symptom's slug
# words (without it: the symptom's first four words); /fix ignores it for
# any other kind, /feat refuses it. A first word `worktree` selects the
# worktree mode (a brief named `worktree` is given by its path).
#
# Mode 1 classifies the argument (kind: brief, issue, symptom, resume,
# rebase, empty, or a refused one), then runs the steps that kind needs:
# brief lookup and fields, install, board check, default branch and fetch,
# gates, humanize, tdd, secret-scan, tool rewrites, move, hooks, issue title
# and author, slug. Worktree mode checks its arguments,
# the bug dir (/fix), renames the branch and checks .logistics.yml; it makes
# no network call.
#
# Output: `key: value` lines on stdout in a fixed order, whatever order the
# steps run in: kind, usage, rebase target, brief, candidate, brief in
# checkout, title, size, size note, short name, map, issue, behaviour,
# acceptance, github, author, install, bug extension, board, gates, humanize, tdd,
# test paths, tool rewrites, move, default, fetch,
# hook won't run, hook would branch or commit, hooks allowed, skill <name>
# (one per skill: its SKILL.md path), slug, pointer, searched, spawn note,
# move note, stop; worktree mode: worktree, branch, flag. Text read from the
# argument, a brief, an issue or git comes only after its key, on one line,
# control characters replaced by spaces; nothing read is evaluated or
# executed. Nothing on stderr.
#
# Exit 0 go on; 1 stop (the last line is `stop: <why>`); 2 could not run
# (the last line is `preflight: usage: ...` or `preflight: error: <why>`).
set -euo pipefail
export LC_ALL=C

USAGE='preflight.sh <feat|fix> [<argument>] [slug=<words>] | <feat|fix> worktree <short-name|slug> <on|off>'
RE_NAME='^[a-z0-9][a-z0-9-]*$'
RE_OWNER='[A-Za-z0-9][A-Za-z0-9-]*'
RE_REPO='[A-Za-z0-9._-]+'
RE_NUM='[1-9][0-9]*'
RE_VERSION='^[A-Za-z0-9][A-Za-z0-9._-]*$'
TAB=$'\t'

# The script's dir as called (logical) and resolved: the agents dir sits
# beside the skills dir, three levels above it, in every install layout
# (APM and install.sh: <base>/.claude/{skills,agents}; the plugin:
# <plugin>/.apm/{skills,agents}).
SDIR_L="$(cd -L -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -L)"
SDIR_P="$(cd -P -- "$SDIR_L" && pwd -P)"

# --- output ----------------------------------------------------------------------

# OUT is indexed by <key's slot> * 1000 + <sequence>, so its lines come out in
# the contract's key order, and in emit order within a key.
OUT=()
SEQ=0

slot() {
  case "$1" in
    kind) S=1 ;; usage) S=2 ;; 'rebase target') S=3 ;; brief) S=4 ;; candidate) S=5 ;;
    'brief in checkout') S=6 ;; title) S=7 ;; size) S=8 ;; 'size note') S=9 ;;
    'short name') S=10 ;; map) S=11 ;; issue) S=12 ;; behaviour) S=13 ;; acceptance) S=14 ;;
    github) S=15 ;; author) S=16 ;; install) S=17 ;; 'bug extension') S=18 ;; board) S=19 ;;
    gates | 'gates shown') S=20 ;; humanize) S=21 ;; tdd | 'test paths' | 'tool rewrites' | move) S=22 ;; default) S=23 ;; fetch) S=24 ;; "hook won't run") S=25 ;;
    'hook would branch or commit') S=26 ;; 'hooks allowed') S=27 ;; 'skill '*) S=28 ;; slug) S=29 ;; pointer) S=30 ;;
    searched) S=31 ;; 'spawn note') S=32 ;; 'move note') S=33 ;; stop) S=99 ;;
    worktree) S=34 ;; branch) S=35 ;; flag) S=36 ;;
    *) S=98 ;;
  esac
}

# emit <key> <value>: one output line, control characters in the value
# replaced by spaces
emit() {
  slot "$1"
  SEQ=$((SEQ + 1))
  OUT[S * 1000 + SEQ]="$1: ${2//[[:cntrl:]]/ }"
}

flush() {
  local l
  for l in ${OUT[@]+"${OUT[@]}"}; do printf '%s\n' "$l"; done
  OUT=()
}

# stop <why>: what was found, then `stop: <why>`; exit 1
stop() {
  emit stop "$1"
  flush
  exit 1
}

# die_usage [<why>]: exit 2 with one usage line and nothing else
die_usage() {
  printf 'preflight: usage: %s\n' "${1:-$USAGE}"
  exit 2
}

# die_error <why>: what was found, then `preflight: error: <why>`; exit 2
die_error() {
  flush
  printf 'preflight: error: %s\n' "${1//[[:cntrl:]]/ }"
  exit 2
}

tmp=""
cleanup() { if [ -n "$tmp" ]; then command rm -rf -- "$tmp"; fi; }
trap cleanup EXIT
mktmp() { [ -n "$tmp" ] || tmp="$(mktemp -d)" || die_error "mktemp failed"; }

# trim <text>: T = the text without leading and trailing whitespace
trim() {
  T="${1#"${1%%[![:space:]]*}"}"
  T="${T%"${T##*[![:space:]]}"}"
}

# first_line <text>: L = its first non-empty line
first_line() {
  local l
  L=""
  while IFS= read -r l; do
    if [ -n "$l" ]; then L="$l"; return 0; fi
  done <<<"$1"
}

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# join <item>...: the items separated by `, `
join() {
  local out="$1"
  shift
  while [ "$#" -gt 0 ]; do out="$out, $1"; shift; done
  printf '%s' "$out"
}

# abs_file <path>: P = the file's absolute path, its dir resolved
abs_file() {
  local d
  d="$(cd -P -- "$(dirname -- "$1")" && pwd -P)"
  P="$d/$(basename -- "$1")"
}

# --- classification --------------------------------------------------------------

# issue_ref <text>: 0 when it is a GitHub issue reference whose parts pass
# the checks; IO, IR (empty for #N) and IN set
issue_ref() {
  IO="" IR="" IN=""
  if [[ $1 =~ ^#($RE_NUM)$ ]]; then
    IN="${BASH_REMATCH[1]}"
  elif [[ $1 =~ ^($RE_OWNER)/($RE_REPO)#($RE_NUM)$ ]]; then
    IO="${BASH_REMATCH[1]}" IR="${BASH_REMATCH[2]}" IN="${BASH_REMATCH[3]}"
  elif [[ $1 =~ ^https://github\.com/($RE_OWNER)/($RE_REPO)/issues/($RE_NUM)(/|[#?][^[:space:]]*)?$ ]]; then
    IO="${BASH_REMATCH[1]}" IR="${BASH_REMATCH[2]}" IN="${BASH_REMATCH[3]}"
  else
    return 1
  fi
  [ "$IR" != . ] && [ "$IR" != .. ]
}

# a /fix argument that is a brief: a ...specs/briefs/<x>.md path, or a file
# whose first line starts `# Brief:`
is_brief_for_fix() {
  local l=""
  [[ $1 =~ (^|/)specs/briefs/[^/]+\.md$ ]] && return 0
  [ -f "$1" ] || return 1
  IFS= read -r l <"$1" || true
  [[ $l == '# Brief:'* ]]
}

# --- brief -----------------------------------------------------------------------

# brief_lookup <argument>: BRIEF = the one matching brief's absolute path;
# several print `brief: several` and exit 0, none stops
brief_lookup() {
  local name w p found=() searched=() i dup
  if [ -f "$1" ]; then
    abs_file "$1"
    BRIEF="$P"
    return 0
  fi
  name="${1#specs/briefs/}"
  name="${name%.md}"
  searched+=("$top/specs/briefs/$name.md")
  while IFS= read -r w; do
    case "$w" in 'worktree '?*) ;; *) continue ;; esac
    w="${w#worktree }"
    [ "$w" != "$top" ] || continue
    searched+=("$w/specs/briefs/$name.md")
  done < <(git -C "$top" worktree list --porcelain 2>/dev/null || true)
  for p in "${searched[@]}"; do
    [ -f "$p" ] || continue
    abs_file "$p"
    dup=0
    for i in ${found[@]+"${found[@]}"}; do [ "$i" != "$P" ] || dup=1; done
    [ "$dup" = 1 ] || found+=("$P")
  done
  case "${#found[@]}" in
    1) BRIEF="${found[0]}" ;;
    0)
      for p in "${searched[@]}"; do emit searched "$p"; done
      emit pointer "/brief"
      stop "no brief named $name in this checkout or its worktrees"
      ;;
    *)
      emit brief several
      for p in "${found[@]}"; do emit candidate "$p"; done
      flush
      exit 0
      ;;
  esac
}

# brief_fields: the header's fields and the sections' line counts of BRIEF
brief_fields() {
  local line sec="" header=1 title="" sizel="" sname="" map="" iss="" nb=0 na=0 hb=0 ha=0
  local word note lacks=() topp
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [[ $line == '## '* ]]; then
      header=0 sec=""
      if [[ $line =~ ^'## Behaviour'[[:space:]]*$ ]]; then sec=b hb=1; fi
      if [[ $line =~ ^'## Acceptance'[[:space:]]*$ ]]; then sec=a ha=1; fi
      continue
    fi
    if [ "$header" = 1 ]; then
      case "$line" in
        '# Brief:'*) [ -n "$title" ] || { trim "${line#'# Brief:'}"; title="$T"; } ;;
        '- Size:'*) trim "${line#'- Size:'}"; sizel="$T" ;;
        '- Short name:'*) trim "${line#'- Short name:'}"; sname="$T" ;;
        '- Map:'*) trim "${line#'- Map:'}"; map="$T" ;;
        '- Issue:'*) trim "${line#'- Issue:'}"; iss="$T" ;;
      esac
    elif [[ $line =~ [^[:space:]] ]]; then
      case "$sec" in b) nb=$((nb + 1)) ;; a) na=$((na + 1)) ;; esac
    fi
  done <"$BRIEF"

  word="${sizel%%[[:space:]]*}"
  word="$(lower "$word")"
  note="${sizel#"${sizel%%[[:space:]]*}"}"
  trim "$note"
  note="$T"
  case "$note" in '—'* | '–'* | '-'* | ':'*) note="${note#—}" note="${note#–}" note="${note#-}" note="${note#:}" ;; esac
  trim "$note"
  note="$T"

  emit brief "$BRIEF"
  topp="$(cd -P -- "$top" && pwd -P)"
  if [[ $sname =~ $RE_NAME ]] && [ "$BRIEF" = "$topp/specs/briefs/$sname.md" ]; then
    emit 'brief in checkout' yes
  else
    emit 'brief in checkout' no
  fi
  [ -z "$title" ] || emit title "$title"
  case "$word" in
    tiny)
      emit pointer "/tiny $BRIEF"
      emit pointer "/brief $BRIEF"
      stop "the brief is tiny: /tiny makes it, or /brief grows it into a full brief"
      ;;
    huge)
      emit pointer "/brief $BRIEF"
      stop "the brief is huge: /brief splits it into a capability map"
      ;;
    small | medium | large) ;;
    normal) word=medium ;;
    big) word=large ;;
    *) word="" ;;
  esac
  if [ -n "$word" ]; then
    emit size "$word"
    emit 'size note' "${note:-none}"
  else
    lacks+=(size)
  fi
  if [[ $sname =~ $RE_NAME ]]; then emit 'short name' "$sname"; else lacks+=('short name'); fi
  emit map "${map:-none}"
  emit issue "${iss:-none}"
  if [ "$hb" = 1 ]; then emit behaviour "$nb lines"; fi
  if [ "$ha" = 1 ]; then emit acceptance "$na lines"; fi
  [ "$nb" -gt 0 ] || lacks+=(behaviour)
  [ "$na" -gt 0 ] || lacks+=(acceptance)
  if [ "${#lacks[@]}" -gt 0 ]; then stop "brief lacks $(join "${lacks[@]}")"; fi
}

# --- install ---------------------------------------------------------------------

# The skills the agents read by path (they deny the Skill tool): setup finds
# each SKILL.md, in the project's .claude/skills then ~/.claude/skills, and
# prints its path.
SEEN=" "

# skill_path <name>: SP = the skill's SKILL.md; 1 when neither place has it
skill_path() {
  SP="$top/.claude/skills/$1/SKILL.md"
  if [ -f "$SP" ]; then return 0; fi
  if [ -n "${HOME:-}" ]; then
    SP="$HOME/.claude/skills/$1/SKILL.md"
    if [ -f "$SP" ]; then return 0; fi
  fi
  SP=""
  return 1
}

# need_skill <name>: its `skill <name>: <path>` line, once per run; 1 when
# the skill is not found
need_skill() {
  skill_path "$1" || return 1
  case "$SEEN" in *" $1 "*) return 0 ;; esac
  SEEN="$SEEN$1 "
  emit "skill $1" "$SP"
}

# hook_skill <command>: HS = the skill directory of a Spec Kit hook command
# (speckit.a.b -> speckit-a-b); 1 for an empty command or one not starting
# `speckit.` (research R1)
hook_skill() {
  HS=""
  case "$1" in speckit.?*) ;; *) return 1 ;; esac
  HS="speckit-${1#speckit.}"
  HS="${HS//./-}"
}

step_install() {
  local agents a d f ok miss=() dirs lens=() bug=()
  [ -d "$top/.specify" ] || stop ".specify/ is missing: run specify init --here --integration claude"
  if [ "$skill" = feat ]; then
    agents="specifier planner design-reviewer tasker implementer code-reviewer shipper"
  else
    agents="bug-assessor implementer code-reviewer shipper"
  fi
  # three levels up by name: `..` through a symlinked dir would resolve it
  dirs=("${SDIR_L%/*/*/*}/agents" "${SDIR_P%/*/*/*}/agents" "$top/.claude/agents")
  if [ -n "${HOME:-}" ]; then dirs+=("$HOME/.claude/agents"); fi
  for a in $agents; do
    ok=0
    for d in "${dirs[@]}"; do
      for f in "$d/feat-$a.md" "$d/feat-$a.agent.md"; do
        if [ -f "$f" ]; then ok=1; fi
      done
    done
    [ "$ok" = 1 ] || miss+=("feat-$a")
  done
  if [ "${#miss[@]}" -gt 0 ]; then stop "agents not installed: $(join "${miss[@]}") (install or update logistics)"; fi
  # the rebase spawns (the implementer and the shipper) read no lens skill
  if [ "$kind" != rebase ]; then
    for a in security-and-hardening performance-optimization; do
      need_skill "$a" || lens+=("$a")
    done
  fi
  if [ "$skill" = fix ]; then
    for a in assess fix test; do
      need_skill "speckit-bug-$a" || bug+=("speckit-bug-$a")
    done
  fi
  if [ "${#bug[@]}" -gt 0 ]; then
    stop "the bug extension is missing ($(join "${bug[@]}") not found): run specify extension add bug in this project"
  fi
  if [ "${#lens[@]}" -gt 0 ]; then
    stop "skills not installed: $(join "${lens[@]}") (searched $top/.claude/skills and ~/.claude/skills; a skill only a plugin provides isn't found): npx -y skills@1.7.6 add https://github.com/addyosmani/agent-skills/tree/0.6.13/skills -s interview-me security-and-hardening performance-optimization -a claude-code -g -y"
  fi
  emit install ok
  if [ "$skill" = fix ]; then emit 'bug extension' "$(bug_version)"; fi
}

# bug_version: the first two-space `version:` of the column-0 `extension:`
# mapping of the bug extension's extension.yml, else `unknown`
bug_version() {
  local f="$top/.specify/extensions/bug/extension.yml" line in=0 v=""
  if [ -f "$f" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      line="${line%$'\r'}"
      if [[ $line =~ ^[^[:space:]#] ]]; then
        [ "$in" = 0 ] || break
        if [[ $line =~ ^extension:[[:space:]]*(#.*)?$ ]]; then in=1; fi
        continue
      fi
      if [ "$in" = 1 ] && [[ $line =~ ^'  version:'(.*)$ ]]; then
        v="${BASH_REMATCH[1]}"
        break
      fi
    done <"$f"
  fi
  trim "$v"
  v="$T"
  if [[ $v =~ ^\"([^\"]*)\"([[:space:]]+#.*)?$ ]] || [[ $v =~ ^\'([^\']*)\'([[:space:]]+#.*)?$ ]]; then
    v="${BASH_REMATCH[1]}"
  elif [[ $v =~ ^([^[:space:]#]+)[[:space:]]+# ]]; then
    v="${BASH_REMATCH[1]}"
  fi
  if [[ $v =~ $RE_VERSION ]]; then printf '%s' "$v"; else printf 'unknown'; fi
}

# --- board, base -----------------------------------------------------------------

# step_board: the skill's `tracker.sh check` when .logistics.yml exists; a
# failure stops (the board moves of the run would fail); a `tracker: off …`
# line (the file has no tracker: key) is `board: off`
step_board() {
  local o rc=0
  if [ ! -e "$top/.logistics.yml" ]; then
    emit board off
    return 0
  fi
  o="$(cd "$top" && bash "$SDIR_L/tracker.sh" check 2>&1)" || rc=$?
  first_line "$o"
  [ "$rc" = 0 ] || stop "board check failed: ${L:-tracker.sh check exited $rc}"
  case "$L" in
    'tracker: off'*) emit board off ;;
    *) emit board "${L:-tracker: ok}" ;;
  esac
}

# has_tracker_key <file>: the file has a top-level tracker: key (a line
# `tracker:` then a space, a `#` or the end, CR stripped). A copy of
# step.sh's has_tracker_key (it can't be sourced).
has_tracker_key() {
  local line re='^tracker:( |#|$)'
  [ -f "$1" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    [[ $line =~ $re ]] && return 0
  done <"$1"
  return 1
}

# default_branch: DEF = origin's default branch. A copy of step.sh's
# default_branch (.apm/skills/feat/scripts/step.sh, which can't be sourced):
# the name comes from the remote and reaches git, so it must come back
# unchanged from check-ref-format and not start with `-`.
default_branch() {
  local n l c
  n="$(git -C "$top" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)" || n=""
  if [[ $n == origin/?* ]]; then n="${n#origin/}"; else n=""; fi
  if [ -z "$n" ]; then
    l="$(GIT_TERMINAL_PROMPT=0 git -C "$top" ls-remote --symref origin HEAD 2>/dev/null)" || l=""
    while IFS= read -r c; do
      if [[ $c == 'ref: refs/heads/'?*"${TAB}HEAD" ]]; then
        n="${c#'ref: refs/heads/'}"
        n="${n%"${TAB}HEAD"}"
        break
      fi
    done <<<"$l"
  fi
  [[ -n $n && $n != -* ]] || die_error "no default branch found"
  # --branch expands @{-n}: the name must come back unchanged
  c="$(git -C "$top" check-ref-format --branch "$n" 2>/dev/null)" || c=""
  [[ $c == "$n" ]] || die_error "no default branch found"
  DEF="$n"
}

# step_base: the default branch, fetched (a stale base is what the fetch
# prevents, so a failure stops). The refspec is explicit so origin/<default>
# moves whatever the clone's fetch refspec says.
step_base() {
  local err
  default_branch
  emit default "$DEF"
  if ! err="$(GIT_TERMINAL_PROMPT=0 git -C "$top" fetch -q origin "+refs/heads/$DEF:refs/remotes/origin/$DEF" 2>&1)"; then
    first_line "$err"
    stop "git fetch origin $DEF failed: ${L:-git failed}"
  fi
  emit fetch ok
}

# step_gates: the gates: section of .logistics.yml as committed on
# origin/<default> (the tree the run's worktree gets), through tracker.sh's
# parser (config on stdin, no gh). No file: `none`; a refused section stops
# with the parser's line, its source named. The parser's `<tokens> | <shown>`
# gives `gates: <tokens>` (for S init) and `gates shown: <shown>` (the cells by
# phase name, for "Gates in force"); `none` gives no `gates shown:`.
# CFG_TEXT = the file's text (empty without a file), for step_humanize.
CFG_TEXT=""
step_gates() {
  local ref text o v rc=0
  ref="refs/remotes/origin/$DEF:.logistics.yml"
  CFG_TEXT=""
  if ! git -C "$top" cat-file -e "$ref" 2>/dev/null; then
    emit gates none
    return 0
  fi
  text="$(git -C "$top" show "$ref" 2>/dev/null)" || stop "can't read origin/$DEF:.logistics.yml"
  CFG_TEXT="$text"
  o="$(printf '%s\n' "$text" | bash "$SDIR_L/tracker.sh" gates "$skill" 2>&1)" || rc=$?
  first_line "$o"
  if [ "$rc" != 0 ]; then
    stop "origin/$DEF:${L#tracker: error: }"
  fi
  case "$L" in
    'tracker: gates none') emit gates none ;;
    'tracker: gates '?*' | '?*)
      v="${L#tracker: gates }"
      emit gates "${v%% | *}"
      emit 'gates shown' "${v#* | }"
      ;;
    *) stop "origin/$DEF:.logistics.yml: tracker.sh gates printed no gates line" ;;
  esac
}

# step_humanize: the first column-0 `humanize:` line of CFG_TEXT (a nested
# one never gets here: step_gates stopped on it). Its value, unquoted and
# without a trailing comment, reads `on` in any case: `humanize: on`.
# Anything else, no key or no file is off: nothing printed, nothing checked.
step_humanize() {
  local line
  while IFS= read -r line; do
    line="${line%$'\r'}"
    case "$line" in 'humanize:' | 'humanize: '*) ;; *) continue ;; esac
    scalar "${line#humanize:}" || return 0
    [ "$(lower "$V")" = on ] || return 0
    emit humanize on
    return 0
  done <<<"$CFG_TEXT"
}

# step_tdd: the tdd: section of CFG_TEXT through tracker.sh's parser. Off,
# no block or no file: nothing printed. On: the command's first word (leading
# VAR=value words skipped) must resolve, in a child bash run from the top
# level that sees no function of this script and reads no startup file; the
# command is never run or evaluated.
step_tdd() {
  local o rc=0 cmd w first=""
  [ -n "$CFG_TEXT" ] || return 0
  o="$(printf '%s\n' "$CFG_TEXT" | bash "$SDIR_L/tracker.sh" tdd 2>&1)" || rc=$?
  first_line "$o"
  [ "$rc" = 0 ] || stop "origin/$DEF:${L#tracker: error: }"
  case "$L" in
    'tracker: tdd off') return 0 ;;
    'tracker: tdd on '?*) cmd="${L#tracker: tdd on }" ;;
    *) stop "origin/$DEF:.logistics.yml: tracker.sh tdd printed no tdd line" ;;
  esac
  # split on spaces only, never globbed
  set -f
  for w in $cmd; do
    [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] && continue
    first="$w"
    break
  done
  set +f
  if [ -z "$first" ] || ! (cd "$top" && BASH_ENV='' bash -c 'command -v -- "$1"' _ "$first") >/dev/null 2>&1; then
    stop "tdd is on and $cmd isn't found"
  fi
  emit tdd "$cmd"
}

# step_secret_scan: the project's own test paths for the secret scan, from
# CFG_TEXT through tracker.sh's parser, shown at setup; none: nothing printed
step_secret_scan() {
  local o rc=0
  [ -n "$CFG_TEXT" ] || return 0
  o="$(printf '%s\n' "$CFG_TEXT" | bash "$SDIR_L/tracker.sh" secret-scan 2>&1)" || rc=$?
  first_line "$o"
  [ "$rc" = 0 ] || stop "origin/$DEF:${L#tracker: error: }"
  case "$L" in
    'tracker: secret-scan none') ;;
    'tracker: secret-scan test-paths '?*) emit 'test paths' "${L#tracker: secret-scan test-paths }" ;;
    *) stop "origin/$DEF:.logistics.yml: tracker.sh secret-scan printed no secret-scan line" ;;
  esac
}

# step_rewrites: review.tool-rewrites of CFG_TEXT through tracker.sh's parser:
# the list the reviews put back. No file or no key (the default): nothing
# printed.
step_rewrites() {
  local o rc=0
  [ -n "$CFG_TEXT" ] || return 0
  o="$(printf '%s\n' "$CFG_TEXT" | bash "$SDIR_L/tracker.sh" tool-rewrites 2>&1)" || rc=$?
  first_line "$o"
  [ "$rc" = 0 ] || stop "origin/$DEF:${L#tracker: error: }"
  case "$L" in
    'tracker: tool-rewrites default') ;;
    'tracker: tool-rewrites ['*']') emit 'tool rewrites' "${L#tracker: tool-rewrites }" ;;
    *) stop "origin/$DEF:.logistics.yml: tracker.sh tool-rewrites printed no tool-rewrites line" ;;
  esac
}

# step_move: the top-level move: of CFG_TEXT through tracker.sh's parser.
# `ship` is printed (for S init); `auto`, no key or no file prints no line but
# the move note.
step_move() {
  local o rc=0
  if [ -n "$CFG_TEXT" ]; then
    o="$(printf '%s\n' "$CFG_TEXT" | bash "$SDIR_L/tracker.sh" move 2>&1)" || rc=$?
    first_line "$o"
    [ "$rc" = 0 ] || stop "origin/$DEF:${L#tracker: error: }"
    case "$L" in
      'tracker: move auto') ;;
      'tracker: move ship')
        emit move ship
        return 0
        ;;
      *) stop "origin/$DEF:.logistics.yml: tracker.sh move printed no move line" ;;
    esac
  fi
  move_note ', or set move: ship in .logistics.yml so runs do not move'
}

# move_note [<the other way out>]: a move saves the run's uncommitted work in a
# temporary commit, which auto mode may refuse: name the rule that allows it,
# unless a Claude Code settings file holds a rule on `logistics-wip:`. A text
# search: it can't tell that the rule applies, and nothing depends on it. The
# rule is the user's to add; no settings file is written.
move_note() {
  local f re='Bash\([^)]*logistics-wip:'
  for f in ${HOME:+"$HOME/.claude/settings.json"} "$top/.claude/settings.json" "$top/.claude/settings.local.json"; do
    if [ -f "$f" ] && grep -Eq -- "$re" "$f" 2>/dev/null; then return 0; fi
  done
  emit 'move note' "when main moves during a run, the run's work is saved in a temporary commit (logistics-wip:), which auto mode may refuse; to allow it, add \"Bash(git -c commit.gpgsign=false commit --no-verify -m \\\"logistics-wip: *)\" to permissions.allow in <repo>/.claude/settings.local.json, with the git path this project's conventions use${1:-} (docs/use/configure/moves.md)"
}

# --- hooks -----------------------------------------------------------------------

# Spec Kit's .specify/extensions.yml, read as data: a line reader for the
# subset Spec Kit writes (research R2). Under the column-0 `hooks:` key, event
# keys at one indent, each `{}`, `[]`, `null`, `~`, nothing, or a block
# sequence (indented or at the key's own indent) of mappings; only `extension`,
# `command` and `enabled` are read, other keys and their continuation lines
# are skipped. Other top-level sections are skipped whole. Anything else
# stops: a file it can't read may hide a hook that commits.
RE_KEY='^([A-Za-z_][A-Za-z0-9_-]*):([[:space:]].*)?$'
RE_EVENT='^[a-z][a-z0-9_]*$'
RE_HOOK='^[A-Za-z0-9][A-Za-z0-9._-]*$'
RE_SQ="^'([^']*)'([[:space:]]+#.*)?\$"
RE_DQ='^"([^"\\]*)"([[:space:]]+#.*)?$'
H_KEY=()
H_EXT=()
H_CMD=()

# scalar <text after the colon>: V = its value, quotes stripped and a trailing
# comment dropped; Q=1 when quoted. Not a scalar the reader takes: 1.
scalar() {
  trim "$1"
  V="$T" Q=0
  if [[ $V =~ $RE_SQ ]] || [[ $V =~ $RE_DQ ]]; then
    V="${BASH_REMATCH[1]}" Q=1
    return 0
  fi
  case "$V" in \'* | \"*) return 1 ;; '#'*) V="" ;; esac
  V="${V%%[[:space:]]#*}"
  trim "$V"
  V="$T"
}

# hooks_bad <line>: stop, naming the source and the line
hooks_bad() {
  stop "$HSRC can't be read as data (line $1); it may hide a hook that commits"
}

# item_close: the open item becomes a hook when enabled
item_close() {
  [ "$ITEM" = 1 ] || return 0
  ITEM=0
  [ -n "$IEXT" ] || hooks_bad "$ILINE"
  [ "$IEN" = 1 ] || return 0
  H_KEY+=("$CUR")
  H_EXT+=("$IEXT")
  H_CMD+=("$ICMD")
}

# item_key <line number> <content>: one `key: value` line of the open item
item_key() {
  local k v
  [[ $2 =~ $RE_KEY ]] || hooks_bad "$1"
  k="${BASH_REMATCH[1]}"
  v="${BASH_REMATCH[2]:-}"
  case "$k" in
    extension | command | enabled) INKEY=1 ;;
    *)
      INKEY=0
      return 0
      ;;
  esac
  scalar "$v" || hooks_bad "$1"
  if [ "$k" = enabled ]; then
    [ "$Q" = 0 ] || hooks_bad "$1"
    case "$(lower "$V")" in
      true | yes | on) IEN=1 ;;
      false | no | off) IEN=0 ;;
      *) hooks_bad "$1" ;;
    esac
    return 0
  fi
  if [ "$Q" = 0 ]; then
    case "$V" in null | Null | NULL | '~') V="" ;; esac
  fi
  [ -z "$V" ] || [[ $V =~ $RE_HOOK ]] || hooks_bad "$1"
  if [ "$k" = extension ]; then IEXT="$V"; else ICMD="$V"; fi
}

# read_hooks <source name>: the hooks on stdin into H_KEY, H_EXT, H_CMD
# (enabled ones only); never evaluates anything it reads
read_hooks() {
  local line content ind n=0 inh=0 hempty=0 E=-1 I=-1 K=-1 seq=0 rest sp
  HSRC="$1" CUR="" ITEM=0 INKEY=0 IEXT="" ICMD="" IEN=1 ILINE=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line="${line%$'\r'}"
    content="${line#"${line%%[! ]*}"}"
    ind=$((${#line} - ${#content}))
    if [[ $content =~ ^[[:space:]]*(#.*)?$ ]]; then continue; fi
    # a column-0 key: a top-level section (a column-0 `-` is an indentless
    # sequence of the section above)
    if [ "$ind" = 0 ] && [[ $content != '-' && $content != '- '* ]]; then
      item_close
      [[ $content =~ $RE_KEY ]] || hooks_bad "$n"
      inh=0
      if [ "${BASH_REMATCH[1]}" = hooks ]; then
        scalar "${BASH_REMATCH[2]:-}" || hooks_bad "$n"
        [ "$Q" = 0 ] || hooks_bad "$n"
        case "$V" in
          '') hempty=0 ;;
          '{}' | null | '~') hempty=1 ;;
          *) hooks_bad "$n" ;;
        esac
        inh=1 E=-1 CUR=""
      fi
      continue
    fi
    [ "$inh" = 1 ] || continue
    [ "$hempty" = 0 ] || hooks_bad "$n"
    # deeper than the open item's keys: a continuation of the last key
    if [ "$ITEM" = 1 ] && [ "$K" -ge 0 ] && [ "$ind" -gt "$K" ]; then
      [ "$INKEY" = 0 ] || hooks_bad "$n"
      continue
    fi
    [[ $content != $'\t'* ]] || hooks_bad "$n"
    if [[ $content == '-' || $content == '- '* ]]; then
      [ -n "$CUR" ] && [ "$seq" = 1 ] || hooks_bad "$n"
      if [ "$I" -lt 0 ]; then
        [ "$ind" -ge "$E" ] || hooks_bad "$n"
        I="$ind"
      fi
      [ "$ind" = "$I" ] || hooks_bad "$n"
      item_close
      ITEM=1 ILINE="$n" IEXT="" ICMD="" IEN=1 INKEY=0 K=-1
      rest="${content#-}"
      [ -n "$rest" ] || continue
      sp="${rest%%[! ]*}"
      rest="${rest#"$sp"}"
      [[ $rest != $'\t'* ]] || hooks_bad "$n"
      K=$((ind + 1 + ${#sp}))
      item_key "$n" "$rest"
      continue
    fi
    if [ "$ITEM" = 1 ] && { [ "$ind" = "$K" ] || { [ "$K" -lt 0 ] && [ "$ind" -gt "$I" ]; }; }; then
      K="$ind"
      item_key "$n" "$content"
      continue
    fi
    if [ "$E" -lt 0 ] || [ "$ind" = "$E" ]; then
      E="$ind"
      item_close
      [[ $content =~ $RE_KEY ]] || hooks_bad "$n"
      CUR="${BASH_REMATCH[1]}"
      rest="${BASH_REMATCH[2]:-}"
      [[ $CUR =~ $RE_EVENT ]] || hooks_bad "$n"
      scalar "$rest" || hooks_bad "$n"
      [ "$Q" = 0 ] || hooks_bad "$n"
      case "$V" in
        '') seq=1 ;;
        '[]' | '{}' | null | '~') seq=0 ;;
        *) hooks_bad "$n" ;;
      esac
      I=-1 K=-1
      continue
    fi
    hooks_bad "$n"
  done
  item_close
}

# would_commit <extension> <command>: 0 when the names say the hook would
# branch or commit (research R3; names only, the description is not read)
would_commit() {
  local e c w
  e="$(lower "$1")"
  c="$(lower "$2")"
  [ "$e" != git ] || return 0
  # a word starting with `git` (`gitflow`), or `pr`, `pull`, `tag`, `worktree`
  for w in ${e//[._-]/ } ${c//[._-]/ }; do
    case "$w" in git* | pr | pull | tag | worktree) return 0 ;; esac
  done
  case "$e $c" in
    *commit* | *branch* | *push* | *merge* | *rebase* | *checkout* | *switch* | *release* | *publish* | \
      *pullrequest* | *amend* | *squash* | *cherry*) return 0 ;;
  esac
  return 1
}

# step_hooks: the hooks from origin/<default> (a brief, an issue, a symptom:
# the tree the run's worktree gets) or from the checkout (resume, rebase),
# sorted for the gate: won't run (/feat), would branch or commit, allowed
step_hooks() {
  local f ref text i k e c label manual allowed=() missing=() flagged
  H_KEY=() H_EXT=() H_CMD=()
  if [ "$kind" = resume ] || [ "$kind" = rebase ]; then
    f="$top/.specify/extensions.yml"
    if [ -f "$f" ]; then read_hooks .specify/extensions.yml <"$f"; fi
  else
    ref="refs/remotes/origin/$DEF:.specify/extensions.yml"
    if git -C "$top" cat-file -e "$ref" 2>/dev/null; then
      text="$(git -C "$top" show "$ref" 2>/dev/null)" || stop "can't read origin/$DEF:.specify/extensions.yml"
      read_hooks "origin/$DEF:.specify/extensions.yml" <<<"$text"
    fi
  fi
  i=0
  while [ "$i" -lt "${#H_KEY[@]}" ]; do
    k="${H_KEY[i]}" e="${H_EXT[i]}" c="${H_CMD[i]}"
    i=$((i + 1))
    label="$k: $e"
    manual="$label"
    if [ -n "$c" ]; then
      label="$label.$c"
      manual="$label → run it by hand: /${c//./-}"
    fi
    flagged=0
    if would_commit "$e" "$c"; then flagged=1; fi
    if [ "$skill" = feat ]; then
      case "$k" in
        before_specify | after_specify | before_plan | after_plan | before_tasks | after_tasks | before_analyze | after_analyze)
          # the specifier, planner and tasker can't run hooks
          [ "$kind" = rebase ] || emit "hook won't run" "$manual"
          continue
          ;;
        before_implement | after_implement) ;;
        *) continue ;;
      esac
    fi
    if [ "$flagged" = 1 ]; then
      emit 'hook would branch or commit' "$manual"
      # found: its line, so the hook runs if the user allows it; not found: ignored
      if [ "$kind" != rebase ] && hook_skill "$c"; then need_skill "$HS" || true; fi
    else
      allowed+=("$label")
      if [ "$kind" != rebase ]; then
        if ! hook_skill "$c"; then
          missing+=("$label (maps to no skill)")
        elif ! need_skill "$HS"; then
          missing+=("$label ($HS not found)")
        fi
      fi
    fi
  done
  if [ "${#allowed[@]}" -gt 0 ]; then
    emit 'hooks allowed' "$(join "${allowed[@]}")"
  else
    emit 'hooks allowed' none
  fi
  if [ "${#missing[@]}" -gt 0 ]; then
    stop "allowed hooks whose skill isn't installed: $(join "${missing[@]}"): install the skill, or disable the hook in .specify/extensions.yml (enabled: false on its entry)"
  fi
}

# --- slug ------------------------------------------------------------------------

# norm <text>: N = lowercase, every run of [^a-z0-9] a `-`, `-` trimmed at
# both ends
norm() {
  N="$(lower "$1")"
  N="${N//[^a-z0-9]/-}"
  while [[ $N == *--* ]]; do N="${N//--/-}"; done
  N="${N#-}"
  N="${N%-}"
}

# cut40 <slug>: N = the slug cut to 40 characters at a `-` (a single word
# longer than that is cut where it reaches 40)
cut40() {
  local t
  N="$1"
  [ "${#N}" -gt 40 ] || return 0
  t="${N:0:41}"
  if [[ $t == *- ]]; then
    N="${t%-}"
    return 0
  fi
  t="${N:0:40}"
  if [[ $t == *-* ]]; then N="${t%-*}"; else N="$t"; fi
}

# slug_base: B = the slug before the clash check (research R1, R13): issue
# `<N>-<first three title words>` (two when over 40; <N> alone when the title
# has no word), symptom the slug= words, another URL its last path segment;
# a symptom or URL base that normalises to nothing is `bug`
slug_base() {
  local w1 w2 w3 rest
  if [ "$kind" = issue ] && [ "$github" = yes ]; then
    norm "$ITITLE"
    if [ -z "$N" ]; then
      B="$IN"
      return 0
    fi
    w1="${N%%-*}" rest="${N#"$w1"}" rest="${rest#-}"
    w2="${rest%%-*}" rest="${rest#"$w2"}" rest="${rest#-}"
    w3="${rest%%-*}"
    B="$IN-$w1${w2:+-$w2}${w3:+-$w3}"
    if [ "${#B}" -gt 40 ]; then B="$IN-$w1${w2:+-$w2}"; fi
    cut40 "$B"
    B="$N"
    return 0
  fi
  if [ "$kind" = symptom ]; then norm "$words"; else norm "$ITITLE"; fi
  cut40 "$N"
  B="${N:-bug}"
}

# slug_taken <slug>: 0 when the bug dir is in origin/<default> or HEAD, the
# local branch fix-<slug> exists, or the remote list holds it
slug_taken() {
  local r
  git -C "$top" cat-file -e "refs/remotes/origin/$DEF:.specify/bugs/$1" 2>/dev/null && return 0
  git -C "$top" cat-file -e "HEAD:.specify/bugs/$1" 2>/dev/null && return 0
  git -C "$top" show-ref -q --verify "refs/heads/fix-$1" 2>/dev/null && return 0
  for r in ${REMOTE_FIX[@]+"${REMOTE_FIX[@]}"}; do
    [ "$r" != "refs/heads/fix-$1" ] || return 0
  done
  return 1
}

# step_slug: the first free slug of <base>, <base>-2, <base>-3, ... (the base
# trimmed so the whole stays within 40 characters). One ls-remote, whatever
# the clashes; the pattern is fix-*, as a trimmed candidate need not start
# with the whole base.
step_slug() {
  local l r i s b
  REMOTE_FIX=()
  slug_base
  if ! l="$(GIT_TERMINAL_PROMPT=0 git -C "$top" ls-remote --heads origin 'fix-*' 2>&1)"; then
    first_line "$l"
    die_error "git ls-remote origin failed: ${L:-git failed}"
  fi
  while IFS= read -r r; do
    [[ $r == *"${TAB}refs/heads/"* ]] || continue
    REMOTE_FIX+=("${r#*"$TAB"}")
  done <<<"$l"
  s="$B" i=1
  while slug_taken "$s"; do
    i=$((i + 1))
    b="${B:0:$((40 - 1 - ${#i}))}"
    while [[ $b == *- ]]; do b="${b%-}"; done
    s="$b-$i"
  done
  emit slug "$s"
}

# --- issue -----------------------------------------------------------------------

# gh_out <args>...: G = gh's output; a failure stops with gh's first line
gh_out() {
  mktmp
  if ! G="$(gh "$@" 2>"$tmp/gh-err")"; then
    first_line "$(cat "$tmp/gh-err")"
    [ -n "$L" ] || first_line "$G"
    stop "gh failed: ${L:-no output}"
  fi
}

# step_issue: title, author and the issue line of a /fix issue or symptom
step_issue() {
  local cur o r assoc title u
  if [ "$kind" = symptom ]; then
    emit title "$(first_words "$a" 10)"
    emit author user
    emit issue none
    return 0
  fi
  if [ "$github" = no ]; then
    u="${a%%[?#]*}"
    u="${u%/}"
    ITITLE="${u##*/}"
    emit github no
    emit title "$ITITLE"
    emit author unknown
    emit issue none
    return 0
  fi
  gh_out repo view --json nameWithOwner --jq .nameWithOwner
  trim "$G"
  cur="$T"
  if [ -n "$IO" ]; then
    o="$IO" r="$IR"
  elif [[ $cur =~ ^($RE_OWNER)/($RE_REPO)$ ]]; then
    o="${BASH_REMATCH[1]}" r="${BASH_REMATCH[2]}"
  else
    stop "gh names no repository for this checkout: $cur"
  fi
  gh_out api "repos/$o/$r/issues/$IN" --jq '[.author_association, .title] | @tsv'
  G="${G%$'\n'}"
  assoc="${G%%"$TAB"*}"
  if [[ $G == *"$TAB"* ]]; then title="${G#*"$TAB"}"; else title=""; fi
  ITITLE="$title"
  [[ $assoc =~ ^[A-Z_]+$ ]] || assoc=unknown
  if [ "$(lower "$o/$r")" != "$(lower "$cur")" ]; then assoc=unknown; fi
  emit github yes
  emit title "$title"
  emit author "$assoc"
  if [ -n "$IO" ]; then emit issue "$IO/$IR#$IN"; else emit issue "#$IN"; fi
}

# first_words <text> <n>: its first <n> whitespace-separated words
first_words() {
  local ws=() out="" i=0
  read -r -a ws <<<"$1" || true
  while [ "$i" -lt "${#ws[@]}" ] && [ "$i" -lt "$2" ]; do
    out="${out:+$out }${ws[i]}"
    i=$((i + 1))
  done
  printf '%s' "$out"
}

# --- worktree mode ---------------------------------------------------------------

worktree_mode() {
  local name onoff target cur err
  [ "$#" -eq 3 ] || die_usage
  name="$2" onoff="$3"
  if [ "$skill" = feat ]; then
    [[ $name =~ $RE_NAME ]] || die_usage "the short name must match [a-z0-9][a-z0-9-]*"
    target="$name"
  else
    [[ $name =~ $RE_NAME ]] && [ "${#name}" -le 40 ] ||
      die_usage "the slug must match [a-z0-9][a-z0-9-]* and be at most 40 characters"
    target="fix-$name"
  fi
  case "$onoff" in on | off) ;; *) die_usage "the last argument is on or off" ;; esac
  top="$(git rev-parse --show-toplevel 2>/dev/null)" || die_error "not a git repository"
  emit worktree "$top"
  if [ "$skill" = fix ] && { [ -e "$top/.specify/bugs/$name" ] || [ -L "$top/.specify/bugs/$name" ]; }; then
    stop "slug $name is taken (bug dir); run setup again"
  fi
  cur="$(git -C "$top" branch --show-current 2>/dev/null)" || cur=""
  if [ "$cur" != "$target" ]; then
    if ! err="$(git -C "$top" branch -m "$target" 2>&1)"; then
      first_line "$err"
      stop "can't rename the branch to $target: ${L:-git failed}"
    fi
  fi
  emit branch "$target"
  if [ "$onoff" = on ] && [ ! -e "$top/.logistics.yml" ]; then
    emit flag "- [!] tracker: .logistics.yml is not in the worktree; commit and push it (board moves skipped)"
  elif [ "$onoff" = on ] && ! has_tracker_key "$top/.logistics.yml"; then
    emit flag "- [!] tracker: .logistics.yml in the worktree has no tracker: key; commit and push it (board moves skipped)"
  fi
  flush
  exit 0
}

# --- main ------------------------------------------------------------------------

skill="${1:-}"
case "$skill" in feat | fix) ;; *) die_usage ;; esac
shift
if [ "${1:-}" = worktree ]; then worktree_mode "$@"; fi
[ "$#" -le 2 ] || die_usage
words=""
has_words=0
if [ "$#" -eq 2 ]; then
  case "$2" in
    slug=*) words="${2#slug=}" has_words=1 ;;
    *) die_usage ;;
  esac
fi
trim "${1:-}"
a="$T"
top="$(git rev-parse --show-toplevel 2>/dev/null)" || die_error "not a git repository"

kind="" github="" target="" DEF="" ITITLE=""
if [ -z "$a" ]; then
  kind=empty
elif [ "$a" = resume ]; then
  kind=resume
elif [[ $a =~ ^rebase([[:space:]]+([^[:space:]]+))?$ ]]; then
  kind=rebase target="${BASH_REMATCH[2]:-none}"
elif issue_ref "$a"; then
  kind=issue github=yes
elif [[ $a =~ ^https?://[^[:space:]]+$ ]]; then
  kind=issue github=no
elif [ "$skill" = feat ]; then
  n="${a#specs/briefs/}"
  n="${n%.md}"
  if [ -f "$a" ] || [[ $n =~ $RE_NAME ]]; then kind=brief; else kind=idea; fi
elif is_brief_for_fix "$a"; then
  kind=brief
else
  kind=symptom
fi

# the coordinator's guess of the kind is never load-bearing: /fix ignores
# slug= for a kind other than a symptom, and a symptom without it takes its
# first four words; /feat refuses it
if [ "$skill" = feat ] && [ "$has_words" = 1 ]; then
  die_usage "slug=<words> is only for /fix"
elif [ "$kind" = symptom ] && [ "$has_words" = 0 ]; then
  words="$(first_words "$a" 4)"
fi

emit kind "$kind"
[ -n "${CLAUDE_CODE_FORK_SUBAGENT:-}" ] || emit 'spawn note' 'to wait for each agent instead of running it in the background, add "env": {"CLAUDE_CODE_FORK_SUBAGENT": "0"} to <repo>/.claude/settings.local.json (docs/use/start/install.md section 4): one model call less per agent spawn in interactive sessions; "1" keeps background spawns and hides this note'
case "$skill:$kind" in
  *:empty)
    if [ "$skill" = feat ]; then
      emit usage '/feat <brief path or short name> | resume | rebase [PR]'
    else
      emit usage '/fix #N | <issue URL> | "<symptom>" | resume | rebase [PR]'
    fi
    flush
    exit 0
    ;;
  feat:issue)
    emit pointer "/brief $a"
    stop "/feat builds from a brief, not an issue: write the brief first"
    ;;
  feat:idea)
    emit pointer "/brief \"$a\""
    emit pointer "/fix \"$a\" (if it describes a bug)"
    stop "/feat builds from a brief, not an idea: write the brief first"
    ;;
  fix:brief)
    emit pointer "/feat $a"
    stop "a brief is built by /feat, not /fix"
    ;;
esac

case "$kind" in
  resume)
    step_install
    step_hooks
    ;;
  rebase)
    emit 'rebase target' "$target"
    step_install
    # `rebase` moves the PR whatever move: says
    move_note
    step_hooks
    ;;
  brief)
    brief_lookup "$a"
    brief_fields
    step_install
    step_board
    step_base
    step_gates
    step_humanize
    step_tdd
    step_secret_scan
    step_rewrites
    step_move
    step_hooks
    ;;
  issue | symptom)
    step_install
    step_board
    step_base
    step_gates
    step_humanize
    step_tdd
    step_secret_scan
    step_rewrites
    step_move
    step_hooks
    step_issue
    step_slug
    ;;
esac
flush

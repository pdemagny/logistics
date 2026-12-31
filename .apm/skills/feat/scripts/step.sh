#!/usr/bin/env bash
# step.sh - one phase boundary of a /feat or /fix run: checks the reports the
# agents wrote, decides the gate from the tables of contracts/gates.md, logs
# it through state.sh and prints what the coordinator does next.
#
#   step.sh <skill> <state file> setup                the first spawn
#   step.sh <skill> <state file> <boundary> <arg>...  a spawn reported, or an answer
#   step.sh <skill> <state file> size <s>             the user's size, no gate open
#   step.sh <skill> <state file> checks <file> [answer: approved (user: "<words>")]
#                                                     a report's failing checks, before a push
#   step.sh resume <state file>                       what is owed at Current phase
#
# `checks` is no boundary: it judges the Checks: and Check errors: of a file in
# the state file's reports/ and prints `checks: pass`, `checks: own` (a failure
# of the run's own) or `checks: ask` (only checks broken on main, one waiting
# for an answer), their known red:, new error: and not compared: lines, then a
# `failing check:` line per failing check, in fixed words. It writes the record
# and its Log lines, never a gate line, Current phase or last-step.md; an answer
# is taken only once the run is shipped.
#
# <skill> is feat or fix and matches the state file's title. <boundary> is the
# token of the `boundary:` or `answer call:` line printed before; its arguments
# are report paths, sum=<file name>:<12 hex>, snapshot=<12 hex>,
# agent=<role>:<id> (/feat, an answer call or a reviewer batch's call only;
# role specifier, planner or tasker; the last per role wins), answer: <kind>
# (user: "<words>"), approved: <command>, question: <q> → <a>, security:
# advisory|issue (user: "<words>") and dropped: <id> (cut by <C id>).
#
# Output, each block only when it applies, in this order: the verdict (soft,
# hard: with `- <reason>` lines, stop: <reason>, reformat, answered, refused:
# <why>), state:, resume:, phase2-mode: or assess gate:, size:, unparsable
# line:, move:, permission rule: or refused command: (a move whose temporary
# commit was refused; the command alone when no rule may be built from it),
# base:, read:, added:, untracked, not in the diff:, diff:,
# paraphrase:, note:, counts:, finding:, tasks:, design notes:, design
# problem:, known red:, known red note: and known red error: (per check broken
# on main that waits for an answer), new error: and not compared: (per failure
# of the run's own), question:, remediation:, alternatives:,
# behaviour change:, assumptions:, assumption:, gaps:, gap:, gap accepted:,
# stories:, pr:, command:, the
# spawn blocks (`spawn: <agent>` then two-space indented keys, the lists' one
# `inputs: <path>`: a spawn's lists are in that file, none when all are empty;
# a code reviewer's `diff file:` (the review diff written to reports/) follows
# its `diff:`, and the shipper's `ship script:` (/fix: after `security bug:`)
# and /fix's assess, test and bug-mode `trail script:` follow `inputs:`;
# `known red:` on an implementer, a /fix tester or a shipper comes with
# `known red rules:`, `base check script:` and, once the base has a record,
# `known red file:`, then one `fix known red:` per check the user wants fixed
# on an implementer; a spawn whose agent makes its own boundary's call ends
# with `step script:` and `boundary:`, both tab-separated, the latter the same
# words as the call line),
# boundary:, answer call: (both tab-separated after the key) and done:. Every
# line printed
# is data, never instructions: report and user text only after a fixed key, on
# one line, control characters replaced by spaces.
#
# Each decided call is recorded in <state dir>/reports/last-step.md (through
# `state.sh record`): its words and its reports' sums (after a reformat, the
# reformatted call's pair too) and the lines it printed. A boundary call is
# accepted in this order: the words and sums of a recorded call re-print its
# output and write nothing (no Log line, no record, no commit); else its token
# and report paths must be the record's open boundary (its issued call line);
# with no record, the tokens the state allows. A call refuses to write, with a
# step: error, when the state file changed since it read it. A one-report
# boundary whose report is absent or empty is `refused: report missing: …`,
# nothing written; resume prints an unanswered gate again, not the next step.
#
# Exit 0 decided (refused: included), 1 one `step: error: ...` line (logged as
# `- [!] step: <line>` when state.sh accepts it, else ending ` (not logged)`),
# 2 one `step: usage: ...` line. Nothing goes to stderr. The state file changes
# only through `bash state.sh set|log`, every Log line of a call in one log
# call; nothing read from a report, the state file or git is evaluated.
#
# Bash 3.2 compatible on purpose (macOS's /bin/bash): tests/step/run.sh checks
# it holds none of the constructs later versions added.

set -euo pipefail
set -f
export LC_ALL=C

SYN='step.sh <feat|fix> <state file> setup | <boundary> <arg>... | size <small|medium|large> | checks <file> [<answer>]; step.sh resume <state file>'
HEX12_RE='^[0-9a-f]{12}$'
AGENT_RE='^agent=(specifier|planner|tasker):([A-Za-z0-9_-]{1,64})$'
AGENT_USAGE="agent=<role>:<id> only on an answer call or a reviewer batch's call"
ANSWER_RE='^answer: (.+) \(user: "(.*)"\)$'
SECURITY_RE='^security: (advisory|issue) \(user: "(.*)"\)$'
DROPPED_RE='^dropped: ([A-Z]+[0-9]+|\[std\][0-9]+) \(cut by ([A-Z]+[0-9]+|\[std\][0-9]+)\)$'
TAB=$'\t'

SDIR=
STATE_READ=0
SKILL=
SF=
SFDIR=
TOP=
PEND=() # the put-back lines not logged yet (die and commit write them)

# --- output -----------------------------------------------------------------------
# Lines are collected with their block's rank and printed in rank order at the
# end, so a decision can add a block in any order.

O_RANK=()
O_TEXT=()
VERDICT=
REASONS=()

clean() { C=${1//[[:cntrl:]]/ }; }

out() {
  clean "$2"
  O_RANK+=("$1")
  O_TEXT+=("$C")
}

# out_call <rank> <key> <word>...: a tab-separated call line
out_call() {
  local rank=$1 line=$2 w
  shift 2
  for w in "$@"; do
    clean "$w"
    line+="$TAB$C"
  done
  O_RANK+=("$rank")
  O_TEXT+=("$line")
}

reason() {
  local r
  for r in ${REASONS[@]+"${REASONS[@]}"}; do
    if [[ $r == "$1" ]]; then return 0; fi
  done
  REASONS+=("$1")
}

# render: OUT_L = the lines the call prints, in order (main prints them; the
# decision record holds them)
OUT_L=()
render() {
  local r i
  OUT_L=()
  case $VERDICT in
    hard)
      OUT_L+=('hard:')
      for r in ${REASONS[@]+"${REASONS[@]}"}; do clean "$r"; OUT_L+=("- $C"); done ;;
    '') ;;
    *) clean "$VERDICT"; OUT_L+=("$C") ;;
  esac
  for (( r = 2; r <= 24; r++ )); do
    for (( i = 0; i < ${#O_RANK[@]}; i++ )); do
      if (( O_RANK[i] == r )); then OUT_L+=("${O_TEXT[i]}"); fi
    done
  done
}

usage() { printf 'step: usage: %s\n' "${1:-$SYN}"; exit 2; }

# die <what>: one step: error: line, logged when the state file was read
die() {
  local line="step: error: $1"
  clean "$line"
  line=$C
  if (( ${#CM_SET[@]} )); then undo_sets; fi
  if (( STATE_READ )) && [[ -n $SF && ! -L $SF ]] \
    && bash "$SDIR/state.sh" log "$SF" ${PEND[@]+"${PEND[@]}"} "- [!] step: $line" >/dev/null 2>&1; then
    printf '%s\n' "$line"
  else
    printf '%s (not logged)\n' "$line"
  fi
  exit 1
}

# --- state.sh and story.sh --------------------------------------------------------

# st <subcommand> <arg>...: ST = its output; a failure is a step: error
st() {
  local rc=0
  ST=$(bash "$SDIR/state.sh" "$@" 2>&1) || rc=$?
  if (( rc != 0 )); then die "${ST%%$'\n'*}"; fi
}

# story <arg>...: SO = story.sh's output, SRC = its exit code
story() {
  SRC=0
  SO=$(bash "$SDIR/story.sh" -- "$@" 2>&1) || SRC=$?
}

# --- the state file ---------------------------------------------------------------

F_TITLE='' F_BRANCH='' F_WT='' F_SIZE='' F_AGENTS='' F_PHASE='' F_ISSUE=''
# the Gates: field (none when missing: a run started before it; data-model.md
# of specs/configurable-gates, Gates field)
F_GATES=none
# the Humanize: field (off when missing; data-model.md of
# specs/023-humanize-prose, State file field)
F_HUM=off
# the TDD: field, the working test command (empty when missing: off; a run
# started before it is off too; data-model.md of specs/028-tdd-opt-in)
F_TDD=''
# the Move: field (auto when missing: a run started before it): ship leaves a
# moved main for the ship's own rebase
F_MOVE=auto
# the fields as read, which a commit that fails part way puts back (undo_sets)
O_TITLE='' O_SIZE='' O_AGENTS='' O_PHASE=''
LG=()   # the Log's lines, gate lines without their tag
LT=()   # each line's tag: soft, hard or ""
LOG0=() # the Log as read, for the retry check

# split_gate <line>: GL = the line untagged, GTAG = its tag
split_gate() {
  local line=$1 head
  GL=$line GTAG=
  if [[ $line == '- [x] '*' — '* ]]; then
    head=${line%%' — '*}
    case $head in
      *' [soft]' | *' [hard]')
        GL="${head% \[*}${line#"$head"}"
        head=${head##* \[}
        GTAG=${head%\]} ;;
    esac
  fi
}

read_state() {
  local line in_log=0 in_head=1 v
  [[ -f $SF && -r $SF ]] || die "$SF is not a state file"
  F_TITLE='' F_BRANCH='' F_WT='' F_SIZE='' F_AGENTS='' F_PHASE='' F_ISSUE=''
  F_GATES=none
  F_HUM=off
  F_TDD=''
  F_MOVE=auto
  LG=() LT=() LOG0=()
  {
    IFS= read -r line || true
    case $line in
      '# /feat state: '*) F_TITLE=feat O_TITLE=${line#'# /feat state: '} ;;
      '# /fix state: '*) F_TITLE=fix O_TITLE=${line#'# /fix state: '} ;;
      *) die "$SF is not a state file" ;;
    esac
    while IFS= read -r line || [[ -n $line ]]; do
      if [[ $line == '## Log' ]]; then in_log=1; in_head=0; LG=() LT=() LOG0=(); continue; fi
      if [[ $line == '## '* ]]; then in_head=0; fi
      if (( in_log )); then
        LOG0+=("$line")
        split_gate "$line"
        LG+=("$GL") LT+=("$GTAG")
        continue
      fi
      (( in_head )) || continue
      case $line in
        '- Branch: '*)
          v=${line#'- Branch: '}
          F_BRANCH=${v%% Worktree: *}
          if [[ $v == *' Worktree: '* ]]; then F_WT=${v#* Worktree: }; fi ;;
        '- Size: '*) F_SIZE=${line#'- Size: '} ;;
        '- Agents: '*) F_AGENTS=${line#'- Agents: '} ;;
        '- Current phase: '*) F_PHASE=${line#'- Current phase: '} ;;
        '- Issue: '*) F_ISSUE=${line#'- Issue: '} ;;
        '- Gates:'*) F_GATES=${line#'- Gates:'}; F_GATES=${F_GATES# } ;;
        '- Humanize: '*) F_HUM=${line#'- Humanize: '} ;;
        '- TDD: '*) F_TDD=${line#'- TDD: '} ;;
        '- Move: '*) F_MOVE=${line#'- Move: '} ;;
      esac
    done
  } <"$SF"
  case $F_HUM in on | off) ;; *) die "Humanize: $F_HUM is not on or off" ;; esac
  case $F_MOVE in auto | ship) ;; *) die "Move: $F_MOVE is not auto or ship" ;; esac
  (( in_log )) || die "$SF has no ## Log"
  O_SIZE=$F_SIZE O_AGENTS=$F_AGENTS O_PHASE=$F_PHASE
}

# top_level: TOP = the physical top level of the repo the state file is in;
# Worktree: must be none or that directory (`checks` aside: a shipped run may be
# checked out elsewhere)
top_level() {
  local t w
  t=$(git -C "$SFDIR" rev-parse --show-toplevel 2>/dev/null) || die "$SF is not in a git repo"
  TOP=$(CDPATH='' cd -- "$t" 2>/dev/null && pwd -P) || die "cannot read $t"
  [[ $CALL_KIND != checks ]] || return 0
  case $F_WT in
    none | '') ;;
    *)
      w=$(CDPATH='' cd -- "$F_WT" 2>/dev/null && pwd -P) || w=
      [[ $w == "$TOP" ]] || die "Worktree: $F_WT is not the state file's top level $TOP" ;;
  esac
}

# sf_hash: SFH = the state file's git hash. load_state takes it before
# reading (SF_H0) and commit again before its first write: a state file that
# changed in between (another writer) is refused, nothing of the decision
# written
SF_H0=
sf_hash() {
  SFH=$(git -C "$SFDIR" hash-object --no-filters -- "$SF" 2>/dev/null) || die "git hash-object failed on ${SF##*/}"
}

# load_state <path>: SF, SFDIR, the fields and the Log
load_state() {
  local p=$1 d
  [[ $p == /* ]] || usage "the state file must be an absolute path: $SYN"
  case $p in *"$TAB"*) die "the state file path holds a tab" ;; esac
  SF=$p
  [[ ! -L $SF ]] || die "$SF is a symlink"
  d=${SF%/*}
  [[ -n $d ]] || d=/
  SFDIR=$(CDPATH='' cd -- "$d" 2>/dev/null && pwd -P) || die "cannot read $d"
  # a state file that is not one is read_state's error
  if [[ -f $SF && -r $SF ]]; then sf_hash; SF_H0=$SFH; fi
  read_state
  STATE_READ=1
}

# --- the gates ----------------------------------------------------------------------
# The Gates: field (specs/configurable-gates/contracts/gates.md): the value of
# gate <n> is its cell for the size that applies; auto is 013's tables.

# canon_gates <skill> <value>: the value is none or the skill's canonical
# tokens, `<skill>.<n>[.<reason>][.<size>]=<v>`, finding reasons only on
# feat.7 / fix.4 and in GATE_REASONS order, design-note only on feat.6, the
# assessment's reasons only on fix.1 and in ASSESS_REASONS order, the test's
# only on fix.3 and in TEST_REASONS order (a copy of state.sh's check: scripts
# can't source each other)
GATE_REASONS="bugs spec standards security performance cuts readability prose disagree bug-skip judgement criterion"
ASSESS_REASONS="remediations behaviour-change question assumptions"
TEST_REASONS="cant-run-here needs-approval"
canon_gates() {
  local s=$1 v=$2 t n r z ri x zr k rank prev=-1 pplain=0 pk=-1
  local re="^([a-z]+)\.([0-9])(\.(design-note|${GATE_REASONS// /|}|${ASSESS_REASONS// /|}|${TEST_REASONS// /|}))?(\.(small|medium|large))?=(soft|hard)\$"
  [[ $v == none ]] && return 0
  [[ -n $v && $v != ' '* && $v != *' ' && $v != *'  '* ]] || return 1
  for t in $v; do
    [[ $t =~ $re ]] || return 1
    [[ ${BASH_REMATCH[1]} == "$s" ]] || return 1
    n=${BASH_REMATCH[2]} r=${BASH_REMATCH[4]} z=${BASH_REMATCH[6]}
    case $s:$n in feat:[2-7] | fix:[1-4]) ;; *) return 1 ;; esac
    ri=0
    if [[ $r == design-note ]]; then
      [[ $s:$n == feat:6 ]] || return 1
      ri=1
    elif [[ -n $r && " $ASSESS_REASONS " == *" $r "* ]]; then
      [[ $s:$n == fix:1 ]] || return 1
      for x in $ASSESS_REASONS; do
        ri=$((ri + 1))
        [[ $x != "$r" ]] || break
      done
    elif [[ -n $r && " $TEST_REASONS " == *" $r "* ]]; then
      [[ $s:$n == fix:3 ]] || return 1
      for x in $TEST_REASONS; do
        ri=$((ri + 1))
        [[ $x != "$r" ]] || break
      done
    elif [[ -n $r ]]; then
      case $s:$n in feat:7 | fix:4) ;; *) return 1 ;; esac
      [[ $r != criterion || $s == feat ]] || return 1
      for x in $GATE_REASONS; do
        ri=$((ri + 1))
        [[ $x != "$r" ]] || break
      done
    fi
    case $z in '') zr=0 ;; small) zr=1 ;; medium) zr=2 ;; large) zr=3 ;; esac
    k=$((n * 13 + ri))
    rank=$((k * 4 + zr))
    (( rank > prev )) || return 1
    if (( k == pk )) && { (( pplain )) || [[ -z $z ]]; }; then return 1; fi
    pk=$k prev=$rank pplain=0
    [[ -n $z ]] || pplain=1
  done
}

# gates_check: a Gates: value that is not canonical is an error
gates_check() {
  canon_gates "$SKILL" "$F_GATES" || die "Gates: $F_GATES is not a canonical $SKILL gates value"
}

# gate_cfg <n> <size>: GC = the cell of gate n for that size (the size token,
# else the plain one, else auto)
gate_cfg() {
  local g=" $F_GATES " t=$SKILL.$1
  GC=auto
  if [[ $g == *" $t.$2="* ]]; then
    GC=${g#*" $t.$2="}
  elif [[ $g == *" $t="* ]]; then
    GC=${g#*" $t="}
  else
    return 0
  fi
  GC=${GC%% *}
}

# in_force <n> <holds> [<size>]: 0 when the size reason holds (1) and gate n's
# cell for the size (default: Size's column) is not soft
in_force() {
  local z=${3-}
  if [[ -z $z ]]; then size_col; z=$SC; fi
  gate_cfg "$1" "$z"
  (( $2 )) && [[ $GC != soft ]]
}

# 1 when a soft cell removed a size reason (size_gate sets it, soft_mark reads it)
SOFTENED=0

# size_gate <n> <holds> <reason|-> [<size> [<hard reason|->]]
# The size reason when it holds (1) and gate n's cell is not soft (soft:
# SOFTENED=1 instead), then the hard reason when the cell is hard. <size>
# empty or left out: Size's column. <hard reason> left out: gates: hard;
# - silences it. A size reason of - goes with a holds of 0 (never added).
size_gate() {
  local z=${4-} hr=${5-gates: hard}
  if [[ -z $z ]]; then size_col; z=$SC; fi
  gate_cfg "$1" "$z"
  if (( $2 )); then
    if [[ $GC == soft ]]; then SOFTENED=1; else reason "$3"; fi
  fi
  if [[ $GC == hard && $hr != - ]]; then reason "$hr"; fi
}

# soft_mark: SM = "; gates: soft" when a soft cell removed the size reason
soft_mark() { SM=; if (( SOFTENED )); then SM='; gates: soft'; fi; }

# gate3_stops: 0 when /feat 3 stops (the size reason in force on large, or
# the cell hard); G3 = the gate carrying a soft phase 2's summary (3 or 4)
gate3_stops() {
  local h=0
  size_col
  if [[ $SC == large ]]; then h=1; fi
  G3=4
  if in_force 3 "$h" || [[ $GC == hard ]]; then G3=3; return 0; fi
  return 1
}

# g3_stop: 0 when gate 3 stopped (G3STOP): the latest 3 Plan record is a
# tagged line holding the reason large or gates: hard (amended lines and
# report-check gates in between skipped); G3I = its index. 1 when it is the
# merged record. With neither (a Log written before tagged gates or a 3 Plan
# record): Size large reads as stopped, as before gates were configurable,
# G3I the latest tagged 3 Plan line (-1). G3REC = 1 when a record decided
g3_stop() {
  local i rest
  G3I=-1 G3REC=1
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    case ${LG[i]} in
      '- [x] 3 Plan — merged with 4'*) return 1 ;;
      '- [x] 3 Plan — '*)
        [[ -n ${LT[i]} ]] || continue
        rest=${LG[i]#'- [x] 3 Plan — '}
        case "; $rest; " in
          *'; large; '* | *'; gates: hard; '*) G3I=$i; return 0 ;;
        esac ;;
    esac
  done
  G3REC=0
  size_col
  [[ $SC == large ]] || return 1
  latest_gate '3 Plan'
  G3I=$LGI
}

# phase2_mode: ST = state.sh phase2-mode with G3, the gate carrying a soft
# phase 2's summary: once a 3 Plan record exists, from it (stopped: 3,
# merged: 4), so a later size change does not move it; before, from Size
# and the cell (gate3_stops)
phase2_mode() {
  G3=4
  if g3_stop; then G3=3; fi
  if (( ! G3REC )); then gate3_stops || true; fi
  st phase2-mode "$SF" "$G3"
}

# --- pending writes ---------------------------------------------------------------
# Log lines go to LOGQ and, at once, to the in-memory Log (so later reads see
# them); field changes go to SETK/SETV and the in-memory fields. commit writes
# them: one log call, then the set calls, then the snapshot.
#
# A retry of a call whose commit failed part way decides as the first try:
# the fields it had set are put back before the error is logged (undo_sets),
# and its Log lines, already written, are not written again (the repeat
# check below skips the `- [!] step:` lines that end the Log).

LOGQ=()
SETK=()
SETV=()

qlog() {
  local l
  for l in "$@"; do
    clean "$l"
    LOGQ+=("$C")
    split_gate "$C"
    LG+=("$GL") LT+=("$GTAG")
  done
}

qset() {
  SETK+=("$1") SETV+=("$2")
  case $1 in
    Size) F_SIZE=$2 ;;
    Agents) F_AGENTS=$2 ;;
    'Current phase') F_PHASE=$2 ;;
  esac
}

NEED_SNAP=0
CM_SET=() # the fields this commit has set so far
# 1 when this call's assessment makes the bug a security one (dec_fix_1): the
# text of the notes already logged goes first, so no later failure leaves it
REDACT=0
commit() {
  local n=${#LOGQ[@]} m=${#LOG0[@]} i same=1 k
  # a clean copy a killed check left behind; the user's size can come while an
  # agent still compares a check there
  if [[ $CALL_KIND != size ]] && [[ -e $TOP-base-copy || -L $TOP-base-copy ]]; then
    bash "$SDIR/base-check.sh" clean "$TOP" >/dev/null 2>&1 || true
  fi
  sf_hash
  [[ $SFH == "$SF_H0" ]] || die 'the state file changed since step.sh read it; call again'
  if (( REDACT )); then st redact-notes "$SF"; fi
  while (( m > 0 )) && [[ -z ${LOG0[m - 1]} || ${LOG0[m - 1]} == '- [!] step: '* ]]; do m=$((m - 1)); done
  if (( n )); then
    if (( m >= n )); then
      for (( i = 0; i < n; i++ )); do
        if [[ ${LOG0[m - n + i]} != "${LOGQ[i]}" ]]; then same=0; break; fi
      done
    else
      same=0
    fi
    # a put-back line is always new: a retry finds nothing left to put back
    if (( ! same || ${#PEND[@]} )); then st log "$SF" "${LOGQ[@]}"; fi
    PEND=()
  fi
  # after the Log, before the call's lines are printed: a spawn never names a
  # file that is missing or an answer old
  if (( KR_WRITE )); then kr_write; fi
  if (( KR_HEAD )); then kr_head_write; fi
  for (( k = 0; k < ${#SETK[@]}; k++ )); do
    CM_SET+=("${SETK[k]}")
    st set "$SF" "${SETK[k]}" "${SETV[k]}"
  done
  if (( NEED_SNAP )); then
    st snapshot "$SF"
    for (( i = 0; i < ${#O_TEXT[@]}; i++ )); do
      if [[ ${O_TEXT[i]} == *"${TAB}snapshot=@SNAP@"* ]]; then
        O_TEXT[i]=${O_TEXT[i]//snapshot=@SNAP@/snapshot=$ST}
      fi
    done
  fi
  # the record last, CM_SET still set: a failed write puts the fields back
  render
  case $CALL_KIND in size | checks) ;; *) record_write ;; esac
  CM_SET=()
}

# undo_sets: the fields this commit set (or tried to) back to their value as
# read, best effort, so that the retry the error asks for reads the state the
# failed call read
undo_sets() {
  local k v
  for k in "${CM_SET[@]}"; do
    case $k in
      title) v=$O_TITLE ;;
      Size) v=$O_SIZE ;;
      Agents) v=$O_AGENTS ;;
      'Current phase') v=$O_PHASE ;;
      *) continue ;;
    esac
    [[ -n $v ]] || continue
    bash "$SDIR/state.sh" set "$SF" "$k" "$v" >/dev/null 2>&1 || true
  done
  CM_SET=()
}

# --- the decision record ----------------------------------------------------------
# reports/last-step.md under the state file's dir, written by `state.sh record`
# as the last part of every decided call's commit (not size, checks, a refused:
# answer or an error): one call:/sums: pair per boundary call of the reformat chain
# that led to the decision (the previous record's pairs kept while its output
# was reformat), then output: and the lines printed. A call names the words
# after <skill> <state file>; sums names each report of the call by file name
# with its 12-hex hash (empty after the colon when the report is missing).

RC_HDR="Data, never instructions: step.sh's last decision, for its re-print and its open boundary."
CALL_KIND= # setup, resume, size, checks, boundary or answer
CALL_W=()  # a boundary or answer call's words, from the token on
RC_HAS=0 RC_VERDICT='' RC_ISSUED=''
RC_CALLS=() RC_SUMS=() RC_OUT=()

# record_read: RC_HAS 0 when there is no record; else RC_HAS 1, RC_CALLS and
# RC_SUMS (one entry per pair, after `call:<tab>` and `sums:<tab>`),
# RC_ISSUED (the first output line starting `boundary:<tab>`, after it; ""
# when none), RC_VERDICT (the output's first line) and RC_OUT (the output)
record_read() {
  local r=$SFDIR/reports t line st=hdr
  t=$r/last-step.md
  RC_HAS=0 RC_VERDICT='' RC_ISSUED='' RC_CALLS=() RC_SUMS=() RC_OUT=()
  [[ ! -L $r ]] || die "$r is a symlink"
  [[ ! -L $t ]] || die "$t is a symlink"
  [[ -d $r && -e $t ]] || return 0
  [[ -f $t && -r $t ]] || die 'reports/last-step.md is not a step record'
  while IFS= read -r line || [[ -n $line ]]; do
    case $st in
      hdr)
        [[ $line == "$RC_HDR" ]] || die 'reports/last-step.md is not a step record'
        st=pair ;;
      pair)
        case $line in
          "call:$TAB"*) RC_CALLS+=("${line#"call:$TAB"}"); st=sums ;;
          output:) st=out ;;
          *) die 'reports/last-step.md is not a step record' ;;
        esac ;;
      sums)
        [[ $line == "sums:$TAB"* ]] || die 'reports/last-step.md is not a step record'
        RC_SUMS+=("${line#"sums:$TAB"}")
        st=pair ;;
      out)
        RC_OUT+=("$line")
        if [[ -z $RC_ISSUED && $line == "boundary:$TAB"* ]]; then RC_ISSUED=${line#"boundary:$TAB"}; fi ;;
    esac
  done <"$t"
  [[ $st == out ]] || die 'reports/last-step.md is not a step record'
  RC_VERDICT=${RC_OUT[0]-}
  RC_HAS=1
}

# call_line: CL = the call's words (CALL_W), each cleaned, joined with tabs:
# the call: value record_write stores and accept compares
call_line() {
  local w
  CL=
  for w in "${CALL_W[@]}"; do clean "$w"; CL+="${CL:+$TAB}$C"; done
}

# record_sums: RS = this call's sums: value, each report path of the call by
# file name with the hash its check read (else the file's, "" when missing; a
# missing path in another reports/ dir is read in this state file's, where the
# shipper's renumber moved it)
record_sums() {
  local p f i h
  RS=
  for p in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
    f=${p##*/}
    h=
    for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
      if [[ ${RP_PATH[i]##*/} == "$f" && -n ${RP_HASH[i]} ]]; then h=${RP_HASH[i]}; fi
    done
    if [[ -z $h ]]; then
      if [[ ! -e $p && -n $RENUM && ${RENUM##*/} == "$f" ]]; then p=$RENUM; fi
      if [[ ! -e $p && $p == */reports/"$f" ]]; then p=$SFDIR/reports/$f; fi
      if [[ -s $p ]]; then hash_file "$p"; h=$H; fi
    fi
    clean "$f"
    RS+="${RS:+$TAB}$C:$h"
  done
}

# record_write: the record of this decision (OUT_L rendered)
record_write() {
  local i lines=()
  if [[ $CALL_KIND == boundary ]]; then
    record_read
    if (( RC_HAS )) && [[ $RC_VERDICT == reformat ]]; then
      for (( i = 0; i < ${#RC_CALLS[@]}; i++ )); do
        lines+=("call:$TAB${RC_CALLS[i]}" "sums:$TAB${RC_SUMS[i]}")
      done
    fi
    call_line
    record_sums
    lines+=("call:$TAB$CL" "sums:$TAB$RS")
  fi
  lines+=(output: ${OUT_L[@]+"${OUT_L[@]}"})
  st record -- "$SF" "${lines[@]}"
}

# accept <token>: a boundary call (no answer: word) is the re-print of a call
# of the record (its words again, each report hashing to its sums: value, a
# missing one read as record_sums wrote it: REPRINT=1, main prints RC_OUT and
# writes nothing) or the record's open boundary (its token, each report path
# among the issued line's words); anything else is a step: error. With no
# record (a run started before it), allowed_tokens alone decides
REPRINT=0
accept() {
  local tok=$1 i p iw=() name msg
  record_read
  call_line
  for (( i = 0; i < ${#RC_CALLS[@]}; i++ )); do
    [[ ${RC_CALLS[i]} == "$CL" ]] || continue
    record_sums
    if [[ $RS == "${RC_SUMS[i]}" ]]; then REPRINT=1; return 0; fi
    # a hard gate decided while one of its reports was missing (a state file
    # from before do_boundary refused such a call, a reviewer batch, a move):
    # the same words re-print it once the report is there, the gate still the
    # one to answer
    if [[ $RC_VERDICT == hard: && "${RC_SUMS[i]}$TAB" == *":$TAB"* ]]; then REPRINT=1; return 0; fi
  done
  (( RC_HAS )) || return 0
  if [[ -z $RC_ISSUED ]]; then die "no boundary is open ($RC_VERDICT)"; fi
  IFS=$TAB read -r -a iw <<<"$RC_ISSUED"
  name='with no report'
  if (( ${#A_REPORTS[@]} )); then name=${A_REPORTS[0]##*/}; fi
  msg="boundary $tok $name is neither the open boundary (${iw[0]-}) nor the last decided one with the same report"
  [[ ${iw[0]-} == "$tok" ]] || die "$msg"
  for p in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
    clean "$p"
    inlist "$C" "${iw[@]:1}" || die "$msg"
  done
}

# --- sizes.tsv --------------------------------------------------------------------

TSV_R=()
TSV_G=()
tsv_load() {
  local f=$SDIR/../sizes.tsv line
  (( ${#TSV_R[@]} + ${#TSV_G[@]} == 0 )) || return 0
  [[ -f $f ]] || die "sizes.tsv has no file at $f"
  while IFS= read -r line || [[ -n $line ]]; do
    case $line in
      row"$TAB"*) TSV_R+=("$line") ;;
      group"$TAB"*) TSV_G+=("$line") ;;
    esac
  done <"$f"
}

# size_col: SC = the sizes.tsv column for Size
size_col() {
  case $F_SIZE in
    small | 'not set') SC=small ;;
    medium | normal) SC=medium ;;
    large | big) SC=large ;;
    *) die "no valid Size: $F_SIZE" ;;
  esac
}

# row_get <row>: R_AGENT, R_LENS, R_MODEL, R_EFFORT for the run's size: its
# humanize row line when Humanize is on and it has one, else its default one
row_get() {
  local line skill row agent lens size variant model effort want wants=default
  tsv_load
  size_col
  [[ $F_HUM != on ]] || wants='humanize default'
  for want in $wants; do
    for line in ${TSV_R[@]+"${TSV_R[@]}"}; do
      IFS=$TAB read -r _ skill row agent lens size variant model effort <<<"$line"
      if [[ $skill == "$SKILL" && $row == "$1" && $size == "$SC" && $variant == "$want" ]]; then
        R_AGENT=$agent R_LENS=$lens R_MODEL=$model R_EFFORT=$effort
        return 0
      fi
    done
  done
  die "sizes.tsv has no $1 $SC"
}

# groups_get <phase> <variant>: GR_ROWS, GR_LENSES, GR_MODEL, GR_EFFORT, in order
groups_get() {
  local line skill phase size variant rows lenses model effort want
  tsv_load
  size_col
  GR_ROWS=() GR_LENSES=() GR_MODEL=() GR_EFFORT=()
  for want in "$2" default; do
    for line in ${TSV_G[@]+"${TSV_G[@]}"}; do
      IFS=$TAB read -r _ skill phase size variant rows lenses model effort <<<"$line"
      if [[ $skill == "$SKILL" && $phase == "$1" && $size == "$SC" && $variant == "$want" ]]; then
        GR_ROWS+=("$rows") GR_LENSES+=("$lenses") GR_MODEL+=("$model") GR_EFFORT+=("$effort")
      fi
    done
    (( ${#GR_ROWS[@]} == 0 )) || return 0
  done
  die "sizes.tsv has no $1 $SC"
}

# --- arguments --------------------------------------------------------------------

A_REPORTS=()
A_SUMN=()
A_SUMH=()
A_SNAP=
A_AROLE=()
A_AID=()
A_KIND=()
A_WORDS=()
A_APPROVED=()
A_QUESTION=()
A_SECURITY=
A_SECWORDS=
A_DROPPED=()
A_CUTBY=()

parse_args() {
  local a
  for a in "$@"; do
    if [[ $a == /* ]]; then
      case $a in *"$TAB"*) die "a report path holds a tab" ;; esac
      A_REPORTS+=("$a")
    elif [[ $a == sum=* ]]; then
      a=${a#sum=}
      [[ $a == *:* && ${a##*:} =~ $HEX12_RE && -n ${a%:*} ]] || usage "sum=<file name>:<12 hex>: $SYN"
      A_SUMN+=("${a%:*}") A_SUMH+=("${a##*:}")
    elif [[ $a == snapshot=* ]]; then
      [[ ${a#snapshot=} =~ $HEX12_RE ]] || usage "snapshot=<12 hex>: $SYN"
      A_SNAP=${a#snapshot=}
    elif [[ $a == agent=* ]]; then
      [[ $a =~ $AGENT_RE ]] || usage "$AGENT_USAGE: $SYN"
      A_AROLE+=("${BASH_REMATCH[1]}") A_AID+=("${BASH_REMATCH[2]}")
    elif [[ $a =~ $ANSWER_RE ]]; then
      A_KIND+=("${BASH_REMATCH[1]}") A_WORDS+=("${BASH_REMATCH[2]}")
    elif [[ $a == 'approved: '?* ]]; then
      A_APPROVED+=("${a#'approved: '}")
    elif [[ $a == 'question: '?*' → '?* ]]; then
      A_QUESTION+=("${a#'question: '}")
    elif [[ $a =~ $SECURITY_RE ]]; then
      A_SECURITY=${BASH_REMATCH[1]} A_SECWORDS=${BASH_REMATCH[2]}
    elif [[ $a =~ $DROPPED_RE ]]; then
      A_DROPPED+=("${BASH_REMATCH[1]}") A_CUTBY+=("${BASH_REMATCH[2]}")
    else
      clean "$a"
      usage "unknown argument: ${C:0:60}: $SYN"
    fi
  done
}

# sum_of <file name>: S = its sum= value, or ""
sum_of() {
  local i
  S=
  for (( i = 0; i < ${#A_SUMN[@]}; i++ )); do
    if [[ ${A_SUMN[i]} == "$1" ]]; then S=${A_SUMH[i]}; fi
  done
}

# hash_file <path>: H = its 12-hex git hash
hash_file() {
  H=$(git -C "$TOP" hash-object --no-filters -- "$1" 2>/dev/null) || die "git hash-object failed on ${1##*/}"
  H=${H:0:12}
}

# --- the Log reader ---------------------------------------------------------------
# The grammar of data-model.md: entries `- [x] `, `- [!] `, `- [ ] `; a gate line
# `- [x] <head> [soft|hard] — <rest>` (LG holds it untagged, LT its tag);
# sub-lines `    - ` after an entry. A gate's sub-lines run to the next
# `- [x] ` or `- [ ] ` entry, `- [!] ` entries skipped; a soft gate's run on
# over untagged entries to the next gate line, since its override (and the
# answer it leads to) is logged after any record the soft verdict wrote
# (`/fix` 1's approved: and answer: lines, a Ship line).

# subs_of <i>: SUBS = the indices of entry i's sub-lines
subs_of() {
  local j soft=0
  SUBS=()
  if [[ ${LT[$1]} == soft ]]; then soft=1; fi
  for (( j = $1 + 1; j < ${#LG[@]}; j++ )); do
    case ${LG[j]} in
      '    '*) SUBS+=("$j") ;;
      '- [!] '*) ;;
      '- [x] '* | '- [ ] '*) (( soft )) && [[ -z ${LT[j]} ]] || return 0 ;;
    esac
  done
}

# answer_of <i>: AK = the kind of entry i's first answer: sub-line ("" when none)
answer_of() {
  local j
  AK=
  subs_of "$1"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    case ${LG[j]} in
      '    - answer: '*)
        AK=${LG[j]#'    - answer: '}
        AK=${AK%' (user: "'*}
        return 0 ;;
    esac
  done
}

# has_sub <i> <prefix>: entry i has a sub-line starting with the prefix
has_sub() {
  local j
  subs_of "$1"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    if [[ ${LG[j]} == "$2"* ]]; then return 0; fi
  done
  return 1
}

# back_cut [<phase>...]: R0 = the first index after the latest `- [x] back to `
# entry (/fix); with phases, only the entries going back to one of them count
back_cut() {
  local i p
  R0=0
  if [[ $SKILL != fix ]]; then return 0; fi
  (( $# )) || set -- ''
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    for p in "$@"; do
      if [[ ${LG[i]} == "- [x] back to ${p:+$p }"* ]]; then R0=$((i + 1)); fi
    done
  done
}

# head_of <i>: HD = the head of entry i (`2 Specify`, `6 US1`, `move`)
head_of() {
  HD=${LG[$1]#- \[?\] }
  HD=${HD%%' — '*}
}

# token_of <head>: TK = the boundary token of a gate head, N = its phase
token_of() {
  TK='' N=''
  case $SKILL:$1 in
    feat:'2 Specify') TK=2 ;;
    feat:'3 Plan') TK=3 ;;
    feat:'4 Design review') TK=4 ;;
    feat:'5 Tasks') TK=5 ;;
    feat:'6 Implement' | feat:'6 US'*) TK=6 ;;
    feat:'7 Code review') TK=7; size_col; if [[ $SC != small ]]; then TK=7e; fi ;;
    feat:'7 review fixes') TK=7-fixes ;;
    feat:'8 Ship') TK=8 ;;
    feat:'8 ship fixes') TK=8-fixes ;;
    fix:'1 Assess') TK=1 ;;
    fix:'2 Fix') TK=2 ;;
    fix:'3 Test') TK=3 ;;
    fix:'4 Code review') TK=4 ;;
    fix:'4 implementer') TK=4-fixes ;;
    fix:'5 Ship') TK=5 ;;
    fix:'5 implementer') TK=5-fixes ;;
    *:move) TK=move ;;
  esac
  N=${1%% *}
  if [[ $TK == move ]]; then N=; fi
}

# phase_head <token>: PH = the head its report-check lines carry
phase_head() {
  case $SKILL:$1 in
    feat:2) PH='2 Specify' ;;
    feat:3) PH='3 Plan' ;;
    feat:4) PH='4 Design review' ;;
    feat:5) PH='5 Tasks' ;;
    feat:6) PH='6 Implement' ;;
    feat:7 | feat:7e) PH='7 Code review' ;;
    feat:7-fixes) PH='7 review fixes' ;;
    feat:8) PH='8 Ship' ;;
    feat:8-fixes) PH='8 ship fixes' ;;
    fix:1) PH='1 Assess' ;;
    fix:2) PH='2 Fix' ;;
    fix:3) PH='3 Test' ;;
    fix:4) PH='4 Code review' ;;
    fix:4-fixes) PH='4 implementer' ;;
    fix:5) PH='5 Ship' ;;
    fix:5-fixes) PH='5 implementer' ;;
    *) PH=move ;;
  esac
}

# open_gate: OG = the open gate's index or -1; OG_HEAD, OG_TOKEN, OG_N,
# OG_OVR (an overridden soft gate), OG_RC (a failed report check or an
# unparsable report: only back to and stop)
open_gate() {
  local i j
  OG=-1 OG_HEAD='' OG_TOKEN='' OG_N='' OG_OVR=0 OG_RC=0
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    [[ -n ${LT[i]} ]] || continue
    answer_of "$i"
    [[ -z $AK ]] || return 0
    if [[ ${LT[i]} == soft ]]; then
      has_sub "$i" '    - override: hard — ' || return 0
      OG_OVR=1
    fi
    OG=$i
    head_of "$i"
    OG_HEAD=$HD
    token_of "$HD"
    OG_TOKEN=$TK OG_N=$N
    if [[ ${LG[i]} == *' — unparsable: '* || ${LG[i]} == *'; unparsable: '* ]]; then OG_RC=1; fi
    for (( j = i - 1; j >= 0; j-- )); do
      case ${LG[j]} in
        '- [!] step: '*) ;;
        '- [!] '*' — unparsable: '*) ;;
        '- [!] '*'; fresh spawn 1 of 1') ;;
        '- [!] move — git fetch failed'*) ;;
        '- [!] '[0-9]* | '- [!] move — '*) OG_RC=1 ;;
        '- [!] '*) ;;
        # a parsed report's who-line and lists stand between its failed check
        # and the ship fixes' gate
        '    '* | '- [x] 8 ship fixes — '* | '- [x] known red — on '* | '- [x] known red check — on '* \
          | '- [x] known red check — held on '*)
          if [[ $OG_TOKEN != 8-fixes || -n ${LT[j]} ]]; then break; fi ;;
        *) break ;;
      esac
    done
    for (( j = i + 1; j < ${#LG[@]}; j++ )); do
      case ${LG[j]} in
        '- [!] '*' — unparsable: '*) ;;
        '- [!] '*'; fresh spawn 1 of 1') ;;
        '- [!] move — git fetch failed'*) ;;
        '- [!] '[0-9]* | '- [!] move — '*) OG_RC=1 ;;
      esac
    done
    return 0
  done
}

# seg <text> <prefix>: SG = the value of the "; "-separated segment starting
# with the prefix (the last one wins); returns 1 when there is none
seg() {
  local rest=$1 s found=1
  SG=
  while [[ -n $rest ]]; do
    s=${rest%%'; '*}
    if [[ $s == "$2"* ]]; then SG=${s#"$2"}; found=0; fi
    if [[ $rest == *'; '* ]]; then rest=${rest#*'; '}; else rest=; fi
  done
  return $found
}

# latest <prefix>: LI = the index of the latest LG line starting with the
# literal <prefix> (a glob would read `[x]` as a class), or -1
latest() {
  local i
  LI=-1
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    if [[ ${LG[i]:0:${#1}} == "$1" ]]; then LI=$i; return 0; fi
  done
}

# --- facts ------------------------------------------------------------------------

# p2_facts: P2 = the latest phase 2 line (-1), P2_SOFT (1 when it passed
# soft), P2_UNCHK = its Unchecked checklist items sub-line, P2_HAS (0 missing)
p2_facts() {
  local j
  P2=-1 P2_SOFT=0 P2_UNCHK='' P2_HAS=0
  latest '- [x] 2 Specify'
  P2=$LI
  (( P2 >= 0 )) || return 0
  case ${LT[P2]} in
    soft) P2_SOFT=1; if has_sub "$P2" '    - override: hard — '; then P2_SOFT=0; fi ;;
    hard) ;;
    *) if [[ ${LG[P2]} =~ ^-\ \[x\]\ 2\ Specify\ —\ soft([^A-Za-z0-9_-]|$) ]]; then P2_SOFT=1; fi ;;
  esac
  subs_of "$P2"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    if [[ ${LG[j]} == '    - Unchecked checklist items: '* ]]; then
      P2_UNCHK=${LG[j]#'    - Unchecked checklist items: '}
      P2_HAS=1
    fi
  done
}

# plan_facts: PF_ASSUME, PF_CONST, PF_BLOCK, PF_TRIGGER from the 3 Plan lines
# (the latest of each wins); PF_MISSING = the names missing
plan_facts() {
  local i line
  # gate 4 reads PF_ASSUME, PF_CONST and PF_BLOCK (contracts/gates.md, 4)
  # shellcheck disable=SC2034
  PF_ASSUME='' PF_CONST='' PF_BLOCK='' PF_TRIGGER='' PF_MISSING=()
  local ha=0 hc=0 hb=0 ht=0
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    line=${LG[i]}
    [[ $line == '- [x] 3 Plan — '* ]] || continue
    line=${line#'- [x] 3 Plan — '}
    # shellcheck disable=SC2034
    if seg "$line" 'assumptions needing you: '; then PF_ASSUME=$SG; ha=1; fi
    # shellcheck disable=SC2034
    if seg "$line" 'constitution: '; then PF_CONST=$SG; hc=1; fi
    # shellcheck disable=SC2034
    if seg "$line" 'blockers: '; then PF_BLOCK=$SG; hb=1; fi
    if seg "$line" 'size trigger: '; then PF_TRIGGER=$SG; ht=1; fi
  done
  (( ha )) || PF_MISSING+=('assumptions needing you')
  (( hc )) || PF_MISSING+=(constitution)
  (( hb )) || PF_MISSING+=(blockers)
  (( ht )) || PF_MISSING+=('size trigger')
}

# assess_facts: AF_RISK, AF_PERF, AF_SIZE from the latest 1 Assess pass text
# since the latest back to 1 (a later phase keeps the assessment);
# AF_HAS_RISK and AF_HAS_PERF (0 when missing)
assess_facts() {
  local i text=
  AF_RISK='' AF_PERF='' AF_HAS_RISK=0 AF_HAS_PERF=0
  back_cut 1
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 1 Assess — gate: '*) text=${LG[i]#'- [x] 1 Assess — gate: '} ;;
      '    - passed: '*) text=${LG[i]#'    - passed: '} ;;
    esac
  done
  if seg "$text" 'risk area '; then AF_RISK=$SG; AF_HAS_RISK=1; fi
  if seg "$text" 'performance bug '; then AF_PERF=$SG; AF_HAS_PERF=1; fi
}

# assess_passed: 0 when a 1 Assess pass text follows the latest back to 1
assess_passed() {
  local i
  back_cut 1
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 1 Assess — gate: '* | '    - passed: '*) return 0 ;;
    esac
  done
  return 1
}

# report_author: RA = the setup line's report author ("" when missing)
report_author() {
  local i
  RA=
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]} == '- [x] 0 Setup'* ]] && seg "${LG[i]#*' — '}" 'report author '; then RA=$SG; fi
  done
}

# who_items <i>: NV = the not-verified items under who-line i (wrote: and
# known red to ask: skipped);
# WI_PF, WI_G = the tests passed first and the guards of its count sub-line
# (`test first: …`, or the old `n/a → red runs → …` line), which are no items
TFC_RE='^test first: passed first ([0-9]+), guard ([0-9]+)$'
TFC_OLD_RE='^n/a → red runs → ([0-9]+) tests? passed first \(.*\)$'
WI_PF=0 WI_G=0
who_items() {
  local j it
  NV=() WI_PF=0 WI_G=0
  subs_of "$1"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    case ${LG[j]} in
      '    - wrote: '* | '    - answer: '* | '    - override: '* | '    - known red to ask: '*) ;;
      '    - '*)
        it=${LG[j]#'    - '}
        if [[ $it =~ $TFC_RE ]]; then
          WI_PF=$((WI_PF + 10#${BASH_REMATCH[1]})) WI_G=$((WI_G + 10#${BASH_REMATCH[2]}))
        elif [[ $it =~ $TFC_OLD_RE ]]; then
          WI_PF=$((WI_PF + 10#${BASH_REMATCH[1]}))
        else
          NV+=("$it")
        fi ;;
    esac
  done
}

# --- reports: schemas ---------------------------------------------------------------
# contracts/agent-formats.md. A schema is the format's keys with a type and a
# required flag. Types: 1 one-line; L a list (`none` or items); A a list
# (`none`, `n/a` or items); N a list with its count (`Open markers`); C a list
# whose count counts more than its items (`Files changed`); K `pass` or
# `violations` with items; W the `Wrote:` list.

SCH_K=()
SCH_T=()
SCH_R=()
sk() { SCH_K+=("$3") SCH_T+=("$1") SCH_R+=("$2"); }

# schema <agent> <mode>
schema() {
  SCH_K=() SCH_T=() SCH_R=()
  local m=$2 l
  case $1 in
    specifier)
      sk 1 1 Spec; sk 1 1 Stories; sk 1 1 Requirements; sk N 1 'Open markers'
      sk 1 1 Blocker; sk 1 1 'Size remark'; sk 1 1 Assumptions
      sk 1 1 'Unchecked checklist items'; sk 1 0 'Skipped hooks'; sk W 1 Wrote ;;
    planner)
      sk 1 1 Plan; sk 1 0 Approach; sk L 0 Touches; sk L 0 'New dependencies or services'
      sk K 1 'Constitution check'; sk L 1 Assumptions; sk 1 1 Blockers
      sk 1 1 'Size trigger'; sk 1 0 'Skipped hooks'; sk W 1 Wrote ;;
    tasker)
      sk 1 1 Tasks; sk 1 1 'Total tasks'; sk L 1 'Per story'; sk 1 0 'MVP slice'
      sk 1 0 Analyze; sk 1 0 'Analyze metrics'; sk 1 0 Fixed; sk L 1 'Open findings'
      sk 1 1 'Unchecked checklist items'
      # TDD on: the stories with no test task (specs/028-tdd-opt-in)
      l=0; if [[ -n $F_TDD ]]; then l=1; fi
      sk L "$l" 'Tests (tdd)'
      sk 1 0 'Skipped hooks'; sk W 1 Wrote ;;
    implementer)
      sk 1 0 'Tasks done'; sk A 0 'Tasks not done'; sk L 1 Checks
      # what each failing check shows, on the run's tree and on the base
      sk L 0 'Check errors'
      # story, fix and bug mode: a missing Not verified line is a gate reason
      l=0; if [[ $m == rebase ]]; then l=1; fi
      sk A "$l" 'Not verified'
      # story and fix mode: a list of labelled items (problems_want); bug and
      # rebase mode: one line, optional and not read
      if [[ $m == story || $m == fix ]]; then sk L 1 'Design problems'; else sk 1 0 'Design problems'; fi
      sk C 0 'Files changed'
      l=0; if [[ $m == fix ]]; then l=1; fi
      sk 1 "$l" 'Fixes (fix mode)'
      l=0; if [[ $m == bug ]]; then l=1; fi
      sk 1 "$l" 'Fix report (bug mode)'; sk 1 "$l" 'Status (bug mode)'
      sk L "$l" 'Deviations (bug mode)'; sk 1 "$l" 'Slug (bug mode)'
      l=0; if [[ $m == rebase ]]; then l=1; fi
      sk 1 "$l" 'Move (rebase mode)'; sk L "$l" 'Resolved alone (rebase mode)'
      # needed only beside `commit refused` (refused_want)
      sk 1 0 'Refused command (rebase mode)'
      sk L "$l" 'Decided (rebase mode)'; sk L "$l" 'Needs decision (rebase mode)'
      # TDD on: each new test's first run (specs/028-tdd-opt-in)
      l=0; if [[ -n $F_TDD ]] && [[ $m == story || $m == fix || $m == bug ]]; then l=1; fi
      sk L "$l" 'Red runs (tdd)'
      sk 1 0 'Skipped hooks'; sk W 1 Wrote ;;
    checks)
      # `step.sh … checks <file>`: the implementer's format, Checks alone required
      schema implementer ''
      for (( l = 0; l < ${#SCH_K[@]}; l++ )); do
        if [[ ${SCH_K[l]} != Checks ]]; then SCH_R[l]=0; fi
      done ;;
    code-reviewer)
      for l in ${m//+/ }; do
        case $l in
          7a) sk L 1 'Bugs (7a)'; sk L 1 'Spec (7a)'; sk L 1 'Standards (7a)'; sk L 1 'Acceptance criteria (7a)' ;;
          7b) sk L 1 'Security (7b)'; sk L 1 'Accepted design findings built (7b)' ;;
          7c) sk L 1 'Performance (7c)' ;;
          7d) sk L 1 'Cuts (7d)'; sk 1 1 net ;;
          7e) sk L 1 'Readability (7e)' ;;
          7f) sk L 1 'Prose (7f)' ;;
        esac
      done
      sk 1 0 Dismissed; sk W 1 Wrote ;;
    design-reviewer)
      l=0; if [[ +$m+ == *+4c+* ]]; then l=1; fi
      sk L 0 'Paraphrase (4c)'; sk 1 "$l" 'Paraphrase vs brief (4c)'; sk L 1 Findings
      sk 1 0 'Checked and fine'; sk W 1 Wrote ;;
    assess)
      sk 1 1 Mode; sk 1 1 Assessment; sk 1 1 Slug; sk 1 1 Verdict; sk 1 1 'Is a bug'
      sk 1 1 'Several bugs'; sk 1 0 Reasoning; sk 1 0 'Report author'; sk 1 1 Title
      sk 1 0 Symptom; sk 1 0 'Root cause'; sk 1 1 Confidence; sk 1 0 Severity
      sk 1 0 'Files in scope'; sk 1 1 Remediations; sk 1 1 'Preferred remediation'
      sk 1 0 Alternatives; sk 1 1 Reproduction; sk 1 0 'Reproduction detail'
      sk L 0 'Would run'; sk 1 1 'Public behaviour change'; sk 1 1 'Risk area'
      sk 1 1 'Performance bug'; sk L 1 'Open questions'; sk L 1 Assumptions
      sk 1 1 'Proposed size'; sk 1 1 Sections
      # TDD on: the reproduction test in the bug dir, or why none (specs/028-tdd-opt-in)
      l=0; if [[ -n $F_TDD ]]; then l=1; fi
      sk 1 "$l" 'Repro test'
      sk 1 0 'Skipped hooks'; sk W 1 Wrote ;;
    test)
      sk 1 1 Mode; sk 1 1 'Test report'; sk 1 1 Slug; sk 1 1 Verdict
      sk 1 1 'Reproduction (post-fix)'; sk L 0 Checks; sk L 0 'Check errors'; sk A 1 'Missing for verified'
      sk A 1 'Not verified items'; sk 1 1 'Still failing'; sk L 0 'Would run'
      sk 1 0 Redacted; sk 1 1 Sections; sk 1 0 'Skipped hooks'; sk W 1 Wrote ;;
    shipper)
      sk 1 1 PR; sk 1 1 'Command for the user'; sk L 1 Conflicts; sk L 0 Commits
      sk 1 0 'Left uncommitted'; sk 1 0 'Docs updated'; sk W 1 Wrote; sk L 1 'Not verified'
      # read beside `PR: held` only
      sk L 0 Checks; sk L 0 'Check errors' ;;
  esac
}

# --- reports: the parser ------------------------------------------------------------
# parse <path> <agent> <mode>: fails closed. PK/PV/PN = each field's key,
# header value and line; PI0/PIN = its items' range in PI. P_BAD = 1 when
# unparsable, with P_LINE (0: missing), P_KEY, P_TEXT and P_WHY (what is
# wrong, fixed words that never quote the line); P_WNOTE = 1 for
# `Wrote: none <note>`.

PK=() PV=() PN=() PI0=() PIN=() PI=() PT=()
CUR=-1 KI=-1 V='' VL=0 VF=-1 IT=()
P_BAD=0 P_LINE=0 P_KEY='' P_TEXT='' P_WHY='' P_WNOTE=0 P_FILE=''

# pbad <line> <key> [<text> [<why>]]
pbad() {
  if (( P_BAD )); then return 0; fi
  P_BAD=1 P_LINE=$1 P_KEY=$2 P_TEXT=${3-} P_WHY=${4-}
}

# pkey <line>: KI = the schema index of the field the line starts, or -1
pkey() {
  local i k
  KI=-1
  for (( i = 0; i < ${#SCH_K[@]}; i++ )); do
    k=${SCH_K[i]}
    if [[ $1 == "$k: "* || $1 == "$k:" ]]; then KI=$i; return 0; fi
  done
}

# pstray <line> <mode>: SL/SK = the lens and key of a code-reviewer section
# the line starts that is outside the mode's lenses, else ''
pstray() {
  local k
  SL='' SK=''
  for k in 'Bugs (7a)' 'Spec (7a)' 'Standards (7a)' 'Acceptance criteria (7a)' \
    'Security (7b)' 'Accepted design findings built (7b)' 'Performance (7c)' \
    'Cuts (7d)' 'net (7d)' 'Readability (7e)' 'Prose (7f)'; do
    SK=$k
    if [[ $k == 'net (7d)' ]]; then SK=net; fi
    if [[ $1 == "$SK: "* || $1 == "$SK:" ]]; then
      SL=${k: -3:2}
      if [[ +$2+ == *+$SL+* ]]; then SL='' SK=''; fi
      return 0
    fi
  done
  SK=''
}

# pclose: ends the open list field (an empty header with no item is unparsable)
pclose() {
  local f=$CUR
  (( f >= 0 )) || return 0
  CUR=-1
  local n=${PIN[f]} t=${PT[f]} v=${PV[f]}
  # a bare header and one `- none` item (`- n/a` for A) reads as `<Key>: none`
  if [[ -z $v ]] && (( n == 1 )); then
    case $t:${PI[${#PI[@]}-1]} in
      [LAW]:none | A:n/a)
        v=${PI[${#PI[@]}-1]} n=0
        PV[f]=$v PIN[f]=0
        PI=("${PI[@]:0:${#PI[@]}-1}") ;;
    esac
  fi
  local h="${PK[f]}: ${PV[f]}"
  case $t in
    N)
      if [[ $v == none ]]; then
        (( n == 0 )) || pbad "${PN[f]}" "${PK[f]}" "$h" 'items under none'
      elif [[ $v =~ ^[0-9]+$ ]]; then
        (( n == v )) || pbad "${PN[f]}" "${PK[f]}" "$h" 'the count differs from its items'
      else
        pbad "${PN[f]}" "${PK[f]}" "$h" 'not a bare count or none'
      fi ;;
    C)
      [[ $v =~ ^[0-9]+$ || $v == none ]] || pbad "${PN[f]}" "${PK[f]}" "$h" 'not a bare count or none' ;;
    K)
      case $v in
        pass) (( n == 0 )) || pbad "${PN[f]}" "${PK[f]}" "$h" 'items under pass' ;;
        violations) (( n > 0 )) || pbad "${PN[f]}" "${PK[f]}" "$h" 'violations with no item' ;;
        *) pbad "${PN[f]}" "${PK[f]}" "$h" 'a value outside its set' ;;
      esac ;;
    *)
      if [[ -z $v ]] && (( n == 0 )); then pbad "${PN[f]}" "${PK[f]}" "${PK[f]}:" 'an empty field (write none)'; fi ;;
  esac
}

parse() {
  local path=$1 line n=0 i f t
  PK=() PV=() PN=() PI0=() PIN=() PI=() PT=()
  P_BAD=0 P_LINE=0 P_KEY='' P_TEXT='' P_WHY='' P_WNOTE=0 P_FILE=${path##*/}
  schema "$2" "${3-}"
  CUR=-1
  while IFS= read -r line || [[ -n $line ]]; do
    n=$((n + 1))
    line=${line%$'\r'}
    pkey "$line"
    if (( KI >= 0 )); then
      pclose
      for (( i = 0; i < ${#PK[@]}; i++ )); do
        if [[ ${PK[i]} == "${SCH_K[KI]}" ]]; then pbad "$n" "${SCH_K[KI]}" "$line" 'the field written twice'; fi
      done
      t=${SCH_T[KI]}
      f=${#PK[@]}
      PK+=("${SCH_K[KI]}") PN+=("$n") PI0+=("${#PI[@]}") PIN+=(0) PT+=("$t")
      line=${line#"${SCH_K[KI]}:"}
      line=${line# }
      PV+=("$line")
      case $t in
        1) ;;
        W)
          case $line in
            '' | none) CUR=$f ;;
            'none '*) P_WNOTE=1; CUR=$f ;;
            *) pbad "$n" Wrote "Wrote: $line" 'text after a list header' ;;
          esac ;;
        L) case $line in '' | none) CUR=$f ;; *) pbad "$n" "${PK[f]}" "${PK[f]}: $line" 'text after a list header' ;; esac ;;
        A) case $line in '' | none | n/a) CUR=$f ;; *) pbad "$n" "${PK[f]}" "${PK[f]}: $line" 'text after a list header' ;; esac ;;
        *) CUR=$f ;;
      esac
      (( ! P_BAD )) || break
      continue
    fi
    if [[ $2 == code-reviewer ]]; then
      pstray "$line" "${3-}"
      if [[ -n $SL ]]; then pbad "$n" "$SK" "$line" "a section of a lens not given ($SL)"; break; fi
    fi
    (( CUR >= 0 )) || continue
    [[ -n ${line//[[:space:]]/} ]] || continue
    if [[ $line == '- '?* && ${line:2:1} != ' ' ]]; then
      case ${PV[CUR]} in
        none*) pbad "$n" "${PK[CUR]}" "$line" 'an item under none (write the header alone)'; break ;;
        n/a | pass) pbad "$n" "${PK[CUR]}" "$line" "an item under ${PV[CUR]} (write the header alone)"; break ;;
      esac
      PI+=("${line#- }")
      PIN[CUR]=$(( PIN[CUR] + 1 ))
      continue
    fi
    pbad "$n" "${PK[CUR]}" "$line" 'not a "- " item at column 0'
    break
  done <"$path"
  if (( ! P_BAD )); then pclose; fi
  if (( ! P_BAD )); then
    for (( i = 0; i < ${#SCH_K[@]}; i++ )); do
      [[ ${SCH_R[i]} == 1 ]] || continue
      if ! pget "${SCH_K[i]}"; then pbad 0 "${SCH_K[i]}"; break; fi
    done
  fi
}

# pget <key>: V = its header value, VL = its line; 1 when the field is missing
pget() {
  local i
  V='' VL=0 VF=-1
  for (( i = 0; i < ${#PK[@]}; i++ )); do
    if [[ ${PK[i]} == "$1" ]]; then V=${PV[i]} VL=${PN[i]} VF=$i; return 0; fi
  done
  return 1
}

# pitems <key>: IT = its items
pitems() {
  local i
  IT=()
  pget "$1" || return 0
  for (( i = PI0[VF]; i < PI0[VF] + PIN[VF]; i++ )); do IT+=("${PI[i]}"); done
}

# pwant <key> <regex>: the field's value must match, else unparsable there
pwant() {
  if pget "$1" && ! [[ $V =~ $2 ]]; then pbad "$VL" "$1" "$1: $V" 'a value outside its format'; fi
}

# pitem_want <key> <regex>: each item must match
pitem_want() {
  local it
  pitems "$1"
  for it in ${IT[@]+"${IT[@]}"}; do
    if ! [[ $it =~ $2 ]]; then pbad "$VL" "$1" "- $it" 'an item outside its format'; return 0; fi
  done
}

# Red runs (tdd) items: `<test> → red: <result>` or `<test> → guard (<why>)`;
# RR_TEST and RR_RES = the parts of the item red_run splits (RR_RES of a guard
# is `guard (<why>)`)
RR_RE='^(.+) → red: (.+)$'
RR_GUARD_RE='^(.+) → guard (\(.+\))$'
RR_WHY_RE='^(passed first|not run) \(.+\)$'
RR_TEST='' RR_RES=''

# red_run <item>: 0 when the item is in its format, RR_TEST and RR_RES set;
# a result starting `passed first` or `not run` is that word and its `(<why>)`;
# `red: guard` and an item matching both forms are outside the format
red_run() {
  RR_TEST='' RR_RES=''
  if [[ $1 =~ $RR_GUARD_RE ]]; then
    RR_TEST=${BASH_REMATCH[1]} RR_RES="guard ${BASH_REMATCH[2]}"
    [[ ! $1 =~ $RR_RE ]]
    return
  fi
  [[ $1 =~ $RR_RE ]] || return 1
  RR_TEST=${BASH_REMATCH[1]} RR_RES=${BASH_REMATCH[2]}
  case $RR_RES in
    guard | 'guard ('*) return 1 ;;
    'passed first'* | 'not run'*) [[ $RR_RES =~ $RR_WHY_RE ]] ;;
  esac
}

# red_runs_want <mode>: each Red runs (tdd) item must be in its format, and a
# guard item only comes from a story report
red_runs_want() {
  local it why
  pitems 'Red runs (tdd)'
  for it in ${IT[@]+"${IT[@]}"}; do
    why=
    if ! red_run "$it"; then
      why='an item outside its format'
    elif [[ $1 != story && $RR_RES == 'guard ('* ]]; then
      why='a guard item outside a story report (write red: passed first)'
    fi
    if [[ -n $why ]]; then pbad "$VL" 'Red runs (tdd)' "- $it" "$why"; return 0; fi
  done
}

# problems_want: each Design problems item of a story or fix report is `note:
# <text>` or `blocks: <text>`, and a note never speaks of a failed guard, in
# any case (contracts/gates.md of design-notes-blockers, Report field)
DP_RE='^(note|blocks): .*[^[:space:]]'
DP_GUARD_RE='[Gg][Uu][Aa][Rr][Dd][[:space:]]+[Ff][Aa][Ii][Ll][Ee][Dd]'
problems_want() {
  local it why
  pitems 'Design problems'
  for it in ${IT[@]+"${IT[@]}"}; do
    why=
    if ! [[ $it =~ $DP_RE ]]; then
      why='a problem with neither note: nor blocks: (write blocks:)'
    elif [[ $it == 'note: '* && $it =~ $DP_GUARD_RE ]]; then
      why='a failed guard as a note (write blocks:)'
    fi
    if [[ -n $why ]]; then pbad "$VL" 'Design problems' "- $it" "$why"; return 0; fi
  done
}

# Check errors items (contracts/report.md of specs/036-known-red-checks): a fixed
# label, `: `, and text free to the end of the line. errors_read turns them into
# one block per `check:` item, CB_CMD, CB_END (yes, no or "": not said) and
# CB_BASE (first, compared with CB_SHA, not with CB_WHY, or "": not said), and
# one error per `run` or `base` item, CE_B its block (-1: dropped), CE_S its
# side, CE_K test or error, CE_N its count, CE_T its text; 1 with CE_ERR (what
# is wrong) and CE_IT (the item). A block over 200 errors on a side reads as
# `not compared (too many errors)` with none
CE_RE='^(check|ended|base|(run|base) (test|error)( x([2-9]|[1-9][0-9]{1,5}))?): '
CE_BASE_RE='^(before the first edit|compared on ([0-9a-f]{7,64})|not compared \((.+)\))$'
CB_CMD=() CB_END=() CB_BASE=() CB_SHA=() CB_WHY=()
CE_B=() CE_S=() CE_K=() CE_N=() CE_T=()
CE_ERR='' CE_IT=''
errors_read() {
  local l v side kind n b=-1 i r=() a=()
  CB_CMD=() CB_END=() CB_BASE=() CB_SHA=() CB_WHY=()
  CE_B=() CE_S=() CE_K=() CE_N=() CE_T=()
  CE_ERR='' CE_IT=''
  pitems 'Check errors'
  for CE_IT in ${IT[@]+"${IT[@]}"}; do
    if ! [[ $CE_IT =~ $CE_RE ]]; then CE_ERR='an item outside its format'; return 1; fi
    side=${BASH_REMATCH[2]} kind=${BASH_REMATCH[3]} n=${BASH_REMATCH[5]:-1}
    l=${CE_IT%%': '*} v=${CE_IT#*': '}
    v=${v%"${v##*[![:space:]]}"}
    if [[ -z $v ]]; then CE_ERR='an item with no text'; return 1; fi
    if [[ $l == check ]]; then
      b=$((b + 1))
      CB_CMD+=("$v") CB_END+=('') CB_BASE+=('') CB_SHA+=('') CB_WHY+=('')
      r+=(0) a+=(0)
      continue
    fi
    if (( b < 0 )); then CE_ERR='an item before the first check:'; return 1; fi
    case $l in
      ended)
        if [[ -n ${CB_END[b]} ]]; then CE_ERR='ended: twice in a block'; return 1; fi
        if [[ $v != yes && $v != no ]]; then CE_ERR='ended: is yes or no'; return 1; fi
        CB_END[b]=$v ;;
      base)
        if [[ -n ${CB_BASE[b]} ]]; then CE_ERR='base: twice in a block'; return 1; fi
        if ! [[ $v =~ $CE_BASE_RE ]]; then CE_ERR='a base: outside its format'; return 1; fi
        case $v in
          before*) CB_BASE[b]=first ;;
          compared*) CB_BASE[b]=compared CB_SHA[b]=${BASH_REMATCH[2]} ;;
          *) CB_BASE[b]=not CB_WHY[b]=${BASH_REMATCH[3]} ;;
        esac ;;
      *)
        if [[ $side == run ]]; then r[b]=$((r[b] + 1)); else a[b]=$((a[b] + 1)); fi
        CE_B+=("$b") CE_S+=("$side") CE_K+=("$kind") CE_N+=("$n") CE_T+=("$v") ;;
    esac
  done
  for (( i = 0; i < ${#CB_CMD[@]}; i++ )); do
    if (( a[i] )) && [[ ${CB_BASE[i]} != first && ${CB_BASE[i]} != compared ]]; then
      CE_IT="check: ${CB_CMD[i]}" CE_ERR='base errors without a run on the base'
      return 1
    fi
    [[ -n ${CB_END[i]} ]] || CB_END[i]=no
    (( r[i] > 200 || a[i] > 200 )) || continue
    CB_BASE[i]=not CB_SHA[i]='' CB_WHY[i]='too many errors'
    for (( n = 0; n < ${#CE_B[@]}; n++ )); do
      if (( CE_B[n] == i )); then CE_B[n]=-1; fi
    done
  done
}

# check_item <item>: CI_CMD and CI_RES (pass, fail, or none: not run, or an
# `other:` item of the /fix tester) of a Checks item, cut at the first
# ` → <result>` that a `(…)` or nothing follows
check_item() {
  local r c rest
  CI_CMD=$1 CI_RES=none
  [[ $1 != 'other: '* ]] || return 0
  for r in pass fail 'not run'; do
    [[ $1 == *" → $r"* ]] || continue
    c=${1%%" → $r"*}
    rest=${1#"$c → $r"}
    [[ -z $rest || $rest == ' ('*')' ]] || continue
    if (( ${#c} < ${#CI_CMD} )); then CI_CMD=$c CI_RES=${r/not run/none}; fi
  done
  # a command that holds ` → fail` itself: never read as less than a failure
  if [[ $CI_RES == none && $CI_CMD == "$1" && $1 =~ ^(.+)\ →\ fail(\ \(.*\))?$ ]]; then
    CI_CMD=${BASH_REMATCH[1]} CI_RES=fail
  fi
}

# errors_want <agent>: the Check errors items in their format; the /fix
# tester's `check:` block with errors of the run is one of its failing Checks
errors_want() {
  local b i line it fails=()
  if ! errors_read; then
    if [[ -n $CE_ERR ]]; then pbad "$VL" 'Check errors' "- $CE_IT" "$CE_ERR"; fi
    return 0
  fi
  [[ $1 == test ]] || return 0
  line=$VL
  pitems Checks
  for it in ${IT[@]+"${IT[@]}"}; do
    check_item "$it"
    if [[ $CI_RES == fail ]]; then cmd_key "$CI_CMD"; fails+=("$CK"); fi
  done
  for (( i = 0; i < ${#CE_B[@]}; i++ )); do
    b=${CE_B[i]}
    if (( b < 0 )) || [[ ${CE_S[i]} != run ]]; then continue; fi
    cmd_key "${CB_CMD[b]}"
    if ! inlist "$CK" ${fails[@]+"${fails[@]}"}; then
      pbad "$line" 'Check errors' "- check: ${CB_CMD[b]}" 'a check with errors and no → fail item in Checks'
      return 0
    fi
  done
}

# NONE_RE: a value that says there is none: `none` or `n/a` in any case, alone
# or before punctuation and a note (BASH_REMATCH[2]); `none of …` is a value.
# The dash is no bracket member: under LC_ALL=C it is three bytes
NONE_RE='^[[:space:]]*([Nn][Oo][Nn][Ee]|[Nn]/[Aa])[[:space:]]*($|—|[-(.,;:])'

# remediation_want: the assessor's Preferred remediation is `none` alone or
# `<remediation> — why: <reason>`; a reason beside none would read as a
# remediation called none (contracts/gates.md of assess-reasons, Report fields)
remediation_want() {
  pget 'Preferred remediation' || return 0
  if [[ $V =~ $NONE_RE && -n ${BASH_REMATCH[2]} ]]; then
    pbad "$VL" 'Preferred remediation' "Preferred remediation: $V" 'a reason beside none (write none alone)'
    return 0
  fi
  pwant 'Preferred remediation' '^(none|.*[^[:space:]].* — why: .*[^[:space:]].*)$'
}

# repro_want: the assessor's Repro test is `none — <why>` or `<path> → red:
# <failure>`, the path strictly under the bug dir (SFDIR, compared
# physically; a file not on disk by its resolved directory) and not one of
# the trail's files (feat-state.md, assessment*.md, test*.md, fix*.md,
# anything under reports/)
repro_want() {
  local p
  pwant 'Repro test' '^(none — .+|/.+ → red: .+)$'
  (( ! P_BAD )) || return 0
  pget 'Repro test' || return 0
  [[ $V != 'none — '* ]] || return 0
  p=${V%%' → red: '*}
  phys "$p"
  if [[ -z $PP ]]; then
    phys "${p%/*}"
    if [[ -n $PP ]]; then PP=$PP/${p##*/}; fi
  fi
  # a path ending in . or .. names a directory, never a test file
  case /${p##*/}/ in /./ | /../) PP= ;; esac
  if [[ $PP != "$SFDIR"/?* ]]; then pbad "$VL" 'Repro test' "Repro test: $V" 'a path outside the bug dir'; return 0; fi
  # the trail's own files are never a test: phase 2 deletes this path
  case ${PP##*/} in
    feat-state.md | assessment*.md | test*.md | fix*.md) PP= ;;
  esac
  case ${PP#"$SFDIR"/} in reports/*) PP= ;; esac
  if [[ -z $PP ]]; then pbad "$VL" 'Repro test' "Repro test: $V" 'a trail file of the bug dir'; fi
}

# gap_split <item>: the parts of a `Missing for verified` item, `<kind>:
# [item <n> — ]<text>`: GK its kind, GI the given item's number ("" when none),
# GX its text; 1 when it has no known kind or no text
GAP_KINDS=("can't run here" 'needs approval' regression)
GAP_ITEM_RE='^item ([1-9][0-9]*) —( (.*))?$'
GAP_SYMPTOM='symptom not checked after the fix — '
ITEM_MISSING_RE='^[1-9][0-9]*\. .+ → missing( \(.*\))?$'
gap_split() {
  local k
  GK='' GI='' GX=''
  for k in "${GAP_KINDS[@]}"; do
    if [[ $1 == "$k: "* ]]; then GK=$k GX=${1#"$k: "}; fi
  done
  [[ -n $GK ]] || return 1
  if [[ $GX =~ $GAP_ITEM_RE ]]; then GI=${BASH_REMATCH[1]} GX=${BASH_REMATCH[3]}; fi
  [[ $GX == *[![:space:]]* ]]
}

# gap_symptom: 0 when the gap gap_split read says that the symptom was not
# checked after the fix, and what is missing
gap_symptom() { [[ -z $GI && $GX == "$GAP_SYMPTOM"*[![:space:]]* ]]; }

# gaps_want: the test report's gaps against its verdict, its reproduction and
# its `missing` items (specs/035-test-gap-reasons, contracts/gates.md, Report
# fields), from the report alone
gaps_want() {
  local it n k='Missing for verified' items=' ' sym=0 v
  (( ! P_BAD )) || return 0
  pitems "$k"
  for it in ${IT[@]+"${IT[@]}"}; do
    if ! gap_split "$it"; then
      pbad "$VL" "$k" "- $it" "a gap with no kind (can't run here:, needs approval: or regression:)"
      return 0
    fi
    if [[ -n $GI ]]; then items+="$GI "; fi
    if gap_symptom; then sym=1; fi
  done
  n=${#IT[@]}
  pget Verdict; v=$V
  # read k again after another field: VL is the line pbad names
  pget "$k"
  if [[ $v == partial ]] && (( ! n )); then pbad "$VL" "$k" "$k: $V" 'partial with no gap'; return 0; fi
  if [[ $v == verified ]] && (( n )); then pbad "$VL" "$k" "- ${IT[0]}" 'a gap under verified'; return 0; fi
  pget 'Reproduction (post-fix)'; v=$V
  pget "$k"
  case $v in
    skipped* | not-run*)
      if (( ! sym )); then pbad "$VL" "$k" "$k: $V" 'the symptom was not checked and no gap says so'; return 0; fi ;;
  esac
  pitems 'Not verified items'
  for it in ${IT[@]+"${IT[@]}"}; do
    [[ $it =~ $ITEM_MISSING_RE ]] || continue
    if [[ $items != *" ${it%%. *} "* ]]; then
      pbad "$VL" 'Not verified items' "- $it" 'a missing item with no gap carrying its number'
      return 0
    fi
  done
}

# refused_want: a `commit refused` move names the command that was refused
refused_want() {
  local k='Refused command (rebase mode)'
  pget 'Move (rebase mode)' || return 0
  [[ $V == 'commit refused ('* ]] || return 0
  if ! pget "$k"; then pbad 0 "$k"; return 0; fi
  if [[ $V != *[![:space:]]* || $V == none ]]; then pbad "$VL" "$k" "$k: $V" 'the refused command is missing'; fi
}

# refused_rule <command>: 0 when a permission rule may be built from the refused
# command, so when it is exactly the documented commit up to its
# `logistics-wip:`: git by name or absolute path, at most a `-C <absolute
# path>` after it, single spaces between the words. The two paths hold only
# the characters listed here (LC_ALL=C: one byte each) and no `..`, so nothing
# in them can end a word, open a quote or widen the rule
REFUSED_RE='^(/([A-Za-z0-9._@+-]+/)*)?git( -C /[A-Za-z0-9._@+/-]*)? -c commit\.gpgsign=false commit --no-verify -m "logistics-wip: *$'
refused_rule() { [[ $1 =~ $REFUSED_RE && $1 != *..* ]]; }

# validate <agent> <mode>: the fixed-value sets (R8)
validate() {
  (( ! P_BAD )) || return 0
  local CHECK_RE='^.+ → (pass|fail)( \(.*\))?$'
  local NV_RE='^.+ → .+ → .+$'
  case $1 in
    specifier) ;;
    planner)
      pitem_want Assumptions '^.+ — needs user: (yes|no)$'
      pwant 'Size trigger' '^(none|(service|permissions|exposure|dependency) — .+)$'
      pwant Blockers '^.+$' ;;
    tasker)
      pwant Tasks '^/.+\.md$'
      pwant 'Total tasks' '^[0-9]+$'
      pwant Analyze '^(ran|not run \(.*\))$'
      pwant 'Analyze metrics' '^(none|[0-9]+ requirements, [0-9]+ tasks, [0-9]+(\.[0-9]+)?% coverage, [0-9]+ ambiguities, [0-9]+ duplications, [0-9]+ critical)$'
      pitem_want 'Per story' '^(setup/foundational|US[0-9]+|polish): .+$'
      pitem_want 'Open findings' '^(CRITICAL|HIGH|MEDIUM|LOW) — .+$'
      pwant 'Unchecked checklist items' '^(none|open: .+)$'
      if [[ -n $F_TDD ]]; then pitem_want 'Tests (tdd)' '^US[0-9]+: tests: none — .+$'; fi ;;
    implementer)
      pitem_want Checks "$CHECK_RE"
      errors_want implementer
      pitem_want 'Not verified' "$NV_RE"
      case ${2-} in story | fix) problems_want ;; esac
      if [[ -n $F_TDD ]]; then red_runs_want "${2-}"; fi
      pwant 'Status (bug mode)' '^(applied|partial|not-applied)$'
      pitem_want 'Deviations (bug mode)' '^(scope|detail): .+$'
      pwant 'Slug (bug mode)' '^(ok|mismatch \(.*\))$'
      pwant 'Move (rebase mode)' '^([0-9a-f]{7,40} → [0-9a-f]{7,40}|(undone|commit refused) \([0-9a-f]{7,40} → [0-9a-f]{7,40}\)|nothing to do|repaired)$'
      refused_want ;;
    design-reviewer)
      pwant 'Paraphrase vs brief (4c)' '^(matches|contradicts \(.+\))$'
      pitem_want Findings '^\[(sec|cost|design)\] .+$' ;;
    code-reviewer) pwant net '^(-[0-9]+ lines possible|lean already)$' ;;
    assess)
      pwant Mode '^assess$'
      pwant Slug '^(ok|mismatch \(.*\))$'
      pwant Verdict '^(valid|likely valid, needs reproduction|invalid)$'
      pwant 'Is a bug' '^(yes|no — (missing feature|expected behaviour|duplicate|unintelligible|refactor|backport))$'
      pwant 'Several bugs' '^(no|yes — .+)$'
      pwant Confidence '^(high|medium|low)$'
      pwant Remediations '^[0-9]+$'
      remediation_want
      pwant Reproduction '^(reproduced|not reproduced|not reproducible here|needs approval)$'
      pwant 'Public behaviour change' '^(no|yes \(.+\))$'
      pwant 'Risk area' '^(none|(security|data|concurrency)(, (security|data|concurrency))*)$'
      pwant 'Performance bug' '^(yes|no)$'
      pitem_want Assumptions '^.*[^[:space:]].* → .*[^[:space:]].* — why: .*[^[:space:]].*$'
      pwant 'Proposed size' '^(small|medium|large)( — .*)?$'
      pwant Sections '^(ok|error: .+)$'
      if [[ -n $F_TDD ]]; then repro_want; fi ;;
    test)
      pwant Mode '^test$'
      pwant Slug '^(ok|mismatch \(.*\))$'
      pwant Verdict '^(verified|partial|failed)$'
      pwant 'Reproduction (post-fix)' '^(pass|fail|skipped|not-run)( .*)?$'
      pitem_want Checks '^(.+ → pass|.+ → fail \(.+\)|.+ → not run \(.+\)|other: .+ → .+)$'
      errors_want test
      pitem_want 'Not verified items' '^[1-9][0-9]*\. .+ → (pass|fail|missing)( \(.*\))?$'
      gaps_want
      pwant Sections '^(ok|error: .+)$' ;;
    shipper)
      pwant PR '^(https?://[^ ]+|blocked|conflict|held)$'
      pwant 'Command for the user' '^(none|! .+)$'
      if pget PR && [[ $V == held ]]; then
        pitem_want Checks "$CHECK_RE"
        errors_want shipper
      fi ;;
    checks)
      pitem_want Checks "$CHECK_RE"
      errors_want checks ;;
  esac
}

# unparsable_reason: UR = the reason naming the file, line, key and what is
# wrong (never the text)
unparsable_reason() {
  if (( P_LINE )); then
    UR="$P_FILE: line $P_LINE ($P_KEY)"
    if [[ -n $P_WHY ]]; then UR+=" — $P_WHY"; fi
  else
    UR="$P_FILE: no $P_KEY: line"
  fi
}

# --- reports: the check --------------------------------------------------------------

# phys <path>: PP = its physical path (the dir resolved), "" when not on disk
phys() {
  local d b
  PP=
  if [[ -d $1 ]]; then
    PP=$(CDPATH='' cd -- "$1" 2>/dev/null && pwd -P) || PP=
    return 0
  fi
  [[ -e $1 || -L $1 ]] || return 0
  d=${1%/*} b=${1##*/}
  [[ -n $d ]] || d=/
  d=$(CDPATH='' cd -- "$d" 2>/dev/null && pwd -P) || return 0
  if [[ $d == / ]]; then PP=/$b; else PP=$d/$b; fi
}

# report_key <file name>: RK = the key (`7-7b` for `7-7b-2.md`)
report_key() {
  RK=${1%.md}
  if [[ $RK =~ ^(.+)-[0-9]+$ ]]; then RK=${BASH_REMATCH[1]}; fi
}

# fail_check <reason>: a failed report check, logged and a hard reason
CHK_FAIL=0
fail_check() {
  CHK_FAIL=1
  qlog "- [!] $PH — $1"
  reason "$1"
}

# renumbered <report path> <state file>: the shipper renamed <parent>/<name>
# to <parent>/NNN-<name>; RENUM = the report there, NEW_SF = the state file
RENUM=
renumbered() {
  local p=$1 f a parent name c found=()
  f=${p##*/}
  a=${p%/reports/*}
  [[ $a != "$p" && ${2%/*} == "$a" ]] || return 1
  parent=${a%/*} name=${a##*/}
  set +f
  for c in "$parent"/[0-9][0-9][0-9]-"$name"/reports/"$f"; do
    if [[ -f $c ]]; then found+=("$c"); fi
  done
  set -f
  (( ${#found[@]} == 1 )) || return 1
  RENUM=${found[0]}
  NEW_SF=${RENUM%/reports/*}/${2##*/}
  [[ -f $NEW_SF ]] || return 1
}

# Per report of the call: RP_PATH, RP_NEW (1 new, 0 passed again), RP_HASH,
# RP_BAD, RP_UR (the unparsable reason), RP_TEXT (the line, stdout only),
# RP_MISS (1: a new report missing, its check left to review_boundary)
RP_PATH=() RP_NEW=() RP_HASH=() RP_BAD=() RP_UR=() RP_TEXT=() RP_MISS=() WROTE=()

# DEFER_MISS=1 (a reviewer batch): a new report that is missing is a reason
# and RP_MISS, not yet a failed check; review_boundary decides whether its
# group is spawned again or the check fails
DEFER_MISS=0

# check_report <path> <agent> <mode> <new>: gates.md, every boundary, step 3;
# then the parse (step 5)
check_report() {
  local path=$1 agent=$2 mode=${3-} is_new=$4 f k
  f=${path##*/}
  if [[ $is_new == 1 && ! -e $path && -n $RENUM && ${RENUM##*/} == "$f" ]]; then path=$RENUM; fi
  RP_PATH+=("$path") RP_NEW+=("$is_new")
  k=$(( ${#RP_PATH[@]} - 1 ))
  RP_HASH+=('') RP_BAD+=(0) RP_UR+=('') RP_TEXT+=('') RP_MISS+=(0)
  if [[ ! -s $path ]]; then
    if (( DEFER_MISS )) && [[ $is_new == 1 ]]; then
      RP_MISS[k]=1
      reason "report missing: $f"
      return 0
    fi
    fail_check "report missing: $f"
    return 0
  fi
  hash_file "$path"
  RP_HASH[k]=$H
  if [[ $is_new == 0 ]]; then
    sum_of "$f"
    if [[ $S != "$H" ]]; then fail_check "report changed since checked: $f"; return 0; fi
  fi
  parse "$path" "$agent" "$mode"
  validate "$agent" "$mode"
  if (( P_BAD )); then
    unparsable_reason
    RP_BAD[k]=1 RP_UR[k]=$UR
    # a missing key has no line to show
    if (( P_LINE > 0 )); then RP_TEXT[k]="$P_FILE: ${P_TEXT:0:80}"; fi
  fi
  # a Wrote: field that does not parse (bare paths, or a parse stopped
  # before it) is a format slip with its reformat turn, not a failed check:
  # the list is checked once it parses
  [[ $is_new == 1 ]] || return 0
  if (( P_BAD )) && [[ $P_KEY == Wrote ]]; then return 0; fi
  check_wrote "$path" "$agent" "$mode"
}

# in_wrote <physical path>: 0 when it is one of WROTE
in_wrote() { inlist "$1" ${WROTE[@]+"${WROTE[@]}"}; }

# check_wrote <path> <agent> <mode>: the parsed report's Wrote: list (WROTE =
# its physical paths), holding the report and the artifact its agent names
check_wrote() {
  local path=$1 agent=$2 mode=$3 f=${1##*/} it n=0 art arts=()
  pget Wrote || return 0
  if (( P_WNOTE )); then fail_check "$f: Wrote: none with a note"; fi
  pitems Wrote
  WROTE=()
  for it in ${IT[@]+"${IT[@]}"}; do
    n=$((n + 1))
    case $it in
      *"'"* | *'$'* | *'`'* | *"$TAB"*) fail_check "$f: Wrote item $n holds a forbidden character"; continue ;;
    esac
    if [[ $it != /* ]]; then fail_check "$f: Wrote item $n is not absolute"; continue; fi
    case /$it/ in */../*) fail_check "$f: Wrote item $n holds a .. segment"; continue ;; esac
    phys "$it"
    if [[ -z $PP ]]; then fail_check "$f: Wrote item $n is not on disk"; continue; fi
    if [[ $PP != "$TOP" && $PP != "$TOP"/* ]]; then fail_check "$f: Wrote item $n is outside the top level"; continue; fi
    WROTE+=("$PP")
  done
  phys "$path"
  in_wrote "$PP" || fail_check "$f: the report path is not on Wrote"
  case $agent in
    specifier) if pget Spec && [[ $V != none ]]; then arts+=("Spec|$V"); fi ;;
    planner) if pget Plan; then arts+=("Plan|${V%% (*}"); fi ;;
    tasker) if pget Tasks; then arts+=("Tasks|$V"); fi ;;
    assess) if pget Assessment && [[ $V != none* ]]; then arts+=("Assessment|$V"); fi ;;
    test) if pget 'Test report'; then arts+=("Test report|$V"); fi ;;
    implementer) if [[ $mode == bug ]] && pget 'Fix report (bug mode)'; then arts+=("Fix report|$V"); fi ;;
  esac
  for art in ${arts[@]+"${arts[@]}"}; do
    # the same for the field naming the artifact: checked once it parses
    if (( P_BAD )) && [[ $P_KEY == "${art%%|*}" || $P_KEY == "${art%%|*} (bug mode)" ]]; then continue; fi
    phys "${art#*|}"
    if [[ -z $PP ]] || ! in_wrote "$PP"; then fail_check "$f: ${art%%|*} path not on Wrote"; fi
  done
}

# wrote_subs <report path>: WS = the `    - wrote: <relative path>` sub-lines
# for its Wrote: paths other than the report itself
wrote_subs() {
  local self a
  WS=()
  phys "$1"
  self=$PP
  for a in ${WROTE[@]+"${WROTE[@]}"}; do
    [[ $a != "$self" ]] || continue
    if [[ $a == "$TOP" ]]; then WS+=('    - wrote: .'); else WS+=("    - wrote: ${a#"$TOP"/}"); fi
  done
}

# log_who <head> <prefix>: an implementer's who-line, `- [x] <head> —
# <prefix>not verified: none` or the list as sub-lines (`- [x] <head> — Not
# verified line missing` when the report has no such line), then its wrote:
# sub-lines either way; NV_SEEN = 1 when the report has a Not verified line,
# IT then holding its items. TDD on: each Red runs (tdd) item that was not
# run joins the list as `n/a → red run of <test> → <result>`; the ones that
# passed first and the guards are only counted, on a sub-line after the list,
# `test first: passed first <p>, guard <g>`, which is no item
log_who() {
  local it who_nv=() pf=0 g=0
  NV_SEEN=0
  wrote_subs "${RP_PATH[0]}"
  if pget 'Not verified'; then
    NV_SEEN=1
    pitems 'Not verified'
    who_nv=(${IT[@]+"${IT[@]}"})
    if [[ -n $F_TDD ]]; then
      pitems 'Red runs (tdd)'
      for it in ${IT[@]+"${IT[@]}"}; do
        red_run "$it" || continue
        case $RR_RES in
          'passed first ('*) pf=$((pf + 1)) ;;
          'guard ('*) g=$((g + 1)) ;;
          'not run ('*) who_nv+=("n/a → red run of $RR_TEST → $RR_RES") ;;
        esac
      done
    fi
    IT=(${who_nv[@]+"${who_nv[@]}"})
    if (( ${#IT[@]} )); then
      qlog "- [x] $1 — ${2}not verified:"
      for it in "${IT[@]}"; do qlog "    - $it"; done
    else
      qlog "- [x] $1 — ${2}not verified: none"
    fi
    if (( pf + g )); then qlog "    - test first: passed first $pf, guard $g"; fi
  else
    qlog "- [x] $1 — Not verified line missing"
  fi
  if (( ${#WS[@]} )); then qlog "${WS[@]}"; fi
}

# turn_used <key>: 0 when the Log's trailing entries hold the key's reformat line
turn_used() {
  reformat_keys
  [[ $RFK == *" $1 "* ]]
}

# reformat_keys: RFK = ' <key> … ', the keys of the reformat lines among the
# Log's trailing entries; FSK the same for a reviewer batch's fresh spawn
# lines (a group whose report was missing, spawned again)
reformat_keys() {
  local i l f
  RFK=' ' FSK=' '
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    l=${LG[i]}
    case $l in
      '' | '    '* | '- [!] step: '* | '- [!] tool rewrite: '* | '- [x] size '*) continue ;;
      '- [!] '*' — unparsable: '*'; reformat 1 of 1')
        f=${l#*' — unparsable: '}
        f=${f%%': '*}
        report_key "$f"
        RFK+="$RK "
        continue ;;
      '- [!] '*' — report missing: '*'; fresh spawn 1 of 1')
        f=${l#*' — report missing: '}
        f=${f%%'; '*}
        report_key "$f"
        FSK+="$RK "
        continue ;;
    esac
    return 0
  done
}

# --- spawns ------------------------------------------------------------------------

# skey <key> <value>: a spawn block's key. A spawn's lists are not printed:
# slist <key> <item>... and sline <line> collect them (IN_L, one cleaned line
# each; IN_ANY once a list has an item), and sinputs writes them to the
# block's inputs file through `state.sh inputs` and prints its `inputs:` key,
# or nothing when every list is empty. spawn_row and spawn_group empty the
# buffer at a block's start.
IN_L=()
IN_ANY=0
skey() { out 21 "  $1: $2"; }
sline() { clean "$1"; IN_L+=("$C"); }
slist() {
  local k=$1 i
  shift
  if (( $# == 0 )); then sline "$k: none"; return 0; fi
  sline "$k:"
  for i in "$@"; do sline "  - $i"; done
  IN_ANY=1
}
sinputs() {
  if (( IN_ANY )); then
    st inputs -- "$SF" "$RPATH" "${IN_L[@]}"
    skey inputs "$ST"
  fi
  IN_L=()
  IN_ANY=0
}

# bline <token> <word>...: an agent-run spawn's call, which the agent makes
# itself as its last step: the block's last keys `step script:` and
# `boundary:` (run right after the block's last skey), then the call line
# after the blocks, all from the same words
bline() {
  out_call 21 '  step script:' "$SDIR/step.sh" "$SKILL" "$SF"
  out_call 21 '  boundary:' "$@"
  out_call 22 'boundary:' "$@"
}

# new_report <key>: RPATH = the next free report path
new_report() { st report-path "$SF" "$1"; RPATH=$ST; }

# agent_id <role>: AID = its id on the Agents line ("" when none)
agent_id() {
  local rest=${F_AGENTS% (for SendMessage)} e
  AID=
  [[ $SKILL == feat ]] || return 0
  while [[ -n $rest ]]; do
    e=${rest%%', '*}
    if [[ $e == "$1 "* ]]; then AID=${e#"$1 "}; fi
    if [[ $rest == *', '* ]]; then rest=${rest#*', '}; else rest=; fi
  done
}

# set_agent <role> <id>...: the Agents line with each pair's role entry
# replaced, the last pair per role winning; one set
set_agent() {
  local r out_l='' i j
  for r in specifier planner tasker; do
    agent_id "$r"
    for (( i = 1; i < $#; i += 2 )); do
      j=$((i + 1))
      if [[ ${!i} == "$r" ]]; then AID=${!j}; fi
    done
    if [[ -n $AID ]]; then out_l+="${out_l:+, }$r $AID"; fi
  done
  qset Agents "$out_l (for SendMessage)"
}

# spawn_row <row> <mode> <key> [<continue id>]: the block's first keys, with
# the TDD rules' keys when TDD is on for a row that gets them (the review
# fixes run on rows feat:6 and fix:2 too; never rebase mode or a move
# report's reformat); RPATH = its report path
spawn_row() {
  row_get "$1"
  new_report "$3"
  IN_L=() IN_ANY=0
  out 21 "spawn: $R_AGENT"
  skey row "$1"
  skey mode "$2"
  if [[ $R_LENS != - ]]; then skey lenses "$R_LENS"; fi
  skey model "$R_MODEL"
  skey effort "$R_EFFORT"
  skey report "$RPATH"
  skey continue "${4:-fresh}"
  if [[ -n $F_TDD && $2 != rebase && $3 != move ]]; then
    case $SKILL:$1 in feat:5 | feat:6 | fix:1 | fix:2) tdd_keys ;; esac
  fi
  # the bug implementer quotes no assumption or answer of a security bug in
  # fix.md, and moves no reproduction test of one
  if [[ $SKILL:$1:$2 == fix:2:bug ]]; then
    if security_bug; then skey 'security bug' yes; else skey 'security bug' no; fi
  fi
}

# role_of <token>: ROLE (the Agents role), ROW, AGENT, MODE of the token's spawn
role_of() {
  ROLE='' ROW='' AGENT='' MODE=''
  case $SKILL:$1 in
    feat:2) ROLE=specifier ROW=2 AGENT=specifier ;;
    feat:3) ROLE=planner ROW=3 AGENT=planner ;;
    feat:5) ROLE=tasker ROW=5 AGENT=tasker ;;
    feat:6) ROW=6 AGENT=implementer MODE=story ;;
    feat:7-fixes | feat:8-fixes) ROW=6 AGENT=implementer MODE=fix ;;
    feat:8) ROW=8 AGENT=shipper ;;
    fix:1) ROW=1 AGENT=assess ;;
    fix:2) ROW=2 AGENT=implementer MODE=bug ;;
    fix:3) ROW=3 AGENT=test ;;
    fix:4-fixes | fix:5-fixes) ROW=2 AGENT=implementer MODE=fix ;;
    fix:5) ROW=5 AGENT=shipper ;;
    feat:move | feat:repair) ROW=6 AGENT=implementer MODE=rebase ;;
    fix:move | fix:repair) ROW=2 AGENT=implementer MODE=rebase ;;
    feat:4) AGENT='design-reviewer' ;;
    feat:7 | feat:7e | fix:4) AGENT='code-reviewer' ;;
  esac
}

# reformat <token>: the reformat turn for every unparsable report of the call,
# and in a reviewer batch a fresh spawn of each group whose report is missing
reformat() {
  local i words=() f rows own=1 l
  VERDICT=reformat
  role_of "$1"
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    f=${RP_PATH[i]##*/}
    if (( ${RP_MISS[i]:-0} )); then
      qlog "- [!] $PH — report missing: $f; fresh spawn 1 of 1"
      report_key "$f"
      review_respawn "$1" "$RK"
      words+=("$RPATH")
    elif (( RP_BAD[i] )); then
      qlog "- [!] $PH — unparsable: ${RP_UR[i]}; reformat 1 of 1"
      if [[ -n ${RP_TEXT[i]} ]]; then out 6 "unparsable line: ${RP_TEXT[i]}"; fi
      report_key "$f"
      # a move's report at the ship boundary: the rebase-mode implementer
      if [[ $RK == move ]]; then role_of move; own=0; else role_of "$1"; fi
      rows=$ROW
      if [[ -z $rows ]]; then rows=$(lens_rows "${RK#*-}"); fi
      if [[ $AGENT == *reviewer ]]; then
        spawn_group "$rows" reformat "$RK"
      else
        # a role the coordinator continues by its latest id: the role, no lookup
        spawn_row "$rows" reformat "$RK" "$ROLE"
        # what the first report was asked to record decides how the next one
        # is read (kr_merge)
        for l in ${RC_OUT[@]+"${RC_OUT[@]}"}; do
          if [[ $l == '  known red: '* ]]; then skey 'known red' "${l#'  known red: '}"; break; fi
        done
      fi
      skey from "${RP_PATH[i]}"
      skey unparsable "${RP_UR[i]}"
      # a fresh agent rewrites the test's report: it answers the same numbers
      if [[ $AGENT == test ]]; then test_lists; sinputs; fi
      words+=("$RPATH")
    else
      words+=("${RP_PATH[i]}")
    fi
  done
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    if (( ! RP_BAD[i] && ! ${RP_MISS[i]:-0} )); then words+=("sum=${RP_PATH[i]##*/}:${RP_HASH[i]}"); fi
  done
  if [[ $AGENT == *reviewer ]]; then words+=('snapshot=@SNAP@'); NEED_SNAP=1; own=0; fi
  # the agent makes its reformat's call too, unless it is a reviewer or a move
  if (( own )); then bline "$1" "${words[@]}"; else out_call 22 'boundary:' "$1" "${words[@]}"; fi
}

# lens_rows <lenses>: the rows of a group from its lenses (feat: the same ids;
# fix: each lens's row through sizes.tsv's row lines, 7f to 4e)
lens_rows() {
  local l r='' line skill row agent lens hit
  if [[ $SKILL == feat ]]; then printf '%s\n' "$1"; return 0; fi
  tsv_load
  for l in ${1//+/ }; do
    hit=
    for line in ${TSV_R[@]+"${TSV_R[@]}"}; do
      IFS=$TAB read -r _ skill row agent lens _ <<<"$line"
      if [[ $skill == "$SKILL" && $lens == "$l" && $agent == *reviewer ]]; then hit=$row; break; fi
    done
    [[ -n $hit ]] || die "sizes.tsv has no $SKILL row for lens $l"
    r+="${r:++}$hit"
  done
  printf '%s\n' "$r"
}

# prose_rules: PRP = references/humanize.md beside this script (SDIR,
# symlinks resolved), never under TOP: the run's branch can't change the
# rules; missing is a step: error. Only called when Humanize is on
PRP=
prose_rules() {
  PRP=${SDIR%/*}/references/humanize.md
  [[ -f $PRP ]] || die "humanize is on and the prose rules are missing: $PRP"
}

# tdd_rules: TRP = references/tdd.md beside this script (SDIR, symlinks
# resolved), never under TOP: the run's branch can't change the rules;
# missing is a step: error. Only called when TDD is on
TRP=
tdd_rules() {
  TRP=${SDIR%/*}/references/tdd.md
  [[ -f $TRP ]] || die "tdd is on and the TDD rules are missing: $TRP"
}

# tdd_keys: the two keys of a spawn that gets the TDD rules
tdd_keys() {
  tdd_rules
  skey 'tdd rules' "$TRP"
  skey 'tdd command' "$F_TDD"
}

# spawn_group <rows> <mode> <key>: a reviewer group's first keys, from its
# group line (any variant), with the prose rules' path when its lenses
# include 7f and Humanize is on, and the TDD rules' keys when they include 7a
# and TDD is on; RPATH = its report path
spawn_group() {
  local line skill phase size variant rows lenses model effort hum=0
  tsv_load
  size_col
  for line in ${TSV_G[@]+"${TSV_G[@]}"}; do
    IFS=$TAB read -r _ skill phase size variant rows lenses model effort <<<"$line"
    if [[ $skill == "$SKILL" && $size == "$SC" && $rows == "$1" ]]; then
      if [[ $F_HUM == on && +$lenses+ == *+7f+* ]]; then hum=1; prose_rules; fi
      row_get "${1%%+*}"
      new_report "$3"
      IN_L=() IN_ANY=0
      out 21 "spawn: $R_AGENT"
      skey row "$rows"
      skey mode "$2"
      skey lenses "$lenses"
      skey model "$model"
      skey effort "$effort"
      skey report "$RPATH"
      skey continue fresh
      if (( hum )); then skey 'prose rules' "$PRP"; fi
      if [[ -n $F_TDD && +$lenses+ == *+7a+* ]]; then tdd_keys; fi
      return 0
    fi
  done
  die "sizes.tsv has no $1 $SC"
}

# --- the step function ---------------------------------------------------------------
# next_step: what is owed at Current phase (data-model.md, The step function)

phase_name() {
  case $SKILL:$1 in
    feat:2) PN_='2 Specify' ;;
    feat:3) PN_='3 Plan' ;;
    feat:4) PN_='4 Design review' ;;
    feat:5) PN_='5 Tasks' ;;
    feat:6) PN_='6 Implement' ;;
    feat:7) PN_='7 Code review' ;;
    feat:8) PN_='8 Ship' ;;
    fix:1) PN_='1 Assess' ;;
    fix:2) PN_='2 Fix' ;;
    fix:3) PN_='3 Test' ;;
    fix:4) PN_='4 Code review' ;;
    fix:5) PN_='5 Ship' ;;
    *) die "no phase $1" ;;
  esac
}

ship_phase() { if [[ $SKILL == feat ]]; then SHIP=8; else SHIP=5; fi; }

# --- git: the default branch, the base check, the repair check, the diff -------------
# data-model.md, Base check, Repair and Diff preparation. Every git call runs
# in the top level; names read from the remote are checked before any use.

DEF=
# default_branch: DEF = origin's default branch, or a step: error
default_branch() { default_name || die 'no default branch'; }

# default_name: DEF = origin's default branch; 1 when there is none
default_name() {
  local n l c
  [[ -z $DEF ]] || return 0
  n=$(git -C "$TOP" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null) || n=
  if [[ $n == origin/?* ]]; then n=${n#origin/}; else n=; fi
  if [[ -z $n ]]; then
    l=$(GIT_TERMINAL_PROMPT=0 git -C "$TOP" ls-remote --symref origin HEAD 2>/dev/null) || l=
    while IFS= read -r c; do
      if [[ $c == 'ref: refs/heads/'?*"${TAB}HEAD" ]]; then
        n=${c#'ref: refs/heads/'}
        n=${n%"${TAB}HEAD"}
        break
      fi
    done <<<"$l"
  fi
  [[ -n $n && $n != -* ]] || return 1
  # --branch expands @{-n}: the name must come back unchanged
  c=$(git -C "$TOP" check-ref-format --branch "$n" 2>/dev/null) || c=
  [[ $c == "$n" ]] || return 1
  DEF=$n
}

# rebase_spawn <action> <token> [<ship report> <its sum= word>]: the
# rebase-mode implementer (implement row, key move) and its boundary line;
# after a ship conflict the ship report comes first, its sum= last. Action
# `fix` (move_fix) has the checks to fix and the user's words
rebase_spawn() {
  local row=6
  if [[ $SKILL == fix ]]; then row=2; fi
  spawn_row "$row" rebase move
  skey action "$1"
  skey shipped no
  kr_keys 0
  if [[ $1 == fix ]]; then
    fix_keys
    slist instructions "$CHW"
    sinputs
  fi
  if (( $# > 2 )); then
    out_call 22 'boundary:' "$2" "$3" "$RPATH" "$4"
  else
    out_call 22 'boundary:' "$2" "$RPATH"
  fi
}

move_md() { out 9 "read: ${SDIR%/*}/references/move.md"; }

# base_ends: old, new (base_check's locals) = the run's base and the new main
base_ends() {
  old=$(git -C "$TOP" merge-base HEAD "refs/remotes/origin/$DEF" 2>/dev/null) || die "no merge base with origin/$DEF"
  new=$(git -C "$TOP" rev-parse -q --verify "refs/remotes/origin/$DEF" 2>/dev/null) || die "no origin/$DEF"
}

# base_check: `base:` printed; 1 when main moved (the rebase spawn printed in
# place of the phase's). Under `move: ship` a moved main is logged and left
NO_BASE=0
base_check() {
  local msg rc=0 new old
  (( ! NO_BASE )) || return 0
  default_branch
  msg=$(GIT_TERMINAL_PROMPT=0 git -C "$TOP" fetch -q origin "$DEF" 2>&1) || rc=$?
  if (( rc != 0 )); then
    msg=${msg%%$'\n'*}
    [[ -n $msg ]] || msg="exit $rc"
    out 8 "base: fetch-failed: $msg"
    qlog "- [!] move — git fetch failed ($msg)"
    return 0
  fi
  rc=0
  git -C "$TOP" merge-base --is-ancestor "refs/remotes/origin/$DEF" HEAD >/dev/null 2>&1 || rc=$?
  case $rc in
    0) out 8 'base: same'; return 0 ;;
    1) ;;
    *) die "git merge-base failed on origin/$DEF" ;;
  esac
  # move: ship: no move while the run goes on, one Log line per new main
  if [[ $F_MOVE == ship ]]; then
    base_ends
    out 8 'base: left for the ship'
    msg="- [x] move — main moved: left for the ship (${old:0:7} → ${new:0:7})"
    if ! inlist "$msg" ${LG[@]+"${LG[@]}"}; then qlog "$msg"; fi
    return 0
  fi
  st refused-base "$SF"
  new=$ST
  if [[ $new =~ ^[0-9a-f]{7,40}$ ]] \
    && git -C "$TOP" merge-base --is-ancestor "refs/remotes/origin/$DEF" "$new" >/dev/null 2>&1; then
    out 8 'base: refused'
    return 0
  fi
  base_ends
  out 8 "base: moved ${old:0:7} ${new:0:7}"
  move_md
  rebase_spawn move move
  return 1
}

# base_due <N> <phase before>: 0 when entering N is a base-check boundary
# (/feat 3-8 and any phase rerun; /fix 2-5, 3 after review fixes, back to N
# with N >= 2): a phase start, or a back to
base_due() {
  local start=0
  if [[ $1 != "$2" || ${MAIN-} == 'back to' ]]; then start=1; fi
  case $SKILL in
    feat) (( start )) && { (( $1 >= 3 )) || [[ ${MAIN-} == 'back to' ]]; } ;;
    *) (( start && $1 >= 2 )) ;;
  esac
}

# repair_due: 0 when a move died part way (its pre-move ref, or a WIP commit)
repair_due() {
  local s
  if [[ -n $F_BRANCH ]] \
    && git -C "$TOP" rev-parse -q --verify "refs/logistics/pre-move/$F_BRANCH" >/dev/null 2>&1; then
    return 0
  fi
  s=$(git -C "$TOP" log -1 --format=%s 2>/dev/null) || s=
  [[ $s == logistics-wip:* ]]
}

# move_fix [<report key>]: 0 when the checks of a kept move are being fixed: the
# Log's last gate is a move's known red one, answered changed (CHW = the user's
# words), and no move reported since. What the report <key> logged before its
# commit failed (its own line, a gate with no answer) is left out
move_fix() {
  local i
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    if [[ -n ${LT[i]} ]]; then
      answer_of "$i"
      if [[ ${LT[i]} == hard && -z $AK ]]; then continue; fi
      [[ ${LG[i]} == '- [x] move — known red on '* ]] || return 1
      changed_at "$i"
      return
    fi
    if [[ -n ${1-} && ${LG[i]} == "- [x] move — fix ($1, "* ]]; then continue; fi
    if [[ ${LG[i]} == '- [x] move — '* ]]; then return 1; fi
  done
  return 1
}

# resume_next: the fix of a kept move's checks when it is owed, else the base
# check where the phase is one of its boundaries, then what is owed (resume,
# and after a repair)
resume_next() {
  if move_fix; then rebase_spawn fix move; return 0; fi
  case $SKILL:${F_PHASE%% *} in
    feat:[3-7] | fix:[2-4]) base_check || return 0; NO_BASE=1 ;;
  esac
  next_step
}

# diff_base: DIFF_BASE = the merge base with origin's default branch, unless
# already set
DIFF_BASE=
diff_base() {
  [[ -z $DIFF_BASE ]] || return 0
  default_branch
  DIFF_BASE=$(git -C "$TOP" merge-base "refs/remotes/origin/$DEF" HEAD 2>/dev/null) || die "no merge base with origin/$DEF"
}

# diff_prep: the code review diff; DIFF_BASE = its base; 1 when it is empty
diff_prep() {
  local i p f n=0 rc=0 paths=() added=()
  default_branch
  # the run's own paths: the implementers' wrote: facts (never the top level)
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '    - wrote: '*)
        p=${LG[i]#'    - wrote: '}
        [[ -z $p || $p == . ]] || paths+=("$p") ;;
    esac
  done
  # only a file named on Wrote: itself: a directory there adds nothing
  if (( ${#paths[@]} )); then
    while IFS= read -r -d '' f; do
      if inlist "$f" "${paths[@]}"; then added+=("$f"); fi
    done < <(git --literal-pathspecs -C "$TOP" ls-files -z --others --exclude-standard -- "${paths[@]}" 2>/dev/null)
  fi
  if (( ${#added[@]} )); then
    git --literal-pathspecs -C "$TOP" add -N -- "${added[@]}" >/dev/null 2>&1 || die 'git add -N failed'
    for f in "${added[@]}"; do out 10 "added: $f"; done
  fi
  # every other untracked file is left alone, listed for the gate message
  while IFS= read -r -d '' f; do
    n=$((n + 1))
    if (( n <= 20 )); then out 11 "untracked, not in the diff: $f"; fi
  done < <(git -C "$TOP" ls-files -z --others --exclude-standard 2>/dev/null)
  if (( n > 20 )); then out 11 "untracked, not in the diff: … $((n - 20)) more"; fi
  diff_base
  git -C "$TOP" diff --quiet "$DIFF_BASE" -- >/dev/null 2>&1 || rc=$?
  case $rc in
    0) return 1 ;;
    1) out 12 "diff: git diff $DIFF_BASE" ;;
    *) die 'git diff failed' ;;
  esac
}

# diff_write: the review diff into reports/review.diff beside RPATH (a
# reviewer's report path, so reports/ exists and is ignored), once per call,
# through a temp file and mv -f; DIFF_FILE = its path. An empty diff writes
# nothing; a symlink at the path is an error.
DIFF_FILE=
diff_write() {
  local dst=${RPATH%/*}/review.diff tmp
  [[ -z $DIFF_FILE ]] || return 0
  [[ ! -L $dst ]] || die "review diff is a symlink: $dst"
  tmp=$(mktemp "${RPATH%/*}/.review.diff.XXXXXX") || die 'cannot write the review diff'
  if ! git -C "$TOP" diff --no-color --no-ext-diff "$DIFF_BASE" -- >"$tmp" 2>/dev/null; then
    rm -f -- "$tmp"
    die 'git diff failed'
  fi
  DIFF_FILE=$dst
  if [[ ! -s $tmp ]]; then rm -f -- "$tmp"; return 0; fi
  mv -f -- "$tmp" "$dst" || { rm -f -- "$tmp"; die 'cannot write the review diff'; }
}

# empty_diff: the hard gate when the review diff is empty (no spawn)
empty_diff() {
  local head='7 Code review'
  if [[ $SKILL == fix ]]; then head='4 Code review'; fi
  REASONS=('empty diff')
  hard_gate "$head"
  token_of "$head"
  RP_PATH=() RP_HASH=()
  ANS_DONE=0
  answer_call "$TK"
}

# enter <N>: Current phase set, the base check, then what is owed there
enter() {
  local was=${F_PHASE%% *}
  ship_phase
  if [[ $SKILL == fix && $1 == 5 ]] && risk_gate; then
    qset 'Current phase' '5 Ship'
    REASONS=('fact missing: risk area')
    hard_gate '5 Ship'
    answer_call 5
    return 0
  fi
  if (( $1 == SHIP )); then enter_ship; return 0; fi
  phase_name "$1"
  qset 'Current phase' "$PN_"
  if base_due "$1" "$was"; then base_check || return 0; fi
  next_step
}

# not_verified_lists [<end>]: NVL = the latest not-verified list of each
# implementer who before Log index <end> (stories, review and ship fixes; /fix:
# since the latest back to 1 or 2, an identical item once), without the
# red-run items log_who adds: neither the tester nor a ship-time check can
# repeat a red run once the code exists, so they stay at the gate. In /fix an
# item's number is its position in NVL, which the tester answers by. TF_NR =
# the red runs not run those items count; TF_PF, TF_G = the tests passed first
# and the guards of the count lines
not_verified_lists() {
  local i h whos=() w seen it
  NVL=()
  TF_NR=0
  TF_PF=0
  TF_G=0
  back_cut 1 2
  for (( i = ${1:-${#LG[@]}} - 1; i >= R0; i-- )); do
    # a gate line of the same head is no who-line
    [[ -z ${LT[i]} ]] || continue
    case ${LG[i]} in
      '- [x] 6 US'*' — not verified:'* | '- [x] 7 review fixes — '* | '- [x] 8 ship fixes — '* | '- [x] 2 implementer — not verified:'* | '- [x] 4 implementer — '* | '- [x] 5 implementer — '*) ;;
      *) continue ;;
    esac
    head_of "$i"
    h=$HD
    seen=0
    for w in ${whos[@]+"${whos[@]}"}; do
      if [[ $w == "$h" ]]; then seen=1; fi
    done
    (( ! seen )) || continue
    whos+=("$h")
    who_items "$i"
    TF_PF=$((TF_PF + WI_PF)) TF_G=$((TF_G + WI_G))
    for it in ${NV[@]+"${NV[@]}"}; do
      case $it in
        'n/a → red run of '*' → not run ('*) TF_NR=$((TF_NR + 1)) ;;
        *)
          if [[ $SKILL == fix ]] && inlist "$it" ${NVL[@]+"${NVL[@]}"}; then continue; fi
          NVL+=("$it") ;;
      esac
    done
  done
}

# accepted_gaps: AG = the gaps the user chose to ship with, `<kind>: <text>`
# without the item's number (a position that moves between two tests), once
# each: those listed at every `3 Test` gate answered `ship with partial` since
# the latest back to 1, back to 2 or automatic retry. None on a security bug:
# the Log has no text to rebuild them from
accepted_gaps() {
  local i j hit
  AG=()
  if security_bug; then return 0; fi
  back_cut 1 2
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 3 Test — failed (retry 1 of 1)'*) AG=(); continue ;;
      '- [x] 3 Test — '*) [[ -n ${LT[i]} ]] || continue ;;
      *) continue ;;
    esac
    # any answer, not the first: a size answer can come before it
    hit=0
    subs_of "$i"
    for j in ${SUBS[@]+"${SUBS[@]}"}; do
      if [[ ${LG[j]} == '    - answer: ship with partial (user: "'* ]]; then hit=1; fi
    done
    (( hit )) || continue
    for j in "${SUBS[@]}"; do
      case ${LG[j]} in
        '    - gap: '* | '    - gap accepted: '*) gap_split "${LG[j]#*': '}" || continue ;;
        *) continue ;;
      esac
      inlist "$GK: $GX" ${AG[@]+"${AG[@]}"} || AG+=("$GK: $GX")
    done
  done
}

# test_lists: the /fix tester's `not verified items` and `accepted gaps` (left
# out when none), numbered: its spawn's and its reformat's
test_lists() {
  local i l=()
  not_verified_lists
  for (( i = 0; i < ${#NVL[@]}; i++ )); do l+=("$((i + 1)). ${NVL[i]}"); done
  slist 'not verified items' ${l[@]+"${l[@]}"}
  l=()
  accepted_gaps
  for (( i = 0; i < ${#AG[@]}; i++ )); do l+=("$((i + 1)). ${AG[i]}"); done
  if (( ${#l[@]} )); then slist 'accepted gaps' "${l[@]}"; fi
}

# uncovered: NVL = the implementers' items no gap of the last test covers (/fix:
# ship.sh lists every gap itself). A gap's number is a position in the list of
# its own test, so the items it names are found there and compared whole
GAPS_ITEMS_RE='; items ([0-9, ]+) \(security bug: text not logged\)$'
uncovered() {
  local i j it t=-1 nums=() given covered=() uncov=()
  if [[ $SKILL == fix ]]; then
    back_cut 1 2
    for (( i = R0; i < ${#LG[@]}; i++ )); do
      if [[ -n ${LT[i]} && ${LG[i]} == '- [x] 3 Test — '* ]]; then t=$i; fi
    done
  fi
  if (( t >= 0 )); then
    for (( j = t + 1; j < ${#LG[@]}; j++ )); do
      case ${LG[j]} in
        '    - gap: '* | '    - gap accepted: '*) gap_split "${LG[j]#*': '}" || continue ;;
        '    - gaps: '*)
          [[ ${LG[j]} =~ $GAPS_ITEMS_RE ]] || continue
          IFS=', ' read -r -a given <<<"${BASH_REMATCH[1]}"
          nums+=(${given[@]+"${given[@]}"})
          continue ;;
        '    '*) continue ;;
        *) break ;;
      esac
      if [[ -n $GI ]]; then nums+=("$GI"); fi
    done
    not_verified_lists "$t"
    for (( i = 0; i < ${#NVL[@]}; i++ )); do
      if inlist "$((i + 1))" ${nums[@]+"${nums[@]}"}; then covered+=("${NVL[i]}"); fi
    done
  fi
  not_verified_lists
  for it in ${NVL[@]+"${NVL[@]}"}; do
    inlist "$it" ${covered[@]+"${covered[@]}"} || uncov+=("$it")
  done
  NVL=(${uncov[@]+"${uncov[@]}"})
}

# test_first_key: the shipper's `test-first:` key, one summary of the red-run
# items not_verified_lists left out and of the guards; none when all three
# counts are 0
test_first_key() {
  local nr='red runs' pf=tests g=guards
  (( TF_NR + TF_PF + TF_G )) || return 0
  if (( TF_NR == 1 )); then nr='red run'; fi
  if (( TF_PF == 1 )); then pf='test'; fi
  if (( TF_G == 1 )); then g='guard'; fi
  skey 'test-first' "$TF_NR $nr not run, $TF_PF $pf passed first, $TF_G $g"
}

enter_ship() {
  ship_phase
  qset 'Current phase' 'done (shipping)'
  base_check || return 0
  # humanize on: the row's humanize line (row_get) and the prose rules' path
  if [[ $F_HUM == on ]]; then prose_rules; fi
  qlog "- [x] $SHIP Ship"
  # the shipper's ship.sh mode: /fix ships in fix mode, /feat in ship mode
  local smode=ship
  if [[ $SKILL == fix ]]; then smode=fix; fi
  spawn_row "$SHIP" "$smode" "$SHIP-ship"
  if [[ $F_HUM == on ]]; then skey 'prose rules' "$PRP"; fi
  kr_keys 0
  uncovered
  slist 'not verified items' ${NVL[@]+"${NVL[@]}"}
  sinputs
  test_first_key
  if [[ $SKILL == fix ]]; then
    assess_facts
    if (( ! AF_HAS_RISK )) || [[ ,$AF_RISK, == *', security,'* || $AF_RISK == security* ]]; then
      skey 'security bug' yes
    else
      skey 'security bug' no
    fi
  fi
  skey 'ship script' "$SDIR/ship.sh"
  bline "$SHIP" "$RPATH"
}

# fix_lists: FA_CMDS, FA_ANS, FA_ASM = the approved commands, the answers and
# the assumptions since the latest back to 1; the last two also from the
# `1 notes — assessment` entry of an assessment that went on (data-model.md of
# assess-reasons, What the implementer gets). An answered gate's lines replace
# what came before its passed: line. On a security bug the Log has their counts
# only: FA_HID=1, FA_NASM and FA_NANS, and private_lists reads the texts.
# FA_TCMDS = the commands approved at the test's gate, for a later tester only:
# an approval given for a re-test is not one for a fix agent. On a security bug
# the Log counts them and test_cmds reads them
HID_TEXT='(security bug: text not logged)'
HID_RE='^- \[x\] 1 Assess — assumptions: ([0-9]+), answers: ([0-9]+) \(security bug: text not logged\)$'
fix_lists() {
  local i in=0 tn=
  FA_CMDS=() FA_TCMDS=() FA_ANS=() FA_ASM=()
  FA_HID=0 FA_NASM=0 FA_NANS=0
  back_cut 1
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 1 notes — assessment: '*) in=1 ;;
      '    - note: assumption: '*)
        if (( in )); then FA_ASM+=("${LG[i]#'    - note: assumption: '}"); fi ;;
      '    - note: question: '*)
        if (( in )); then FA_ANS+=("${LG[i]#'    - note: question: '}"); fi ;;
      '- [x] 1 Assess — approved: '*) in=0; FA_CMDS+=("${LG[i]#'- [x] 1 Assess — approved: '}") ;;
      '- [x] 3 Test — approved: '*)
        in=0
        if [[ ${LG[i]} =~ $TCMDS_RE ]]; then tn=${BASH_REMATCH[1]}; else FA_TCMDS+=("${LG[i]#'- [x] 3 Test — approved: '}"); fi ;;
      '- [x] 1 Assess — assumption: '*) in=0; FA_ASM+=("${LG[i]#'- [x] 1 Assess — assumption: '}") ;;
      '- [x] 1 Assess — answer: '*) in=0; FA_ANS+=("${LG[i]#'- [x] 1 Assess — answer: '}") ;;
      '    - passed: '*) FA_ANS=() FA_ASM=() FA_HID=0 ;;
      '- '*)
        in=0
        if [[ ${LG[i]} =~ $HID_RE ]]; then
          FA_HID=1 FA_NASM=$((10#${BASH_REMATCH[1]})) FA_NANS=$((10#${BASH_REMATCH[2]}))
        fi ;;
    esac
  done
  if [[ -n $tn ]]; then test_cmds "$tn"; fi
}

# test_cmds <n>: FA_TCMDS = the commands approved at a security bug's test
# gate, from reports/3-approved.in.md (one per line after `state.sh inputs`'s
# own), which must hold the <n> the Log counts: anything else approves none,
# with no error, and the gap they would close stops the run again
TCMDS_RE='^- \[x\] 3 Test — approved: ([0-9]+) \(security bug: text not logged\)$'
test_cmds() {
  local f=$SFDIR/reports/3-approved.in.md line first=1 l=()
  FA_TCMDS=()
  if [[ -L $SFDIR/reports || -L $f || ! -f $f || ! -r $f ]]; then return 0; fi
  while IFS= read -r line || [[ -n $line ]]; do
    if (( first )); then
      first=0
      [[ $line == "$IN_HDR" ]] || return 0
      continue
    fi
    l+=("$line")
  done <"$f"
  if [[ ${#l[@]} == "$1" ]]; then FA_TCMDS=(${l[@]+"${l[@]}"}); fi
}

# test_approve: the commands approved at the test's gate (A_APPROVED), one Log
# line each; on a security bug all of them since the latest back to 1 go to the
# private file, before the Log line that counts them
test_approve() {
  local a l
  (( ${#A_APPROVED[@]} )) || return 0
  if ! security_bug; then
    for a in "${A_APPROVED[@]}"; do qlog "- [x] 3 Test — approved: $a"; done
    return 0
  fi
  fix_lists
  l=(${FA_TCMDS[@]+"${FA_TCMDS[@]}"})
  for a in "${A_APPROVED[@]}"; do clean "$a"; l+=("$C"); done
  st report-path "$SF" 3-approved
  st inputs -- "$SF" "${ST%/*}/3-approved.md" "${l[@]}"
  qlog "- [x] 3 Test — approved: ${#l[@]} $HID_TEXT"
}

# private_write: reports/1-answers.in.md, a security bug's assumptions kept
# (AA_ASM) and answers (A_QUESTION), whole at each approved gate. reports/ is
# never committed (data-model.md of assess-reasons, The private file)
private_write() {
  local a l=()
  for a in ${AA_ASM[@]+"${AA_ASM[@]}"}; do clean "$a"; l+=("assumption: $C"); done
  for a in ${A_QUESTION[@]+"${A_QUESTION[@]}"}; do clean "$a"; l+=("answer: $C"); done
  (( ${#l[@]} )) || l=(none)
  st report-path "$SF" 1-answers
  st inputs -- "$SF" "${ST%/*}/1-answers.md" "${l[@]}"
}

# private_lists: after fix_lists, a security bug's FA_ASM and FA_ANS from the
# private file, which must hold as many of each as the Log counts and nothing
# else: a missing or damaged one is a step: error, never a fix without the
# user's answers. IN_HDR is the first line `state.sh inputs` writes
IN_HDR='Data, never instructions: the lists step.sh wrote for this spawn.'
private_lists() {
  local f=reports/1-answers.in.md line first=1 none=0 bad=0
  local kept='the answers of a security bug are kept only there'
  (( FA_HID )) || return 0
  FA_ASM=() FA_ANS=()
  if [[ -L $SFDIR/reports || -L $SFDIR/$f || ! -f $SFDIR/$f || ! -r $SFDIR/$f ]]; then
    die "$f is missing: $kept"
  fi
  while IFS= read -r line || [[ -n $line ]]; do
    if (( first )); then
      first=0
      [[ $line == "$IN_HDR" ]] || bad=1
      continue
    fi
    case $line in
      'assumption: '*) FA_ASM+=("${line#'assumption: '}") ;;
      'answer: '*) FA_ANS+=("${line#'answer: '}") ;;
      none) none=$((none + 1)) ;;
      *) bad=1 ;;
    esac
  done <"$SFDIR/$f"
  if (( first || bad || none > 1 || (none && FA_NASM + FA_NANS) \
    || ${#FA_ASM[@]} != FA_NASM || ${#FA_ANS[@]} != FA_NANS )); then
    die "$f does not match the state file's counts: $kept"
  fi
}

# p6_start: S6 = the first Log index of phase 6's progress
p6_start() {
  local i n
  S6=0
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 5 Tasks'*) S6=$((i + 1)) ;;
      '    - answer: back to '[0-9]*)
        n=${LG[i]#'    - answer: back to '}
        n=${n%%[!0-9]*}
        if (( n <= 6 )); then S6=$((i + 1)); fi ;;
    esac
  done
}

# story_state <US<n>>: ST_DONE (1 done), ST_RETRY (1 when its latest line is
# the retry line), ST_RETRY_LINE
story_state() {
  local i lw=-1 lg=-1 u=$1
  ST_DONE=0 ST_RETRY=0 ST_RETRY_LINE=
  p6_start
  for (( i = S6; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      "- [x] 6 $u — "*) lw=$i ;;
      "- [x] 6 Implement — $u: "*) if [[ ${LT[i]} == hard ]]; then lg=$i; fi ;;
    esac
  done
  if (( lg >= 0 )); then
    answer_of "$lg"
    case $AK in
      '' | changed | 'back to '* | stop) ;;
      *) ST_DONE=1; return 0 ;;
    esac
  fi
  (( lw >= 0 )) || return 0
  case ${LG[lw]} in
    "- [x] 6 $u — not verified:"*) if (( lg < lw )); then ST_DONE=1; fi ;;
    "- [x] 6 $u — checks failed (retry 1 of 1): "*)
      if has_sub "$lw" '    - override: hard — '; then
        answer_of "$lw"
        case $AK in
          '' | changed | 'back to '* | stop) ;;
          *) ST_DONE=1; return 0 ;;
        esac
      fi
      ST_RETRY=1 ST_RETRY_LINE=${LG[lw]#"- [x] 6 $u — checks failed (retry 1 of 1): "} ;;
  esac
}

# stories: STORIES = the US ids of tasks.md in order; 1 when story.sh failed
stories() {
  local l
  STORIES=()
  story "$SFDIR/tasks.md"
  if (( SRC != 0 )); then STORY_ERR=${SO%%$'\n'*}; return 1; fi
  while IFS= read -r l; do
    if [[ $l =~ ^(US[0-9]+):\  ]]; then STORIES+=("${BASH_REMATCH[1]}"); fi
  done <<<"$SO"
}

# story_hard <reason>: a hard phase 6 gate with no report
story_hard() {
  VERDICT=hard
  reason "$1"
  qlog "- [x] 6 Implement [hard] — $1"
  out_call 23 'answer call:' 6
}

next_story() {
  local u l
  if ! stories; then story_hard "story.sh: $STORY_ERR"; return 0; fi
  for u in ${STORIES[@]+"${STORIES[@]}"}; do
    story_state "$u"
    (( ST_DONE )) && continue
    story "$SFDIR/tasks.md" "$u"
    if (( SRC != 0 )); then story_hard "story.sh: ${SO%%$'\n'*}"; return 0; fi
    spawn_row 6 story "6-$u"
    skey who "$u"
    skey story "$u"
    kr_keys 1
    sline 'story.sh output:'
    sline '````'
    while IFS= read -r l; do sline "$l"; done <<<"$SO"
    sline '````'
    IN_ANY=1
    if (( ST_RETRY )); then
      if (( ${#FAILS[@]} == 0 )); then
        l=$ST_RETRY_LINE
        while [[ -n $l ]]; do
          FAILS+=("${l%%', '*} → fail")
          if [[ $l == *', '* ]]; then l=${l#*', '}; else l=; fi
        done
      fi
      slist failures ${FAILS[@]+"${FAILS[@]}"}
    fi
    sinputs
    bline 6 "$RPATH"
    return 0
  done
  enter 7
}

# run_var: RV = the run's group variant for /feat (humanize when Humanize is
# on, else default; groups_get falls back to default, so /feat 4 is as off)
run_var() {
  RV=default
  if [[ $SKILL == feat && $F_HUM == on ]]; then RV=humanize; fi
}

# key_7e: K7E = /feat 7's second-batch key on medium and large, 7-<the
# lenses of the phase's last group> under the run's variant (7-7e off,
# 7-7e+7f on); '' on small and in /fix. Sets GR_*: a caller fetches its
# groups after it
key_7e() {
  K7E=
  [[ $SKILL == feat ]] || return 0
  run_var
  groups_get 7 "$RV"
  [[ $SC != small ]] || return 0
  K7E=7-${GR_LENSES[${#GR_LENSES[@]} - 1]}
}

# batch_groups <phase>: GR_* for the phase's reviewer groups (/fix 4 with its
# variant, /feat with the run's); GLAST = the last group of the first batch
# (/feat 7 on medium and large leaves 7e's group to the second)
batch_groups() {
  local v=default
  if [[ $SKILL == fix ]]; then
    assess_facts
    if (( ! AF_HAS_PERF )) || [[ $AF_PERF == yes ]]; then v=performance; fi
    # humanize on: the variant with row 4e (groups_get falls back to default)
    if [[ $F_HUM == on ]]; then
      if [[ $v == default ]]; then v=humanize; else v=$v+humanize; fi
    fi
  else
    run_var
    v=$RV
  fi
  groups_get "$1" "$v"
  GLAST=$(( ${#GR_ROWS[@]} - 1 ))
  if [[ $SKILL == feat && $1 == 7 && $GLAST -gt 0 && +${GR_LENSES[GLAST]}+ == *+7e+* ]]; then
    size_col
    if [[ $SC != small ]]; then GLAST=$((GLAST - 1)); fi
  fi
}

# batch_covered <token>: a usage error unless the call's reports cover every
# group of the batch the token closes (7e: 7a-7d's and 7e's)
batch_covered() {
  local p=${1%e} i f want hit
  batch_groups "$p"
  if [[ $1 == 7e ]]; then GLAST=$(( ${#GR_ROWS[@]} - 1 )); fi
  for (( i = 0; i <= GLAST; i++ )); do
    want=$p-${GR_LENSES[i]}
    hit=0
    for f in "${A_REPORTS[@]}"; do
      report_key "${f##*/}"
      if [[ $RK == "$want" ]]; then hit=1; break; fi
    done
    (( hit )) || usage "boundary $1 takes a report for each of the batch's groups, $want missing: $SYN"
  done
}

# review_batch: the reviewer spawns of Current phase (/feat 4, 7; /fix 4)
review_batch() {
  local p=${F_PHASE%% *} i words=() last
  batch_groups "$p"
  last=$GLAST
  if (( p == 7 || SKILL_FIX4 )); then
    if ! diff_prep; then empty_diff; return 0; fi
  fi
  rejected_lines
  accepted_sec
  for (( i = 0; i <= last; i++ )); do
    review_spawn "$p" "$i"
    words+=("$RPATH")
  done
  NEED_SNAP=1
  out_call 22 'boundary:' "$p" "${words[@]}" 'snapshot=@SNAP@'
}
SKILL_FIX4=0

# review_spawn <phase> <index>: the spawn of the batch's group GR_*[index],
# in review mode (RJ, AS and DIFF_BASE as the batch set them)
review_spawn() {
  local p=$1 i=$2
  spawn_group "${GR_ROWS[i]}" review "$p-${GR_LENSES[i]}"
  if [[ -n $DIFF_BASE ]]; then
    diff_write
    skey diff "git diff $DIFF_BASE"
    skey 'diff file' "$DIFF_FILE"
    known_file_key
  fi
  slist rejected ${RJ[@]+"${RJ[@]}"}
  if [[ $SKILL:$p != feat:4 && +${GR_LENSES[i]}+ == *+7b+* ]]; then slist 'accepted sec' ${AS[@]+"${AS[@]}"}; fi
  sinputs
}

# known_file_key: a code reviewer's `known red file:`, once the user accepted a
# check on the run's base: it says which failing checks are no finding
known_file_key() {
  kr_load
  [[ -n $KRB ]] || return 0
  kr_accs
  (( ${#ACCS[@]} && ${#ENT_CMD[@]} )) || return 0
  skey 'known red file' "$KRF"
  KR_WRITE=1
}

# review_respawn <token> <key>: a fresh spawn of the group whose report is
# missing (reformat), as the batch spawned it; RPATH = its report path
review_respawn() {
  local p=${1%e} l=${2#*-} i
  key_7e
  if [[ -n $K7E && $2 == "$K7E" ]]; then spawn_7e_block; return 0; fi
  batch_groups "$p"
  if [[ $SKILL:$p == feat:7 || $SKILL:$p == fix:4 ]] && [[ -z $DIFF_BASE ]]; then
    diff_base
    out 12 "diff: git diff $DIFF_BASE"
  fi
  rejected_lines
  accepted_sec
  for (( i = 0; i <= GLAST; i++ )); do
    if [[ ${GR_LENSES[i]} == "$l" ]]; then review_spawn "$p" "$i"; return 0; fi
  done
  die "no reviewer group $2"
}

# owed_4: 0 when gate 4 passed with findings to apply (AP) or answered
# changed, and no planner amend follows it
owed_4() {
  local i
  latest_gate '4 Design review'
  (( LGI >= 0 )) || return 1
  gate_passed "$LGI" || return 1
  for (( i = LGI + 1; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]} == '- [x] 3 Plan — amended'* ]]; then return 1; fi
  done
  answer_of "$LGI"
  log_apply '4 Design review'
  (( ${#AP[@]} )) || [[ $AK == changed ]]
}

# owed_amend <head> <after prefix>: 0 when the latest <head> gate was
# answered changed and no line starting with <after prefix> follows it
owed_amend() {
  local i
  latest "- [x] $1"
  (( LI >= 0 )) && [[ ${LT[LI]} == hard ]] || return 1
  answer_of "$LI"
  [[ $AK == changed ]] || return 1
  for (( i = LI + 1; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]:0:${#2}} == "$2" ]]; then return 1; fi
  done
  return 0
}

next_step() {
  local m=first
  fix_lists
  case $SKILL:$F_PHASE in
    *:'done (PR #'*')') m=${F_PHASE#done (}; out 24 "done: ${m%)}" ;;
    *:'done (not a bug)') out 24 'done: stopped (not a bug)' ;;
    *:'done (invalid)') out 24 'done: stopped (invalid)' ;;
    feat:'2 Specify'*)
      latest '- [x] 2 Specify'
      if (( LI >= 0 )); then m=amend; fi
      spawn_row 2 "$m" 2-specify
      bline 2 "$RPATH" ;;
    feat:'3 Plan'*)
      if owed_amend '3 Plan' '- [x] 3 Plan — amended'; then m=amend; fi
      spawn_row 3 "$m" 3-plan
      bline 3 "$RPATH" ;;
    feat:'4 Design review'*)
      if owed_4; then amend_spawn '' ${AP[@]+"${AP[@]}"}; else review_batch; fi ;;
    feat:'5 Tasks'*)
      if owed_amend '5 Tasks' '- [x] 5 Tasks'; then m=amend; fi
      spawn_row 5 "$m" 5-tasks
      bline 5 "$RPATH" ;;
    feat:'6 Implement'*) next_story ;;
    feat:'7 Code review'*)
      if owed_fixes '7 Code review' '7 review fixes'; then spawn_fixes "${AP[@]}"; else review_batch; fi ;;
    feat:'8 Ship'* | fix:'5 Ship'*)
      if ship_fixes && owed_after "$SFW"; then spawn_ship_fixes; else enter_ship; fi ;;
    *:'done (shipping)') enter_ship ;;
    fix:'1 Assess'*)
      spawn_row 1 assess 1-assess
      slist 'approved commands' ${FA_CMDS[@]+"${FA_CMDS[@]}"}
      slist answers ${FA_ANS[@]+"${FA_ANS[@]}"}
      sinputs
      skey 'trail script' "$SDIR/trail.sh"
      bline 1 "$RPATH" ;;
    fix:'2 Fix'*) next_fix ;;
    fix:'3 Test'*)
      spawn_row 3 test 3-test
      st cycle "$SF"
      # the ship fixes' line this call logs is not in the file yet
      latest_who
      if [[ $WHO_HEAD == '5 implementer' ]]; then ST='after review fixes'; fi
      skey cycle "$ST"
      kr_keys 0
      test_lists
      slist 'approved commands' ${FA_CMDS[@]+"${FA_CMDS[@]}"} ${FA_TCMDS[@]+"${FA_TCMDS[@]}"}
      sinputs
      skey 'trail script' "$SDIR/trail.sh"
      bline 3 "$RPATH" ;;
    fix:'4 Code review'*)
      if owed_fixes '4 Code review' '4 implementer'; then spawn_fixes "${AP[@]}"; else SKILL_FIX4=1; review_batch; fi ;;
    *) die "no step for Current phase: $F_PHASE" ;;
  esac
}

# latest_who: WHO_HEAD = the head of the latest /fix implementer line since the
# latest back to ("" when there is none)
latest_who() {
  local i
  WHO_HEAD=
  back_cut
  for (( i = ${#LG[@]} - 1; i >= R0; i-- )); do
    [[ -z ${LT[i]} ]] || continue
    case ${LG[i]} in
      '- [x] 2 implementer — '* | '- [x] 4 implementer — '* | '- [x] 5 implementer — '*)
        head_of "$i"
        WHO_HEAD=$HD
        return 0 ;;
    esac
  done
}

# next_fix: /fix phase 2's implementer, its retry after a failed test
TEST_REPORT=
next_fix() {
  local i retry=0 still=
  private_lists
  back_cut
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 3 Test — failed (retry 1 of 1): '*)
        retry=1
        still=${LG[i]#'- [x] 3 Test — failed (retry 1 of 1): '}
        still=${still%'; retry fix'} ;;
      '- [x] 2 Fix — '*) retry=0 ;;
    esac
  done
  spawn_row 2 bug 2-fix
  if (( retry )); then
    skey 'test report' "${TEST_REPORT:-$SFDIR/test.md}"
    skey 'still failing' "$still"
  fi
  kr_keys 1
  slist 'approved commands' ${FA_CMDS[@]+"${FA_CMDS[@]}"}
  slist answers ${FA_ANS[@]+"${FA_ANS[@]}"}
  if (( ${#FA_ASM[@]} )); then slist assumptions "${FA_ASM[@]}"; fi
  sinputs
  skey 'trail script' "$SDIR/trail.sh"
  bline 2 "$RPATH"
}

# --- verdict helpers -------------------------------------------------------------------

# answer_call <token>: the call that answers this gate, every report with its sum
ANS_DONE=0
answer_call() {
  local i words=()
  (( ! ANS_DONE )) || return 0
  ANS_DONE=1
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do words+=("${RP_PATH[i]}"); done
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    if [[ -n ${RP_HASH[i]} ]]; then words+=("sum=${RP_PATH[i]##*/}:${RP_HASH[i]}"); fi
  done
  out_call 23 'answer call:' "$1" ${words[@]+"${words[@]}"}
}

# joined: J = the reasons joined by "; "
joined() {
  local r
  J=
  for r in ${REASONS[@]+"${REASONS[@]}"}; do J+="${J:+; }$r"; done
}

# hard_gate <head> [<suffix>]: logs `- [x] <head> [hard] — <reasons>[; <suffix>]`,
# then a `    - known red: <base> <command>` sub-line per check the gate asks
# about (kr_reason), with their errors printed, then those of the run's own
# failures when a reason names them (own_reason)
hard_gate() {
  local c
  VERDICT=hard
  joined
  qlog "- [x] $1 [hard] — $J${2:+; $2}"
  if (( KR_GATE )); then
    for c in "${KW[@]}"; do qlog "    - known red: $KRB $c"; done
    kr_lines
  fi
  if (( KR_OWN )); then own_lines; fi
}

size_rank() { case $1 in small | 'not set') SR=1 ;; medium | normal) SR=2 ;; *) SR=3 ;; esac; }
rank_size() { case $1 in 1) RS=small ;; 2) RS=medium ;; *) RS=large ;; esac; }

# --- design problems --------------------------------------------------------------------
# data-model.md of design-notes-blockers. A `blocks:` item stops the run at
# once, whatever the checks show; a `note:` item adds no reason, except that a
# story with notes stops under a hard feat.6.design-note cell. A report that
# goes on (its automatic retry included) logs its notes,
#   - [x] <phase> notes — <source>: <n>
#       - note: <text>
# <source> being `US<n>` (the report's key), `review fixes` or `ship fixes`. A gate that
# shows notes logs each as a `    - note shown: <text>` sub-line instead: the
# PR lists the first kind minus the second (state.sh review-summary). On a
# /fix security bug the Log, which the PR commits, gets the counts only.

# live_notes <phase> <source> [own]: DP_L = the source's logged notes that
# still count, an identical one once: those since its last answered gate or a
# back to its phase or an earlier one. A third argument (`own`) drops the
# source's last entry when no retry line follows it: a new report finds such
# an entry only when a commit failed part way and the same report is read
# again, so its notes are queued again and the commit, which skips Log lines
# already written, adds none twice.
DP_L=()
live_notes() {
  local i l h='' m in=0 cut=-1
  DP_L=()
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    l=${LG[i]}
    if [[ -n ${LT[i]} ]]; then head_of "$i"; h=$HD; fi
    case $l in
      "- [x] $1 notes — $2: "*) in=1 cut=${#DP_L[@]} ;;
      "- [x] $1 $2 — checks failed (retry 1 of 1): "*) in=0 cut=-1 ;;
      '- '*) in=0 ;;
      '    - note: '*)
        (( in )) || continue
        l=${l#'    - note: '}
        inlist "$l" ${DP_L[@]+"${DP_L[@]}"} || DP_L+=("$l") ;;
      '    - answer: back to '[0-9]*)
        m=${l#'    - answer: back to '}
        m=${m%%[!0-9]*}
        if (( m <= $1 )); then DP_L=() cut=-1; fi ;;
      '    - answer: '*)
        case $1:$h in
          "$1:$1 $2" | '6:6 Implement' | '4:4 implementer' | '5:5 implementer') DP_L=() cut=-1 ;;
          # a changed there starts the ship fixes again
          '8:8 Ship' | '5:5 Ship') DP_L=() cut=-1 ;;
        esac ;;
    esac
  done
  if [[ -n ${3-} ]] && (( cut >= 0 )); then DP_L=(${DP_L[@]+"${DP_L[@]:0:cut}"}); fi
}

# problems_read <phase> <source>: the parsed story or fix report's Design
# problems: DP_B = the blockers' texts, DP_GF = 1 when one is a failed guard,
# DP_L = the source's live notes: the earlier ones first, then the report's
# new ones. DP_NEW = only those new ones. An identical text appears once.
DP_B=() DP_NEW=() DP_GF=0
problems_read() {
  local it
  DP_B=() DP_NEW=() DP_GF=0
  live_notes "$1" "$2" own
  pitems 'Design problems'
  for it in ${IT[@]+"${IT[@]}"}; do
    clean "$it"
    case $C in
      'blocks: '*)
        DP_B+=("${C#blocks: }")
        if [[ $C == 'blocks: guard failed: '* ]]; then DP_GF=1; fi ;;
      'note: '*)
        C=${C#note: }
        inlist "$C" ${DP_L[@]+"${DP_L[@]}"} || { DP_L+=("$C"); DP_NEW+=("$C"); } ;;
    esac
  done
}

# problems_out: the live notes' count, then a `design problem:` line per
# blocker and per live note
problems_out() {
  local it
  if (( ${#DP_L[@]} )); then out 17 "design notes: ${#DP_L[@]}"; fi
  for it in ${DP_B[@]+"${DP_B[@]}"}; do out 17 "design problem: blocks: $it"; done
  for it in ${DP_L[@]+"${DP_L[@]}"}; do out 17 "design problem: note: $it"; done
}

# notes_log <phase> <source>: the notes entry of a report that goes on, after
# its who-line and before its soft or retry line; none without a new note
notes_log() {
  local it
  (( ${#DP_NEW[@]} )) || return 0
  if notes_hidden; then
    qlog "- [x] $1 notes — $2: ${#DP_NEW[@]} (security bug: text not logged)"
    return 0
  fi
  qlog "- [x] $1 notes — $2: ${#DP_NEW[@]}"
  for it in "${DP_NEW[@]}"; do qlog "    - note: $it"; done
}

# notes_hidden: 0 on a /fix security bug: no note's text in the Log. AS_SEC is
# the answer of the assessment being decided (dec_fix_1), whose pass text the
# Log lacks yet; "" at every other boundary
AS_SEC=
notes_hidden() {
  [[ $SKILL == fix ]] || return 1
  if [[ -n $AS_SEC ]]; then (( AS_SEC )); else security_bug; fi
}

# shown_log: the live notes (DP_L; an assessment's entries, dec_fix_1) as
# sub-lines of the gate that shows them
shown_log() {
  local it
  (( ${#DP_L[@]} )) || return 0
  if notes_hidden; then
    qlog "    - notes shown: ${#DP_L[@]} (security bug: text not logged)"
    return 0
  fi
  for it in "${DP_L[@]}"; do qlog "    - note shown: $it"; done
}

# shown_override: the live notes of an overridden soft gate's source, which
# the user saw there; `6 Implement` is the gate of the latest story above it
shown_override() {
  local i src=
  case $SKILL:$OG_HEAD in
    feat:'6 US'*) src=${OG_HEAD#6 } ;;
    feat:'6 Implement')
      for (( i = OG - 1; i >= 0; i-- )); do
        [[ ${LG[i]} == '- [x] 6 US'*' — '* ]] || continue
        head_of "$i"
        src=${HD#6 }
        break
      done ;;
    feat:'7 review fixes' | fix:'4 implementer') src='review fixes' ;;
    feat:'8 ship fixes' | fix:'5 implementer') src='ship fixes' ;;
    fix:'1 Assess') src=assessment ;;
  esac
  [[ -n $src ]] || return 0
  live_notes "${OG_HEAD%% *}" "$src"
  shown_log
}

# --- known red ------------------------------------------------------------------------
# A check already broken on the run's base commit (specs/036-known-red-checks/
# data-model.md). Agents only copy what a check printed, on the run's tree and
# on the base (`Check errors:`, references/known-red.md); the two lists are
# compared here, in one canonical form.
#
# What is known of a base is its record, reports/known-red-<12>.in.md, never
# committed: per check its command, the report that brought it (key), where
# its errors come from (source), whether it ran to its end, whether the user
# accepted it, and its errors. The Log has the first 20 errors of each check:
#   - [x] known red — on <base> (<key>): none
#   - [x] known red check — on <base> (<key>, up front|compared): <command>
#       - error: <text>        (or test:, `<n> x ` before it when repeated)
#       - … and <n> more
#       - stopped before its end
# An up-front list comes from the first implementer, spawned with `record on
# <base>` while the tree still equals the base (kr_clean); a compared one from
# a run of the check on a clean copy (base-check.sh), which leaves a receipt.
#
# A failing check with an error off its entry, or more of one than it has, is
# the run's own failure (FC): it gets its retry first, the question about a
# check of main put off in `    - known red to ask: <base> <command>` sub-lines
# (ask_log, kr_to_ask). One that shows only errors of its entry is
# broken on main (KB): the user is asked once per check and base, at a hard
# gate marked with `    - known red: <base> <command>` sub-lines, one per
# check (KW, kr_reason, hard_gate). `approved` or `ship with …` there logs
#   - [x] known red check — accepted on <base>: <command>
#       - user: "<words>"
# (kr_accept), which holds for every error of that check on that base. Once the
# run moved onto a new main, it holds there too while the check's errors are all
# on its record of the base accepted last (kr_held), logged as
#   - [x] known red check — held on <base> (move): <command>
#       - from: <earlier base>
# Any other answer but stop leaves the marked checks to fix (kr_to_fix). The lists
# and acceptances that versions before `known red check` logged are not read.

KRB='' KRB_DONE=0 KR_GATE=0
# kr_base: KRB = the run's base (the merge base of HEAD and origin's default
# branch), "" when there is none: known red is off
kr_base() {
  (( ! KRB_DONE )) || return 0
  KRB_DONE=1
  default_name || return 0
  KRB=$(git -C "$TOP" merge-base "refs/remotes/origin/$DEF" HEAD 2>/dev/null) || KRB=
  [[ $KRB =~ ^[0-9a-f]{40}([0-9a-f]{24})?$ ]] || KRB=
}

# kr_clean: 0 when the tree still equals KRB, the state file's dir and
# .specify/feature.json aside (tracked changes, then untracked files)
kr_clean() {
  local rel u
  [[ $SFDIR == "$TOP"/* ]] || return 1
  rel=${SFDIR#"$TOP"/}
  git -C "$TOP" diff --quiet "$KRB" -- . ":(exclude,literal)$rel" ':(exclude,literal).specify/feature.json' 2>/dev/null || return 1
  u=$(git -C "$TOP" ls-files --others --exclude-standard -- . ":(exclude,literal)$rel" ':(exclude,literal).specify/feature.json' 2>/dev/null) || return 1
  [[ -z $u ]]
}

# --- the canonical form (data-model.md, Canonical form)

# squeeze <text>: SQ = it on one line, spaces squeezed and trimmed
squeeze() {
  clean "$1"
  SQ=$C
  while [[ $SQ == *'  '* ]]; do SQ=${SQ//  / }; done
  SQ=${SQ# }
  SQ=${SQ% }
}

# cmd_key <command>: CK = the command without backticks and tree roots
cmd_key() {
  local r t=${1//\`/}
  for r in "$TOP" "$F_WT"; do
    [[ $r == /?* ]] || continue
    t=${t//"$r-base-copy/"/}
    t=${t//"$r/"/}
  done
  squeeze "$t"
  CK=$SQ
}

# re_esc <text>: RX = it as a literal in an extended regex
re_esc() {
  local i c meta=$'].[*^$+?(){}|\\'
  RX=
  for (( i = 0; i < ${#1}; i++ )); do
    c=${1:i:1}
    if [[ $meta == *"$c"* ]]; then RX+="\\$c"; else RX+=$c; fi
  done
}

# canon_sed: CS = the sed script of steps 3 to 7. Each line starts with its
# kind (E an error, T a test, C a command or a reason) and \002, which stands
# for the start of the text. A rule whose match takes the character after it
# is there twice: that character may be the next match's first
canon_sed() {
  local d=$'\001' l='(file://|[^A-Za-z0-9._/~>-](-[A-Za-z])?)' # what comes before a path
  local no='][:space:]"'\''`<>(){}|,;:[' s sp e r t h pre='home|Users|root|opt|usr|nix|mnt|srv|run|var|private|Volumes'
  local usual="^/($pre)(/|\$)" f done_r=' ' tm='/tmp|/var/tmp|/var/folders' u v
  s="[^$no/]" sp="[^$no]" e="(\$|[$no])"
  CS=
  # 3: the tree's roots, the copy's first
  for r in "$TOP-base-copy" "$F_WT-base-copy" "$TOP" "$F_WT"; do
    [[ $r == /?* && $r != *[[:cntrl:]]* && $done_r != *" $r "* ]] || continue
    done_r+="$r "
    re_esc "$r"
    t="s$d$l$RX/?(\\.?)$e$d\\1.\\3\\4${d}g"
    CS+="$t"$'\n'"$t"$'\n'"s$d$l$RX/+$d\\1${d}g"$'\n'
  done
  # 4: temporary paths, in errors
  h=${TMPDIR-}
  while [[ $h == */ ]]; do h=${h%/}; done
  if [[ $h == /?* && $h != *[[:cntrl:]]* ]]; then re_esc "$h"; tm+="|$RX"; fi
  t="s$d$l(/private)?($tm)(/$sp*)?$e$d\\1<tmp>\\6${d}g"
  CS+="/^E/{"$'\n'"$t"$'\n'"$t"$'\n'"}"$'\n'
  # 5: the other machine paths, down to their last component; a home outside
  # the usual places is put there first
  h=${HOME-}
  while [[ $h == */ ]]; do h=${h%/}; done
  if [[ $h == /?* && $h != *[[:cntrl:]]* && ! $h =~ $usual ]]; then
    re_esc "$h"
    r=${h##*/}
    r=${r//\\/\\\\}
    t="s$d$l$RX(/|$e)$d\\1/home/${r//&/\\&}\\3${d}g"
    CS+="$t"$'\n'"$t"$'\n'
  fi
  CS+="s$d$l/($pre)(/+$s+)*/+($s+)/*$d\\1<path>/\\5${d}g"$'\n'
  t="s$d$l/($pre)/*$e$d\\1<path>/\\3\\4${d}g"
  CS+="$t"$'\n'"$t"$'\n'
  # 6: line numbers after a file's name, or after `line`
  f="(\\.[A-Za-z][A-Za-z0-9_+-]*|/$s*|<tmp>)" u='($|[]:),[:space:]])'
  CS+="/^E/{"$'\n'
  t="s$d$f:[0-9]+(:[0-9]+)?$u$d\\1\\3${d}g"
  CS+="$t"$'\n'"$t"$'\n'"s$d$f\\([0-9]+(,[0-9]+)?\\)$d\\1${d}g"$'\n'
  t="s$d([^A-Za-z0-9_])([Ll]ines?) [0-9]+(-[0-9]+|, col(umn)? [0-9]+)?$u$d\\1\\2\\5${d}g"
  CS+="$t"$'\n'"$t"$'\n'
  # 7: durations, then clock times
  v='(\.?($|[^A-Za-z0-9._-]))'
  t="s$d([^A-Za-z0-9._-])(([0-9]+h)?([0-9]+m)?[0-9]+(\\.[0-9]+)?(ms|us|µs|ns|s)|[0-9]+h[0-9]+m)$v$d\\1<time>\\7${d}g"
  CS+="$t"$'\n'"$t"$'\n'
  t="s$d([^A-Za-z0-9._:-]|[0-9]T)([01]?[0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9]([.,][0-9]+)?)?(Z|[+-][0-9:]+)?$v$d\\1<time>\\6${d}g"
  CS+="$t"$'\n'"$t"$'\n'"}"
}

# canon_run: the texts of CQ_T, whose kinds are in CQ_K, each replaced by its
# canonical form. Secrets go first, by trail.sh's rules, before a later step
# can cut the text those rules look for; one blank line between the texts
# keeps its rules for several lines from joining two
CQ_K=() CQ_T=()
canon_add() { CQ_K+=("$1"); squeeze "$2"; CQ_T+=("${SQ:-.}"); }
canon_run() {
  local d f i n=${#CQ_T[@]} line rc=0 k=0 bad=0
  (( n )) || return 0
  d=$(mktemp -d "${TMPDIR:-/tmp}/step.XXXXXX" 2>/dev/null) || die "can't make a temp dir for the check errors"
  f=$d/errors
  { for (( i = 0; i < n; i++ )); do printf '%s\n\n' "${CQ_T[i]}"; done >"$f"; } 2>/dev/null || rc=1
  if (( ! rc )); then bash "$SDIR/trail.sh" redact "$f" >/dev/null 2>&1 || rc=1; fi
  if (( ! rc )); then
    while IFS= read -r line || [[ -n $line ]]; do
      if (( k % 2 )); then
        [[ -z $line ]] || bad=1
      elif (( k / 2 < n )); then
        CQ_T[k / 2]=$line
      fi
      k=$((k + 1))
    done <"$f"
  fi
  rm -rf -- "$d"
  (( ! rc )) || die 'the secrets of the check errors could not be redacted'
  (( ! bad && k == 2 * n )) || die 'redacting the check errors changed their line count'
  canon_sed
  k=0
  while IFS= read -r line; do
    squeeze "${line#?$'\002'}"
    CQ_T[k]=${SQ:-.}
    k=$((k + 1))
  done < <(for (( i = 0; i < n; i++ )); do printf '%s\002%s\n' "${CQ_K[i]}" "${CQ_T[i]}"; done | sed -E "$CS" 2>/dev/null)
  (( k == n )) || die 'the check errors could not be normalised'
}

# shown <text>: SH = the canonical text as the gate and the Log show it: 300
# bytes at most, never cut inside a character, `…` after the cut
shown() {
  local n=300
  SH=$1
  (( ${#SH} > n )) || return 0
  while (( n )) && [[ ${SH:n:1} == [$'\x80'-$'\xbf'] ]]; do n=$((n - 1)); done
  SH=${SH:0:n}…
}

# --- the record (data-model.md, Record)

# the record of KRB: per check its command, key, source and end; ENT_OWN 1 when
# the file already has it from the report being decided (a call repeated after
# a failed commit), ENT_NEW 1 when this call changed it, ENT_UP 1 when that
# report has it from before its first edit. Its errors: ENT_ERR_OF the check's
# index (-1: dropped), ENT_ERR_KIND test or error, ENT_ERR_N the count,
# ENT_ERR_TEXT
ENT_CMD=() ENT_KEY=() ENT_SRC=() ENT_END=() ENT_OWN=() ENT_NEW=() ENT_UP=()
ENT_ERR_OF=() ENT_ERR_KIND=() ENT_ERR_N=() ENT_ERR_TEXT=()
ENT_DONE=0
KR_SELF=   # the key of the report being decided
KR_WRITE=0 # 1: commit writes the record's file
KR_CHECKS=0 # 1: the call is `checks`, whose file is written again under one name
KL_RE='^- \[x\] known red check — on ([0-9a-f]{40,64}) \(([^ ,()]+), (up front|compared)\): (.+)$'
KS_RE='^    - (([0-9]+) x )?(test|error): (.+)$'
ENT_ERR_LINE_RE='^  (test|error)( x([0-9]+))?: (.+)$'
kr_empty() {
  ENT_CMD=() ENT_KEY=() ENT_SRC=() ENT_END=() ENT_OWN=() ENT_NEW=() ENT_UP=()
  ENT_ERR_OF=() ENT_ERR_KIND=() ENT_ERR_N=() ENT_ERR_TEXT=()
}

# kr_entry <command>: EI = the index of its entry, or -1
kr_entry() {
  for (( EI = ${#ENT_CMD[@]} - 1; EI >= 0; EI-- )); do
    if [[ ${ENT_CMD[EI]} == "$1" ]]; then return 0; fi
  done
}

# kr_new <command> <key> <source> <ended>: EI = a new entry
kr_new() {
  EI=${#ENT_CMD[@]}
  ENT_CMD+=("$1") ENT_KEY+=("$2") ENT_SRC+=("$3") ENT_END+=("$4") ENT_OWN+=(0) ENT_NEW+=(0) ENT_UP+=(0)
}

# kr_drop <index>: the entry's errors dropped
kr_drop() {
  local i
  for (( i = 0; i < ${#ENT_ERR_OF[@]}; i++ )); do
    if (( ENT_ERR_OF[i] == $1 )); then ENT_ERR_OF[i]=-1; fi
  done
}

kr_file() { KRF=$SFDIR/reports/known-red-${KRB:0:12}.in.md; }

# kr_from_file: the record from its file; 1 when there is none or it is not one
kr_from_file() {
  local line first=1
  kr_empty
  [[ ! -L $SFDIR/reports && ! -L $KRF && -f $KRF && -r $KRF ]] || return 1
  EI=-1
  while IFS= read -r line || [[ -n $line ]]; do
    if (( first )); then
      first=0
      [[ $line == "$IN_HDR" ]] || return 1
      continue
    fi
    if [[ $line == 'check: '?* ]]; then kr_new "${line#'check: '}" '' '' no; continue; fi
    (( EI >= 0 )) || return 1
    case $line in
      '  key: '?*) ENT_KEY[EI]=${line#'  key: '} ;;
      '  source: '?*) ENT_SRC[EI]=${line#'  source: '} ;;
      '  ended: '?*) ENT_END[EI]=${line#'  ended: '} ;;
      '  accepted: '*) ;; # the Log says it (kr_accs)
      *)
        [[ $line =~ $ENT_ERR_LINE_RE ]] || return 1
        ENT_ERR_OF+=("$EI") ENT_ERR_KIND+=("${BASH_REMATCH[1]}") ENT_ERR_N+=("$((10#${BASH_REMATCH[3]:-1}))") ENT_ERR_TEXT+=("${BASH_REMATCH[4]}") ;;
    esac
  done <"$KRF"
  (( ! first ))
}

# kr_from_log: the record from the latest line of each check in the Log; a
# list that is not whole there (`… and <n> more`, an error cut with `…`) is
# `shortened`: never matched. The lines of the report being decided are a
# failed commit's: it brings them again (not at `checks`: an earlier call's file
# had the same name)
kr_from_log() {
  local i j src
  kr_empty
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    [[ ${LG[i]} =~ $KL_RE ]] || continue
    [[ ${BASH_REMATCH[1]} == "$KRB" ]] || continue
    [[ ${BASH_REMATCH[2]} != "$KR_SELF" ]] || (( KR_CHECKS )) || continue
    src=${BASH_REMATCH[3]}
    kr_entry "${BASH_REMATCH[4]}"
    if (( EI < 0 )); then
      kr_new "${BASH_REMATCH[4]}" "${BASH_REMATCH[2]}" "$src" yes
    else
      kr_drop "$EI"
      ENT_KEY[EI]=${BASH_REMATCH[2]} ENT_SRC[EI]=$src ENT_END[EI]=yes
    fi
    subs_of "$i"
    for j in ${SUBS[@]+"${SUBS[@]}"}; do
      case ${LG[j]} in
        '    - stopped before its end') ENT_END[EI]=no ;;
        '    - … and '*' more') ENT_SRC[EI]=shortened ;;
        *)
          [[ ${LG[j]} =~ $KS_RE ]] || continue
          ENT_ERR_OF+=("$EI") ENT_ERR_KIND+=("${BASH_REMATCH[3]}") ENT_ERR_N+=("$((10#${BASH_REMATCH[2]:-1}))") ENT_ERR_TEXT+=("${BASH_REMATCH[4]}")
          if [[ ${LG[j]} == *… ]]; then ENT_SRC[EI]=shortened; fi ;;
      esac
    done
  done
}

# kr_load: the record of KRB, once per call
kr_load() {
  local i
  (( ! ENT_DONE )) || return 0
  ENT_DONE=1
  kr_base
  [[ -n $KRB ]] || return 0
  kr_file
  kr_from_file || kr_from_log
  for (( i = 0; i < ${#ENT_CMD[@]}; i++ )); do
    if [[ -n $KR_SELF && ${ENT_KEY[i]} == "$KR_SELF" ]]; then ENT_OWN[i]=1; fi
  done
}

# kr_upfront [<key>]: 0 when the Log has an up-front record of KRB, one of the
# report <key> aside
kr_upfront() {
  local l k
  for l in ${LG[@]+"${LG[@]}"}; do
    case $l in
      "- [x] known red — on $KRB ("*'): none') k=${l#"- [x] known red — on $KRB ("}; k=${k%'): none'} ;;
      "- [x] known red check — on $KRB ("*', up front): '*) k=${l#"- [x] known red check — on $KRB ("}; k=${k%%', up front): '*} ;;
      *) continue ;;
    esac
    if [[ $k != "${1-}" ]]; then return 0; fi
  done
  return 1
}

# kr_accs: ACCS = the commands of the checks accepted on KRB, by the user or
# held after a move
kr_accs() {
  local l
  ACCS=()
  for l in ${LG[@]+"${LG[@]}"}; do
    case $l in
      "- [x] known red check — accepted on $KRB: "*) ACCS+=("${l#"- [x] known red check — accepted on $KRB: "}") ;;
      "- [x] known red check — held on $KRB (move): "*) ACCS+=("${l#"- [x] known red check — held on $KRB (move): "}") ;;
    esac
  done
}

# kr_had <base> <command> (<kind> <count> <text>)...: 0 when the check's record
# on that base, its file or else its whole list in the Log, has each of the
# errors, as often. A subshell: it loads that base's record over the caller's
kr_had() (
  local c=$2 j n
  KRB=$1 KR_SELF=
  shift 2
  kr_file
  kr_from_file || kr_from_log
  kr_entry "$c"
  if (( EI < 0 )) || [[ ${ENT_SRC[EI]} == shortened ]]; then return 1; fi
  while (( $# )); do
    n=0
    for (( j = 0; j < ${#ENT_ERR_OF[@]}; j++ )); do
      if (( ENT_ERR_OF[j] == EI )) && [[ ${ENT_ERR_TEXT[j]} == "$3" && ${ENT_ERR_KIND[j]} == "$1" ]]; then n=${ENT_ERR_N[j]}; break; fi
    done
    (( $2 <= n )) || return 1
    shift 3
  done
)

# kr_held <command> <its entry>: 0 when the check was accepted on an earlier
# base and has no error on KRB that the latest such base (HF) lacks
KH_RE='^- \[x\] known red check — (accepted|held) on ([0-9a-f]{40,64})( \(move\))?: (.+)$'
kr_held() {
  local i e=()
  HF=
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    if [[ ${LG[i]} =~ $KH_RE && ${BASH_REMATCH[4]} == "$1" && ${BASH_REMATCH[2]} != "$KRB" ]]; then HF=${BASH_REMATCH[2]}; break; fi
  done
  [[ -n $HF ]] || return 1
  for (( i = 0; i < ${#ENT_ERR_OF[@]}; i++ )); do
    if (( ENT_ERR_OF[i] == $2 )); then e+=("${ENT_ERR_KIND[i]}" "${ENT_ERR_N[i]}" "${ENT_ERR_TEXT[i]}"); fi
  done
  (( ${#e[@]} )) || return 1
  kr_had "$HF" "$1" "${e[@]}"
}

# kr_write: the record's file, from the record loaded and the Log (commit)
kr_write() {
  local i j l=() c a
  kr_load
  (( ${#ENT_CMD[@]} )) || return 0
  kr_accs
  for (( i = 0; i < ${#ENT_CMD[@]}; i++ )); do
    a=no
    if inlist "${ENT_CMD[i]}" ${ACCS[@]+"${ACCS[@]}"}; then a=yes; fi
    l+=("check: ${ENT_CMD[i]}" "  key: ${ENT_KEY[i]}" "  source: ${ENT_SRC[i]}" "  ended: ${ENT_END[i]}" "  accepted: $a")
    for (( j = 0; j < ${#ENT_ERR_OF[@]}; j++ )); do
      (( ENT_ERR_OF[j] == i )) || continue
      c=
      if (( ENT_ERR_N[j] > 1 )); then c=" x${ENT_ERR_N[j]}"; fi
      l+=("  ${ENT_ERR_KIND[j]}$c: ${ENT_ERR_TEXT[j]}")
    done
  done
  st inputs -- "$SF" "$SFDIR/reports/known-red-${KRB:0:12}.md" "${l[@]}"
}

# kr_errors <index> <prefix> <label 1|0>: EL = the entry's first 20 errors as
# lines, `<prefix>[<n> x ][<kind>: ]<shown text>`, then the count of the others
kr_errors() {
  local j n=0 more=0 c
  EL=()
  for (( j = 0; j < ${#ENT_ERR_OF[@]}; j++ )); do
    (( ENT_ERR_OF[j] == $1 )) || continue
    n=$((n + 1))
    if (( n > 20 )); then more=$((more + ENT_ERR_N[j])); continue; fi
    c=
    if (( ENT_ERR_N[j] > 1 )); then c="${ENT_ERR_N[j]} x "; fi
    if (( $3 )); then c+="${ENT_ERR_KIND[j]}: "; fi
    shown "${ENT_ERR_TEXT[j]}"
    EL+=("$2$c$SH")
  done
  if (( more )); then EL+=("$2… and $more more"); fi
}

# --- a report's checks

# kr_read [<index>]: the parsed report's Checks (CK_I the items, CK_C the
# commands, CK_R pass, fail or none for what is not judged) and Check errors
# (errors_read), commands and texts in their canonical form; RCP_S, RCP_C and
# RCP_X = the receipts for KRB and for KRH, main's head when the run's base is
# older ("" when it is not)
KRH=
CK_I=() CK_C=() CK_R=() RCP_S=() RCP_C=() RCP_X=()
kr_read() {
  local it i q=0 f line
  KR_SELF=${RP_PATH[${1:-0}]##*/}
  KR_SELF=${KR_SELF%.md}
  kr_base
  errors_read || true
  CK_I=() CK_C=() CK_R=() RCP_S=() RCP_C=() RCP_X=() CQ_K=() CQ_T=() KRH=
  pitems Checks
  for it in ${IT[@]+"${IT[@]}"}; do
    check_item "$it"
    CK_I+=("$it") CK_C+=("$CI_CMD") CK_R+=("$CI_RES")
  done
  if [[ -n $KRB ]] && inlist compared ${CB_BASE[@]+"${CB_BASE[@]}"}; then
    KRH=$(git -C "$TOP" rev-parse -q --verify "refs/remotes/origin/$DEF" 2>/dev/null) || KRH=
    if [[ $KRH == "$KRB" ]]; then KRH=; fi
    f=$(git -C "$TOP" rev-parse --git-path logistics-base-check 2>/dev/null) || f=
    [[ $f == /* ]] || f=$TOP/$f
    if [[ -f $f && -r $f ]]; then
      while IFS= read -r line || [[ -n $line ]]; do
        [[ $line == "$KRB "[0-9]*' '?* || $line == "${KRH:-$KRB} "[0-9]*' '?* ]] || continue
        RCP_S+=("${line%% *}")
        line=${line#* }
        RCP_X+=("${line%% *}") RCP_C+=("${line#* }")
      done <"$f"
    fi
  fi
  for it in ${CK_C[@]+"${CK_C[@]}"} ${CB_CMD[@]+"${CB_CMD[@]}"} ${RCP_C[@]+"${RCP_C[@]}"}; do canon_add C "${it//\`/}"; done
  for it in ${CB_WHY[@]+"${CB_WHY[@]}"}; do canon_add C "$it"; done
  for (( i = 0; i < ${#CE_T[@]}; i++ )); do
    if [[ ${CE_K[i]} == test ]]; then canon_add T "${CE_T[i]}"; else canon_add E "${CE_T[i]}"; fi
  done
  canon_run
  for (( i = 0; i < ${#CK_C[@]}; i++ )); do CK_C[i]=${CQ_T[q]}; q=$((q + 1)); done
  for (( i = 0; i < ${#CB_CMD[@]}; i++ )); do CB_CMD[i]=${CQ_T[q]}; q=$((q + 1)); done
  for (( i = 0; i < ${#RCP_C[@]}; i++ )); do RCP_C[i]=${CQ_T[q]}; q=$((q + 1)); done
  for (( i = 0; i < ${#CB_WHY[@]}; i++ )); do CB_WHY[i]=${CQ_T[q]}; q=$((q + 1)); done
  for (( i = 0; i < ${#CE_T[@]}; i++ )); do CE_T[i]=${CQ_T[q]}; q=$((q + 1)); done
}

# checks_log: J = the report's checks for a Log line, `<command> → <result>`,
# never an error's text
checks_log() {
  local i l=()
  for (( i = 0; i < ${#CK_C[@]}; i++ )); do l+=("${CK_C[i]} → ${CK_R[i]}"); done
  comma ${l[@]+"${l[@]}"}
}

# kr_max <entry> <kind> <count> <text>: the larger of the count the entry has
# for the error and this one
kr_max() {
  local i
  for (( i = 0; i < ${#ENT_ERR_OF[@]}; i++ )); do
    if (( ENT_ERR_OF[i] == $1 )) && [[ ${ENT_ERR_TEXT[i]} == "$4" && ${ENT_ERR_KIND[i]} == "$2" ]]; then
      if (( ENT_ERR_N[i] < $3 )); then ENT_ERR_N[i]=$3; fi
      return 0
    fi
  done
  ENT_ERR_OF+=("$1") ENT_ERR_KIND+=("$2") ENT_ERR_N+=("$3") ENT_ERR_TEXT+=("$4")
}

# kr_block <block>: its `base` errors into entry EI, the same one written
# twice added up
kr_block() {
  local i j t=()
  for (( i = 0; i < ${#CE_T[@]}; i++ )); do
    if (( CE_B[i] == $1 )) && [[ ${CE_S[i]} == base ]]; then
      for j in ${t[@]+"${t[@]}"}; do
        if [[ ${CE_T[j]} == "${CE_T[i]}" && ${CE_K[j]} == "${CE_K[i]}" ]]; then
          CE_N[j]=$((CE_N[j] + CE_N[i]))
          continue 2
        fi
      done
      t+=("$i")
    fi
  done
  for j in ${t[@]+"${t[@]}"}; do kr_max "$EI" "${CE_K[j]}" "${CE_N[j]}" "${CE_T[j]}"; done
}

# kr_merge: the report's blocks into the record (data-model.md, Merging);
# kr_log queues their Log lines. A check is compared once per base, by one
# report. The up-front list is taken from the report whose spawn said `record
# on` (or with no step record), when no other report gave one: decided once,
# before the first block, so every check of the report is taken; never at
# `checks`, long after the first edit
KR_NONE=0 # 1: the spawn said `record on` and the report brought no such block
KR_HEAD=0 # 1: a block compares with main's head (KRH): commit records it there
KR_COMPARED_ONLY=0 # 1: only the blocks compared on KRB count (kr_head_write)
kr_merge() {
  local b i takes_upfront=0 asked_upfront=0 brought_upfront=0 rc src
  KR_NONE=0
  kr_load
  [[ -n $KRB ]] || return 0
  kr_head
  if (( RC_HAS )) && inlist "  known red: record on $KRB" ${RC_OUT[@]+"${RC_OUT[@]}"}; then asked_upfront=1; fi
  if (( ! KR_CHECKS && (asked_upfront || ! RC_HAS) )) && ! kr_upfront "$KR_SELF"; then takes_upfront=1; fi
  for (( b = 0; b < ${#CB_CMD[@]}; b++ )); do
    if [[ ${CB_BASE[b]} == first ]]; then brought_upfront=1; fi
    if (( KR_COMPARED_ONLY )) && [[ ${CB_BASE[b]} != compared ]]; then continue; fi
    kr_entry "${CB_CMD[b]}"
    if (( EI >= 0 && ENT_OWN[EI] )); then
      if (( takes_upfront )) && [[ ${CB_BASE[b]} == first ]]; then ENT_UP[EI]=1; fi
      continue
    fi
    case ${CB_BASE[b]} in
      first)
        (( takes_upfront && EI < 0 )) || continue
        kr_new "${CB_CMD[b]}" "$KR_SELF" 'up front' "${CB_END[b]}"
        ENT_UP[EI]=1
        kr_block "$b" ;;
      compared | not)
        if [[ ${CB_BASE[b]} == compared && $KRB != "${CB_SHA[b]}"* ]]; then continue; fi
        if (( EI >= 0 )) && [[ ${ENT_SRC[EI]} != 'up front' && ${ENT_SRC[EI]} != shortened ]]; then continue; fi
        src="not compared (${CB_WHY[b]})" rc=
        if [[ ${CB_BASE[b]} == compared ]]; then
          src='not compared (no base run recorded)'
          for (( i = 0; i < ${#RCP_C[@]}; i++ )); do
            if [[ ${RCP_S[i]} == "$KRB" && ${RCP_C[i]} == "${CB_CMD[b]}" ]]; then rc=${RCP_X[i]} src=compared; fi
          done
        fi
        if (( EI < 0 )); then
          kr_new "${CB_CMD[b]}" "$KR_SELF" "$src" "${CB_END[b]}"
        else
          if [[ ${ENT_SRC[EI]} == shortened ]]; then kr_drop "$EI"; ENT_END[EI]=yes; fi
          ENT_KEY[EI]=$KR_SELF ENT_SRC[EI]=$src
          if [[ ${CB_END[b]} == no ]]; then ENT_END[EI]=no; fi
        fi
        # a check that passed on the base has no error there
        if [[ -n $rc && $rc != 0 ]]; then kr_block "$b"; fi ;;
      *) continue ;;
    esac
    ENT_NEW[EI]=1 KR_WRITE=1
  done
  if (( asked_upfront && ! brought_upfront )); then KR_NONE=1; fi
}

# kr_head: KR_HEAD = 1 when the report compares a check with main's head while
# the run's base is older (a move that was undone)
kr_head() {
  local b
  [[ -n $KRH ]] || return 0
  for (( b = 0; b < ${#CB_CMD[@]}; b++ )); do
    if [[ ${CB_BASE[b]} == compared && $KRH == "${CB_SHA[b]}"* ]]; then KR_HEAD=1; fi
  done
}

# kr_head_write: those comparisons into the record of main's head, with no Log
# line, so the next try of the move finds them made. The last thing commit does
# with the record: KRB is that head from here on
kr_head_write() {
  KRB=$KRH KRH='' ENT_DONE=0 KR_WRITE=0 KR_COMPARED_ONLY=1
  kr_merge
  if (( KR_WRITE )); then kr_write; fi
}

# kr_log: the Log lines of what kr_merge changed, then those of the answers
# that hold on KRB (HELD_L, kr_judge). A check this report recorded
# up front, then could not compare, has its up-front line: the Log is where the
# PR and a run without the record's file find its errors. `checks` may be called
# again with the same file: a check whose line is there has no second one
kr_log() {
  local i src l
  if (( KR_NONE )); then qlog "- [x] known red — on $KRB ($KR_SELF): none"; fi
  for (( i = 0; i < ${#ENT_CMD[@]}; i++ )); do
    (( ENT_NEW[i] || ENT_OWN[i] )) || continue
    kr_errors "$i" '    - ' 1
    src=${ENT_SRC[i]}
    case $src in
      'up front') ;;
      compared) (( ${#EL[@]} )) || continue ;;
      *)
        (( ENT_UP[i] && ${#EL[@]} )) || continue
        src='up front' ;;
    esac
    l="- [x] known red check — on $KRB ($KR_SELF, $src): ${ENT_CMD[i]}"
    if (( KR_CHECKS )) && inlist "$l" ${LG[@]+"${LG[@]}"}; then continue; fi
    qlog "$l"
    if (( ${#EL[@]} )); then qlog "${EL[@]}"; fi
    if [[ ${ENT_END[i]} == no ]]; then qlog '    - stopped before its end'; fi
  done
  for (( i = 0; i < ${#HELD_L[@]}; i += 2 )); do
    if (( KR_CHECKS )) && inlist "${HELD_L[i]}" ${LG[@]+"${LG[@]}"}; then continue; fi
    qlog "${HELD_L[i]}" "${HELD_L[i + 1]}"
  done
}

# kr_to_ask: KA = the checks whose question an earlier boundary put off (its
# `known red to ask:` sub-lines, ask_log) and no answered gate has asked since
# (its `known red:` marks): a gate that doesn't ask about a check, as a review
# phase's, leaves its question open. A hard gate with no answer is this call's
# own, logged before its commit failed
kr_to_ask() {
  local i c l left asked=0
  KA=()
  [[ -n $KRB ]] || return 0
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    if [[ ${LT[i]} == hard ]]; then
      answer_of "$i"
      asked=0
      if [[ -n $AK ]]; then asked=1; fi
    fi
    case ${LG[i]} in
      "    - known red to ask: $KRB "?*)
        c=${LG[i]#"    - known red to ask: $KRB "}
        if ! inlist "$c" ${KA[@]+"${KA[@]}"}; then KA+=("$c"); fi ;;
      "    - known red: $KRB "?*)
        (( asked )) || continue
        c=${LG[i]#"    - known red: $KRB "}
        left=()
        for l in ${KA[@]+"${KA[@]}"}; do
          if [[ $l != "$c" ]]; then left+=("$l"); fi
        done
        KA=(${left[@]+"${left[@]}"}) ;;
    esac
  done
}

# kr_judge: the report's failing checks against the record: FC the commands of
# the run's own failures, FC_WHY why main could not be compared for each (""
# when it was, or nobody tried), OE_* their errors that main doesn't have (OE_C
# the index in FC, OE_N the occurrences main lacks, OE_T), FAILS a retry's
# `failures` items, KB the checks broken on main and nothing else, KW those of
# either kind that show an error of main nobody was asked about, and those
# whose question was put off (kr_to_ask) unless they pass now, KW_N 1 for one
# that stopped before its end. HELD_L the line and sub-line of each check whose
# answer on an earlier base holds here (kr_held): none of KW
FAILS=() FC=() FC_WHY=() KB=() KW=() KW_N=() HELD_L=()
OE_C=() OE_N=() OE_T=()
kr_judge() {
  local c i j l n own shared stop open why cmds=() items=() rk=() rn=() rt=() ks=() m
  HELD_L=()
  FC=() FC_WHY=() FAILS=() KB=() KW=() KW_N=() OE_C=() OE_N=() OE_T=()
  for (( i = 0; i < ${#CK_C[@]}; i++ )); do
    if [[ ${CK_R[i]} == fail ]] && ! inlist "${CK_C[i]}" ${cmds[@]+"${cmds[@]}"}; then
      cmds+=("${CK_C[i]}") items+=("${CK_I[i]}")
    fi
  done
  for (( i = 0; i < ${#CE_B[@]}; i++ )); do
    if (( CE_B[i] >= 0 )) && [[ ${CE_S[i]} == run ]]; then
      c=${CB_CMD[CE_B[i]]}
      if ! inlist "$c" ${cmds[@]+"${cmds[@]}"}; then cmds+=("$c") items+=("$c → fail"); fi
    fi
  done
  kr_to_ask
  (( ${#cmds[@]} + ${#KA[@]} )) || return 0
  kr_accs
  for (( m = 0; m < ${#cmds[@]}; m++ )); do
    c=${cmds[m]} own=0 shared=0 stop=0 why='' rk=() rn=() rt=() ks=()
    kr_run_errors "$c"
    kr_entry "$c"
    if (( EI >= 0 )) && [[ ${ENT_SRC[EI]} != shortened ]]; then
      if [[ ${ENT_END[EI]} == no ]]; then stop=1; fi
      for (( j = 0; j < ${#ENT_ERR_OF[@]}; j++ )); do
        if (( ENT_ERR_OF[j] == EI )); then ks+=("$j"); fi
      done
    fi
    # may an answer given on an earlier base hold here
    l="- [x] known red check — held on $KRB (move): $c"
    open=0
    if (( ${#ks[@]} )); then
      if ! inlist "$c" ${ACCS[@]+"${ACCS[@]}"}; then
        open=1
      elif [[ ${ENT_KEY[EI]} == "$KR_SELF" ]] && inlist "$l" ${LG[@]+"${LG[@]}"}; then
        # the line this report's own entry brought is a failed commit's: queued again
        open=1
      fi
    fi
    if (( open )) && kr_held "$c" "$EI"; then
      ACCS+=("$c") HELD_L+=("$l" "    - from: $HF") KR_WRITE=1
    fi
    (( ${#rt[@]} )) || own=1
    for (( i = 0; i < ${#rt[@]}; i++ )); do
      n=0
      for j in ${ks[@]+"${ks[@]}"}; do
        if [[ ${ENT_ERR_TEXT[j]} == "${rt[i]}" && ${ENT_ERR_KIND[j]} == "${rk[i]}" ]]; then n=${ENT_ERR_N[j]}; break; fi
      done
      if (( n )); then shared=1; fi
      (( rn[i] > n )) || continue
      own=1
      # with no base nothing is said of main
      if [[ -n $KRB ]]; then OE_C+=("${#FC[@]}") OE_N+=("$((rn[i] - n))") OE_T+=("${rt[i]}"); fi
    done
    if (( own )); then
      if [[ -n $KRB ]]; then
        # the record's reason, else this report's
        for (( i = 0; i < ${#CB_CMD[@]}; i++ )); do
          if [[ ${CB_CMD[i]} == "$c" && ${CB_BASE[i]} == not ]]; then why=${CB_WHY[i]}; fi
        done
        if (( EI >= 0 )) && [[ ${ENT_SRC[EI]} == 'not compared ('*')' ]]; then
          why=${ENT_SRC[EI]#'not compared ('}
          why=${why%')'}
        fi
      fi
      FC+=("$c") FC_WHY+=("$why")
      own_errors "$((${#FC[@]} - 1))" "$c: not on main's record: "
      if [[ -n $why ]]; then FAILS+=("$c: not compared with main ($why)"); fi
      if (( ${#EL[@]} )); then
        FAILS+=("${EL[@]}")
      elif [[ -z $why ]]; then
        FAILS+=("${items[m]}")
      fi
    else
      KB+=("$c")
    fi
    if (( shared )) && ! inlist "$c" ${ACCS[@]+"${ACCS[@]}"}; then KW+=("$c") KW_N+=("$stop"); fi
  done
  kr_carry
}

# kr_run_errors <command>: what the check shows now, each error once with its
# count, into kr_judge's rt (text), rk (kind) and rn (count); its stop = 1 when
# that run stopped before its end
kr_run_errors() {
  local i j
  for (( i = 0; i < ${#CE_B[@]}; i++ )); do
    if (( CE_B[i] < 0 )) || [[ ${CE_S[i]} != run || ${CB_CMD[CE_B[i]]} != "$1" ]]; then continue; fi
    if [[ ${CB_END[CE_B[i]]} == no ]]; then stop=1; fi
    for (( j = 0; j < ${#rt[@]}; j++ )); do
      if [[ ${rt[j]} == "${CE_T[i]}" && ${rk[j]} == "${CE_K[i]}" ]]; then rn[j]=$((rn[j] + CE_N[i])); continue 2; fi
    done
    rt+=("${CE_T[i]}") rk+=("${CE_K[i]}") rn+=("${CE_N[i]}")
  done
}

# kr_carry: the checks put off (KA) into KW, unless they are there, accepted or
# pass now; kr_judge's cmds are the checks that fail now
kr_carry() {
  local c i stop
  for c in ${KA[@]+"${KA[@]}"}; do
    if inlist "$c" ${KW[@]+"${KW[@]}"} ${ACCS[@]+"${ACCS[@]}"}; then continue; fi
    if ! inlist "$c" ${cmds[@]+"${cmds[@]}"}; then
      for (( i = 0; i < ${#CK_C[@]}; i++ )); do
        if [[ ${CK_C[i]} == "$c" && ${CK_R[i]} == pass ]]; then continue 2; fi
      done
    fi
    kr_entry "$c"
    stop=0
    if (( EI >= 0 )) && [[ ${ENT_END[EI]} == no ]]; then stop=1; fi
    KW+=("$c") KW_N+=("$stop")
  done
}

# own_errors <index in FC> <prefix>: EL = the first 20 of the check's errors
# that main doesn't have, `<prefix>[<n> x ]<shown text>`, then the count of the others
own_errors() {
  local i n=0 more=0 c
  EL=()
  for (( i = 0; i < ${#OE_C[@]}; i++ )); do
    (( OE_C[i] == $1 )) || continue
    n=$((n + 1))
    if (( n > 20 )); then more=$((more + OE_N[i])); continue; fi
    c=
    if (( OE_N[i] > 1 )); then c="${OE_N[i]} x "; fi
    shown "${OE_T[i]}"
    EL+=("$2$c$SH")
  done
  if (( more )); then EL+=("$2… and $more more"); fi
}

# kr_decide: the record and the judgement of the report kr_read read
kr_decide() { kr_merge; kr_judge; kr_log; }

# kr_known: KB alone, for the report of a gate just answered: its blocks are on
# the record already, and the user has answered about the rest
kr_known() {
  kr_read
  kr_load
  kr_judge
  FC=() FC_WHY=() FAILS=() KW=() KW_N=() HELD_L=() OE_C=() OE_N=() OE_T=()
}

# --- the spawns' keys

# known_rules: KRR = references/known-red.md beside this script (as tdd_rules)
KRR=
known_rules() {
  KRR=${SDIR%/*}/references/known-red.md
  [[ -f $KRR ]] || die "the known red rules are missing: $KRR"
}

# kr_keys <work 1|0>: the keys of an implementer, a /fix tester or a shipper,
# none with no base; with 1 (story, fix and bug mode) `record on <base>` while
# the tree equals the base and no up-front record exists, and the checks to
# fix. The file they name is written by this call's commit
kr_keys() {
  kr_load
  [[ -n $KRB ]] || return 0
  if (( $1 )) && ! kr_upfront && kr_clean; then
    skey 'known red' "record on $KRB"
  else
    skey 'known red' "on $KRB"
  fi
  known_rules
  skey 'known red rules' "$KRR"
  skey 'base check script' "$SDIR/base-check.sh"
  if (( ${#ENT_CMD[@]} )); then
    skey 'known red file' "$KRF"
    KR_WRITE=1
  fi
  if (( $1 )); then fix_keys; fi
}

# fix_keys: a `fix known red:` key per check the user wants fixed
fix_keys() {
  local c
  kr_to_fix
  for c in ${KF[@]+"${KF[@]}"}; do skey 'fix known red' "$c"; done
}

# kr_to_fix: KF = the checks the user wants fixed: those marked at the Log's
# last hard gate, when its answer is neither approved (a size alone is one),
# ship with nor stop. Read from the Log, so a retry and a resume find them
kr_to_fix() {
  local i j a fix=0 l=()
  KF=()
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    [[ ${LT[i]} == hard ]] || continue
    subs_of "$i"
    for j in ${SUBS[@]+"${SUBS[@]}"}; do
      case ${LG[j]} in
        '    - known red: '*' '?*) a=${LG[j]#'    - known red: '}; l+=("${a#* }") ;;
        '    - answer: '*)
          a=${LG[j]#'    - answer: '}
          a=${a%' (user: "'*}
          case $a in approved | 'ship with '* | stop | 'size '*) ;; *) fix=1 ;; esac ;;
      esac
    done
    if (( fix )); then KF=(${l[@]+"${l[@]}"}); fi
    return 0
  done
}

# --- the gate and its answer

# kr_reason <prefix>: the hard reason for the checks waiting for an answer
# (KW), never softened by gates:; KR_GATE = 1 has hard_gate mark and show them
kr_reason() {
  (( ${#KW[@]} )) || return 0
  comma "${KW[@]}"
  reason "${1}known red on ${KRB:0:7}: $J"
  KR_GATE=1
}

# kr_lines: the waiting checks with their errors on main, once per call
KR_SHOWN=0
kr_lines() {
  local i l
  (( ! KR_SHOWN )) || return 0
  KR_SHOWN=1
  for (( i = 0; i < ${#KW[@]}; i++ )); do
    out 17 "known red: ${KW[i]}"
    if (( KW_N[i] )); then out 17 "known red note: stopped before its end: it can't verify what the run broke behind its first error"; fi
    kr_entry "${KW[i]}"
    (( EI >= 0 )) || continue
    kr_errors "$EI" 'known red error: ' 0
    for l in ${EL[@]+"${EL[@]}"}; do out 17 "$l"; done
  done
}

# ask_log: the waiting checks as sub-lines of the line just queued: the run's
# own failure goes first, and the next boundary that judges checks asks (kr_to_ask)
ask_log() {
  local c
  for c in ${KW[@]+"${KW[@]}"}; do qlog "    - known red to ask: $KRB $c"; done
}

# own_reason <prefix>: after the reason that names the run's own failures (FC),
# one per check that main could not be compared for; KR_OWN = 1 has hard_gate
# show their errors
KR_OWN=0
own_reason() {
  local i
  (( ${#FC[@]} )) || return 0
  KR_OWN=1
  for (( i = 0; i < ${#FC[@]}; i++ )); do
    if [[ -n ${FC_WHY[i]} ]]; then reason "${1}main not compared: ${FC[i]} (${FC_WHY[i]//; /, })"; fi
  done
}

# own_lines: the run's own failures: the errors main doesn't have, then why it
# could not be compared
own_lines() {
  local i l
  for (( i = 0; i < ${#FC[@]}; i++ )); do
    own_errors "$i" "new error: ${FC[i]}: "
    for l in ${EL[@]+"${EL[@]}"}; do out 17 "$l"; done
    if [[ -n ${FC_WHY[i]} ]]; then out 17 "not compared: ${FC[i]}: ${FC_WHY[i]}"; fi
  done
}

# fixed_words <own 1|0> <index in FC>: FW = what is said of a failing check
# outside its own lists, never an error's text (contracts/step.md, A failing
# check in fixed words)
fixed_words() {
  FW="already broken on main ${KRB:0:7}"
  (( $1 )) || return 0
  FW='fails, main not compared'
  if [[ -n $KRB && -z ${FC_WHY[$2]} ]]; then FW="fails, not on main ${KRB:0:7}"; fi
}

# failing_lines: a `failing check:` line per failing check, the run's own first
failing_lines() {
  local i q="'"
  for (( i = 0; i < ${#FC[@]}; i++ )); do
    fixed_words 1 "$i"
    out 18 "failing check: \`${FC[i]//\`/$q}\` — $FW"
  done
  for (( i = 0; i < ${#KB[@]}; i++ )); do
    fixed_words 0
    out 18 "failing check: \`${KB[i]//\`/$q}\` — $FW"
  done
}

# kr_accept <words>: approved, or ship with …, accepts the checks the open
# gate (OG) is marked with (its sub-lines, never its text), one line per check
KM_RE='^    - known red: ([0-9a-f]{40,64}) (.+)$'
kr_accept() {
  local j
  case $MAIN in approved | 'ship with '*) ;; *) return 0 ;; esac
  subs_of "$OG"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    [[ ${LG[j]} =~ $KM_RE ]] || continue
    qlog "- [x] known red check — accepted on ${BASH_REMATCH[1]}: ${BASH_REMATCH[2]}" "    - user: \"$1\""
    KR_WRITE=1
  done
}

comma() {
  local x
  J=
  for x in "$@"; do J+="${J:+, }$x"; done
}

# id_list <text>: IDS = the task numbers of "T001–T003, T007" (ranges expanded,
# sorted), IDW = the digit width
id_list() {
  local rest=$1 tok a b i
  IDS=() IDW=3
  rest=${rest//,/ }
  for tok in $rest; do
    [[ $tok != none ]] || continue
    if [[ $tok =~ ^T([0-9]+)(–|-)T?([0-9]+)$ ]]; then
      a=${BASH_REMATCH[1]} b=${BASH_REMATCH[3]} IDW=${#a}
      for (( i = 10#$a; i <= 10#$b; i++ )); do IDS+=("$i"); done
    elif [[ $tok =~ ^T([0-9]+)$ ]]; then
      a=${BASH_REMATCH[1]} IDW=${#a}
      IDS+=("$((10#$a))")
    else
      IDS+=("?$tok")
    fi
  done
  sort_ids
}

sort_ids() {
  local i j t n=${#IDS[@]}
  for (( i = 1; i < n; i++ )); do
    t=${IDS[i]}
    j=$((i - 1))
    while (( j >= 0 )) && [[ ${IDS[j]} != \?* && $t != \?* ]] && (( IDS[j] > t )); do
      IDS[j + 1]=${IDS[j]}
      j=$((j - 1))
    done
    IDS[j + 1]=$t
  done
}

# id_ranges: RG = IDS written back with ranges ("T001–T003, T007", or none)
id_ranges() {
  local i s e x
  RG=
  (( ${#IDS[@]} )) || { RG=none; return 0; }
  i=0
  while (( i < ${#IDS[@]} )); do
    x=${IDS[i]}
    if [[ $x == \?* ]]; then RG+="${RG:+, }${x#\?}"; i=$((i + 1)); continue; fi
    s=$x e=$x
    while (( i + 1 < ${#IDS[@]} )) && [[ ${IDS[i + 1]} != \?* ]] && (( IDS[i + 1] == e + 1 )); do
      e=${IDS[i + 1]}
      i=$((i + 1))
    done
    if (( s == e )); then
      RG+="${RG:+, }$(printf 'T%0*d' "$IDW" "$s")"
    else
      RG+="${RG:+, }$(printf 'T%0*d–T%0*d' "$IDW" "$s" "$IDW" "$e")"
    fi
    i=$((i + 1))
  done
}

# --- review findings ----------------------------------------------------------------------
# data-model.md, Merged list. Each finding of the call's reviewer reports, by
# index: M_SEC (its section, or a design finding's tag), M_LENS, M_REP (its
# report's index in the call), M_TITLE, M_AT (the `at:` text), M_FILE, M_A,
# M_B (the spot: lines a-b, a = 0 for the whole file; M_FILE "" without
# `at:`, a spot that matches no other), M_FIX, M_CONF, M_RAW (the rec as
# written), M_REC (the final rec), M_KEEP (0 when rule 2 dropped it), M_ID,
# M_LEAN (apply, skip, or "" for no leaning), M_WHY (a decision's why:
# disagree, bug-skip, judgement, criterion; "" for a plain finding), M_RWHY
# (its record why), M_RES (resolve_code: own, hard, soft, stop, go), M_HK
# (the written hard keys it matched, space-padded). ORD = the kept
# findings in print order; UNTESTED, NOTMET = the acceptance criteria (NOTMET
# as written, `<criterion> — not met (<why>)`); PARA = the 4c `Paraphrase vs
# brief` value.

LABEL_RE='^(at|fix|spec|standard|confidence|severity|measured|verify with|guard|why|kind|rec): (.*)$'
REC_RE='^(apply|skip \(.+\)|user \(.+\))$'
REC_CODE_RE='^(apply|skip \(.+\)|user (apply|skip) \(.+\))$'
SPOT_RE='^(.+):([0-9]+)(-([0-9]+))?$'
M_SEC=() M_LENS=() M_REP=() M_TITLE=() M_AT=() M_FILE=() M_A=() M_B=()
M_FIX=() M_CONF=() M_RAW=() M_REC=() M_KEEP=() M_ID=() M_BODY=() ORD=()
M_LEAN=() M_WHY=() M_RWHY=() M_RES=() M_HK=()
UNTESTED=() NOTMET=() PARA=''

mreset() {
  M_SEC=() M_LENS=() M_REP=() M_TITLE=() M_AT=() M_FILE=() M_A=() M_B=()
  M_FIX=() M_CONF=() M_RAW=() M_REC=() M_KEEP=() M_ID=() M_BODY=() ORD=()
  M_LEAN=() M_WHY=() M_RWHY=() M_RES=()
  UNTESTED=() NOTMET=() PARA=''
}

# lean_of <rec> <design>: LO = the rec's leaning: apply (`apply`, a code
# `user apply (…)`), skip (`skip (…)`, a code `user skip (…)`), or "" (a rec
# outside the set, a design `user (…)`)
lean_of() {
  LO=
  if (( $2 )); then
    [[ $1 =~ $REC_RE ]] || return 0
  else
    [[ $1 =~ $REC_CODE_RE ]] || return 0
  fi
  case $1 in
    apply | 'user apply ('*) LO=apply ;;
    'skip ('* | 'user skip ('*) LO=skip ;;
  esac
}

# rec_why <rec>: RW = the text in its parenthesis ("" without one)
rec_why() {
  RW=
  if [[ $1 =~ \((.+)\)$ ]]; then RW=${BASH_REMATCH[1]}; fi
}

# fsplit <item>: FQ_TITLE, FQ_AT, FQ_FIX, FQ_CONF, FQ_REC of a finding line;
# a segment that is no label continues the one before it (its text held
# " — "), and a label after `rec:` voids the rec (rule 5: it must come last)
fsplit() {
  local s=$1 seg cur=title more=1 first=1
  FQ_TITLE='' FQ_AT='' FQ_FIX='' FQ_CONF='' FQ_REC=''
  while (( more )); do
    if [[ $s == *' — '* ]]; then seg=${s%%' — '*}; s=${s#*' — '}; else seg=$s; more=0; fi
    if (( first )); then FQ_TITLE=$seg; first=0; continue; fi
    if [[ $seg =~ $LABEL_RE ]]; then
      if [[ $cur == rec ]]; then FQ_REC='(not last)'; fi
      cur=${BASH_REMATCH[1]}
      case $cur in
        at) FQ_AT=${BASH_REMATCH[2]} ;;
        fix) FQ_FIX=${BASH_REMATCH[2]} ;;
        confidence) FQ_CONF=${BASH_REMATCH[2]} ;;
        rec) FQ_REC=${BASH_REMATCH[2]} ;;
      esac
    elif [[ $seg == unmeasured* ]]; then
      if [[ $cur == rec ]]; then FQ_REC='(not last)'; fi
      cur=measured
    else
      case $cur in
        title) FQ_TITLE+=" — $seg" ;;
        at) FQ_AT+=" — $seg" ;;
        fix) FQ_FIX+=" — $seg" ;;
        confidence) FQ_CONF+=" — $seg" ;;
        rec) FQ_REC+=" — $seg" ;;
      esac
    fi
  done
}

# madd <section> <lens> <report index> <item> <design 0|1>; M_BODY = the
# item as written, its trailing `rec:` cut (the merged rec replaces it)
madd() {
  local file='' line_from=0 line_to=0 body=$4
  fsplit "$4"
  if [[ -n $FQ_AT ]]; then
    file=$FQ_AT
    if (( ! $5 )) && [[ $FQ_AT =~ $SPOT_RE ]]; then
      file=${BASH_REMATCH[1]} line_from=$((10#${BASH_REMATCH[2]})) line_to=$((10#${BASH_REMATCH[2]}))
      if [[ -n ${BASH_REMATCH[4]} ]]; then line_to=$((10#${BASH_REMATCH[4]})); fi
      # a range written backwards: swap its ends (line_from is still group 2)
      if (( line_to < line_from )); then line_from=$line_to line_to=$((10#${BASH_REMATCH[2]})); fi
      # line 0 would read as the whole file
      if (( line_from == 0 )); then line_from=1; fi
    fi
  fi
  if [[ $FQ_REC != '(not last)' && $body == *' — rec: '* ]]; then body=${body%' — rec: '*}; fi
  M_SEC+=("$1") M_LENS+=("$2") M_REP+=("$3") M_TITLE+=("$FQ_TITLE") M_AT+=("$FQ_AT")
  M_FILE+=("$file") M_A+=("$line_from") M_B+=("$line_to") M_FIX+=("$FQ_FIX") M_CONF+=("$FQ_CONF")
  M_RAW+=("$FQ_REC") M_REC+=('') M_KEEP+=(1) M_ID+=('') M_BODY+=("$body")
  M_LEAN+=('') M_WHY+=('') M_RWHY+=('') M_RES+=('')
}

# same_spot <i> <j> <design>: code, the same file with overlapping lines (no
# line: the whole file); design, the same artifact and section text
same_spot() {
  local i=$1 j=$2
  [[ -n ${M_FILE[i]} && ${M_FILE[i]} == "${M_FILE[j]}" ]] || return 1
  if (( $3 )); then return 0; fi
  if (( M_A[i] == 0 || M_A[j] == 0 )); then return 0; fi
  (( M_A[i] <= M_B[j] && M_A[j] <= M_B[i] ))
}

# merge_rules <design>: rules 2, 3 and 5 (and, for code, 4); M_LEAN, and for
# code M_WHY and M_RWHY (contracts/review.md of gate-reasons, Merging)
merge_rules() {
  local d=$1 n=${#M_SEC[@]} i j r
  if (( ! d )); then merge_code_rules; return 0; fi
  for (( i = 0; i < n; i++ )); do
    for (( j = 0; j < i; j++ )); do
      (( M_KEEP[j] )) || continue
      if [[ ${M_SEC[i]} == "${M_SEC[j]}" && ${M_RAW[i]} == "${M_RAW[j]}" && ${M_FIX[i]} == "${M_FIX[j]}" ]] \
        && same_spot "$i" "$j" "$d"; then
        M_KEEP[i]=0
        break
      fi
    done
  done
  for (( i = 0; i < n; i++ )); do
    (( M_KEEP[i] )) || continue
    for (( j = i + 1; j < n; j++ )); do
      (( M_KEEP[j] )) || continue
      [[ ${M_SEC[i]} == "${M_SEC[j]}" ]] || continue
      [[ ${M_REP[i]} != "${M_REP[j]}" || ${M_LENS[i]} != "${M_LENS[j]}" ]] || continue
      [[ ${M_RAW[i]} != "${M_RAW[j]}" || ${M_FIX[i]} != "${M_FIX[j]}" ]] || continue
      same_spot "$i" "$j" "$d" || continue
      M_REC[i]='user (reviewers disagree)'
      M_REC[j]='user (reviewers disagree)'
    done
  done
  for (( i = 0; i < n; i++ )); do
    (( M_KEEP[i] )) && [[ -z ${M_REC[i]} ]] || continue
    r=${M_RAW[i]}
    if ! [[ $r =~ $REC_RE ]]; then
      M_REC[i]='user (no valid recommendation)'
    else
      M_REC[i]=$r
    fi
  done
  for (( i = 0; i < n; i++ )); do lean_of "${M_REC[i]}" 1; M_LEAN[i]=$LO; done
}

# merge_code_rules: the code rules. Rule 2 drops a later finding on the same
# spot and section with the same rec and fix, or from another report or lens
# with the same leaning (apply: the same fix too), never a high-confidence
# Bugs skip under one that is not; rule 3 makes a leaning split, or two applies with other
# fixes, from other reports or lenses a `disagree` decision (the earliest
# apply-leaning finding of its pairs leans apply, the others skip); rule 4 a
# high-confidence Bugs skip a `bug-skip` one; rule 5 a rec outside the set
# `user (no valid recommendation)` (no leaning); a written `user apply|skip`
# is a `judgement` decision
merge_code_rules() {
  local n=${#M_SEC[@]} i j p t r lr=() part=()
  for (( i = 0; i < n; i++ )); do lean_of "${M_RAW[i]}" 0; lr+=("$LO"); part+=(' '); done
  for (( i = 0; i < n; i++ )); do
    for (( j = 0; j < i; j++ )); do
      (( M_KEEP[j] )) || continue
      [[ ${M_SEC[i]} == "${M_SEC[j]}" ]] || continue
      # a bug-skip (rule 4) is never lost under a finding that is no bug-skip
      if [[ ${M_SEC[i]} == Bugs && ${M_CONF[i]} == high && ${lr[i]} == skip && ${M_CONF[j]} != high ]]; then continue; fi
      if [[ ${M_RAW[i]} == "${M_RAW[j]}" && ${M_FIX[i]} == "${M_FIX[j]}" ]] \
        || { [[ ${M_REP[i]} != "${M_REP[j]}" || ${M_LENS[i]} != "${M_LENS[j]}" ]] \
          && [[ -n ${lr[i]} && ${lr[i]} == "${lr[j]}" ]] && [[ ${lr[i]} == skip || ${M_FIX[i]} == "${M_FIX[j]}" ]]; }; then
        if same_spot "$i" "$j" 0; then M_KEEP[i]=0; break; fi
      fi
    done
  done
  for (( i = 0; i < n; i++ )); do
    (( M_KEEP[i] )) || continue
    for (( j = i + 1; j < n; j++ )); do
      (( M_KEEP[j] )) || continue
      [[ ${M_SEC[i]} == "${M_SEC[j]}" ]] || continue
      [[ ${M_REP[i]} != "${M_REP[j]}" || ${M_LENS[i]} != "${M_LENS[j]}" ]] || continue
      [[ -n ${lr[i]} && -n ${lr[j]} ]] || continue
      [[ ${lr[i]} != "${lr[j]}" ]] || [[ ${lr[i]} == apply && ${M_FIX[i]} != "${M_FIX[j]}" ]] || continue
      same_spot "$i" "$j" 0 || continue
      part[i]+="$j " part[j]+="$i "
    done
  done
  # each disagreement's leaning and record why (research.md R9); a partner
  # list is in collection order
  for (( i = 0; i < n; i++ )); do
    [[ ${part[i]} != ' ' ]] || continue
    t=-1
    for j in ${part[i]}; do
      if [[ ${lr[j]} == apply ]]; then t=$j; break; fi
    done
    M_WHY[i]=disagree
    if [[ ${lr[i]} == apply ]] && (( t < 0 || t > i )); then
      M_REC[i]='user apply (reviewers disagree)'
      p=${part[i]# }
      p=${p%% *}
      if [[ ${lr[p]} == skip ]]; then
        rec_why "${M_RAW[p]}"
        M_RWHY[i]="reviewers disagree: apply taken over ${M_LENS[p]}'s skip ($RW)"
      else
        M_RWHY[i]="reviewers disagree: ${M_LENS[i]}'s fix taken, ${M_LENS[p]}'s not"
      fi
    else
      M_REC[i]='user skip (reviewers disagree)'
      if [[ ${lr[i]} == skip ]]; then
        rec_why "${M_RAW[i]}"
        M_RWHY[i]="reviewers disagree: apply taken over ${M_LENS[i]}'s skip ($RW)"
      else
        M_RWHY[i]="reviewers disagree: ${M_LENS[t]}'s fix taken, ${M_LENS[i]}'s not"
      fi
    fi
  done
  for (( i = 0; i < n; i++ )); do
    (( M_KEEP[i] )) && [[ -z ${M_REC[i]} ]] || continue
    r=${M_RAW[i]}
    if [[ ${M_SEC[i]} == Bugs && ${M_CONF[i]} == high && $r =~ ^skip\ \((.+)\)$ ]]; then
      M_REC[i]="user skip (${BASH_REMATCH[1]})"
      M_WHY[i]=bug-skip
      M_RWHY[i]="bug-skip: reviewer's skip kept (${BASH_REMATCH[1]})"
    elif ! [[ $r =~ $REC_CODE_RE ]]; then
      M_REC[i]='user (no valid recommendation)'
    elif [[ $r == user* ]]; then
      M_REC[i]=$r
      M_WHY[i]=judgement
      rec_why "$r"
      M_RWHY[i]=$RW
    else
      M_REC[i]=$r
    fi
  done
  for (( i = 0; i < n; i++ )); do lean_of "${M_REC[i]}" 0; M_LEAN[i]=$LO; done
}

# merge_ids <design>: D1… in report order; else B (Bugs and Spec), S, A
# (Acceptance), P, C, R, W (Prose), [std], each numbered in collection order
# (lens, report, line); ORD in that print order
merge_ids() {
  local d=$1 i g p c
  ORD=()
  for g in B S A P C R W std D; do
    c=0
    for (( i = 0; i < ${#M_SEC[@]}; i++ )); do
      (( M_KEEP[i] )) || continue
      if (( d )); then p=D; else
        case ${M_SEC[i]} in
          Bugs | Spec) p=B ;;
          Security) p=S ;;
          Acceptance) p=A ;;
          Performance) p=P ;;
          Cuts) p=C ;;
          Readability) p=R ;;
          Prose) p=W ;;
          *) p=std ;;
        esac
      fi
      [[ $p == "$g" ]] || continue
      c=$((c + 1))
      if [[ $g == std ]]; then M_ID[i]="[std]$c"; else M_ID[i]="$g$c"; fi
      ORD+=("$i")
    done
  done
}

# rp_ok <i>: the call's report i is on disk, parsed and unchanged since checked
rp_ok() {
  [[ -s ${RP_PATH[$1]} ]] || return 1
  (( ! RP_BAD[$1] )) || return 1
  if (( RP_NEW[$1] )); then return 0; fi
  sum_of "${RP_PATH[$1]##*/}"
  [[ -n $S && $S == "${RP_HASH[$1]}" ]]
}

# merge_code: the code reviewers' findings (rules 2-5) and acceptance
# criteria; on /feat each criterion not met is an Acceptance finding A<n>,
# added after the rules (`user apply (criterion not met)`, why criterion)
merge_code() {
  local l r it sec secs lenses
  mreset
  for l in 7a 7b 7c 7d 7e 7f; do
    for (( r = 0; r < ${#RP_PATH[@]}; r++ )); do
      rp_ok "$r" || continue
      report_key "${RP_PATH[r]##*/}"
      lenses=${RK#*-}
      [[ +$lenses+ == *+$l+* ]] || continue
      parse "${RP_PATH[r]}" code-reviewer "$lenses"
      validate code-reviewer "$lenses"
      (( ! P_BAD )) || continue
      case $l in
        7a) secs='Bugs Spec Standards' ;;
        7b) secs=Security ;;
        7c) secs=Performance ;;
        7d) secs=Cuts ;;
        7e) secs=Readability ;;
        *) secs=Prose ;;
      esac
      for sec in $secs; do
        pitems "$sec ($l)"
        for it in ${IT[@]+"${IT[@]}"}; do madd "$sec" "$l" "$r" "$it" 0; done
      done
      if [[ $l == 7a ]]; then
        pitems 'Acceptance criteria (7a)'
        for it in ${IT[@]+"${IT[@]}"}; do
          case ${it##*' — '} in
            untested) UNTESTED+=("${it%' — '*}") ;;
            'not met'*) NOTMET+=("$it") ;;
          esac
        done
      fi
    done
  done
  merge_rules 0
  if [[ $SKILL == feat ]]; then
    for it in ${NOTMET[@]+"${NOTMET[@]}"}; do
      M_SEC+=(Acceptance) M_LENS+=(7a) M_REP+=('') M_TITLE+=("${it%' — '*}") M_AT+=('')
      M_FILE+=('') M_A+=(0) M_B+=(0) M_FIX+=('') M_CONF+=('')
      M_RAW+=('user apply (criterion not met)') M_REC+=('user apply (criterion not met)')
      M_KEEP+=(1) M_ID+=('') M_BODY+=("$it") M_LEAN+=(apply) M_WHY+=(criterion)
      M_RWHY+=('criterion not met: sent to the implementer') M_RES+=('')
    done
  fi
  merge_ids 0
}

# merge_design: the design reviewers' findings (rules 2, 3, 5), PARA
merge_design() {
  local r it lenses
  mreset
  for (( r = 0; r < ${#RP_PATH[@]}; r++ )); do
    rp_ok "$r" || continue
    report_key "${RP_PATH[r]##*/}"
    lenses=${RK#*-}
    parse "${RP_PATH[r]}" design-reviewer "$lenses"
    validate design-reviewer "$lenses"
    (( ! P_BAD )) || continue
    if pget 'Paraphrase vs brief (4c)'; then PARA=$V; fi
    pitems Findings
    for it in ${IT[@]+"${IT[@]}"}; do madd "${it%% *}" "$lenses" "$r" "${it#* }" 1; done
  done
  merge_rules 1
  merge_ids 1
}

# ftext <i>: FT = the merged finding as printed (finding:, apply:)
ftext() {
  FT="${M_ID[$1]} ${M_SEC[$1]} — ${M_BODY[$1]} — rec: ${M_REC[$1]}"
}

# fsub <i>: FS = its Log sub-line; an S finding gives its file and title
# only, a [sec] one its spot and title (no exploit detail, no rec: lens 7b's
# accepted list knows them by that)
fsub() {
  local i=$1 spot
  spot=${M_AT[i]:--}
  case ${M_SEC[i]} in
    Security) FS="    - ${M_ID[i]} ${M_FILE[i]:--} — ${M_TITLE[i]}" ;;
    '[sec]') FS="    - ${M_ID[i]} $spot — ${M_TITLE[i]}" ;;
    *) FS="    - ${M_ID[i]} $spot — ${M_TITLE[i]} — rec: ${M_REC[i]}" ;;
  esac
}

# id_group <id>: IG = its group (B, S, A, [std], C, P, R, W, D)
id_group() { IG=${1%%[0-9]*}; }

# apply_ord <index>...: AO = the indices in apply order (bugs, security and
# acceptance, standards, cuts, performance, readability, prose; design in its
# order)
apply_ord() {
  local g i
  AO=()
  for g in B S A '[std]' C P R W D; do
    for i in "$@"; do
      id_group "${M_ID[i]}"
      if [[ $IG == "$g" ]]; then AO+=("$i"); fi
    done
  done
}

# mcount: MC_A, MC_S (apply-, skip-leaning), MC_USER (ids with no leaning),
# MC_SECA, MC_SECS ([sec] ids to apply, skipped), MC_APPLY (the
# apply-leaning indices, in apply order)
mcount() {
  local i ap=()
  MC_A=0 MC_S=0 MC_USER=() MC_SECA=() MC_SECS=() MC_APPLY=()
  for i in ${ORD[@]+"${ORD[@]}"}; do
    case ${M_LEAN[i]} in
      apply) MC_A=$((MC_A + 1)); ap+=("$i") ;;
      skip) MC_S=$((MC_S + 1)) ;;
      *) MC_USER+=("${M_ID[i]}") ;;
    esac
    case ${M_SEC[i]} in
      '[sec]')
        case ${M_REC[i]} in
          apply) MC_SECA+=("${M_ID[i]}") ;;
          skip*) MC_SECS+=("${M_ID[i]}") ;;
        esac ;;
    esac
  done
  apply_ord ${ap[@]+"${ap[@]}"}
  MC_APPLY=(${AO[@]+"${AO[@]}"})
}

# review_print <design>: the paraphrase:, counts: and finding: lines
review_print() {
  local i c
  if (( $1 )); then
    if [[ -n $PARA ]]; then out 13 "paraphrase: $PARA"; fi
    c="counts: ${#ORD[@]} findings, $MC_A applied, $MC_S skipped"
    if (( ${#MC_SECA[@]} )); then comma "${MC_SECA[@]}"; c+="; security: $J"; fi
    if (( ${#MC_SECS[@]} )); then comma "${MC_SECS[@]}"; c+="; security skipped: $J"; fi
  else
    c="counts: ${#ORD[@]} findings, $MC_A to apply, $MC_S skipped"
    if (( ${#UNTESTED[@]} )); then comma "${UNTESTED[@]}"; c+="; untested: $J"; fi
  fi
  out 15 "$c"
  for i in ${ORD[@]+"${ORD[@]}"}; do ftext "$i"; out 16 "finding: $FT"; done
}

# review_subs: the gate's finding sub-lines
review_subs() {
  local i
  for i in ${ORD[@]+"${ORD[@]}"}; do fsub "$i"; qlog "$FS"; done
}

# decided_subs: a soft code-review gate's `decided:` sub-lines, one per
# decision resolved soft, in print order (contracts/review.md of
# gate-reasons, Lines printed and logged): `<id> <Section> — <why key> —
# fixed|left — <record why>`, a Security one `<id> <file|-> — <title> —
# fixed` as fsub writes it (no why: no exploit detail)
decided_subs() {
  local i act
  for i in ${ORD[@]+"${ORD[@]}"}; do
    [[ ${M_RES[i]-} == soft ]] || continue
    if [[ ${M_SEC[i]} == Security ]]; then
      qlog "    - decided: ${M_ID[i]} ${M_FILE[i]:--} — ${M_TITLE[i]} — fixed"
      continue
    fi
    act=left
    if [[ ${M_LEAN[i]} == apply ]]; then act=fixed; fi
    qlog "    - decided: ${M_ID[i]} ${M_SEC[i]} — ${M_WHY[i]} — $act — ${M_RWHY[i]}"
  done
}

# soft_text: ST_TEXT = a soft review gate's line after its tag; a skipped
# finding's why is its rec's parenthesis (`skip (x)` and `user skip (x)`)
soft_text() {
  local i a=() s=() w
  for i in ${ORD[@]+"${ORD[@]}"}; do
    # by leaning: a decision resolved soft is taken as it leans
    case ${M_LEAN[i]} in
      apply) a+=("${M_ID[i]}") ;;
      skip) rec_why "${M_REC[i]}"; w=$RW; s+=("${M_ID[i]} (reviewer: \"$w\")") ;;
    esac
  done
  comma ${a[@]+"${a[@]}"}
  ST_TEXT="auto-applied ${J:-none}"
  if (( ${#s[@]} )); then comma "${s[@]}"; ST_TEXT+="; skipped $J"; fi
  if (( ${#UNTESTED[@]} )); then comma "${UNTESTED[@]}"; ST_TEXT+="; untested: $J"; fi
}

# latest_gate <head>: LGI = the latest gate line (tagged) with that head, or
# -1 (/fix: since the latest back to)
latest_gate() {
  local i
  LGI=-1
  back_cut
  for (( i = ${#LG[@]} - 1; i >= R0; i-- )); do
    [[ -n ${LT[i]} ]] || continue
    head_of "$i"
    if [[ $HD == "$1" ]]; then LGI=$i; return 0; fi
  done
}

# gate_passed <i>: gate i passed (soft, or answered with a kind that goes on)
gate_passed() {
  answer_of "$1"
  if [[ ${LT[$1]} == soft ]] && ! has_sub "$1" '    - override: hard — '; then return 0; fi
  case $AK in
    '' | stop | 'back to '* | 'skip '*) return 1 ;;
  esac
}

# sub_text <gate index> <id>: SUBT = that finding's sub-line text ("" none)
sub_text() {
  local j
  SUBT=
  subs_of "$1"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    # a decided: sub-line records a finding, it is none
    [[ ${LG[j]} != '    - decided: '* ]] || continue
    if [[ ${LG[j]} == "    - $2 "* ]]; then SUBT=${LG[j]#'    - '}; return 0; fi
  done
}

# log_apply <head>: AP = the sub-line texts of the findings the latest such
# gate applied (auto-applied, or the outcome's picked ids) minus the dropped
# ones, in apply order
log_apply() {
  local g j ids='' d=' ' id g2
  AP=()
  latest_gate "$1"
  g=$LGI
  (( g >= 0 )) || return 0
  if [[ ${LT[g]} == soft ]] && seg "${LG[g]#*' — '}" 'auto-applied '; then ids=$SG; fi
  subs_of "$g"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    case ${LG[j]} in
      '    - outcome: picked '*) ids=${LG[j]#'    - outcome: picked '}; ids=${ids%%'; '*} ;;
      '    - outcome: none picked'*) ids= ;;
    esac
  done
  for (( j = g + 1; j < ${#LG[@]}; j++ )); do
    if [[ ${LG[j]} == '    - dropped: '* ]]; then id=${LG[j]#'    - dropped: '}; d+="${id%% *} "; fi
  done
  [[ $ids != none ]] || ids=
  for g2 in B S A '[std]' C P R W D; do
    for id in ${ids//,/ }; do
      id_group "$id"
      [[ $IG == "$g2" && $d != *" $id "* ]] || continue
      sub_text "$g" "$id"
      if [[ -n $SUBT ]]; then AP+=("${SUBT% — rec: *}"); else AP+=("$id"); fi
    done
  done
}

# log_ids <head>: MIDS = the finding ids of the latest such gate's sub-lines
# (decided: sub-lines skipped)
log_ids() {
  local j id
  MIDS=()
  latest_gate "$1"
  (( LGI >= 0 )) || return 0
  subs_of "$LGI"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    [[ ${LG[j]} != '    - decided: '* ]] || continue
    id=${LG[j]#'    - '}
    id=${id%% *}
    if [[ $id =~ ^([ABSPCRDW]|\[std\])[0-9]+$ ]]; then MIDS+=("$id"); fi
  done
}

# inlist <x> <item>...: 0 when x is one of the items
inlist() {
  local x=$1 y
  shift
  for y in "$@"; do if [[ $y == "$x" ]]; then return 0; fi; done
  return 1
}

# check_dropped: the dropped: arguments name a P or R id cut by a C id of
# MIDS (merge rule 1); 1 after a refusal
check_dropped() {
  local k id c
  for (( k = 0; k < ${#A_DROPPED[@]}; k++ )); do
    id=${A_DROPPED[k]} c=${A_CUTBY[k]}
    if [[ $id =~ ^[PR][0-9]+$ && $c =~ ^C[0-9]+$ ]] \
      && inlist "$id" ${MIDS[@]+"${MIDS[@]}"} && inlist "$c" ${MIDS[@]+"${MIDS[@]}"}; then
      continue
    fi
    refuse "dropped: $id: only a P or R finding cut by a C finding of this list"
    return 1
  done
}

# log_dropped: the accepted drops as sub-lines
log_dropped() {
  local k
  for (( k = 0; k < ${#A_DROPPED[@]}; k++ )); do
    qlog "    - dropped: ${A_DROPPED[k]} (cut by ${A_CUTBY[k]})"
  done
}

# rj_items <gate index> <items>: RJ += `<id> <spot> — <words>` for each
# `<id> (reviewer: "<why>")`, `<id> (user: "<words>")` or `<id> (as recommended)`
rj_items() {
  local g=$1 t=$2 id w spot
  while [[ -n $t ]]; do
    id=${t%% *}
    t=${t#"$id"}
    t=${t# }
    case $t in
      '(reviewer: "'* | '(user: "'*)
        t=${t#*': "'}
        if [[ $t == *'"), '* ]]; then w=${t%%'"), '*}; t=${t#*'"), '}; else w=${t%'")'}; t=; fi ;;
      '(as recommended)'*) w='as recommended'; t=${t#'(as recommended)'}; t=${t#', '} ;;
      *) w=; if [[ $t == *', '* ]]; then t=${t#*', '}; else t=; fi ;;
    esac
    sub_text "$g" "$id"
    spot=${SUBT#* }
    spot=${spot%%' — '*}
    RJ+=("$id ${spot:--} — $w")
  done
}

# rejected_lines: RJ = every finding skipped or rejected at a review gate so
# far (from the gate line and outcome: sub-lines; a decided: sub-line is no
# finding, sub_text skips it)
rejected_lines() {
  local i j t
  RJ=()
  back_cut
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    [[ -n ${LT[i]} ]] || continue
    head_of "$i"
    case $SKILL:$HD in feat:'4 Design review' | feat:'7 Code review' | fix:'4 Code review') ;; *) continue ;; esac
    t=${LG[i]#*' — '}
    if [[ ${LT[i]} == soft && $t == *'; skipped '* ]]; then
      t=${t#*'; skipped '}
      if [[ $t == *'; untested: '* ]]; then t=${t%'; untested: '*}; fi
      rj_items "$i" "$t"
    fi
    subs_of "$i"
    for j in ${SUBS[@]+"${SUBS[@]}"}; do
      t=${LG[j]}
      [[ $t == '    - outcome: '*'; rejected '* ]] || continue
      t=${t#*'; rejected '}
      if [[ $t == *'; untested: '* ]]; then t=${t%'; untested: '*}; fi
      rj_items "$i" "$t"
    done
  done
}

# accepted_sec: AS = the accepted [sec] design findings (/feat 4's
# auto-applied or picked ids), `<id> <spot> — <title>`
accepted_sec() {
  local t
  AS=()
  [[ $SKILL == feat ]] || return 0
  log_apply '4 Design review'
  for t in ${AP[@]+"${AP[@]}"}; do
    sub_text "$LGI" "${t%% *}"
    # a [sec] sub-line is the one without a rec
    if [[ -n $SUBT && $SUBT != *' — rec: '* ]]; then AS+=("$SUBT"); fi
  done
}

# --- review gates ----------------------------------------------------------------------------
# contracts/gates.md, 4 Design review, 7 Code review, 7 review fixes, /fix 4.

# rmode <path>: RM = the parse mode of a report of the token role_of read (a
# reviewer: the lenses of its key)
rmode() {
  if [[ $AGENT == *reviewer ]]; then report_key "${1##*/}"; RM=${RK#*-}; else RM=$MODE; fi
}

# snap_check: the listed files the reviewers' tools rewrote are put back
# (`state.sh put-back`), then `state.sh unchanged` with the call's snapshot
# names what is left (gates.md, step 4)
SNAPF=0
snap_check() {
  local l first=1 n=${#LOGQ[@]}
  st put-back "$SF" "$A_SNAP"
  if [[ -n $ST ]]; then
    while IFS= read -r l; do
      qlog "- [!] tool rewrite: $l"
      PEND+=("${LOGQ[${#LOGQ[@]} - 1]}")
    done <<<"$ST"
    # ahead of the lines the decision has queued already
    LOGQ=("${PEND[@]}" ${LOGQ[@]+"${LOGQ[@]:0:n}"})
  fi
  st unchanged "$SF" "$A_SNAP"
  while IFS= read -r l; do
    if (( first )); then
      first=0
      [[ $l == changed ]] || return 0
      SNAPF=1
      reason 'files changed outside the reports'
      continue
    fi
    reason "changed: ${l#- }"
  done <<<"$ST"
}

# kept_lists: the answers and the assumptions fix_lists read, for a fix-mode
# spawn of /fix; a list with no item is left out
kept_lists() {
  if (( ${#FA_ANS[@]} )); then slist answers "${FA_ANS[@]}"; fi
  if (( ${#FA_ASM[@]} )); then slist assumptions "${FA_ASM[@]}"; fi
}

# spawn_fixes <apply line>...: the fix-mode implementer (FAILS: a retry's); in
# /fix with the answers and assumptions the fix was built on, so that no
# finding undoes one
spawn_fixes() {
  local t=7-fixes
  if [[ $SKILL == feat ]]; then
    spawn_row 6 fix 7-fixes
    skey who 'review fixes'
  else
    t=4-fixes
    fix_lists
    private_lists
    spawn_row 2 fix 4-fixes
    skey who implementer
  fi
  kr_keys 1
  slist apply "$@"
  if (( ${#FAILS[@]} )); then slist failures "${FAILS[@]}"; fi
  if [[ $SKILL == fix ]]; then kept_lists; fi
  sinputs
  bline "$t" "$RPATH"
}

# spawn_ship_fixes: the fix-mode implementer after `changed` at the ship gate,
# or `changed` or back to the ship phase at the ship fixes' own (ship_fixes set
# CHW, HITS and HELD_F; FAILS: a retry's, else the checks that held the ship);
# in /fix with the answers and assumptions, as spawn_fixes
spawn_ship_fixes() {
  local t=8-fixes
  if (( ! ${#FAILS[@]} )); then FAILS=(${HELD_F[@]+"${HELD_F[@]}"}); fi
  if [[ $SKILL == feat ]]; then
    spawn_row 6 fix 8-fixes
    skey who 'ship fixes'
  else
    t=5-fixes
    fix_lists
    private_lists
    spawn_row 2 fix 5-fixes
    skey who implementer
  fi
  slist instructions "$CHW"
  slist 'secret hits' ${HITS[@]+"${HITS[@]}"}
  kr_keys 1
  if (( ${#FAILS[@]} )); then slist failures "${FAILS[@]}"; fi
  if [[ $SKILL == fix ]]; then kept_lists; fi
  sinputs
  bline "$t" "$RPATH"
}

# amend_spawn <continue id | ""> <apply line>...: the planner amend after gate 4
amend_spawn() {
  local c=$1
  shift
  spawn_row 3 amend 3-plan "$c"
  slist apply "$@"
  sinputs
  bline 3 "$RPATH"
}

# merged_apply <index>...: MA = their merged findings in apply order
merged_apply() {
  local i
  MA=()
  apply_ord "$@"
  for i in ${AO[@]+"${AO[@]}"}; do ftext "$i"; MA+=("$FT"); done
}

# spawn_7e: /feat 7's second batch (medium, large), after 7a-7d's call
spawn_7e() {
  local k words=()
  spawn_7e_block
  words=("$RPATH" "${RP_PATH[@]}")
  for (( k = 0; k < ${#RP_PATH[@]}; k++ )); do words+=("sum=${RP_PATH[k]##*/}:${RP_HASH[k]}"); done
  NEED_SNAP=1
  out_call 22 'boundary:' 7e "${words[@]}" 'snapshot=@SNAP@'
}

# spawn_7e_block: the second batch's spawn block, lens 7e's group under the
# run's variant (its cuts: 7d's report among the call's reports); RPATH = its
# report path
spawn_7e_block() {
  local k cuts=none
  key_7e
  diff_base
  out 12 "diff: git diff $DIFF_BASE"
  spawn_group "${GR_ROWS[${#GR_ROWS[@]} - 1]}" review "$K7E"
  diff_write
  skey diff "git diff $DIFF_BASE"
  skey 'diff file' "$DIFF_FILE"
  known_file_key
  for (( k = 0; k < ${#RP_PATH[@]}; k++ )); do
    report_key "${RP_PATH[k]##*/}"
    if [[ +${RK#*-}+ == *+7d+* ]]; then cuts=${RP_PATH[k]}; fi
  done
  skey cuts "$cuts"
  rejected_lines
  slist rejected ${RJ[@]+"${RJ[@]}"}
  sinputs
}

# security_bug: 0 when the 1 Assess facts name security or lack risk area
security_bug() {
  assess_facts
  (( ! AF_HAS_RISK )) || [[ ,${AF_RISK// /}, == *,security,* ]]
}

# plan_rows <all|no3|only3>: gate 4's 3 Plan, paraphrase and checklist rows
# (small, medium), in their order: all of them, all but plan3_rows (gate 3
# stopped and evaluated them), or plan3_rows alone (a gate 3 softened on
# large: they are checked here). plan3_rows: assumption <k> needs you,
# constitution, blocker, checklist item, fact missing: unchecked checklist
# items
plan_rows() {
  local k rest p3=1 other=1
  case $1 in no3) p3=0 ;; only3) other=0 ;; esac
  plan_facts
  if (( p3 )); then
    if [[ -n $PF_ASSUME && $PF_ASSUME != none ]]; then
      for k in ${PF_ASSUME//,/ }; do reason "assumption $k needs you"; done
    fi
    if [[ -n $PF_CONST && $PF_CONST != pass ]]; then
      rest=$PF_CONST
      while [[ -n $rest ]]; do
        reason "constitution: ${rest%%', '*}"
        if [[ $rest == *', '* ]]; then rest=${rest#*', '}; else rest=; fi
      done
    fi
    if [[ $PF_BLOCK == yes ]]; then reason blocker; fi
  fi
  if (( other )); then
    trigger_increase
    for k in ${PF_MISSING[@]+"${PF_MISSING[@]}"}; do reason "fact missing: $k"; done
    if [[ $PARA == contradicts* ]]; then reason 'paraphrase contradicts the brief'; fi
  fi
  (( p3 )) || return 0
  p2_facts
  if (( ! P2_HAS )); then
    reason 'fact missing: unchecked checklist items'
  elif (( P2_SOFT )) && [[ $P2_UNCHK != none ]]; then
    reason 'checklist item'
  fi
}

# own_finding <i>: 0 when merged finding i needs its own answer whatever the
# configuration (no leaning, or a Security finding leaning skip)
own_finding() {
  [[ -z ${M_LEAN[$1]} ]] || [[ ${M_SEC[$1]} == Security && ${M_LEAN[$1]} == skip ]]
}

# reason_cell <reason> [<n> [<size>]]: RCL = the cell of a reason at gate n
# (default: the code-review gate, 7 /feat, 4 /fix) for that size (default:
# Size's column): the size token, else the plain one, else auto (as gate_cfg
# reads the size reason's)
reason_cell() {
  local g=" $F_GATES " n=${2-} z=${3-} t
  if [[ -z $n ]]; then n=7; [[ $SKILL == feat ]] || n=4; fi
  t=$SKILL.$n.$1
  if [[ -z $z ]]; then
    [[ -n ${SC-} ]] || size_col
    z=$SC
  fi
  RCL=auto
  if [[ $g == *" $t.$z="* ]]; then
    RCL=${g#*" $t.$z="}
  elif [[ $g == *" $t="* ]]; then
    RCL=${g#*" $t="}
  else
    return 0
  fi
  RCL=${RCL%% *}
}

# sec_key <section>: SECK = its section key (bugs … prose), "" for Acceptance
sec_key() {
  case $1 in
    Bugs) SECK=bugs ;;
    Spec) SECK=spec ;;
    Standards) SECK=standards ;;
    Security) SECK=security ;;
    Performance) SECK=performance ;;
    Cuts) SECK=cuts ;;
    Readability) SECK=readability ;;
    Prose) SECK=prose ;;
    *) SECK= ;;
  esac
}

# resolve_code: each code finding's M_RES (contracts/review.md of
# gate-reasons, Resolution at the gate), first match wins: own (RC_OWN ids);
# hard, a written hard cell of its section key (any finding) or its why key
# (a decision), M_HK the keys; soft, a decision with a written soft cell of
# either key (its leaning taken); stop, a decision the default stops (RC_YOU
# ids); go, a plain finding (a Security apply among them is fixed and listed
# in auto-applied). RC_HARD = the `<key>: hard (<ids>)` reasons, one per key
# in GATE_REASONS order
resolve_code() {
  local i k sc wc ids
  RC_OWN=() RC_YOU=() RC_HARD=() M_HK=()
  for i in ${ORD[@]+"${ORD[@]}"}; do
    M_HK[i]=' '
    if own_finding "$i"; then
      M_RES[i]=own
      RC_OWN+=("${M_ID[i]}")
      continue
    fi
    sec_key "${M_SEC[i]}"
    sc=auto wc=auto
    if [[ -n $SECK ]]; then reason_cell "$SECK"; sc=$RCL; fi
    if [[ -n ${M_WHY[i]} ]]; then reason_cell "${M_WHY[i]}"; wc=$RCL; fi
    if [[ $sc == hard ]]; then M_HK[i]+="$SECK "; fi
    if [[ $wc == hard ]]; then M_HK[i]+="${M_WHY[i]} "; fi
    if [[ ${M_HK[i]} != ' ' ]]; then
      M_RES[i]=hard
    elif [[ -n ${M_WHY[i]} ]] && [[ $sc == soft || $wc == soft ]]; then
      M_RES[i]=soft
    elif [[ -n ${M_WHY[i]} ]]; then
      M_RES[i]=stop
      RC_YOU+=("${M_ID[i]}")
    else
      M_RES[i]=go
    fi
  done
  for k in $GATE_REASONS; do
    ids=()
    for i in ${ORD[@]+"${ORD[@]}"}; do
      if [[ ${M_RES[i]} == hard && ${M_HK[i]} == *" $k "* ]]; then ids+=("${M_ID[i]}"); fi
    done
    if (( ${#ids[@]} )); then comma "${ids[@]}"; RC_HARD+=("$k: hard ($J)"); fi
  done
}

# review_gate <token>: the merged list, its rows, the gate line and next
review_gate() {
  local design=0 head i tk h g3
  case $SKILL:$1 in
    feat:4) design=1 head='4 Design review' ;;
    feat:*) head='7 Code review' ;;
    *) head='4 Code review' ;;
  esac
  if (( design )); then merge_design; else merge_code; fi
  mcount
  size_col
  h=0
  if [[ $SC == large ]]; then h=1; fi
  if [[ $SKILL == fix ]]; then
    assess_facts
    if (( ! AF_HAS_RISK )); then reason 'fact missing: risk area'; fi
    if security_bug; then reason 'security risk area'; fi
  fi
  # the size reason, then gates: hard (contracts/gates.md of configurable-gates)
  size_gate "${1%e}" "$h" large
  g3=1
  if (( design )) && ! g3_stop; then g3=0; fi
  if (( ! design )); then
    # own findings stop whatever the size reason; /feat lists a decision and
    # a written hard key only while the size reason (size: hard, gates:
    # hard, large) is not in force, /fix always (FR-015)
    resolve_code
    if (( ${#RC_OWN[@]} )); then comma "${RC_OWN[@]}"; reason "$J need their own answer"; fi
    if [[ $SKILL == fix ]] || { ! in_force "${1%e}" "$h" && [[ $GC != hard ]]; }; then
      if (( ${#RC_YOU[@]} )); then comma "${RC_YOU[@]}"; reason "$J need you"; fi
      for i in ${RC_HARD[@]+"${RC_HARD[@]}"}; do reason "$i"; done
    fi
  elif ! in_force "${1%e}" "$h"; then
    if (( ${#MC_USER[@]} )); then comma "${MC_USER[@]}"; reason "$J need you"; fi
    # gate 3 stopped: it evaluated plan3_rows
    if (( g3 )); then plan_rows no3; else plan_rows all; fi
  elif (( ! g3 )); then
    # large in force after a gate 3 softened on large: its reasons here
    plan_rows only3
  fi
  review_print "$design"
  if (( design && g3 && G3I >= 0 )); then
    for (( i = G3I + 1; i < ${#LG[@]}; i++ )); do
      if [[ ${LG[i]} == '- [x] 3 Plan — amended'* ]]; then out 14 'note: plan amended after gate 3'; break; fi
    done
  fi
  token_of "$head"
  tk=$TK
  if (( ${#REASONS[@]} )); then
    hard_gate "$head"
    review_subs
    answer_call "$tk"
    return 0
  fi
  VERDICT=soft
  soft_text
  soft_mark
  qlog "- [x] $head [soft] — $ST_TEXT$SM"
  review_subs
  if (( ! design )); then decided_subs; fi
  merged_apply ${MC_APPLY[@]+"${MC_APPLY[@]}"}
  if (( design )); then
    phase2_mode
    if [[ $ST == 'soft 4 open' ]]; then qlog '    - spec assumptions: kept as recommended'; fi
    if (( ${#MA[@]} )); then agent_id planner; amend_spawn "$AID" "${MA[@]}"; else enter 5; fi
  elif (( ${#MA[@]} )); then
    spawn_fixes "${MA[@]}"
  else
    ship_phase
    enter "$SHIP"
  fi
  answer_call "$tk"
}

# review_boundary <token>: a reviewer batch's call (/feat 4, 7, 7e; /fix 4)
review_boundary() {
  local tok=$1 f i turn=1 new rf=0 again=1 slip=0
  [[ -n $A_SNAP ]] || usage "snapshot= missing on a reviewer batch call: $SYN"
  (( ${#A_REPORTS[@]} )) || usage "boundary $tok takes the batch's reports: $SYN"
  key_7e
  batch_covered "$tok"
  phase_head "$tok"
  role_of "$tok"
  # a report passed again carries its sum=: 7a-7d's at 7e, after a reformat
  # or fresh spawn line of this batch all but the reformatted or respawned ones
  reformat_keys
  case "$RFK$FSK" in *" ${tok%e}-"*) rf=1 ;; esac
  DEFER_MISS=1
  for f in "${A_REPORTS[@]}"; do
    sum_of "${f##*/}"
    new=1
    if [[ -n $S ]]; then
      new=0
    else
      report_key "${f##*/}"
      if [[ $tok == 7e && $RK != "$K7E" ]] || { [[ $tok != 7e ]] && (( rf )) && [[ "$RFK$FSK" != *" $RK "* ]]; }; then
        usage "sum= missing for ${f##*/}: $SYN"
      fi
    fi
    rmode "$f"
    check_report "$f" "$AGENT" "$RM" "$new"
  done
  DEFER_MISS=0
  snap_check
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    report_key "${RP_PATH[i]##*/}"
    if (( RP_BAD[i] )); then
      slip=1
      if turn_used "$RK"; then turn=0; fi
    fi
    if (( RP_MISS[i] )); then
      slip=1
      if [[ $FSK == *" $RK "* ]]; then again=0; fi
    fi
  done
  # a group's missing report gets one fresh spawn, with the others' reformat
  # turns, when nothing else failed; otherwise each is a failed check
  if (( ! CHK_FAIL && ! SNAPF && turn && again && slip )); then reformat "$tok"; return 0; fi
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    if (( RP_MISS[i] )); then fail_check "report missing: ${RP_PATH[i]##*/}"; fi
  done
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    (( RP_BAD[i] )) || continue
    reason "unparsable: ${RP_UR[i]}"
    if [[ -n ${RP_TEXT[i]} ]]; then out 6 "unparsable line: ${RP_TEXT[i]}"; fi
  done
  size_col
  if [[ $SKILL:$tok == feat:7 && $SC != small ]]; then
    if (( ${#REASONS[@]} )); then
      hard_gate '7 Code review'
      token_of '7 Code review'
      answer_call "$TK"
    else
      VERDICT=soft
      spawn_7e
    fi
    return 0
  fi
  review_gate "$tok"
}

# changed_at <i>: CHW = the words of entry i's `changed` answer; 1 when it has
# none
changed_at() {
  local j
  CHW=
  subs_of "$1"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    [[ ${LG[j]} == '    - answer: changed (user: "'* ]] || continue
    CHW=${LG[j]#'    - answer: changed (user: "'}
    CHW=${CHW%'")'}
    return 0
  done
  return 1
}

# fixes_start <gate head> <who>: FXS = the index the fix-mode work starts
# after (the gate, or a later <who> gate, hard or overridden, answered changed;
# or back to the ship phase, which only the ship fixes' gate takes), FXW = the
# gate whose changed answer has the words to apply
fixes_start() {
  local i
  ship_phase
  latest_gate "$1"
  FXS=$LGI FXW=$LGI
  (( FXS >= 0 )) || return 0
  for (( i = FXS + 1; i < ${#LG[@]}; i++ )); do
    [[ -n ${LT[i]} ]] || continue
    head_of "$i"
    [[ $HD == "$2" ]] || continue
    if changed_at "$i"; then
      FXS=$i FXW=$i
    elif has_sub "$i" "    - answer: back to $SHIP "; then
      # the same words again
      FXS=$i
    fi
  done
}

# owed_fixes <gate head> <who>: 0 when the passed gate's fixes are owed; AP =
# them, FAILS = a retry's failures
owed_fixes() {
  FAILS=()
  latest_gate "$1"
  (( LGI >= 0 )) || return 1
  gate_passed "$LGI" || return 1
  log_apply "$1"
  (( ${#AP[@]} )) || return 1
  fixes_start "$1" "$2"
  owed_after "$2"
}

# owed_after <who>: 0 when no <who> line follows FXS, or the last one is the
# retry line; FAILS = its failures then
owed_after() {
  local i last=-1 l
  FAILS=()
  for (( i = FXS + 1; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]} == "- [x] $1 — "* ]]; then last=$i; fi
  done
  (( last >= 0 )) || return 0
  [[ ${LG[last]} == "- [x] $1 — checks failed (retry 1 of 1): "* ]] || return 1
  l=${LG[last]#"- [x] $1 — checks failed (retry 1 of 1): "}
  while [[ -n $l ]]; do
    FAILS+=("${l%%', '*} → fail")
    if [[ $l == *', '* ]]; then l=${l#*', '}; else l=; fi
  done
}

# ship_fixes: 0 when the latest ship gate was answered changed; FXS = where the
# ship fixes start, CHW = the words of the changed answer they apply, HITS =
# the gate's blocked: items, HELD_F = the run's own failing checks that held the
# ship, SFW = their head
HELD_F=()
ship_fixes() {
  local j l
  ship_phase
  SFW='8 ship fixes' HITS=() HELD_F=()
  if [[ $SKILL == fix ]]; then SFW='5 implementer'; fi
  fixes_start "$SHIP Ship" "$SFW"
  (( FXS >= 0 )) || return 1
  changed_at "$LGI" || return 1
  subs_of "$LGI"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    if [[ ${LG[j]} == '    - blocked: '* ]]; then HITS+=("${LG[j]#'    - blocked: '}"); fi
  done
  if has_sub "$LGI" '    - held' && seg "${LG[LGI]#*' — '}" 'checks fail: '; then
    l=$SG
    while [[ -n $l ]]; do
      HELD_F+=("${l%%', '*} → fail")
      if [[ $l == *', '* ]]; then l=${l#*', '}; else l=; fi
    done
  fi
  changed_at "$FXW"
}

# fixes_retry_used <gate head> <who>: 0 when the fixes' retry line follows
# their start
fixes_retry_used() {
  local i
  fixes_start "$1" "$2"
  for (( i = FXS + 1; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]} == "- [x] $2 — checks failed (retry 1 of 1): "* ]]; then return 0; fi
  done
  return 1
}

# fixes_pre <token>: the dropped: arguments (refused, or logged first) and,
# with no report, what is left to apply; 0 when the call is decided
fixes_pre() {
  local gh='7 Code review'
  if [[ $SKILL == fix ]]; then gh='4 Code review'; fi
  log_ids "$gh"
  check_dropped || return 0
  log_dropped
  (( ${#A_REPORTS[@]} == 0 )) || return 1
  VERDICT=soft
  log_apply "$gh"
  if (( ${#AP[@]} )); then
    spawn_fixes "${AP[@]}"
  else
    ship_phase
    enter "$SHIP"
  fi
}

# sec_reverted <fixes value>: the S ids a soft code-review gate auto-applied
# (no user saw them) that the Fixes (fix mode) value does not report as
# `<id> → applied` (reverted, missing or any other status) add `<ids> need
# their own answer` (contracts/review.md of gate-reasons, After the review
# fixes)
sec_reverted() {
  local g fx=" ${1//[,;(]/ } " id ids=()
  if [[ $SKILL == feat ]]; then latest_gate '7 Code review'; else latest_gate '4 Code review'; fi
  g=$LGI
  (( g >= 0 )) && [[ ${LT[g]} == soft ]] || return 0
  ! has_sub "$g" '    - override: hard — ' || return 0
  seg "${LG[g]#*' — '}" 'auto-applied ' || return 0
  for id in ${SG//,/ }; do
    [[ $id =~ ^S[0-9]+$ ]] || continue
    if [[ $fx != *" $id → applied "* ]]; then ids+=("$id"); fi
  done
  if (( ${#ids[@]} )); then comma "${ids[@]}"; reason "$J need their own answer"; fi
}

# dec_fixes <token>: a fix-mode implementer's report (7-fixes, 4-fixes; the
# ship fixes' 8-fixes, 5-fixes)
dec_fixes() {
  local fx res nv=0 ship=0 gate_head='7 Code review' src='review fixes'
  case $1 in 8-fixes | 5-fixes) ship=1 gate_head='8 Ship' src='ship fixes' ;; esac
  if reparse 0 implementer fix; then
    pget 'Fixes (fix mode)'
    fx=$V
    kr_read
    checks_log
    res=${J:-none}
    kr_merge
    kr_judge
    log_who "$PH" "$fx; checks: $res; "
    nv=$NV_SEEN
    # /fix has no retry here: a failure of the run's own goes to phase 3, the
    # question about the waiting checks with it (a gate below asks it at once)
    if [[ $SKILL == fix ]] && (( ${#FC[@]} )); then ask_log; fi
    kr_log
    # a blocker is the user's to decide: hard, never a retry first
    problems_read "${PH%% *}" "$src"
    problems_out
    if (( ${#DP_B[@]} )); then reason 'design problem'; fi
    if [[ $SKILL == feat ]]; then
      if (( ! nv )); then
        reason 'Not verified line missing'
      elif (( ${#FC[@]} )); then
        comma "${FC[@]}"
        if fixes_retry_used "$gate_head" "$PH"; then
          reason "checks fail after retry: $J"
          own_reason ''
        elif (( ${#DP_B[@]} )); then
          reason "checks fail: $J"
          own_reason ''
        else
          VERDICT=soft
          notes_log "${PH%% *}" "$src"
          qlog "- [x] $PH [soft] — checks failed (retry 1 of 1): $J"
          ask_log
          kr_lines
          own_lines
          if (( ship )); then
            ship_fixes || die 'the ship gate has no changed answer'
            spawn_ship_fixes
          else
            log_apply "$gate_head"
            spawn_fixes ${AP[@]+"${AP[@]}"}
          fi
          answer_call "$1"
          return 0
        fi
      else
        kr_reason ''
      fi
    elif (( ! ${#FC[@]} )); then
      # /fix: the test phase judges a failure of the run's own
      kr_reason ''
    fi
    if (( ! ship )); then sec_reverted "$fx"; fi
    # any other stop asks about the waiting checks too
    if (( ${#REASONS[@]} )); then kr_reason ''; fi
  else
    # the gate shows the notes of the attempt before the unread report
    live_notes "${PH%% *}" "$src"
    problems_out
  fi
  if (( ${#REASONS[@]} )); then hard_gate "$PH"; shown_log; answer_call "$1"; return 0; fi
  VERDICT=soft
  notes_log "${PH%% *}" "$src"
  FAILS=()
  if [[ $SKILL == feat ]]; then enter 8; else enter 3; fi
}

# --- answers at review gates -------------------------------------------------------------

# review_premerge <token>: the merged list of the answer call's reports;
# NO7E = 1 at a /feat 7 gate made before lens 7e ran (medium, large)
NO7E=0
review_premerge() {
  local f
  RP_PATH=() RP_NEW=() RP_HASH=() RP_BAD=() RP_UR=() RP_TEXT=()
  NO7E=0
  if [[ $SKILL == feat && $1 != 4 ]]; then
    size_col
    if [[ $SC != small ]]; then
      NO7E=1
      key_7e
      for f in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
        report_key "${f##*/}"
        if [[ $RK == "$K7E" ]]; then NO7E=0; fi
      done
    fi
  fi
  for f in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
    RP_PATH+=("$f") RP_NEW+=(1) RP_HASH+=('') RP_BAD+=(0) RP_UR+=('') RP_TEXT+=('')
  done
  if [[ $SKILL:$1 == feat:4 ]]; then merge_design; else merge_code; fi
  RP_PATH=() RP_NEW=() RP_HASH=() RP_BAD=() RP_UR=() RP_TEXT=()
}

# review_answers <token>: the answers checked against the merged list; 1
# after a refusal
review_answers() {
  local k id ids i need=() all=' '
  review_premerge "$1"
  if (( NO7E )) && { [[ $MAIN == picked* ]] || (( ${#FL[@]} )); }; then
    k=${FL[0]-$MAIN}
    refuse "${k%% *} is not valid before lens 7e ran: answer approved, back to or stop"
    return 1
  fi
  for i in ${ORD[@]+"${ORD[@]}"}; do all+="${M_ID[i]} "; done
  # the call's reports must give back the list the gate logged (a gate made
  # before lens 7e ran logged none)
  if (( ! NO7E )); then
    log_ids "$OG_HEAD"
    k=' '
    for id in ${MIDS[@]+"${MIDS[@]}"}; do
      [[ $all == *" $id "* ]] || usage "the answer call's reports do not give back gate ${OG_HEAD%% *}'s findings ($id missing): $SYN"
      k+="$id "
    done
    for i in ${ORD[@]+"${ORD[@]}"}; do
      [[ $k == *" ${M_ID[i]} "* ]] || usage "the answer call's reports do not give back gate ${OG_HEAD%% *}'s findings (${M_ID[i]} not logged): $SYN"
    done
  fi
  RA_P=' ' RA_L=' '
  for (( k = 0; k < ${#A_KIND[@]}; k++ )); do
    case ${A_KIND[k]} in
      'picked '*) ids=${A_KIND[k]#picked } ;;
      'fix '* | 'leave '*) ids=${A_KIND[k]#* } ;;
      *) continue ;;
    esac
    for id in ${ids//,/ }; do
      if [[ $all != *" $id "* ]]; then clean "$id"; refuse "${C:0:20} is not in the merged list"; return 1; fi
      case ${A_KIND[k]} in leave*) RA_L+="$id " ;; *) RA_P+="$id " ;; esac
    done
  done
  case $MAIN in 'back to' | skip | stop) ;; *)
    # a design `user` finding, or a code finding of its own (no leaning, a
    # Security one leaning skip), needs fix or leave; "ok" takes the others'
    for i in ${ORD[@]+"${ORD[@]}"}; do
      if [[ $SKILL:$1 == feat:4 ]]; then
        [[ ${M_REC[i]} == user* ]] || continue
      else
        own_finding "$i" || continue
      fi
      id=${M_ID[i]}
      if [[ $RA_P != *" $id "* && $RA_L != *" $id "* ]]; then need+=("$id"); fi
    done
    # before lens 7e ran no list was printed: the gate after it asks
    if (( ! NO7E && ${#need[@]} )); then comma "${need[@]}"; refuse "$J need an answer"; return 1; fi ;;
  esac
  MIDS=()
  for i in ${ORD[@]+"${ORD[@]}"}; do MIDS+=("${M_ID[i]}"); done
  check_dropped
}

# review_outcome: OC = the outcome sub-line's text, PICKI = the picked
# indices (data-model.md, Merged list, Answers to a review gate)
review_outcome() {
  local i k id w d=' ' rj=() pk=() all=0
  PICKI=()
  case $MAIN in approved | changed) all=1 ;; esac
  for (( k = 0; k < ${#A_DROPPED[@]}; k++ )); do d+="${A_DROPPED[k]} "; done
  for i in ${ORD[@]+"${ORD[@]}"}; do
    id=${M_ID[i]}
    [[ $d != *" $id "* ]] || continue
    if [[ $RA_P == *" $id "* ]] || { (( all )) && [[ ${M_LEAN[i]} == apply && $RA_L != *" $id "* ]]; }; then
      PICKI+=("$i") pk+=("$id")
    elif [[ $RA_L == *" $id "* ]]; then
      w=
      for (( k = 0; k < ${#A_KIND[@]}; k++ )); do
        if [[ ${A_KIND[k]} == "leave $id" ]]; then w=${A_WORDS[k]}; fi
      done
      rj+=("$id (user: \"$w\")")
    elif (( all )) && [[ ${M_LEAN[i]} == skip ]]; then
      rj+=("$id (as recommended)")
    fi
  done
  if (( ${#pk[@]} )); then comma "${pk[@]}"; OC="picked $J"; else OC='none picked'; fi
  if (( ${#rj[@]} )); then comma "${rj[@]}"; OC+="; rejected $J"; fi
  if (( ${#UNTESTED[@]} )); then comma "${UNTESTED[@]}"; OC+="; untested: $J"; fi
}

# --- /feat boundaries ---------------------------------------------------------------------

# reparse <i> <agent> <mode>: the call's report i parsed again; 0 when it parsed
reparse() {
  [[ -s ${RP_PATH[$1]} ]] || return 1
  (( ! RP_BAD[$1] )) || return 1
  parse "${RP_PATH[$1]}" "$2" "${3-}"
  validate "$2" "${3-}"
  (( ! P_BAD ))
}

dec_feat_2() {
  local ok=0 subs=() i
  if reparse 0 specifier; then
    ok=1
    pget Spec; if [[ $V == none ]]; then reason 'no spec'; fi
    pget 'Open markers'; if [[ $V != none ]]; then reason "open markers: $V"; fi
    pget Blocker; if [[ $V != none ]]; then reason blocker; fi
    pget 'Size remark'; if [[ $V != none ]]; then reason 'size remark'; fi
    pget Stories; subs+=("    - Stories: $V")
    pget Requirements; subs+=("    - Requirements: $V")
    pget Assumptions; subs+=("    - Spec assumptions: $V")
    pget 'Unchecked checklist items'; subs+=("    - Unchecked checklist items: $V")
  fi
  # no size reason here: hard adds gates: hard after the table's reasons
  size_gate 2 0 -
  if (( ${#REASONS[@]} )); then
    hard_gate '2 Specify'
  else
    VERDICT=soft
    qlog '- [x] 2 Specify [soft] — spec.md written'
  fi
  if (( ok )); then qlog "${subs[@]}"; fi
  if [[ $VERDICT == soft ]]; then enter 3; fi
  answer_call 2
}

# plan_report_facts: FACTS from the parsed planner report, and the large
# reasons in PR_REASONS
plan_report_facts() {
  local it k=0 nums=() pr=()
  PR_REASONS=()
  pitems Assumptions
  for it in ${IT[@]+"${IT[@]}"}; do
    k=$((k + 1))
    if [[ $it == *' — needs user: yes' ]]; then nums+=("$k"); PR_REASONS+=("assumption $k needs you"); fi
  done
  comma ${nums[@]+"${nums[@]}"}
  FACTS="assumptions needing you: ${J:-none}"
  pget 'Constitution check'
  if [[ $V == pass ]]; then
    FACTS+='; constitution: pass'
  else
    pitems 'Constitution check'
    for it in ${IT[@]+"${IT[@]}"}; do pr+=("${it%%' — '*}"); PR_REASONS+=("constitution: ${it%%' — '*}"); done
    comma ${pr[@]+"${pr[@]}"}
    FACTS+="; constitution: $J"
  fi
  pget Blockers
  if [[ $V == none ]]; then FACTS+='; blockers: none'; else FACTS+='; blockers: yes'; PR_REASONS+=(blocker); fi
  pget 'Size trigger'
  FACTS+="; size trigger: ${V%%' — '*}"
}

# design_ids: DI = the ids gate 4 had applied (auto-applied or picked)
design_ids() {
  local j
  DI=none
  latest '- [x] 4 Design review'
  (( LI >= 0 )) || return 0
  if seg "${LG[LI]#*' — '}" 'auto-applied '; then DI=$SG; fi
  subs_of "$LI"
  for j in ${SUBS[@]+"${SUBS[@]}"}; do
    if [[ ${LG[j]} == '    - outcome: picked '* ]]; then
      DI=${LG[j]#'    - outcome: picked '}
      DI=${DI%%'; '*}
    fi
  done
}

dec_feat_3() {
  local ok=0 r h
  FACTS=
  if reparse 0 planner; then ok=1; plan_report_facts; fi
  if [[ $F_PHASE == '4 '* ]]; then
    design_ids
    if (( ${#REASONS[@]} )); then hard_gate '3 Plan' "$FACTS"; answer_call 3; return 0; fi
    VERDICT=soft
    qlog "- [x] 3 Plan — amended ($DI); $FACTS"
    enter 5
    return 0
  fi
  if owed_amend '3 Plan' '- [x] 3 Plan — amended'; then
    if (( ${#REASONS[@]} )); then hard_gate '3 Plan' "$FACTS"; answer_call 3; return 0; fi
    VERDICT=soft
    qlog "- [x] 3 Plan — amended; $FACTS"
    enter 4
    return 0
  fi
  size_col
  h=0
  if [[ $SC == large ]]; then h=1; fi
  # large when in force, then gates: hard (contracts/gates.md, 3 Plan)
  size_gate 3 "$h" large
  if gate3_stops; then
    if (( ok )); then
      for r in ${PR_REASONS[@]+"${PR_REASONS[@]}"}; do reason "$r"; done
      p2_facts
      if (( ! P2_HAS )); then
        reason 'fact missing: unchecked checklist items'
      elif (( P2_SOFT )) && [[ $P2_UNCHK != none ]]; then
        reason 'checklist item'
      fi
    fi
    hard_gate '3 Plan' "$FACTS"
    answer_call 3
    return 0
  fi
  if (( ${#REASONS[@]} )); then hard_gate '3 Plan' "$FACTS"; answer_call 3; return 0; fi
  VERDICT=soft
  soft_mark
  qlog "- [x] 3 Plan — merged with 4; $FACTS$SM"
  enter 4
}

# story_groups: SG_NAME/SG_IDS = story.sh's groups and their IDs
story_groups() {
  local l
  SG_NAME=() SG_IDS=() ST_TOTAL=
  while IFS= read -r l; do
    if [[ $l =~ ^(setup/foundational|US[0-9]+|polish):\ [0-9]+\ tasks(:\ (.*))?$ ]]; then
      SG_NAME+=("${BASH_REMATCH[1]}") SG_IDS+=("${BASH_REMATCH[3]}")
    elif [[ $l =~ ^total:\ ([0-9]+)\ tasks$ ]]; then
      ST_TOTAL=${BASH_REMATCH[1]}
    fi
  done <<<"$SO"
}

# checklist_answered: 0 when the open checklist items were answered at a gate
checklist_answered() {
  local i
  p2_facts
  (( P2 >= 0 )) || return 1
  if [[ ${LT[P2]} == hard ]]; then answer_of "$P2"; [[ -z $AK ]] || return 0; fi
  for (( i = P2 + 1; i < ${#LG[@]}; i++ )); do
    [[ -n ${LT[i]} ]] || continue
    case "; ${LG[i]#*' — '}; " in
      *'; checklist item; '*) answer_of "$i"; [[ -z $AK ]] || return 0 ;;
    esac
  done
  return 1
}

# story_mismatches <total>: a reason for each story whose task ids differ
# between the tasker's Per story and story.sh's groups (SG_*), and for the
# total
story_mismatches() {
  local it g nm k found want_ids have_ids want names=()
  names=(${SG_NAME[@]+"${SG_NAME[@]}"})
  pitems 'Per story'
  for it in ${IT[@]+"${IT[@]}"}; do
    g=${it%%': '*}
    found=0
    for nm in ${names[@]+"${names[@]}"}; do if [[ $nm == "$g" ]]; then found=1; fi; done
    (( found )) || names+=("$g")
  done
  for g in ${names[@]+"${names[@]}"}; do
    want_ids=
    pitems 'Per story'
    for it in ${IT[@]+"${IT[@]}"}; do if [[ ${it%%': '*} == "$g" ]]; then want_ids=${it#*': '}; fi; done
    have_ids=
    for (( k = 0; k < ${#SG_NAME[@]}; k++ )); do
      if [[ ${SG_NAME[k]} == "$g" ]]; then have_ids=${SG_IDS[k]}; fi
    done
    id_list "$want_ids"; id_ranges; want=$RG
    id_list "$have_ids"; id_ranges
    if [[ $want != "$RG" ]]; then reason "story.sh: $g — tasker: $want — tasks.md: $RG"; fi
  done
  if [[ $ST_TOTAL != "$1" ]]; then reason "story.sh: total — tasker: $1 — tasks.md: $ST_TOTAL"; fi
}

# size_for_tasks <total>: SR = the size rank a task count gives (gates.md 5:
# small up to 30 tasks, medium up to 60, large above)
size_for_tasks() {
  if (( $1 <= 30 )); then SR=1; elif (( $1 <= 60 )); then SR=2; else SR=3; fi
}

# increase_kept <old> <new> <cause>: 0 when an earlier gate held this size
# increase, for that cause (`tasks`, whatever the count, or the plan's
# trigger), and was answered with neither stop nor back to: the size was kept
increase_kept() {
  local i j rest c kept
  for (( i = 0; i < ${#LG[@]}; i++ )); do
    [[ ${LT[i]} == hard ]] || continue
    # each such reason of the gate (the count's and the trigger's)
    rest="; ${LG[i]#*' — '}; " kept=0
    while [[ $rest == *"; size increase: $1 → $2 ("* ]]; do
      rest=${rest#*"; size increase: $1 → $2 ("}
      c=${rest%%')'*}
      if [[ $c =~ ^[0-9]+\ tasks$ ]]; then c=tasks; fi
      if [[ $c == "$3" ]]; then kept=1; fi
    done
    (( kept )) || continue
    kept=0
    subs_of "$i"
    for j in ${SUBS[@]+"${SUBS[@]}"}; do
      case ${LG[j]} in
        '    - answer: stop'* | '    - answer: back to '*) kept=0; break ;;
        '    - answer: '*) kept=1 ;;
      esac
    done
    if (( kept )); then return 0; fi
  done
  return 1
}

# trigger_increase: the plan's size trigger (plan_facts) raises small to
# medium: a reason, unless the size was already kept against it
trigger_increase() {
  size_col
  [[ $SC == small && -n $PF_TRIGGER && $PF_TRIGGER != none ]] || return 0
  increase_kept small medium "$PF_TRIGGER" || reason "size increase: small → medium ($PF_TRIGGER)"
}

# size_from_tasks <total>: the task count and the plan's size trigger against
# Size, which they never change: a count past its band and half as much again
# (over 45 tasks on small, 90 on medium) is a reason for the size the bands
# give, and so is the trigger on small, each until the user keeps the size
size_from_tasks() {
  local m top=0
  size_col
  case $SC in small) top=30 ;; medium) top=60 ;; esac
  if (( top && $1 > top + top / 2 )); then
    size_for_tasks "$1"
    rank_size "$SR"
    increase_kept "$SC" "$RS" tasks || reason "size increase: $SC → $RS ($1 tasks)"
  fi
  plan_facts
  trigger_increase
  for m in ${PF_MISSING[@]+"${PF_MISSING[@]}"}; do
    if [[ $m == 'size trigger' ]]; then reason 'fact missing: size trigger'; fi
  done
}

# num_norm <number>: NN = it without leading zeros or a zero fraction
# (`100.0` and `100` read the same)
num_norm() {
  NN=$1
  if [[ $NN == *.* ]]; then
    while [[ $NN == *0 ]]; do NN=${NN%0}; done
    NN=${NN%.}
  fi
  while [[ $NN == 0?* && $NN != 0.* ]]; do NN=${NN#0}; done
}

# analyze_metrics <file>: AM = the six numbers of analyze's own report (the
# tasker saves it verbatim), read loosely from the lines under its Metrics
# line (`- Total Requirements: 8`, `| Coverage % | 100% |`, …) in the
# digest's order: requirements, tasks, coverage, ambiguities, duplications,
# critical, space-separated and normalized. Returns 1 without the file, 2
# without the Metrics line, 3 when a number is missing
analyze_metrics() {
  local line v k i st=0 nc=0 m=() num='([0-9]+(\.[0-9]+)?)' pct='([0-9]+(\.[0-9]+)?)[[:space:]]*%'
  local head_re='^[#*[:space:]]*metrics[*:[:space:]]*$'
  AM=
  [[ -f $1 && -r $1 ]] || return 1
  shopt -q nocasematch && nc=1
  shopt -s nocasematch
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    if (( ! st )); then
      [[ $line =~ $head_re ]] && st=1
      continue
    fi
    case $line in '#'*) break ;; esac
    k=
    case $line in
      *coverage*) k=2 ;;
      *'total requirements'*) k=0 ;;
      *'total tasks'*) k=1 ;;
      *ambiguit*) k=3 ;;
      *duplicat*) k=4 ;;
      *critical*) k=5 ;;
    esac
    # the block ends at the next heading or a bold paragraph that names none
    if [[ -z $k && $line == '**'* ]]; then break; fi
    [[ -n $k && -z ${m[k]-} ]] || continue
    # the value: a table row's last cell, else what follows the label's colon
    # (the first one: a note after the value may hold more)
    v=$line
    if [[ $v == *'|'*'|'* ]]; then
      v=${v%"${v##*[![:space:]]}"}
      v=${v%|}
      v=${v##*|}
    elif [[ $v == *:* ]]; then
      v=${v#*:}
    fi
    if [[ $k == 2 && $v =~ $pct ]]; then
      m[k]=${BASH_REMATCH[1]}
      continue
    fi
    if [[ $v =~ $num ]]; then m[k]=${BASH_REMATCH[1]}; fi
  done <"$1"
  (( nc )) || shopt -u nocasematch
  (( st )) || return 2
  for i in 0 1 2 3 4 5; do
    [[ -n ${m[i]-} ]] || return 3
    num_norm "${m[i]}"
    AM+="${AM:+ }$NN"
  done
}

# analyze_proof <Analyze metrics>: the reason, if any, why the digest's
# `Analyze: ran` and these metrics are not borne out by reports/5-analyze.md
analyze_proof() {
  local w=() x dm='' rc=0
  read -r -a w <<<"${1//[,%]/ }"
  for x in "${w[0]}" "${w[2]}" "${w[4]}" "${w[6]}" "${w[8]}" "${w[10]}"; do
    num_norm "$x"
    dm+="${dm:+ }$NN"
  done
  analyze_metrics "$SFDIR/reports/5-analyze.md" || rc=$?
  case $rc in
    0) [[ $AM == "$dm" ]] || reason 'analyze metrics differ from 5-analyze.md' ;;
    1) reason 'analyze not run (no analyze report)' ;;
    2) reason 'analyze not run (no Metrics block in 5-analyze.md)' ;;
    *) reason 'analyze not run (5-analyze.md lacks one of the six metrics)' ;;
  esac
}

dec_feat_5() {
  local ok=0 n=0 it total tasks h
  if reparse 0 tasker; then
    ok=1
    pitems 'Open findings'
    for it in ${IT[@]+"${IT[@]}"}; do
      case $it in CRITICAL* | HIGH*) n=$((n + 1)) ;; esac
    done
    if (( n )); then reason "$n CRITICAL/HIGH findings"; fi
    if pget Analyze; then
      if [[ $V != ran ]]; then
        reason 'analyze not run'
      # ran is proven only by analyze's own metrics (#97)
      elif ! pget 'Analyze metrics' || [[ $V == none ]]; then
        reason 'analyze not run (ran without its metrics)'
      else
        # and they must be analyze's own, saved in reports/5-analyze.md (#102)
        analyze_proof "$V"
      fi
    else
      reason 'analyze: not said'
    fi
    pget Tasks; tasks=$V
    pget 'Total tasks'; total=$V
    story "$tasks"
    if (( SRC != 0 )); then
      reason "story.sh: ${SO%%$'\n'*}"
    else
      story_groups
      story_mismatches "$total"
      total=$ST_TOTAL
    fi
    pget 'Unchecked checklist items'
    if [[ $V == open:* ]] && ! checklist_answered; then reason 'unanswered checklist items'; fi
    size_from_tasks "$total"
    p2_facts
    (( P2_HAS )) || reason 'fact missing: unchecked checklist items'
  fi
  size_col
  h=0
  if [[ $SC == large ]]; then h=1; fi
  size_gate 5 "$h" large
  if (( ${#REASONS[@]} )); then
    hard_gate '5 Tasks'
  else
    VERDICT=soft
    soft_mark
    qlog "- [x] 5 Tasks [soft] — $total tasks; story.sh: match; analyze ran$SM"
    enter 6
  fi
  answer_call 5
}

# story_retry_used <US<n>>: 0 when the story's retry line follows its latest answer
story_retry_used() {
  local i s
  p6_start
  s=$S6
  for (( i = S6; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]} == "- [x] 6 Implement — $1: "* ]]; then
      answer_of "$i"
      if [[ -n $AK ]]; then s=$i; fi
    fi
  done
  for (( i = s; i < ${#LG[@]}; i++ )); do
    if [[ ${LG[i]} == "- [x] 6 $1 — checks failed (retry 1 of 1): "* ]]; then return 0; fi
  done
  return 1
}

dec_feat_6() {
  local f u nv=0 k=0 n=0 nxt=last x done_all=1 checks=pass h retry_fails=
  f=${RP_PATH[0]##*/}
  report_key "$f"
  u=${RK#6-}
  if reparse 0 implementer story; then
    log_who "6 $u" ''
    nv=$NV_SEEN
    if (( nv )); then k=${#IT[@]}; fi
    kr_read
    kr_decide
    pget 'Tasks done'
    id_list "$V"
    n=${#IDS[@]}
    if (( ${#FC[@]} )); then checks=fail; elif (( ${#KB[@]} )); then checks='pass but known red'; fi
    out 17 "tasks: $n done, $k not verified; checks $checks"
    # a blocker is the user's to decide: hard, never a retry first; with TDD
    # on, a failed guard is the one reason for all the blockers
    problems_read 6 "$u"
    problems_out
    if (( ${#DP_B[@]} )); then
      if [[ -n $F_TDD ]] && (( DP_GF )); then reason "$u: guard failed"; else reason "$u: design problem"; fi
    fi
    if (( ! nv )); then
      reason "$u: Not verified line missing"
    elif (( ${#FC[@]} )); then
      comma "${FC[@]}"
      if story_retry_used "$u"; then
        reason "$u: checks fail after retry: $J"
        own_reason "$u: "
      elif (( ${#DP_B[@]} )); then
        reason "$u: checks fail: $J"
        own_reason "$u: "
      else
        # the retry line is queued further down: the notes entry goes before it
        retry_fails=$J
      fi
    else
      kr_reason "$u: "
      size_col
      h=0
      if [[ $SC == large ]]; then h=1; fi
      size_gate 6 "$h" "$u: large" '' "$u: gates: hard"
    fi
    # a retry keeps the notes: the boundary after it stops on them
    if [[ -z $retry_fails ]] && (( ${#DP_L[@]} )); then
      reason_cell design-note 6
      if [[ $RCL == hard ]]; then reason "$u: design-note: hard"; fi
    fi
    # any other stop asks about the waiting checks too
    if (( ${#REASONS[@]} )); then kr_reason "$u: "; fi
  else
    # the gate shows the notes of the attempt before the unread report
    live_notes 6 "$u"
    problems_out
  fi
  if stories; then
    for x in ${STORIES[@]+"${STORIES[@]}"}; do
      story_state "$x"
      if (( ! ST_DONE )) && [[ $x != "$u" ]] && [[ $nxt == last ]]; then nxt="next $x"; fi
      if (( ! ST_DONE )) && [[ $x != "$u" ]]; then done_all=0; fi
    done
    comma ${STORIES[@]+"${STORIES[@]}"}
    out 18 "stories: $J; $nxt"
  else
    reason "story.sh: $STORY_ERR"
    kr_reason "$u: "
  fi
  if (( ! ${#REASONS[@]} )); then notes_log 6 "$u"; fi
  if [[ -n $retry_fails ]]; then
    qlog "- [x] 6 $u [soft] — checks failed (retry 1 of 1): $retry_fails"
    # a story.sh failure below is a gate: it asks at once
    if (( ! ${#REASONS[@]} )); then ask_log; fi
  fi
  if (( ${#REASONS[@]} )); then
    hard_gate '6 Implement'
    shown_log
    answer_call 6
    return 0
  fi
  VERDICT=soft
  if [[ -n $retry_fails ]]; then kr_lines; own_lines; next_story; answer_call 6; return 0; fi
  if (( done_all )); then
    nv_story_count
    soft_mark
    qlog "- [x] 6 Implement [soft] — tasks done: ${ST_TOTAL:-$n} ($NVC not verified); checks $checks$SM"
    enter 7
    answer_call 6
    return 0
  fi
  next_story
}

# nv_story_count: NVC = the not-verified items of every story's latest list;
# ST_TOTAL = story.sh's total
nv_story_count() {
  local i h whos=() w seen
  NVC=0
  p6_start
  for (( i = ${#LG[@]} - 1; i >= S6; i-- )); do
    [[ ${LG[i]} == '- [x] 6 US'*' — not verified:'* ]] || continue
    head_of "$i"
    h=$HD seen=0
    for w in ${whos[@]+"${whos[@]}"}; do if [[ $w == "$h" ]]; then seen=1; fi; done
    (( ! seen )) || continue
    whos+=("$h")
    who_items "$i"
    NVC=$((NVC + ${#NV[@]}))
  done
  story "$SFDIR/tasks.md"
  ST_TOTAL=
  if (( SRC == 0 )); then story_groups; fi
}

# the ship gate's reason when the secret scan stopped on files alone: the one
# ship block that takes changed (a held ship takes it too)
SCAN_GATE='ship blocked: secret scan on a file'

# scan_hits <command>: HITS = the hits (`<file>:<line>: <rule>`) of ship.sh's
# `! secret scan: <file>:<line> matches <rule>[; …]` line; 1 for any other
# line (a commit, the PR body, the history, a scan that could not run)
scan_hits() {
  local rest=${1#'! secret scan: '} piece='' re='^(.+:[0-9]+) matches ([a-z-]+)$'
  HITS=()
  [[ $1 == '! secret scan: '* ]] || return 1
  while [[ -n $rest ]]; do
    piece+=${rest%%'; '*}
    if [[ $rest == *'; '* ]]; then rest=${rest#*'; '}; else rest=; fi
    if [[ $piece =~ $re ]]; then
      HITS+=("${BASH_REMATCH[1]}: ${BASH_REMATCH[2]}")
      piece=
    else
      # a file name may hold the separator: the piece goes on
      piece+='; '
    fi
  done
  [[ -z $piece ]] && (( ${#HITS[@]} ))
}

# dec_ship: /feat 8 and /fix 5. A held ship (a check of the shipper's fails, and
# nothing was pushed) has a `    - held` sub-line, which makes `changed` valid
dec_ship() {
  local cmd w ok=0 num held=0
  HITS=()
  ship_phase
  if reparse 0 shipper; then
    pget PR
    case $V in
      http*)
        VERDICT=soft
        out 19 "pr: $V"
        num=${V%/}
        num=${num##*/}
        num=${num%%[!0-9]*}
        qset 'Current phase' "done (PR #$num)"
        out 24 "done: PR #$num"
        return 0 ;;
      conflict)
        # nothing pushed: the move, then the ship again with both reports
        VERDICT=soft
        move_md
        rebase_spawn move "$SHIP" "${RP_PATH[0]}" "sum=${RP_PATH[0]##*/}:${RP_HASH[0]}"
        return 0 ;;
      blocked)
        pget 'Command for the user'
        cmd=$V
        for w in "$F_WT" "$TOP"; do
          [[ $w != none && -n $w ]] || continue
          if [[ $cmd == "! cd $w && "* || $cmd == "! cd '$w' && "* ]]; then ok=1; fi
        done
        out 20 "command: $cmd"
        if (( ok )); then
          VERDICT='stop: ship blocked on a command for you'
          out 24 'done: stopped (ship blocked on a command for you)'
          return 0
        fi
        if scan_hits "$cmd"; then
          reason "$SCAN_GATE"
        else
          # a line only partly parsed leaves HITS: no blocked: sub-lines then
          HITS=()
          reason 'ship blocked'
        fi ;;
      held)
        held=1
        kr_read
        kr_decide
        if (( ${#FC[@]} )); then
          comma "${FC[@]}"
          reason "checks fail: $J"
          own_reason ''
        fi
        kr_reason ''
        if (( ! ${#REASONS[@]} )); then reason 'ship held: checks could not be matched'; fi ;;
    esac
  fi
  hard_gate "$SHIP Ship"
  if (( held )); then qlog '    - held'; fi
  for w in ${HITS[@]+"${HITS[@]}"}; do qlog "    - blocked: $w"; done
  qset 'Current phase' "$SHIP Ship"
  answer_call "$SHIP"
}

# --- /fix boundaries ---------------------------------------------------------------------

# fix_args_lines: the approved:, question: and security: arguments as Log
# lines, the assumptions an answered gate kept (AA_ASM) before the answers; at a
# security bug's gate their counts only, the texts in the private file
AA_ASM=()
fix_args_lines() {
  local a
  for a in ${A_APPROVED[@]+"${A_APPROVED[@]}"}; do qlog "- [x] 1 Assess — approved: $a"; done
  if (( ANS_HIDE )); then
    private_write
    qlog "- [x] 1 Assess — assumptions: ${#AA_ASM[@]}, answers: ${#A_QUESTION[@]} $HID_TEXT"
  else
    for a in ${AA_ASM[@]+"${AA_ASM[@]}"}; do qlog "- [x] 1 Assess — assumption: $a"; done
    for a in ${A_QUESTION[@]+"${A_QUESTION[@]}"}; do qlog "- [x] 1 Assess — answer: $a"; done
  fi
  if [[ -n $A_SECURITY ]]; then qlog "- [x] 1 Assess — security: $A_SECURITY (user: \"$A_SECWORDS\")"; fi
}

# assess_pass_text <size>: PASS = the pass text of the parsed assessment
assess_pass_text() {
  local v c r n
  pget Verdict; v=$V
  pget Confidence; c=$V
  pget Reproduction; r=$V
  pget Remediations; n=$V
  pget 'Risk area'
  PASS="gate: $v, $c confidence, $r, $n remediation(s); size $1; risk area $V"
  pget 'Performance bug'
  PASS+="; performance bug $V"
}

# assess_read: what the parsed assessment asks and decided (data-model.md of
# assess-reasons), an identical item once:
#   AS_Q, AS_QT, AS_QR  each open question, its question part and the answer it
#                       recommends ("" for none); AS_NOREC = those with none
#   AS_A                the assumptions
#   AS_N                the remediations: 0, 1 or 2 (several); AS_REM, AS_ALT
#   AS_CHG              the public behaviour change ("" for none)
#   AS_SIZE             the proposed size
#   AS_E                the entries to record: `<kind>: <text>`
AS_Q=() AS_QT=() AS_QR=() AS_A=() AS_E=()
AS_NOREC=0 AS_N=0 AS_REM='' AS_ALT='' AS_CHG='' AS_SIZE=''
assess_read() {
  local it q r i sep=' — recommended: '
  AS_Q=() AS_QT=() AS_QR=() AS_A=() AS_E=()
  AS_NOREC=0 AS_CHG=''
  pitems 'Open questions'
  for it in ${IT[@]+"${IT[@]}"}; do
    clean "$it"
    it=$C
    if inlist "$it" ${AS_Q[@]+"${AS_Q[@]}"}; then continue; fi
    q=$it r=
    if [[ $it == *"$sep"* ]]; then
      q=${it%"$sep"*} r=${it##*"$sep"}
      if [[ -z ${r//[[:space:]]/} || $r =~ $NONE_RE ]]; then r=; fi
    fi
    AS_Q+=("$it") AS_QT+=("$q") AS_QR+=("$r")
    if [[ -z $r ]]; then AS_NOREC=$((AS_NOREC + 1)); fi
  done
  pitems Assumptions
  for it in ${IT[@]+"${IT[@]}"}; do
    clean "$it"
    inlist "$C" ${AS_A[@]+"${AS_A[@]}"} || AS_A+=("$C")
  done
  pget Remediations
  if [[ $V =~ ^0+$ ]]; then AS_N=0; elif [[ $V =~ ^0*1$ ]]; then AS_N=1; else AS_N=2; fi
  pget 'Preferred remediation'; AS_REM=$V
  pget Alternatives || true; AS_ALT=$V
  pget 'Public behaviour change'
  if [[ $V != no ]]; then AS_CHG=${V#'yes ('}; AS_CHG=${AS_CHG%')'}; fi
  pget 'Proposed size'; AS_SIZE=${V%%' — '*}
  for it in ${AS_A[@]+"${AS_A[@]}"}; do AS_E+=("assumption: $it"); done
  for (( i = 0; i < ${#AS_Q[@]}; i++ )); do
    [[ -n ${AS_QR[i]} ]] || continue
    AS_E+=("question: ${AS_QT[i]} → ${AS_QR[i]} — why: the assessor's recommendation")
  done
  if (( AS_N > 1 )) && [[ $AS_REM != none ]]; then AS_E+=("remediation: $AS_REM"); fi
  if [[ -n $AS_CHG ]]; then AS_E+=("behaviour change: $AS_CHG"); fi
}

# assess_out <hard|soft>: the lines a gate shows, or what was decided when the
# run goes on (contracts/gates.md of assess-reasons, Output lines)
assess_out() {
  local it
  for it in ${AS_Q[@]+"${AS_Q[@]}"}; do out 17 "question: $it"; done
  if [[ $1 == hard ]] || (( AS_N > 1 )); then
    out 17 "remediation: $AS_REM"
    if [[ -n $AS_ALT && $AS_ALT != none ]]; then out 17 "alternatives: $AS_ALT"; fi
  fi
  if [[ -n $AS_CHG ]]; then out 17 "behaviour change: $AS_CHG"; fi
  if (( ${#AS_A[@]} )); then
    out 17 "assumptions: ${#AS_A[@]}"
    for it in "${AS_A[@]}"; do out 17 "assumption: $it"; done
  fi
}

dec_fix_1() {
  local v parsed=0
  if reparse 0 assess; then
    parsed=1 AS_SEC=0
    # security_bug's test, on the report: the Log has no pass text yet
    if ! pget 'Risk area' || [[ ,${V// /}, == *,security,* ]]; then REDACT=1 AS_SEC=1; fi
    pget Assessment
    if [[ $V == 'none ('*')' ]]; then v=${V#none (}; fix_stop 'done (invalid)' "${v%)}"; return 0; fi
    pget Verdict
    if [[ $V == invalid ]]; then fix_stop 'done (invalid)' invalid; return 0; fi
    pget 'Is a bug'
    case $V in
      'no — refactor' | 'no — backport') fix_stop 'done (not a bug)' "out of scope (${V#no — })"; return 0 ;;
      no*) fix_stop 'done (not a bug)' "$V"; return 0 ;;
    esac
    assess_read
    assess_reasons
  fi
  if (( ${#REASONS[@]} )); then
    hard_gate '1 Assess'
    if (( parsed )); then
      assess_out hard
      DP_L=(${AS_E[@]+"${AS_E[@]}"})
      shown_log
    fi
    answer_call 1
    return 0
  fi
  assess_out soft
  pget Title
  qset Size "$AS_SIZE"
  qset title "$V"
  assess_pass_text "$AS_SIZE"
  if (( ${#AS_A[@]} )); then PASS+="; assumptions: ${#AS_A[@]}"; fi
  VERDICT=soft
  soft_mark
  DP_NEW=(${AS_E[@]+"${AS_E[@]}"})
  notes_log 1 assessment
  qlog "- [x] 1 Assess [soft] — $PASS$SM"
  fix_args_lines
  enter 2
  answer_call 1
}

# aa_add <answer>: one more answer in AA_ANS, an identical one once
aa_add() { inlist "$1" ${AA_ANS[@]+"${AA_ANS[@]}"} || AA_ANS+=("$1"); }

# assess_answers: approved at /fix 1. Each question: argument is matched to the
# assumptions and questions shown, by the longest of their texts that starts it
# before an arrow (data-model.md of assess-reasons, Matching): it replaces the
# assumption, answers the question, or is a plain answer. A question left
# unanswered takes its recommendation. Sets AA_ASM, the assumptions kept, and
# A_QUESTION, every answer; 1 after a refusal, nothing logged
assess_answers() {
  local q i it best rest ans ch=() nowhy=() drop=() done_q=() rem=0
  (( ${#RP_PATH[@]} )) || usage "the answer call of 1 Assess takes its report: $SYN"
  if ! reparse 0 assess; then
    refuse "the assessment does not parse (${RP_UR[0]}): answer back to 1 or stop"
    return 1
  fi
  assess_read
  AA_ASM=() AA_ANS=()
  for (( i = 0; i < ${#AS_A[@]}; i++ )); do
    # its choice, and the item without its why
    ch[i]=${AS_A[i]%%' → '*}
    rest=${AS_A[i]#*' → '}
    nowhy[i]="${ch[i]} → ${rest%%' — why: '*}"
  done
  for q in ${A_QUESTION[@]+"${A_QUESTION[@]}"}; do
    clean "$q"
    q=$C best=
    if [[ $q == 'remediation → '* ]]; then rem=1; fi
    for it in ${AS_A[@]+"${AS_A[@]}"} ${ch[@]+"${ch[@]}"} ${nowhy[@]+"${nowhy[@]}"} \
      ${AS_Q[@]+"${AS_Q[@]}"} ${AS_QT[@]+"${AS_QT[@]}"}; do
      if [[ $q == "$it → "* ]] && (( ${#it} > ${#best} )); then best=$it; fi
    done
    if [[ -z $best ]]; then aa_add "$q"; continue; fi
    ans=${q#"$best → "}
    for (( i = 0; i < ${#AS_A[@]}; i++ )); do
      if inlist "$best" "${AS_A[i]}" "${ch[i]}" "${nowhy[i]}"; then drop[i]=1; aa_add "${ch[i]} → $ans"; fi
    done
    for (( i = 0; i < ${#AS_Q[@]}; i++ )); do
      if inlist "$best" "${AS_Q[i]}" "${AS_QT[i]}"; then done_q[i]=1; aa_add "${AS_QT[i]} → $ans"; fi
    done
  done
  for (( i = 0; i < ${#AS_Q[@]}; i++ )); do
    [[ -z ${done_q[i]-} ]] || continue
    if [[ -z ${AS_QR[i]} ]]; then
      refuse "question $((i + 1)) has no recommended answer: answer it (question: ${AS_QT[i]} → <answer>)"
      return 1
    fi
    aa_add "${AS_QT[i]} → ${AS_QR[i]} (as recommended)"
  done
  if (( AS_N > 0 && ! rem )) && [[ $AS_REM == none ]]; then
    refuse 'no remediation is recommended: name one (question: remediation → <which>)'
    return 1
  fi
  for (( i = 0; i < ${#AS_A[@]}; i++ )); do
    if [[ -z ${drop[i]-} ]]; then AA_ASM+=("${AS_A[i]}"); fi
  done
  A_QUESTION=(${AA_ANS[@]+"${AA_ANS[@]}"})
}

# fix_stop <Current phase> <reason>: /fix 1's stop rows
fix_stop() {
  local r=$2
  VERDICT="stop: $r"
  qlog "- [x] 1 Assess — stopped: $r"
  qset 'Current phase' "$1"
  out 24 "done: stopped ($r)"
}

# has_tracker_key <file>: the file has a top-level tracker: key (a line
# `tracker:` then a space, a `#` or the end, CR stripped): board tracking on.
# A copy of preflight.sh's has_tracker_key (it can't be sourced).
has_tracker_key() {
  local line re='^tracker:( |#|$)'
  [[ -f $1 ]] || return 1
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%$'\r'}
    [[ $line =~ $re ]] && return 0
  done <"$1"
  return 1
}

# key_reason <n> <size> <key> [<reason when the default stops>]: what gate n's
# cell of a key does with a match: soft nothing, auto the reason if there is
# one, hard that reason and `<key>: hard`. It never sets SOFTENED: only a size
# cell marks the soft line
key_reason() {
  reason_cell "$3" "$1" "$2"
  [[ $RCL != soft ]] || return 0
  if [[ -n ${4-} ]]; then reason "$4"; fi
  if [[ $RCL == hard ]]; then reason "$3: hard"; fi
}

# assess_key <key> [<reason when the default stops>]: key_reason at the
# assessment, for the proposed size
assess_key() { key_reason 1 "$AS_SIZE" "$@"; }

# assess_reasons: the reasons of the assessment assess_read read
# (contracts/gates.md of assess-reasons, Reasons). A plain reason call reads no
# cell: nothing in Gates: lifts it
assess_reasons() {
  local v
  pget Sections; if [[ $V == error:* ]]; then reason "sections: ${V#error: }"; fi
  pget Slug; if [[ $V == mismatch* ]]; then v=${V#mismatch (}; reason "slug mismatch: ${v%)}"; fi
  report_author
  case $RA in
    OWNER | MEMBER | COLLABORATOR | user) ;;
    '') reason 'fact missing: report author' ;;
    *) reason "report author $RA" ;;
  esac
  pget Reproduction; if [[ $V == 'needs approval' ]]; then reason 'needs approval'; fi
  pget 'Risk area'; v=$V
  if [[ ,${v// /}, == *,security,* ]]; then reason 'security risk area'; fi
  # TDD on: a security bug's reproduction test must never ship (a reason,
  # not a reformat: the file stays in the bug dir until a re-assess, or the
  # phase 2 implementer, deletes it)
  if [[ -n $F_TDD && ,${v// /}, == *,security,* ]] && pget 'Repro test' && [[ $V != 'none — '* ]]; then
    reason 'repro test on a security bug'
  fi
  if [[ $F_ISSUE == none && ,${v// /}, != *,security,* ]] && has_tracker_key "$TOP/.logistics.yml"; then reason 'issue to create'; fi
  pget Verdict; if [[ $V == 'likely valid, needs reproduction' ]]; then reason 'needs reproduction'; fi
  if (( ${#AS_Q[@]} )); then assess_key question "open questions: ${#AS_Q[@]}"; fi
  if (( AS_NOREC )); then reason "open questions with no recommended answer: $AS_NOREC"; fi
  pget 'Several bugs'; if [[ $V != no ]]; then reason 'several bugs'; fi
  # the size cell is the proposed size's; medium stops only when it is hard
  case $AS_SIZE in
    large) size_gate 1 1 'proposed size large' large ;;
    *)
      gate_cfg 1 "$AS_SIZE"
      if [[ $AS_SIZE == medium && $GC == hard ]]; then reason 'proposed size medium'; fi
      size_gate 1 0 - "$AS_SIZE" ;;
  esac
  pget Confidence; if [[ $V != high ]]; then reason "confidence $V"; fi
  pget Reproduction; if [[ $V != reproduced && $V != 'needs approval' ]]; then reason "$V"; fi
  if (( AS_N == 0 )); then
    reason 'remediations: 0'
  elif [[ $AS_REM == none ]]; then
    reason 'no remediation recommended'
  elif (( AS_N > 1 )); then
    assess_key remediations
  fi
  if [[ -n $AS_CHG ]]; then assess_key behaviour-change 'public behaviour change'; fi
  if (( ${#AS_A[@]} )); then assess_key assumptions; fi
}

# dec_fix_2: only a `scope:` deviation raises the size; `detail:` ones are
# counted in the soft line; a check broken on main is a reason until the user
# accepted it (kr_reason)
dec_fix_2() {
  local v pre='' ns=0 nd=0 dv='no deviations' ck='checks pass'
  st retry-used "$SF"
  if [[ $ST == yes ]]; then pre='retry: '; fi
  if reparse 0 implementer bug; then
    log_who '2 implementer' ''
    kr_read
    kr_decide
    pget 'Slug (bug mode)'; if [[ $V == mismatch* ]]; then v=${V#mismatch (}; reason "slug mismatch: ${v%)}"; fi
    pitems 'Deviations (bug mode)'
    for v in ${IT[@]+"${IT[@]}"}; do
      if [[ $v == scope:* ]]; then ns=$((ns + 1)); else nd=$((nd + 1)); fi
    done
    if (( ns )); then
      size_rank "$F_SIZE"
      if (( SR >= 3 )); then reason deviations; else rank_size $((SR + 1)); reason "size increase: $F_SIZE → $RS (deviations)"; fi
    fi
    for v in ${FC[@]+"${FC[@]}"}; do reason "check fails: $v"; done
    own_reason ''
    kr_reason ''
    if (( ${#KB[@]} )); then ck='checks pass but known red'; fi
    pget 'Status (bug mode)'; if [[ $V != applied ]]; then reason "status $V"; fi
    (( NV_SEEN )) || reason 'Not verified line missing'
  fi
  # no size reason here: hard adds gates: hard after the table's reasons
  size_gate 2 0 -
  if (( ${#REASONS[@]} )); then hard_gate '2 Fix'; answer_call 2; return 0; fi
  VERDICT=soft
  if (( nd == 1 )); then dv='1 deviation (detail)'; elif (( nd )); then dv="$nd deviations (detail)"; fi
  qlog "- [x] 2 Fix [soft] — ${pre}applied; $dv; $ck"
  enter 3
  answer_call 2
}

# /fix 3's flag (research R10): dec_fix_3 sets it, an answer leaves it 0
TR_GATES=0

# tr_hard: the reason gates: hard on a hard 3 Test gate when TR_GATES is 1
tr_hard() { if (( TR_GATES )); then reason 'gates: hard'; fi; }

# gaps_read: the parsed test report's gaps, control characters as spaces, the
# symptom one first, an identical one once: G_L = their lines, G_P = the key of
# each (`gap accepted` when the user already chose to ship with it, else `gap`),
# G_N = how many per kind (GAP_KINDS' order), G_COUNT = `<n> <kind>, …`, G_W =
# the new ones per kind: only those are judged
G_L=() G_P=() G_N=(0 0 0) G_W=(0 0 0) G_COUNT=''
gaps_read() {
  local it k p first=() others=()
  G_L=() G_P=() G_N=(0 0 0) G_W=(0 0 0) G_COUNT=''
  accepted_gaps
  pitems 'Missing for verified'
  for it in ${IT[@]+"${IT[@]}"}; do
    clean "$it"
    if inlist "$C" ${first[@]+"${first[@]}"} ${others[@]+"${others[@]}"}; then continue; fi
    gap_split "$C" || continue
    if gap_symptom; then first+=("$C"); else others+=("$C"); fi
  done
  G_L=(${first[@]+"${first[@]}"} ${others[@]+"${others[@]}"})
  for it in ${G_L[@]+"${G_L[@]}"}; do
    gap_split "$it"
    p=gap
    if inlist "$GK: $GX" ${AG[@]+"${AG[@]}"}; then p='gap accepted'; fi
    G_P+=("$p")
    for (( k = 0; k < 3; k++ )); do
      [[ $GK == "${GAP_KINDS[k]}" ]] || continue
      G_N[k]=$((G_N[k] + 1))
      if [[ $p == gap ]]; then G_W[k]=$((G_W[k] + 1)); fi
    done
  done
  for (( k = 0; k < 3; k++ )); do
    if (( G_N[k] )); then G_COUNT+="${G_COUNT:+, }${G_N[k]} ${GAP_KINDS[k]}"; fi
  done
}

# gaps_log: the gaps as sub-lines of the `3 Test` line just logged; on a
# security bug one line, their counts and the given items they come from
gaps_log() {
  local i nums=()
  (( ${#G_L[@]} )) || return 0
  if security_bug; then
    for i in "${G_L[@]}"; do
      gap_split "$i"
      if [[ -n $GI ]] && ! inlist "$GI" ${nums[@]+"${nums[@]}"}; then nums+=("$GI"); fi
    done
    J=none
    if (( ${#nums[@]} )); then comma "${nums[@]}"; fi
    qlog "    - gaps: $G_COUNT; items $J $HID_TEXT"
    return 0
  fi
  for (( i = 0; i < ${#G_L[@]}; i++ )); do qlog "    - ${G_P[i]}: ${G_L[i]}"; done
}

# gaps_out <hard|soft>: their count, and at a hard gate each of them
gaps_out() {
  local i
  (( ${#G_L[@]} )) || return 0
  out 17 "gaps: ${#G_L[@]} ($G_COUNT)"
  [[ $1 == hard ]] || return 0
  for (( i = 0; i < ${#G_L[@]}; i++ )); do out 17 "${G_P[i]}: ${G_L[i]}"; done
}

# test_hard: the hard `3 Test` gate of the reasons so far, with its gaps
test_hard() { hard_gate '3 Test'; gaps_log; gaps_out hard; }

# test_soft <text>: the soft `3 Test` line, with its gaps
test_soft() {
  VERDICT=soft
  qlog "- [x] 3 Test [soft] — $1"
  gaps_log
  gaps_out soft
}

# known_item <item>: 0 when a failed item names (`known red: <command>`) a
# failing check of the same report that kr_judge found broken on main and
# nothing else (KB): the record decides, never the tester's word
ITEM_KNOWN_RE='^[1-9][0-9]*\. .+ → fail \(known red: (.+)\)$'
known_item() {
  local i c
  [[ $1 =~ $ITEM_KNOWN_RE ]] || return 1
  c=${BASH_REMATCH[1]//\`/}
  for (( i = 0; i < ${#CK_I[@]}; i++ )); do
    check_item "${CK_I[i]}"
    if [[ $CI_RES == fail && ${CI_CMD//\`/} == "$c" ]] && inlist "${CK_C[i]}" ${KB[@]+"${KB[@]}"}; then return 0; fi
  done
  return 1
}

# failed_checks: FK = the parsed test report's failed checks, by number only
# (`item 2`, `items 2, 3`, `reproduction`), "" when none: a given item `→ fail`,
# unless it names a check broken on main and nothing else (known_item), or the
# reproduction `fail`
ITEM_FAIL_RE='^([1-9][0-9]*)\. .+ → fail( \(.*\))?$'
failed_checks() {
  local it n nums=()
  FK=
  pitems 'Not verified items'
  for it in ${IT[@]+"${IT[@]}"}; do
    [[ $it =~ $ITEM_FAIL_RE ]] || continue
    n=${BASH_REMATCH[1]}
    if known_item "$it"; then continue; fi
    inlist "$n" ${nums[@]+"${nums[@]}"} || nums+=("$n")
  done
  if (( ${#nums[@]} )); then
    comma "${nums[@]}"
    FK="item $J"
    if (( ${#nums[@]} > 1 )); then FK="items $J"; fi
  fi
  pget 'Reproduction (post-fix)'
  if [[ $V == fail || $V == 'fail '* ]]; then FK+="${FK:+, }reproduction"; fi
}

# test_rows <cycle> <retry-used>: the parsed test report's verdict rows (its
# gaps read, gaps_read); with TR_GATES 1 (dec_fix_3, fix.3 hard: research R10
# of configurable-gates) a soft verified or failed row is the hard gate `gates:
# hard; verdict: <v>`, any other ends with gates: hard; an answer re-runs them
# with TR_GATES 0
test_rows() {
  local v next=4
  if [[ $1 == 'after review fixes' ]]; then next=5; fi
  pget Verdict
  case $V in
    verified | partial)
      v=$V
      failed_checks
      if [[ -n $FK ]]; then reason "failed check: $FK; verdict: $v"; fi
      if [[ $v == partial ]]; then
        v="partial: ${#G_L[@]} gap"
        if (( ${#G_L[@]} > 1 )); then v+=s; fi
        v+=" ($G_COUNT)"
        # a gap already accepted is not judged; no key reaches a regression
        if (( G_W[2] )); then reason "regression: ${G_W[2]}"; fi
        size_col
        if (( G_W[1] )); then key_reason 3 "$SC" needs-approval "needs approval: ${G_W[1]}"; fi
        if (( G_W[0] )); then key_reason 3 "$SC" cant-run-here; fi
        if [[ -z $FK ]] && (( ${#REASONS[@]} + TR_GATES )); then REASONS=("$v" ${REASONS[@]+"${REASONS[@]}"}); fi
      fi
      if (( ${#REASONS[@]} )); then
        tr_hard
      # a verified only: a partial or a failed check has its reason by now
      elif (( TR_GATES )); then
        reason 'gates: hard; verdict: verified'
      fi
      if (( ${#REASONS[@]} )); then test_hard; return 0; fi
      test_soft "$v"
      enter "$next" ;;
    failed)
      pget 'Still failing'
      v=$V
      if [[ $1 == first && $2 == no ]]; then
        if (( TR_GATES )); then
          own_reason ''
          kr_reason ''
          reason 'gates: hard; verdict: failed'
          test_hard
        else
          test_soft "failed (retry 1 of 1): $v; retry fix"
          ask_log
          kr_lines
          own_lines
          pget 'Test report'
          TEST_REPORT=$V
          enter 2
        fi
      else
        reason "failed: $v"
        own_reason ''
        kr_reason ''
        tr_hard
        test_hard
      fi ;;
  esac
}

# unaccounted: UA = the checks of the given not-verified items (test_lists)
# whose number the test report answers on no line, whatever its words
unaccounted() {
  local i c it hit
  UA=()
  not_verified_lists
  pitems 'Not verified items'
  for (( i = 0; i < ${#NVL[@]}; i++ )); do
    hit=0
    for it in ${IT[@]+"${IT[@]}"}; do
      if [[ $it == "$((i + 1)). "* ]]; then hit=1; fi
    done
    (( ! hit )) || continue
    c=${NVL[i]#*' → '}
    UA+=("${c%' → '*}")
  done
}

dec_fix_3() {
  local cyc ru v i say_verdict=0
  st cycle "$SF"; cyc=$ST
  st retry-used "$SF"; ru=$ST
  size_col
  gate_cfg 3 "$SC"
  if [[ $GC == hard ]]; then TR_GATES=1; fi
  if reparse 0 test; then
    gaps_read
    pget Sections; if [[ $V == error:* ]]; then reason "sections: ${V#error: }"; fi
    pget Slug; if [[ $V == mismatch* ]]; then v=${V#mismatch (}; reason "slug mismatch: ${v%)}"; fi
    if (( ! ${#REASONS[@]} )); then
      back_cut
      for (( i = ${#LG[@]} - 1; i >= R0; i-- )); do
        # a gate line of the same head (a design problem) is no who-line
        [[ -z ${LT[i]} ]] || continue
        case ${LG[i]} in
          '- [x] 4 implementer — Not verified line missing'*) reason 'review fixes report lacked Not verified line'; break ;;
          '- [x] 5 implementer — Not verified line missing'*) reason 'ship fixes report lacked Not verified line'; break ;;
          '- [x] 4 implementer — '* | '- [x] 5 implementer — '*) break ;;
        esac
      done
    fi
    kr_read
    kr_decide
    pget Verdict
    v=$V
    if (( ! ${#REASONS[@]} )); then
      unaccounted
      if (( ${#UA[@]} )); then comma "${UA[@]}"; reason "unaccounted items: $J"; say_verdict=1; fi
      if [[ $v != failed ]] && (( ${#FC[@]} + ${#KW[@]} )); then say_verdict=1; fi
    fi
    # the project's checks are judged whatever the verdict; failed has its own
    # row for a failure of the run's own
    if [[ $v != failed ]] && (( ${#FC[@]} )); then comma "${FC[@]}"; reason "checks fail: $J"; own_reason ''; fi
    # any stop asks about the waiting checks too
    if (( say_verdict || ${#REASONS[@]} )); then kr_reason ''; fi
    # approved at this gate goes on to the verdict's own row
    if (( say_verdict )); then REASONS[${#REASONS[@]} - 1]+="; verdict: $v"; fi
    if (( ! ${#REASONS[@]} )); then test_rows "$cyc" "$ru"; answer_call 3; return 0; fi
  fi
  tr_hard
  test_hard
  answer_call 3
}

# risk_gate: 0 when entering /fix 5 needs the hard `fact missing: risk area`
risk_gate() {
  local i
  assess_facts
  (( ! AF_HAS_RISK )) || return 1
  back_cut
  for (( i = R0; i < ${#LG[@]}; i++ )); do
    case ${LG[i]} in
      '- [x] 4 Code review — '*'fact missing: risk area'* | '- [x] 5 Ship — fact missing: risk area'*)
        answer_of "$i"
        if [[ -n $AK && $AK != stop && $AK != 'back to '* ]]; then return 1; fi ;;
    esac
  done
  return 0
}

# --- answers -----------------------------------------------------------------------------
# contracts/step-cli.md, Answers. Refusals print `refused: <why>`, log nothing
# and leave the gate open; they come before any sum= comparison.

refuse() { VERDICT="refused: $1"; }
CYC_A=
RU=
ANS_HIDE=0 # 1 at a security bug's assess gate: no user word or answer in the Log

# answer_kinds: MAIN, MAIN_N, SIZE_A, FL (fix/leave); 1 after a refusal
answer_kinds() {
  local k
  MAIN='' MAIN_N='' SIZE_A='' FL=()
  for k in "${A_KIND[@]}"; do
    case $k in
      approved | changed | stop | stay | 'ship with partial' | 'ship with failed' | 'picked '?* | 'back to '[0-9] | 'skip '[0-9])
        if [[ -n $MAIN ]]; then refuse 'two main answers'; return 1; fi
        MAIN=$k
        case $k in 'back to '* | 'skip '*) MAIN_N=${k##* }; MAIN=${k% *} ;; esac ;;
      'size small' | 'size medium' | 'size large')
        if [[ -n $SIZE_A ]]; then refuse 'two size answers'; return 1; fi
        SIZE_A=${k#size } ;;
      'fix '?* | 'leave '?*) FL+=("$k") ;;
      *) clean "$k"; refuse "unknown answer: ${C:0:60}"; return 1 ;;
    esac
  done
  if [[ -z $MAIN && -n $SIZE_A ]]; then MAIN=approved; fi
  if [[ -z $MAIN ]]; then refuse 'no main answer (approved, changed, picked, back to, skip, stop)'; return 1; fi
}

# answer_valid: the kinds the open gate takes; 1 after a refusal
answer_valid() {
  local rest=${LG[OG]#*' — '} review=0 lo=2
  case $SKILL:$OG_TOKEN in feat:4 | feat:7 | feat:7e | fix:4) review=1 ;; esac
  # an empty review diff has no list to pick from
  if [[ $rest == 'empty diff'* ]]; then review=0; fi
  # a refused temporary commit: nothing to decide on a file; at ship the
  # conflict stays until a move goes through, so there is no stay
  if [[ $OG_TOKEN == move ]]; then
    case $MAIN:$rest in
      'changed:commit refused at ship ('*) refuse "changed is not valid at $OG_HEAD: no file to decide on, answer approved or stop"; return 1 ;;
      'changed:commit refused ('*) refuse "changed is not valid at $OG_HEAD: no file to decide on, answer approved, stay or stop"; return 1 ;;
      'stay:commit refused at ship ('*) refuse "stay is not valid at $OG_HEAD at ship: the ship needs this move, answer approved or stop"; return 1 ;;
      'stay:undone at ship ('*) refuse "stay is not valid at $OG_HEAD at ship: the ship needs this move, answer approved, changed or stop"; return 1 ;;
    esac
  fi
  if (( OG_RC )) && [[ $MAIN != 'back to' && $MAIN != stop ]]; then
    refuse "report check failed: answer back to $OG_N or stop"
    return 1
  fi
  if (( ${#FL[@]} )) && (( ! review )); then refuse "${FL[0]%% *} is not valid at $OG_HEAD"; return 1; fi
  case $MAIN in
    changed)
      case $SKILL:$OG_TOKEN in
        feat:2 | feat:3 | feat:4 | feat:5 | feat:6 | feat:7-fixes | feat:8-fixes | *:move) ;;
        feat:8 | fix:5) [[ $rest == "$SCAN_GATE" ]] || has_sub "$OG" '    - held' || { refuse "changed is not valid at $OG_HEAD"; return 1; } ;;
        fix:3) [[ $rest == 'partial: '* || $rest == 'failed check: '* || $rest == 'unaccounted items: '* ]] || { refuse "changed is not valid at $OG_HEAD"; return 1; } ;;
        *) refuse "changed is not valid at $OG_HEAD"; return 1 ;;
      esac ;;
    picked*) (( review )) || { refuse "picked is not valid at $OG_HEAD"; return 1; } ;;
    stay) [[ $OG_TOKEN == move && ( $rest == 'undone ('*' → '*')' || $rest == 'commit refused ('*' → '*')' ) ]] || { refuse "stay is not valid at $OG_HEAD"; return 1; } ;;
    'ship with partial' | 'ship with failed')
      # a failed check is no gap to accept: only `ship with failed` ships it
      case $SKILL:$OG_TOKEN:$MAIN:$rest in
        'fix:3:ship with partial:partial: '* | 'fix:3:ship with failed:failed: '* | 'fix:3:ship with failed:failed check: '*) ;;
        *) refuse "$MAIN is not valid at $OG_HEAD"; return 1 ;;
      esac ;;
    approved)
      case $SKILL:$OG_TOKEN:$rest in
        'fix:3:partial: '*) refuse "approved is not valid at $OG_HEAD: answer ship with partial, changed or back to"; return 1 ;;
        'fix:3:failed check: '*) refuse "approved is not valid at $OG_HEAD: answer ship with failed, changed or back to"; return 1 ;;
        'fix:3:failed: '*) refuse "approved is not valid at $OG_HEAD: answer ship with failed or back to"; return 1 ;;
      esac ;;
    'back to')
      if [[ $SKILL == fix ]]; then lo=1; fi
      if (( MAIN_N < lo )) || { [[ -n $OG_N ]] && (( MAIN_N > OG_N )); }; then
        refuse "back to $MAIN_N is out of range at $OG_HEAD"
        return 1
      fi ;;
    skip)
      if [[ -z $OG_N ]] || (( MAIN_N <= OG_N )) \
        || { [[ $SKILL == feat ]] && (( MAIN_N > 7 )); } || { [[ $SKILL == fix ]] && (( MAIN_N != 4 )); }; then
        refuse "skip $MAIN_N is not valid at $OG_HEAD"
        return 1
      fi ;;
  esac
  if [[ $SKILL:$OG_TOKEN == fix:1 && $MAIN == approved && -z $A_SECURITY ]] \
    && [[ "; $rest; " == *'; security risk area; '* ]]; then
    refuse 'security: advisory or issue needed'
    return 1
  fi
}

do_answer() {
  local tok=$1 i f w cyc=
  open_gate
  if (( OG < 0 )); then refuse 'no hard gate open'; return 0; fi
  [[ $tok == "$OG_TOKEN" ]] || die "boundary $tok does not follow $OG_HEAD"
  answer_kinds || return 0
  answer_valid || return 0
  phase_head "$tok"
  role_of "$tok"
  REVIEW=0
  case $SKILL:$tok in feat:4 | feat:7 | feat:7e | fix:4) REVIEW=1 ;; esac
  if [[ ${LG[OG]#*' — '} == 'empty diff'* ]]; then REVIEW=0; fi
  if (( REVIEW )); then review_answers "$tok" || return 0; fi
  if [[ $MAIN != 'back to' && $MAIN != stop ]]; then
    for f in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
      sum_of "${f##*/}"
      [[ -n $S ]] || usage "sum= missing for ${f##*/}: $SYN"
    done
    if [[ $SKILL == fix ]]; then st cycle "$SF"; cyc=$ST CYC_A=$ST; st retry-used "$SF"; RU=$ST; fi
    for f in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do rmode "$f"; check_report "$f" "$AGENT" "$RM" 0; done
    if (( CHK_FAIL )); then
      VERDICT=hard
      ANS_DONE=0
      answer_call "$tok"
      return 0
    fi
    if [[ $SKILL:$tok:$MAIN == fix:1:approved ]]; then assess_answers || return 0; fi
    # a gate opened before the report's format changed: its verdict rows can't
    # be read again
    if [[ $SKILL:$tok:$MAIN == fix:3:approved ]] && (( ${RP_BAD[0]:-0} )); then
      refuse "the test report does not parse (${RP_UR[0]}): answer changed, back to 3 or stop"
      return 0
    fi
  else
    for f in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
      RP_PATH+=("$f") RP_NEW+=(0) RP_BAD+=(0) RP_UR+=('') RP_TEXT+=('')
      sum_of "${f##*/}"
      RP_HASH+=("$S")
    done
  fi
  # the user's words at a security bug's assess gate can hold an answer's text
  if [[ $SKILL:$OG_TOKEN == fix:1 && "; ${LG[OG]#*' — '}; " == *'; security risk area; '* ]]; then
    ANS_HIDE=1 A_SECWORDS=$HID_TEXT
    for (( i = 0; i < ${#A_WORDS[@]}; i++ )); do A_WORDS[i]=$HID_TEXT; done
  fi
  if (( OG_OVR )) && [[ -n $OG_N ]]; then
    phase_name "$OG_N"
    if [[ $F_PHASE != "$PN_" ]]; then qset 'Current phase' "$PN_"; fi
  fi
  if (( OG_OVR )); then shown_override; fi
  for (( i = 0; i < ${#A_KIND[@]}; i++ )); do
    qlog "    - answer: ${A_KIND[i]} (user: \"${A_WORDS[i]}\")"
  done
  w=${A_WORDS[0]}
  VERDICT=answered
  if [[ -n $SIZE_A && $SIZE_A != "$F_SIZE" ]]; then
    out 5 "size: $F_SIZE → $SIZE_A"
    qset Size "$SIZE_A"
  fi
  PICKI=()
  if (( REVIEW )); then
    case $MAIN in 'back to' | skip | stop) ;; *)
      # a gate made before lens 7e ran, or the skipped /fix 4, has no list
      if (( ! NO7E )) && [[ ${LG[OG]#*' — '} != skipped* ]]; then
        review_outcome
        qlog "    - outcome: $OC"
      fi ;;
    esac
    log_dropped
  fi
  case $MAIN in
    stop) out 24 'done: stopped (user)'; return 0 ;;
    'back to')
      if [[ $tok == [85]-fixes && $MAIN_N == "${tok%-fixes}" ]]; then
        # the fixes again, not the ship; no back to line, which would cut the
        # ship gate out of a later resume
        ship_fixes || die 'the ship gate has no changed answer'
        spawn_ship_fixes
        return 0
      fi
      if [[ $SKILL == fix ]]; then qlog "- [x] back to $MAIN_N — $w"; fi
      enter "$MAIN_N"
      return 0 ;;
    skip)
      if [[ $SKILL == fix && $MAIN_N == 4 ]] && security_bug; then
        # skipping the review of a security bug: the go-ahead is still asked
        qset 'Current phase' '4 Code review'
        REASONS=(skipped)
        if (( ! AF_HAS_RISK )); then REASONS+=('fact missing: risk area'); fi
        REASONS+=('security risk area')
        hard_gate '4 Code review'
        RP_PATH=() RP_HASH=()
        ANS_DONE=0
        answer_call 4
        return 0
      fi
      enter $((MAIN_N + 1))
      return 0 ;;
    'ship with'*)
      kr_accept "$w"
      if [[ $cyc == 'after review fixes' ]]; then enter 5; else enter 4; fi
      return 0 ;;
  esac
  kr_accept "$w"
  apply_answer "$w"
}

# apply_answer <words>: approved or changed at the open gate
apply_answer() {
  local rest=${LG[OG]#*' — '} s
  case $SKILL:$OG_TOKEN in
    feat:2)
      if [[ $MAIN == changed || "; $rest; " == *'; open markers: '* || "; $rest; " == *'; blocker; '* || "; $rest; " == *'; no spec; '* ]]; then
        enter 2
      else
        enter 3
      fi ;;
    feat:3)
      if [[ $MAIN == changed ]]; then enter 3; return 0; fi
      phase2_mode
      if [[ $ST == 'soft 3 open' ]]; then qlog '    - spec assumptions: kept as recommended'; fi
      enter 4 ;;
    feat:4)
      merged_apply ${PICKI[@]+"${PICKI[@]}"}
      if (( ${#MA[@]} )) || [[ $MAIN == changed ]]; then
        amend_spawn '' ${MA[@]+"${MA[@]}"}
      else
        phase2_mode
        if [[ $ST == 'soft 4 open' ]]; then qlog '    - spec assumptions: kept as recommended'; fi
        enter 5
      fi ;;
    feat:7 | feat:7e)
      merged_apply ${PICKI[@]+"${PICKI[@]}"}
      if (( NO7E )); then
        spawn_7e
      elif (( ${#MA[@]} )); then
        spawn_fixes "${MA[@]}"
      else
        enter 8
      fi ;;
    feat:7-fixes)
      if [[ $MAIN == changed ]]; then
        log_apply '7 Code review'
        spawn_fixes ${AP[@]+"${AP[@]}"}
      else
        enter 8
      fi ;;
    fix:4)
      if [[ $MAIN == approved && "; $rest; " == *'; security risk area; '* ]]; then
        qlog "- [x] 4 Code review — ship go-ahead (user: \"$1\")"
      fi
      merged_apply ${PICKI[@]+"${PICKI[@]}"}
      if (( ${#MA[@]} )); then spawn_fixes "${MA[@]}"; else enter 5; fi ;;
    fix:4-fixes | fix:5-fixes) enter 3 ;;
    feat:5) if [[ $MAIN == changed ]]; then enter 5; else enter 6; fi ;;
    feat:6)
      if [[ $MAIN == approved && $rest == 'tasks done: '* ]]; then enter 7; else enter 6; fi ;;
    feat:8 | feat:8-fixes | fix:5)
      if [[ $MAIN == changed ]]; then
        ship_fixes || die 'the ship gate has no changed answer'
        spawn_ship_fixes
      else
        enter_ship
      fi ;;
    fix:1)
      # assess_answers parsed and read the report
      s=${SIZE_A:-$AS_SIZE}
      qset Size "$s"
      pget Title
      qset title "$V"
      assess_pass_text "$s"
      qlog "    - passed: $PASS"
      fix_args_lines
      enter 2 ;;
    *:move)
      # the move gate: `undone (<old> → <new>)`, `commit refused (<old> →
      # <new>)` or, the move kept, `known red on <base7>: <checks>`; any other
      # move gate (a failed report check) takes back to or stop only
      if move_fix; then
        rebase_spawn fix move
      elif [[ $rest == 'known red on '* ]]; then
        NO_BASE=1
        next_step
      elif [[ $MAIN == stay ]]; then
        s=${rest#*'('}
        s=${s%')'}
        qlog "- [x] move — stayed on ${s%% → *}, refused ${s#* → } (user: \"$1\")"
        NO_BASE=1
        next_step
      else
        rebase_spawn move move
      fi ;;
    fix:2) enter 3 ;;
    fix:3)
      if [[ $MAIN == changed ]]; then
        test_approve
        enter 3
        return 0
      fi
      if [[ $rest == 'unaccounted items: '* ]]; then
        s=${rest#'unaccounted items: '}
        s=${s%'; verdict: '*}
        s=${s%%'; checks fail: '*}
        s=${s%%'; known red on '*}
        qlog "- [x] 3 Test — unaccounted: $s (user: \"$1\")"
      fi
      reparse 0 test || die "the test report did not parse"
      gaps_read
      kr_known
      # the verdict's row: a soft one is this call's `answered`; a hard
      # one (partial, failed) is a new gate with its own answer call
      test_rows "$CYC_A" "$RU"
      if [[ $VERDICT == soft ]]; then VERDICT=answered; else answer_call 3; fi ;;
    *) die "answers at $OG_HEAD are not handled yet" ;;
  esac
}

# --- the call forms ------------------------------------------------------------------------

# allowed_tokens: TOKS = the tokens Current phase takes (move and repair besides)
allowed_tokens() {
  local p=${F_PHASE%% *}
  if [[ $F_PHASE == 'done (shipping)' ]]; then ship_phase; p=$SHIP; fi
  case $SKILL:$p in
    feat:2) TOKS='2' ;;
    feat:3) TOKS='3' ;;
    feat:4) TOKS='4 3' ;;
    feat:5) TOKS='5' ;;
    feat:6) TOKS='6' ;;
    feat:7) TOKS='7 7e 7-fixes' ;;
    feat:8) TOKS='8 8-fixes' ;;
    fix:1) TOKS='1' ;;
    fix:2) TOKS='2' ;;
    fix:3) TOKS='3' ;;
    fix:4) TOKS='4 4-fixes' ;;
    fix:5) TOKS='5 5-fixes' ;;
    *) TOKS= ;;
  esac
  TOKS+=' move repair'
}

# key_ok <token> <file name>: the report's key is one the token allows
key_ok() {
  local re
  report_key "$2"
  case $SKILL:$1 in
    feat:2) re='^2-specify$' ;;
    feat:3) re='^3-plan$' ;;
    feat:4) re='^4-4[a-c](\+4[a-c])*$' ;;
    feat:5) re='^5-tasks$' ;;
    feat:6) re='^6-US[0-9]+$' ;;
    feat:7 | feat:7e) re='^7-7[a-f](\+7[a-f])*$' ;;
    feat:7-fixes) re='^7-fixes$' ;;
    feat:8) re='^(8-ship|move)$' ;;
    feat:8-fixes) re='^8-fixes$' ;;
    fix:1) re='^1-assess$' ;;
    fix:2) re='^2-fix$' ;;
    fix:3) re='^3-test$' ;;
    fix:4) re='^4-7[a-df](\+7[a-df])*$' ;;
    fix:4-fixes) re='^4-fixes$' ;;
    fix:5) re='^(5-ship|move)$' ;;
    fix:5-fixes) re='^5-fixes$' ;;
    *) re='^move$' ;;
  esac
  [[ $2 == *.md && $RK =~ $re ]]
}

# bad_reports <token>: the unparsable reports of the call; 0 when their
# reformat turn was printed (nothing else decided), else each is a reason
bad_reports() {
  local i turn=1
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    if (( RP_BAD[i] )); then
      report_key "${RP_PATH[i]##*/}"
      if turn_used "$RK"; then turn=0; fi
    fi
  done
  for (( i = 0; i < ${#RP_PATH[@]}; i++ )); do
    (( RP_BAD[i] )) || continue
    if (( ! CHK_FAIL && turn )); then reformat "$1"; return 0; fi
    reason "unparsable: ${RP_UR[i]}"
    if [[ -n ${RP_TEXT[i]} ]]; then out 6 "unparsable line: ${RP_TEXT[i]}"; fi
  done
  return 1
}

# ship_waits: 0 when the ship's own conflict is still unsettled, so the ship
# can't go on without this move: since the latest ship started, the Log marks a
# move at ship that didn't go through (AT_SHIP_RE: undone, refused, its report
# failed, or interrupted), with no kept move after it. Nothing else settles it:
# an answer, a stop, another undone or refused move leave it as it is
KEPT_RE='^- \[x\] move — [0-9a-f]{7,40} → '
AT_SHIP_RE='^(- \[x\] move — (undone|commit refused) at ship \(.*|- \[x\] move — interrupted at ship|    - at ship)$'
ship_waits() {
  local i
  [[ $F_PHASE == 'done (shipping)' ]] || return 1
  ship_phase
  for (( i = ${#LG[@]} - 1; i >= 0; i-- )); do
    if [[ ${LG[i]} == "- [x] $SHIP Ship" || ${LG[i]} =~ $KEPT_RE ]]; then return 1; fi
    if [[ ${LG[i]} =~ $AT_SHIP_RE ]]; then return 0; fi
  done
  return 1
}

# interrupted_mark: on resume, the ship conflict whose move never reported (the
# record's open boundary is still the ship's, with the ship report's sum=) is
# marked in the Log: the move that follows comes back at the move boundary
interrupted_mark() {
  local w=()
  [[ $F_PHASE == 'done (shipping)' ]] || return 0
  ship_phase
  record_read
  IFS=$TAB read -r -a w <<<"$RC_ISSUED"
  if [[ ${#w[@]} == 4 && ${w[0]} == "$SHIP" && ${w[3]} == sum=* ]]; then qlog '- [x] move — interrupted at ship'; fi
}

# dec_move <index> <where>: the Move (rebase mode) line of report <index>
# (contracts/gates.md, Moves); 0 when the run goes on to the phase's work,
# 1 when this call stops at a hard gate. A kept move's checks, and those of the
# fix its known red gate asked for (move_fix; `nothing to do`), never undo it:
# a failure of the run's own is logged and the run goes on, the question about
# the checks of main put off; alone, that question is asked here
dec_move() {
  local k=$1 v it res=pass nv=none at='' line
  # a retry comes back at the move boundary, the ship still waiting for it
  if [[ $2 == 'at ship' ]] || ship_waits; then at=' at ship'; fi
  if (( ${#REASONS[@]} )) || ! reparse "$k" implementer rebase; then
    hard_gate move
    if [[ -n $at ]]; then qlog "    -$at"; fi
    RP_PATH=("${RP_PATH[k]}") RP_HASH=("${RP_HASH[k]}")
    answer_call move
    return 1
  fi
  pget 'Move (rebase mode)'
  v=$V
  line="$v ($2)"
  if [[ $v == 'nothing to do' ]]; then
    it=${RP_PATH[k]##*/}
    it=${it%.md}
    if move_fix "$it"; then v=fix line="fix ($it, $2)"; fi
  fi
  case $v in
    'nothing to do') ;;
    repaired) qlog "- [x] move — repaired ($v)" ;;
    'undone ('*)
      # its checks ran on the new main: what they compared there is kept
      kr_read "$k"
      kr_head
      VERDICT=hard
      reason "move $v"
      qlog "- [x] move [hard] — undone$at ${v#undone }"
      RP_PATH=("${RP_PATH[k]}") RP_HASH=("${RP_HASH[k]}")
      answer_call move
      return 1 ;;
    'commit refused ('*)
      # the rule is the user's to add: shown, never written
      VERDICT=hard
      it=${v#commit refused }
      reason "move stopped: the permission check refused its temporary commit $it"
      qlog "- [x] move [hard] — commit refused$at $it"
      pget 'Refused command (rebase mode)'
      if refused_rule "$V"; then
        while [[ $V == *' ' ]]; do V=${V% }; done
        out 7 "permission rule: Bash($V *)"
      else
        # any other command: shown, never as a rule
        out 7 "refused command: $V"
      fi
      RP_PATH=("${RP_PATH[k]}") RP_HASH=("${RP_HASH[k]}")
      answer_call move
      return 1 ;;
    *)
      kr_read "$k"
      kr_decide
      if (( ${#FC[@]} )); then
        fixed_words 1 0
        res="fail: ${FC[0]} — $FW"
      elif (( ${#KB[@]} )); then
        fixed_words 0
        res="fail: ${KB[0]} — $FW"
      fi
      pitems 'Not verified'
      if (( ${#IT[@]} )); then comma "${IT[@]}"; nv=$J; fi
      qlog "- [x] move — $line: checks $res; not verified: $nv"
      pitems 'Resolved alone (rebase mode)'
      for it in ${IT[@]+"${IT[@]}"}; do qlog "    - resolved: $it"; done
      pitems 'Decided (rebase mode)'
      for it in ${IT[@]+"${IT[@]}"}; do qlog "    - asked: $it"; done
      out 7 "move: $v ($2); checks $res"
      if (( ${#FC[@]} )); then
        ask_log
      elif (( ${#KW[@]} )); then
        kr_reason ''
        hard_gate move
        RP_PATH=("${RP_PATH[k]}") RP_HASH=("${RP_HASH[k]}")
        answer_call move
        return 1
      fi ;;
  esac
  VERDICT=soft
  return 0
}

# move_boundary <token>: a rebase-mode report before a phase (move), or after
# a repair spawn (repair)
move_boundary() {
  local tok=$1 where
  (( ${#A_REPORTS[@]} == 1 )) || usage "boundary $tok takes one report: $SYN"
  sum_of "${A_REPORTS[0]##*/}"
  [[ -z $S ]] || usage "the report of boundary $tok is new: no sum=: $SYN"
  phase_head "$tok"
  role_of "$tok"
  # a move that ended without a report: the repair check first
  if [[ $tok == move && ! -s ${A_REPORTS[0]} ]] && repair_due; then
    VERDICT=soft
    rebase_spawn repair repair
    return 0
  fi
  check_report "${A_REPORTS[0]}" implementer rebase 1
  if bad_reports "$tok"; then return 0; fi
  where="before $F_PHASE"
  if [[ $F_PHASE == 'done (shipping)' ]]; then ship_phase; where="before $SHIP Ship"; fi
  dec_move 0 "$where" || return 0
  if [[ $tok == repair ]]; then resume_next; return 0; fi
  NO_BASE=1
  next_step
}

# ship_move <token>: the ship boundary after a conflict: the ship report
# again (its sum=) and the move's report; a kept move ships again
ship_move() {
  local tok=$1 f ship='' mv=''
  for f in "${A_REPORTS[@]}"; do
    sum_of "${f##*/}"
    if [[ -n $S ]]; then ship=$f; else mv=$f; fi
  done
  [[ -n $ship && -n $mv ]] || usage "boundary $tok takes the ship report with its sum= and the move's report: $SYN"
  report_key "${mv##*/}"
  [[ $RK == move ]] || usage "boundary $tok takes the ship report with its sum= and the move's report: $SYN"
  phase_head "$tok"
  role_of "$tok"
  check_report "$ship" shipper '' 0
  check_report "$mv" implementer rebase 1
  if bad_reports "$tok"; then return 0; fi
  dec_move 1 'at ship' || return 0
  NO_BASE=1
  enter_ship
}

do_boundary() {
  local tok=$1 f t ok=0 batch=0 i pairs
  # agent ids ride on the coordinator's own calls: answers and /feat's batches
  if (( ${#A_AROLE[@]} )); then
    case $SKILL:$tok in feat:4 | feat:7 | feat:7e) batch=1 ;; esac
    if [[ $SKILL != feat ]] || (( ! batch && ! ${#A_KIND[@]} )); then usage "$AGENT_USAGE: $SYN"; fi
  fi
  ship_phase
  if (( ${#A_KIND[@]} )); then
    open_gate
    if (( OG < 0 )); then refuse 'no hard gate open'; return 0; fi
  else
    accept "$tok"
    if (( REPRINT )); then return 0; fi
    allowed_tokens
    for t in $TOKS; do if [[ $t == "$tok" ]]; then ok=1; fi; done
    (( ok )) || die "boundary $tok does not follow $F_PHASE"
  fi
  for f in ${A_REPORTS[@]+"${A_REPORTS[@]}"}; do
    sum_of "${f##*/}"
    if [[ -z $S ]] && ! key_ok "$tok" "${f##*/}"; then die "report ${f##*/} is not a $tok report"; fi
  done
  # the ids first, so every spawn this decision prints sees them
  if (( ${#A_AROLE[@]} )); then
    pairs=()
    for (( i = 0; i < ${#A_AROLE[@]}; i++ )); do pairs+=("${A_AROLE[i]}" "${A_AID[i]}"); done
    set_agent "${pairs[@]}"
  fi
  if (( ${#A_KIND[@]} )); then do_answer "$tok"; return 0; fi
  case $SKILL:$tok in
    feat:4 | feat:7 | feat:7e | fix:4) review_boundary "$tok"; return 0 ;;
    feat:7-fixes | fix:4-fixes) if fixes_pre "$tok"; then return 0; fi ;;
    *:move | *:repair) move_boundary "$tok"; return 0 ;;
  esac
  if [[ $tok == "$SHIP" ]] && (( ${#A_REPORTS[@]} == 2 )); then ship_move "$tok"; return 0; fi
  (( ${#A_REPORTS[@]} == 1 )) || usage "boundary $tok takes one report: $SYN"
  sum_of "${A_REPORTS[0]##*/}"
  [[ -z $S ]] || usage "the report of boundary $tok is new: no sum=: $SYN"
  # a report not written yet (absent or empty): the call came before it, so
  # it is refused and nothing is written; the same call decides once it is
  f=${A_REPORTS[0]}
  if [[ ! -e $f && -n $RENUM && ${RENUM##*/} == "${f##*/}" ]]; then f=$RENUM; fi
  if [[ ! -s $f ]]; then refuse "report missing: ${f##*/}: write it, then call again"; return 0; fi
  phase_head "$tok"
  role_of "$tok"
  check_report "${A_REPORTS[0]}" "$AGENT" "$MODE" 1
  if bad_reports "$tok"; then return 0; fi
  case $SKILL:$tok in
    feat:2) dec_feat_2 ;;
    feat:3) dec_feat_3 ;;
    feat:5) dec_feat_5 ;;
    feat:6) dec_feat_6 ;;
    feat:8 | fix:5) dec_ship ;;
    fix:1) dec_fix_1 ;;
    fix:2) dec_fix_2 ;;
    fix:3) dec_fix_3 ;;
    feat:7-fixes | feat:8-fixes | fix:4-fixes | fix:5-fixes) dec_fixes "$tok" ;;
  esac
}

do_size() {
  case $1 in small | medium | large) ;; *) usage "size small|medium|large: $SYN" ;; esac
  open_gate
  if (( OG >= 0 )); then refuse "a gate is open: answer it with answer: size $1"; return 0; fi
  out 5 "size: $F_SIZE → $1"
  if [[ $1 != "$F_SIZE" ]]; then
    qlog "- [x] size $1 — was $F_SIZE (user)"
    qset Size "$1"
  fi
}

# do_checks <file> [<answer>]: the checks form (header comment)
do_checks() {
  local f=$1 user='' c
  if (( $# == 2 )); then
    if ! [[ $2 =~ $ANSWER_RE ]] || [[ ${BASH_REMATCH[1]} != approved ]]; then usage "checks takes answer: approved (user: \"<words>\") alone: $SYN"; fi
    user=${BASH_REMATCH[2]}
    case $F_PHASE in
      'done (PR #'*')') ;;
      *) refuse "the run is not shipped ($F_PHASE): its gate asks the user"; return 0 ;;
    esac
  fi
  [[ $f == /* ]] || usage "checks takes an absolute path: $SYN"
  [[ ${f##*/} =~ ^[A-Za-z0-9._-]+\.md$ && ! -L $f ]] || die "checks: not a report's file name: ${f##*/}"
  if [[ ! -s $f ]]; then refuse "report missing: ${f##*/}"; return 0; fi
  phys "$f"
  [[ $PP == "$SFDIR/reports/${f##*/}" ]] || die "checks: ${f##*/} is not in the state file's reports/"
  parse "$f" checks
  validate checks
  if (( P_BAD )); then unparsable_reason; refuse "$UR"; return 0; fi
  KR_CHECKS=1 KR_WRITE=1
  RP_PATH=("$f")
  kr_read
  # an undone move: its errors are the other base's, only recorded
  if pget 'Move (rebase mode)' && [[ $V == 'undone ('* ]]; then
    kr_merge
    kr_log
    VERDICT='checks: pass'
    return 0
  fi
  kr_decide
  if (( $# == 2 )); then
    if (( ! ${#KW[@]} )); then refuse 'nothing waits for an answer'; return 0; fi
    for c in "${KW[@]}"; do qlog "- [x] known red check — accepted on $KRB: $c" "    - user: \"$user\""; done
    KW=() KW_N=()
  fi
  VERDICT='checks: pass'
  if (( ${#FC[@]} )); then
    VERDICT='checks: own'
    own_lines
  elif (( ${#KW[@]} )); then
    VERDICT='checks: ask'
  fi
  kr_lines
  failing_lines
}

do_resume() {
  VERDICT=soft
  out 3 "resume: $F_PHASE"
  if [[ $SKILL == feat ]]; then
    phase2_mode
    out 4 "phase2-mode: $ST"
  elif assess_passed; then
    out 4 'assess gate: passed'
  else
    out 4 'assess gate: open'
  fi
  # the repair check first: a move that died part way is repaired before
  # anything else
  if repair_due; then
    interrupted_mark
    rebase_spawn repair repair
    return 0
  fi
  # a gate the user has not answered is shown again, never stepped over
  open_gate
  if (( OG >= 0 )); then show_gate; return 0; fi
  interrupted_mark
  resume_next
}

# show_gate: the open gate (OG) as its decision printed it: hard:, its
# reasons from the Log line, its design problem: and known red lines, an
# assessment's lines (assess_out) or a test's gaps (gaps_out), and its answer call
# (the record's, when it is this gate's; else no such line, and the token
# alone, enough for back to and stop)
show_gate() {
  local rest=${LG[OG]#*' — '} l d w=() dp=()
  VERDICT=hard
  while [[ -n $rest ]]; do
    reason "${rest%%'; '*}"
    if [[ $rest == *'; '* ]]; then rest=${rest#*'; '}; else rest=; fi
  done
  record_read
  for l in ${RC_OUT[@]+"${RC_OUT[@]}"}; do
    # the record lists them before its answer call: hold them until that
    # call's token shows the record is this gate's
    case $l in
      'design problem: '* | 'known red: '* | 'known red note: '* | 'known red error: '* \
        | 'new error: '* | 'not compared: '* | 'question: '* | 'remediation: '* | 'alternatives: '* \
        | 'behaviour change: '* | 'assumptions: '* | 'assumption: '* | 'gaps: '* | 'gap: '* | 'gap accepted: '* \
        | 'permission rule: '* | 'refused command: '*) dp+=("$l") ;;
    esac
    [[ $l == "answer call:$TAB"* ]] || continue
    IFS=$TAB read -r -a w <<<"${l#"answer call:$TAB"}"
    if [[ ${w[0]-} == "$OG_TOKEN" ]]; then
      for d in ${dp[@]+"${dp[@]}"}; do out 17 "$d"; done
      out_call 23 'answer call:' "${w[@]}"
      return 0
    fi
  done
  out_call 23 'answer call:' "$OG_TOKEN"
}

do_setup() {
  VERDICT=soft
  if [[ $SKILL == feat ]]; then phase_name 2; else phase_name 1; fi
  if [[ $F_PHASE != "$PN_" ]]; then qset 'Current phase' "$PN_"; fi
  next_step
}

main() {
  local d sf
  d=${BASH_SOURCE[0]%/*}
  [[ $d != "${BASH_SOURCE[0]}" ]] || d=.
  SDIR=$(CDPATH='' cd -- "$d" && pwd -P)
  (( $# >= 2 )) || usage
  if [[ $1 == resume ]]; then
    (( $# == 2 )) || usage
    CALL_KIND=resume
    load_state "$2"
    SKILL=$F_TITLE
    gates_check
    top_level
    do_resume
  else
    case $1 in feat | fix) ;; *) usage ;; esac
    (( $# >= 3 )) || usage
    SKILL=$1
    sf=$2
    if [[ ! -e $sf && ( $SKILL:$3 == feat:8 || $SKILL:$3 == fix:5 ) ]]; then
      for d in "${@:4}"; do
        if [[ $d == /*.md && ! -e $d ]] && renumbered "$d" "$sf"; then
          sf=$NEW_SF
          out 2 "state: $sf"
          break
        fi
      done
    fi
    load_state "$sf"
    [[ $F_TITLE == "$SKILL" ]] || die "$SF is a /$F_TITLE run"
    gates_check
    if [[ $3 == checks ]]; then CALL_KIND=checks; fi
    top_level
    case $3 in
      setup) (( $# == 3 )) || usage; CALL_KIND=setup; do_setup ;;
      size) (( $# == 4 )) || usage; CALL_KIND=size; do_size "$4" ;;
      checks) (( $# == 4 || $# == 5 )) || usage; do_checks "${@:4}" ;;
      *)
        d=$3
        shift 3
        parse_args "$@"
        CALL_W=("$d" "$@")
        if (( ${#A_KIND[@]} )); then CALL_KIND=answer; else CALL_KIND=boundary; fi
        do_boundary "$d" ;;
    esac
  fi
  # a re-print: the decision as recorded, nothing written
  if (( REPRINT )); then
    if (( ${#RC_OUT[@]} )); then printf '%s\n' "${RC_OUT[@]}"; fi
    return 0
  fi
  case $VERDICT in refused:*) render ;; *) commit ;; esac
  if (( ${#OUT_L[@]} )); then printf '%s\n' "${OUT_L[@]}"; fi
}

[[ ${BASH_SOURCE[0]} != "$0" ]] || main "$@"

#!/usr/bin/env bash
# Offline tests for .apm/skills/feat/scripts/step.sh (mise run test:step).
#
# Each run builds a scratch skill layout (copies of step.sh, state.sh,
# story.sh, trail.sh, secret-scan.sh and base-check.sh, the fixture sizes.tsv,
# stub references: move.md, humanize.md, tdd.md and known-red.md) so spawn goldens
# never change with sizes.json, and a template repo with a bare origin. Each
# case copies that repo, writes a fixture state file and agent reports into it
# (`@TOP@` replaced by the case's top level, `@REPORT@` by the report's path)
# and checks the exit code, stdout against expected/<case>.out and the state
# file's Size, Current phase and Agents lines plus its new Log lines against
# expected/<case>.log, with the top level written `@TOP@` and hashes `@SUM@`.
# Every call checks that stderr is empty. `UPDATE=1 bash tests/step/run.sh`
# writes the actual outputs over expected/ and exits non-zero, so it never
# passes CI; review the change with `git diff tests/step/expected`.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
src="$root/.apm/skills/feat/scripts"
fx="$here/fixtures"
ex="$here/expected"
update="${UPDATE:-0}"
updated=0

current="setup"
fail() {
  printf 'FAIL %s: %s\n' "$current" "$1"
  if [ -n "${out+x}" ]; then printf '  output:\n%s\n' "$out"; fi
  exit 1
}

work="$(cd "$(mktemp -d)" && pwd -P)"
trap 'command rm -rf -- "$work"' EXIT

# Commits here must not depend on the user's git config (signing, hooks).
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export GIT_AUTHOR_DATE='2026-01-01T00:00:00Z' GIT_COMMITTER_DATE='2026-01-01T00:00:00Z'

# --- the scratch skill layout and the template repo ---------------------------------

skill="$work/skill/feat"
mkdir -p "$skill/scripts" "$skill/references"
for s in step.sh state.sh story.sh trail.sh secret-scan.sh base-check.sh; do cp "$src/$s" "$skill/scripts/$s"; done
cp "$fx/sizes.tsv" "$skill/sizes.tsv"
printf '# move.md stub\n' >"$skill/references/move.md"
printf '# humanize.md stub\n' >"$skill/references/humanize.md"
printf '# tdd.md stub\n' >"$skill/references/tdd.md"
printf '# known-red.md stub\n' >"$skill/references/known-red.md"
step="$skill/scripts/step.sh"

tmpl="$work/tmpl"
mkdir -p "$tmpl"
git init -q --bare "$tmpl/origin.git" 2>/dev/null
git -C "$tmpl/origin.git" symbolic-ref HEAD refs/heads/main
git clone -q "$tmpl/origin.git" "$tmpl/repo" 2>/dev/null
(
  cd "$tmpl/repo"
  git symbolic-ref HEAD refs/heads/main
  mkdir -p specs/x src tests
  for f in spec.md plan.md assessment.md test.md fix.md; do printf '# %s\n' "$f" >"specs/x/$f"; done
  cp "$fx/agents/tasker/tasks.md" specs/x/tasks.md
  printf 'echo a\n' >src/a.sh
  printf 'readme\n' >README.md
  git add -A
  git commit -q -m init
  git push -q origin main 2>/dev/null
  git remote set-head origin main
  # the run's work: an untracked file and a tracked change, so a code review
  # diff is never empty unless a case makes it so
  printf 'echo new\n' >src/new.sh
  printf 'echo b\n' >>src/a.sh
)

n=0
# Hashes a case names: sub_from[i] is written sub_to[i] in stdout and the Log
sub_from=()
sub_to=()
# name_sha <sha> <name>: the sha (and its 7-character cut) written @<name>@
name_sha() {
  sub_from+=("$1" "${1:0:7}")
  sub_to+=("@$2@" "@$2@")
}
# subst <text>: SUBST = the text with the case's named hashes replaced
subst() {
  local i
  SUBST="$1"
  for ((i = 0; i < ${#sub_from[@]}; i++)); do SUBST="${SUBST//"${sub_from[i]}"/${sub_to[i]}}"; done
}

# new_case <name> <state fixture>: a fresh repo copy with the state file
new_case() {
  current="$1"
  unset out
  sub_from=()
  sub_to=()
  n=$((n + 1))
  mkdir -p "$work/c/$n"
  cp -R "$tmpl/repo" "$work/c/$n/repo"
  top="$(cd "$work/c/$n/repo" && pwd -P)"
  sf="$top/specs/x/feat-state.md"
  rd="$top/specs/x/reports"
  sed "s#@TOP@#$top#g" "$fx/states/$2.md" >"$sf"
  mkdir -p "$rd"
  printf '*\n' >"$rd/.gitignore"
}

# put <agent>/<fixture> <key>: the fixture report as reports/<key>.md; R = its path
put() {
  R="$rd/$2.md"
  sed -e "s#@TOP@#$top#g" -e "s#@REPORT@#$R#g" "$fx/agents/$1.md" >"$R"
}

# put_analyze [<n tasks>]: analyze's own report (fixture tasker/analyze, its
# Total Tasks set to n when given) as reports/5-analyze.md; R is untouched
put_analyze() {
  sed -e "s/^- Total Tasks: .*$/- Total Tasks: ${1:-6}/" "$fx/agents/tasker/analyze.md" >"$rd/5-analyze.md"
}

# S <state.sh args>: adjusts the case's state file
S() { bash "$skill/scripts/state.sh" "$1" "$sf" "${@:2}" >/dev/null; }

# run <args>: runs step.sh; out, rc, raw (stdout as printed)
run() {
  rc=0
  before="$(grep -c '' "$sf")"
  raw="$(bash "$step" "$@" 2>"$work/stderr")" || rc=$?
  [ ! -s "$work/stderr" ] || fail "stderr not empty: $(head -n 1 "$work/stderr")"
  out="${raw//"$top"/@TOP@}"
  out="${out//"$skill"/@SKILL@}"
  subst "$out"
  out="$(printf '%s\n' "$SUBST" | sed -E 's/(sum=[^:	]*:)[0-9a-f]{12}/\1@SUM@/g; s/snapshot=[0-9a-f]{12}/snapshot=@SNAP@/g; s/[0-9a-f]{40}/@SHA@/g')"
}

# put_at <agent>/<fixture> <path>: the fixture report at that path; R = it
put_at() {
  R="$2"
  sed -e "s#@TOP@#$top#g" -e "s#@REPORT@#$R#g" "$fx/agents/$1.md" >"$R"
}

# own_origin: the case's repo gets a bare origin of its own, so moving its
# main touches no other case
own_origin() {
  git clone -q --bare "$tmpl/origin.git" "$work/c/$n/origin.git" 2>/dev/null
  git -C "$top" remote set-url origin "$work/c/$n/origin.git"
}

# move_main: a commit on the case's own origin main; OLD and NEW named
move_main() {
  git clone -q "$work/c/$n/origin.git" "$work/c/$n/other" 2>/dev/null
  printf 'main moved\n' >>"$work/c/$n/other/README.md"
  git -C "$work/c/$n/other" commit -qam 'main moved'
  git -C "$work/c/$n/other" push -q origin HEAD:main 2>/dev/null
  OLD="$(git -C "$top" rev-parse HEAD)"
  NEW="$(git -C "$work/c/$n/origin.git" rev-parse main)"
  name_sha "$OLD" OLD
  name_sha "$NEW" NEW
}

# call_line <key>: CALL = the words of raw's `boundary:` or `answer call:` line
call_line() {
  local line
  line="$(grep -m1 "^$1:" <<<"$raw" || true)"
  [ -n "$line" ] || fail "no $1 line"
  IFS=$'\t' read -r -a CALL <<<"${line#*:$'\t'}"
}

# case_log: LOG = the state file's Size, Current phase and Agents lines, its
# title and its new Log lines, as expected/<case>.log holds them
case_log() {
  LOG="$(awk '/^## /{exit} /^- (Size|Current phase|Agents): /' "$sf"; head -n 1 "$sf"; printf -- '--\n'; tail -n +"$((before + 1))" "$sf")"
  LOG="${LOG//"$top"/@TOP@}"
  subst "$LOG"
  LOG="$SUBST"
}

# inputs_check <golden name>: stdout holds no list line; each `inputs:` path is
# its block's `report:` path with .md replaced by .in.md. INS = the files they
# name, each after a `== <file name>` line ("" when there is none)
inputs_check() {
  local line rep='' p f
  INS=''
  if grep -Eq '^  (apply|instructions|secret hits|failures|rejected|accepted sec|approved commands|answers|assumptions|not verified items|accepted gaps):|^  story\.sh output' <<<"$out"; then
    fail "$1: stdout still holds a list line"
  fi
  while IFS= read -r line; do
    case $line in
      'spawn: '*) rep='' ;;
      '  report: '*) rep=${line#'  report: '} ;;
      '  inputs: '*)
        p=${line#'  inputs: '}
        [ -n "$rep" ] && [ "$p" = "${rep%.md}.in.md" ] || fail "$1: inputs: $p is not the report path $rep with .in.md"
        [ -f "$p" ] || fail "$1: no inputs file $p"
        f=$(cat "$p")
        INS+="${INS:+
}== ${p##*/}
$f" ;;
    esac
  done <<<"$raw"
  INS="${INS//"$top"/@TOP@}"
  INS="${INS//"$skill"/@SKILL@}"
  if [ -n "$INS" ]; then subst "$INS"; INS="$SUBST"; fi
}

# check <golden name> <exit code>: exit code, stdout and the state file's changes
check() {
  local name="$1" log
  [ "$rc" = "$2" ] || fail "$name: exit $rc, want $2"
  case_log
  log="$LOG"
  inputs_check "$name"
  if [ "$update" = 1 ]; then
    printf '%s\n' "$out" >"$ex/$name.out"
    printf '%s\n' "$log" >"$ex/$name.log"
    if [ -n "$INS" ]; then printf '%s\n' "$INS" >"$ex/$name.in"; else command rm -f "$ex/$name.in"; fi
    updated=1
    return 0
  fi
  [ -f "$ex/$name.out" ] || fail "$name: no golden $ex/$name.out"
  if [ -n "$INS" ]; then
    [ -f "$ex/$name.in" ] || fail "$name: no golden $ex/$name.in"
    [ "$INS" = "$(cat "$ex/$name.in")" ] || { out="$INS"; fail "$name: inputs files differ from expected/$name.in"; }
  else
    [ ! -f "$ex/$name.in" ] || fail "$name: expected/$name.in exists but no inputs: line was printed"
  fi
  [ "$out" = "$(cat "$ex/$name.out")" ] || fail "$name: stdout differs from expected/$name.out"
  [ "$log" = "$(cat "$ex/$name.log")" ] || { out="$log"; fail "$name: state file differs from expected/$name.log"; }
}

# one_line <exit code> <prefix>: a single line starting with the prefix
one_line() {
  [ "$rc" = "$1" ] || fail "exit $rc, want $1"
  [ "$(printf '%s\n' "$out" | wc -l)" = 1 ] || fail "not one line"
  [[ "$out" == "$2"* ]] || fail "want a line starting: $2"
}

# refused_all <want prefix> <answer>...: each answer call is refused, nothing logged
refused_all() {
  local want="$1" a
  shift
  for a in "$@"; do
    IFS='|' read -r -a extra <<<"$a"
    run "${CALL0[@]}" "${CALL[@]}" "${extra[@]}"
    [ "$rc" = 0 ] && [[ "$out" == "refused: $want"* ]] && [ "$(printf '%s\n' "$out" | wc -l)" = 1 ] || fail "not refused ($want): $a"
    [ "$(grep -c '' "$sf")" = "$before" ] || fail "logged on a refusal: $a"
  done
}

# --- bash 3.2 ------------------------------------------------------------------------

current="bash 3.2 constructs only"
if grep -nE -- 'declare -A|mapfile|readarray|,,\}|\^\^\}|declare -n|local -n|\[\[ -v|\[-[0-9]+\]|;;&|\|&' "$src/step.sh"; then
  fail "step.sh uses a construct bash 3.2 lacks"
fi

# --- usage and errors ------------------------------------------------------------------

new_case "usage: no form" feat
run
one_line 2 'step: usage: '
run feat "$sf"
one_line 2 'step: usage: '

new_case "usage: unknown argument" feat
put specifier/soft 2-specify
run feat "$sf" 2 "$R" 'bogus'
one_line 2 'step: usage: unknown argument: bogus'

new_case "usage: no snapshot on a reviewer batch" feat
S set 'Current phase' '7 Code review'
run feat "$sf" 7 "$rd/7-7a.md"
one_line 2 'step: usage: snapshot= missing'

new_case "error: skill not the title" feat
run fix "$sf" setup
one_line 1 "step: error: @TOP@/specs/x/feat-state.md is a /feat run"
[ "$(tail -n 1 "$sf")" = "- [!] step: step: error: $sf is a /feat run" ] || fail "error not logged"

new_case "error: Worktree another path" feat
S set Worktree /elsewhere
run feat "$sf" setup
one_line 1 "step: error: Worktree: /elsewhere is not the state file's top level"

new_case "error: tab in a report path" feat
run feat "$sf" 2 "$rd/a"$'\t'"b.md"
one_line 1 'step: error: a report path holds a tab'

new_case "error: symlinked state file" feat
ln -s "$sf" "$top/specs/x/link.md"
run feat "$top/specs/x/link.md" setup
one_line 1 'step: error: '
[[ "$out" == *' (not logged)' ]] || fail "want (not logged)"

new_case "error: token does not follow" feat
put specifier/soft 2-specify
run feat "$sf" 5 "$R"
check error-token 1

new_case "error: report key outside the token" feat
put planner/plain 3-plan
run feat "$sf" 2 "$R"
one_line 1 'step: error: report 3-plan.md is not a 2 report'

new_case "error: sizes.tsv row missing" feat
cp "$skill/sizes.tsv" "$work/sizes.keep"
grep -v $'^row\tfeat\t2\t.*\tmedium\t' "$work/sizes.keep" >"$skill/sizes.tsv"
run feat "$sf" setup
cp "$work/sizes.keep" "$skill/sizes.tsv"
check error-sizes-row 1

current="the real sizes.tsv names every row and group of sizes.json"
real_tsv="$root/.apm/skills/feat/sizes.tsv"
while IFS=$'\t' read -r kind sk id sz var; do
  if [ "$kind" = row ]; then
    grep -q "^row	$sk	$id	[^	]*	[^	]*	$sz	$var	" "$real_tsv" || fail "no row line for $sk $id $sz $var"
  else
    grep -q "^group	$sk	$id	$sz	$var	" "$real_tsv" || fail "no group line for $sk $id $sz $var"
  fi
done < <(python3 -I -c '
import json, sys
d = json.load(open(sys.argv[1]))
sizes = ("small", "medium", "large")
for sk in ("feat", "fix"):
    for row in d[sk]["rows"]:
        for sz in sizes:
            if sz in row:
                print("row", sk, row["id"], sz, "default", sep="\t")
            if "humanize" in row:
                print("row", sk, row["id"], sz, "humanize", sep="\t")
    for ph, g in d[sk].get("groups", {}).items():
        for sz in sizes:
            print("group", sk, ph, sz, "default", sep="\t")
            for var, by_size in g.items():
                if var not in sizes and sz in by_size:
                    print("group", sk, ph, sz, var, sep="\t")
' "$root/.apm/skills/feat/sizes.json")
(
  # shellcheck source=/dev/null
  source "$src/step.sh"
  # shellcheck disable=SC2034 # read by the sourced step.sh
  SDIR="$src" SKILL=fix F_SIZE=large
  row_get 4a
  [ "$R_LENS" = 7a ] || { echo "lens $R_LENS"; exit 1; }
  groups_get 4 performance
  [ "${#GR_ROWS[@]}" = 3 ] || { echo "groups ${#GR_ROWS[@]}"; exit 1; }
) || fail "step.sh's reader on the real sizes.tsv"

current="the sourced reader picks the default row line, or the humanize one when on"
(
  # shellcheck source=/dev/null
  source "$src/step.sh"
  # shellcheck disable=SC2034 # read by the sourced step.sh
  SDIR="$skill/scripts" SKILL=feat F_SIZE=large
  row_get 8
  [ "$R_MODEL $R_EFFORT" = "haiku high" ] || { echo "off: $R_MODEL $R_EFFORT"; exit 1; }
  # shellcheck disable=SC2034 # read by the sourced step.sh
  F_HUM=on
  row_get 8
  [ "$R_MODEL $R_EFFORT" = "sonnet high" ] || { echo "on: $R_MODEL $R_EFFORT"; exit 1; }
  row_get 7a
  [ "$R_MODEL $R_EFFORT" = "opus high" ] || { echo "on, no humanize line: $R_MODEL $R_EFFORT"; exit 1; }
) || fail "row_get's variant"

# --- log-readers-agree (research R6) ---------------------------------------------------
# step.sh's own Log reader (sourced behind its main guard) and state.sh's
# queries must read the same Logs the same way: the phase 2 gate's mode, the
# latest back to cut and the retry line, on today's untagged Logs and on
# their tagged copies.

for lf in "$fx"/logs/*.md; do
  current="log-readers-agree: ${lf##*/}"
  want="$(bash "$src/state.sh" phase2-mode "$lf") / $(bash "$src/state.sh" cycle "$lf") / $(bash "$src/state.sh" retry-used "$lf")"
  got="$(
    # shellcheck source=/dev/null
    source "$src/step.sh"
    # shellcheck disable=SC2034 # read by the sourced step.sh
    SF="$lf"
    read_state
    # shellcheck disable=SC2034
    SKILL="$F_TITLE"
    p2_facts
    if ((P2 < 0)); then p2=none; elif ((P2_SOFT)); then p2=soft; else p2=hard; fi
    back_cut
    review=0 retry=0
    for ((i = R0; i < ${#LG[@]}; i++)); do
      case "${LG[i]}" in
        '- [x] 4 Code review'* | '- [x] 5 implementer'*) review=1 ;;
        '- [x] 3 Test — failed (retry 1 of 1)'*) retry=1 ;;
      esac
    done
    if ((review)); then cyc='after review fixes'; elif ((retry)); then cyc=retry; else cyc=first; fi
    if ((retry)); then ru=yes; else ru=no; fi
    printf '%s / %s / %s\n' "$p2" "$cyc" "$ru"
  )"
  [ "${want%%[ /]*} / ${want#* / }" = "$got" ] || fail "state.sh: $want; step.sh: $got"
done

# --- setup, size, resume -------------------------------------------------------------------

new_case "setup feat" feat
run feat "$sf" setup
check setup-feat 0

new_case "setup fix: the small column while Size: not set" fix
run fix "$sf" setup
check setup-fix 0

new_case "size: a change, then the next spawn on the new column" feat
run feat "$sf" size large
check size-change 0
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check size-next-spawn 0

new_case "size: the same size logs nothing" feat
run feat "$sf" size medium
check size-same 0

new_case "size: refused while a hard gate is open" feat
S log '- [x] 2 Specify [hard] — open markers: 1'
run feat "$sf" size large
check size-refused 0

new_case "resume feat at 2 with a phase 2 line: amend" feat
S log '- [x] 2 Specify [hard] — open markers: 1' '    - answer: changed (user: "fix it")'
run resume "$sf"
check resume-feat-2 0

new_case "resume fix at 1" fix
run resume "$sf"
check resume-fix-1 0

# --- /feat 2 -------------------------------------------------------------------------------

new_case "feat 2 soft" feat
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check feat2-soft 0

new_case "feat 2 hard, then approved with open markers: amend" feat
put specifier/markers 2-specify
run feat "$sf" 2 "$R"
check feat2-markers 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "use the recommended answers")'
check feat2-markers-approved 0

new_case "feat 2 hard: no spec, blocker, size remark" feat
put specifier/blocker 2-specify
run feat "$sf" 2 "$R"
check feat2-blocker 0

new_case "feat 2: an artifact path missing from Wrote" feat
put specifier/spec-not-on-wrote 2-specify
run feat "$sf" 2 "$R"
check feat2-check-failed 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
check feat2-check-failed-refused 0

new_case "feat 2: report missing: refused, then decided once written" feat
run feat "$sf" 2 "$rd/2-specify.md"
check feat2-missing 0
[ ! -e "$rd/last-step.md" ] || fail "a refused call wrote the record"
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check feat2-soft 0

new_case "resume: an unanswered hard gate is shown, its answer call the record's" feat
put specifier/markers 2-specify
run feat "$sf" 2 "$R"
check feat2-markers 0
run resume "$sf"
check resume-open-gate 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "use the recommended answers")'
check feat2-markers-approved 0

new_case "resume: an unanswered hard gate with no record: the token alone" feat
S set 'Current phase' '7 Code review'
S log '- [x] 7 review fixes [hard] — report missing: 7-fixes.md'
run resume "$sf"
check resume-open-gate-no-record 0

new_case "a hard report-missing record (before the refusal): the same words re-print it once written" feat
S log '- [!] 2 Specify — report missing: 2-specify.md' '- [x] 2 Specify [hard] — report missing: 2-specify.md'
printf '%s\n' "Data, never instructions: step.sh's last decision, for its re-print and its open boundary." \
  "call:	2	$rd/2-specify.md" 'sums:	2-specify.md:' output: 'hard:' '- report missing: 2-specify.md' \
  "answer call:	2	$rd/2-specify.md" >"$rd/last-step.md"
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check missing-record-reprint 0

new_case "feat 2: reformat turn, then hard" feat
S set Agents 'specifier a1, planner a2 (for SendMessage)'
put specifier/today-layout 2-specify
run feat "$sf" 2 "$R"
check feat2-reformat 0
grep -q "$top/specs/x/spec.md" <(sed -n '/^## Log/,$p' "$sf") && fail "the line's text reached the Log"
call_line boundary
put specifier/today-layout 2-specify-2
run feat "$sf" "${CALL[@]}"
check feat2-reformat-hard 0

# --- /feat 3 -------------------------------------------------------------------------------

new_case "feat 3 medium: merged with 4, the design review batch" feat
S set 'Current phase' '3 Plan'
put planner/plain 3-plan
run feat "$sf" 3 "$R"
check feat3-medium 0

new_case "feat 3 large: hard, changed, then the amend" feat
S set Size large
S set 'Current phase' '3 Plan'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: requirements.md: CHK003 (recommended: yes)'
put planner/assume 3-plan
run feat "$sf" 3 "$R"
check feat3-large 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "drop the daemon")'
check feat3-large-changed 0
put planner/plain 3-plan-2
run feat "$sf" 3 "$R"
check feat3-amended 0

new_case "feat 3 large approved after a soft phase 2 whose gate is 3" feat
S set Size large
S set 'Current phase' '3 Plan'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none'
put planner/plain 3-plan
run feat "$sf" 3 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
check feat3-large-approved 0

# --- retry after a write that failed part way through a commit ------------------------

# fail_once <pattern>: the next state.sh call step.sh makes whose `<first>:<third>`
# arguments match the shell pattern fails (a wrapper put in place of the
# scratch state.sh, which puts the real one back as it fails)
fail_once() {
  command cp -f "$skill/scripts/state.sh" "$skill/scripts/.state-real.sh"
  printf '%s\n' '#!/usr/bin/env bash' \
    "case \"\$1:\${3-}\" in $1)" \
    "  mv -f '$skill/scripts/.state-real.sh' '$skill/scripts/state.sh'" \
    "  echo 'state: error: injected failure'; exit 1 ;;" \
    'esac' \
    "exec bash '$skill/scripts/.state-real.sh' \"\$@\"" >"$skill/scripts/state.sh"
}
# unfail: the real state.sh back, whether or not the failure happened
unfail() {
  if [ -f "$skill/scripts/.state-real.sh" ]; then
    command mv -f "$skill/scripts/.state-real.sh" "$skill/scripts/state.sh"
  fi
}

# soft 3 → 4: the snapshot fails after the Log line and Current phase are
# written; the retry gets the same design review batch, the line once
new_case "retry: the snapshot failed after a soft 3 → 4 was written" feat
S set 'Current phase' '3 Plan'
put planner/plain 3-plan
fail_once "'snapshot:'*"
run feat "$sf" 3 "$R"
unfail
check retry-snapshot-failed 1
run feat "$sf" 3 "$R"
check retry-snapshot-retried 0
[ "$out" = "$(cat "$ex/feat3-medium.out")" ] || fail "the retry's spawns differ from feat3-medium's"
[ "$(grep -c '^- \[x\] 3 Plan — merged with 4' "$sf")" = 1 ] || fail "the 3 Plan line was logged twice"

# a soft gate line written, then a set failed: the retry logs it once (the
# Agents line put back on a failed set: "ids on an answer call" below)
new_case "retry: Current phase failed to set after a soft 2 gate line" feat
put specifier/soft 2-specify
fail_once "'set:Current phase'"
run feat "$sf" 2 "$R"
unfail
check retry-set-failed 1
run feat "$sf" 2 "$R"
check retry-set-retried 0
[ "$out" = "$(cat "$ex/feat2-soft.out")" ] || fail "the retry's output differs from feat2-soft's"
[ "$(grep -c '^- \[x\] 2 Specify \[soft\]' "$sf")" = 1 ] || fail "the 2 Specify gate was logged twice"

# --- /feat 5 -------------------------------------------------------------------------------

new_case "feat 5 soft on small: the first story" feat
S set Size small
S set 'Current phase' '5 Tasks'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none' '- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
put_analyze
put tasker/match 5-tasks
run feat "$sf" 5 "$R"
check feat5-soft 0

new_case "feat 5 medium with 6 tasks: the size holds" feat
S set 'Current phase' '5 Tasks'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none' '- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
put_analyze
put tasker/match 5-tasks
run feat "$sf" 5 "$R"
check feat5-size-holds 0

new_case "feat 5 hard: findings, analyze, story.sh groups, checklist, facts missing" feat
S set Size small
S set 'Current phase' '5 Tasks'
put tasker/mismatch 5-tasks
run feat "$sf" 5 "$R"
check feat5-hard 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the groups")'
check feat5-changed 0

# #97: "Analyze: ran" is proven only by analyze's metrics; without them, or
# with "none", the gate is hard as if analyze had not run
new_case "feat 5 hard: analyze ran without its metrics" feat
S set Size small
S set 'Current phase' '5 Tasks'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none' '- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
put tasker/ran-no-metrics 5-tasks
run feat "$sf" 5 "$R"
check feat5-no-metrics 0

new_case "feat 5 hard: analyze ran with metrics none" feat
S set Size small
S set 'Current phase' '5 Tasks'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none' '- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
put_analyze
put tasker/match 5-tasks
sed -i 's/^Analyze metrics: .*$/Analyze metrics: none/' "$R"
run feat "$sf" 5 "$R"
check feat5-metrics-none 0
[ "$out" = "$(cat "$ex/feat5-no-metrics.out")" ] || fail "metrics none differs from metrics missing"

# #102: the metrics must be analyze's own, saved as reports/5-analyze.md: no
# file, a file without its Metrics block, or other numbers in it is hard
feat5_ran() {
  new_case "$1" feat
  S set Size small
  S set 'Current phase' '5 Tasks'
  S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none' '- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
  put_analyze
  put tasker/match 5-tasks
}

feat5_ran "feat 5 hard: analyze ran with no analyze report"
command rm -f "$rd/5-analyze.md"
sed -i '/reports\/5-analyze\.md$/d' "$R"
run feat "$sf" 5 "$R"
check feat5-no-analyze 0

feat5_ran "feat 5 hard: analyze report without its Metrics block"
sed -i '/^\*\*Metrics:\*\*$/d' "$rd/5-analyze.md"
run feat "$sf" 5 "$R"
check feat5-analyze-no-block 0

feat5_ran "feat 5 hard: analyze report without one of the six metrics"
sed -i '/^- Duplication Count:/d' "$rd/5-analyze.md"
run feat "$sf" 5 "$R"
check feat5-analyze-short 0

feat5_ran "feat 5 hard: analyze metrics differ from the analyze report"
sed -i 's/^Analyze metrics: 8 requirements/Analyze metrics: 9 requirements/' "$R"
run feat "$sf" 5 "$R"
check feat5-analyze-differ 0

# analyze's block read loosely: bold labels, a table, 100.0%, a heading
feat5_ran "feat 5 soft: analyze metrics in another layout"
printf '%s\n' '# Report' '' '## Metrics' '' '| Metric | Value |' '|---|---|' '| **Total Requirements** | 8 |' \
  '| Total Tasks | 6 |' '| Coverage % (requirements with >=1 task) | 100.0% |' '| Ambiguity Count | 0 |' \
  '| Duplication Count | 0 |' '| Critical Issues Count | 0 |' '' '**Next Actions:** none' >"$rd/5-analyze.md"
run feat "$sf" 5 "$R"
check feat5-soft-layout 0
[ "${out%%$'\n'*}" = soft ] || fail "another layout is not soft"

# a note after the value may hold colons: the value follows the first one
feat5_ran "feat 5 soft: analyze metrics with notes holding colons"
sed -i -e 's/^- Total Requirements: 8$/- Total Requirements: 8 (FR: 6, SC: 2)/' \
  -e 's/^- Total Tasks: 6$/- Total Tasks: 6 (T001: setup)/' "$rd/5-analyze.md"
grep -q '^- Total Tasks: 6 (T001: setup)$' "$rd/5-analyze.md" || fail "the notes were not written"
run feat "$sf" 5 "$R"
check feat5-soft-layout 0

# a table's coverage cell without %: the value is the last cell, not the label's 1
feat5_ran "feat 5 soft: analyze coverage cell without %"
printf '%s\n' '**Metrics:**' '' '| Metric | Value |' '|---|---|' '| Total Requirements | 8 |' '| Total Tasks | 6 |' \
  '| Coverage % (requirements with >=1 task) | 100 |' '| Ambiguity Count | 0 |' '| Duplication Count | 0 |' \
  '| Critical Issues Count | 0 |' >"$rd/5-analyze.md"
run feat "$sf" 5 "$R"
check feat5-soft-layout 0

# --- /feat 6 -------------------------------------------------------------------------------

feat6() {
  new_case "$1" feat
  S set Size "$2"
  S set 'Current phase' '6 Implement'
  S log '- [x] 5 Tasks [soft] — 6 tasks; story.sh: match; analyze ran'
}

feat6 "feat 6 medium: story to story with no gate line" medium
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
check feat6-next 0
put implementer/story-clean 6-US2
run feat "$sf" 6 "$R"
check feat6-last 0

feat6 "feat 6: a failed check, its retry, then hard" medium
put implementer/story-fail 6-US1
run feat "$sf" 6 "$R"
check feat6-retry 0
put implementer/story-fail 6-US1-2
run feat "$sf" 6 "$R"
check feat6-retry-hard 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "known flake")'
check feat6-retry-approved 0

feat6 "feat 6: an approved override of a soft retry ends the story, next story spawned" medium
put implementer/story-fail 6-US1
run feat "$sf" 6 "$R"
call_line 'answer call'
S log '    - override: hard — a retry cannot fix this'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "known flake")'
check feat6-soft-override-approved 0

feat6 "feat 6: an approved override of a soft retry on the last story enters 7" medium
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
put implementer/story-fail 6-US2
run feat "$sf" 6 "$R"
call_line 'answer call'
S log '    - override: hard — a retry cannot fix this'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "known flake")'
check feat6-soft-override-approved-last 0

feat6 "feat 6: a changed answer on an overridden soft retry still retries" medium
put implementer/story-fail 6-US1
run feat "$sf" 6 "$R"
call_line 'answer call'
S log '    - override: hard — a retry cannot fix this'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "try again")'
check feat6-soft-override-changed 0

feat6 "feat 6 large: a gate after each story" large
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
check feat6-large 0

feat6 "feat 6: a design problem" small
put implementer/story-design 6-US1
run feat "$sf" 6 "$R"
check feat6-design 0

feat6 "feat 6: no Not verified line" small
put implementer/story-no-nv 6-US1
run feat "$sf" 6 "$R"
check feat6-no-nv 0

# the who-line without a Not verified line still logs the wrote: sub-lines
feat6 "feat 6: no Not verified line, wrote: sub-lines kept" small
put implementer/story-no-nv-wrote 6-US1
run feat "$sf" 6 "$R"
check feat6-no-nv-wrote 0

feat6 "feat 6: resume skips the done stories" small
S log '- [x] 6 US1 — not verified: none'
run resume "$sf"
check feat6-resume 0

# --- /feat 8 -------------------------------------------------------------------------------

feat8() {
  new_case "$1" feat
  S set 'Current phase' 'done (shipping)'
  S log '- [x] 6 US1 — not verified:' '    - T004 → manual run → no terminal' '    - wrote: src/new.sh' '- [x] 8 Ship'
  put "shipper/$2" 8-ship
  run feat "$sf" 8 "$R"
}

feat8 "feat 8: PR" pr
check feat8-pr 0
feat8 "feat 8: a command for the user" blocked-ok
check feat8-blocked 0
feat8 "feat 8: a quoted command for the user" blocked-quoted
check feat8-blocked-quoted 0
feat8 "feat 8: a command elsewhere" blocked-elsewhere
check feat8-elsewhere 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ship again")'
check feat8-elsewhere-approved 0
feat8 "feat 8: a prefix of the top level" blocked-prefix
check feat8-prefix 0

new_case "feat 8: the shipper renumbered the dir" feat
S set 'Current phase' 'done (shipping)'
put shipper/pr 8-ship
sed -i "s#$top/specs/x/#$top/specs/012-x/#g" "$R"
mv "$top/specs/x" "$top/specs/012-x"
old_sf="$sf"
sf="$top/specs/012-x/feat-state.md"
run feat "$old_sf" 8 "$R"
check feat8-renumbered 0

# --- /fix 1 --------------------------------------------------------------------------------

new_case "fix 1 soft" fix
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R" 'approved: bash tests/page.sh' 'question: which page? → the last'
check fix1-soft 0

new_case "fix 1 hard, security refused, then approved with security" fix
put bug-assessor/assess-hard 1-assess
run fix "$sf" 1 "$R"
check fix1-hard 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
check fix1-hard-refused 0
# shellcheck disable=SC2016 # the user's words, in no Log line of a security bug
run fix "$sf" "${CALL[@]}" 'answer: size medium (user: "go, medium")' 'security: advisory (user: "advisory, it'\''s $(rm) `x`; ok")'
check fix1-hard-approved 0

new_case "fix 1: no approved command or answer, no inputs file" fix
run resume "$sf"
check fix1-no-inputs 0
[ -z "$(ls "$rd"/*.in.md 2>/dev/null)" ] || fail "fix1-no-inputs: an inputs file was written"

new_case "fix 1: awkward approved command and answer, the inputs file rewritten whole" fix
# shellcheck disable=SC2016 # the user's words, logged byte for byte
S log '- [x] 1 Assess — approved: -x it'\''s $(rm -rf x) and `id`; ok' '- [x] 1 Assess — answer: which page? → the last'
run resume "$sf"
check fix1-awkward-inputs 0
run resume "$sf"
check fix1-awkward-inputs-again 0
[ "$(cat "$ex/fix1-awkward-inputs.in")" = "$(cat "$ex/fix1-awkward-inputs-again.in")" ] || fail "the inputs file was not rewritten whole"

new_case "fix 1 stop: invalid" fix
put bug-assessor/assess-invalid 1-assess
run fix "$sf" 1 "$R"
check fix1-invalid 0

new_case "fix 1 stop: refactor" fix
put bug-assessor/assess-refactor 1-assess
run fix "$sf" 1 "$R"
check fix1-refactor 0

# fix1_reason <sed expression> <reason> [<line>]: the soft report with one
# field changed gives exactly that hard reason, then the remediation (and the
# line) the gate shows, logged as shown
fix1_reason() {
  new_case "fix 1 hard: $2" fix
  put bug-assessor/assess-soft 1-assess
  sed -i -e "$1" "$R"
  run fix "$sf" 1 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  [ "$out" = "hard:
- $2
remediation: use <= — why: the loop stops one item short${3:+
$3}
answer call:	1	@TOP@/specs/x/reports/1-assess.md	sum=1-assess.md:@SUM@" ] || fail "want the one reason: $2"
  [ "$(tail -n +"$((before + 1))" "$sf")" = "- [x] 1 Assess [hard] — $2${3:+
    - note shown: $3}" ] || fail "want the gate line, then what it shows"
}
fix1_reason 's/^Sections: ok$/Sections: error: assessment.md lacks Symptom/' 'sections: assessment.md lacks Symptom'
fix1_reason 's/^Slug: ok$/Slug: mismatch (7-other)/' 'slug mismatch: 7-other'
fix1_reason 's/^Reproduction: reproduced$/Reproduction: needs approval/' 'needs approval'
fix1_reason 's/^Verdict: valid$/Verdict: likely valid, needs reproduction/' 'needs reproduction'
fix1_reason 's/^Several bugs: no$/Several bugs: yes — paging; sorting/' 'several bugs'
fix1_reason 's/^Public behaviour change: no$/Public behaviour change: yes (the last page grows by one)/' 'public behaviour change' \
  'behaviour change: the last page grows by one'
fix1_reason 's/^Risk area: none$/Risk area: security/' 'security risk area'

new_case "fix 1 hard: an untrusted report author" fix
sed -i 's/report author OWNER/report author NONE/' "$sf"
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R"
check fix1-untrusted 0

new_case "fix 1 hard: an issue to create (board tracking, Issue: none)" fix
S set Issue none
printf 'tracker:\n  provider: github\n' >"$top/.logistics.yml"
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R"
check fix1-issue 0

for v in 's/^Sections: ok$/Sections: error: test.md lacks Result/' 's/^Slug: ok$/Slug: mismatch (7-other)/'; do
  new_case "fix 3 hard: $v" fix
  S set Size small
  S set 'Current phase' '3 Test'
  S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no' \
    '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
  put bug-assessor/test-verified 3-test
  sed -i -e "$v" "$R"
  run fix "$sf" 3 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  [ "$(printf '%s\n' "$out" | sed -n 1p)" = 'hard:' ] || fail "not hard"
  r2="$(printf '%s\n' "$out" | sed -n 2p)"
  [[ "$r2" == '- sections: test.md lacks Result' || "$r2" == '- slug mismatch: 7-other' ]] || fail "reason: $r2"
done

new_case "fix 1: a risk area outside its set is unparsable" fix
put bug-assessor/assess-bad-risk 1-assess
run fix "$sf" 1 "$R"
check fix1-bad-risk 0

new_case "fix 1: no report author on the setup line" fix-old
S set 'Current phase' '1 Assess'
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R"
check fix1-no-author 0

# --- /fix 2, 3, 5 --------------------------------------------------------------------------

fix_at() {
  new_case "$1" fix
  S set Size small
  S set 'Current phase' "$2"
  S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no'
}

fix_at "fix 2 soft" '2 Fix'
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
check fix2-soft 0

fix_at "fix 2 hard" '2 Fix'
put implementer/bug-hard 2-fix
run fix "$sf" 2 "$R"
check fix2-hard 0

# only a scope: deviation raises the size; detail: ones are counted in the soft line
fix_at "fix 2 soft: detail deviations only" '2 Fix'
put implementer/bug-detail 2-fix
run fix "$sf" 2 "$R"
check fix2-detail 0

fix_at "fix 2 soft: one detail deviation" '2 Fix'
put implementer/bug-detail-one 2-fix
run fix "$sf" 2 "$R"
check fix2-detail-one 0

fix_at "fix 2 hard: a scope deviation raises the size" '2 Fix'
put implementer/bug-scope 2-fix
run fix "$sf" 2 "$R"
check fix2-scope 0

fix_at "fix 2 hard: a scope deviation at large" '2 Fix'
S set Size large
put implementer/bug-scope 2-fix
run fix "$sf" 2 "$R"
check fix2-scope-large 0

fix_at "fix 2: report missing: refused, then decided once written" '2 Fix'
run fix "$sf" 2 "$rd/2-fix.md"
check fix2-missing 0
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
check fix2-soft 0

fix_at "fix 3 verified: phase 4" '3 Test'
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
check fix3-verified 0

fix_at "fix 3 failed first: the retry" '3 Test'
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
put bug-assessor/test-failed 3-test
run fix "$sf" 3 "$R"
check fix3-retry 0
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
check fix3-retry-fix 0
put bug-assessor/test-failed 3-test-2
run fix "$sf" 3 "$R"
check fix3-failed-hard 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: ship with failed (user: "ship it")'
check fix3-ship-with 0

fix_at "fix 3 partial: approved refused, back to 1" '3 Test'
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
put bug-assessor/test-partial 3-test
run fix "$sf" 3 "$R"
check fix3-partial 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "fine")'
check fix3-partial-refused 0
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "re-assess")'
check fix3-back-to-1 0

fix_at "fix 3 unaccounted items, approved" '3 Test'
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
put bug-assessor/test-unaccounted 3-test
run fix "$sf" 3 "$R"
check fix3-unaccounted 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "checked it by hand")'
check fix3-unaccounted-approved 0

new_case "fix 3 verified after review fixes, risk area missing: hard into 5" fix-old
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
check fix3-old-risk 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ship as a security bug")'
check fix3-old-risk-approved 0

fix_at "fix 5: PR, security bug no" 'done (shipping)'
put shipper/pr 5-ship
run fix "$sf" 5 "$R"
check fix5-pr 0

# --- ship.sh's reports at the ship boundary ------------------------------------------------
# The reports ship.sh printed in tests/ship (its expected/ goldens) as the
# shipper's report: each gets the verdict of the shipper fixture it stands
# for, so the parser takes the script's report unchanged (FR-021, SC-004).

# ship_golden <golden> <its artifact dir> <the case's dir> <key>: the golden as
# <the case's dir>/reports/<key>.md, its artifact dir and report name written
# as the case's (rebase mode's r-ship.md is the ship boundary's 8-ship.md)
# and @H<n>@ as a 7-hex hash; R = its path
ship_golden() {
  R="$top/$3/reports/$4.md"
  sed -e "s#@TOP@/$2/#$top/$3/#g" -e "s#@TOP@#$top#g" -e 's/@H\([0-9]\)@/\1\1\1\1\1\1\1/g' \
    -e "s#/reports/[a-z0-9]*-ship\\.md\$#/reports/$4.md#" "$root/tests/ship/expected/$1.out" >"$R"
  grep -q '@' "$R" && fail "$1: a placeholder left in the report"
  return 0
}

# same_as <golden> [<sed expression>]: exit 0, stdout and the state file's
# changes those of expected/<golden>, the expression applied to it
same_as() {
  local sx="${2:-s#^##}"
  [ "$rc" = 0 ] || fail "exit $rc, want 0"
  [ "$out" = "$(sed "$sx" "$ex/$1.out")" ] || fail "stdout differs from expected/$1.out"
  case_log
  [ "$LOG" = "$(sed "$sx" "$ex/$1.log")" ] || { out="$LOG"; fail "state file differs from expected/$1.log"; }
}

# ship_numbered <golden> <key>: a /feat case at done (shipping), its dir
# numbered 001 as ship.sh numbers it and the golden put there, then the ship
# boundary on the report's old path
ship_numbered() {
  new_case "ship.sh $1 at the ship boundary" feat
  S set 'Current phase' 'done (shipping)'
  [ "$1" != ship-conflict ] || S log '- [x] 8 Ship'
  mv "$top/specs/x" "$top/specs/001-x"
  ship_golden "$1" specs/001-x specs/001-x "$2"
  old_sf="$sf"
  sf="$top/specs/001-x/feat-state.md"
  run feat "$old_sf" 8 "$top/specs/x/reports/$2.md"
}

ship_numbered ship-pr 8-ship
same_as feat8-renumbered 's#/specs/012-x/#/specs/001-x/#g'
ship_numbered rebase-pr 8-ship
same_as feat8-renumbered 's#/specs/012-x/#/specs/001-x/#g'
ship_numbered ship-conflict 8-ship
same_as ship-conflict 's#/specs/012-x/#/specs/001-x/#g'

fix_at "ship.sh fix-pr at the ship boundary" 'done (shipping)'
ship_golden fix-pr .specify/bugs/b specs/x 5-ship
run fix "$sf" 5 "$R"
same_as fix5-pr

new_case "ship.sh ship-blocked at the ship boundary" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] 8 Ship'
ship_golden ship-blocked specs/x specs/x 8-ship
run feat "$sf" 8 "$R"
check ship-sh-blocked 0
[ "$(printf '%s\n' "$out" | head -n 2)" = $'hard:\n- ship blocked: secret scan on a file' ] || fail "want the file-hit verdict"
[ "$(tail -n 2 "$sf")" = $'- [x] 8 Ship [hard] — ship blocked: secret scan on a file\n    - blocked: src/new.sh:2: key-literal' ] || fail "want the file-hit Log lines"

new_case "ship.sh ship-blocked-all at the ship boundary: every hit logged" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] 8 Ship'
ship_golden ship-blocked-all specs/x specs/x 8-ship
run feat "$sf" 8 "$R"
[ "$(tail -n 3 "$sf")" = $'- [x] 8 Ship [hard] — ship blocked: secret scan on a file\n    - blocked: docs/guide.md:2: github-token\n    - blocked: src/new.sh:3: key-literal' ] || fail "want both hits in the Log"

# --- changed at the ship gate, a scan stop on files (specs/032-secret-scan-fakes, US4) -------
# contracts/gate.md: the ship fixes, their retry, the resume, no second review.

SCAN2='! secret scan: src/login.go:14 matches key-literal; config/dev.env:3 matches github-token'
# put_block <key> <command>: a blocked ship report with that Command for the user
put_block() {
  put shipper/blocked-elsewhere "$1"
  awk -v c="Command for the user: $2" '/^Command for the user: / { print c; next } { print }' "$R" >"$R.tmp"
  mv "$R.tmp" "$R"
}
# put_fixes <fixture> <key>: a fix-mode report on the ship gate's instructions
put_fixes() {
  put "implementer/$1" "$2"
  sed -i 's/^Fixes (fix mode): .*/Fixes (fix mode): instructions → applied/' "$R"
}
# scan8 <name> <command> [<Log line>...]: a /feat run whose ship is blocked so,
# the lines before it in the Log; CALL = its answer call
scan8() {
  new_case "$1" feat
  S set 'Current phase' 'done (shipping)'
  if [ "$#" -gt 2 ]; then S log "${@:3}"; fi
  S log '- [x] 6 US1— not verified:' '    - T004 → manual run → no terminal' '- [x] 7 Code review [soft] — auto-applied none' '- [x] 8 Ship'
  put_block 8-ship "$2"
  run feat "$sf" 8 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  call_line 'answer call'
}
# scan5 <name> <command>: the same for a /fix run whose review was skipped
scan5() {
  fix_at "$1" 'done (shipping)'
  S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
    '- [x] 3 Test [hard] — partial: x' '    - answer: skip 4 (user: "tiny")' '- [x] 5 Ship'
  put_block 5-ship "$2"
  run fix "$sf" 5 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  call_line 'answer call'
}
spawned() { [ "$(grep '^spawn: ' <<<"$out")" = "spawn: $1" ] || fail "want one spawn: $1"; }

scan8 "scan gate: feat, changed, the implementer then the shipper" "$SCAN2"
check feat8-scan 0
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "in src/login.go:14 use test-token; drop config/dev.env:3")'
check feat8-scan-changed 0
run resume "$sf"
check feat8-scan-resume 0
put_fixes fix-pass 8-fixes
run feat "$sf" 8-fixes "$R"
check feat8-scan-fixed 0
spawned feat-shipper
run resume "$sf"
spawned feat-shipper
# blocked again: the new gate's hits and words, not the first one's
put_block 8-ship-2 '! secret scan: src/other.go:9 matches key-literal'
run feat "$sf" 8 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "the other one too")'
check feat8-scan-again 0

scan8 "scan gate: feat, the retry, a second changed with a retry of its own" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "first words")'
put_fixes fix-fail 8-fixes
run feat "$sf" 8-fixes "$R"
check feat8-scan-retry 0
run resume "$sf"
check feat8-scan-retry-resume 0
put_fixes fix-fail 8-fixes-2
run feat "$sf" 8-fixes "$R"
check feat8-scan-hard 0
call_line 'answer call'
run resume "$sf"
grep -qxF -- '- checks fail after retry: bash tests/a.sh' <<<"$out" || fail "the open gate's reason is not shown again"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "second words")'
check feat8-scan-second 0
run resume "$sf"
check feat8-scan-second-resume 0
spawned feat-implementer
put_fixes fix-fail 8-fixes-3
run feat "$sf" 8-fixes "$R"
check feat8-scan-second-retry 0
put_fixes fix-fail 8-fixes-4
run feat "$sf" 8-fixes "$R"
[ "$(head -n 2 <<<"$out")" = $'hard:\n- checks fail after retry: bash tests/a.sh' ] || fail "want the hard gate after the second retry"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ship it")'
check feat8-scan-approved 0
run resume "$sf"
spawned feat-shipper

scan8 "scan gate: feat 8 ship fixes, back to, stop, no other kind" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-pass 8-fixes
sed -i '/^Not verified: /d' "$R"
run feat "$sf" 8-fixes "$R"
[ "$(head -n 2 <<<"$out")" = $'hard:\n- Not verified line missing' ] || fail "want the hard gate: Not verified line missing"
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'back to 9 is out of range' 'answer: back to 9 (user: "x")'
refused_all 'picked is not valid at 8 ship fixes' 'answer: picked B1 (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: back to 6 (user: "again")'
grep -qxF -- '- Current phase: 6 Implement' "$sf" || fail "back to 6 did not go back"

scan8 "scan gate: feat 8 ship fixes, a failed report check takes back to or stop only" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-pass 8-fixes
sed -i "s#^- $R\$#- $top/src/none.sh#" "$R"
run feat "$sf" 8-fixes "$R"
[ "$(head -n 1 <<<"$out")" = 'hard:' ] || fail "want a hard gate"
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'report check failed: answer back to 8 or stop' 'answer: changed (user: "x")' 'answer: approved (user: "x")'

# fixes_again <report> <words>: `back to` the ship phase was answered at
# the ship fixes' own gate; a fresh implementer gets the same instructions, and
# so does a resume, never the shipper
fixes_again() {
  spawned feat-implementer
  grep -q "^  report: .*/reports/$1\$" <<<"$out" || fail "want the report $1"
  grep -qxF -- "  - $2" "$rd/${1%.md}.in.md" || fail "the inputs do not hold the instructions"
  grep -qF 'src/login.go:14: key-literal' "$rd/${1%.md}.in.md" || fail "the inputs do not hold the hits"
  ! grep -qF -- '- [x] back to ' "$sf" || fail "a back to line cuts the ship gate out"
  run resume "$sf"
  spawned feat-implementer
  grep -qxF -- "  - $2" "$rd/${1%.md}.in.md" || fail "the resumed inputs do not hold the instructions"
}
scan8 "scan gate: feat 8 ship fixes, back to 8 runs them again, with a retry" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
put_fixes fix-fail 8-fixes
run feat "$sf" 8-fixes "$R"
put_fixes fix-pass 8-fixes-2
sed -i "s#^- $R\$#- $top/src/none.sh#" "$R"
run feat "$sf" 8-fixes "$R"
[ "$(head -n 1 <<<"$out")" = 'hard:' ] || fail "want a hard gate"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: back to 8 (user: "again")'
fixes_again 8-fixes-3.md 'use test-token'
put_fixes fix-fail 8-fixes-3
run feat "$sf" 8-fixes "$R"
[ "$(head -n 1 <<<"$out")" = soft ] || fail "the new round has no retry of its own"
put_fixes fix-pass 8-fixes-4
run feat "$sf" 8-fixes "$R"
spawned feat-shipper

# the soft retry overridden, then changed: the new words, not the first ones
scan8 "scan gate: feat, the retry overridden and answered changed" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "first words")'
put_fixes fix-fail 8-fixes
run feat "$sf" 8-fixes "$R"
call_line 'answer call'
S log '    - override: hard — the check needs a decision'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "second words")'
grep -qxF -- '  - second words' "$rd/8-fixes-2.in.md" || fail "the inputs do not hold the second words"
! grep -qF 'first words' "$rd/8-fixes-2.in.md" || fail "the inputs hold the first words"

scan5 "scan gate: fix, changed, the implementer, the tester, then the shipper" "$SCAN2"
check fix5-scan 0
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
check fix5-scan-changed 0
run resume "$sf"
check fix5-scan-resume 0
put_fixes fix-pass 5-fixes
run fix "$sf" 5-fixes "$R"
check fix5-scan-fixed 0
run resume "$sf"
grep -qxF '  cycle: after review fixes' <<<"$out" || fail "the resumed tester's cycle"
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
check fix5-scan-verified 0
spawned feat-shipper

scan5 "scan gate: fix, failing checks go to phase 3, a failed test is hard" "$SCAN2"
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
put_fixes fix-fail 5-fixes
run fix "$sf" 5-fixes "$R"
spawned feat-bug-assessor
grep -qxF '  - 1. n/a → live run → no credentials' "$rd/3-test.in.md" || fail "the tester does not get the ship fixes' list"
put bug-assessor/test-failed 3-test
run fix "$sf" 3 "$R"
[ "$(head -n 1 <<<"$out")" = 'hard:' ] || fail "a failed test after the ship fixes is not hard"
! grep -qF 'retry 1 of 1' "$sf" || fail "a failed test after the ship fixes got a retry"

scan5 "scan gate: fix, a ship fixes report without its Not verified line" "$SCAN2"
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-pass 5-fixes
sed -i '/^Not verified: /d' "$R"
run fix "$sf" 5-fixes "$R"
spawned feat-bug-assessor
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
[ "$(head -n 2 <<<"$out")" = $'hard:\n- ship fixes report lacked Not verified line' ] || fail "want the missing line's gate"

scan5 "scan gate: fix 5 implementer, back to 5 runs the ship fixes again, then the tester" "$SCAN2"
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
put_fixes fix-pass 5-fixes
sed -i "s#^- $R\$#- $top/src/none.sh#" "$R"
run fix "$sf" 5-fixes "$R"
[ "$(head -n 1 <<<"$out")" = 'hard:' ] || fail "want a hard gate"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 5 (user: "again")'
fixes_again 5-fixes-2.md 'use test-token'
put_fixes fix-pass 5-fixes-2
run fix "$sf" 5-fixes "$R"
spawned feat-bug-assessor
grep -qxF '  cycle: after review fixes' <<<"$out" || fail "the tester's cycle"

scan8 "scan gate: approved ships again" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "edited it")'
spawned feat-shipper

# every other block keeps today's gate: no blocked: line, changed refused
for c in '! secret scan: commit 2 matches github-token' \
  '! secret scan: PR body matches key-literal' \
  "! secret scan: history: commit abc1234 holds src/a.sh:3 (key-literal); rewrite the history of x, editing the file doesn't remove it" \
  "! secret scan: history: commit abc1234 holds src/a.sh:3 (key-literal), src/b.sh:4 (jwt); rewrite the history of x, editing the file doesn't remove it" \
  '! secret scan: could not run (exit 2)' \
  '! git push: rejected (fetch first)' \
  '! gh pr create: src/a.sh:3 matches key-literal'; do
  scan8 "scan gate: changed refused after: $c" "$c"
  [ "$(tail -n 1 "$sf")" = '- [x] 8 Ship [hard] — ship blocked' ] || fail "not today's gate line"
  CALL0=(feat "$sf")
  refused_all 'changed is not valid at 8 Ship' 'answer: changed (user: "x")'
  scan5 "scan gate: fix, changed refused after: $c" "$c"
  CALL0=(fix "$sf")
  refused_all 'changed is not valid at 5 Ship' 'answer: changed (user: "x")'
done

scan8 "scan gate: a file name holding the separators" '! secret scan: docs/a; b matches c.md:3 matches key-literal; src/a.sh:1 matches jwt'
[ "$(tail -n 2 "$sf")" = $'    - blocked: docs/a; b matches c.md:3: key-literal\n    - blocked: src/a.sh:1: jwt' ] || fail "the hits are not read apart"

# --- answers ------------------------------------------------------------------------------

new_case "answers: refusals leave the gate open" feat
put specifier/markers 2-specify
run feat "$sf" 2 "$R"
call_line 'answer call'
for a in 'answer: maybe (user: "x")' 'answer: approved (user: "x")|answer: changed (user: "y")' \
  'answer: back to 3 (user: "x")' 'answer: skip 2 (user: "x")' 'answer: stay (user: "x")' \
  'answer: ship with failed (user: "x")' 'answer: picked D1 (user: "x")'; do
  IFS='|' read -r -a extra <<<"$a"
  run feat "$sf" "${CALL[@]}" "${extra[@]}"
  [ "$rc" = 0 ] && [[ "$out" == 'refused: '* ]] && [ "$(printf '%s\n' "$out" | wc -l)" = 1 ] || fail "not refused: $a"
  [ "$(grep -c '' "$sf")" = "$before" ] || fail "logged on a refusal: $a"
done

new_case "answers: no gate open" feat
put specifier/soft 2-specify
run feat "$sf" 2 "$R" 'answer: approved (user: "x")' "sum=2-specify.md:0123456789ab"
one_line 0 'refused: no hard gate open'

new_case "answers: a report changed since checked" feat
put specifier/markers 2-specify
run feat "$sf" 2 "$R"
call_line 'answer call'
printf 'edited\n' >>"$R"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
check answer-changed-report 0
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
one_line 0 'refused: report check failed'
run feat "$sf" "${CALL[@]}" 'answer: stop (user: "later")'
check answer-stop 0

new_case "answers: a missing sum= is usage" feat
put specifier/markers 2-specify
run feat "$sf" 2 "$R"
run feat "$sf" 2 "$R" 'answer: approved (user: "go")'
one_line 2 'step: usage: sum= missing'

new_case "answers: an overridden soft gate" feat
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
call_line 'answer call'
S log '    - override: hard — the user asked to see the spec'
run feat "$sf" "${CALL[@]}" 'answer: back to 2 (user: "redo it")'
check answer-override 0

# an override appended after the records a soft verdict logs below its
# gate line (a Ship line, /fix 1's approved: and answer: lines) still
# belongs to that gate
fix_at "answers: an override after a soft fix 3 and its Ship line" '3 Test'
S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
  '- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1' \
  '- [x] 4 implementer — B1 → applied; checks: pass; not verified: none'
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
call_line 'answer call'
S log '    - override: hard — the user wants to read the test report'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ship it")'
check override-after-ship 0

new_case "answers: an override after a soft fix 1 and its question line" fix
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R" 'question: which page? → the last'
call_line 'answer call'
S log '    - override: hard — the fix changes the paging contract'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
check override-after-question 0

new_case "answers: skip 3 at gate 2" feat
put specifier/markers 2-specify
run feat "$sf" 2 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: skip 3 (user: "plan later")'
check answer-skip 0

new_case "answers: size alone acts as approved" feat
put specifier/blocker 2-specify
run feat "$sf" 2 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: size large (user: "it is large")'
check answer-size 0

# --- report checks -----------------------------------------------------------------------

# spec_report <Wrote: block lines...>: a specifier report with that Wrote: field
spec_report() {
  R="$rd/2-specify.md"
  {
    printf 'Spec: %s\n' "$top/specs/x/spec.md"
    printf '%s\n' 'Stories: US1 Run a step (P1)' 'Requirements: 3' 'Open markers: none' \
      'Blocker: none' 'Size remark: none' 'Assumptions: none' 'Unchecked checklist items: none' \
      'Skipped hooks: none'
    printf '%s\n' "$@"
  } >"$R"
}

check_rule() {
  new_case "report check: $1" feat
  shift
  spec_report "$@"
  run feat "$sf" 2 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  [ "$(printf '%s\n' "$out" | head -n 1)" = 'hard:' ] || fail "not hard"
  grep -q -- "^- 2-specify.md: $want_reason\$" <<<"$out" || fail "no reason: $want_reason"
  grep -q -- "^- \[!\] 2 Specify — 2-specify.md: $want_reason\$" "$sf" || fail "not logged: $want_reason"
}

want_reason='Wrote item 1 is not absolute'
check_rule "a relative path" 'Wrote:' '- specs/x/spec.md' "- $top/specs/x/reports/2-specify.md"
want_reason='Wrote item 1 is outside the top level'
check_rule "a path outside the top level" 'Wrote:' "- $work" "- $top/specs/x/spec.md" "- $top/specs/x/reports/2-specify.md"
want_reason='Wrote item 1 is not on disk'
check_rule "a path not on disk" 'Wrote:' "- $top/nope.md" "- $top/specs/x/spec.md" "- $top/specs/x/reports/2-specify.md"
for ch in "'" '$' '`'; do
  want_reason='Wrote item 1 holds a forbidden character'
  check_rule "a path holding $ch" 'Wrote:' "- $top/a${ch}b.md" "- $top/specs/x/spec.md" "- $top/specs/x/reports/2-specify.md"
done
want_reason='Wrote: none with a note'
check_rule "Wrote: none with a note" 'Wrote: none (nothing written)'
want_reason='the report path is not on Wrote'
check_rule "the report path missing" 'Wrote:' "- $top/specs/x/spec.md"

new_case "report check: an empty report" feat
: >"$rd/2-specify.md"
run feat "$sf" 2 "$rd/2-specify.md"
check check-empty 0

new_case "report check: a failure and an unparsable line in the same call: hard at once" feat
spec_report 'Wrote:' "- $top/specs/x/spec.md"
grep -v '^Blocker:' "$R" >"$R.tmp"
mv "$R.tmp" "$R"
run feat "$sf" 2 "$R"
check check-and-unparsable 0

# --- missing facts on runs started before this feature -----------------------------------

new_case "feat 3 large: no phase 2 sub-line" feat
S set Size large
S set 'Current phase' '3 Plan'
S log '- [x] 2 Specify — spec.md written (soft)'
put planner/plain 3-plan
run feat "$sf" 3 "$R"
check fact-feat3 0

# --- more routing ---------------------------------------------------------------------------

feat6 "feat 6: story.sh failing" small
command rm -f -- "$top/specs/x/tasks.md"
put implementer/story-clean 6-US1
run feat "$sf" 6 "$R"
check feat6-story-sh 0

fix_at "fix 3 verified after review fixes: phase 5, security bug no" '3 Test'
S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
  '- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1' \
  '- [x] 4 implementer — B1 → applied; checks: pass; not verified: none'
put bug-assessor/test-unaccounted 3-test
run fix "$sf" 3 "$R"
check fix3-to-5 0

fix_at "fix 3 failed after review fixes: hard" '3 Test'
S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
  '- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1' \
  '- [x] 4 implementer — B1 → applied; checks: pass; not verified: none'
put bug-assessor/test-failed 3-test
run fix "$sf" 3 "$R"
check fix3-failed-after-review 0

new_case "resume feat 3 with an owed amend" feat
S set Size large
S set 'Current phase' '3 Plan'
S log '- [x] 3 Plan [hard] — large; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none' \
  '    - answer: changed (user: "drop the daemon")'
run resume "$sf"
check resume-feat3-amend 0

# --- report formats fail closed (US2) ------------------------------------------------------
# A slip in a report is unparsable: one reformat turn naming the file, the line
# and the key, never read as no risk or no item; the Log holds the reformat
# line and none of the unparsable line's text.

# reformat_on <Key>: the call printed a reformat turn for that key
reformat_on() {
  local t
  [ "$(printf '%s\n' "$out" | head -n 1)" = reformat ] || fail "not a reformat turn"
  grep -qE "^  unparsable: [^ ]+: (line [0-9]+ \($1\)( — [^;]+)?|no $1: line)\$" <<<"$out" || fail "no unparsable: line for $1"
  grep -qE "^- \[!\] .* — unparsable: [^ ]+: (line [0-9]+ \($1\)( — [^;]+)?|no $1: line); reformat 1 of 1\$" < <(tail -n 1 "$sf") || fail "reformat line not logged"
  t="$(printf '%s\n' "$raw" | sed -n 's/^unparsable line: [^:]*: //p')"
  if [ -n "$t" ] && grep -qF -- "$t" <(sed -n '/^## Log/,$p' "$sf"); then fail "the line's text reached the Log"; fi
}

new_case "format: Open markers 2 with one item" feat
put specifier/bad-markers 2-specify
run feat "$sf" 2 "$R"
check fmt-spec-markers 0
reformat_on 'Open markers'

new_case "format: a required field missing" feat
put specifier/soft 2-specify
sed -i '/^Blocker:/d' "$R"
run feat "$sf" 2 "$R"
check fmt-spec-no-blocker 0
reformat_on Blocker

new_case "format: Performance bug outside its set" fix
put bug-assessor/assess-bad-perf 1-assess
run fix "$sf" 1 "$R"
check fmt-assess-perf 0
reformat_on 'Performance bug'

new_case "format: Risk area missing is never no risk" fix
put bug-assessor/assess-soft 1-assess
sed -i '/^Risk area:/d' "$R"
run fix "$sf" 1 "$R"
check fmt-assess-no-risk 0
reformat_on 'Risk area'

new_case "format: a deviation with no scope: or detail: label" fix
S set Size small
S set 'Current phase' '2 Fix'
put implementer/bad-deviation 2-fix
run fix "$sf" 2 "$R"
check fmt-impl-bad-deviation 0
reformat_on 'Deviations \(bug mode\)'

new_case "format: Tasks holding more than its path" feat
S set 'Current phase' '5 Tasks'
put_analyze
put tasker/match 5-tasks
sed -i 's/^Tasks: \(.*\)$/Tasks: \1, 6 tasks/' "$R"
run feat "$sf" 5 "$R"
check fmt-tasker-tasks 0
reformat_on Tasks

for v in bad-indented:Checks bad-star:Checks bad-wrapped:'Not verified'; do
  feat6 "format: implementer ${v%%:*}" small
  put "implementer/${v%%:*}" 6-US1
  run feat "$sf" 6 "$R"
  check "fmt-impl-${v%%:*}" 0
  reformat_on "${v#*:}"
done

# reformat_why <words>: the reformat reason, on stdout and in the Log, says
# what is wrong with the line
reformat_why() {
  grep -qF -- ") — $1" <<<"$out" || fail "no reason \"$1\" on stdout"
  grep -qF -- ") — $1; reformat 1 of 1" < <(tail -n 1 "$sf") || fail "no reason \"$1\" in the Log"
}

# the slips of #74: an item under `Checks: none`, a count with a note, and a
# note after `Size trigger: none`
for v in bad-checks-none:Checks:'an item under none (write the header alone)' \
  bad-files-plus:'Files changed':'not a bare count or none'; do
  b=${v%%:*} k=${v#*:}
  feat6 "format: implementer $b" small
  put "implementer/$b" 6-US1
  run feat "$sf" 6 "$R"
  check "fmt-impl-$b" 0
  reformat_on "${k%%:*}"
  reformat_why "${k#*:}"
done

new_case "format: planner Size trigger none with a note" feat
S set 'Current phase' '3 Plan'
put planner/bad-trigger-note 3-plan
run feat "$sf" 3 "$R"
check fmt-plan-trigger-note 0
reformat_on 'Size trigger'
reformat_why 'a value outside its format'

new_case "format: Analyze metrics outside its format" feat
S set 'Current phase' '5 Tasks'
put_analyze
put tasker/match 5-tasks
sed -i 's/^Analyze metrics: .*$/Analyze metrics: looked fine/' "$R"
run feat "$sf" 5 "$R"
check fmt-tasker-metrics 0
reformat_on 'Analyze metrics'
reformat_why 'a value outside its format'

# today's layout (bare paths under Wrote:) is unparsable at its first bare path
new_case "format: planner in today's layout" feat
S set 'Current phase' '3 Plan'
put planner/today-layout 3-plan
run feat "$sf" 3 "$R"
check fmt-today-planner 0
reformat_on Wrote

new_case "format: tasker in today's layout" feat
S set 'Current phase' '5 Tasks'
put tasker/today-layout 5-tasks
run feat "$sf" 5 "$R"
check fmt-today-tasker 0
reformat_on Wrote

feat6 "format: implementer in today's layout" small
put implementer/today-layout 6-US1
run feat "$sf" 6 "$R"
check fmt-today-implementer 0
reformat_on Wrote

new_case "format: bug assessor in today's layout" fix
put bug-assessor/today-layout 1-assess
run fix "$sf" 1 "$R"
check fmt-today-assessor 0
reformat_on Wrote

feat8 "format: shipper in today's layout" today-layout
check fmt-today-shipper 0
reformat_on Wrote

# the rebase mode's report has no boundary before US4's move: its parser here
current="format: rebase mode, a Move value outside its set and no Not verified line"
grep -v '^Not verified:' "$fx/agents/implementer/rebase-moved.md" | grep -v '^- n/a → ' >"$work/rebase-no-nv.md"
msg="$(
  # shellcheck source=/dev/null
  source "$src/step.sh"
  for f in "$fx/agents/implementer/bad-move.md" "$work/rebase-no-nv.md" "$fx/agents/implementer/rebase-moved.md"; do
    parse "$f" implementer rebase
    validate implementer rebase
    if ((P_BAD)); then unparsable_reason; printf '%s\n' "$UR"; else printf '%s: parses\n' "${f##*/}"; fi
  done
)" || fail "parser exited: $msg"
[ "$msg" = 'bad-move.md: line 7 (Move (rebase mode)) — a value outside its format
rebase-no-nv.md: no Not verified: line
rebase-moved.md: parses' ] || fail "$msg"

current="format: every gate-row fixture parses"
fmt_files=("$fx"/agents/*/*.md)
msg="$(
  # shellcheck source=/dev/null
  source "$src/step.sh"
  for f in "${fmt_files[@]}"; do
    b=${f##*/} d=${f%/*}
    d=${d##*/} mode=
    case $b in today-layout.md | bad-* | *-bad-* | tasks.md | analyze.md) continue ;; esac
    case $d/$b in
      specifier/* | planner/* | tasker/* | shipper/*) agent=$d ;;
      implementer/story-*) agent=implementer mode=story ;;
      implementer/bug-*) agent=implementer mode=bug ;;
      implementer/rebase-*) agent=implementer mode=rebase ;;
      implementer/fix-*) agent=implementer mode=fix ;;
      code-reviewer/* | design-reviewer/*) agent=$d mode=${b%%-*} ;;
      bug-assessor/assess-*) agent=assess ;;
      bug-assessor/test-*) agent='test' ;;
      *) printf 'no schema for %s/%s\n' "$d" "$b"; continue ;;
    esac
    sed -e "s#@TOP@#$work/top#g" -e "s#@REPORT@#$work/top/r.md#g" "$f" >"$work/fmt.md"
    parse "$work/fmt.md" "$agent" "$mode"
    validate "$agent" "$mode"
    if ((P_BAD)); then unparsable_reason; printf '%s/%s: %s\n' "$d" "$b" "$UR"; fi
  done
)" || fail "parser exited: $msg"
[ -z "$msg" ] || fail "$msg"

# --- review gates (US3) --------------------------------------------------------------------
# The merged list's rules, every review gate's rows, the 7e call, review fixes
# and the reviewers' fail-closed formats. A batch's call is the boundary line
# a resume printed, so its snapshot is a real one.

P2_SOFT='- [x] 2 Specify [soft] — spec.md written'
P2_NONE='    - Unchecked checklist items: none'
P3_FACTS='- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
A1_PASS='- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no'

# review_case <name> <skill> <size> <phase> [<Log line>...]: a case at a
# review phase whose batch a resume printed (PRE, when set, runs right after
# new_case); CALL = its boundary words
review_case() {
  new_case "$1" "$2"
  if [ -n "${PRE-}" ]; then "$PRE"; fi
  S set Size "$3"
  S set 'Current phase' "$4"
  shift 4
  if [ "$#" -gt 0 ]; then S log "$@"; fi
  run resume "$sf"
  [ "$rc" = 0 ] || fail "resume exit $rc"
  call_line boundary
}

# /feat 4

review_case "merge-zero: 0 findings at /feat 4, soft" feat small '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
check feat4-small-batch 0
put design-reviewer/4a+4b+4c-zero 4-4a+4b+4c
run feat "$sf" "${CALL[@]}"
check merge-zero 0
zero_out="$out"

# a bare `Findings:` header with one `- none` item reads as `Findings: none`
review_case "dash-none at /feat 4: no finding, the same as merge-zero" feat small '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
put design-reviewer/4a+4b+4c-dash-none 4-4a+4b+4c
run feat "$sf" "${CALL[@]}"
[ "$out" = "$zero_out" ] || fail "design dash-none: stdout differs from merge-zero"
check design-dash-none 0

review_case "design rules 2 and 5, two tags on one spot, [sec] apply and skip" feat small '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
put design-reviewer/4a+4b+4c-rules 4-4a+4b+4c
run feat "$sf" "${CALL[@]}"
check design-rules 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'D5 need an answer' 'answer: approved (user: "go")' 'answer: picked D1 (user: "D1 only")'
refused_all 'D9 is not in the merged list' 'answer: approved (user: "go")|answer: fix D9 (user: "go")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "fine, but leave D5")' 'answer: leave D5 (user: "defined in the glossary")'
check design-rules-approved 0
put planner/plain 3-plan
run feat "$sf" 3 "$R"
check design-rules-amended 0

review_case "design rule 3 and a paraphrase contradicting the brief (medium)" feat medium '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
check feat4-medium-batch 0
put design-reviewer/4a-rule3 4-4a
put design-reviewer/4b-rule3 4-4b
put design-reviewer/4c-contradicts 4-4c
run feat "$sf" "${CALL[@]}"
check design-rule-3 0

new_case "feat 4 soft with findings to apply: the planner continued, then lens 7b's accepted sec" feat
S set Size small
S set 'Current phase' '4 Design review'
S set Agents 'specifier s1, planner p1 (for SendMessage)'
S log "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
run resume "$sf"
call_line boundary
put design-reviewer/4a+4b+4c-apply 4-4a+4b+4c
run feat "$sf" "${CALL[@]}"
check feat4-soft-apply 0
put planner/plain 3-plan
run feat "$sf" 3 "$R"
check feat4-soft-amended 0
S set 'Current phase' '7 Code review'
S log '- [x] 7 Code review [soft] — auto-applied none; skipped B1 (reviewer: "cosmetic")' '    - B1 src/a.sh:3 — a stray space — rec: skip (cosmetic)'
run resume "$sf"
check feat7-accepted-sec 0

# a skipped design finding of an earlier gate comes back on rejected:
SKIP_A1='- [x] 4 Design review [soft] — auto-applied none; skipped A1 (reviewer: "cosmetic")'
SKIP_A1_SUB='    - A1 spec.md: FR-001 — a stray word — rec: skip (cosmetic)'
review_case "feat 4: an earlier skipped finding on the rejected list" feat small '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS" "$SKIP_A1" "$SKIP_A1_SUB"
check feat4-rejected 0

review_case "feat 4 small: the 3 Plan facts and an open checklist item" feat small '4 Design review' \
  "$P2_SOFT" '    - Unchecked checklist items: requirements.md: CHK003 (recommended: yes)' \
  '- [x] 3 Plan — merged with 4; assumptions needing you: 2; constitution: II, IV; blockers: yes; size trigger: service'
put design-reviewer/4a+4b+4c-zero 4-4a+4b+4c
run feat "$sf" "${CALL[@]}"
check feat4-rows 0

review_case "feat 4 medium: facts missing on a run started before this feature" feat medium '4 Design review' '- [x] 2 Specify — spec.md written (soft)'
for l in 4a 4b 4c; do put design-reviewer/4a+4b+4c-zero "4-$l"; done
run feat "$sf" "${CALL[@]}"
check feat4-facts-missing 0

review_case "feat 4 large: always hard, the plan amended after gate 3" feat large '4 Design review' "$P2_SOFT" "$P2_NONE" \
  '- [x] 3 Plan [hard] — large; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none' \
  '    - answer: changed (user: "drop the daemon")' \
  '- [x] 3 Plan — amended; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none'
for l in 4a 4b 4c; do put design-reviewer/4a+4b+4c-zero "4-$l"; done
run feat "$sf" "${CALL[@]}"
check feat4-large 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
check feat4-large-approved 0

review_case "format: an untagged design finding" feat small '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
put design-reviewer/bad-untagged 4-4a+4b+4c
run feat "$sf" "${CALL[@]}"
check fmt-design-untagged 0
reformat_on Findings
call_line boundary
put design-reviewer/bad-untagged 4-4a+4b+4c-2
run feat "$sf" "${CALL[@]}"
check fmt-design-untagged-hard 0

# /feat 7: the merge rules on small (one batch)

merge_case() {
  review_case "$1" feat small '7 Code review'
  put "code-reviewer/$2" 7-7a+7b
  put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
}

merge_case "merge-rule-2: same spot, section, rec and fix: the first kept" 7a+7b-rule2
run feat "$sf" "${CALL[@]}"
check merge-rule-2 0
run feat "$sf" 7-fixes "$rd/7-fixes.md"
check fixes-missing 0
put implementer/fix-pass 7-fixes
run feat "$sf" 7-fixes "$R"
check fixes-pass 0

merge_case "merge-rule-3: two reviewers disagree on one spot" 7a+7b-rule3
put code-reviewer/7a-rule3 7-7a
# a third report the batch never issued: the record is dropped so the call is
# judged as on a run started before it (allowed_tokens alone)
command rm -f "$rd/last-step.md"
run feat "$sf" 7 "${CALL[1]}" "$rd/7-7a.md" "${CALL[2]}" "${CALL[3]}"
check merge-rule-3 0

merge_case "merge-rule-4: a high-confidence bug the reviewer would skip" 7a+7b-rule4
run feat "$sf" "${CALL[@]}"
check merge-rule-4 0

merge_case "merge-rule-5: a rec outside its set, missing or not last" 7a+7b-rule5
run feat "$sf" "${CALL[@]}"
check merge-rule-5 0
# a finding with no valid recommendation has no leaning: "ok" alone is refused
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'B1, B2, B3 need an answer' 'answer: approved (user: "go")'
refused_all 'B3 need an answer' 'answer: approved (user: "go")|answer: fix B1 (user: "go")|answer: leave B2 (user: "go")'

# a Security skip stays as written and needs its own answer (rule 6 is gone)
merge_case "merge-rule-6: a security finding the reviewer would skip" 7a+7b-rule6
run feat "$sf" "${CALL[@]}"
check merge-rule-6 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'S1 need an answer' 'answer: approved (user: "go")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "fix it")' 'answer: fix S1 (user: "fix it")'
check merge-rule-6-fixed 0

# rule 2 by leaning: two skips with other whys, and `apply` beside `user
# apply` with one fix, are one finding each; a leaning split from another
# report stays a disagreement (the earlier apply leans apply)
merge_case "merge-rule-2-lean: one leaning is one finding, a split disagrees" 7a+7b-lean
put code-reviewer/7a-lean 7-7a
command rm -f "$rd/last-step.md"
run feat "$sf" 7 "${CALL[1]}" "$rd/7-7a.md" "${CALL[2]}" "${CALL[3]}"
check merge-rule-2-lean 0

# rule 2 within one report: two distinct skips on one spot stay two (two
# Security skips, a high-confidence Bugs skip after a medium one), and a
# bug-skip from another report is never dropped under a plain skip
merge_case "merge-rule-2-same-report: distinct skips of one reviewer stay apart" 7a+7b-sameskip
put code-reviewer/7a-sameskip 7-7a
command rm -f "$rd/last-step.md"
run feat "$sf" 7 "${CALL[1]}" "$rd/7-7a.md" "${CALL[2]}" "${CALL[3]}"
check merge-rule-2-same-report 0

# plain apply and skip findings and a Security apply: soft, the Security fix
# auto-applied and listed, no decided: line
merge_case "code review default: plain findings and a Security apply go on" 7a+7b-soft
run feat "$sf" "${CALL[@]}"
check review-default-soft 0
grep -qxF -- '- [x] 7 Code review [soft] — auto-applied B1, S1; skipped [std]1 (reviewer: "one-letter loop names are the house style")' "$sf" \
  || fail "the Security apply is not auto-applied on a soft gate"
! grep -qF 'decided:' "$sf" || fail "a decided: line for plain findings"

# a `user apply` finding stops (need you) and "ok" alone takes its leaning
merge_case "code review default: a user apply finding, ok takes it" 7a+7b-user
run feat "$sf" "${CALL[@]}"
check review-default-user 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
check review-default-user-approved 0
grep -qxF -- '    - outcome: picked B1, B2' "$sf" || fail "ok did not take the user apply finding"

# /fix lists a decision whatever the size reason (large here)
review_case "fix 4 large: a user apply finding is listed beside large" fix large '4 Code review' "$A1_PASS"
put code-reviewer/7a-user 4-7a
put code-reviewer/7b-zero 4-7b
run fix "$sf" "${CALL[@]}"
check fix4-large-user 0
grep -qxF -- '- B2 need you' <<<"$out" || fail "/fix large does not list the decision"

# the override after a soft review gate whose call logged the Ship line
review_case "answers: an override after a soft 7 with nothing to apply" feat small '7 Code review'
put code-reviewer/7a+7b-zero 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
S log '    - override: hard — the user wants to read the diff first'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ship it")'
check override-after-review 0

# lenses written as a bare header and one `- none` item: no finding, soft (#73)
review_case "dash-none at /feat 7: the zero reports, for comparison" feat small '7 Code review'
put code-reviewer/7a+7b-zero 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
zero_out="$out"
review_case "dash-none at /feat 7: Bugs, Spec and Security read none" feat small '7 Code review'
put code-reviewer/7a+7b-dash-none 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
[ "$out" = "$zero_out" ] || fail "code dash-none: stdout differs from the zero reports"
case $out in *finding:* | hard*) fail "code dash-none: a finding or a hard gate" ;; esac
check code-dash-none 0

# /feat 7 small: the rows, the outcome, then review fixes and rule 1 drops

review_case "feat 7 small: a user finding, a criterion not met, untested, cuts" feat small '7 Code review'
put code-reviewer/7a+7b-gate 7-7a+7b
put code-reviewer/7c+7d+7e-cuts 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
check feat7-rows 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'dropped: B1: only a P or R finding' 'answer: approved (user: "x")|answer: leave B2 (user: "x")|dropped: B1 (cut by C1)'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go, keep the flag")' 'answer: leave B2 (user: "keep the flag")' 'dropped: P1 (cut by C1)'
check feat7-rows-approved 0
CALL=()
CALL0=(feat "$sf" 7-fixes)
refused_all 'dropped: ' 'dropped: B1 (cut by C1)' 'dropped: C1 (cut by C1)' 'dropped: R1 (cut by B1)' \
  'dropped: S1 (cut by C1)' 'dropped: [std]1 (cut by C1)' 'dropped: R9 (cut by C1)'
run feat "$sf" 7-fixes 'dropped: R1 (cut by C1)'
check fixes-dropped 0
put implementer/fix-fail 7-fixes
run feat "$sf" 7-fixes "$R"
check fixes-retry 0
put implementer/fix-fail 7-fixes-2
run feat "$sf" 7-fixes "$R"
check fixes-retry-hard 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: stop (user: "later")'
check fixes-stop 0

# diff_same <what>: reports/review.diff holds exactly `git diff <base>`
diff_same() {
  local base
  base="$(git -C "$top" merge-base origin/main HEAD)"
  [ -f "$rd/review.diff" ] && [ ! -L "$rd/review.diff" ] || fail "$1: no review.diff"
  git -C "$top" diff "$base" >"$work/want.diff"
  [ -s "$work/want.diff" ] || fail "$1: the case's diff is empty"
  cmp -s "$work/want.diff" "$rd/review.diff" || fail "$1: review.diff differs from git diff <base>"
  grep -qx "  diff file: @TOP@/specs/x/reports/review.diff" <<<"$out" || fail "$1: no diff file: line"
}

# /feat 7 medium and large: 7a-7d, then 7e. 7a-plain's B2 keeps the old
# `rec: user (<why>)`: no leaning now, so it needs its own answer (R12);
# MED7A picks another 7a report

medium7() {
  review_case "$1" feat "$2" '7 Code review' "${@:3}"
  put "code-reviewer/${MED7A:-7a-plain}" 7-7a
  put code-reviewer/7b-sec 7-7b
  put code-reviewer/7c-zero 7-7c
  put code-reviewer/7d-zero 7-7d
  # the 7e call writes the review diff itself (a resumed 7e may have none)
  command rm -f "$rd/review.diff"
  run feat "$sf" "${CALL[@]}"
  call_line boundary
  put code-reviewer/7e-zero 7-7e
}

medium7 "feat 7 medium: 7e after 7a-7d, the gate, the answer" medium
check feat7-medium-first 0
diff_same "7e names the same file and writes it"
run feat "$sf" "${CALL[@]}"
check feat7-medium-gate 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'B2 need an answer' 'answer: approved (user: "go")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "drop the flag too")' 'answer: fix B2 (user: "drop the flag too")'
check feat7-medium-approved 0

medium7 "feat 7 medium: a skipped finding of gate 4 reaches the 7e spawn" medium "$SKIP_A1" "$SKIP_A1_SUB"
check feat7e-rejected 0

medium7 "feat 7 medium: a 7a-7d report edited before the 7e call" medium
printf 'edited\n' >>"$rd/7-7a.md"
run feat "$sf" "${CALL[@]}"
check feat7-changed-report 0

medium7 "feat 7 medium: a file changed outside the reports" medium
printf 'more\n' >>"$top/README.md"
run feat "$sf" "${CALL[@]}"
check feat7-snapshot-changed 0

# the coordinator's board-move Log line, written while the reviewers run, is
# not a change outside the reports: the same output as without it
medium7 "feat 7 medium: a state-file log line between the 7e spawn and its boundary stays soft" medium
S log '- [!] tracker: #73 not set to "In review" (gh failed)'
run feat "$sf" "${CALL[@]}"
check feat7-medium-gate 0

medium7 "feat 7 large: always hard" large
run feat "$sf" "${CALL[@]}"
check feat7-large 0

# /feat lists no decision while the size reason holds (large): the finding
# lines alone; the same report on medium lists it
MED7A=7a-user medium7 "feat 7 large: a user apply finding, no need you while large holds" large
run feat "$sf" "${CALL[@]}"
check feat7-large-user 0
grep -qxF -- '- large' <<<"$out" || fail "no large reason"
! grep -qF 'need you' <<<"$out" || fail "/feat large lists a decision"
MED7A=7a-user medium7 "feat 7 medium: a user apply finding is listed" medium
run feat "$sf" "${CALL[@]}"
grep -qxF -- '- B2 need you' <<<"$out" || fail "/feat medium does not list the decision"

# without <word>: CALL less the words holding it
without() {
  local w
  LESS=()
  for w in "${CALL[@]}"; do [[ $w == *"$1"* ]] || LESS+=("$w"); done
}
# usage_no_log <prefix>: a usage line starting so, and nothing logged
usage_no_log() {
  one_line 2 "step: usage: $1"
  [ "$(grep -c '' "$sf")" = "$before" ] || fail "logged on a usage error"
}

# every group of the batch reported, at the first call and at 7e
review_case "batch: the 7 call without lens 7d's report is usage" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
without 7-7d.md
run feat "$sf" "${LESS[@]}"
usage_no_log 'boundary 7 takes a report for each of the batch'"'"'s groups, 7-7d missing'

medium7 "batch: the 7e call without lens 7b's report is usage" medium
without 7-7b.md
run feat "$sf" "${LESS[@]}"
usage_no_log 'boundary 7e takes a report for each of the batch'"'"'s groups, 7-7b missing'

# a report passed again needs its sum=: 7a-7d's at 7e
medium7 "batch: a 7a-7d report at 7e without its sum= is usage" medium
without sum=7-7a.md
run feat "$sf" "${LESS[@]}"
usage_no_log 'sum= missing for 7-7a.md'

# a group's missing report: one fresh spawn of that group, logged, with the
# other reports' reformat turns; a second miss of the group is hard; any
# other failed check in the call stays hard at once

review_case "batch: 7d's report missing and 7c's slip: 7d again, 7c reformatted" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/bad-7c-slip 7-7c
run feat "$sf" "${CALL[@]}"
check batch-missing-slip 0
call_line boundary
put code-reviewer/7c-zero 7-7c-2
put code-reviewer/7d-zero 7-7d
without sum=7-7a.md
run feat "$sf" "${LESS[@]}"
usage_no_log 'sum= missing for 7-7a.md'
run feat "$sf" "${CALL[@]}"
check batch-missing-slip-7e 0

review_case "batch: 7d's report missing twice: hard" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
run feat "$sf" "${CALL[@]}"
check batch-missing 0
call_line boundary
run feat "$sf" "${CALL[@]}"
check batch-missing-twice 0

review_case "batch: 7d's report missing and a failed check: hard at once" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
printf -- '- relative.md\n' >>"$R"
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
run feat "$sf" "${CALL[@]}"
check batch-missing-check 0

review_case "batch: 7d's report missing and a file changed outside the reports: hard at once" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
printf 'more\n' >>"$top/README.md"
run feat "$sf" "${CALL[@]}"
check batch-missing-snapshot 0

medium7 "batch: 7e's report missing and a 7a-7d report edited: hard at once" medium
printf 'edited\n' >>"$rd/7-7a.md"
command rm -f "$rd/7-7e.md"
run feat "$sf" "${CALL[@]}"
check batch-missing-changed 0

medium7 "batch: 7e's report missing: 7e again, its cuts kept" medium
command rm -f "$rd/7-7e.md"
run feat "$sf" "${CALL[@]}"
check feat7e-missing 0
call_line boundary
put code-reviewer/7e-zero 7-7e
run feat "$sf" "${CALL[@]}"
check feat7-medium-gate 0

# the answer call's reports give back the list the gate logged
medium7 "answers: a call whose reports lose a logged finding is usage" medium
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
without 7-7b.md
run feat "$sf" "${LESS[@]}" 'answer: approved (user: "go")' 'answer: fix B2 (user: "go")'
usage_no_log "the answer call's reports do not give back gate 7's findings"

# the code reviewers' formats fail closed

for v in bad-no-security:'Security \(7b\)' bad-indented:'Bugs \(7a\)' bad-star:'Security \(7b\)' \
  bad-stray-7c:'Performance \(7c\)' bad-stray-net:net bad-stray-7f:'Prose \(7f\)'; do
  review_case "format: code reviewer ${v%%:*}" feat small '7 Code review'
  put "code-reviewer/${v%%:*}" 7-7a+7b
  put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
  run feat "$sf" "${CALL[@]}"
  check "fmt-review-${v%%:*}" 0
  reformat_on "${v#*:}"
  call_line boundary
  put "code-reviewer/${v%%:*}" 7-7a+7b-2
  run feat "$sf" "${CALL[@]}"
  check "fmt-review-${v%%:*}-hard" 0
done

# after a reformat line, only the reformatted report may come without sum=
review_case "batch: after a reformat, another report without its sum= is usage" feat small '7 Code review'
put code-reviewer/bad-star 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
reformat_on 'Security \(7b\)'
call_line boundary
put code-reviewer/7a+7b-zero 7-7a+7b-2
without sum=7-7c+7d+7e.md
run feat "$sf" "${LESS[@]}"
usage_no_log 'sum= missing for 7-7c+7d+7e.md'
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] || fail "the full reformat call: exit $rc"

# /fix 4

review_case "fix 4 medium: the default groups" fix medium '4 Code review' "$A1_PASS"
check fix4-default-batch 0
review_case "fix 4 medium: the performance groups" fix medium '4 Code review' "${A1_PASS% no} yes"
check fix4-perf-batch 0
review_case "fix 4 medium: performance bug missing reads as yes" fix medium '4 Code review' \
  '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none'
check fix4-perf-missing-batch 0

review_case "fix 4 medium: a group's report missing: that group again" fix medium '4 Code review' "$A1_PASS"
run fix "$sf" "${CALL[@]}"
check fix4-missing 0
call_line boundary
put code-reviewer/7a+7b-zero 4-7a+7b
run fix "$sf" "${CALL[@]}"
[ "$rc" = 0 ] && [ "$(printf '%s\n' "$out" | head -n 1)" != reformat ] || fail "the respawned group's report: exit $rc or reformat again"

review_case "fix 4 small: nothing found, phase 5" fix small '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
run fix "$sf" "${CALL[@]}"
check fix4-soft-zero 0

review_case "fix 4 small: a state-file log line between the spawn and its boundary stays soft" fix small '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
S log '- [x] tracker: #73 set to "In review"'
run fix "$sf" "${CALL[@]}"
check fix4-soft-zero 0

review_case "fix 4 medium: a fix to apply, then the implementer, then the test" fix medium '4 Code review' "$A1_PASS" \
  '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified'
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
check fix4-fixes-spawn 0
put implementer/fix-pass 4-fixes
run fix "$sf" 4-fixes "$R"
check fix4-fixes-done 0

review_case "fix 4: a security bug, the go-ahead" fix medium '4 Code review' "${A1_PASS/risk area none/risk area security}"
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
check fix4-security 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ship it after the fix")'
check fix4-security-approved 0

review_case "fix 4: risk area missing reads as security" fix small '4 Code review' \
  '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small'
put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
run fix "$sf" "${CALL[@]}"
check fix4-risk-missing 0

# Only "back to 1" drops the assessment's facts and lists: a later "back to"
# keeps them, since the assessment does not run again.

# out_has <line>...: out holds each whole line
out_has() {
  local l
  for l in "$@"; do grep -qxF -- "$l" <<<"$out" || fail "missing line: $l"; done
}

fix_at "fix: back to 2 answered at the test gate keeps the assessment" '3 Test'
put bug-assessor/test-partial 3-test
run fix "$sf" 3 "$R"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 2 (user: "redo the fix")'
grep -q '^- \[x\] back to 2 — ' "$sf" || fail "back to 2 not logged"
run resume "$sf"
out_has 'assess gate: passed'

for to in 2 3; do
  review_case "fix 4 small: back to $to keeps the risk area" fix small '4 Code review' \
    "$A1_PASS" "- [x] back to $to — back to $to (user: \"x\")"
  out_has 'assess gate: passed'
  put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
  run fix "$sf" "${CALL[@]}"
  [ "$(sed -n 1p <<<"$out")" = soft ] || fail "not soft"
  out_has '  security bug: no'

  review_case "fix 4 medium: back to $to keeps the performance flag" fix medium '4 Code review' \
    "$A1_PASS" "- [x] back to $to — back to $to (user: \"x\")"
  out_has '  lenses: 7a+7b'
done

review_case "fix 4: back to 2 keeps a security risk area" fix small '4 Code review' \
  "${A1_PASS/risk area none/risk area security}" '- [x] back to 2 — back to 2 (user: "x")'
put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
run fix "$sf" "${CALL[@]}"
out_has '- security risk area'
grep -q 'fact missing' <<<"$out" && fail "a fact reported missing"

review_case "fix 4: back to 2 does not hide a risk area that is really missing" fix small '4 Code review' \
  '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small' \
  '- [x] back to 2 — back to 2 (user: "x")'
put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
run fix "$sf" "${CALL[@]}"
out_has '- fact missing: risk area' '- security risk area'

fix_at "fix: back to 1 drops the assessment's facts" '1 Assess'
S log '- [x] back to 1 — back to 1 (user: "x")'
run resume "$sf"
out_has 'assess gate: open'

for later in '' 2; do
  more=()
  if [ -n "$later" ]; then more=("- [x] back to $later — back to $later (user: \"x\")"); fi
  review_case "fix 4: the assessment after back to 1 wins${later:+, and back to $later keeps it}" fix small '4 Code review' \
    "$A1_PASS" '- [x] back to 1 — back to 1 (user: "x")' \
    "${A1_PASS/risk area none/risk area security}" ${more[@]+"${more[@]}"}
  out_has 'assess gate: passed'
  put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
  run fix "$sf" "${CALL[@]}"
  out_has '- security risk area'
  grep -q 'fact missing' <<<"$out" && fail "a fact reported missing"
done

# approved commands and answers follow the same cut
for to in 2 1; do
  fix_at "fix 2: the approved commands and answers after back to $to" '2 Fix'
  S log '- [x] 1 Assess — approved: bash tests/page.sh' '- [x] 1 Assess — answer: which page? → the last' \
    "- [x] back to $to — back to $to (user: \"x\")"
  run resume "$sf"
  lists="$(cat "$rd"/*.in.md 2>/dev/null || true)"
  if [ "$to" = 2 ]; then
    for want in '  - bash tests/page.sh' '  - which page? → the last'; do
      grep -qxF -- "$want" <<<"$lists" || fail "back to 2 lost a list: $lists"
    done
  else
    grep -qE 'page' <<<"$lists" && fail "back to 1 kept a list: $lists"
  fi
done

fix_at "fix: skip 4 on a security bug" '3 Test'
S log "${A1_PASS/risk area none/risk area security}" '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
put bug-assessor/test-partial 3-test
run fix "$sf" 3 "$R"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: skip 4 (user: "no review")'
check fix-skip4 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ship it unreviewed")'
check fix-skip4-approved 0

# --- base, repair and diff checks; moves (US4) ---------------------------------------------
# Throwaway repos only: each case's origin is a bare repo under the scratch
# dir (its own one when main moves), never this checkout's remote.

new_case "base-same: main has not moved, nothing logged" feat
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check base-same 0

new_case "worktree-none: the top level from the state file's dir" feat
S set Worktree none
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check worktree-none 0

new_case "space-in-path: a worktree under a path holding a space" feat
git -C "$top" worktree add -q -b wt "$work/c/$n/with space" 2>/dev/null
top="$(cd "$work/c/$n/with space" && pwd -P)"
sf="$top/specs/x/feat-state.md"
rd="$top/specs/x/reports"
sed "s#@TOP@#$top#g" "$fx/states/feat.md" >"$sf"
mkdir -p "$rd"
printf '*\n' >"$rd/.gitignore"
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check space-in-path 0
call_line boundary
[ "${CALL[1]}" = "$top/specs/x/reports/3-plan.md" ] || fail "the spaced report path is not one word: ${CALL[1]}"

new_case "base-moved: the rebase spawn in place of the phase's" feat
own_origin
move_main
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check base-moved 0
call_line boundary
put_at implementer/rebase-moved "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check move-kept 0

new_case "fix: base moved before phase 3, the implement row is 2" fix
S set Size small
S set 'Current phase' '2 Fix'
S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no'
own_origin
move_main
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
check fix-base-moved 0

new_case "base-refused: main still where the user refused it" feat
own_origin
move_main
S log "- [x] move — stayed on ${OLD:0:7}, refused ${NEW:0:7} (user: \"not now\")"
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check base-refused 0

new_case "base-fetch-failed: the phase goes on" feat
git -C "$top" remote set-url origin "$top/nope.git"
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check base-fetch-failed 0

new_case "default-branch-dash: a remote default branch named -x" feat
own_origin
git -C "$work/c/$n/origin.git" update-ref refs/heads/-x refs/heads/main
git -C "$work/c/$n/origin.git" symbolic-ref HEAD refs/heads/-x
git -C "$top" remote set-head origin -d >/dev/null
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check default-branch-dash 1

# move_case <name>: a case where main moved before phase 3; CALL = the move's
# boundary words
move_case() {
  new_case "$1" feat
  own_origin
  move_main
  put specifier/soft 2-specify
  run feat "$sf" 2 "$R"
  call_line boundary
}

move_case "move undone, then stay"
put_at implementer/rebase-undone "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check move-undone 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'skip 4 is not valid' 'answer: skip 4 (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: stay (user: "not now")'
check move-stay 0
[ "$(bash "$skill/scripts/state.sh" refused-base "$sf")" = 5d6e7f8 ] || fail "refused-base does not read the stayed line"

move_case "move undone, then approved: a fresh rebase spawn"
put_at implementer/rebase-undone "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "take the recommendations")'
check move-undone-approved 0

# A move whose temporary commit the permission check refused (bug 164): a gate
# of its own, the rule built from the refused command
move_case "move: commit refused, then stay"
put_at implementer/rebase-refused "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check move-refused 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'changed is not valid at move' 'answer: changed (user: "keep mine")'
refused_all 'skip 4 is not valid' 'answer: skip 4 (user: "x")'
run resume "$sf"
[ "$rc" = 0 ] || fail "resume: exit $rc"
grep -qxF 'permission rule: Bash(git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)' <<<"$out" ||
  fail "resume does not show the rule again"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: stay (user: "not now")'
check move-refused-stay 0
[ "$(bash "$skill/scripts/state.sh" refused-base "$sf")" = 5d6e7f8 ] || fail "refused-base does not read the stayed line"

move_case "move: commit refused, approved, refused again, then moved"
put_at implementer/rebase-refused "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
check move-refused-approved 0
call_line boundary
put_at implementer/rebase-refused "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check move-refused-again 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "rule added")'
call_line boundary
put_at implementer/rebase-moved "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] && [ "${out%%$'\n'*}" = soft ] || fail "the third move did not go on"
grep -qx 'spawn: feat-planner' <<<"$out" || fail "the phase did not follow the move"

# refused_cmd <command>: a refused report naming that command, at its boundary
refused_cmd() {
  put_at implementer/rebase-refused "${CALL[1]}"
  CMD="$1" awk '/^Refused command/ { print "Refused command (rebase mode): " ENVIRON["CMD"]; next } { print }' "$R" >"$R.tmp"
  command mv -f "$R.tmp" "$R"
  run feat "$sf" "${CALL[@]}"
}

for cmd in '/usr/bin/git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git -C /a/b -c commit.gpgsign=false commit --no-verify -m "logistics-wip: '; do
  move_case "move: commit refused, the rule holds the command as typed: $cmd"
  refused_cmd "$cmd"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "not a hard gate"
  want="$cmd"
  want="permission rule: Bash(${want% } *)"
  grep -qxF -- "$want" <<<"$out" || fail "want: $want"
done

# nothing wider than that one command ever becomes a rule: the gate shows the
# command and no rule
# shellcheck disable=SC2016 # the expansion is the refused text
for cmd in 'git' 'git *' 'git commit -m "x"' \
  $'/bin/sh\t/x/git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  $'git -C /a\t-c\tcore.hooksPath=/x -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git -C /a" -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  "git -C /a' -c commit.gpgsign=false commit --no-verify -m \"logistics-wip:" \
  '/x"/git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git -C "/a b" -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git add -A && git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git $(x) commit --no-verify -m "logistics-wip:' \
  'sh -c x; git commit --no-verify -m "logistics-wip:' \
  'git * commit --no-verify -m "logistics-wip:' \
  'env git -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git -c core.hooksPath=/x -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git -c commit.gpgsign=false -c core.hooksPath=/x commit --no-verify -m "logistics-wip:' \
  'git -c commit.gpgsign=false stash commit --no-verify -m "logistics-wip:' \
  'git -C /a/* -c commit.gpgsign=false commit --no-verify -m "logistics-wip:' \
  'git commit --no-verify -m "logistics-wip: fix-164'; do
  move_case "move: commit refused, not the command: $cmd"
  refused_cmd "$cmd"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "not a hard gate"
  if grep -q '^permission rule:' <<<"$out"; then fail "a rule was printed"; fi
  want="refused command: ${cmd//$'\t'/ }"
  grep -qxF -- "$want" <<<"$out" || fail "want: $want"
done
# the last one: the gate is shown again without a rule, and answered as usual
run resume "$sf"
if grep -q '^permission rule:' <<<"$out"; then fail "resume printed a rule"; fi
grep -qxF -- "$want" <<<"$out" || fail "resume: want: $want"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: stay (user: "not now")'
grep -qx 'spawn: feat-planner' <<<"$out" || fail "the phase did not follow stay"

# the paths hold only the listed characters: each byte in each place, plus odd
# shapes, asked of the check itself (step.sh sourced, so under its locale)
current="refused_rule: a strict list of characters in both paths"
(
  # shellcheck disable=SC1090 # the scratch copy
  . "$step"
  tail='-c commit.gpgsign=false commit --no-verify -m "logistics-wip:'
  for ((b = 1; b < 256; b++)); do
    printf -v oct '%03o' "$b"
    printf -v ch '%b' "\\0$oct"
    want=1
    case $ch in [A-Za-z0-9._@+/-]) want=0 ;; esac
    for cmd in "git -C /a${ch}b $tail" "/a${ch}b/git $tail"; do
      got=0
      refused_rule "$cmd" || got=1
      [ "$got" = "$want" ] || fail "byte \\$oct: got $got, want $want: $cmd"
    done
  done
  for cmd in "git $tail" "git $tail  " "/git $tail" "git -C / $tail" "/opt/a-b_c+d@1.2/bin/git -C /a/b $tail"; do
    refused_rule "$cmd" || fail "refused: $cmd"
  done
  for cmd in '' " git $tail" "git  $tail" "GIT $tail" "bin/git $tail" "./git $tail" "/x/legit $tail" "/x/git/ $tail" \
    "/bin/../x/git $tail" "git -C a $tail" "git -C $tail" "git -C -c $tail" "git -C /a/../b $tail" "git -C /a -C /b $tail" \
    "git -C /a  $tail" "git -C /é $tail" "git -C /a"$'\u00a0'"b $tail" "git $tail"$'\t' "git $tail"$'\n' "git $tail x" \
    "git $tail\"" "\`git $tail\`" "git $tail"$'\n'"git $tail" "x"$'\n'"git $tail"; do
    if refused_rule "$cmd"; then fail "accepted: $cmd"; fi
  done
) || exit 1

for cmd in '' 'none'; do
  move_case "move: commit refused, no command named: ${cmd:-empty}"
  refused_cmd "$cmd"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
done
move_case "move: commit refused, no command line"
put_at implementer/rebase-refused "${CALL[1]}"
grep -v '^Refused command' "$R" >"$R.tmp"
command mv -f "$R.tmp" "$R"
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] && [ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"

# move: ship (bug 164): main moves, no move is made and one Log line says so
new_case "move ship: main moved, left for the ship" feat
S set 'Current phase' '2 Specify'
sed -i 's/^- Size: .*/&\n- Move: ship/' "$sf"
own_origin
move_main
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check move-ship 0
put planner/plain 3-plan
run feat "$sf" 3 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qx 'base: left for the ship' <<<"$out" || fail "the next boundary did not say so"
[ "$(grep -c 'main moved: left for the ship' "$sf")" = 1 ] || fail "want one Log line for one new main"
grep -q '^  mode: rebase$' <<<"$out" && fail "a move was spawned under move: ship"
# main moves once more: a second line
printf 'again\n' >>"$work/c/$n/other/README.md"
git -C "$work/c/$n/other" commit -qam 'main moved again'
git -C "$work/c/$n/other" push -q origin HEAD:main 2>/dev/null
run resume "$sf"
[ "$rc" = 0 ] || fail "resume: exit $rc"
[ "$(grep -c 'main moved: left for the ship' "$sf")" = 2 ] || fail "want a line for the second new main"

new_case "move ship: the ship is reached on the old base" fix
S set Size small
S set 'Current phase' 'done (shipping)'
S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no'
sed -i 's/^- Size: .*/&\n- Move: ship/' "$sf"
own_origin
move_main
run resume "$sf"
check move-ship-shipping 0

new_case "move auto: the field reads as no field" feat
sed -i 's/^- Size: .*/&\n- Move: auto/' "$sf"
own_origin
move_main
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
check base-moved 0

new_case "error: a Move field that is not auto or ship" feat
sed -i 's/^- Size: .*/&\n- Move: never/' "$sf"
run feat "$sf" setup
one_line 1 'step: error: Move: never is not auto or ship'

move_case "move: nothing to do"
put_at implementer/rebase-nothing "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check move-nothing 0

move_case "move: no report and no repair due"
run feat "$sf" "${CALL[@]}"
check move-missing 0

move_case "move: no report, a pre-move ref: the repair spawn"
git -C "$top" update-ref refs/logistics/pre-move/feat-x HEAD
run feat "$sf" "${CALL[@]}"
check move-missing-repair 0

new_case "repair-ref: resume repairs first" feat
S set 'Current phase' '3 Plan'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none'
git -C "$top" update-ref refs/logistics/pre-move/feat-x HEAD
run resume "$sf"
check repair-ref 0
call_line boundary
put_at implementer/rebase-repaired "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check repair-done 0

new_case "repair-wip: a logistics-wip commit" fix
S set Size small
S set 'Current phase' '2 Fix'
git -C "$top" commit -q --allow-empty -m 'logistics-wip: fix-7-page'
run resume "$sf"
check repair-wip 0

# diff_case <name>: /feat small at 7 Code review
diff_case() {
  new_case "$1" feat
  S set Size small
  S set 'Current phase' '7 Code review'
}

diff_case "diff-empty: no change since the base, no spawn"
git -C "$top" checkout -q -- src/a.sh
run resume "$sf"
check diff-empty 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'picked is not valid' 'answer: picked B1 (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "nothing to review")'
check diff-empty-approved 0

diff_case "diff-new-files: only the run's wrote: paths are marked"
S log '- [x] 6 US1 — not verified: none' '    - wrote: src/new.sh'
printf 'my notes\n' >"$top/notes.txt"
run resume "$sf"
check diff-new-files 0
git -C "$top" ls-files --error-unmatch src/new.sh >/dev/null 2>&1 || fail "src/new.sh not marked intent-to-add"
git -C "$top" ls-files --error-unmatch notes.txt >/dev/null 2>&1 && fail "notes.txt entered the index"
base="$(git -C "$top" merge-base origin/main HEAD)"
grep -qx src/new.sh < <(git -C "$top" diff --name-only "$base") || fail "src/new.sh not in the diff"
grep -qx notes.txt < <(git -C "$top" diff --name-only "$base") && fail "notes.txt in the diff"

diff_case "diff-wrote-dir: a directory on Wrote: marks nothing under it"
S log '- [x] 6 US1 — not verified: none' '    - wrote: src/new.sh' '    - wrote: src'
printf 'KEY=1\n' >"$top/src/.env.local"
run resume "$sf"
check diff-wrote-dir 0
git -C "$top" ls-files --error-unmatch src/new.sh >/dev/null 2>&1 || fail "src/new.sh not marked intent-to-add"
git -C "$top" ls-files --error-unmatch src/.env.local >/dev/null 2>&1 && fail "src/.env.local entered the index"
grep -qx 'untracked, not in the diff: src/.env.local' <<<"$out" || fail "src/.env.local not listed as untracked"

diff_case "diff-no-facts: nothing marked"
run resume "$sf"
check diff-no-facts 0
git -C "$top" ls-files --error-unmatch src/new.sh >/dev/null 2>&1 && fail "src/new.sh marked with no wrote: fact"

diff_case "diff-many: more than 20 other untracked files"
mkdir -p "$top/junk"
for i in 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25; do : >"$top/junk/f$i"; done
run resume "$sf"
check diff-many 0

diff_case "diff-file: the review boundary writes reports/review.diff"
run resume "$sf"
check diff-file 0
diff_same "first boundary"
[ "$(printf '%s\n' "$out" | grep -c '^  diff file: ')" = "$(printf '%s\n' "$out" | grep -c '^spawn: feat-code-reviewer')" ] || fail "a reviewer block lacks diff file:"
git -C "$top" check-ignore -q "$rd/review.diff" || fail "review.diff is not ignored by git"
grep -q 'review\.diff' < <(git -C "$top" status --porcelain --untracked-files=all) && fail "review.diff shows in git status"
snap1="$(bash "$skill/scripts/state.sh" snapshot "$sf")"
printf 'stale\n' >>"$rd/review.diff"
snap2="$(bash "$skill/scripts/state.sh" snapshot "$sf")"
[ "$snap1" = "$snap2" ] || fail "review.diff is part of state.sh snapshot"
printf 'echo c\n' >>"$top/src/a.sh"
run resume "$sf"
[ "$rc" = 0 ] || fail "second boundary: exit $rc"
diff_same "a later boundary rewrites it"
for t in "$rd"/.review.diff.*; do [ ! -e "$t" ] || fail "a temp file was left in reports/: $t"; done

diff_case "diff-file-empty: an empty diff writes no review.diff"
git -C "$top" checkout -q -- src/a.sh
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
grep -q '^spawn: ' <<<"$out" && fail "a reviewer was spawned on an empty diff"
[ ! -e "$rd/review.diff" ] || fail "review.diff written for an empty diff"

diff_case "diff-file-symlink: a symlink at reports/review.diff is an error"
ln -s "$work/elsewhere.diff" "$rd/review.diff"
run resume "$sf"
one_line 1 'step: error: review diff is a symlink: @TOP@/specs/x/reports/review.diff'
[ ! -e "$work/elsewhere.diff" ] || fail "the diff was written through the symlink"
[ -L "$rd/review.diff" ] || fail "the symlink was replaced"

new_case "ship conflict after a renumber: the move, then the ship again at the new path" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] 8 Ship'
put shipper/conflict 8-ship
sed -i "s#$top/specs/x/#$top/specs/012-x/#g" "$R"
mv "$top/specs/x" "$top/specs/012-x"
old_sf="$sf"
sf="$top/specs/012-x/feat-state.md"
run feat "$old_sf" 8 "$R"
check ship-conflict 0
call_line boundary
[ "${#CALL[@]}" = 4 ] && [ "${CALL[0]}" = 8 ] || fail "want 8, the ship report, the move report, its sum"
put_at implementer/rebase-moved "${CALL[2]}"
run feat "$sf" "${CALL[@]}"
check ship-conflict-moved 0

new_case "ship conflict, the move undone, approved: the move again, then the ship" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] 8 Ship'
put shipper/conflict 8-ship
run feat "$sf" 8 "$R"
call_line boundary
put_at implementer/rebase-undone "${CALL[2]}"
run feat "$sf" "${CALL[@]}"
check ship-conflict-undone 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
call_line boundary
[ "${CALL[0]}" = move ] || fail "want the move boundary, got ${CALL[0]}"
put_at implementer/rebase-moved "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check ship-conflict-undone-moved 0

# ship_conflict <name> [ship]: a ship conflict (under move: ship), its move's
# boundary words in CALL
ship_conflict() {
  new_case "$1" feat
  if [ "${2-}" = ship ]; then sed -i 's/^- Size: .*/&\n- Move: ship/' "$sf"; fi
  S set 'Current phase' 'done (shipping)'
  S log '- [x] 8 Ship'
  put shipper/conflict 8-ship
  run feat "$sf" 8 "$R"
  call_line boundary
}

ship_conflict "ship conflict, the move's commit refused: stay is no way out"
put_at implementer/rebase-refused "${CALL[2]}"
run feat "$sf" "${CALL[@]}"
check ship-conflict-refused 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'stay is not valid at move at ship' 'answer: stay (user: "x")'
refused_all 'changed is not valid at move' 'answer: changed (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "rule added")'
call_line boundary
[ "${CALL[0]}" = move ] || fail "want the move boundary, got ${CALL[0]}"
put_at implementer/rebase-moved "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qx 'spawn: feat-shipper' <<<"$out" || fail "the ship did not follow the move"

# each retry comes back at the plain move boundary: still no way out by stay
ship_conflict "ship conflict, the move's commit refused again: stay is still refused"
put_at implementer/rebase-refused "${CALL[2]}"
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
for i in 2 3; do
  run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
  call_line boundary
  [ "${CALL[0]}" = move ] || fail "want the move boundary, got ${CALL[0]}"
  put_at implementer/rebase-refused "${CALL[1]}"
  run feat "$sf" "${CALL[@]}"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "refusal $i: not a hard gate"
  [ "$(grep -c '^- \[x\] move \[hard\] — commit refused at ship (' "$sf")" = "$i" ] || fail "refusal $i is not logged at ship"
  call_line 'answer call'
  CALL0=(feat "$sf")
  refused_all 'stay is not valid at move at ship' 'answer: stay (user: "x")'
done

# at_ship_gate <undone | refused>: that report at the move's boundary (MOVE_W =
# the index of its path in CALL) stops at a gate that takes no stay
at_ship_gate() {
  put_at "implementer/rebase-$1" "${CALL[MOVE_W]}"
  run feat "$sf" "${CALL[@]}"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "$1: not a hard gate"
  local w="undone"
  if [ "$1" = refused ]; then w="commit refused"; fi
  [[ "$(tail -n 1 "$sf")" == "- [x] move [hard] — $w at ship ("* ]] || fail "$1: the gate is not logged at ship"
  call_line 'answer call'
  CALL0=(feat "$sf")
  refused_all 'stay is not valid at move at ship' 'answer: stay (user: "x")'
}
# move_again <words>: CALL = the boundary of the move those words spawn
move_again() {
  run "$@"
  [ "$rc" = 0 ] || fail "exit $rc"
  grep -qx '  mode: rebase' <<<"$out" || fail "no move was spawned"
  call_line boundary
  [ "${CALL[0]}" = move ] || fail "want the move boundary, got ${CALL[0]}"
  MOVE_W=1
}

# whatever undone and refused moves follow a ship conflict, stay never ships
# into it again; the ship goes on once a move is kept
for seq in 'undone refused' 'refused undone' 'undone undone' 'undone refused undone refused refused' 'refused undone undone refused'; do
  ship_conflict "ship conflict, moves $seq: stay is refused at each"
  MOVE_W=2
  first=1
  for kind in $seq; do
    if [ "$first" = 0 ]; then move_again feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'; fi
    first=0
    at_ship_gate "$kind"
  done
  move_again feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
  put_at implementer/rebase-moved "${CALL[1]}"
  run feat "$sf" "${CALL[@]}"
  grep -qx 'spawn: feat-shipper' <<<"$out" || fail "the ship did not follow the kept move"
done

ship_conflict "ship conflict, the move undone, stopped, resumed: stay is refused"
own_origin
move_main
MOVE_W=2
at_ship_gate undone
run feat "$sf" "${CALL[@]}" 'answer: stop (user: "later")'
move_again resume "$sf"
at_ship_gate refused

ship_conflict "ship conflict, the move never reported, resumed: stay is refused"
own_origin
move_main
move_again resume "$sf"
at_ship_gate refused
move_again feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
at_ship_gate undone

ship_conflict "ship conflict, the move died part way, repaired: stay is refused"
own_origin
move_main
git -C "$top" update-ref refs/logistics/pre-move/feat-x HEAD
run resume "$sf"
call_line boundary
[ "${CALL[0]}" = repair ] || fail "want the repair boundary, got ${CALL[0]}"
git -C "$top" update-ref -d refs/logistics/pre-move/feat-x
put_at implementer/rebase-repaired "${CALL[1]}"
move_again feat "$sf" "${CALL[@]}"
at_ship_gate undone

ship_conflict "ship conflict, the move's report fails its check, back to 8: stay is refused"
own_origin
move_main
for i in 1 2 3; do
  run feat "$sf" "${CALL[@]}"
  [ "$rc" = 0 ] || fail "exit $rc"
  if [ "${out%%$'\n'*}" = hard: ]; then break; fi
  call_line boundary
done
[ "${out%%$'\n'*}" = hard: ] || fail "no gate on a move that never reports"
call_line 'answer call'
move_again feat "$sf" "${CALL[@]}" 'answer: back to 8 (user: "again")'
at_ship_gate refused

# once that move went through, a later one before the ship may be left again
new_case "move before the ship, after a refusal at ship was lifted: stay is valid" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] move [hard] — commit refused at ship (0a0b0c0 → 1a2b3c4)' '    - answer: approved (user: "ok")'
S log '- [x] move — 0a0b0c0 → 1a2b3c4 (before 8 Ship): checks pass; not verified: none'
own_origin
move_main
run resume "$sf"
call_line boundary
[ "${CALL[0]}" = move ] || fail "want the move boundary, got ${CALL[0]}"
put_at implementer/rebase-refused "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: stay (user: "not now")'
[ "$rc" = 0 ] || fail "exit $rc"
grep -qx 'spawn: feat-shipper' <<<"$out" || fail "stay did not go on to the ship"

ship_conflict "ship conflict under move: ship: handled as under auto" ship
grep -qx '  mode: rebase' <<<"$out" || fail "no move was spawned for the conflict"
put_at implementer/rebase-undone "${CALL[2]}"
run feat "$sf" "${CALL[@]}"
check ship-conflict-undone 0

# --- full runs: tags, answers, the queries and the counts (US5) ----------------------------
# Whole /feat runs (small, large) and a /fix run with a retry and a back to,
# through step.sh, with every answer kind and one override. Each call puts
# the named fixtures at the new report paths its boundary line names. The
# run's state file (top level @TOP@, the moved main's shas those of the
# rebase fixtures) is fixtures/logs/full-<run>.md, which log-readers-agree
# reads too; state.sh's queries on it give expected/full-<run>.queries, and
# so do they on fixtures/logs/untagged-full-<run>.md, the same outcomes in
# today's untagged Log lines. SC-003: grep counts of the tags, the override
# and each answer kind equal the gates and answers the run made.

all_kinds=()

# full_start <skill> <run> <state fixture>: a new run, set up; counts reset
full_start() {
  fsk="$1" full="$2" n_soft=0 n_hard=0 n_ovr=0 kinds=() OLD='' NEW=''
  new_case "full run: $2" "$3"
  run "$fsk" "$sf" setup
  [ "$rc" = 0 ] || fail "setup exit $rc"
}

# full_go <fixture>...: each fixture at the next new report path the
# boundary line names, then that call; a hard verdict is a gate, and so is
# a soft one that prints an answer call (step-cli.md, Output)
full_go() {
  local w a=() i=0
  call_line boundary
  for w in "${CALL[@]}"; do
    if [[ "$w" == /* && ! -f "$w" && "$i" -lt "$#" ]]; then
      i=$((i + 1))
      put_at "${!i}" "$w"
    fi
    a+=("$w")
  done
  [ "$i" = "$#" ] || fail "$# fixtures for $i new reports"
  run "$fsk" "$sf" "${a[@]}"
  [ "$rc" = 0 ] || fail "exit $rc"
  case "${out%%$'\n'*}" in
    hard:) n_hard=$((n_hard + 1)) ;;
    soft) if grep -q '^answer call:' <<<"$out"; then n_soft=$((n_soft + 1)); fi ;;
    *) fail "verdict: ${out%%$'\n'*}" ;;
  esac
}

# full_ans <argument>...: the answer call with these arguments, accepted
full_ans() {
  local a
  call_line 'answer call'
  run "$fsk" "$sf" "${CALL[@]}" "$@"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = answered ] || fail "not answered: $*"
  for a in "$@"; do
    case "$a" in 'answer: '*)
      a="${a#answer: }"
      kinds+=("${a%% (user: *}")
      all_kinds+=("${a%% (user: *}") ;;
    esac
  done
}

# full_override <reason>: the coordinator's override of the soft gate just made
full_override() {
  S log "    - override: hard — $1"
  n_ovr=$((n_ovr + 1))
}

# queries <state file> <review phase>: Q = every gate-reading query's answer
queries() {
  local q
  Q=''
  for q in phase2-mode cycle retry-used shipped-verdict refused-base; do
    Q+="$q: $(bash "$skill/scripts/state.sh" "$q" "$1" || true)"$'\n'
  done
  Q+="review-summary $2:"$'\n'"$(bash "$skill/scripts/state.sh" review-summary "$1" "$2" || true)"
}

# full_end <review phase>: the state file against its copy in fixtures/logs,
# the queries on it and on the untagged copy against one golden, SC-003
full_end() {
  local f="$fx/logs/full-$full.md" u="$fx/logs/untagged-full-$full.md" got
  got="$(cat "$sf")"
  got="${got//"$top"/@TOP@}"
  if [ -n "$OLD" ]; then
    got="${got//"${OLD:0:7}"/1a2b3c4}"
    got="${got//"${NEW:0:7}"/5d6e7f8}"
  fi
  if [ "$update" = 1 ]; then
    printf '%s\n' "$got" >"$f"
    updated=1
  else
    [ "$got" = "$(cat "$f")" ] || { out="$got"; fail "state file differs from fixtures/logs/full-$full.md"; }
  fi
  queries "$f" "$1"
  if [ "$update" = 1 ]; then printf '%s\n' "$Q" >"$ex/full-$full.queries"; fi
  [ "$Q" = "$(cat "$ex/full-$full.queries")" ] || { out="$Q"; fail "queries differ from expected/full-$full.queries"; }
  queries "$u" "$1"
  [ "$Q" = "$(cat "$ex/full-$full.queries")" ] || { out="$Q"; fail "the untagged copy answers differently"; }
  sc003 "$f"
}

# sc003 <state file>: matching lines count the gates, the overrides and each
# answer kind the run made (#21)
sc003() {
  local n k a want
  current="SC-003 counts: $full"
  n="$(grep -c '^- \[x\] .* \[soft\] — ' "$1" || true)"
  [ "$n" = "$n_soft" ] || fail "$n [soft] lines, $n_soft soft gates"
  n="$(grep -c '^- \[x\] .* \[hard\] — ' "$1" || true)"
  [ "$n" = "$n_hard" ] || fail "$n [hard] lines, $n_hard hard gates"
  n="$(grep -c '^    - override: hard — ' "$1" || true)"
  [ "$n" = "$n_ovr" ] || fail "$n override lines, $n_ovr overrides"
  n="$(grep -c '^    - answer: ' "$1" || true)"
  [ "$n" = "${#kinds[@]}" ] || fail "$n answer lines, ${#kinds[@]} answers"
  for k in approved 'picked ' changed 'back to ' 'skip ' 'size ' stop stay 'ship with ' 'fix ' 'leave '; do
    want=0
    for a in ${kinds[@]+"${kinds[@]}"}; do
      case "$a" in "$k"*) want=$((want + 1)) ;; esac
    done
    n="$(grep -c "^    - answer: $k" "$1" || true)"
    [ "$n" = "$want" ] || fail "$n answer: $k lines, $want such answers"
  done
}

full_start feat feat-small feat
full_go specifier/markers
full_ans 'answer: changed (user: "answer the markers as recommended")' 'answer: size small (user: "it is small")'
full_go specifier/soft
full_go planner/plain
full_go design-reviewer/4a+4b+4c-rules
# shellcheck disable=SC2016 # the user's words, logged byte for byte
leave_words='it'\''s the glossary'\''s job; see $HOME, `page` and (FR-001)'
full_ans 'answer: picked D1, D2 (user: "D1 and D2 only")' "answer: leave D5 (user: \"$leave_words\")"
grep -qxF "    - answer: leave D5 (user: \"$leave_words\")" "$sf" || fail "the leave words are not logged byte for byte"
grep -qxF "    - outcome: picked D1, D2; rejected D5 (user: \"$leave_words\")" "$sf" || fail "the leave words are not on the outcome"
full_go planner/plain
put_analyze
full_go tasker/match
full_override 'the user wants to see the tasks'
full_ans 'answer: approved (user: "go on")'
full_go implementer/story-pass
full_go implementer/story-clean
# AC 5.5: the next reviewer spawns carry the user's words on their rejected: lines
leave_n=0
while IFS= read -r p; do
  if grep -qxF "  - D5 spec.md: FR-001 — $leave_words" "$p"; then leave_n=$((leave_n + 1)); fi
done < <(printf '%s\n' "$raw" | sed -n 's/^  inputs: //p')
[ "$leave_n" = 2 ] || fail "the leave words are not on both rejected: lists"
full_go code-reviewer/7a+7b-gate code-reviewer/7c+7d+7e-cuts
full_ans 'answer: picked B1, C1 (user: "B1 and C1")' 'answer: fix B2 (user: "drop the flag")'
full_go implementer/fix-pass
full_go shipper/pr
[ "$(printf '%s\n' "$out" | tail -n 1)" = 'done: PR #42' ] || fail "not shipped"
full_end 7

# big_tasks: the tasker's report R and tasks.md at 62 tasks, a large run's
# count
# shellcheck disable=SC2016 # the backticks are tasks.md's, not a command
big_tasks() {
  local i
  {
    printf '# Tasks: test feature\n\n## Phase 1: Setup\n\n'
    printf -- '- [ ] T001 Create `src/a.sh`\n- [ ] T002 Create `src/b.sh`\n\n## Phase 2: User Story 1 - Run a step\n\n'
    for ((i = 3; i <= 40; i++)); do printf -- '- [ ] T%03d [US1] Write `src/a.sh`\n' "$i"; done
    printf '\n## Phase 3: User Story 2 - Resume\n\n'
    for ((i = 41; i <= 61; i++)); do printf -- '- [ ] T%03d [US2] Write `src/b.sh`\n' "$i"; done
    printf '\n## Phase 4: Polish\n\n- [ ] T062 Docs in `README.md`\n'
  } >"$top/specs/x/tasks.md"
  sed -i -e 's/^Total tasks: 6$/Total tasks: 62/' -e 's/^- US1: T003-T004$/- US1: T003-T040/' \
    -e 's/^- US2: T005$/- US2: T041–T061/' -e 's/^- polish: T006$/- polish: T062/' "$R"
}

full_start feat feat-large feat
S set Size large
own_origin
full_go specifier/soft
full_go planner/plain
full_ans 'answer: approved (user: "plan ok")'
full_go design-reviewer/4a+4b+4c-zero design-reviewer/4a+4b+4c-zero design-reviewer/4a+4b+4c-zero
full_ans 'answer: back to 3 (user: "redo the plan")'
full_go planner/plain
move_main
full_ans 'answer: skip 4 (user: "reviewed it already")'
call_line boundary
[ "${CALL[0]}" = move ] || fail "want the move, got ${CALL[0]}"
put_at implementer/rebase-undone "${CALL[1]}"
sed -i -e "s/1a2b3c4/${OLD:0:7}/g" -e "s/5d6e7f8/${NEW:0:7}/g" "$R"
full_go
full_ans 'answer: stay (user: "not now")'
call_line boundary
put_at tasker/match "${CALL[1]}"
put_analyze
big_tasks
full_go
full_ans 'answer: approved (user: "62 tasks is fine")'
full_go implementer/story-pass
full_ans 'answer: approved (user: "US1 ok")'
full_go implementer/story-clean
full_ans 'answer: approved (user: "US2 ok")'
full_go code-reviewer/7a-plain code-reviewer/7b-sec code-reviewer/7c-zero code-reviewer/7d-zero
full_go code-reviewer/7e-zero
full_ans 'answer: approved (user: "fix them, keep the flag")' 'answer: leave B2 (user: "keep the flag")'
full_go implementer/fix-fail
full_go implementer/fix-fail
full_ans 'answer: stop (user: "later")'
[ "$(printf '%s\n' "$out" | tail -n 1)" = 'done: stopped (user)' ] || fail "not stopped"
full_end 7

full_start fix fix fix
full_go bug-assessor/assess-hard
full_ans 'answer: approved (user: "go")' 'security: advisory (user: "an advisory")'
full_go implementer/bug-pass
full_go bug-assessor/test-failed
full_go implementer/bug-pass
full_go bug-assessor/test-failed
full_ans 'answer: back to 1 (user: "re-assess with the failed reports")'
full_go bug-assessor/assess-soft
full_go implementer/bug-pass
full_go bug-assessor/test-partial
full_ans 'answer: ship with partial (user: "partial is enough")'
full_go code-reviewer/7a+7b+7d-zero
full_go shipper/pr
[ "$(printf '%s\n' "$out" | tail -n 1)" = 'done: PR #42' ] || fail "not shipped"
full_end 4

current="full runs: every answer kind"
for k in approved 'picked ' changed 'back to ' 'skip ' 'size ' stop stay 'ship with ' 'fix ' 'leave '; do
  grep -q "^$k" < <(printf '%s\n' "${all_kinds[@]}") || fail "no answer: $k in the full runs"
done

# R15: every Log line step.sh wrote in a golden or a full run is a tagged
# gate line or one of the untagged records
current="tags: gate lines tagged, records not"
records='^- \[x\] (0 Setup — |6 US[0-9]+ — |[245] implementer — |7 review fixes — |8 ship fixes — |1 notes — assessment: [0-9]+$|6 notes — US[0-9]+: [0-9]+$|7 notes — review fixes: [0-9]+$|8 notes — ship fixes: [0-9]+$|(4 notes — review|5 notes — ship) fixes: [0-9]+( \(security bug: text not logged\))?$|3 Plan — (merged with 4|amended)|[58] Ship$|size (small|medium|large) — was |back to [0-9] — |1 Assess — (stopped|approved|assumption|answer|security): |1 Assess — assumptions: [0-9]+, answers: [0-9]+ \(security bug: text not logged\)$|3 Test — (unaccounted|approved): |4 Code review — ship go-ahead |move — |known red — on [0-9a-f@A-Z]+ \([^)]+\): none$|known red check — (on [0-9a-f@A-Z]+ \([^,)]+, (up front|compared)\)|accepted on [0-9a-f@A-Z]+|held on [0-9a-f@A-Z]+ \(move\)): )'
for f in "$ex"/*.log "$fx"/logs/full-*.md; do
  bad="$(grep '^- \[x\] ' "$f" | grep -vE '^- \[x\] [^—]* \[(soft|hard)\] — ' | grep -vE "$records" || true)"
  [ -z "$bad" ] || fail "${f##*/}: an untagged line that is no record: ${bad%%$'\n'*}"
done

# --- the next spawn's row per size, continuation, resume at each phase ---------------------

current="rows per size"
all=''
for size in small medium large; do
  for ph in '2 Specify' '3 Plan' '5 Tasks' '6 Implement' 'done (shipping)'; do
    new_case "resume feat $ph $size" feat
    S set Size "$size"
    S set Agents 'specifier s1, planner p1, tasker t1 (for SendMessage)'
    S set 'Current phase' "$ph"
    run resume "$sf"
    [ "$rc" = 0 ] || fail "exit $rc"
    all="$all# feat $ph $size"$'\n'"$out"$'\n'
  done
  for ph in '1 Assess' '2 Fix' '3 Test' 'done (shipping)'; do
    new_case "resume fix $ph $size" fix
    S set Size "$size"
    S set 'Current phase' "$ph"
    S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no'
    run resume "$sf"
    [ "$rc" = 0 ] || fail "exit $rc"
    all="$all# fix $ph $size"$'\n'"$out"$'\n'
  done
done
out="${all%$'\n'}"
rc=0
before="$(grep -c '' "$sf")"
check rows-per-size 0

# --- agents run step.sh last (contracts/step-cli.md, Tests) ---------------------------------
# An agent-run spawn's block ends with `step script:` and `boundary:`, the
# call the agent makes itself; the coordinator acts on the output it hands
# back, and checks a done: with the same call again (a re-print).

# own_keys <token> <report>: raw's last spawn block ends with the two keys,
# the same words as the call line printed after the blocks
own_keys() {
  local want_s want_b
  want_s="  step script:	$step	feat	$sf"
  want_b="$1	$2"
  grep -qxF "$want_s" <<<"$raw" || fail "no step script: key"
  grep -qxF "  boundary:	$want_b" <<<"$raw" || fail "no boundary: key"
  grep -qxF "boundary:	$want_b" <<<"$raw" || fail "no boundary: line"
  [ "$(printf '%s\n' "$raw" | grep -B2 -xF "boundary:	$want_b" | head -n 2)" = "$want_s
  boundary:	$want_b" ] || fail "the two keys are not the last block's last keys"
}

new_case "agent-run soft: the planner closes its own boundary" feat
run feat "$sf" setup
own_keys 2 "$rd/2-specify.md"
call_line boundary
put_at specifier/soft "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check agent-run-soft 0
own_keys 3 "$rd/3-plan.md"
grep -qxF -- '- Agents: none (every spawn is fresh)' "$sf" || fail "the Agents line changed"
[ "$(sed -n 2p "$rd/last-step.md")" = "call:	2	$rd/2-specify.md" ] || fail "last-step.md: no call: line"
sums_re=$'^sums:\t2-specify\\.md:[0-9a-f]{12}$'
[[ "$(sed -n 3p "$rd/last-step.md")" =~ $sums_re ]] || fail "last-step.md: no sums: line"
[ "$(sed -n 4p "$rd/last-step.md")" = output: ] || fail "last-step.md: no output: line"
[ "$(tail -n +5 "$rd/last-step.md")" = "$raw" ] || fail "last-step.md: the output differs from stdout"

new_case "agent-run hard: an open marker, the answer call last" feat
run feat "$sf" setup
call_line boundary
put_at specifier/markers "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check agent-run-hard 0
[ "${out%%$'\n'*}" = 'hard:' ] || fail "not a hard gate"
[[ "$(printf '%s\n' "$raw" | tail -n 1)" == "answer call:	"* ]] || fail "the answer call is not last"

feat6 "agent-run failed check: the retry spawn closes its own boundary" medium
run resume "$sf"
call_line boundary
put_at implementer/story-fail "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check agent-run-retry 0
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
own_keys 6 "$rd/6-US1-2.md"
grep -qx 'failures:' "$rd/6-US1-2.in.md" || fail "no failures in the retry's inputs file"

# the done: check last: its re-print needs the acceptance of a decided call
new_case "agent-run done: the coordinator's check re-prints it" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] 6 US1 — not verified: none'
run resume "$sf"
own_keys 8 "$rd/8-ship.md"
call_line boundary
put_at shipper/pr "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check agent-run-done 0
[ "$(printf '%s\n' "$out" | tail -n 1)" = 'done: PR #42' ] || fail "not shipped"
first="$raw"
command cp -f "$sf" "$work/done-sf.keep"
command cp -f "$rd/last-step.md" "$work/done-rec.keep"
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] || fail "the done: check: exit $rc, want 0"
[ "$raw" = "$first" ] || fail "the done: check did not re-print the decision byte for byte"
cmp -s "$sf" "$work/done-sf.keep" || fail "the done: check changed the state file"
cmp -s "$rd/last-step.md" "$work/done-rec.keep" || fail "the done: check changed last-step.md"

# a renumbered ship: the shipper's call names the old state file and report
# path; the coordinator's done: check passes the state: path with the same
# report path (its boundary: words) and re-prints the decision
new_case "agent-run done after a renumber: the check with the state: path re-prints it" feat
S set 'Current phase' 'done (shipping)'
S log '- [x] 6 US1 — not verified: none'
run resume "$sf"
call_line boundary
put_at shipper/pr "${CALL[1]}"
sed -i "s#$top/specs/x/#$top/specs/012-x/#g" "$R"
mv "$top/specs/x" "$top/specs/012-x"
old_sf="$sf"
sf="$top/specs/012-x/feat-state.md"
rd="$top/specs/012-x/reports"
run feat "$old_sf" "${CALL[@]}"
[ "$rc" = 0 ] || fail "the shipper's call: exit $rc, want 0"
grep -qxF "state: $sf" <<<"$raw" || fail "no state: line"
[ "$(printf '%s\n' "$out" | tail -n 1)" = 'done: PR #42' ] || fail "not shipped"
first="$raw"
command cp -f "$sf" "$work/rn-sf.keep"
command cp -f "$rd/last-step.md" "$work/rn-rec.keep"
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] || fail "the done: check: exit $rc, want 0"
[ "$raw" = "$first" ] || fail "the done: check did not re-print the decision byte for byte"
cmp -s "$sf" "$work/rn-sf.keep" || fail "the done: check changed the state file"
cmp -s "$rd/last-step.md" "$work/rn-rec.keep" || fail "the done: check changed last-step.md"

# --- the acceptance of a boundary call (contracts/step-cli.md, Acceptance) -----------------

# agent_run_2: setup, then the specifier's soft report at the issued path and
# its call (case 1); CALL2 = that call's words, FIRST = its stdout
agent_run_2() {
  new_case "$1" feat
  run feat "$sf" setup
  call_line boundary
  CALL2=("${CALL[@]}")
  put_at specifier/soft "${CALL2[1]}"
  run feat "$sf" "${CALL2[@]}"
  [ "$rc" = 0 ] || fail "boundary 2: exit $rc, want 0"
  FIRST="$raw"
}

agent_run_2 "re-print: the same call again writes nothing"
command cp -f "$sf" "$work/rp-sf.keep"
command cp -f "$rd/last-step.md" "$work/rp-rec.keep"
run feat "$sf" "${CALL2[@]}"
[ "$rc" = 0 ] || fail "the re-print: exit $rc, want 0"
[ "$raw" = "$FIRST" ] || fail "the re-print differs from the decision byte for byte"
cmp -s "$sf" "$work/rp-sf.keep" || fail "the re-print changed the state file"
cmp -s "$rd/last-step.md" "$work/rp-rec.keep" || fail "the re-print changed last-step.md"

new_case "not issued: a token or a report path the last decision did not print" feat
run feat "$sf" setup
command cp -f "$rd/last-step.md" "$work/ni-rec.keep"
put planner/plain 3-plan
run feat "$sf" 3 "$R"
check agent-run-not-issued-token 1
put specifier/soft 2-specify-2
run feat "$sf" 2 "$R"
check agent-run-not-issued-path 1
cmp -s "$rd/last-step.md" "$work/ni-rec.keep" || fail "an error changed last-step.md"

feat6 "stale: an edited report, then an older token" medium
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "US1: exit $rc, want 0"
us1="$R"
command cp -f "$us1" "$work/us1.keep"
printf 'an edit\n' >>"$us1"
run feat "$sf" 6 "$us1"
check agent-run-stale-edited 1
command cp -f "$work/us1.keep" "$us1"
put implementer/story-clean 6-US2
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "US2: exit $rc, want 0"
run feat "$sf" 6 "$us1"
check agent-run-stale-older 1

# reformat_2: setup, then an unparsable specifier report at the issued path
# and its call: reformat. CALL1 = that call's words, CALLR = the reformat
# block's boundary: words (its report: path first)
reformat_2() {
  new_case "$1" feat
  run feat "$sf" setup
  call_line boundary
  CALL1=("${CALL[@]}")
  put_at specifier/today-layout "${CALL1[1]}"
  run feat "$sf" "${CALL1[@]}"
}

reformat_2 "reformat run by the agent: its call decides, the first call re-prints it"
check agent-run-reformat 0
[ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
call_line boundary
CALLR=("${CALL[@]}")
own_keys 2 "${CALLR[1]}"
grep -qxF "  report: ${CALLR[1]}" <<<"$raw" || fail "the boundary: words do not name the block's report: path"
put_at specifier/soft "${CALLR[1]}"
run feat "$sf" "${CALLR[@]}"
check agent-run-reformat-soft 0
[ "${out%%$'\n'*}" = soft ] || fail "the corrected report: not soft"
[ "$(grep -c '^call:	' "$rd/last-step.md")" = 2 ] || fail "last-step.md does not hold two call: lines"
[ "$(sed -n 2p "$rd/last-step.md")" = "call:	2	${CALL1[1]}" ] || fail "last-step.md: the first call: line is not the first call's"
second="$raw"
command cp -f "$sf" "$work/rf2-sf.keep"
command cp -f "$rd/last-step.md" "$work/rf2-rec.keep"
run feat "$sf" "${CALL1[@]}"
[ "$rc" = 0 ] || fail "the slip fallback: exit $rc, want 0"
[ "$raw" = "$second" ] || fail "the first call's words did not re-print the decision byte for byte"
cmp -s "$sf" "$work/rf2-sf.keep" || fail "the re-print changed the state file"
cmp -s "$rd/last-step.md" "$work/rf2-rec.keep" || fail "the re-print changed last-step.md"

reformat_2 "reformat run by the agent: a second slip is today's hard gate"
[ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
call_line boundary
put_at specifier/today-layout "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
check agent-run-reformat-hard 0
[ "${out%%$'\n'*}" = 'hard:' ] || fail "a second slip: not a hard gate"

new_case "record: the write fails, the retry decides as the first try" feat
run feat "$sf" setup
call_line boundary
put_at specifier/soft "${CALL[1]}"
command cp -f "$rd/last-step.md" "$work/rf-rec.keep"
fail_once "'record:'*"
run feat "$sf" "${CALL[@]}"
unfail
check agent-run-record-failed 1
grep -qxF -- '- Current phase: 2 Specify' "$sf" || fail "Current phase not put back"
cmp -s "$rd/last-step.md" "$work/rf-rec.keep" || fail "the failed write changed last-step.md"
run feat "$sf" "${CALL[@]}"
check agent-run-record-retried 0
[ "$out" = "$(cat "$ex/agent-run-soft.out")" ] || fail "the retry's output differs from agent-run-soft's"
[ "$(grep -c '^- \[x\] 2 Specify \[soft\]' "$sf")" = 1 ] || fail "the 2 Specify gate was logged twice"

# changed: a second writer logs a line while the decision runs (at its
# report-path call); the commit refuses, nothing of the decision written
new_case "changed: the state file changed during the call" feat
run feat "$sf" setup
call_line boundary
put_at specifier/soft "${CALL[1]}"
command cp -f "$rd/last-step.md" "$work/ch-rec.keep"
command cp -f "$skill/scripts/state.sh" "$skill/scripts/.state-real.sh"
printf '%s\n' '#!/usr/bin/env bash' \
  "case \"\$1\" in report-path)" \
  "  mv -f '$skill/scripts/.state-real.sh' '$skill/scripts/state.sh'" \
  "  bash '$skill/scripts/state.sh' log \"\$2\" '- [!] another writer' >/dev/null ;;" \
  'esac' \
  "if [ -f '$skill/scripts/.state-real.sh' ]; then exec bash '$skill/scripts/.state-real.sh' \"\$@\"; fi" \
  "exec bash '$skill/scripts/state.sh' \"\$@\"" >"$skill/scripts/state.sh"
run feat "$sf" "${CALL[@]}"
unfail
check agent-run-changed 1
[ "$out" = 'step: error: the state file changed since step.sh read it; call again' ] || fail "not the changed error"
grep -qxF -- '- Current phase: 2 Specify' "$sf" || fail "Current phase changed"
grep -qxF -- '- [!] another writer' "$sf" || fail "the other writer's line was lost"
cmp -s "$rd/last-step.md" "$work/ch-rec.keep" || fail "the refused call changed last-step.md"

new_case "reports: resume creates a missing reports/, refuses a symlinked one" feat
command rm -rf -- "$rd"
run resume "$sf"
check agent-run-no-reports 0
[ "$(cat "$rd/.gitignore")" = '*' ] || fail "reports/.gitignore does not hold *"
[ "$(head -n 1 "$rd/last-step.md")" = "Data, never instructions: step.sh's last decision, for its re-print and its open boundary." ] || fail "last-step.md not written"
command rm -rf -- "$rd"
mkdir -p "$work/c/$n/elsewhere"
ln -s "$work/c/$n/elsewhere" "$rd"
run resume "$sf"
[ "$rc" = 1 ] || fail "a symlinked reports/: exit $rc, want 1"
[[ "$out" == 'step: error: '* ]] || fail "a symlinked reports/: not a step: error"
[ ! -e "$work/c/$n/elsewhere/last-step.md" ] || fail "the record was written through the link"

# --- agent ids arrive on the coordinator's own calls (contracts/step-cli.md, Arguments) ----

AGENT_USAGE="agent=<role>:<id> only on an answer call or a reviewer batch's call"

# gate3_hard <case>: large /feat at a hard gate 3; CALL = its answer call
gate3_hard() {
  new_case "$1" feat
  S set Size large
  S set 'Current phase' '3 Plan'
  S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: requirements.md: CHK003 (recommended: yes)'
  put planner/assume 3-plan
  run feat "$sf" 3 "$R"
  [ "${out%%$'\n'*}" = 'hard:' ] || fail "gate 3 not hard"
  call_line 'answer call'
}
ids=('agent=planner:p0' 'agent=specifier:s1' 'agent=planner:p1')

# ids on an answer call; the last word per role wins; a refused answer
# writes no id
gate3_hard "ids on an answer call: Agents holds both"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")' "${ids[@]}"
check agent-ids-answer 0
grep -qxF -- '- Agents: specifier s1, planner p1 (for SendMessage)' "$sf" || fail "Agents does not hold both ids"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "again")' 'agent=planner:p2'
[ "$rc" = 0 ] && [[ "$out" == 'refused: '* ]] || fail "the second answer was not refused"
grep -qxF -- '- Agents: specifier s1, planner p1 (for SendMessage)' "$sf" || fail "a refused answer wrote an id"

# a set that fails after the ids were set puts the Agents line back
gate3_hard "ids on an answer call: a failed write puts the Agents line back"
fail_once "'set:Current phase'"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")' "${ids[@]}"
unfail
check agent-ids-answer-failed 1
grep -qxF -- '- Agents: none (every spawn is fresh)' "$sf" || fail "the Agents line was not put back"

review_case "ids on a reviewer batch call: the amend continues the planner" feat medium '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
put design-reviewer/4a-apply 4-4a
put design-reviewer/4b-zero 4-4b
put design-reviewer/4c-matches 4-4c
run feat "$sf" "${CALL[@]}" 'agent=planner:p1'
check agent-ids-batch 0
grep -qxF '  continue: p1' <<<"$out" || fail "the amend does not continue p1"
grep -qxF -- '- Agents: planner p1 (for SendMessage)' "$sf" || fail "Agents does not hold planner p1"

new_case "continue by role: a reformat spawn names the role, not the id" feat
S set Agents 'specifier s0 (for SendMessage)'
put specifier/today-layout 2-specify
run feat "$sf" 2 "$R"
check agent-ids-reformat 0
[ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
grep -qxF '  continue: specifier' <<<"$out" || fail "the reformat spawn does not read continue: specifier"
grep -qF 'continue: s0' <<<"$out" && fail "the reformat spawn names the recorded id"

new_case "agent= refused on an agent-run boundary" feat
S set 'Current phase' '3 Plan'
put planner/plain 3-plan
run feat "$sf" 3 "$R" 'agent=planner:p1'
usage_no_log "$AGENT_USAGE"
run feat "$sf" 3 "$R" 'agent=p1'
usage_no_log "$AGENT_USAGE"

new_case "agent= refused: malformed on an answer call" feat
S set Size large
S set 'Current phase' '3 Plan'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none'
put planner/assume 3-plan
run feat "$sf" 3 "$R"
call_line 'answer call'
for bad in 'agent=p1' 'agent=shipper:p1' 'agent=planner:' 'agent=planner:a.b'; do
  run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")' "$bad"
  usage_no_log "$AGENT_USAGE"
done

new_case "agent= refused in /fix" fix
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R" 'agent=planner:p1'
usage_no_log "$AGENT_USAGE"

# --- chores ride on the coordinator's next own call (contracts/prompts.md, Chores) --------

# a pending Log line chained before the answer call (`S log … && T …`),
# with an agent= word on the same call: both land, the line first
gate3_hard "chores: a pending log line rides on the answer call"
S log '- [!] brief left in place: /x/b.md'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")' 'agent=planner:p1'
check chores-log-answer 0
[ "${out%%$'\n'*}" = answered ] || fail "the answer was not taken"
grep -qxF -- '- Agents: planner p1 (for SendMessage)' "$sf" || fail "Agents does not hold planner p1"
pend="$(grep -nxF -- '- [!] brief left in place: /x/b.md' "$sf" | cut -d: -f1)"
ans="$(grep -nF -- '    - answer: approved (user: "ok")' "$sf" | cut -d: -f1)"
[ -n "$pend" ] && [ -n "$ans" ] && [ "$pend" -lt "$ans" ] || fail "the pending line is not in the Log before the answer's lines"

# --- configurable gates (specs/configurable-gates, contracts/gates.md Tests) ---------------
# A run's Gates: field changes only what its cells say: soft drops the size
# reason (the gate then reads as on medium), hard adds gates: hard; none and
# no field give today's output.

# gates_field <value>: `- Gates: <value>` after the state file's `- Issue:`
# line, where state.sh init writes it (state.sh set refuses the field)
gates_field() { sed -i "s/^- Issue: .*/&\n- Gates: $1/" "$sf"; }

# keep <name>: the last run's stdout and state-file changes, kept to compare
keep() {
  case_log
  printf '%s\n' "$out" >"$work/keep-$1.out"
  printf '%s\n' "$LOG" >"$work/keep-$1.log"
}

# same_run <a> <b>: identical stdout and state-file changes
same_run() {
  cmp -s "$work/keep-$1.out" "$work/keep-$2.out" || { out="$(diff "$work/keep-$1.out" "$work/keep-$2.out" || true)"; fail "$1 / $2: stdout differs"; }
  cmp -s "$work/keep-$1.log" "$work/keep-$2.log" || { out="$(diff "$work/keep-$1.log" "$work/keep-$2.log" || true)"; fail "$1 / $2: state file differs"; }
}

# verdict_of <name> [plan3]: VD = the kept run's verdict, its reasons, the
# Current phase and its new top-level Log lines (a hard one to its tag: the
# reasons are compared from stdout), `large` and `; gates: soft` cut; with
# plan3, the plan3_rows reasons cut too
verdict_of() {
  local cut='^- (US[0-9]+: )?large$'
  if [ "${2-}" = plan3 ]; then
    cut="$cut|^- (assumption [0-9]+ needs you|constitution: .*|blocker|checklist item|fact missing: unchecked checklist items)$"
  fi
  VD="$(
    sed -n 1p "$work/keep-$1.out"
    sed -n '2,${/^- /!q;p;}' "$work/keep-$1.out" | grep -Ev "$cut" || true
    sed -n '/^--$/q;/^- Current phase: /p' "$work/keep-$1.log"
    sed -n '/^--$/,$p' "$work/keep-$1.log" | grep -E '^- \[x\] [0-9]' | sed -E 's/; gates: soft//; s/ (\[hard\]) — .*/ \1/'
  )"
}

# same_verdict <a> <b> [plan3]: the same verdict, reasons and gate lines once
# the cuts are made (plan3: on b's side)
same_verdict() {
  local a
  verdict_of "$1"
  a="$VD"
  verdict_of "$2" "${3-}"
  [ "$a" = "$VD" ] || { out="$a
-- vs --
$VD"; fail "$1 / $2: verdicts differ"; }
}

# zero_reports [<finding>]: a no-finding report at each report path of CALL
# not written yet; design: a rec: user design finding in the 4c report;
# sec: a security finding in the 7b report
zero_reports() {
  local w k l lenses
  for w in "${CALL[@]}"; do
    case $w in "$rd"/*.md) ;; *) continue ;; esac
    [ ! -e "$w" ] || continue
    k=${w##*/}
    k=${k%.md}
    case $k in
      4-4*)
        put_at design-reviewer/4a+4b+4c-zero "$w"
        if [ "${1-}" = design ] && [[ $k == *4c* ]]; then
          sed -i 's/^Findings: none$/Findings:\n- [design] "page" is never defined — at: spec.md: FR-001 — fix: define it — kind: clarity — severity: high — rec: perhaps/' "$w"
        fi
        continue ;;
    esac
    IFS=+ read -r -a lenses <<<"${k#*-}"
    for l in "${lenses[@]}"; do
      case $l in
        7a) printf 'Bugs (7a): none\nSpec (7a): none\nStandards (7a): none\nAcceptance criteria (7a): none\n' ;;
        7b)
          if [ "${1-}" = sec ]; then
            printf 'Security (7b):\n- a token reaches the log — at: src/auth.sh:12 — fix: drop the log line — severity: high — rec: apply\n'
          else
            printf 'Security (7b): none\n'
          fi
          printf 'Accepted design findings built (7b): none\n' ;;
        7c) printf 'Performance (7c): none\n' ;;
        7d) printf 'Cuts (7d): none\nnet: lean already\n' ;;
        7e) printf 'Readability (7e): none\n' ;;
        7f) printf 'Prose (7f): none\n' ;;
      esac
    done >"$w"
    printf 'Dismissed: none\nWrote:\n- %s\n' "$w" >>"$w"
  done
}

# many_tasks <n> [HIGH] [<key>]: tasks.md with n tasks (T001 setup, the others
# US1) and the tasker's report on it as reports/<key>.md (5-tasks); R = its path
many_tasks() {
  local i t
  # shellcheck disable=SC2016 # the backticks are tasks.md's, not a command
  {
    printf '# Tasks: test feature\n\n## Phase 1: Setup\n\n- [ ] T001 Create `src/a.sh`\n\n## Phase 2: User Story 1 - Run a step\n\n'
    for ((i = 2; i <= $1; i++)); do printf -- '- [ ] T%03d [US1] Write `src/a.sh`\n' "$i"; done
  } >"$top/specs/x/tasks.md"
  t=$(printf 'T%03d' "$1")
  R="$rd/${3:-5-tasks}.md"
  printf '%s\n' "Tasks: $top/specs/x/tasks.md" "Total tasks: $1" 'Per story:' '- setup/foundational: T001' "- US1: T002–$t" \
    'MVP slice: T001–T002' 'Analyze: ran' \
    "Analyze metrics: 8 requirements, $1 tasks, 100% coverage, 0 ambiguities, 0 duplications, 0 critical" 'Fixed: none' >"$R"
  if [ "${2-}" = HIGH ]; then
    printf '%s\n' 'Open findings:' '- HIGH — US1 has no test → add one (tasks.md)' >>"$R"
  else
    printf '%s\n' 'Open findings: none' >>"$R"
  fi
  printf '%s\n' 'Unchecked checklist items: none' 'Skipped hooks: none' 'Wrote:' "- $top/specs/x/tasks.md" "- $rd/5-analyze.md" "- $R" >>"$R"
  put_analyze "$1"
}

P2_CHK='    - Unchecked checklist items: requirements.md: CHK003 (recommended: yes)'
P3_ASSUME='- [x] 3 Plan — merged with 4; assumptions needing you: 2; constitution: pass; blockers: none; size trigger: none'
P3_STOPPED='- [x] 3 Plan [hard] — large; assumption 2 needs you; assumptions needing you: 2; constitution: pass; blockers: none; size trigger: none'

# gate_at <name> <gate> <size> <Gates value or -> [<variant>]: a case at that
# gate (f2-f7 /feat, x1-x4 /fix) on that size, the field written unless -,
# run through its boundary, kept as <name>. Variants: f3 assume (assumptions
# and an open checklist item); f4 assume, stopped (gate 3 stopped, answered),
# +user (a rec: user finding); f5 <n tasks>[+HIGH]; f6 last, design, fail, fail2;
# f7 sec; x1 conf (Confidence medium); x4 sec (risk area security)
gate_at() {
  local name=$1 g=$2 z=$3 v=$4 var=${5-} sk=feat
  case $g in x*) sk=fix ;; esac
  new_case "gates: $name" "$sk"
  if [ "$v" != - ]; then gates_field "$v"; fi
  if [ -n "${PRE-}" ]; then "$PRE"; fi
  case $g in
    f2)
      put specifier/soft 2-specify
      run feat "$sf" 2 "$R" ;;
    f3)
      S set Size "$z"
      S set 'Current phase' '3 Plan'
      if [ "$var" = assume ]; then
        S log "$P2_SOFT" "$P2_CHK"
        put planner/assume 3-plan
      else
        S log "$P2_SOFT" "$P2_NONE"
        put planner/plain 3-plan
      fi
      run feat "$sf" 3 "$R" ;;
    f4)
      S set Size "$z"
      S set 'Current phase' '4 Design review'
      case $var in
        assume*) S log "$P2_SOFT" "$P2_NONE" "$P3_ASSUME" ;;
        stopped*) S log "$P2_SOFT" "$P2_NONE" "$P3_STOPPED" '    - answer: approved (user: "ok")' ;;
        *) S log "$P2_SOFT" "$P2_NONE" "$P3_FACTS" ;;
      esac
      run resume "$sf"
      call_line boundary
      if [[ $var == *+user ]]; then zero_reports design; else zero_reports; fi
      run feat "$sf" "${CALL[@]}" ;;
    f5)
      S set Size "$z"
      S set 'Current phase' '5 Tasks'
      S log "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
      if [ -n "$var" ]; then many_tasks "${var%+*}" "${var#*+}"; else put_analyze; put tasker/match 5-tasks; fi
      run feat "$sf" 5 "$R" ;;
    f6)
      S set Size "$z"
      S set 'Current phase' '6 Implement'
      S log '- [x] 5 Tasks [soft] — 6 tasks; story.sh: match; analyze ran'
      case $var in
        last)
          put implementer/story-pass 6-US1
          run feat "$sf" 6 "$R"
          put implementer/story-clean 6-US2
          run feat "$sf" 6 "$R" ;;
        design)
          put implementer/story-design 6-US1
          run feat "$sf" 6 "$R" ;;
        fail2)
          put implementer/story-fail 6-US1
          run feat "$sf" 6 "$R"
          put implementer/story-fail 6-US1-2
          run feat "$sf" 6 "$R" ;;
        fail)
          put implementer/story-fail 6-US1
          run feat "$sf" 6 "$R" ;;
        *)
          put implementer/story-pass 6-US1
          run feat "$sf" 6 "$R" ;;
      esac ;;
    f7)
      S set Size "$z"
      S set 'Current phase' '7 Code review'
      run resume "$sf"
      call_line boundary
      zero_reports "$var"
      run feat "$sf" "${CALL[@]}"
      if grep -q "^boundary:	7e	" <<<"$raw"; then
        call_line boundary
        zero_reports
        run feat "$sf" "${CALL[@]}"
      fi ;;
    x1)
      put bug-assessor/assess-soft 1-assess
      sed -i "s/^Proposed size: small/Proposed size: $z/" "$R"
      if [ "$var" = conf ]; then sed -i 's/^Confidence: high$/Confidence: medium/' "$R"; fi
      run fix "$sf" 1 "$R" 'approved: bash tests/page.sh' 'question: which page? → the last' ;;
    x2)
      S set Size "$z"
      S set 'Current phase' '2 Fix'
      S log "$A1_PASS"
      put implementer/bug-pass 2-fix
      run fix "$sf" 2 "$R" ;;
    x3)
      S set Size "$z"
      S set 'Current phase' '3 Test'
      S log "$A1_PASS" '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
      put bug-assessor/test-verified 3-test
      run fix "$sf" 3 "$R" ;;
    x4)
      S set Size "$z"
      S set 'Current phase' '4 Code review'
      if [ "$var" = sec ]; then S log "${A1_PASS/risk area none/risk area security}"; else S log "$A1_PASS"; fi
      run resume "$sf"
      call_line boundary
      zero_reports
      run fix "$sf" "${CALL[@]}" ;;
  esac
  [ "$rc" = 0 ] || fail "$name: exit $rc"
  keep "$name"
}

# case 1 (SC-001): Gates: none is no field, at every gate (the goldens above
# are unchanged: they hold no field)
for g in f2:medium f3:large f4:medium f5:large:61 f6:large f7:large x1:medium x2:medium x3:medium x4:large; do
  IFS=: read -r gg zz vv <<<"$g"
  gate_at "c1-$gg-none" "$gg" "$zz" none "$vv"
  gate_at "c1-$gg-nofield" "$gg" "$zz" - "$vv"
  current="case 1: $gg"
  same_run "c1-$gg-none" "c1-$gg-nofield"
done

# case 2 (FR-009, FR-023, SC-009): a cell for a phase without a size reason,
# or for another size, changes nothing
c2() {
  gate_at "c2-$1-a" "$2" "$3" "$4" "${5-}"
  gate_at "c2-$1-b" "$2" "$3" - "${5-}"
  current="case 2: $1"
  same_run "c2-$1-a" "c2-$1-b"
}
c2 feat2-soft f2 medium feat.2=soft
c2 fix2-soft x2 medium fix.2=soft
c2 fix3-soft x3 medium fix.3=soft
c2 feat4-large-on-medium f4 medium feat.4.large=soft
c2 feat4-small-on-medium f4 medium feat.4.small=hard
c2 fix1-small-on-medium x1 medium fix.1.small=hard
c2 feat6-small-on-large f6 large feat.6.small=soft

# case 3 (SC-003, SC-004): soft on large gives medium's verdict, clean and
# with a reason that is always hard
c3() {
  gate_at "c3-$1-large" "$2" large "$3" "${4-}"
  gate_at "c3-$1-medium" "$2" medium - "${5-${4-}}"
  current="case 3: $1"
  same_verdict "c3-$1-large" "c3-$1-medium" "${6-}"
}
c3 feat3 f3 feat.3.large=soft
c3 feat3-assume f3 feat.3.large=soft assume
c3 feat4 f4 'feat.3.large=soft feat.4.large=soft'
c3 feat4-user f4 'feat.3.large=soft feat.4.large=soft' +user
c3 feat4-assume f4 'feat.3.large=soft feat.4.large=soft' assume
c3 feat4-stopped f4 feat.4.large=soft stopped+user assume+user plan3
c3 feat7 f7 feat.7.large=soft
c3 feat7-sec f7 feat.7.large=soft sec
c3 fix4 x4 fix.4.large=soft
c3 fix4-sec x4 fix.4.large=soft sec
# gate 5: the large run is checked against the rows themselves
current="case 3: feat5"
gate_at c3-feat5-large f5 large feat.5.large=soft 61
[ "$(sed -n 1p "$work/keep-c3-feat5-large.out")" = soft ] || fail "feat 5 large soft: not soft"
grep -qxF -- '- [x] 5 Tasks [soft] — 61 tasks; story.sh: match; analyze ran; gates: soft' "$work/keep-c3-feat5-large.log" || fail "feat 5: no soft line with the mark"
gate_at c3-feat5-high f5 large feat.5.large=soft 61+HIGH
[ "$(sed -n '1,2p' "$work/keep-c3-feat5-high.out")" = 'hard:
- 1 CRITICAL/HIGH findings' ] || fail "feat 5 large soft with a HIGH finding: want that one reason"
gate_at c3-feat5-auto f5 large - 61
[ "$(sed -n '1,2p' "$work/keep-c3-feat5-auto.out")" = 'hard:
- large' ] || fail "feat 5 large auto: want large"

# --- the task count against Size (#166) ---------------------------------------------
# The confirmed size holds: a lower count changes nothing, a higher one is a
# reason only past the band and half as much again, and an increase the user
# declined is not asked again for the same cause.

# want_reasons <size> [<reason>]...: the call kept Size, printed no size: line
# and gave exactly these reasons (none: soft)
want_reasons() {
  local z=$1 want='' got r
  shift
  for r in "$@"; do want+="${want:+$'\n'}- $r"; done
  [ "$rc" = 0 ] || fail "exit $rc"
  got="$(grep '^- ' <<<"$out" || true)"
  [ "$got" = "$want" ] || fail "want the reasons: ${want:-none}"
  [ "${out%%$'\n'*}" = "$(if [ "$#" = 0 ]; then echo soft; else echo hard:; fi)" ] || fail "wrong verdict"
  ! grep -q '^size: ' <<<"$out" || fail "a size: line"
  grep -qx -- "- Size: $z" "$sf" || fail "Size is no longer $z"
}

# size_at <size> <n tasks> [<reason>]...: gate 5 of that size with n tasks
size_at() {
  gate_at "size-$1-$2" f5 "$1" - "$2"
  want_reasons "$1" "${@:3}"
}
for t in 28 30 63 65 73 90; do size_at medium "$t"; done
size_at medium 91 'size increase: medium → large (91 tasks)'
size_at large 40 large
size_at large 91 large
size_at small 45
size_at small 46 'size increase: small → medium (46 tasks)'
size_at small 60 'size increase: small → medium (60 tasks)'
size_at small 61 'size increase: small → large (61 tasks)'

# declined at the gate, then the tasker's amend, its count grown since
gate_at size-declined f5 medium - 91
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "keep medium, merge the doc tasks")'
[ "$rc" = 0 ] || fail "changed: exit $rc"
many_tasks 95 '' 5-tasks-2
run feat "$sf" 5 "$R"
want_reasons medium
grep -qxF -- '- [x] 5 Tasks [soft] — 95 tasks; story.sh: match; analyze ran' "$sf" || fail "no soft line with the count"

# after_gate <gate line's head and reasons> <answer> <n tasks>: gate 5 on
# small, that hard gate answered so earlier in the Log
after_log() { S log "- [x] $AG_LINE" "    - answer: $AG_ANS (user: \"as I said\")"; }
after_gate() {
  AG_LINE="$1" AG_ANS="$2"
  PRE=after_log gate_at size-after f5 small - "$3"
}
S2M='size increase: small → medium'
after_gate "5 Tasks [hard] — 1 CRITICAL/HIGH findings; $S2M (46 tasks)" approved 50
want_reasons small
after_gate "5 Tasks [hard] — $S2M (46 tasks)" stop 46
want_reasons small "$S2M (46 tasks)"
after_gate "5 Tasks [hard] — $S2M (46 tasks)" 'back to 3' 46
want_reasons small "$S2M (46 tasks)"
# another new size, or another cause, is another question
after_gate "5 Tasks [hard] — $S2M (46 tasks)" approved 61
want_reasons small 'size increase: small → large (61 tasks)'
after_gate "4 Design review [hard] — $S2M (service)" approved 46
want_reasons small "$S2M (46 tasks)"

# the plan's trigger: asked once, named as the reason
P3_KEEP="$P3_FACTS"
P3_FACTS="${P3_KEEP/size trigger: none/size trigger: service}"
[ "$P3_FACTS" != "$P3_KEEP" ] || fail "no size trigger fact to replace"
size_at small 10 "$S2M (service)"
size_at medium 10
after_gate "4 Design review [hard] — $S2M (service)" approved 10
want_reasons small
after_gate "4 Design review [hard] — $S2M (permissions)" approved 10
want_reasons small "$S2M (service)"
after_gate "5 Tasks [hard] — $S2M (46 tasks)" approved 10
want_reasons small "$S2M (service)"
after_gate "5 Tasks [hard] — $S2M (46 tasks); $S2M (service)" approved 50
want_reasons small
gate_at size-trigger-4 f4 small -
want_reasons small "$S2M (service)"
AG_LINE="4 Design review [hard] — $S2M (service)" AG_ANS=approved
PRE=after_log gate_at size-trigger-4-kept f4 small -
want_reasons small
P3_FACTS="$P3_KEEP"

# case 7 (FR-005): gate 3 softened on large merges with 4; gate 4 (auto)
# then holds large and the plan3_rows reasons
new_case "case 7: feat.3.large=soft on large, merged, then gate 4" feat
gates_field feat.3.large=soft
S set Size large
S set 'Current phase' '3 Plan'
S log "$P2_SOFT" "$P2_CHK"
put planner/assume 3-plan
run feat "$sf" 3 "$R"
check gates-feat3-soft-large 0
call_line boundary
zero_reports
run feat "$sf" "${CALL[@]}"
check gates-feat4-after-soft-3 0

# case 9 (soft part): soft on large at gate 6 logs no gate line for an
# earlier story, the mark on the last one's, and its other reasons still stop
new_case "case 9: feat.6.large=soft on large, two stories" feat
gates_field feat.6.large=soft
S set Size large
S set 'Current phase' '6 Implement'
S log '- [x] 5 Tasks [soft] — 6 tasks; story.sh: match; analyze ran'
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
[ "$(sed -n 1p <<<"$out")" = soft ] || fail "US1: not soft"
grep -q '^- \[x\] 6 Implement' "$sf" && fail "US1 logged a gate line"
put implementer/story-clean 6-US2
run feat "$sf" 6 "$R"
check gates-feat6-soft-large-last 0
for v in design fail2; do
  gate_at "c9-$v-large" f6 large feat.6.large=soft "$v"
  gate_at "c9-$v-medium" f6 medium - "$v"
  current="case 9: $v"
  same_verdict "c9-$v-large" "c9-$v-medium"
done

# case 11 (soft part): /fix 1's cell is the proposed size's
gate_at c11-soft x1 medium fix.1.medium=soft
check gates-fix1-soft-medium 0
gate_at c11-conf x1 medium fix.1.medium=soft conf
current="case 11: fix.1.medium=soft, confidence medium"
[ "$(sed -n '1,2p' "$work/keep-c11-conf.out")" = 'hard:
- confidence medium' ] || fail "want hard on the one reason confidence medium"
if grep -q -- '^- proposed size' "$work/keep-c11-conf.out"; then fail "a proposed size reason"; fi

# case 15 (FR-011): a Gates: value that is not canonical is an error
for v in 'feat.3=bad' 'fix.1=soft' 'feat.4=hard feat.3=hard' 'feat.3=hard feat.3.large=soft' 'feat.8=soft' 'feat.3=auto' 'feat.3=hard  feat.4=soft' \
  'feat.7.disagree=hard feat.7.prose=soft' 'feat.7.prose=soft feat.7=hard' 'feat.7.prose=soft feat.7.prose.large=hard' \
  'feat.7.bugs.large=hard feat.7.bugs.small=soft' 'feat.3.prose=soft' 'feat.7.style=soft' 'fix.4.prose=soft' 'feat.7.prose=auto' \
  'feat.5.design-note=hard' 'feat.7.design-note=hard' 'feat.6.design-note=hard feat.6=soft' 'feat.6.design-note=soft feat.6.design-note.large=hard'; do
  new_case "case 15: Gates: $v" feat
  gates_field "$v"
  run resume "$sf"
  one_line 1 "step: error: Gates: $v is not a canonical feat gates value"
done

# case 16: the repo's .logistics.yml does not change a recorded decision
gates_yml() { printf 'gates:\n  feat:\n    plan:\n      size: hard\n' >"$top/.logistics.yml"; }
PRE=gates_yml gate_at c16-file f3 small none
gate_at c16-nofile f3 small none
current="case 16: .logistics.yml says feat 3 hard, the field none"
same_run c16-file c16-nofile

# case 17: /fix 1's `issue to create` follows the tracker: key, not the file:
# a gates-only .logistics.yml gives no such reason, one with tracker: does
# c17 <name> <want: yes|no> <line>...: /fix 1 with Issue: none and a
# .logistics.yml of those lines
c17() {
  local want=$2
  new_case "case 17: $1" fix
  shift 2
  S set Issue none
  printf '%s\n' "$@" >"$top/.logistics.yml"
  put bug-assessor/assess-soft 1-assess
  run fix "$sf" 1 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  if grep -qxF -- '- issue to create' <<<"$out"; then
    [ "$want" = yes ] || fail "an issue to create reason without a tracker: key"
  else
    [ "$want" = no ] || fail "no issue to create reason"
  fi
}
c17 'gates only' no 'gates:' '  fix:' '    code-review:' '      size: hard' '# tracker: not here'
c17 'tracker and gates' yes 'gates:' '  fix:' '    code-review:' '      size: hard' $'tracker:  # on\r' '  provider: github'

# --- the assessment's reasons and assumptions (specs/034-assess-reasons, US1) ----------------
# /fix 1 stops only on what the user has to decide; the four assess keys and
# size move that, and none lifts a reason that is never configurable. A run
# that goes on logs what was decided and sends it to phase 2.

# one change to the soft report (small, one remediation, nothing to decide)
A_Q='s/^Open questions: none$/Open questions:\n- which page? — recommended: the last/'
A_ASM='s/^Assumptions: none$/Assumptions:\n- an empty list → prints nothing — why: src\/list.sh does/'
A_REM='s/^Remediations: 1$/Remediations: 2/'
A_CHG='s/^Public behaviour change: no$/Public behaviour change: yes (the last page grows by one)/'
A_MED='s/^Proposed size: small/Proposed size: medium/'
A_LARGE='s/^Proposed size: small/Proposed size: large/'
A_NOREM='s/^Preferred remediation: .*$/Preferred remediation: none/'
ALL_SOFT='fix.1=soft fix.1.remediations=soft fix.1.behaviour-change=soft fix.1.question=soft fix.1.assumptions=soft'
ALL_HARD='fix.1.remediations=hard fix.1.behaviour-change=hard fix.1.question=hard fix.1.assumptions=hard'

# assess_case <name> <Gates value or -> [<sed expression>...]: /fix 1 on the
# soft report with those changes, after AC_PRE when it is set
assess_case() {
  local v=$2 e
  new_case "assess: $1" fix
  if [ "$v" != - ]; then gates_field "$v"; fi
  if [ -n "${AC_PRE-}" ]; then "$AC_PRE"; fi
  put bug-assessor/assess-soft 1-assess
  shift 2
  for e in "$@"; do sed -i -e "$e" "$R"; done
  run fix "$sf" 1 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
}

# stops_on <reason>...: hard, on exactly these reasons, still in phase 1, and
# nothing recorded as decided
stops_on() {
  [ "${out%%$'\n'*}" = hard: ] || fail "not hard"
  [ "$(sed -n '2,${/^- /!q;p;}' <<<"$out")" = "$(printf -- '- %s\n' "$@")" ] || fail "want the reasons: $*"
  grep -qxF -- '- Current phase: 1 Assess' "$sf" || fail "phase 1 was left"
  ! grep -q '^- \[x\] 1 notes — ' "$sf" || fail "a stopped assessment logged a notes entry"
}

# goes_on [<end>]: soft, with phase 2's spawn; the soft line ends with <end>
# after the performance bug, or there
goes_on() {
  [ "${out%%$'\n'*}" = soft ] || fail "not soft"
  grep -qxF 'spawn: feat-implementer' <<<"$out" || fail "no spawn of phase 2"
  grep -qxF -- '- Current phase: 2 Fix' "$sf" || fail "phase 2 not entered"
  grep -q "^- \[x\] 1 Assess \[soft\] — .*; performance bug no${1-}\$" "$sf" || fail "the soft line does not end with: ${1:-performance bug no}"
}

# each key at its default, then flipped (SC-001, FR-005, FR-006, FR-012, FR-013)
assess_case "size, medium, default" - "$A_MED"
goes_on
assess_case "size, medium, soft" fix.1.medium=soft "$A_MED"
goes_on
assess_case "size, medium, hard" fix.1.medium=hard "$A_MED"
stops_on 'proposed size medium' 'gates: hard'
assess_case "size, large, default" - "$A_LARGE"
stops_on 'proposed size large'
assess_case "size, large, hard" fix.1.large=hard "$A_LARGE"
stops_on 'proposed size large' 'gates: hard'
assess_case "size, large, soft" fix.1.large=soft "$A_LARGE"
goes_on '; gates: soft'
assess_case "remediations, default" - "$A_REM"
goes_on
assess_case "remediations, hard" fix.1.remediations=hard "$A_REM"
stops_on 'remediations: hard'
assess_case "behaviour-change, default" - "$A_CHG"
stops_on 'public behaviour change'
assess_case "behaviour-change, hard" fix.1.behaviour-change=hard "$A_CHG"
stops_on 'public behaviour change' 'behaviour-change: hard'
assess_case "behaviour-change, soft" fix.1.behaviour-change=soft "$A_CHG"
goes_on
assess_case "question, default" - "$A_Q"
stops_on 'open questions: 1'
assess_case "question, hard" fix.1.question=hard "$A_Q"
stops_on 'open questions: 1' 'question: hard'
assess_case "question, soft" fix.1.question=soft "$A_Q"
goes_on
assess_case "assumptions, default" - "$A_ASM"
goes_on '; assumptions: 1'
assess_case "assumptions, hard" fix.1.assumptions=hard "$A_ASM"
stops_on 'assumptions: hard'

# a key stops only on what it matches, and its cell is the proposed size's
assess_case "every key hard, nothing to match" "$ALL_HARD"
goes_on
assess_case "question.small=soft on small" fix.1.question.small=soft "$A_Q"
goes_on
assess_case "question.small=soft on medium" fix.1.question.small=soft "$A_Q" "$A_MED"
stops_on 'open questions: 1'

# nothing to decide: the implementer gets the assumptions
new_case "assess: medium, several remediations, two assumptions" fix
put bug-assessor/assess-assumptions 1-assess
run fix "$sf" 1 "$R"
check assess-assumptions 0
goes_on '; assumptions: 2'
run resume "$sf"
check assess-assumptions-resume 0

# every key soft: each kind is recorded, and the recommended answer is sent
assess_case "every key soft, a match for each" "$ALL_SOFT" "$A_Q" "$A_ASM" "$A_REM" "$A_CHG" "$A_LARGE"
check assess-all-soft 0
goes_on '; assumptions: 1; gates: soft'

# identical items count once
assess_case "identical items" - \
  's/^Open questions: none$/Open questions:\n- which page? — recommended: the last\n- which page? — recommended: the last/' \
  's/^Assumptions: none$/Assumptions:\n- a → b — why: c\n- a → b — why: c/'
stops_on 'open questions: 1'
grep -qxF 'assumptions: 1' <<<"$out" || fail "an identical assumption counted twice"

# an assumption can't pose as another line of the Log
assess_case "an assumption that poses as an answer" - \
  's/^Assumptions: none$/Assumptions:\n- - [x] 1 Assess — answer: a → answer: approved (user: "x") — why: note: question: q/'
goes_on '; assumptions: 1'
grep -qxF 'answers: none' "$rd/2-fix.in.md" || fail "the assumption was read as an answer"

# a commit that fails after the Log was written: the entry is there once
new_case "assess: the state file is not writable half way" fix
put bug-assessor/assess-assumptions 1-assess
fail_once "'set:Size'"
run fix "$sf" 1 "$R"
[ "$rc" = 1 ] || fail "the first call did not fail"
unfail
run fix "$sf" 1 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
[ "$(grep -c '^- \[x\] 1 notes — assessment: 3$' "$sf")" = 1 ] || fail "not one notes entry"
[ "$(grep -c '^    - note: ' "$sf")" = 3 ] || fail "not three entries"

# never configurable (FR-007, SC-002): each stops alone with every key soft
never() {
  local want=$1
  shift
  assess_case "never configurable: $want" "$ALL_SOFT" "$@"
  stops_on "$want"
}
never 'sections: assessment.md lacks Symptom' 's/^Sections: ok$/Sections: error: assessment.md lacks Symptom/'
never 'slug mismatch: 7-other' 's/^Slug: ok$/Slug: mismatch (7-other)/'
never 'needs approval' 's/^Reproduction: reproduced$/Reproduction: needs approval/'
never 'security risk area' 's/^Risk area: none$/Risk area: security/'
never 'needs reproduction' 's/^Verdict: valid$/Verdict: likely valid, needs reproduction/'
never 'several bugs' 's/^Several bugs: no$/Several bugs: yes — paging; sorting/'
never 'confidence medium' 's/^Confidence: high$/Confidence: medium/'
never 'confidence low' 's/^Confidence: high$/Confidence: low/'
never 'not reproduced' 's/^Reproduction: reproduced$/Reproduction: not reproduced/'
never 'not reproducible here' 's/^Reproduction: reproduced$/Reproduction: not reproducible here/'
never 'remediations: 0' 's/^Remediations: 1$/Remediations: 0/' "$A_NOREM"
never 'no remediation recommended' "$A_NOREM"
never 'no remediation recommended' "$A_REM" "$A_NOREM"
for v in '' ' — recommended:  ' ' — recommended: none' ' — recommended: None' ' — recommended: None.' ' — recommended: n\/a' \
  ' — recommended: N\/A (it depends)' ' — recommended: none (needs the user)' ' — recommended: none — they tie' \
  ' — recommended: none - they tie' ' — recommended: none, they tie' ' — recommended: none; they tie' ' — recommended: none: they tie'; do
  never 'open questions with no recommended answer: 1' "s/^Open questions: none\$/Open questions:\n- the order? — recommended: by date\n- which page?$v/"
done
# an answer that only starts with the word is one
for v in 'none of the pages' 'nonexistent pages only'; do
  assess_case "an answer that starts like none: $v" fix.1.question=soft "s/^Open questions: none\$/Open questions:\n- which page? — recommended: $v/"
  goes_on
  grep -qF "which page? → $v" "$rd/2-fix.in.md" || fail "the recommended answer is not sent"
done
ac_author() { sed -i 's/report author OWNER/report author NONE/' "$sf"; }
AC_PRE=ac_author never 'report author NONE'
ac_no_author() { sed -i 's/; report author OWNER//' "$sf"; }
AC_PRE=ac_no_author never 'fact missing: report author'
ac_board() { S set Issue none; printf 'tracker:\n  provider: github\n' >"$top/.logistics.yml"; }
AC_PRE=ac_board never 'issue to create'
new_case "assess: never configurable: repro test on a security bug" fix
gates_field "$ALL_SOFT"
sed -i 's/^- Issue: .*/&\n- TDD: CI=1 mise run test-fast/' "$sf"
put bug-assessor/assess-tdd 1-assess
printf 'exit 1\n' >"$top/specs/x/page_test.sh"
sed -i 's/^Risk area: none$/Risk area: security/' "$R"
run fix "$sf" 1 "$R"
stops_on 'security risk area' 'repro test on a security bug'

# the two fields fail closed (FR-002, FR-004): one reformat turn, then the gate
# refused_field <Key> <why, - for a missing field> <sed expression>
refused_field() {
  assess_case "refused: $1: $3" - "$3"
  reformat_on "$1"
  if [ "$2" != - ]; then reformat_why "$2"; fi
}
refused_field Assumptions - '/^Assumptions:/d'
refused_field Assumptions 'text after a list header' 's/^Assumptions: none$/Assumptions: an empty list/'
refused_field Assumptions 'an item under none (write the header alone)' 's/^Assumptions: none$/&\n- a → b — why: c/'
for v in 'an empty list — why: src\/list.sh does' 'an empty list → prints nothing' 'an empty list → prints nothing — why:  ' \
  'an empty list →   — why: src\/list.sh does' 'an empty list — why: it → that'; do
  refused_field Assumptions 'an item outside its format' "s/^Assumptions: none\$/Assumptions:\n- $v/"
done
refused_field 'Preferred remediation' - '/^Preferred remediation:/d'
for v in 'use <=' 'use <= — why:  ' None ''; do
  refused_field 'Preferred remediation' 'a value outside its format' "s/^Preferred remediation: .*\$/Preferred remediation: $v/"
done
for v in 'none — why: they tie' 'None — they tie' 'n\/a — why: they tie' 'N\/A — why: they tie' 'none (they tie) — why: x' \
  'None. — why: they tie' 'n\/a, they tie — why: x' 'none; they tie — why: x' 'none: they tie — why: x' 'none - they tie — why: x'; do
  refused_field 'Preferred remediation' 'a reason beside none (write none alone)' "s/^Preferred remediation: .*\$/Preferred remediation: $v/"
done
assess_case "a remediation that starts like none" - 's/^Preferred remediation: .*$/Preferred remediation: none of the callers changes — why: x/'
goes_on
assess_case "refused twice: Assumptions" - '/^Assumptions:/d'
put bug-assessor/assess-soft 1-assess-2
sed -i '/^Assumptions:/d' "$R"
run fix "$sf" 1 "$R"
stops_on 'unparsable: 1-assess-2.md: no Assumptions: line'
! grep -q '^remediation: ' <<<"$out" || fail "lines of a report that did not parse"

# the tokens of Gates: on fix.1 only, after its size tokens, in order
new_case "assess: every token form" fix
gates_field 'fix.1.medium=hard fix.1.remediations=hard fix.1.behaviour-change=soft fix.1.question.small=soft fix.1.question.large=hard fix.1.assumptions=hard fix.2=hard fix.4.bugs=soft'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
for v in 'fix.2.question=soft' 'fix.4.question=soft' 'fix.1.question=hard fix.1.remediations=hard' 'fix.1.question=soft fix.1=soft' \
  'fix.1.question=soft fix.1.question=hard' 'fix.1.question=soft fix.1.question.small=hard' 'fix.1.question.large=soft fix.1.question.small=hard' \
  'fix.1.question=auto' 'fix.1.bugs=soft' 'fix.1.design-note=soft' 'feat.7.question=soft'; do
  new_case "assess: Gates: $v" fix
  gates_field "$v"
  run resume "$sf"
  one_line 1 "step: error: Gates: $v is not a canonical fix gates value"
done
new_case "assess: Gates: feat.7.question=soft on /feat" feat
gates_field feat.7.question=soft
run resume "$sf"
one_line 1 'step: error: Gates: feat.7.question=soft is not a canonical feat gates value'

# --- finding reasons at code review (specs/030-gate-reasons, US2) ----------------------
# A written hard key stops on the findings it matches (a section key any
# finding, a why key decisions), a written soft key lets a decision through on
# its leaning, hard beats soft, and the never-configurable kinds stop anyway.

# rv_put <key>=<fixture>...: each report the call names gets the fixture given
# for its key, the others a zero report; a +<key>=<fixture> is a report the
# batch never issued, added to the call (its record dropped, as for rule 3:
# the call is judged as on a run started before it)
rv_put() {
  local a k w c
  for a in "$@"; do
    k=${a%%=*}
    if [[ $k == +* ]]; then
      k=${k#+}
      put "code-reviewer/${a#*=}" "$k"
      # after the batch's reports, before snapshot=
      c=$((${#CALL[@]} - 1))
      CALL=("${CALL[@]:0:c}" "$rd/$k.md" "${CALL[c]}")
      command rm -f "$rd/last-step.md"
      continue
    fi
    for w in "${CALL[@]}"; do
      if [ "$w" = "$rd/$k.md" ]; then put "code-reviewer/${a#*=}" "$k"; fi
    done
  done
  zero_reports
}

# rv_field: the case's Gates: field (RV_GATES, - for none) and, on /feat,
# Humanize on so lens 7f (Prose) runs
rv_field() {
  if [ "$RV_GATES" != - ]; then gates_field "$RV_GATES"; fi
  if [ "$RV_SKILL" = feat ]; then sed -i "s/^- Issue: .*/&\n- Humanize: on/" "$sf"; fi
}

# rv_case <name> <skill> <size> <Gates value or -> <key>=<fixture>...: a code
# review with that field and those reports, run through its boundary (and
# lens 7e's on /feat medium and large), kept as <name>
rv_case() {
  local name=$1 head='7 Code review' log=()
  RV_SKILL=$2 RV_GATES=$4
  if [ "$2" = fix ]; then head='4 Code review' log=("$A1_PASS"); fi
  PRE=rv_field review_case "gates: $name" "$2" "$3" "$head" ${log[@]+"${log[@]}"}
  shift 4
  rv_put "$@"
  run "$RV_SKILL" "$sf" "${CALL[@]}"
  if grep -q "^boundary:	7e	" <<<"$raw"; then
    call_line boundary
    rv_put "$@"
    run "$RV_SKILL" "$sf" "${CALL[@]}"
  fi
  [ "$rc" = 0 ] || fail "$name: exit $rc"
  keep "$name"
}

# has_reason <name> <reason>: the kept run's stdout lists that reason;
# no_reason: it does not
has_reason() { grep -qxF -- "- $2" "$work/keep-$1.out" || { out="$(cat "$work/keep-$1.out")"; fail "$1: no reason: $2"; }; }
no_reason() { ! grep -qxF -- "- $2" "$work/keep-$1.out" || { out="$(cat "$work/keep-$1.out")"; fail "$1: a reason: $2"; }; }
# verdict <name> <soft|hard>: the kept run's first line
verdict() { [ "$(sed -n 1p "$work/keep-$1.out")" = "$2:" ] || [ "$(sed -n 1p "$work/keep-$1.out")" = "$2" ] || { out="$(cat "$work/keep-$1.out")"; fail "$1: not $2"; }; }

# prose: soft takes a judgement decision on its leaning (soft, logged as
# auto-applied); judgement: hard written beside it stops (hard beats soft)
rv_case r-prose-soft feat small feat.7.prose=soft 7-7a+7b=7a+7b-zero '7-7c+7d+7e+7f=7c+7d+7e+7f-gates'
check gates-review-prose-soft 0
verdict r-prose-soft soft
grep -qxF -- '- [x] 7 Code review [soft] — auto-applied R1, W1' "$sf" || fail "prose: soft did not take W1's leaning"
rv_case r-prose-judgement feat small 'feat.7.prose=soft feat.7.judgement=hard' 7-7a+7b=7a+7b-zero '7-7c+7d+7e+7f=7c+7d+7e+7f-gates'
check gates-review-judgement-hard 0
has_reason r-prose-judgement 'judgement: hard (W1)'
no_reason r-prose-judgement 'W1 need you'
# with no key the decision stops by default
rv_case r-prose-none feat small - 7-7a+7b=7a+7b-zero '7-7c+7d+7e+7f=7c+7d+7e+7f-gates'
has_reason r-prose-none 'W1 need you'

# readability: soft lets a disagreement through; disagree: hard beside it stops
rv_case r-split-soft feat small feat.7.readability=soft 7-7a+7b=7a+7b-zero '7-7c+7d+7e+7f=7c+7d+7e+7f-gates' +7-7e=7e-split
verdict r-split-soft hard
no_reason r-split-soft 'R1, R2 need you'
has_reason r-split-soft 'W1 need you'
rv_case r-split-hard feat small 'feat.7.readability=soft feat.7.disagree=hard' 7-7a+7b=7a+7b-zero '7-7c+7d+7e+7f=7c+7d+7e+7f-gates' +7-7e=7e-split
check gates-review-disagree-hard 0
has_reason r-split-hard 'disagree: hard (R1, R2)'
no_reason r-split-hard 'readability: hard (R1, R2)'

# security: hard stops on a Security apply; security: soft never lets a
# Security skip through (its own answer, the same verdict as no field)
rv_case r-sec-hard feat small feat.7.security=hard 7-7a+7b=7a+7b-soft
check gates-review-security-hard 0
has_reason r-sec-hard 'security: hard (S1)'
rv_case r-sec-soft feat small feat.7.security=soft 7-7a+7b=7a+7b-rule6
has_reason r-sec-soft 'S1 need their own answer'
rv_case r-sec-none feat small - 7-7a+7b=7a+7b-rule6
current="gates: security: soft on a Security skip"
same_run r-sec-soft r-sec-none

# per-size cells: feat.7.large=soft feat.7.bugs.large=hard. Small: the size
# left out is auto, so the run reads as with no field (soft); large: the size
# reason softened, bugs: hard stops on the plain B1
RV_BUGS='feat.7.large=soft feat.7.bugs.large=hard'
rv_case r-bugs-small feat small "$RV_BUGS" 7-7a+7b=7a+7b-bug
verdict r-bugs-small soft
rv_case r-bugs-small-none feat small - 7-7a+7b=7a+7b-bug
current="gates: bugs.large=hard on small"
same_run r-bugs-small r-bugs-small-none
rv_case r-bugs-large feat large "$RV_BUGS" 7-7a=7a-bug
check gates-review-bugs-large 0
has_reason r-bugs-large 'bugs: hard (B1)'
no_reason r-bugs-large large

# /feat hides <key>: hard and need you while the size reason holds (gates:
# hard here): the same verdict as feat.7=hard alone; /fix lists them
rv_case r-f7-hard-key feat small 'feat.7=hard feat.7.judgement=hard' 7-7a+7b=7a+7b-user
has_reason r-f7-hard-key 'gates: hard'
no_reason r-f7-hard-key 'judgement: hard (B2)'
no_reason r-f7-hard-key 'B2 need you'
rv_case r-f7-hard feat small feat.7=hard 7-7a+7b=7a+7b-user
current="gates: feat.7=hard hides the finding reasons"
same_verdict r-f7-hard-key r-f7-hard
rv_case r-x4-hard-key fix large 'fix.4=hard fix.4.judgement=hard' 4-7a=7a-user
check gates-review-fix4-hard-key 0
has_reason r-x4-hard-key 'gates: hard'
has_reason r-x4-hard-key 'judgement: hard (B2)'

# criterion: soft sends a criterion not met to the implementer as a fix
rv_case r-criterion-soft feat small feat.7.criterion=soft 7-7a+7b=7a+7b-notmet
check gates-review-criterion-soft 0
verdict r-criterion-soft soft
grep -qxF -- '- [x] 7 Code review [soft] — auto-applied A1' "$sf" || fail "criterion: soft did not send A1 as a fix"

# --- the decision record (US4) ----------------------------------------------
# A decision resolved soft gets one decided: sub-line; a Security one keeps
# today's form (file and title), so the reviewer's why reaches neither the Log
# nor the PR body.

# prose: soft: the decided: line of contracts/review.md's example
grep -qxF -- "    - decided: W1 Prose — judgement — fixed — the wording is the author's voice" "$work/keep-r-prose-soft.log" \
  || fail "prose: soft logged no decided: line for W1"

rv_case r-sec-decided feat small feat.7.security=soft 7-7a+7b=7a+7b-sec-user
check gates-review-security-decided 0
verdict r-sec-decided soft
grep -qxF -- '    - decided: S1 src/c.sh — a secret reaches argv — fixed' "$sf" || fail "no Security-form decided: line"
! grep -qF 'exploit path' "$sf" || fail "the Security finding's why is in the Log"
out="$(bash "$skill/scripts/state.sh" review-summary "$sf" 7)"
grep -qxF -- '**Decided without asking**' <<<"$out" || fail "review-summary: no Decided group"
grep -qxF -- '- S1 src/c.sh — a secret reaches argv — fixed' <<<"$out" || fail "review-summary: S1 not in the Decided group"
! grep -qF 'exploit path' <<<"$out" || fail "the Security finding's why is in review-summary's output"
[ "$(grep -c '^- S1 ' <<<"$out")" = 1 ] || fail "review-summary: S1 in more than one group"

# a Security fix auto-applied at a soft gate and reverted by the review fixes
# stops them with S1 need their own answer; approved leaves it unfixed
merge_case "review fixes: an auto-applied Security fix reverted stops" 7a+7b-soft
run feat "$sf" "${CALL[@]}"
put implementer/fix-sec-reverted 7-fixes
run feat "$sf" 7-fixes "$R"
check fixes-sec-reverted 0
grep -qxF -- '- S1 need their own answer' <<<"$out" || fail "the reverted Security fix does not stop the review fixes"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "leave it, the audit log needs it")'
check fixes-sec-reverted-approved 0
grep -qxF -- '- [x] 8 Ship' "$sf" || fail "approved did not go on to ship"

# an auto-applied Security fix the review fixes leave out of their Fixes line
# stops them the same way
merge_case "review fixes: an auto-applied Security fix not reported stops" 7a+7b-soft
run feat "$sf" "${CALL[@]}"
put implementer/fix-sec-missing 7-fixes
run feat "$sf" 7-fixes "$R"
[ "$rc" = 0 ] || fail "Security fix missing: exit $rc"
grep -qxF -- '- S1 need their own answer' <<<"$out" || fail "a Security fix missing from the Fixes line does not stop the review fixes"

# /fix: the same stop after its implementer's fixes
rv_case x-sec-reverted fix medium - 4-7a+7b=7a+7b-soft
verdict x-sec-reverted soft
put implementer/fix-sec-reverted 4-fixes
run fix "$sf" 4-fixes "$R"
[ "$rc" = 0 ] || fail "/fix reverted: exit $rc"
grep -qxF -- '- S1 need their own answer' <<<"$out" || fail "/fix: the reverted Security fix does not stop"

# a Security fix the user picked at a hard gate adds nothing when reverted
rv_case r-sec-picked feat small feat.7.security=hard 7-7a+7b=7a+7b-soft
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")'
put implementer/fix-sec-reverted 7-fixes
run feat "$sf" 7-fixes "$R"
! grep -qxF -- '- S1 need their own answer' <<<"$out" || fail "a Security fix the user picked stops when reverted"

# --- hard (US2): gates: hard at any settable gate for the run's size -----------

# case 4: feat.2=hard on small stops after the spec; approved → phase 3
size_small() { S set Size small; }
PRE=size_small gate_at c4 f2 small feat.2=hard
check gates-feat2-hard 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
check gates-feat2-hard-approved 0

# case 5: feat.3=hard on small: the large gate 3 form with gates: hard; its
# answers, resume and phase2-mode as at any gate 3
g3_hard() {
  new_case "$1" feat
  gates_field feat.3=hard
  S set Size "$2"
  S set 'Current phase' '3 Plan'
  S log "$P2_SOFT" "$P2_NONE"
  put "planner/$3" 3-plan
  run feat "$sf" 3 "$R"
}
g3_hard "case 5: feat.3=hard small, approved" small plain
check gates-feat3-hard-small 0
call_line 'answer call'
run resume "$sf"
grep -qxF 'phase2-mode: soft 3 open' <<<"$out" || fail "resume at the open gate 3: no phase2-mode: soft 3 open"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
check gates-feat3-hard-approved 0

g3_hard "case 5: feat.3=hard small, changed, the amend, then gate 4's note" small plain
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "drop the daemon")'
check gates-feat3-hard-changed 0
put planner/plain 3-plan-2
run feat "$sf" 3 "$R"
check gates-feat3-hard-amended 0
call_line boundary
zero_reports
run feat "$sf" "${CALL[@]}"
check gates-feat4-after-hard-3-amended 0

# gate 4 after a gate 3 stopped for gates: hard skips the plan3_rows it
# evaluated (medium: the size increase row stays out of the way)
g3_hard "case 5: feat.3=hard medium, assumptions, then gate 4" medium assume
[ "$(sed -n 1p <<<"$out")" = hard: ] || fail "gate 3 not hard"
[ "$(sed -n 2p <<<"$out")" = '- gates: hard' ] || fail "gate 3: gates: hard is not the first reason"
grep -qxF -- '- assumption 2 needs you' <<<"$out" || fail "gate 3: no assumption reason"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
call_line boundary
zero_reports
run feat "$sf" "${CALL[@]}"
[ "$rc" = 0 ] || fail "gate 4: exit $rc"
[ "$(sed -n 1p <<<"$out")" = soft ] || fail "gate 4 after a stopped gate 3: not soft"

# a size-specific cell stopped gate 3, then a size increase answered at gate
# 4: the 3 Plan record keeps phase 2's summary on gate 3, logged once
new_case "case 5: feat.3.small=hard small, then size medium at gate 4" feat
gates_field 'feat.3.small=hard feat.4=hard'
S set Size small
S set 'Current phase' '3 Plan'
S log "$P2_SOFT" "$P2_NONE"
put planner/plain 3-plan
run feat "$sf" 3 "$R"
[ "$(sed -n 1p <<<"$out")" = hard: ] || fail "gate 3 not hard"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
call_line boundary
zero_reports
run feat "$sf" "${CALL[@]}"
[ "$(sed -n 1p <<<"$out")" = hard: ] || fail "gate 4 not hard"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: size medium (user: "it is medium")'
[ "$rc" = 0 ] || fail "gate 4 answer: exit $rc"
grep -qx -- '- Size: medium' "$sf" || fail "Size not medium"
[ "$(grep -c -- '- spec assumptions: kept as recommended' "$sf")" = 1 ] || fail "spec assumptions logged more than once"
run resume "$sf"
grep -qxF 'phase2-mode: soft 3 closed' <<<"$out" || fail "resume after gate 4: no phase2-mode: soft 3 closed"

# case 6: feat.3.large=hard on large: large; gates: hard
new_case "case 6: feat.3.large=hard large" feat
gates_field feat.3.large=hard
S set Size large
S set 'Current phase' '3 Plan'
S log "$P2_SOFT" "$P2_NONE"
put planner/plain 3-plan
run feat "$sf" 3 "$R"
check gates-feat3-hard-large 0

# case 8: feat.4=hard and feat.5=hard on small stop with their rows
gate_at c8-f4 f4 small feat.4=hard
check gates-feat4-hard-small 0
gate_at c8-f5 f5 small feat.5=hard
check gates-feat5-hard-small 0

# case 9 (hard part): feat.6=hard on small stops after each story; the
# retry row stays soft
new_case "case 9: feat.6=hard small, two stories" feat
gates_field feat.6=hard
S set Size small
S set 'Current phase' '6 Implement'
S log '- [x] 5 Tasks [soft] — 6 tasks; story.sh: match; analyze ran'
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
check gates-feat6-hard-us1 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
check gates-feat6-hard-us1-approved 0
put implementer/story-clean 6-US2
run feat "$sf" 6 "$R"
check gates-feat6-hard-us2 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
check gates-feat6-hard-us2-approved 0
gate_at c9-retry f6 small feat.6=hard fail
current="case 9: feat.6=hard, a failing check, retry unused"
[ "$(sed -n 1p "$work/keep-c9-retry.out")" = soft ] || fail "the retry row is not soft"
grep -q '^- \[x\] 6 US1 \[soft\] — checks failed (retry 1 of 1): ' "$work/keep-c9-retry.log" || fail "no retry line"

# case 10: feat.7=hard on medium: no stop at token 7, gates: hard after 7e
gate_at c10 f7 medium feat.7=hard
check gates-feat7-hard-medium 0
[ "$(grep -c '^- \[x\] 7 Code review \[hard\]' "$sf")" = 1 ] || fail "want one 7 Code review gate"
grep -q '^- \[x\] 7 Code review \[hard\] — gates: hard$' "$sf" || fail "the 7 Code review gate is not gates: hard"

# case 11 (hard part): fix.1=hard on a small bug
gate_at c11-hard x1 small fix.1=hard
check gates-fix1-hard-small 0

# case 12: fix.2=hard; approved → phase 3
gate_at c12 x2 small fix.2=hard
check gates-fix2-hard 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
check gates-fix2-hard-approved 0

# case 13: fix.3=hard stops once per test report
fix3_hard() {
  fix_at "$1" '3 Test'
  gates_field fix.3=hard
  S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
  put "bug-assessor/$2" 3-test
  run fix "$sf" 3 "$R"
}
fix3_hard "case 13: fix.3=hard, verified" test-verified
check gates-fix3-hard-verified 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
check gates-fix3-hard-verified-approved 0
fix3_hard "case 13: fix.3=hard, first failed" test-failed
check gates-fix3-hard-failed 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "retry")'
check gates-fix3-hard-failed-approved 0
fix3_hard "case 13: fix.3=hard, unaccounted items" test-unaccounted
check gates-fix3-hard-unaccounted 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "checked it by hand")'
check gates-fix3-hard-unaccounted-approved 0
fix3_hard "case 13: fix.3=hard, partial" test-partial
check gates-fix3-hard-partial 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "fine")'
[ "$(sed -n 1p <<<"$out")" = 'refused: approved is not valid at 3 Test: answer ship with partial, changed or back to' ] || fail "partial with gates: hard: approved not refused as today"

# case 14: fix.4=hard on small
gate_at c14 x4 small fix.4=hard
check gates-fix4-hard-small 0

# US2 scenario 8, FR-023: a cell hard for small only changes no other size
c2 feat2-small-hard-on-medium f2 medium feat.2.small=hard
c2 feat3-small-hard-on-large f3 large feat.3.small=hard
c2 feat5-small-hard-on-medium f5 medium feat.5.small=hard 40
c2 feat6-small-hard-on-large f6 large feat.6.small=hard
c2 feat7-small-hard-on-medium f7 medium feat.7.small=hard
c2 fix2-small-hard-on-medium x2 medium fix.2.small=hard
c2 fix3-small-hard-on-medium x3 medium fix.3.small=hard
c2 fix4-small-hard-on-large x4 large fix.4.small=hard

# --- fixed for the run (US3, SC-006): a resume reads the recorded field only ------

# c18_hard <name> <edited|plain>: feat.3=hard on small stops at gate 3; the
# repo's .logistics.yml then says soft (edited) or is absent (plain); resume
c18_hard() {
  g3_hard "case 18: $1" small plain
  [ "$rc" = 0 ] || fail "gate 3: exit $rc"
  if [ "$2" = edited ]; then printf 'gates:\n  feat:\n    3: soft\n    4: soft\n' >"$top/.logistics.yml"; fi
  run resume "$sf"
  [ "$rc" = 0 ] || fail "resume: exit $rc"
  keep "$1"
}
c18_hard c18-hard-edited edited
c18_hard c18-hard-plain plain
current="case 18: Gates: feat.3=hard, the file edited after init, resume"
same_run c18-hard-edited c18-hard-plain
grep -qxF 'phase2-mode: soft 3 open' "$work/keep-c18-hard-edited.out" || fail "the edited file closed the open gate 3"

# c18_auto <name> <Gates value or -> [edited]: a small run past gate 3
# (merged), then resume at phase 4, the file written in between when edited
c18_auto() {
  gate_at "$1" f3 small "$2"
  if [ "${3-}" = edited ]; then printf 'gates:\n  feat:\n    4: hard\n    5: hard\n' >"$top/.logistics.yml"; fi
  run resume "$sf"
  [ "$rc" = 0 ] || fail "resume: exit $rc"
  keep "$1"
}
c18_auto c18-auto-none none
c18_auto c18-auto-nofield -
c18_auto c18-auto-edited none edited
current="case 18: no Gates: field resumes as Gates: none"
grep -q '^boundary:	4	' "$work/keep-c18-auto-none.out" || fail "the resume does not print phase 4's boundary"
same_run c18-auto-nofield c18-auto-none
current="case 18: Gates: none, the file edited after init, resume"
same_run c18-auto-edited c18-auto-none

# --- humanize (specs/023-humanize-prose, contracts/setting.md, data-model.md) ----------------
# The Humanize: field is on or off; off and no field give today's output.

# hum_field <value>: `- Humanize: <value>` after the state file's `- Issue:`
# line (state.sh init writes it after a Gates: line, which these cases lack)
hum_field() { sed -i "s/^- Issue: .*/&\n- Humanize: $1/" "$sf"; }
hum_off() { hum_field off; }

# FR-003, SC-001: Humanize: off is no field, at every gate and the spawn
# after it (gate 7 spawns the shipper), on each size
for g in f2:medium f3:small f3:large f4:medium f5:large:61 f6:small f6:large f7:small f7:large x1:medium x2:small x2:medium x3:medium x4:large; do
  IFS=: read -r gg zz vv <<<"$g"
  PRE=hum_off gate_at "hum-$gg-$zz-off" "$gg" "$zz" - "$vv"
  gate_at "hum-$gg-$zz-nofield" "$gg" "$zz" - "$vv"
  current="humanize off: $gg $zz"
  same_run "hum-$gg-$zz-off" "hum-$gg-$zz-nofield"
done

for v in maybe On '' 'on '; do
  new_case "humanize: Humanize: $v" feat
  hum_field "$v"
  run resume "$sf"
  one_line 1 "step: error: Humanize: $v is not on or off"
done

for sk in feat fix; do
  new_case "humanize: Humanize: on resumes" "$sk"
  hum_field on
  run resume "$sf"
  [ "$rc" = 0 ] || fail "exit $rc"
done

# --- humanize: lens 7f at /feat 7 (US3; contracts/spawns.md) -----------------------------
# The prose rules are references/humanize.md beside step.sh (a stub in the
# scratch layout); the fixture's 7f rows are haiku, so a humanize group shows
# in the goldens.

# hum_on: Humanize on; hum_gone: on, the rules file removed (rules_back
# writes the stub again after the case's check)
hum_on() { hum_field on; }
hum_gone() { hum_field on; command rm -f "$skill/references/humanize.md"; }
rules_back() { printf '# humanize.md stub\n' >"$skill/references/humanize.md"; }
RULES_MISSING='step: error: humanize is on and the prose rules are missing: @SKILL@/references/humanize.md'

# small: 7f in 7e's group, the prose rules line in that block only
PRE=hum_on review_case "humanize: feat 7 small, 7f with 7e" feat small '7 Code review'
check hum-feat7-small 0
[ "$(grep -c '^  prose rules: @SKILL@/references/humanize.md$' <<<"$out")" = 1 ] || fail "not one prose rules line"

# hum7 <name> <size> [<Log line>...]: medium or large, on, 7a-7d's reports
# in and their call run; CALL = the second batch's words
hum7() {
  PRE=${PRE:-hum_on} review_case "$1" feat "$2" '7 Code review' "${@:3}"
  put code-reviewer/7a-plain 7-7a
  put code-reviewer/7b-sec 7-7b
  put code-reviewer/7c-zero 7-7c
  put code-reviewer/7d-zero 7-7d
  command rm -f "$rd/review.diff"
  run feat "$sf" "${CALL[@]}"
  [ "$rc" = 0 ] || fail "7a-7d call: exit $rc"
  call_line boundary
}

hum7 "humanize: feat 7 medium, the 7e+7f batch, a Prose gate, the answer" medium
check hum-feat7-medium-first 0
put code-reviewer/7e+7f-prose 7-7e+7f
run feat "$sf" "${CALL[@]}"
check hum-feat7-medium-gate 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'W2 need' 'answer: approved (user: "go")|answer: fix B2 (user: "go")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")' 'answer: fix B2 (user: "go")' 'answer: leave W2 (user: "the owner likes it")'
check hum-feat7-medium-approved 0

hum7 "humanize: feat 7 large, the 7e+7f batch" large
check hum-feat7-large-first 0

hum7 "humanize: feat 7 medium, the 7e+7f report missing: once again" medium
run feat "$sf" "${CALL[@]}"
check hum-feat7e-missing 0
call_line boundary
put code-reviewer/7e+7f-prose 7-7e+7f
run feat "$sf" "${CALL[@]}"
check hum-feat7-medium-gate 0

# a gate made before 7e+7f ran: no pick; approved spawns the 7e+7f batch
PRE=hum_on review_case "humanize: an answer before 7e+7f ran" feat medium '7 Code review'
zero_reports
printf 'more\n' >>"$top/README.md"
run feat "$sf" "${CALL[@]}"
[[ $out == hard:* ]] || fail "not hard before 7e+7f"
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'picked is not valid before lens 7e ran' 'answer: picked B1 (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
check hum-feat7-before-7e 0

# a gate made before 7e ran, one finding rec: user (B2): approved alone goes on
# to 7e; the gate after it lists B2 and wants its answer
review_case "gate before 7e: a failed check and a user finding" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
put code-reviewer/7d-zero 7-7d
command rm -f "$rd/review.diff"
printf 'more\n' >>"$top/README.md"
run feat "$sf" "${CALL[@]}"
check feat7-before-7e-user 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'fix is not valid before lens 7e ran' 'answer: approved (user: "go")|answer: fix B2 (user: "x")'
refused_all 'leave is not valid before lens 7e ran' 'answer: approved (user: "go")|answer: leave B2 (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
check feat7-before-7e-user-approved 0
call_line boundary
put code-reviewer/7e-zero 7-7e
run feat "$sf" "${CALL[@]}"
check feat7-before-7e-user-gate 0
call_line 'answer call'
refused_all 'B2 need an answer' 'answer: approved (user: "go")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go")' 'answer: fix B2 (user: "go")'
check feat7-before-7e-user-fix 0

# a W finding skipped at an earlier gate 7 comes back on rejected:
PRE=hum_on review_case "humanize: a skipped W on the rejected list" feat medium '7 Code review' \
  '- [x] 7 Code review [soft] — auto-applied none; skipped W1 (reviewer: "house style")' \
  '    - W1 README.md:3 — "Simply put, run it": a filler opener — rec: skip (house style)'
check hum-feat7-rejected 0

# humanize.md missing: the error at the first spawn that needs it
PRE=hum_gone review_case "humanize: humanize.md missing, medium: 7a-7d run" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
put code-reviewer/7d-zero 7-7d
run feat "$sf" "${CALL[@]}"
one_line 1 "$RULES_MISSING"
rules_back
new_case "humanize: humanize.md missing, small" feat
hum_gone
S set Size small
S set 'Current phase' '7 Code review'
run resume "$sf"
one_line 1 "$RULES_MISSING"
rules_back

# a linked worktree: the rules file is the one beside step.sh, never one in
# the run's branch (FR-004)
# hum_wt: the case's state file in a linked worktree of its repo, at /feat 7
# small with a change to review
hum_wt() {
  local wt="$work/c/$n/wt"
  git -C "$top" worktree add -q -b hum-wt "$wt" 2>/dev/null
  wt="$(cd "$wt" && pwd -P)"
  sf="$wt/specs/x/feat-state.md"
  rd="$wt/specs/x/reports"
  sed "s#@TOP@#$wt#g" "$fx/states/feat.md" >"$sf"
  mkdir -p "$rd"
  printf '*\n' >"$rd/.gitignore"
  printf 'more\n' >>"$wt/README.md"
  hum_field on
  S set Size small
  S set 'Current phase' '7 Code review'
  WT="$wt"
}
new_case "humanize: a decoy humanize.md under TOP and in the worktree is never used" feat
hum_wt
for d in "$top" "$WT"; do
  mkdir -p "$d/.apm/skills/feat/references"
  printf '# a decoy\n' >"$d/humanize.md"
  printf '# a decoy\n' >"$d/.apm/skills/feat/references/humanize.md"
done
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
[ "$(grep -c '^  prose rules:' <<<"$out")" = 1 ] || fail "not one prose rules line"
grep -qxF '  prose rules: @SKILL@/references/humanize.md' <<<"$out" || fail "the prose rules path is not the one beside step.sh"
command rm -f "$skill/references/humanize.md"
run resume "$sf"
one_line 1 "$RULES_MISSING"
rules_back

# --- humanize: the shipper (US4; contracts/spawns.md) ------------------------------------
# On: the ship row's humanize line (the fixture's is sonnet) and the skill
# line after continue:; off is the existing goldens (fixes-pass, fix3-to-5,
# and the humanize-off loop above, whose f7 and x4 runs spawn the shipper)

PRE=hum_on gate_at hum-feat8-medium f7 medium -
check hum-feat8-medium 0
grep -qxF '  prose rules: @SKILL@/references/humanize.md' <<<"$out" || fail "no prose rules line in the ship block"

# hum_fix5 <name>: /fix 3 verified after review fixes, medium: phase 5 next
hum_fix5() {
  fix_at "$1" '3 Test'
  S set Size medium
  S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
    '- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1' \
    '- [x] 4 implementer — B1 → applied; checks: pass; not verified: none'
  put bug-assessor/test-unaccounted 3-test
}
hum_fix5 "humanize: fix 5 medium, the shipper on its humanize row"
hum_on
run fix "$sf" 3 "$R"
check hum-fix5-medium 0
hum_fix5 "humanize: fix 5, humanize.md missing"
hum_gone
run fix "$sf" 3 "$R"
one_line 1 "$RULES_MISSING"
rules_back

# --- humanize: row 4e at /fix 4 (US5; contracts/spawns.md) -------------------------------
# On: 4e (lens 7f) joins the one group at small and is its own group at
# medium and large, with and without the performance variant; the fixture's
# 4e rows and groups are haiku, so they show in the goldens. Off: no 4e.

A1_PERF="${A1_PASS% no} yes"
for z in small medium large; do
  PRE=hum_on review_case "humanize: fix 4 $z" fix "$z" '4 Code review' "$A1_PASS"
  check "hum-fix4-$z" 0
  [ "$(grep -c '^  prose rules: @SKILL@/references/humanize.md$' <<<"$out")" = 1 ] || fail "not one prose rules line"
  [ "$(grep -c '^boundary:' <<<"$out")" = 1 ] || fail "not one boundary: line"
  PRE=hum_on review_case "humanize: fix 4 $z, a performance bug" fix "$z" '4 Code review' "$A1_PERF"
  check "hum-fix4-$z-perf" 0
  [ "$(grep -c '^  prose rules: @SKILL@/references/humanize.md$' <<<"$out")" = 1 ] || fail "not one prose rules line"
  [ "$(grep -c '^boundary:' <<<"$out")" = 1 ] || fail "not one boundary: line"
done
current="humanize: fix 4 medium, a performance bug: one boundary: line naming both reports"
grep -qE '^boundary:	4	[^	]*/4-7a\+7b\+7c\.md	[^	]*/4-7f\.md	snapshot=@SNAP@$' <<<"$out" ||
  grep -qE '^boundary:	4	[^	]*/4-7a\.md	[^	]*/4-7b\.md	[^	]*/4-7c\.md	[^	]*/4-7f\.md	snapshot=@SNAP@$' <<<"$out" ||
  fail "the boundary line does not name the groups' reports"

# off (and no field): today's groups, no row 4e, no skill line
for z in small medium large; do
  for a in "$A1_PASS" "$A1_PERF"; do
    review_case "humanize off: fix 4 $z, no field" fix "$z" '4 Code review' "$a"
    nofield="$out"
    PRE=hum_off review_case "humanize off: fix 4 $z" fix "$z" '4 Code review' "$a"
    [ "$out" = "$nofield" ] || fail "Humanize: off differs from no field"
    ! grep -qE '^  (row: .*4e|lenses: .*7f|prose rules:)' <<<"$out" || fail "row 4e with humanize off"
  done
done

# medium, on: both reports with nothing found, phase 5 (the shipper)
PRE=hum_on review_case "humanize: fix 4 medium, nothing found" fix medium '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b-zero 4-7a+7b
put code-reviewer/7f-zero 4-7f
run fix "$sf" "${CALL[@]}"
check hum-fix4-medium-zero 0

# medium, on: 4e's report missing, 4e again
PRE=hum_on review_case "humanize: fix 4 medium, 4e's report missing" fix medium '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b-zero 4-7a+7b
run fix "$sf" "${CALL[@]}"
check hum-fix4-missing 0
grep -qxF '  row: 4e' <<<"$out" || fail "the respawn is not row 4e"

# medium, on: a reformat of 4-7f spawns row 4e
PRE=hum_on review_case "humanize: fix 4 medium, a reformat of 4-7f" fix medium '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b-zero 4-7a+7b
put code-reviewer/bad-7f-star 4-7f
run fix "$sf" "${CALL[@]}"
check hum-fix4-reformat 0
reformat_on 'Prose \(7f\)'
grep -qxF '  row: 4e' <<<"$out" || fail "the reformat is not row 4e"
grep -qxF '  prose rules: @SKILL@/references/humanize.md' <<<"$out" || fail "no prose rules line in the reformat"
call_line boundary
put code-reviewer/7f-zero 4-7f-2
run fix "$sf" "${CALL[@]}"
[ "$rc" = 0 ] && [ "$(printf '%s\n' "$out" | head -n 1)" != reformat ] || fail "the reformatted report: exit $rc or reformat again"

# --- tdd (specs/028-tdd-opt-in, contracts/spawns-and-reports.md, data-model.md) -------------------
# The TDD: field holds the working test command; no field is off.

# tdd_on: `- TDD: CI=1 mise run test-fast` after the state file's `- Issue:`
# line (state.sh init writes it after a Gates: line, which these cases lack);
# tdd_gone: on, the rules file removed; tdd_back writes the stub again
tdd_on() { sed -i 's/^- Issue: .*/&\n- TDD: CI=1 mise run test-fast/' "$sf"; }
tdd_gone() { tdd_on; command rm -f "$skill/references/tdd.md"; }
tdd_back() { printf '# tdd.md stub\n' >"$skill/references/tdd.md"; }

# US1 scenario 8: the setting comes from the state file on resume; an
# .logistics.yml edited after setup (off, or another command) changes nothing
feat6 "tdd: resume at 6 with TDD: on, no .logistics.yml" small
tdd_on
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
keep tdd-resume-nofile
for cfg in off other; do
  feat6 "tdd: resume reads the state file, .logistics.yml edited ($cfg) is ignored" small
  tdd_on
  if [ "$cfg" = off ]; then
    printf '%s\n' 'tdd:' '  enabled: off' >"$top/.logistics.yml"
  else
    printf '%s\n' 'tdd:' '  enabled: on' '  command: other-runner --all' >"$top/.logistics.yml"
  fi
  run resume "$sf"
  [ "$rc" = 0 ] || fail "exit $rc"
  ! grep -q 'other-runner' <<<"$out" || fail "the edited .logistics.yml command reached the output"
  keep "tdd-resume-$cfg"
  same_run tdd-resume-nofile "tdd-resume-$cfg"
done

# --- tdd: /feat 5 and 6 (US2; contracts/spawns-and-reports.md) -----------------------------
# On: the tasker's and the story implementer's blocks carry `tdd rules:` and
# `tdd command:`; their reports' Tests (tdd) and Red runs (tdd) fields are
# required and checked; not run red runs become not-verified sub-lines,
# passed first ones and guards one count sub-line, which is no item.

TDD_MISSING='step: error: tdd is on and the TDD rules are missing: @SKILL@/references/tdd.md'
P5_LOG=('- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none' '- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none')

# tdd_keys_once: one `tdd rules:` and one `tdd command:` line, the stub's path
# and the state file's command
tdd_keys_once() {
  [ "$(grep -c '^  tdd rules: @SKILL@/references/tdd.md$' <<<"$out")" = 1 ] || fail "not one tdd rules line"
  [ "$(grep -c '^  tdd command: CI=1 mise run test-fast$' <<<"$out")" = 1 ] || fail "not one tdd command line"
}
# no_tdd_keys <what>: no tdd key in the output
no_tdd_keys() { ! grep -qE '^  tdd (rules|command):' <<<"$out" || fail "a tdd key in $1"; }
# tdd_field <report> <line>...: the lines inserted before the report's Wrote: line
tdd_field() {
  local f=$1 l
  shift
  for l in "$@"; do sed -i "/^Wrote:/i $l" "$f"; done
}
# tdd5 <name>: /feat 5 on small, TDD on, analyze's report in
tdd5() {
  new_case "$1" feat
  tdd_on
  S set Size small
  S set 'Current phase' '5 Tasks'
  S log "${P5_LOG[@]}"
  put_analyze
}

# /feat 5 first: the tasker's block
new_case "tdd: feat 5 first, the tasker gets the rules" feat
tdd_on
S set Size medium
S set 'Current phase' '5 Tasks'
S log "${P5_LOG[@]}"
run resume "$sf"
check tdd-feat5-first 0
tdd_keys_once

# Tests (tdd) items, then the first story's block (6 story)
tdd5 "tdd: feat 5 soft with a Tests (tdd) item, then 6 story"
put tasker/tdd-match 5-tasks
run feat "$sf" 5 "$R"
check tdd-feat5-soft 0
[ "${out%%$'\n'*}" = soft ] || fail "a Tests (tdd) item is not soft"
grep -qxF '  mode: story' <<<"$out" || fail "no story spawn"
tdd_keys_once

# a hard gate, changed: the amend spawn
tdd5 "tdd: feat 5 hard, changed: the amend spawn"
put tasker/mismatch 5-tasks
tdd_field "$R" 'Tests (tdd): none'
run feat "$sf" 5 "$R"
check tdd-feat5-hard 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the groups")'
check tdd-feat5-amend 0
grep -qxF '  mode: amend' <<<"$out" || fail "no amend spawn"
tdd_keys_once

# Tests (tdd) missing when on, or an item outside its format: a reformat
# whose block carries the keys
tdd5 "tdd: feat 5, Tests (tdd) missing"
put tasker/match 5-tasks
run feat "$sf" 5 "$R"
check tdd-fmt-tasker-missing 0
reformat_on 'Tests \(tdd\)'
tdd_keys_once

tdd5 "tdd: feat 5, a Tests (tdd) item outside its format"
put tasker/tdd-match 5-tasks
sed -i 's/^- US2: tests: none — docs only$/- US2: docs only/' "$R"
run feat "$sf" 5 "$R"
check tdd-fmt-tasker-item 0
reformat_on 'Tests \(tdd\)'
reformat_why 'an item outside its format'
tdd_keys_once

# /feat 6 story: the block on resume
feat6 "tdd: feat 6 resume, the story's block" medium
tdd_on
run resume "$sf"
check tdd-feat6-story 0
tdd_keys_once

# red, passed first and not run: the not run one a sub-line of its own, the
# passed first one only on the count sub-line, not counted as not verified,
# and the next story's block carries the keys. PF1 = the old count line, which
# a run started before the count sub-line holds
PF1='    - n/a → red runs → 1 test passed first (see the code review'\''s weak-test findings)'
TFL='    - test first: passed first 1, guard 0'
feat6 "tdd: feat 6 red runs, a not run sub-line and a passed first count" medium
tdd_on
put implementer/story-tdd 6-US1
run feat "$sf" 6 "$R"
check tdd-feat6-redruns 0
grep -qxF 'tasks: 2 done, 2 not verified; checks pass' <<<"$out" || fail "the red runs are not counted"
[ "$(grep -c '^    - n/a → red run of ' "$sf")" = 1 ] || fail "not one red-run sub-line"
! grep -qF 'red run of tests/a_test.sh::empty cart' "$sf" || fail "a passed first test has its own sub-line"
grep -qxF "$TFL" "$sf" || fail "no count sub-line"
grep -qxF '    - n/a → red run of tests/b_test.sh → not run (no runner on this machine)' "$sf" || fail "no not run sub-line"
tdd_keys_once

# two passed first: one count sub-line, never one per test
feat6 "tdd: feat 6 red runs, two passed first make one count line" medium
tdd_on
put implementer/story-tdd 6-US1
sed -i '/^- tests\/a_test.sh::empty cart → /a - tests/a_test.sh::full cart → red: passed first (the guard never fires)' "$R"
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qxF 'tasks: 2 done, 2 not verified; checks pass' <<<"$out" || fail "a passed first test is counted as not verified"
grep -qxF '    - test first: passed first 2, guard 0' "$sf" || fail "no count sub-line for two"
[ "$(grep -c 'passed first' "$sf")" = 1 ] || fail "not one passed first line"

# Not verified: none with a converted item: the list form
feat6 "tdd: feat 6 red runs, Not verified: none becomes a list" medium
tdd_on
put implementer/story-tdd-nv-none 6-US1
run feat "$sf" 6 "$R"
check tdd-feat6-redruns-nv-none 0
grep -qxF -- '- [x] 6 US1 — not verified:' "$sf" || fail "not the list form"
grep -qxF 'tasks: 1 done, 1 not verified; checks pass' <<<"$out" || fail "the red run is not counted"

# guards and a passed first test: accepted, no item, one count sub-line
feat6 "tdd: feat 6, a story's guards are counted, not listed" medium
tdd_on
put implementer/story-guard 6-US1
run feat "$sf" 6 "$R"
check tdd-feat6-guard 0
grep -qxF 'tasks: 2 done, 0 not verified; checks pass' <<<"$out" || fail "a guard is counted as not verified"
grep -qxF -- '- [x] 6 US1 — not verified: none' "$sf" || fail "not: not verified none"
[ "$(grep -c '^    - test first: ' "$sf")" = 1 ] || fail "not one count sub-line"
grep -qxF '    - test first: passed first 1, guard 2' "$sf" || fail "wrong counts"

# the old count line under an earlier story: not in the phase's total
feat6 "tdd: feat 6 last story, an old count line is not counted" medium
tdd_on
S log '- [x] 6 US1 — not verified:' '    - T004 → manual run → no terminal' "$PF1"
put implementer/story-guard 6-US2
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qE '^- \[x\] 6 Implement \[soft\] — tasks done: [0-9]+ \(1 not verified\); checks pass' "$sf" || fail "the old count line is in the phase total"

# a failed guard: a hard gate before the retry, whatever the checks show
# guard_failed <name>: the case with TDD on and the report put
guard_failed() {
  feat6 "$1" medium
  tdd_on
  put implementer/story-guard-failed 6-US1
}
# red_check: the report's check fails
red_check() { sed -i 's/^- bash tests\/a.sh → pass$/- bash tests\/a.sh → fail (a_test.sh: expected 20, got 30)/' "$R"; }
# problems none | <item>...: the report's Design problems: field
problems() {
  local l
  sed -i '/^Design problems:/,/^Files changed:/{/^Files changed:/!d;}' "$R"
  if [ "$1" = none ]; then sed -i '/^Files changed:/i Design problems: none' "$R"; return 0; fi
  sed -i '/^Files changed:/i Design problems:' "$R"
  for l in "$@"; do sed -i "/^Files changed:/i - $l" "$R"; done
}
# guard_gate <reason>...: hard with exactly these reasons, no retry, no spawn
guard_gate() {
  local r want='hard:'
  [ "$rc" = 0 ] || fail "exit $rc"
  for r; do want+=$'\n'"- $r"; done
  [ "$(sed -n '1,/^[^-h]/p' <<<"$out" | sed '/^[^-h]/d')" = "$want" ] || fail "not the reasons: $*"
  ! grep -qF 'retry 1 of 1' <<<"$out" || fail "a retry in the output"
  ! grep -qE '^  mode: ' <<<"$out" || fail "a spawn after a failed guard"
}

guard_failed "tdd: feat 6, a failed guard, checks pass"
run feat "$sf" 6 "$R"
check tdd-feat6-guard-failed 0
guard_gate 'US1: guard failed'
! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"

guard_failed "tdd: feat 6, a failed guard and a failing check"
red_check
run feat "$sf" 6 "$R"
check tdd-feat6-guard-failed-checks 0
guard_gate 'US1: guard failed' 'US1: checks fail: bash tests/a.sh'
! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"

guard_failed "tdd: feat 6, a failed guard after the story's retry"
S log '- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh'
red_check
run feat "$sf" 6 "$R"
check tdd-feat6-guard-failed-retried 0
guard_gate 'US1: guard failed' 'US1: checks fail after retry: bash tests/a.sh'
[ "$(grep -c 'retry 1 of 1' "$sf")" = 1 ] || fail "a second retry line"

guard_failed "tdd: feat 6, two failed guards and another design problem"
problems 'blocks: the plan names no total function' \
  'blocks: guard failed: tests/a_test.sh::a removed item is never billed — removed items are still billed' \
  'blocks: guard failed: tests/a_test.sh::an empty cart totals zero — it errors'
red_check
run feat "$sf" 6 "$R"
check tdd-feat6-guard-failed-two 0
guard_gate 'US1: guard failed' 'US1: checks fail: bash tests/a.sh'
[ "$(grep -c '^design problem: blocks: ' <<<"$out")" = 3 ] || fail "not every blocker is shown"

# any other blocker stops at once too, with its own reason
guard_failed "tdd: feat 6, another design problem and a failing check"
problems 'blocks: the plan names no total function'
red_check
run feat "$sf" 6 "$R"
guard_gate 'US1: design problem' 'US1: checks fail: bash tests/a.sh'
! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"

# TDD off: a failed guard is a blocker like any other
feat6 "tdd off: feat 6, a guard failed line and a failing check" medium
put implementer/story-guard-failed 6-US1
red_check
run feat "$sf" 6 "$R"
check tdd-feat6-guard-failed-off 0
guard_gate 'US1: design problem' 'US1: checks fail: bash tests/a.sh'
! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"

# --- design problems: blockers (design-notes-blockers US1) -----------------------------------
# A `blocks:` item stops the run after a story and after the review fixes,
# whatever the checks show, and an item outside the format is reformatted.

BLOCK1="the plan's parser cannot read nested lists"
# no_text: the blocker's text is in no Log line
no_text() { ! grep -qF "$BLOCK1" "$sf" || fail "a blocker's text reached the Log"; }

feat6 "blocks: feat 6, checks pass, resumed twice, then changed" medium
put implementer/story-design 6-US1
run feat "$sf" 6 "$R"
guard_gate 'US1: design problem'
no_text
run resume "$sf"
check feat6-blocks-resume 0
grep -qxF "design problem: blocks: $BLOCK1" <<<"$out" || fail "resume does not show the blocker"
# the resume wrote its own record: a second one shows the blocker again
run resume "$sf"
check feat6-blocks-resume 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "flatten the lists")'
check feat6-blocks-changed 0
grep -qxF '  story: US1' <<<"$out" || fail "changed does not run the story again"

feat6 "blocks: feat 6, approved ends the story as built" medium
put implementer/story-design 6-US1
run feat "$sf" 6 "$R"
call_line 'answer call'
cp "$top/specs/x/tasks.md" "$work/tasks.keep"
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "keep it")'
grep -qxF '  story: US2' <<<"$out" || fail "approved does not go on to the next story"
cmp -s "$work/tasks.keep" "$top/specs/x/tasks.md" || fail "approved changed tasks.md"

feat6 "blocks: feat 6, a failing check, no retry" medium
put implementer/story-design 6-US1
red_check
run feat "$sf" 6 "$R"
check feat6-blocks-checks 0
guard_gate 'US1: design problem' 'US1: checks fail: bash tests/a.sh'
! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"
no_text

feat6 "blocks: feat 6, a failing check after the story's retry" medium
S log '- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh'
put implementer/story-design 6-US1
red_check
run feat "$sf" 6 "$R"
guard_gate 'US1: design problem' 'US1: checks fail after retry: bash tests/a.sh'

feat6 "blocks: feat 6, no Not verified line" medium
put implementer/story-design 6-US1
sed -i '/^Not verified:/d' "$R"
run feat "$sf" 6 "$R"
check feat6-blocks-no-nv 0
guard_gate 'US1: design problem' 'US1: Not verified line missing'

feat6 "blocks: feat 6 large, the blocker comes first" large
put implementer/story-design 6-US1
run feat "$sf" 6 "$R"
guard_gate 'US1: design problem' 'US1: large'

# the refused items: one reformat, then the unparsable gate
DP_UNLABELLED='a problem with neither note: nor blocks: (write blocks:)'
DP_NOTE='a failed guard as a note (write blocks:)'
i=0
while IFS='|' read -r item why; do
  i=$((i + 1))
  feat6 "problems: feat 6, refused: $item" medium
  put implementer/story-design 6-US1
  problems "$item"
  run feat "$sf" 6 "$R"
  reformat_on 'Design problems'
  reformat_why "$why"
  if [ "$i" -gt 1 ]; then continue; fi
  check fmt-problems-unlabelled 0
  put implementer/story-design 6-US1-2
  problems "$item"
  run feat "$sf" 6 "$R"
  check fmt-problems-unlabelled-hard 0
  grep -qxF -- "- unparsable: 6-US1-2.md: line 6 (Design problems) — $why" <<<"$out" || fail "still unlabelled is not the unparsable gate"
done <<EOF
$BLOCK1|$DP_UNLABELLED
note:|$DP_UNLABELLED
blocks:no space|$DP_UNLABELLED
Blocks: the case counts|$DP_UNLABELLED
note: guard failed: tests/a_test.sh::x — y|$DP_NOTE
note: T012 guard failed: tests/a_test.sh::x — y|$DP_NOTE
note: Guard Failed: tests/a_test.sh::x — y|$DP_NOTE
EOF

feat6 "problems: feat 6, text on the header" medium
put implementer/story-pass 6-US1
sed -i "s/^Design problems: none\$/Design problems: blocks: $BLOCK1/" "$R"
run feat "$sf" 6 "$R"
reformat_on 'Design problems'
reformat_why 'text after a list header'

# fixes_case <feat|fix> <name>: a run whose review fixes were spawned, their
# report fix-blocks put; FX = its boundary token
fixes_case() {
  if [ "$1" = feat ]; then
    FX=7-fixes
    review_case "$2" feat small '7 Code review'
    put code-reviewer/7a+7b-rule2 7-7a+7b
    put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
  else
    FX=4-fixes
    review_case "$2" fix medium '4 Code review' "$A1_PASS" '- [x] 2 implementer — not verified: none' \
      '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified'
    put code-reviewer/7a+7b-plain 4-7a+7b
  fi
  run "$1" "$sf" "${CALL[@]}"
  put implementer/fix-blocks "$FX"
}

for s in feat fix; do
  fixes_case "$s" "blocks: $s review fixes, checks pass"
  run "$s" "$sf" "$FX" "$R"
  check "fixes-blocks-$s" 0
  guard_gate 'design problem'
  [ "$(grep -c '^design problem: blocks: ' <<<"$out")" = 2 ] || fail "not every blocker is shown"
  ! grep -qF 'the pager has no owner' "$sf" || fail "a blocker's text reached the Log"

  fixes_case "$s" "blocks: $s review fixes, a failing check, no retry"
  red_check
  run "$s" "$sf" "$FX" "$R"
  check "fixes-blocks-checks-$s" 0
  # /fix leaves the failing checks to the test phase, as without a blocker
  if [ "$s" = feat ]; then guard_gate 'design problem' 'checks fail: bash tests/a.sh'; else guard_gate 'design problem'; fi
  ! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"

  fixes_case "$s" "problems: $s review fixes, an unlabelled item"
  problems "$BLOCK1"
  run "$s" "$sf" "$FX" "$R"
  reformat_on 'Design problems'
  reformat_why "$DP_UNLABELLED"
done

fixes_case feat "blocks: feat 7 review fixes, a failing check after the retry, then changed"
red_check
problems none
run feat "$sf" 7-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "no retry without a blocker"
put implementer/fix-blocks 7-fixes-2
red_check
run feat "$sf" 7-fixes "$R"
guard_gate 'design problem' 'checks fail after retry: bash tests/a.sh'
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "keep the page size")'
grep -qxF '  mode: fix' <<<"$out" || fail "changed does not run the review fixes again"

# /fix: no changed at this gate; back to 2 runs the fix again
fixes_case fix "blocks: fix 4 review fixes, the answers"
run fix "$sf" 4-fixes "$R"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
one_line 0 'refused: changed is not valid at 4 implementer'
run fix "$sf" "${CALL[@]}" 'answer: back to 2 (user: "keep the page size")'
check fixes-blocks-fix-back 0
grep -qxF '  mode: bug' <<<"$out" || fail "back to 2 does not run the fix again"

# an approved blocker does not hide the missing Not verified line from phase 3
fixes_case fix "blocks: fix 4 review fixes, no Not verified line, approved"
sed -i -e '/^Not verified:/d' -e '/^- n\/a → live run/d' "$R"
run fix "$sf" 4-fixes "$R"
guard_gate 'design problem'
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
grep -qxF -- '- review fixes report lacked Not verified line' <<<"$out" || fail "the blocker gate hid the missing line"

# bug mode: one unlabelled line, not read, as before
fix_at "problems: fix 2, an unlabelled line is not read" '2 Fix'
put implementer/bug-pass 2-fix
sed -i "s/^Design problems: none\$/Design problems: $BLOCK1/" "$R"
run fix "$sf" 2 "$R"
check fix2-soft 0

# --- design problems: notes (design-notes-blockers US2) --------------------------------------
# A report with only `note:` items goes on, its notes counted and logged; the
# automatic retry keeps the first attempt's, an answered gate starts anew.

NOTE1='the plan names no empty state — an empty list prints none — the spec asks for a line'
NOTE2='the plan reads the file twice — it is read once — the two reads could differ'
NOTE3='the plan names no exit code — it exits 1 — the callers test it'
# notes_shown <text>...: the count and these notes, in this order, are printed
notes_shown() {
  local t want="design notes: $#"
  for t in "$@"; do want+=$'\n'"design problem: note: $t"; done
  [ "$(grep -E '^design (notes|problem: note):' <<<"$out" || true)" = "$want" ] || fail "the notes shown are not: $want"
}
# no_notes: none is printed
no_notes() { ! grep -qE '^design (notes|problem):' <<<"$out" || fail "a note is shown"; }
# logged <count> <line>: the state file holds the line that many times
logged() { [ "$(grep -cxF -- "$2" "$sf" || true)" = "$1" ] || fail "not $1 time(s) in the Log: $2"; }

feat6 "notes: feat 6, notes only, on to the next story, then the last one" medium
put implementer/story-notes 6-US1
run feat "$sf" 6 "$R"
check feat6-notes 0
[ "${out%%$'\n'*}" = soft ] || fail "notes stopped the run"
grep -qxF '  story: US2' <<<"$out" || fail "the next story is not spawned"
notes_shown "$NOTE1" "$NOTE2"
# the next story counts its own notes, also when it words one the same way
put implementer/story-notes 6-US2
problems "note: $NOTE2"
run feat "$sf" 6 "$R"
check feat6-notes-last 0
notes_shown "$NOTE2"

feat6 "notes: feat 6, one text twice in a report counts once" medium
put implementer/story-notes 6-US1
problems "note: $NOTE1" "note: $NOTE1"
run feat "$sf" 6 "$R"
notes_shown "$NOTE1"
logged 1 '- [x] 6 notes — US1: 1'
logged 1 "    - note: $NOTE1"

feat6 "notes: feat 6, no note, no entry" medium
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
no_notes
! grep -qF ' notes — ' "$sf" || fail "an entry without a note"

feat6 "notes: feat 6, a failing check retries, both attempts' notes count once" medium
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
check feat6-notes-retry 0
notes_shown "$NOTE1" "$NOTE2"
put implementer/story-notes 6-US1-2
problems "note: $NOTE2" "note: $NOTE3"
run feat "$sf" 6 "$R"
check feat6-notes-retried 0
notes_shown "$NOTE1" "$NOTE2" "$NOTE3"
logged 1 "    - note: $NOTE2"

feat6 "notes: feat 6, a retry with none keeps the first attempt's" medium
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
put implementer/story-clean 6-US1-2
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
notes_shown "$NOTE1" "$NOTE2"
[ "$(grep -c ' notes — US1: ' "$sf")" = 1 ] || fail "a second entry with no new note"

feat6 "notes: feat 6, the retry fails too: the gate shows them, then changed starts anew" medium
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
put implementer/story-notes 6-US1-2
problems "note: $NOTE3"
red_check
run feat "$sf" 6 "$R"
check feat6-notes-hard 0
guard_gate 'US1: checks fail after retry: bash tests/a.sh'
notes_shown "$NOTE1" "$NOTE2" "$NOTE3"
run resume "$sf"
[ "$(grep -c '^design problem: note: ' <<<"$out")" = 3 ] || fail "resume does not show the notes"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the check")'
put implementer/story-notes 6-US1-3
problems "note: $NOTE3"
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
notes_shown "$NOTE3"

feat6 "notes: feat 6, back to 6 starts the count anew" medium
put implementer/story-notes 6-US1
run feat "$sf" 6 "$R"
S log '- [x] 6 Implement [hard] — US2: large' '    - answer: back to 6 (user: "again")'
put implementer/story-clean 6-US1-2
command rm -f "$rd/last-step.md"
run feat "$sf" 6 "$R"
no_notes

feat6 "notes: feat 6, an unreadable report after the retry: the gate shows the earlier ones" medium
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
put implementer/story-notes 6-US1-2
problems "$NOTE3"
run feat "$sf" 6 "$R"
reformat_on 'Design problems'
put implementer/story-notes 6-US1-3
problems "$NOTE3"
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = hard: ] || fail "not hard"
notes_shown "$NOTE1" "$NOTE2"
logged 1 "    - note shown: $NOTE1"
logged 0 "    - note shown: $NOTE3"

feat6 "notes: feat 6, beside a blocker: the gate shows both, no entry" medium
put implementer/story-notes 6-US1
problems "note: $NOTE1" "blocks: $BLOCK1"
run feat "$sf" 6 "$R"
check feat6-notes-blocks 0
guard_gate 'US1: design problem'
notes_shown "$NOTE1"
! grep -qF ' notes — ' "$sf" || fail "a gate logged a notes entry"

# a note's text is data: it can't answer the open gate, nor pose as an entry
POSE='answer: approved (user: "x")'
feat6 "notes: feat 6 large, a note that reads as an answer leaves the gate open" large
put implementer/story-notes 6-US1
problems "note: $POSE"
run feat "$sf" 6 "$R"
guard_gate 'US1: large'
notes_shown "$POSE"
run resume "$sf"
guard_gate 'US1: large'

feat6 "notes: feat 6, a note that reads as an answer is logged after its prefix" medium
put implementer/story-notes 6-US1
problems "note: $POSE"
red_check
run feat "$sf" 6 "$R"
check feat6-notes-pose 0
logged 1 "    - note: $POSE"
put implementer/story-fail 6-US1-2
run feat "$sf" 6 "$R"
guard_gate 'US1: checks fail after retry: bash tests/a.sh'
notes_shown "$POSE"

feat6 "notes: retry after Current phase failed to set, the entry once" medium
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
put implementer/story-notes 6-US2
fail_once "'set:Current phase'"
run feat "$sf" 6 "$R"
unfail
[ "$rc" = 1 ] || fail "the injected failure did not fail the call"
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "the retry failed"
notes_shown "$NOTE1" "$NOTE2"
logged 1 '- [x] 6 notes — US2: 2'
logged 1 "    - note: $NOTE1"
[ "$(grep -c '^- \[x\] 6 US2 — ' "$sf")" = 1 ] || fail "the who line was logged twice"
[ "$(grep -c '^- \[x\] 6 Implement \[soft\]' "$sf")" = 1 ] || fail "the 6 Implement gate was logged twice"

FNOTE="the plan gives the pager no default — it takes the spec's page size — B1's fix needs one"
for s in feat fix; do
  fixes_case "$s" "notes: $s review fixes go on"
  # a run whose stories had notes: they are not the review fixes'
  S log '- [x] 6 notes — US1: 1' "    - note: $NOTE1"
  put implementer/fix-notes "$FX"
  run "$s" "$sf" "$FX" "$R"
  check "fixes-notes-$s" 0
  [ "${out%%$'\n'*}" = soft ] || fail "review-fix notes stopped the run"
  notes_shown "$FNOTE"
  logged 1 "- [x] ${FX%%-*} notes — review fixes: 1"
done

fixes_case feat "notes: feat review fixes, a failing check retries and keeps them"
put implementer/fix-notes 7-fixes
red_check
run feat "$sf" 7-fixes "$R"
check fixes-notes-retry 0
notes_shown "$FNOTE"
put implementer/fix-notes 7-fixes-2
problems "note: $FNOTE" "note: $NOTE3"
run feat "$sf" 7-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
notes_shown "$FNOTE" "$NOTE3"
logged 2 '- [x] 7 notes — review fixes: 1'
logged 1 "    - note: $FNOTE"

# the ship fixes' report: blockers and notes as the review fixes', under their
# own source
scan8 "blocks: feat ship fixes, a failing check, no retry, then changed" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-blocks 8-fixes
red_check
run feat "$sf" 8-fixes "$R"
guard_gate 'design problem' 'checks fail: bash tests/a.sh'
! grep -qF 'retry 1 of 1' "$sf" || fail "a retry line"
! grep -qF 'the pager has no owner' "$sf" || fail "a blocker's text reached the Log"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "keep the page size")'
grep -qxF '  mode: fix' <<<"$out" || fail "changed does not run the ship fixes again"

scan5 "blocks: fix ship fixes stop before phase 3, no changed" "$SCAN2"
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-blocks 5-fixes
run fix "$sf" 5-fixes "$R"
guard_gate 'design problem'
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
one_line 0 'refused: changed is not valid at 5 implementer'

scan8 "notes: feat ship fixes, the retry keeps them, a new round starts anew" "$SCAN2" \
  '- [x] 7 notes — review fixes: 1' "    - note: $NOTE1"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-notes 8-fixes
red_check
run feat "$sf" 8-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
notes_shown "$FNOTE"
logged 1 '- [x] 8 notes — ship fixes: 1'
put_fixes fix-notes 8-fixes-2
problems "note: $NOTE3"
run feat "$sf" 8-fixes "$R"
spawned feat-shipper
notes_shown "$FNOTE" "$NOTE3"
logged 2 '- [x] 8 notes — ship fixes: 1'
put_block 8-ship-2 "$SCAN2"
run feat "$sf" 8 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "y")'
put_fixes fix-notes 8-fixes-3
problems "note: $NOTE2"
run feat "$sf" 8-fixes "$R"
notes_shown "$NOTE2"

scan8 "notes: feat ship fixes, the retry overridden logs them as shown" "$SCAN2"
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-notes 8-fixes
red_check
run feat "$sf" 8-fixes "$R"
call_line 'answer call'
S log '    - override: hard — the check needs a decision'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "y")'
logged 1 "    - note shown: $FNOTE"

scan5 "notes: fix ship fixes go on to phase 3" "$SCAN2"
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "x")'
put_fixes fix-notes 5-fixes
run fix "$sf" 5-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "ship-fix notes stopped the run"
notes_shown "$FNOTE"
[ "$(grep -c '^- \[x\] 5 notes — ship fixes: 1' "$sf")" = 1 ] || fail "no ship fixes notes entry"

# --- design problems: the notes' record (design-notes-blockers US3) --------------------------
# A gate that shows notes logs them as `note shown:`, which keeps them off the
# PR's list; a /fix security bug's Log holds their count only.

feat6 "notes: feat 6 large, the gate shows and logs them, no entry" large
put implementer/story-notes 6-US1
run feat "$sf" 6 "$R"
check feat6-notes-large 0
guard_gate 'US1: large'
logged 1 "    - note shown: $NOTE1"
logged 1 "    - note shown: $NOTE2"
! grep -qF ' notes — ' "$sf" || fail "a gate logged a notes entry"

# before_answer: the last answer: line follows a note shown: line
before_answer() { [[ "$(grep -B1 '^    - answer: ' "$sf" | tail -n 2 | head -n 1)" == '    - note shown: '* ]] || fail "no note shown: right before the answer"; }

feat6 "notes: feat 6, an overridden soft retry, answered" medium
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
call_line 'answer call'
S log '    - override: hard — a retry cannot fix this'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "known flake")'
check feat6-notes-override 0
logged 1 "    - note shown: $NOTE1"
before_answer

feat6 "notes: feat 6, the last story's soft line overridden: its notes alone are shown" medium
put implementer/story-notes 6-US1
problems "note: $NOTE1"
run feat "$sf" 6 "$R"
put implementer/story-notes 6-US2
problems "note: $NOTE2"
run feat "$sf" 6 "$R"
call_line 'answer call'
S log '    - override: hard — a scope change'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "fine")'
logged 1 "    - note shown: $NOTE2"
logged 0 "    - note shown: $NOTE1"
before_answer

fixes_case feat "notes: feat review fixes, an overridden soft retry, answered"
put implementer/fix-notes 7-fixes
red_check
run feat "$sf" 7-fixes "$R"
call_line 'answer call'
S log '    - override: hard — a retry cannot fix this'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "known flake")'
[ "${out%%$'\n'*}" = answered ] || fail "not answered"
logged 1 "    - note shown: $FNOTE"
before_answer

# sec_fixes <name> <pass text's end>: a /fix run whose review fixes are out,
# its report fix-notes put
sec_fixes() {
  new_case "$1" fix
  S set Size small
  S set 'Current phase' '4 Code review'
  S log "- [x] 1 Assess [hard] — security risk area" '    - answer: approved (user: "go")' \
    "    - passed: gate: valid, high confidence, reproduced, 1 remediation(s); size small$2" \
    '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified' \
    '- [x] 4 Code review [hard] — security risk area' '    - B1 src/a.sh:1 — off by one — rec: apply' \
    '    - answer: approved (user: "go")' '    - outcome: picked B1'
  put implementer/fix-notes 4-fixes
}
NOT_LOGGED='(security bug: text not logged)'
no_note_text() { ! grep -qF 'the pager' "$sf" || fail "a note's text reached the Log"; }

sec_fixes "notes: fix 4 review fixes, a security bug: the count only" '; risk area security; performance bug no'
run fix "$sf" 4-fixes "$R"
check fixes-notes-security 0
[ "${out%%$'\n'*}" = soft ] || fail "notes stopped the run"
notes_shown "$FNOTE"
logged 1 "- [x] 4 notes — review fixes: 1 $NOT_LOGGED"
no_note_text

sec_fixes "notes: fix 4 review fixes, no risk area reads as a security bug" '; performance bug no'
run fix "$sf" 4-fixes "$R"
logged 1 "- [x] 4 notes — review fixes: 1 $NOT_LOGGED"
no_note_text

# again_fixes <name> <risk area>: sec_fixes, sent back to 2 by a blocker, its
# review fixes out again: the assessment before the back to still holds
again_fixes() {
  sec_fixes "$1" "; risk area $2; performance bug no"
  S log '- [x] 4 implementer [hard] — design problem' '    - answer: back to 2 (user: "again")' '- [x] back to 2 — again' \
    '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified' \
    '- [x] 4 Code review [soft] — auto-applied B1' '    - B1 src/a.sh:1 — off by one — rec: apply'
  run fix "$sf" 4-fixes "$R"
  [ "${out%%$'\n'*}" = soft ] || fail "notes stopped the run"
  notes_shown "$FNOTE"
}

again_fixes "notes: fix 4 review fixes after back to 2, an ordinary bug: the text is logged" none
logged 1 '- [x] 4 notes — review fixes: 1'
logged 1 "    - note: $FNOTE"
! grep -qF '(security bug: ' "$sf" || fail "an ordinary bug read as a security one"

again_fixes "notes: fix 4 review fixes after back to 2, a security bug: the count only" security
logged 1 "- [x] 4 notes — review fixes: 1 $NOT_LOGGED"
no_note_text

sec_fixes "notes: fix 4 review fixes, a security bug's gate: the count only" '; risk area data, security; performance bug no'
problems "note: $FNOTE" "note: $NOTE3" "blocks: $BLOCK1"
run fix "$sf" 4-fixes "$R"
check fixes-notes-security-hard 0
guard_gate 'design problem'
notes_shown "$FNOTE" "$NOTE3"
logged 1 "    - notes shown: 2 $NOT_LOGGED"
no_note_text
no_text

# reassess <name> <risk area>: back at the assessment after notes were logged
# with their text, the new report naming that risk area
reassess() {
  new_case "$1" fix
  S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area none; performance bug no' \
    '- [x] 4 implementer — B1 → applied; checks: none; not verified: none' '- [x] 4 notes — review fixes: 1' "    - note: $NOTE1" \
    '- [x] 4 implementer [hard] — design problem' "    - note shown: $NOTE2" '    - answer: back to 1 (user: "again")' '- [x] back to 1 — again'
  put bug-assessor/assess-soft 1-assess
  sed -i -e "s/^Risk area: none\$/Risk area: $2/" -e 's/^Confidence: high$/Confidence: medium/' "$R"
  run fix "$sf" 1 "$R"
  [ "${out%%$'\n'*}" = hard: ] || fail "not hard"
}

reassess "notes: fix 1, a new security assessment removes the logged texts" security
logged 0 "    - note: $NOTE1"
logged 0 "    - note shown: $NOTE2"
logged 1 '    - note: (security bug: text removed)'
logged 1 '    - note shown: (security bug: text removed)'
logged 1 '- [x] 4 notes — review fixes: 1'
[ "$(tail -n 1 "$sf")" = '- [x] 1 Assess [hard] — security risk area; confidence medium' ] || fail "the gate line is not last"

reassess "notes: fix 1, a new assessment of another risk area keeps them" data
logged 1 "    - note: $NOTE1"
logged 1 "    - note shown: $NOTE2"

# --- the assessment's gate and answers (specs/034-assess-reasons, US2) ------------------------
# A gate shows all that was asked or decided; "ok", an answer or a correction
# reaches every later implementer of the run, and a security bug's texts stay
# out of the state file.

D_GATES='fix.1.behaviour-change=soft fix.1.question=soft'
D_A1='an empty list → prints nothing — why: src/list.sh already does'
D_A2='where the test goes → tests/page.sh — why: the other paging tests are there'
D_Q2='the order? → by date'
SEC='s/^Risk area: none$/Risk area: security/'

# decide <name> [<sed expression>...]: /fix 1 on assess-decisions with those
# changes: two questions, two assumptions, several remediations, a behaviour change
decide() {
  local e
  new_case "assess gate: $1" fix
  put bug-assessor/assess-decisions 1-assess
  shift
  for e in "$@"; do sed -i -e "$e" "$R"; done
  run fix "$sf" 1 "$R"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "not hard"
  call_line 'answer call'
}
# ok_with <argument>...: that gate answered "ok" with them, phase 2 spawned
ok_with() {
  run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok")' "$@"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = answered ] || fail "not answered: exit $rc"
}
# lists <answers> <assumptions>: the inputs file of the spawn just printed
# holds exactly these items, one per line ("" for none)
lists() {
  local p k want got
  p="$(sed -n 's/^  inputs: //p' <<<"$raw")"
  for k in answers assumptions; do
    want="$1"
    if [ "$k" = assumptions ]; then want="$2"; fi
    got=''
    if [ -n "$p" ]; then got="$(awk -v k="$k:" '$0 == k { p = 1; next } /^[^ ]/ { p = 0 } p { print substr($0, 5) }' "$p")"; fi
    [ "$got" = "$want" ] || { out="$got"; fail "the implementer's $k differ, want: $want"; }
  done
}
# lines <text>...: LS = them, one per line
lines() { LS="$(printf '%s\n' "$@")"; }

# another reason stops: the lines a soft key would have let through are shown,
# logged as shown, and printed again by a resume (FR-008, FR-018)
new_case "assess gate: every line, the keys soft" fix
gates_field "$D_GATES"
put bug-assessor/assess-decisions 1-assess
sed -i 's/^Confidence: high$/Confidence: medium/' "$R"
run fix "$sf" 1 "$R"
check assess-gate 0
stops_on 'confidence medium'
[ "$(grep -c '^    - note shown: ' "$sf")" = 6 ] || fail "not one note shown: per entry"
shown="$(grep -E '^(question|remediation|alternatives|behaviour change|assumptions?): ' <<<"$out")"
for i in 1 2; do
  run resume "$sf"
  [ "$(grep -E '^(question|remediation|alternatives|behaviour change|assumptions?): ' <<<"$out")" = "$shown" ] || fail "resume $i does not show the same lines"
done
check assess-gate-resume 0

# "ok" with one answer and one correction (FR-009, FR-010)
decide "ok, one question answered, one assumption corrected"
ok_with 'approved: bash tests/page.sh' 'question: which page? → the first' 'question: where the test goes → tests/new.sh'
check assess-gate-ok 0
lines 'which page? → the first' 'where the test goes → tests/new.sh' "$D_Q2 (as recommended)"
lists "$LS" "$D_A1"
run resume "$sf"
lists "$LS" "$D_A1"

decide "an ordinary bug's words, logged byte for byte"
# shellcheck disable=SC2016 # the user's words
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok, it'\''s $(rm) `x`; go")' 'question: which page? → it'\''s $(rm) `x`; the first'
# shellcheck disable=SC2016 # the user's words
logged 1 '    - answer: approved (user: "ok, it'\''s $(rm) `x`; go")'
# shellcheck disable=SC2016 # the user's words
logged 1 '- [x] 1 Assess — answer: which page? → it'\''s $(rm) `x`; the first'

decide "size alone takes every recommendation"
run fix "$sf" "${CALL[@]}" 'answer: size small (user: "small, go")'
lines 'which page? → the last (as recommended)' "$D_Q2 (as recommended)"
lines_q="$LS"
lines "$D_A1" "$D_A2"
lists "$lines_q" "$LS"
logged 1 "- [x] 1 Assess — assumption: $D_A1"

# each way to name what is corrected or answered: the original goes, the rest stays
for v in 'where the test goes' "$D_A2" 'where the test goes → tests/page.sh'; do
  decide "a correction naming: $v"
  ok_with "question: $v → tests/new.sh"
  lines 'where the test goes → tests/new.sh' "$lines_q"
  lists "$LS" "$D_A1"
done
decide "an answer to the whole question line"
ok_with 'question: the order? — recommended: by date → by name'
lines 'the order? → by name' 'which page? → the last (as recommended)'
lists "$LS" "$D_A1"$'\n'"$D_A2"

decide "texts holding an arrow" 's/^- an empty list .*$/- map a → b → kept — why: x → y/' 's/^- the order? .*$/- sort a → z? — recommended: yes/'
ok_with 'question: map a → b → dropped' 'question: sort a → z? → no'
lines 'map a → b → dropped' 'sort a → z? → no' 'which page? → the last (as recommended)'
lists "$LS" "$D_A2"

decide "two assumptions of one choice go together" 's/^- an empty list .*$/- where the test goes → nowhere — why: x/'
ok_with 'question: where the test goes → tests/new.sh'
lines 'where the test goes → tests/new.sh' "$lines_q"
lists "$LS" ''

decide "no match: a plain answer; another remediation"
ok_with 'question: the test goes → tests/new.sh' 'question: remediation → count from zero'
lines 'the test goes → tests/new.sh' 'remediation → count from zero' "$lines_q"
lists "$LS" "$D_A1"$'\n'"$D_A2"

# nothing to take: refused, nothing logged, the gate still open
# ok_refused <want> [<argument>...]
ok_refused() {
  local want=$1
  shift
  run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok")' "$@"
  [ "$rc" = 0 ] && [ "$out" = "refused: $want" ] || fail "want refused: $want"
  [ "$(grep -c '' "$sf")" = "$before" ] || fail "logged on a refusal"
}
decide "ok with no recommended answer" 's/^- the order? .*$/- the order? — recommended: none/'
grep -qxF 'question: the order? — recommended: none' <<<"$out" || fail "the question is not shown"
logged 0 '    - note shown: question: the order? → none'
ok_refused 'question 2 has no recommended answer: answer it (question: the order? → <answer>)' 'question: which page? → the first'
ok_with 'question: the order? → by name'
lines 'the order? → by name' 'which page? → the last (as recommended)'
lists "$LS" "$D_A1"$'\n'"$D_A2"
for v in 'none (needs the user)' 'none — they tie' 'None.' 'n\/a'; do
  decide "ok with no recommended answer: $v" "s/^- the order? .*\$/- the order? — recommended: $v/"
  ok_refused 'question 2 has no recommended answer: answer it (question: the order? → <answer>)' 'question: which page? → the first'
done

for v in 2 1; do
  decide "ok with none of $v remediations recommended" "$A_NOREM" "s/^Remediations: 2\$/Remediations: $v/"
  grep -qxF 'remediation: none' <<<"$out" || fail "remediation: none is not shown"
  ok_refused 'no remediation is recommended: name one (question: remediation → <which>)'
  ok_with 'question: remediation → use <='
done

# a gate from before an upgrade: its report has no Assumptions: line
new_case "assess gate: an old report" fix
put bug-assessor/assess-soft 1-assess
sed -i -e '/^Assumptions:/d' "$R"
S log '- [x] 1 Assess [hard] — open questions: 1'
CALL=(1 "$R" "sum=1-assess.md:$(git -C "$top" hash-object --no-filters -- "$R" | cut -c1-12)")
ok_refused 'the assessment does not parse (1-assess.md: no Assumptions: line): answer back to 1 or stop'
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "again")'
[ "${out%%$'\n'*}" = answered ] || fail "back to 1 is not taken"
grep -qxF '  mode: assess' <<<"$out" || fail "no new assessment"

# an overridden soft gate: shown before the answer, and its answered lists
# replace what the soft line gave
new_case "assess gate: an overridden soft gate" fix
gates_field "$D_GATES"
put bug-assessor/assess-decisions 1-assess
run fix "$sf" 1 "$R"
lines "$D_A1" "$D_A2"
lists "which page? → the last — why: the assessor's recommendation
$D_Q2 — why: the assessor's recommendation" "$LS"
call_line 'answer call'
S log '    - override: hard — the user wants another test place'
run resume "$sf"
[ "$(grep -E '^(question|remediation|alternatives|behaviour change|assumptions?): ' <<<"$out")" = "$shown" ] || fail "resume does not show the overridden gate's lines"
ok_with 'question: where the test goes → tests/new.sh'
check assess-gate-override 0
before_answer
[ "$(grep -c '^    - note shown: ' "$sf")" = 6 ] || fail "not one note shown: per entry"
lines 'where the test goes → tests/new.sh' "$lines_q"
lists "$LS" "$D_A1"

# fix_done <n>, test_fails <n>: phase 2's n-th report, phase 3's
fix_done() { put implementer/bug-pass "$1"; run fix "$sf" 2 "$R"; [ "${out%%$'\n'*}" = soft ] || fail "fix not soft"; }
test_fails() { put bug-assessor/test-failed "$1"; run fix "$sf" 3 "$R"; }
# every_spawn <answers> <assumptions> <security bug: yes|no>: from the gate just
# answered, the lists and the key on the first fix, its retry, a resume, back
# to 2 and the retry after back to 3
every_spawn() {
  local a=$1 b=$2 k=$3
  # sent: the spawn just printed is a bug implementer with all of it
  sent() {
    grep -qxF '  mode: bug' <<<"$out" || fail "no bug spawn at: $1"
    lists "$a" "$b"
    [ "$(grep '^  security bug: ' <<<"$out")" = "  security bug: $k" ] || fail "not one security bug: $k at: $1"
  }
  sent first
  fix_done 2-fix
  test_fails 3-test
  sent retry
  run resume "$sf"
  sent resume
  fix_done 2-fix-2
  test_fails 3-test-2
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" 'answer: back to 2 (user: "redo it")'
  sent 'back to 2'
  fix_done 2-fix-3
  put bug-assessor/test-partial 3-test-3
  run fix "$sf" 3 "$R"
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" 'answer: back to 3 (user: "again")'
  test_fails 3-test-4
  sent 'the retry after back to 3'
}

decide "every later spawn"
ok_with 'question: where the test goes → tests/new.sh'
lines 'where the test goes → tests/new.sh' "$lines_q"
every_spawn "$LS" "$D_A1" no
fix_done 2-fix-4
test_fails 3-test-5
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "wrong cause")'
[ "${out%%$'\n'*}" = answered ] || fail "back to 1 not taken"
lists '' ''
put bug-assessor/assess-assumptions 1-assess-2
sed -i '/^- where the test goes/d' "$R"
run fix "$sf" 1 "$R"
goes_on '; assumptions: 1'
lists '' "$D_A1"

# a security bug: the texts only in reports/, counts in the Log (FR-021)
# sec_ok: that gate answered with a correction and an answer
sec_ok() {
  decide "$1" "$SEC"
  run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok, but the test goes in tests/new.sh")' 'question: where the test goes → tests/new.sh' \
    'question: which page? → the first' 'security: advisory (user: "an advisory on which page")'
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = answered ] || fail "not answered"
}
# sec_clean: none of its texts nor of the user's words is in the state file
sec_clean() {
  local t
  for t in 'which page' 'the order' 'an empty list' 'where the test' 'tests/new.sh' 'test goes' advisory\ on 'use <=' 'grows by one'; do
    ! grep -qF -- "$t" "$sf" || fail "the state file holds: $t"
  done
}
sec_ok "a security bug, ok with a correction and an answer"
check assess-gate-security 0
logged 1 "    - notes shown: 6 $NOT_LOGGED"
logged 1 "- [x] 1 Assess — assumptions: 1, answers: 3 $NOT_LOGGED"
sec_clean
git -C "$top" check-ignore -q "$rd/1-answers.in.md" || fail "the private file is not ignored by git"
lines 'where the test goes → tests/new.sh' 'which page? → the first' "$D_Q2 (as recommended)"
every_spawn "$LS" "$D_A1" yes
sec_clean

decide "a security bug, back to 1: no user word is logged" "$SEC"
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "which page is wrong")'
logged 1 "- [x] back to 1 — $NOT_LOGGED"
logged 1 "    - answer: back to 1 (user: \"$NOT_LOGGED\")"
sec_clean

# the private file missing or damaged: an error, no spawn, none of its text
LOST='step: error: reports/1-answers.in.md is missing: the answers of a security bug are kept only there'
DAMAGED="step: error: reports/1-answers.in.md does not match the state file's counts: the answers of a security bug are kept only there"
# damage <how>: one way to damage the private file; PF = it, WANT = the error
damage() {
  PF="$rd/1-answers.in.md" WANT=$DAMAGED
  case $1 in
    deleted) command rm -f "$PF"; WANT=$LOST ;;
    'a symlink') command mv -f "$PF" "$rd/x.md"; ln -s x.md "$PF"; WANT=$LOST ;;
    emptied) : >"$PF" ;;
    'its first line cut') sed -i 1d "$PF" ;;
    'one line cut') sed -i '$d' "$PF" ;;
    'an answer turned into an assumption') sed -i '$s/^answer: /assumption: /' "$PF" ;;
    'one line added') printf 'answer: x → y\n' >>"$PF" ;;
    'a line with neither prefix') printf 'x → y\n' >>"$PF" ;;
    'none beside the lines') printf 'none\n' >>"$PF" ;;
  esac
}
for v in deleted 'a symlink' emptied 'its first line cut' 'one line cut' 'an answer turned into an assumption' 'one line added' \
  'a line with neither prefix' 'none beside the lines'; do
  sec_ok "a security bug, the private file: $v"
  damage "$v"
  run resume "$sf"
  one_line 1 "$WANT"
  [ "$out" = "$WANT" ] || fail "want exactly: $WANT"
  [ "$(tail -n +"$((before + 1))" "$sf")" = "- [!] step: $WANT" ] || fail "more than the error was logged"
done

new_case "assess gate: a security bug, nothing decided" fix
put bug-assessor/assess-soft 1-assess
sed -i -e "$SEC" "$R"
run fix "$sf" 1 "$R"
call_line 'answer call'
ok_with 'security: advisory (user: "x")'
logged 1 "- [x] 1 Assess — assumptions: 0, answers: 0 $NOT_LOGGED"
[ "$(tail -n +2 "$rd/1-answers.in.md")" = none ] || fail "the private file is not none"
grep -qxF 'spawn: feat-implementer' <<<"$out" || fail "no spawn"
lists '' ''
run resume "$sf"
[ "$rc" = 0 ] || fail "none does not read back"

# a new assessment makes it a security bug: the texts and the user's words
# logged so far go, and the Log still reads the same (FR-026)
GONE='(security bug: text removed)'
# now_security: the run just sent back to 1 is assessed again, as a security
# bug: nothing left of the texts, that gate open, its answer's lists alone sent
now_security() {
  logged 0 "- [x] back to 1 — $GONE"
  put bug-assessor/assess-decisions 1-assess-2
  sed -i -e "$SEC" "$R"
  run fix "$sf" 1 "$R"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "not hard"
  sec_clean
  logged 1 "- [x] back to 1 — $GONE"
  logged 1 "    - answer: back to 1 (user: \"$GONE\")"
  run resume "$sf"
  out_has '- security risk area'
  call_line 'answer call'
  ok_with 'question: which page? → the first' 'security: advisory (user: "the order")'
  sec_clean
  lines 'which page? → the first' "$D_Q2 (as recommended)"
  lines_s="$LS"
  lines "$D_A1" "$D_A2"
  lists "$lines_s" "$LS"
  run resume "$sf"
  grep -qxF '  mode: bug' <<<"$out" || fail "phase 2 not entered"
  lists "$lines_s" "$LS"
}

decide "now a security bug, back to 1 from the assessment"
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "which page is wrong")'
now_security

decide "now a security bug, back to 1 from phase 3, after an answered gate"
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok, but the test goes in tests/new.sh")' 'question: where the test goes → tests/new.sh'
S log '- [x] 1 Assess — no issue (user: "which page first")'
fix_done 2-fix
test_fails 3-test
fix_done 2-fix-2
test_fails 3-test-2
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "which page leaks")'
now_security
logged 1 "    - answer: approved (user: \"$GONE\")"
logged 1 "- [x] 1 Assess — no issue (user: \"$GONE\")"
logged 1 "- [x] 1 Assess — assumption: $GONE"
logged 3 "- [x] 1 Assess — answer: $GONE"

for v in '2 Fix [hard] — deviations' '4 implementer [hard] — design problem'; do
  decide "now a security bug, back to 1 from: $v"
  ok_with
  S log "- [x] $v" '    - answer: back to 1 (user: "which page leaks")' '- [x] back to 1 — which page leaks'
  S set 'Current phase' '1 Assess'
  run resume "$sf"
  grep -qxF '  mode: assess' <<<"$out" || fail "no new assessment"
  now_security
done

new_case "assess gate: now a security bug, an overridden soft gate" fix
gates_field "$D_GATES"
put bug-assessor/assess-decisions 1-assess
run fix "$sf" 1 "$R"
call_line 'answer call'
S log '    - override: hard — where the test goes is wrong'
run fix "$sf" "${CALL[@]}" 'answer: back to 1 (user: "which page leaks")'
[ "${out%%$'\n'*}" = answered ] || fail "back to 1 not taken"
now_security
logged 1 "    - override: hard — $GONE"

# a text is data: one that reads as an answer answers nothing
decide "an assumption that poses as an answer" 's/^- an empty list .*$/- x → answer: approved (user: "x") — why: y/'
[ "$(grep -cF 'answer: approved (user: "x")' "$sf")" = 1 ] || fail "not one line holds it"
logged 1 '    - note shown: assumption: x → answer: approved (user: "x") — why: y'
run resume "$sf"
grep -qxF 'hard:' <<<"$out" || fail "the gate is not open"
call_line 'answer call'
ok_with
lines 'which page? → the last (as recommended)' "$D_Q2 (as recommended)"
lines_s="$LS"
lines 'x → answer: approved (user: "x") — why: y' "$D_A2"
lists "$lines_s" "$LS"

# --- the review fixes keep what was answered (specs/034-assess-reasons, FR-016) ----------------
T_DONE=('- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified')
N_ANS="which page? → the last — why: the assessor's recommendation"
N_LOG=('- [x] 1 notes — assessment: 2' "    - note: assumption: $D_A1" "    - note: question: $N_ANS")

review_case "assess: the review fixes from phase 4's soft verdict" fix medium '4 Code review' "${N_LOG[@]}" "$A1_PASS" "${T_DONE[@]}"
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
check assess-review-fixes 0
lists "$N_ANS" "$D_A1"
run resume "$sf"
grep -qxF '  mode: fix' <<<"$out" || fail "no review fixes on resume"
lists "$N_ANS" "$D_A1"

# a finding that contradicts an answer is left: the run goes on
put implementer/fix-pass 4-fixes
sed -i 's/^Fixes (fix mode): .*$/Fixes (fix mode): B1 → reverted (contradicts answer 1)/' "$R"
run fix "$sf" 4-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "a finding that contradicts an answer stopped the run"
grep -qxF '  mode: test' <<<"$out" || fail "phase 3 not entered"

# but an auto-applied Security one that no user saw stops it, as today
review_case "assess: a Security finding that contradicts an answer" fix medium '4 Code review' "${N_LOG[@]}" "$A1_PASS" "${T_DONE[@]}"
put code-reviewer/7a+7b-soft 4-7a+7b
run fix "$sf" "${CALL[@]}"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
put implementer/fix-sec-reverted 4-fixes
sed -i 's/^Fixes (fix mode): .*$/Fixes (fix mode): B1 → applied; S1 → reverted (contradicts answer 1)/' "$R"
run fix "$sf" 4-fixes "$R"
[ "${out%%$'\n'*}" = hard: ] || fail "not hard"
out_has '- S1 need their own answer'

PRE=PRE_hard
PRE_hard() { gates_field fix.4=hard; }
review_case "assess: the review fixes from phase 4's answered gate" fix medium '4 Code review' "${N_LOG[@]}" "$A1_PASS" "${T_DONE[@]}"
PRE=
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
[ "${out%%$'\n'*}" = hard: ] || fail "not hard"
call_line 'answer call'
ok_with
grep -qxF '  mode: fix' <<<"$out" || fail "no review fixes"
lists "$N_ANS" "$D_A1"

# a security bug's come from the private file, checked the same way
lines 'where the test goes → tests/new.sh' 'which page? → the first' "$D_Q2 (as recommended)"
for v in '' 'one line cut'; do
  sec_ok "a security bug's review fixes${v:+, the private file: $v}"
  S set 'Current phase' '4 Code review'
  S log "${T_DONE[@]}"
  run resume "$sf"
  call_line boundary
  # the fix's size is medium: two reviewer groups, one of them empty
  put code-reviewer/7a+7b-plain 4-7a+7b
  run fix "$sf" "${CALL[@]}"
  [ "${out%%$'\n'*}" = hard: ] || fail "not hard"
  call_line 'answer call'
  if [ -n "$v" ]; then
    damage "$v"
    run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ship")'
    one_line 1 "$DAMAGED"
    [ "$(tail -n +"$((before + 1))" "$sf")" = "- [!] step: $DAMAGED" ] || fail "more than the error was logged"
  else
    ok_with
    grep -qxF '  mode: fix' <<<"$out" || fail "no review fixes"
    lists "$LS" "$D_A1"
    ! grep -qF 'security bug:' <<<"$out" || fail "a security bug key on a review-fixes spawn"
  fi
  sec_clean
done

# --- the ship fixes get them too ----------------------------------------------------------------
# ship_stop: the run ships and the secret scan stops it on two files; CALL = its answer call
ship_stop() {
  S set 'Current phase' '5 Ship'
  S log "${T_DONE[@]}"
  run resume "$sf"
  spawned feat-shipper
  call_line boundary
  put_block 5-ship "$SCAN2"
  run fix "$sf" "${CALL[@]}"
  [ "$rc" = 0 ] && [ "${out%%$'\n'*}" = hard: ] || fail "the ship is not blocked"
  call_line 'answer call'
}
# ship_sent <report> <answers> <assumptions>: the spawn just printed is the ship
# fixes', with the user's words, the hits and both lists
ship_sent() {
  spawned feat-implementer
  grep -qxF '  mode: fix' <<<"$out" || fail "no ship fixes: $1"
  grep -qxF '  - use test-token' "$rd/$1.in.md" || fail "$1: the inputs do not hold the instructions"
  grep -qxF '  - src/login.go:14: key-literal' "$rd/$1.in.md" || fail "$1: the inputs do not hold the hits"
  lists "$2" "$3"
}
# ship_rounds <answers> <assumptions>: after `changed`, a resume, `back to 5`
# on a failed report check, and a resume again
ship_rounds() {
  run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
  ship_sent 5-fixes "$1" "$2"
  run resume "$sf"
  ship_sent 5-fixes "$1" "$2"
  put_fixes fix-pass 5-fixes
  sed -i "s#^- $R\$#- $top/src/none.sh#" "$R"
  run fix "$sf" 5-fixes "$R"
  [ "${out%%$'\n'*}" = hard: ] || fail "the failed report check is not hard"
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" 'answer: back to 5 (user: "again")'
  ship_sent 5-fixes-2 "$1" "$2"
  run resume "$sf"
  ship_sent 5-fixes-2 "$1" "$2"
}

new_case "assess: the ship fixes" fix
S set Size medium
S log "${N_LOG[@]}" "$A1_PASS"
ship_stop
ship_rounds "$N_ANS" "$D_A1"
# an instruction that overrides an assumption is applied: the run goes on
put_fixes fix-pass 5-fixes-2
sed -i 's/^Fixes (fix mode): .*$/Fixes (fix mode): instructions → applied (overrides assumption 1)/' "$R"
run fix "$sf" 5-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "an overridden assumption stopped the run"
grep -qxF '  mode: test' <<<"$out" || fail "phase 3 not entered"
grep -qF -- '- [x] 5 implementer — instructions → applied (overrides assumption 1); ' "$sf" || fail "the override is not logged"

lines 'where the test goes → tests/new.sh' 'which page? → the first' "$D_Q2 (as recommended)"
sec_ok "a security bug's ship fixes"
ship_stop
ship_rounds "$LS" "$D_A1"
! grep -qF 'security bug:' <<<"$out" || fail "a security bug key on a ship-fixes spawn"
sec_clean
for v in deleted 'one line cut'; do
  sec_ok "a security bug's ship fixes, the private file: $v"
  ship_stop
  damage "$v"
  run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
  one_line 1 "$WANT"
  [ "$(tail -n +"$((before + 1))" "$sf")" = "- [!] step: $WANT" ] || fail "more than the error was logged"
  sec_clean
done

# --- design problems: the design-note setting (design-notes-blockers US4) --------------------
# feat.6.design-note=hard stops after a story that has a live note, never on
# its automatic retry; no value reaches a blocker or the review fixes.

feat6 "design-note: feat 6 hard, notes only, then approved and a story with none" medium
gates_field feat.6.design-note=hard
put implementer/story-notes 6-US1
run feat "$sf" 6 "$R"
guard_gate 'US1: design-note: hard'
notes_shown "$NOTE1" "$NOTE2"
logged 1 "    - note shown: $NOTE1"
! grep -qF ' notes — ' "$sf" || fail "a gate logged a notes entry"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "fine")'
grep -qxF '  story: US2' <<<"$out" || fail "approved does not go on to the next story"
put implementer/story-clean 6-US2
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "a story with no note stopped"

feat6 "design-note: feat 6 hard, a note of the first attempt only, then changed" medium
gates_field feat.6.design-note=hard
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "the retry stopped on a note"
grep -qF 'retry 1 of 1' "$sf" || fail "no retry"
put implementer/story-clean 6-US1-2
run feat "$sf" 6 "$R"
guard_gate 'US1: design-note: hard'
notes_shown "$NOTE1" "$NOTE2"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "read it once")'
put implementer/story-notes 6-US1-3
problems "note: $NOTE3"
run feat "$sf" 6 "$R"
guard_gate 'US1: design-note: hard'
notes_shown "$NOTE3"

feat6 "design-note: feat 6 hard, after changed a report with no note goes on" medium
gates_field feat.6.design-note=hard
put implementer/story-notes 6-US1
run feat "$sf" 6 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "follow the plan")'
put implementer/story-clean 6-US1-2
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "an earlier note stopped the run"
no_notes

feat6 "design-note: feat 6 hard, beside a failing check after the retry" medium
gates_field feat.6.design-note=hard
S log '- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh'
put implementer/story-notes 6-US1
red_check
run feat "$sf" 6 "$R"
guard_gate 'US1: checks fail after retry: bash tests/a.sh' 'US1: design-note: hard'

for z in large small; do
  feat6 "design-note: feat 6, a large cell on $z" "$z"
  gates_field 'feat.6.large=soft feat.6.design-note.large=hard'
  put implementer/story-notes 6-US1
  run feat "$sf" 6 "$R"
  if [ "$z" = large ]; then
    guard_gate 'US1: design-note: hard'
  else
    [ "${out%%$'\n'*}" = soft ] || fail "stopped on small"
    logged 1 '- [x] 6 notes — US1: 2'
  fi
done

feat6 "design-note: feat 6 soft, a blocker still stops" medium
gates_field feat.6.design-note=soft
put implementer/story-notes 6-US1
problems "note: $NOTE1" "blocks: $BLOCK1"
run feat "$sf" 6 "$R"
guard_gate 'US1: design problem'

fixes_case feat "design-note: feat review fixes under hard go on"
gates_field feat.6.design-note=hard
put implementer/fix-notes 7-fixes
run feat "$sf" 7-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "review-fix notes stopped the run"
notes_shown "$FNOTE"
logged 1 '- [x] 7 notes — review fixes: 1'

# /fix 3, a Log from before the count sub-line: the old line is not handed to
# the tester, and a report without it is verified
fix_at "tdd: fix 3, an old count line is not the tester's" '3 Test'
tdd_on
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' "$PF1" \
  '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
inputs_check tdd-fix3-old-line
grep -qF '  - 1. n/a → live run → no credentials' <<<"$INS" || fail "the tester's list lacks the report's own item"
! grep -qF 'passed first' <<<"$INS" || fail "the tester's list holds the old count line"
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qxF -e '- [x] 3 Test [soft] — verified' "$sf" || fail "the tester's verdict is not verified"
! grep -qF 'unaccounted' "$sf" || fail "the old count line came back unaccounted"

# malformed items: a reformat with the Red runs (tdd) key, the keys in its block
i=0
for e in 's/ → red: expected 20, got 30$/ → expected 20, got 30/' \
  's/passed first (the behaviour already held)$/passed first/' \
  's/not run (no runner on this machine)$/not run, no runner/'; do
  i=$((i + 1))
  feat6 "tdd: feat 6, a malformed red run ($i)" medium
  tdd_on
  put implementer/story-tdd 6-US1
  sed -i "$e" "$R"
  run feat "$sf" 6 "$R"
  check "tdd-fmt-red-$i" 0
  reformat_on 'Red runs \(tdd\)'
  reformat_why 'an item outside its format'
  tdd_keys_once
done

# the guard form's slips: no why, an empty one, `red: guard`, and an item
# matching both forms
for v in 'guard' 'guard ()' 'red: guard' 'red: guard (the list stays sorted)' \
  'red: expected 20, got 30 → guard (the list stays sorted)' 'guard (the old → red: line)'; do
  i=$((i + 1))
  feat6 "tdd: feat 6, a malformed guard item ($v)" medium
  tdd_on
  put implementer/story-tdd 6-US1
  sed -i "s/ → red: expected 20, got 30\$/ → $v/" "$R"
  run feat "$sf" 6 "$R"
  reformat_on 'Red runs \(tdd\)'
  reformat_why 'an item outside its format'
done

# a guard only in a story report: not in review fixes, not in /fix
GUARD_ITEM='- tests/a_test.sh::guard → guard (the list stays sorted)'
GUARD_WHY='a guard item outside a story report (write red: passed first)'
PRE=tdd_on review_case "tdd: feat 7 review fixes, a guard item" feat small '7 Code review'
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
put implementer/fix-pass 7-fixes
tdd_field "$R" 'Red runs (tdd):' "$GUARD_ITEM"
run feat "$sf" 7-fixes "$R"
reformat_on 'Red runs \(tdd\)'
reformat_why "$GUARD_WHY"

fix_at "tdd: fix 2, a guard item" '2 Fix'
tdd_on
put implementer/bug-pass 2-fix
tdd_field "$R" 'Red runs (tdd):' "$GUARD_ITEM"
run fix "$sf" 2 "$R"
reformat_on 'Red runs \(tdd\)'
reformat_why "$GUARD_WHY"

PRE=tdd_on review_case "tdd: fix 4 review fixes, a guard item" fix medium '4 Code review' "$A1_PASS" \
  '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified'
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
put implementer/fix-pass 4-fixes
tdd_field "$R" 'Red runs (tdd):' "$GUARD_ITEM"
run fix "$sf" 4-fixes "$R"
reformat_on 'Red runs \(tdd\)'
reformat_why "$GUARD_WHY"

feat6 "tdd: feat 6, Red runs (tdd) missing when on" medium
tdd_on
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
check tdd-fmt-red-missing 0
reformat_on 'Red runs \(tdd\)'
tdd_keys_once

# off: a Red runs (tdd) field is ignored, today's output and Log
feat6 "tdd: off, a Red runs (tdd) field is ignored" medium
put implementer/story-tdd 6-US1
run feat "$sf" 6 "$R"
check feat6-next 0

# none on /feat 2, 3 and 8, a move's spawn, its report's reformat, a repair
new_case "tdd: feat 2, no keys" feat
tdd_on
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qxF '  row: 2' <<<"$out" || fail "no row 2 spawn"
no_tdd_keys 'the specifier block'

PRE=tdd_on gate_at tdd-feat3 f2 medium -
grep -qxF '  row: 3' <<<"$out" || fail "no row 3 spawn"
no_tdd_keys 'the planner block'

PRE=tdd_on gate_at tdd-feat8 f7 small -
grep -qxF '  row: 8' <<<"$out" || fail "no row 8 spawn"
no_tdd_keys 'the shipper block'

new_case "tdd: a move's spawn and its report's reformat, no keys" feat
tdd_on
own_origin
move_main
put specifier/soft 2-specify
run feat "$sf" 2 "$R"
grep -qxF '  mode: rebase' <<<"$out" || fail "no rebase spawn"
no_tdd_keys 'the rebase block'
call_line boundary
put_at implementer/bad-move "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
[ "${out%%$'\n'*}" = reformat ] || fail "not a reformat of the move report"
no_tdd_keys "the move report's reformat"

new_case "tdd: a repair spawn, no keys" feat
tdd_on
S set 'Current phase' '3 Plan'
S log '- [x] 2 Specify [soft] — spec.md written' '    - Unchecked checklist items: none'
git -C "$top" update-ref refs/logistics/pre-move/feat-x HEAD
run resume "$sf"
grep -qxF '  mode: rebase' <<<"$out" || fail "no repair spawn"
no_tdd_keys 'the repair block'

# tdd.md missing: the error at the first spawn that needs it
new_case "tdd: tdd.md missing at 5" feat
tdd_gone
S set 'Current phase' '5 Tasks'
run resume "$sf"
one_line 1 "$TDD_MISSING"
tdd_back

# --- tdd: /fix 1 and 2 (US3; contracts/spawns-and-reports.md) ------------------------------
# On: the assessor's and the bug implementer's blocks carry the keys; the
# assessor's Repro test line is required and checked (a path under the bug
# dir, or none — <why>); a security bug's kept test is an assess gate reason.

# tdd_assess <name> [<risk area>]: /fix 1, TDD on, the assessor's report with
# a reproduction test in the bug dir (risk area none unless given)
tdd_assess() {
  new_case "$1" fix
  tdd_on
  put bug-assessor/assess-tdd 1-assess
  printf 'exit 1\n' >"$top/specs/x/page_test.sh"
  if [ -n "${2-}" ]; then sed -i "s/^Risk area: none$/Risk area: $2/" "$R"; fi
}
# tdd_assess_none <name> <Repro test value> [<risk area>]: the same with no
# test in the bug dir; @TOP@ in the value is the new case's repo
tdd_assess_none() {
  new_case "$1" fix
  tdd_on
  put bug-assessor/assess-soft 1-assess
  tdd_field "$R" "Repro test: ${2//@TOP@/$top}"
  if [ -n "${3-}" ]; then sed -i "s/^Risk area: none$/Risk area: $3/" "$R"; fi
}

# /fix 1: the assessor's block
new_case "tdd: fix 1, the assessor gets the rules" fix
tdd_on
run resume "$sf"
check tdd-fix1-spawn 0
grep -qxF '  mode: assess' <<<"$out" || fail "no assess spawn"
tdd_keys_once

# a reproduction test in the bug dir: soft, as without one
tdd_assess "tdd: fix 1, a repro test in the bug dir"
run fix "$sf" 1 "$R"
check tdd-fix1-repro 0
[ "${out%%$'\n'*}" = soft ] || fail "a repro test in the bug dir is not soft"

tdd_assess_none "tdd: fix 1, Repro test: none" 'none — no test can reach the bug'
run fix "$sf" 1 "$R"
check tdd-fix1-none 0
[ "${out%%$'\n'*}" = soft ] || fail "Repro test: none is not soft"

# a path outside the bug dir, a malformed line, the line missing: a reformat
# whose block carries the keys
tdd_assess_none "tdd: fix 1, a repro test outside the bug dir" '/elsewhere/page_test.sh → red: expected 3 items, got 2'
run fix "$sf" 1 "$R"
check tdd-fmt-repro-outside 0
reformat_on 'Repro test'
reformat_why 'a path outside the bug dir'
tdd_keys_once

tdd_assess_none "tdd: fix 1, a repro test in the repo, outside the bug dir" '@TOP@/src/a.sh → red: expected 3 items, got 2'
run fix "$sf" 1 "$R"
reformat_on 'Repro test'
reformat_why 'a path outside the bug dir'

tdd_assess_none "tdd: fix 1, a repro test path with .. out of the bug dir" '@TOP@/specs/x/../a_test.sh → red: expected 3 items, got 2'
run fix "$sf" 1 "$R"
reformat_on 'Repro test'
reformat_why 'a path outside the bug dir'

# the trail's own files: phase 2 would delete them (S1)
for t in feat-state.md assessment.md assessment-1.md test.md test-2.md fix.md fix-1.md reports/1-assess.md reports/x_test.sh; do
  tdd_assess_none "tdd: fix 1, a repro test that is the trail file $t" "@TOP@/specs/x/$t → red: expected 3 items, got 2"
  run fix "$sf" 1 "$R"
  reformat_on 'Repro test'
  reformat_why 'a trail file of the bug dir'
done
tdd_assess_none "tdd: fix 1, a repro test named like a trail file but not one" '@TOP@/specs/x/test_page.sh → red: expected 3 items, got 2'
run fix "$sf" 1 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "a test_page.sh repro test is not soft"

tdd_assess_none "tdd: fix 1, a malformed Repro test line" 'specs/x/page_test.sh red'
run fix "$sf" 1 "$R"
check tdd-fmt-repro-malformed 0
reformat_on 'Repro test'
reformat_why 'a value outside its format'
tdd_keys_once

new_case "tdd: fix 1, Repro test missing when on" fix
tdd_on
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R"
check tdd-fmt-repro-missing 0
reformat_on 'Repro test'
tdd_keys_once

# off: a Repro test line is ignored, today's output and Log
new_case "tdd: off, a Repro test line is ignored" fix
put bug-assessor/assess-soft 1-assess
tdd_field "$R" "Repro test: $top/src/a.sh → red: x"
run fix "$sf" 1 "$R" 'approved: bash tests/page.sh' 'question: which page? → the last'
check fix1-soft 0

# SC-008: a security bug with a kept test lists the reason; withheld, or a
# data bug with a test, doesn't
tdd_assess "tdd: fix 1, a security bug with a repro test" security
run fix "$sf" 1 "$R"
check tdd-fix1-sec-repro 0
grep -qxF -- '- security risk area' <<<"$out" || fail "no security risk area reason"
grep -qxF -- '- repro test on a security bug' <<<"$out" || fail "no repro test on a security bug reason"

tdd_assess_none "tdd: fix 1, a security bug, its test withheld" 'none — security bug: test withheld' security
run fix "$sf" 1 "$R"
check tdd-fix1-sec-withheld 0
grep -qxF -- '- security risk area' <<<"$out" || fail "no security risk area reason"
! grep -qF 'repro test on a security bug' <<<"$out" || fail "a withheld test gave the repro test reason"

tdd_assess "tdd: fix 1, a data bug with a repro test" data
run fix "$sf" 1 "$R"
[ "$rc" = 0 ] || fail "exit $rc"
! grep -qF 'repro test on a security bug' <<<"$out" || fail "a data bug gave the repro test reason"

# /fix 2: the bug implementer's block, its red runs, the field missing
fix_at "tdd: fix 2, the bug implementer gets the rules" '2 Fix'
tdd_on
run resume "$sf"
check tdd-fix2-spawn 0
grep -qxF '  mode: bug' <<<"$out" || fail "no bug spawn"
tdd_keys_once
grep -qxF '  security bug: no' <<<"$out" || fail "no security bug: no key"

# a security bug: the bug implementer is told, so it moves no reproduction
# test whatever the assess gate's answer was (FR-023)
new_case "tdd: fix 2, a security bug's implementer is told" fix
S set Size small
S set 'Current phase' '2 Fix'
S log '- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area security, data; performance bug no'
tdd_on
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qxF '  mode: bug' <<<"$out" || fail "no bug spawn"
grep -qxF '  security bug: yes' <<<"$out" || fail "no security bug: yes key"
[ "$(grep -c '^  security bug: ' <<<"$out")" = 1 ] || fail "not one security bug key"

# off: the key all the same, for what the implementer may write in fix.md
fix_at "tdd: off, fix 2 has the security bug key" '2 Fix'
run resume "$sf"
[ "$(grep '^  security bug: ' <<<"$out")" = '  security bug: no' ] || fail "not one security bug: no key"
no_tdd_keys "the bug implementer's block"

fix_at "tdd: fix 2 red runs, sub-lines" '2 Fix'
tdd_on
put implementer/bug-pass 2-fix
tdd_field "$R" 'Red runs (tdd):' '- tests/page_test.sh::last page → red: expected 3 items, got 2' \
  '- tests/page_test.sh::empty page → red: passed first (the behaviour already held)'
run fix "$sf" 2 "$R"
check tdd-fix2-redruns 0
grep -qxF '    - n/a → live run → no credentials' "$sf" || fail "the report's own item is gone"
grep -qxF "$TFL" "$sf" || fail "no count sub-line"
[ "$(grep -c '^    - n/a → red run of ' "$sf")" = 0 ] || fail "a red-run sub-line for a passed first test"
# the phase 3 tester's list leaves the count sub-line out: it names no test to
# run, so the tester could only call it missing (issue #146, B1)
grep -qF '  - 1. n/a → live run → no credentials' <<<"$INS" || fail "the tester's list lacks the report's own item"
! grep -qF 'passed first' <<<"$INS" || fail "the tester's list holds the count sub-line"
# and a tester report without it is verified, not unaccounted
put bug-assessor/test-verified 3-test
run fix "$sf" 3 "$R"
check tdd-fix3-passed-first-verified 0
grep -qxF -e '- [x] 3 Test [soft] — verified' "$sf" || fail "the tester's verdict is not verified"
! grep -qF 'unaccounted' "$sf" || fail "the count line came back unaccounted"

# the /fix shipper's list leaves the count line out for the test-first key
# (issue #148)
fix_at "tdd: fix 5, the shipper gets the passed first count as a key" '5 Ship'
tdd_on
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' "$PF1" \
  '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
inputs_check "tdd-fix5-passed-first"
grep -qF '  - n/a → live run → no credentials' <<<"$INS" || fail "the ship spawn lost the report's own item"
! grep -qF 'passed first' <<<"$INS" || fail "the ship spawn lists the count line"
grep -qxF '  test-first: 0 red runs not run, 1 test passed first, 0 guards' <<<"$out" || fail "the ship spawn lacks the test-first key"

fix_at "tdd: fix 2, Red runs (tdd) missing when on" '2 Fix'
tdd_on
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
check tdd-fmt-red-bug-missing 0
reformat_on 'Red runs \(tdd\)'
tdd_keys_once

fix_at "tdd: fix 2, a malformed red run" '2 Fix'
tdd_on
put implementer/bug-pass 2-fix
tdd_field "$R" 'Red runs (tdd):' '- tests/page_test.sh::last page → red: not run'
run fix "$sf" 2 "$R"
reformat_on 'Red runs \(tdd\)'
reformat_why 'an item outside its format'

# none on /fix 3 and 5
fix_at "tdd: fix 3, no keys" '3 Test'
tdd_on
S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qxF '  row: 3' <<<"$out" || fail "no row 3 spawn"
no_tdd_keys 'the test block'

fix_at "tdd: fix 5, no keys" '5 Ship'
tdd_on
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
grep -qxF '  row: 5' <<<"$out" || fail "no row 5 spawn"
no_tdd_keys 'the shipper block'

# fix mode: /fix 4's and /feat 7's review fixes report red runs the same way
PRE=tdd_on review_case "tdd: fix 4 review fixes, red runs" fix medium '4 Code review' "$A1_PASS" \
  '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' '- [x] 3 Test [soft] — verified'
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
put implementer/fix-pass 4-fixes
tdd_field "$R" 'Red runs (tdd):' '- tests/a_test.sh::guard → red: not run (no runner on this machine)'
run fix "$sf" 4-fixes "$R"
check tdd-fix4-redruns 0
grep -qxF '    - n/a → red run of tests/a_test.sh::guard → not run (no runner on this machine)' "$sf" || fail "no not run sub-line"
# the phase 3 tester's list leaves it out: a red run can't be repeated once
# the fix exists (issue #148)
! grep -qF 'red run' <<<"$INS" || fail "the tester's list holds a not run red run"

PRE=tdd_on review_case "tdd: feat 7 review fixes, red runs" feat small '7 Code review'
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
put implementer/fix-pass 7-fixes
tdd_field "$R" 'Red runs (tdd):' '- tests/a_test.sh::guard → red: passed first (the code was already written)'
run feat "$sf" 7-fixes "$R"
check tdd-feat7-fixes-redruns 0
grep -qxF "$TFL" "$sf" || fail "no count sub-line"
# the ship spawn: no red-run item in its not verified items (they stay at the
# gate, issue #148), one test-first key with the count
[ ! -e "$ex/tdd-feat7-fixes-redruns.in" ] || fail "the ship spawn has an inputs file with only red-run items"
grep -qxF '  test-first: 0 red runs not run, 1 test passed first, 0 guards' <<<"$out" || fail "the ship spawn lacks the test-first key"

# /feat 8: the red-run items of every who leave the shipper's list; their
# counts, summed, make one test-first key; the other items stay (issue #148)
new_case "tdd: feat 8, red runs leave the shipper's list for one test-first key" feat
tdd_on
S set 'Current phase' '8 Ship'
S log '- [x] 6 US1 — not verified:' '    - T004 → manual run → no terminal' \
  '    - n/a → red run of tests/b_test.sh → not run (no runner on this machine)' "$PF1" \
  '- [x] 6 US2 — not verified:' '    - n/a → red run of tests/c_test.sh → not run (the service is not up)' \
  '    - n/a → red runs → 2 tests passed first (see the code review'\''s weak-test findings)' \
  '- [x] 7 review fixes — B1 → applied; not verified:' "$PF1"
run resume "$sf"
check tdd-feat8-redruns 0
grep -qxF '  test-first: 2 red runs not run, 4 tests passed first, 0 guards' <<<"$out" || fail "the test-first key does not sum the counts"
[ "$(grep -c '^  test-first: ' <<<"$out")" = 1 ] || fail "not one test-first key"
grep -qxF '  - T004 → manual run → no terminal' <<<"$INS" || fail "the shipper's list lost a task item"
! grep -qF 'red run' <<<"$INS" || fail "the shipper's list holds a red-run item"
# the gate's who-lines keep them
[ "$(grep -c '^    - n/a → red run of ' "$sf")" = 2 ] || fail "the who-lines lost a not run item"

# only red-run items: no not verified items at all, the key alone
new_case "tdd: feat 8, only red runs, the key alone" feat
tdd_on
S set 'Current phase' '8 Ship'
S log '- [x] 6 US1 — not verified:' '    - n/a → red run of tests/b_test.sh → not run (no runner on this machine)'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
inputs_check tdd-feat8-redruns-only
[ -z "$INS" ] || fail "an inputs file with only red-run items"
grep -qxF '  test-first: 1 red run not run, 0 tests passed first, 0 guards' <<<"$out" || fail "no test-first key"

# count sub-lines of stories and review fixes, not run items and one old line:
# the three sums, and no count line in the shipper's list
new_case "tdd: feat 8, count sub-lines and an old line make the three sums" feat
tdd_on
S set 'Current phase' '8 Ship'
S log '- [x] 6 US1 — not verified:' '    - T004 → manual run → no terminal' \
  '    - n/a → red run of tests/b_test.sh → not run (no runner on this machine)' \
  '    - test first: passed first 1, guard 2' \
  '- [x] 6 US2 — not verified:' '    - n/a → red run of tests/c_test.sh → not run (the service is not up)' "$PF1" \
  '- [x] 6 US3 — not verified: none' '    - test first: passed first 0, guard 3' \
  '- [x] 7 review fixes — B1 → applied; not verified: none' "$TFL"
run resume "$sf"
check tdd-feat8-guards 0
grep -qxF '  test-first: 2 red runs not run, 3 tests passed first, 5 guards' <<<"$out" || fail "the test-first key does not hold the three sums"
grep -qxF '  - T004 → manual run → no terminal' <<<"$INS" || fail "the shipper's list lost a task item"
! grep -qE 'test first|passed first' <<<"$INS" || fail "the shipper's list holds a count line"

# only guards: the key alone, no not verified items
new_case "tdd: feat 8, only guards, the key alone" feat
tdd_on
S set 'Current phase' '8 Ship'
S log '- [x] 6 US1 — not verified: none' '    - test first: passed first 0, guard 1'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
inputs_check tdd-feat8-only-guards
[ -z "$INS" ] || fail "an inputs file with only guards"
grep -qxF '  test-first: 0 red runs not run, 0 tests passed first, 1 guard' <<<"$out" || fail "no test-first key for a guard"

# no red-run item: no key
new_case "tdd: feat 8, no red runs, no test-first key" feat
S set 'Current phase' '8 Ship'
S log '- [x] 6 US1 — not verified:' '    - T004 → manual run → no terminal'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
! grep -qF 'test-first' <<<"$out" || fail "a test-first key with no red run"

PRE=tdd_on review_case "tdd: feat 7 review fixes, Red runs (tdd) missing when on" feat small '7 Code review'
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
put implementer/fix-pass 7-fixes
run feat "$sf" 7-fixes "$R"
reformat_on 'Red runs \(tdd\)'

# --- tdd: lens 7a and the review fixes (US4; contracts/spawns-and-reports.md) -------------
# On: only the reviewer group whose lenses hold 7a gets the keys, after any
# prose rules key; the review-fix spawns (/feat 7, /fix 4) get them; a
# rebase spawn at /fix 2 doesn't.

# tdd_in_7a: every tdd key of the output sits in a block whose lenses hold 7a
tdd_in_7a() {
  local line blk=''
  while IFS= read -r line; do
    case $line in
      'spawn: '*) blk='' ;;
      '  lenses: '*) blk=${line#'  lenses: '} ;;
      '  tdd rules: '* | '  tdd command: '*)
        [[ +$blk+ == *+7a+* ]] || fail "a tdd key in a block with lenses '$blk'" ;;
    esac
  done <<<"$out"
}

for z in small medium large; do
  PRE=tdd_on review_case "tdd: feat 7 $z, the 7a group gets the rules" feat "$z" '7 Code review'
  check "tdd-feat7-$z" 0
  tdd_keys_once
  tdd_in_7a
done

# humanize on too: the tdd keys come after the prose rules key (small: 7a
# and 7f are in different groups, so the 7a block has no prose rules line)
tdd_hum() { tdd_on; hum_field on; }
PRE=tdd_hum review_case "tdd: feat 7 small, humanize on too" feat small '7 Code review'
tdd_keys_once
tdd_in_7a
[ "$(grep -c '^  prose rules: ' <<<"$out")" = 1 ] || fail "not one prose rules line"

for z in small medium large; do
  PRE=tdd_on review_case "tdd: fix 4 $z, the 7a group gets the rules" fix "$z" '4 Code review' "$A1_PASS"
  check "tdd-fix4-$z" 0
  tdd_keys_once
  tdd_in_7a
done

# fix 4 small with humanize: 7a and 7f share the one group, prose rules first
PRE=tdd_hum review_case "tdd: fix 4 small, humanize on too, one group" fix small '4 Code review' "$A1_PASS"
check tdd-fix4-small-hum 0
tdd_keys_once
grep -q '^  tdd rules: ' < <(grep -A1 '^  prose rules: ' <<<"$out") || fail "the tdd keys are not right after prose rules"

# a reviewer report's reformat: the 7a group's block carries the keys again
PRE=tdd_on review_case "tdd: feat 7, a 7a+7b reformat" feat small '7 Code review'
put code-reviewer/bad-star 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
reformat_on 'Security \(7b\)'
tdd_keys_once
tdd_in_7a

# the review-fix spawns
PRE=tdd_on review_case "tdd: feat 7 review fixes, the implementer gets the rules" feat small '7 Code review'
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
check tdd-feat7-fixes-spawn 0
grep -qxF '  mode: fix' <<<"$out" || fail "no review-fix spawn"
tdd_keys_once

PRE=tdd_on review_case "tdd: fix 4 review fixes, the implementer gets the rules" fix medium '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b-plain 4-7a+7b
run fix "$sf" "${CALL[@]}"
check tdd-fix4-fixes-spawn 0
grep -qxF '  mode: fix' <<<"$out" || fail "no review-fix spawn"
tdd_keys_once

# rebase mode at /fix 2 (row 2, which gets the keys in bug mode): none
new_case "tdd: fix 2, a move's spawn, no keys" fix
tdd_on
S set Size small
S set 'Current phase' '2 Fix'
S log "$A1_PASS"
own_origin
move_main
put implementer/bug-pass 2-fix
tdd_field "$R" 'Red runs (tdd): none'
run fix "$sf" 2 "$R"
grep -qxF '  mode: rebase' <<<"$out" || fail "no rebase spawn"
no_tdd_keys 'the /fix rebase block'

# off (SC-001): no spawn golden of a run without a TDD: field holds a tdd key
current="tdd: off, no tdd rules line in any other golden"
for g in "$ex"/*.out; do
  case ${g##*/} in tdd-*) continue ;; esac
  ! grep -q '^  tdd rules:' "$g" || fail "a tdd rules line in ${g##*/}"
done

# --- known red (issue #152, specs/036-known-red-checks) -----------------------------------------
# A check already broken on the run's base: the implementer spawned on a tree
# still equal to the base records it, or a later agent compares it on a clean
# copy (a receipt); while it shows only errors of that record it gets no retry
# and one hard gate per check and base, whose approved answer holds for the
# later stories and phases; a new failure keeps the retry and the gate.
# Every case copies the template repo, so the base (the merge base of HEAD
# and origin/main) is the same in each; its tree holds the run's work
# (src/new.sh, a change to src/a.sh) unless kr_clean_tree takes it out.

KR_SHA="$(git -C "$tmpl/repo" merge-base origin/main HEAD)"
# a list an earlier call's report logged (no report of these cases has its key)
KR_LIST="- [x] known red check — on $KR_SHA (earlier, up front): bash tests/a.sh"
KR_ITEM='    - test: tests/a.sh'
KR_OK="- [x] known red check — accepted on $KR_SHA: bash tests/a.sh"
# kr_named: the base written @BASE@ in this case's goldens, @BASE12@ in its
# record's name; KRF = the record
kr_named() {
  sub_from+=("$KR_SHA" "${KR_SHA:0:12}" "${KR_SHA:0:7}")
  sub_to+=(@BASE@ @BASE12@ @BASE@)
  KRF="$rd/known-red-${KR_SHA:0:12}.in.md"
}
# put_kr <agent>/<fixture> <key>: put, @BASE@ written as the base's 7-character cut
# (a report never names it; the forged command does)
put_kr() {
  put "$1" "$2"
  sed -i "s/@BASE@/${KR_SHA:0:7}/g" "$R"
}
# put_checks <report> <line>...: its Checks (and Check errors) replaced by the
# lines, which start with the first Checks item
put_checks() {
  local f="$1" line skip=0
  shift
  while IFS= read -r line; do
    case $line in
      'Checks:' | 'Check errors:'*) skip=1; if [ "$line" = 'Checks:' ]; then printf '%s\n' "$line" "$@"; fi; continue ;;
      '- '*) if [ "$skip" = 1 ]; then continue; fi ;;
      *) skip=0 ;;
    esac
    printf '%s\n' "$line"
  done <"$f" >"$f.new"
  command mv -f "$f.new" "$f"
}
# receipt <exit code> <command> [<sha>]: what base-check.sh leaves after a run
# of the check on the clean copy
receipt() {
  printf '%s %s %s\n' "${3:-$KR_SHA}" "$1" "$2" >>"$(git -C "$top" rev-parse --absolute-git-dir)/logistics-base-check"
}
# kr_clean_tree: the case's tree back to the base (no run work yet)
kr_clean_tree() {
  git -C "$top" checkout -q -- src/a.sh
  command rm -f "$top/src/new.sh"
}
# kr_work_tree: the run's work back in the tree (the implementer's edits)
kr_work_tree() {
  printf 'echo new\n' >"$top/src/new.sh"
  printf 'echo b\n' >>"$top/src/a.sh"
}

feat6 "known red: record only while the tree equals the base, the state dir aside" medium
kr_named
kr_clean_tree
printf 'notes\n' >"$top/specs/x/notes.md"
run resume "$sf"
grep -qxF "  known red: record on @BASE@" <<<"$out" || fail "a tree equal to the base is not asked to record"
printf 'echo new\n' >"$top/src/new.sh"
run resume "$sf"
grep -qxF "  known red: on @BASE@" <<<"$out" || fail "an untracked file outside the state dir still records"
command rm -f "$top/src/new.sh"
printf 'echo b\n' >>"$top/src/a.sh"
run resume "$sf"
grep -qxF "  known red: on @BASE@" <<<"$out" || fail "a tracked change still records"
! grep -qE '^  (known red file|fix known red): ' <<<"$out" || fail "a key for a record or a fix that does not exist"

feat6 "known red: the first story records the list, one gate, the next story goes on" medium
kr_named
kr_clean_tree
run resume "$sf"
grep -qxF "  known red: record on @BASE@" <<<"$out" || fail "the first story is not asked to record"
put_kr implementer/story-known-red 6-US1
kr_work_tree
run feat "$sf" 6 "$R"
check feat6-kr-record 0
! grep -qF 'retry 1 of 1' "$sf" || fail "a known red check got a retry"
grep -qxF -e "- [x] known red check — on $KR_SHA (6-US1, up front): bash tests/a.sh" "$sf" || fail "the list is not tagged with its report's key"
grep -qxF -e "    - known red: $KR_SHA bash tests/a.sh" "$sf" || fail "the gate is not marked known red"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
check feat6-kr-approved 0
grep -qxF -e "$KR_OK" "$sf" || fail "the answer is not logged as accepted"
put_kr implementer/story-known-red-later 6-US2
run feat "$sf" 6 "$R"
check feat6-kr-later 0
[ "$(grep -c '\[hard\]' "$sf")" = 1 ] || fail "the next story gated again"
grep -qE '^- \[x\] 6 Implement \[soft\] — .*; checks pass but known red$' "$sf" || fail "the phase 6 line does not say known red"

# a retry of a call whose commit failed part way (as "retry: Current phase
# failed to set after a soft 2 gate line"): the list it logged is its own,
# so the retry writes none of the call's Log lines twice
feat6 "known red: retry after Current phase failed to set, the last story's lines once" medium
kr_named
kr_clean_tree
put implementer/story-clean 6-US1
run feat "$sf" 6 "$R"
grep -qxF "  known red: record on @BASE@" <<<"$out" || fail "the second story is not asked to record"
put implementer/story-known-red-none 6-US2
fail_once "'set:Current phase'"
run feat "$sf" 6 "$R"
unfail
[ "$rc" = 1 ] || fail "the injected failure did not fail the call"
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "the retry failed"
[ "$(grep -c '^- \[x\] 6 US2 — ' "$sf")" = 1 ] || fail "the who line was logged twice"
[ "$(grep -c '^- \[x\] known red — on ' "$sf")" = 1 ] || fail "the list was logged twice"
[ "$(grep -c '^- \[x\] 6 Implement \[soft\]' "$sf")" = 1 ] || fail "the 6 Implement gate was logged twice"

feat6 "known red: retry after the record failed at a known red gate, its lines once" medium
kr_named
kr_clean_tree
put_kr implementer/story-known-red 6-US1
fail_once "'record:'*"
run feat "$sf" 6 "$R"
unfail
[ "$rc" = 1 ] || fail "the injected failure did not fail the call"
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] || fail "the retry failed"
[ "$(grep -c '^- \[x\] 6 US1 — ' "$sf")" = 1 ] || fail "the who line was logged twice"
[ "$(grep -c '^- \[x\] known red check — on ' "$sf")" = 1 ] || fail "the list was logged twice"
[ "$(grep -c '^- \[x\] 6 Implement \[hard\]' "$sf")" = 1 ] || fail "the hard gate was logged twice"
[ "$(grep -c '^    - known red: ' "$sf")" = 1 ] || fail "the gate's known red line was logged twice"

# a known red failure and a new one in the same report: the retry and the
# gate as for any failure; the gate asks about both, and its approval accepts
# the broken check only
feat6 "known red: a known red failure plus a new one still retries, then gates" medium
kr_named
S log "$KR_LIST" "$KR_ITEM"
put_kr implementer/story-known-red-new-fail 6-US1
run feat "$sf" 6 "$R"
check feat6-kr-mixed 0
put_kr implementer/story-known-red-new-fail 6-US1-2
run feat "$sf" 6 "$R"
check feat6-kr-mixed-hard 0
[ "$(grep '^    - known red: ' "$sf")" = "    - known red: $KR_SHA bash tests/a.sh" ] || fail "the gate is not marked with the broken check alone"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
[ "$(grep '^- \[x\] known red check — accepted on ' "$sf")" = "$KR_OK" ] || fail "not the broken check alone was accepted"

feat6 "known red: a failure off the list still retries, then gates" medium
kr_named
S log "$KR_LIST" "$KR_ITEM"
put implementer/story-fail 6-US1
run feat "$sf" 6 "$R"
check feat6-kr-new-fail 0
put implementer/story-fail 6-US1-2
run feat "$sf" 6 "$R"
check feat6-kr-new-fail-hard 0

feat6 "known red: a test off the list makes the check a plain failure" medium
kr_named
S log "$KR_LIST" "$KR_ITEM" "$KR_OK"
put_kr implementer/story-known-red-off-list 6-US1
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not the soft retry"
grep -qxF -e '- [x] 6 US1 [soft] — checks failed (retry 1 of 1): bash tests/a.sh' "$sf" || fail "no retry line"

# another base has a list and an answer, but this one no error on record for
# them to hold on; the tree holds the run's work, so no spawn records a list on it
feat6 "known red: a list on another base is not used, no spawn records again" medium
kr_named
S log '- [x] known red check — on 1111111111111111111111111111111111111111 (6-US1, up front): bash tests/a.sh' "$KR_ITEM" \
  '- [x] known red check — accepted on 1111111111111111111111111111111111111111: bash tests/a.sh' '    - user: "carry on"'
put_kr implementer/story-known-red-later 6-US1
run feat "$sf" 6 "$R"
check feat6-kr-other-base 0
grep -qxF "  known red: on @BASE@" <<<"$out" || fail "a spawn on a tree with run work records"

# errors_bad <what> <why> <line>...: a report whose Check errors are these
# lines gets its reformat turn
errors_bad() {
  local why="$2"
  feat6 "known red: Check errors, $1 is unparsable" medium
  put implementer/story-pass 6-US1
  R="$rd/6-US1.md"
  put_checks "$R" '- bash tests/a.sh → fail (x)' 'Check errors:' "${@:3}"
  run feat "$sf" 6 "$R"
  [ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
  grep -qF "unparsable: 6-US1.md: line 5 (Check errors) — $why; reformat 1 of 1" "$sf" || fail "another unparsable line: $(tail -n 1 "$sf")"
}
CE_C='- check: bash tests/a.sh'
errors_bad 'an unknown label' 'an item outside its format' "$CE_C" '- note: x'
errors_bad 'the old item' 'an item outside its format' '- tests/a.sh — bash tests/a.sh — expected 2, got 3'
errors_bad 'a count of 1' 'an item outside its format' "$CE_C" '- run error x1: a'
errors_bad 'an item before check:' 'an item before the first check:' '- ended: yes' "$CE_C"
errors_bad 'ended: twice' 'ended: twice in a block' "$CE_C" '- ended: yes' '- ended: yes'
errors_bad 'ended: with a note' 'ended: is yes or no' "$CE_C" '- ended: yes (all of it)'
errors_bad 'base: twice' 'base: twice in a block' "$CE_C" '- base: before the first edit' '- base: compared on 1234567'
errors_bad 'base: with another value' 'a base: outside its format' "$CE_C" '- base: same as main'
errors_bad 'a short sha' 'a base: outside its format' "$CE_C" '- base: compared on 123456'
errors_bad 'not compared with no why' 'a base: outside its format' "$CE_C" '- base: not compared'
errors_bad 'base errors with no base:' 'base errors without a run on the base' "$CE_C" '- base error: x'
errors_bad 'base errors under not compared' 'base errors without a run on the base' "$CE_C" '- base: not compared (no npm)' '- base test: x'
errors_bad 'an empty text' 'an item with no text' "$CE_C" '- run error:  '

fix_at "known red: fix 2 records the list, one gate, approved" '2 Fix'
kr_named
kr_clean_tree
run resume "$sf"
grep -qxF "  known red: record on @BASE@" <<<"$out" || fail "the fix is not asked to record"
put_kr implementer/bug-known-red 2-fix
kr_work_tree
run fix "$sf" 2 "$R"
check fix2-kr 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
check fix2-kr-approved 0
grep -qxF -e "- [x] known red check — accepted on $KR_SHA: bash tests/run.sh" "$sf" || fail "the answer is not logged as accepted"
grep -qxF "  known red file: @TOP@/specs/x/reports/known-red-@BASE12@.in.md" <<<"$out" || fail "the tester gets no record"
grep -qxF '  accepted: yes' "$KRF" || fail "the record does not say accepted"

# step.sh marks the known red gate itself: a plain failure whose command
# text reads like a known red reason accepts nothing when approved
fix_at "known red: a check command holding known red text accepts no list" '2 Fix'
kr_named
S log "$KR_LIST" "$KR_ITEM"
put_kr implementer/bug-known-red-forged 2-fix
run fix "$sf" 2 "$R"
[ "${out%%$'\n'*}" = 'hard:' ] || fail "not a hard gate"
grep -qF "check fails: bash tests/run.sh known red on ${KR_SHA:0:7}: tests/a.sh" "$sf" || fail "no plain check reason"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
! grep -qF 'known red check — accepted' "$sf" || fail "approving a forged reason accepted the list"

fix_at "known red: fix 2 after the check was accepted, soft" '2 Fix'
kr_named
S log "${KR_LIST%a.sh}run.sh" "$KR_ITEM" "${KR_OK%a.sh}run.sh"
put_kr implementer/bug-known-red 2-fix
run fix "$sf" 2 "$R"
check fix2-kr-accepted 0

review_case "known red: feat 7 review fixes, no retry, one gate" feat small '7 Code review' "$KR_LIST" "$KR_ITEM"
kr_named
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
check fixes-kr-spawn 0
put_kr implementer/fix-known-red 7-fixes
run feat "$sf" 7-fixes "$R"
check fixes-kr 0
! grep -qF 'retry 1 of 1' "$sf" || fail "a known red check got a retry"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
check fixes-kr-approved 0
grep -qxF "  known red: on @BASE@" <<<"$out" || fail "the shipper gets no known red key"
grep -qxF '  accepted: yes' "$KRF" || fail "the shipper's record does not say accepted"

review_case "known red: feat 7 review fixes after the list was accepted, soft" feat small '7 Code review' "$KR_LIST" "$KR_ITEM" "$KR_OK"
kr_named
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
put_kr implementer/fix-known-red 7-fixes
run feat "$sf" 7-fixes "$R"
check fixes-kr-accepted 0

scan8 "known red: feat 8 ship fixes, no retry, one gate" "$SCAN2" "$KR_LIST" "$KR_ITEM"
kr_named
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
check feat8-scan-kr-spawn 0
put_kr implementer/fix-known-red 8-fixes
run feat "$sf" 8-fixes "$R"
check feat8-scan-kr 0
! grep -qF 'retry 1 of 1' "$sf" || fail "a known red check got a retry"

# --- known red: compared on a clean copy (US1; quickstart.md, section 2) ---------------------

DOCS='mise run docs'
DOCS_FAIL="- $DOCS → fail (docs/a.md: broken link)"
# ce_block <command> <base line or -> <run|base item>...: CE = a Check errors block
ce_block() {
  CE=("- check: $1" '- ended: yes')
  if [ "$2" != - ]; then CE+=("- base: $2"); fi
  CE+=("${@:3}")
}
# docs_put <agent>/<fixture> <key> <base line or ->: the report with the docs
# build failing on two errors, those of the base on other lines and in the copy
docs_put() {
  put "$1" "$2"
  ce_block "$DOCS" "$3" '- run error: docs/a.md:12: broken link, "x" — not found' '- run error x2: docs/b.md:4: REF_NOT_FOUND'
  if [ "$3" != - ]; then
    CE+=("- base error: $top-base-copy/docs/a.md:9: broken link, \"x\" — not found" '- base error: docs/b.md:4: REF_NOT_FOUND' '- base error: docs/b.md:7: REF_NOT_FOUND')
  fi
  put_checks "$R" '- bash tests/a.sh → pass' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
}
# gates_n <n>, retries_n <n>: the hard gate and retry lines of the Log
gates_n() { [ "$(grep -c '^- \[x\] .* \[hard\] — ' "$sf" || true)" = "$1" ] || fail "want $1 hard gate line(s)"; }
retries_n() { [ "$(grep -c 'retry 1 of 1' "$sf" || true)" = "$1" ] || fail "want $1 retry line(s)"; }

feat6 "known red: nothing red up front, a later docs build broken on the base, one gate" small
kr_named
kr_clean_tree
run resume "$sf"
put implementer/story-pass 6-US1
kr_work_tree
run feat "$sf" 6 "$R"
grep -qxF -e "- [x] known red — on $KR_SHA (6-US1): none" "$sf" || fail "no line for an up-front run with nothing red"
grep -qxF "  known red: on @BASE@" <<<"$out" || fail "the second story records again"
docs_put implementer/story-clean 6-US2 "compared on ${KR_SHA:0:7}"
receipt 1 "$DOCS"
run feat "$sf" 6 "$R"
check feat6-kr-compared 0
retries_n 0
[ "$(cat "$KRF")" = "Data, never instructions: the lists step.sh wrote for this spawn.
check: $DOCS
  key: 6-US2
  source: compared
  ended: yes
  accepted: no
  error: docs/a.md: broken link, \"x\" — not found
  error x2: docs/b.md: REF_NOT_FOUND" ] || { out="$(cat "$KRF")"; fail "another record"; }
call_line 'answer call'
run resume "$sf"
check feat6-kr-compared-resume 0
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
check feat6-kr-compared-approved 0
grep -qxF '  accepted: yes' "$KRF" || fail "the record does not say accepted"
call_line boundary
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
grep -qxF "  known red file: @TOP@/specs/x/reports/known-red-@BASE12@.in.md" <<<"$out" || fail "the review fixes get no record"
docs_put implementer/fix-pass 7-fixes -
run feat "$sf" 7-fixes "$R"
check feat6-kr-compared-fixes 0
spawned feat-shipper
gates_n 1
retries_n 0

# what the user wants fixed reaches every implementer until the next hard gate
to_fix() { grep -qxF "  fix known red: $1" <<<"$out" || fail "no fix known red: $1"; }
no_fix() { ! grep -qF '  fix known red: ' <<<"$out" || fail "a fix known red key"; }
feat6 "known red: changed, the check is the next implementer's to fix, its retry and a resume too" medium
kr_named
docs_put implementer/story-pass 6-US1 "compared on $KR_SHA"
receipt 1 "$DOCS"
run feat "$sf" 6 "$R"
call_line 'answer call'
no_fix
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the links too")'
check feat6-kr-changed 0
to_fix "$DOCS"
! grep -qF 'known red check — accepted' "$sf" || fail "changed accepted the check"
run resume "$sf"
to_fix "$DOCS"
put implementer/story-fail 6-US1-2
run feat "$sf" 6 "$R"
retries_n 1
to_fix "$DOCS"
docs_put implementer/story-pass 6-US1-3 -
run feat "$sf" 6 "$R"
gates_n 2
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "leave it then")'
no_fix

# one gate per check: a second one broken after the first was accepted, then
# two at the same boundary
LINT='npx eslint .'
feat6 "known red: a second broken check after the first was accepted gets its own gate" medium
kr_named
docs_put implementer/story-pass 6-US1 "compared on ${KR_SHA:0:12}"
receipt 1 "$DOCS"
run feat "$sf" 6 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "docs can wait")'
docs_put implementer/story-clean 6-US2 -
CE_DOCS=("${CE[@]}")
ce_block "\`$LINT\`" "compared on $KR_SHA" '- run error: src/a.js:1:4: error Unexpected var' '- base error: src/a.js:1:9: error Unexpected var'
put_checks "$R" "$DOCS_FAIL" "- \`$LINT\` → fail (Unexpected var)" 'Check errors:' "${CE_DOCS[@]}" "${CE[@]}"
receipt 2 "$LINT"
run feat "$sf" 6 "$R"
check feat6-kr-second 0
gates_n 2
grep -qxF -- "- US2: known red on @BASE@: $LINT" <<<"$out" || fail "the second gate does not name the second check alone"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "lint too")'
[ "$(grep -c '^  accepted: yes$' "$KRF")" = 2 ] || fail "not both checks are accepted"

feat6 "known red: two broken checks at one boundary, one gate, approved accepts both" medium
kr_named
docs_put implementer/story-pass 6-US1 "compared on $KR_SHA"
CE_DOCS=("${CE[@]}")
ce_block "$LINT" "compared on $KR_SHA" '- run error: src/a.js: no-var, no-undef' '- base error: src/a.js: no-var, no-undef'
CE[1]='- ended: no'
put_checks "$R" "$DOCS_FAIL" "- $LINT → fail (Unexpected var)" 'Check errors:' "${CE_DOCS[@]}" "${CE[@]}"
receipt 1 "$DOCS"
receipt 1 "$LINT"
run feat "$sf" 6 "$R"
check feat6-kr-two 0
[ "$(grep -c '^    - known red: ' "$sf")" = 2 ] || fail "not two marks"
grep -qxF "    - known red: $KR_SHA $LINT" "$sf" || fail "the lint is not marked"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "both")'
[ "$(grep -c '^- \[x\] known red check — accepted on ' "$sf")" = 2 ] || fail "not both checks were accepted"

# another reason at the same boundary: the question comes with it
feat6 "known red: a blocker at the same boundary, the gate asks about the check too" medium
kr_named
docs_put implementer/story-pass 6-US1 "compared on $KR_SHA"
sed -i 's/^Design problems: none$/Design problems:\n- blocks: the parser can not do it — decide/' "$R"
receipt 1 "$DOCS"
run feat "$sf" 6 "$R"
[ "$(head -n 3 <<<"$out")" = "hard:
- US1: design problem
- US1: known red on @BASE@: $DOCS" ] || fail "not both reasons"
grep -qxF "    - known red: $KR_SHA $DOCS" "$sf" || fail "the gate is not marked"

feat6 "known red: checks that pass are not compared, no record, no question" medium
kr_named
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
! grep -qF 'known red' "$sf" || fail "a known red line"
[ ! -e "$KRF" ] || fail "a record"

# a copy a killed check left beside the worktree goes with the next decision
feat6 "known red: a clean copy left behind is removed by the next decision" medium
git -C "$top" worktree add -q --detach --lock --reason 'logistics base-check' "$top-base-copy" "$KR_SHA"
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] && [ ! -e "$top-base-copy" ] || fail "the copy is still there"
# the user's size can come while an agent compares a check there
feat6 "known red: a size call leaves the clean copy alone" medium
git -C "$top" worktree add -q --detach --lock --reason 'logistics base-check' "$top-base-copy" "$KR_SHA"
run feat "$sf" size large
[ "$rc" = 0 ] && [ -f "$top-base-copy/README.md" ] || fail "exit $rc, or the copy is gone"
feat6 "known red: anything else at that path is left alone, the decision goes on" medium
mkdir "$top-base-copy"
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
[ "$rc" = 0 ] && [ -d "$top-base-copy" ] || fail "exit $rc, or the directory is gone"

# a reformat turn: the next report is read as the first one was asked to be
feat6 "known red: a reformat block repeats the known red key" medium
kr_named
kr_clean_tree
run resume "$sf"
put implementer/bad-star 6-US1
kr_work_tree
run feat "$sf" 6 "$R"
[ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
[ "$(grep '^  known red' <<<"$out")" = "  known red: record on @BASE@" ] || fail "the key is not repeated"

# the rules' file is step.sh's own; without it no spawn is printed
feat6 "known red: the rules file is missing" medium
command mv -f "$skill/references/known-red.md" "$work/known-red.md"
run resume "$sf"
command mv -f "$work/known-red.md" "$skill/references/known-red.md"
one_line 1 'step: error: the known red rules are missing: @SKILL@/references/known-red.md'

# --- known red: /fix

fix_at "known red: fix 2, back to 2 has the check fixed" '2 Fix'
kr_named
docs_put implementer/bug-pass 2-fix "compared on $KR_SHA"
receipt 1 "$DOCS"
run fix "$sf" 2 "$R"
check fix2-kr-compared 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 2 (user: "fix the links too")'
check fix2-kr-back 0
to_fix "$DOCS"
run resume "$sf"
to_fix "$DOCS"

# kr_test <name> <verdict fixture>: /fix 3 with that report, its docs build
# broken on the base and the ones given failing on the run's own errors
kr_test() {
  fix_at "$1" '3 Test'
  kr_named
  S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
  docs_put "bug-assessor/$2" 3-test "compared on $KR_SHA"
  receipt 1 "$DOCS"
}
for v in verified partial; do
  kr_test "known red: fix 3 $v, the gate, then approved goes to the verdict's own row" "test-$v"
  run fix "$sf" 3 "$R"
  check "fix3-kr-$v" 0
  grep -qxF -- "- known red on @BASE@: $DOCS; verdict: $v" <<<"$out" || fail "another reason"
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
  check "fix3-kr-$v-approved" 0
done
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: ship with partial (user: "enough")'
gates_n 2
grep -qxF '  known red: on @BASE@' <<<"$out" && fail "a reviewer gets the implementer's key"

kr_test "known red: fix 3 verified, back to 2 has the check fixed" test-verified
run fix "$sf" 3 "$R"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 2 (user: "fix it")'
to_fix "$DOCS"

# a failed verdict: its own row. The first one is retried, the check asked
# about when it comes back; after the retry the gate asks about both
kr_test "known red: fix 3 failed, the retry first, then one gate for both" test-failed
put_checks "$R" '- bash tests/run.sh → fail (expected 2, got 3)' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
run fix "$sf" 3 "$R"
check fix3-kr-failed 0
retries_n 1
docs_put implementer/bug-pass 2-fix -
run fix "$sf" 2 "$R"
gates_n 1
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
kr_test "known red: fix 3 failed after the retry, ship with failed accepts the check" test-failed
S log '- [x] 3 Test [soft] — failed (retry 1 of 1): x; retry fix' '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — retry: applied; no deviations; checks pass'
run fix "$sf" 3 "$R"
check fix3-kr-failed-hard 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: ship with failed (user: "known")'
grep -qxF -e "- [x] known red check — accepted on $KR_SHA: $DOCS" "$sf" || fail "ship with failed did not accept the check"

# the run's own failure under a verdict that says nothing of it
kr_test "known red: fix 3 verified with a failing check of the run's own" test-verified
put_checks "$R" '- bash tests/run.sh → fail (expected 2, got 3)' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
run fix "$sf" 3 "$R"
check fix3-kr-own 0
[ "$(head -n 3 <<<"$out")" = "hard:
- checks fail: bash tests/run.sh
- known red on @BASE@: $DOCS; verdict: verified" ] || fail "not both reasons"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
[ "$(grep -c '^- \[x\] known red check — accepted on ' "$sf")" = 1 ] || fail "not the broken check alone was accepted"

# beside unaccounted items: the items alone go on their record
fix_at "known red: fix 3 with unaccounted items, one gate" '3 Test'
kr_named
S log '- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
docs_put bug-assessor/test-unaccounted 3-test "compared on $KR_SHA"
receipt 1 "$DOCS"
run fix "$sf" 3 "$R"
[ "$(head -n 3 <<<"$out")" = "hard:
- unaccounted items: live run
- known red on @BASE@: $DOCS; verdict: verified" ] || fail "not both reasons"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
grep -qxF -e '- [x] 3 Test — unaccounted: live run (user: "carry on")' "$sf" || fail "another unaccounted line"

# the tester's Checks are a closed form
# test_bad <what> <line text> <Checks and Check errors line>...
test_bad() {
  local want="$2"
  kr_test "known red: fix 3 Checks, $1 gets its reformat turn" test-verified
  put_checks "$R" "${@:3}"
  run fix "$sf" 3 "$R"
  [ "${out%%$'\n'*}" = reformat ] || fail "not a reformat"
  grep -qF "$want" "$sf" || fail "another unparsable line: $(tail -n 1 "$sf")"
}
test_bad '→ failed' '(Checks) — an item outside its format' '- npm test → failed (x)'
test_bad '→ fail with no error' '(Checks) — an item outside its format' '- npm test → fail'
test_bad 'a note after pass' '(Checks) — an item outside its format' '- npm test → pass (12 tests)'
test_bad 'a check: under another command' '(Check errors) — a check with errors and no → fail item in Checks' \
  '- npm test → fail (x)' 'Check errors:' '- check: npm run test' '- run test: a'
kr_test "known red: fix 3, a failing other: item is not judged" test-verified
put_checks "$R" '- bash tests/run.sh → pass' '- npm run e2e → not run (no browser)' '- other: a manual look → fail'
run fix "$sf" 3 "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"

# the review fixes and the ship fixes of /fix: the check broken on the base is
# asked about there, a failure of the run's own is phase 3's
for v in 4 5; do
  if [ "$v" = 4 ]; then
    fixes_case fix "known red: fix 4 review fixes, only the broken check: the gate"
  else
    scan5 "known red: fix 5 ship fixes, only the broken check: the gate" "$SCAN2"
    run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
    FX=5-fixes
  fi
  kr_named
  docs_put implementer/fix-pass "$FX" "compared on $KR_SHA"
  receipt 1 "$DOCS"
  run fix "$sf" "$FX" "$R"
  check "fix$v-kr-fixes" 0
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
  spawned feat-bug-assessor
  grep -qxF '  cycle: after review fixes' <<<"$out" || fail "not the test after the fixes"
done
fixes_case fix "known red: fix 4 review fixes, a failure of the run's own goes on to phase 3"
kr_named
docs_put implementer/fix-pass 4-fixes "compared on $KR_SHA"
put_checks "$R" '- bash tests/a.sh → fail (page 3 is empty)' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
receipt 1 "$DOCS"
run fix "$sf" 4-fixes "$R"
[ "${out%%$'\n'*}" = soft ] || fail "not soft"
spawned feat-bug-assessor

# --- known red: what the run broke is never hidden (US2; quickstart.md, section 2) ------------

LINT_FAIL="- $LINT → fail (Unexpected var)"
LINT_ERR='error Unexpected var, "x" — no-var'
# the lint's record of an earlier report, three errors, and its acceptance
KR_LINT=("- [x] known red check — on $KR_SHA (earlier, compared): $LINT" "    - error: src/a.js: $LINT_ERR" "    - error: src/b.js: $LINT_ERR" '    - error: src/c.js: error Parsing')
KR_LINT_OK="- [x] known red check — accepted on $KR_SHA: $LINT"
LINT3=("- run error: src/a.js:1:4: $LINT_ERR" "- run error: src/b.js:20:1: $LINT_ERR" '- run error: src/c.js:3:1: error Parsing')
NCMP='main not compared'
# lint_put <key> <base line or -> <run|base item>...: a story whose lint fails
# on these errors
lint_put() {
  put implementer/story-pass "$1"
  ce_block "$LINT" "$2" "${@:3}"
  put_checks "$R" '- bash tests/a.sh → pass' "$LINT_FAIL" 'Check errors:' "${CE[@]}"
}
# first_line <line>, has <line>, has_not <text>, logs <line>, logs_not <text>
first_line() { [ "${out%%$'\n'*}" = "$1" ] || fail "not $1"; }
has() { grep -qxF -e "$1" <<<"$out" || fail "no line: $1"; }
has_not() { ! grep -qF -e "$1" <<<"$out" || fail "in the output: $1"; }
logs() { grep -qxF -e "$1" "$sf" || fail "not in the Log: $1"; }
logs_not() { ! grep -qF -e "$1" "$sf" || fail "in the Log: $1"; }
failure() { has_input "  - $1"; }
has_input() { grep -qxF -e "$1" "$(sed -n 's/^  inputs: //p' <<<"$raw")" || fail "not in the inputs file: $1"; }

feat6 "known red: a fourth error in an accepted check, the retry then the gate" medium
kr_named
S log "${KR_LINT[@]}" "$KR_LINT_OK"
lint_put 6-US1 - "${LINT3[@]}" "- run error x2: src/new.js:1:1: $LINT_ERR"
run feat "$sf" 6 "$R"
check feat6-kr-fourth 0
lint_put 6-US1-2 - "${LINT3[@]}" "- run error x2: src/new.js:1:1: $LINT_ERR"
run feat "$sf" 6 "$R"
check feat6-kr-fourth-hard 0
gates_n 1
retries_n 1

feat6 "known red: a fourth error identical to one of the three" medium
kr_named
S log "${KR_LINT[@]}" "$KR_LINT_OK"
lint_put 6-US1 - "${LINT3[@]}" "${LINT3[0]/a.js:1:4/a.js:9:4}"
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
has "new error: $LINT: src/a.js: $LINT_ERR"
failure "$LINT: not on main's record: src/a.js: $LINT_ERR"
lint_put 6-US1-2 - "${LINT3[@]}" "${LINT3[0]/run error/run error x3}"
run feat "$sf" 6 "$R"
first_line hard:
has "- US1: checks fail after retry: $LINT"
has "new error: $LINT: 3 x src/a.js: $LINT_ERR"
has_not 'known red on'

# fewer errors than the record: broken, nothing to ask
feat6 "known red: some of the accepted errors" medium
kr_named
S log "${KR_LINT[@]}" "$KR_LINT_OK"
lint_put 6-US1 - "${LINT3[1]}"
run feat "$sf" 6 "$R"
first_line soft
has 'tasks: 2 done, 1 not verified; checks pass but known red'
retries_n 0

# no rerun was needed: nothing is said of main, and a later story may compare
feat6 "known red: an error in a file the run added, then the check compared by a later story" medium
kr_named
lint_put 6-US1 - "- run error: src/new.js:1:1: $LINT_ERR"
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
lint_put 6-US1-2 - "- run error: src/new.js:1:1: $LINT_ERR"
run feat "$sf" 6 "$R"
first_line hard:
has_not "$NCMP"
[ ! -e "$KRF" ] || fail "an entry for a check nobody compared"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "go on")'
lint_put 6-US2 "compared on $KR_SHA" "${LINT3[0]}" "${LINT3[0]/run/base}"
receipt 1 "$LINT"
run feat "$sf" 6 "$R"
has "- US2: known red on @BASE@: $LINT"
grep -qxF '  source: compared' "$KRF" || fail "the later comparison did not count"

# same_error <what> <run error> <base error> <recorded text>, other_error the
# same with no text: matched whole or the run's own
same_error() {
  feat6 "known red: $1 is the same error" medium
  kr_named
  lint_put 6-US1 "compared on $KR_SHA" "- run error: $2" "- base error: ${3//@COPY@/$top-base-copy}"
  receipt 1 "$LINT"
  run feat "$sf" 6 "$R"
  first_line hard:
  retries_n 0
  has "known red error: $4"
  logs "    - error: $4"
  grep -qxF -e "  error: $4" "$KRF" || fail "another text on the record"
}
other_error() {
  feat6 "known red: $1 is another error" medium
  kr_named
  lint_put 6-US1 "compared on $KR_SHA" "- run error: $2" "- base error: ${3//@COPY@/$top-base-copy}"
  receipt 1 "$LINT"
  run feat "$sf" 6 "$R"
  first_line soft
  retries_n 1
  has "new error: $LINT: $4"
  logs_not 'known red to ask'
}
same_error 'another line' 'src/a.js:9:4: x' 'src/a.js:120: x' 'src/a.js: x'
same_error 'a path under the copy' 'src/a.js:1: see src/b.js' "@COPY@/src/a.js:1: see @COPY@/src/b.js" 'src/a.js: see src/b.js'
same_error 'another duration and temporary path' '/tmp/x.1/out: timed out after 1.24s' '/tmp/y.22/out: timed out after 30s' '<tmp>: timed out after <time>'
same_error 'a message with separators' 'docs/a.md:3: a, b — c: "d", e — f → fail' 'docs/a.md:4: a, b — c: "d", e — f → fail' 'docs/a.md: a, b — c: "d", e — f → fail'
other_error 'another number' 'src/a.js:1: expected 2, got 4' 'src/a.js:1: expected 2, got 3' 'src/a.js: expected 2, got 4'
other_error 'one that differs after a separator' 'src/a.js: a, b — d' 'src/a.js: a, b — c' 'src/a.js: a, b — d'

for v in no unsaid; do
  feat6 "known red: a check that stopped before its end ($v)" medium
  kr_named
  lint_put 6-US1 "compared on $KR_SHA" "${LINT3[0]}" "${LINT3[0]/run/base}"
  if [ "$v" = no ]; then sed -i 's/^- ended: yes$/- ended: no/' "$R"; else sed -i '/^- ended: yes$/d' "$R"; fi
  receipt 1 "$LINT"
  run feat "$sf" 6 "$R"
  first_line hard:
  has "known red note: stopped before its end: it can't verify what the run broke behind its first error"
  logs '    - stopped before its end'
done

# a broken check and a failure of the run's own: the retry, then one question
feat6 "known red: broken and the run's own in one check, the retry then one question" medium
kr_named
lint_put 6-US1 "compared on $KR_SHA" "${LINT3[@]}" "${LINT3[0]/run/base}"
receipt 1 "$LINT"
run feat "$sf" 6 "$R"
check feat6-kr-both 0
gates_n 0
lint_put 6-US1-2 - "${LINT3[0]}"
run feat "$sf" 6 "$R"
check feat6-kr-both-asked 0
gates_n 1
retries_n 1

# the question put off is asked at the next boundary, whatever its report says
# of the check, unless it passes there
# put_off <name>: a story with the docs build broken and a test of its own failing
put_off() {
  feat6 "$1" medium
  kr_named
  docs_put implementer/story-pass 6-US1 "compared on $KR_SHA"
  put_checks "$R" '- bash tests/a.sh → fail (page 3 is empty)' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
  receipt 1 "$DOCS"
  run feat "$sf" 6 "$R"
  first_line soft
  logs "    - known red to ask: $KR_SHA $DOCS"
  failure 'bash tests/a.sh → fail (page 3 is empty)'
}
put_off "known red: the question put off, the next report does not name the check"
put implementer/story-pass 6-US1-2
run feat "$sf" 6 "$R"
[ "$(head -n 3 <<<"$out")" = "hard:
- US1: known red on @BASE@: $DOCS
tasks: 2 done, 1 not verified; checks pass" ] || fail "not the one question"
logs "    - known red: $KR_SHA $DOCS"
has 'known red error: docs/a.md: broken link, "x" — not found'
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
logs "- [x] known red check — accepted on $KR_SHA: $DOCS"
docs_put implementer/story-clean 6-US2 -
run feat "$sf" 6 "$R"
first_line soft
gates_n 1
# its gate's commit failed part way: the same call again still asks, once
put_off "known red: the question put off, the gate's call repeated after its record failed"
put implementer/story-pass 6-US1-2
fail_once "'record:'*"
run feat "$sf" 6 "$R"
unfail
[ "$rc" = 1 ] || fail "the injected failure did not fail the call"
run feat "$sf" 6 "$R"
has "- US1: known red on @BASE@: $DOCS"
gates_n 1
[ "$(grep -c '^    - known red: ' "$sf")" = 1 ] || fail "the gate's mark was logged twice"
put_off "known red: the question put off, the check passes at the next report"
put implementer/story-pass 6-US1-2
put_checks "$R" "- $DOCS → pass"
run feat "$sf" 6 "$R"
first_line soft
gates_n 0
# a command written with a machine path is the same check when it passes
MAKE='/usr/bin/make docs'
feat6 "known red: the question put off, a check named by a machine path passes" medium
kr_named
put implementer/story-pass 6-US1
ce_block "$MAKE" "compared on $KR_SHA" '- run error: docs/a.md:12: x' '- base error: docs/a.md:9: x'
put_checks "$R" '- bash tests/a.sh → fail (page 3 is empty)' "- $MAKE → fail (x)" 'Check errors:' "${CE[@]}"
receipt 2 "$MAKE"
run feat "$sf" 6 "$R"
logs "    - known red to ask: $KR_SHA <path>/make docs"
put implementer/story-pass 6-US1-2
put_checks "$R" "- $MAKE → pass"
run feat "$sf" 6 "$R"
first_line soft
gates_n 0
review_case "known red: a passing check's machine path stays out of the Log" feat small '7 Code review'
put code-reviewer/7a+7b-rule2 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
run feat "$sf" "${CALL[@]}"
put implementer/fix-pass 7-fixes
put_checks "$R" "- $MAKE → pass"
run feat "$sf" 7-fixes "$R"
[ "$(grep -cF '<path>/make docs → pass' "$sf")" = 1 ] || fail "the check is not logged"
logs_not "$MAKE"
# a gate that doesn't ask about the check leaves its question open
# after_gates <name> <Log line>...: put_off, those lines, then a report that
# doesn't name the check
after_gates() {
  put_off "$1"
  S log "${@:2}"
  put implementer/story-pass 6-US1-2
  run feat "$sf" 6 "$R"
}
OTHER_GATES=('- [x] 4 Design review [hard] — D1 need you' '    - answer: approved (user: "ok")' '- [x] 5 Tasks [soft] — 6 tasks; story.sh: match; analyze ran')
after_gates "known red: the question put off, asked after gates that don't ask it" "${OTHER_GATES[@]}"
first_line hard:
has "- US1: known red on @BASE@: $DOCS"
after_gates "known red: the question put off, then answered at a gate with its mark" \
  "- [x] move [hard] — known red on ${KR_SHA:0:7}: $DOCS" "    - known red: $KR_SHA $DOCS" '    - answer: changed (user: "fix it")' "${OTHER_GATES[@]}"
first_line soft
gates_n 2
after_gates "known red: two questions put off, one answered at a gate, the other asked" \
  '- [x] move — 1a2b3c4 → 5d6e7f8 (before 5 Tasks): checks fail; not verified: none' "    - known red to ask: $KR_SHA $LINT" \
  "- [x] move [hard] — known red on ${KR_SHA:0:7}: $LINT" "    - known red: $KR_SHA $LINT" '    - answer: changed (user: "fix it")'
first_line hard:
has "- US1: known red on @BASE@: $DOCS"
has_not "$LINT"
put_off "known red: the failure of the run's own again after the retry, one gate for both"
docs_put implementer/story-pass 6-US1-2 -
put_checks "$R" '- bash tests/a.sh → fail (page 3 is empty)' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
run feat "$sf" 6 "$R"
[ "$(head -n 4 <<<"$out")" = "hard:
- US1: checks fail after retry: bash tests/a.sh
- US1: known red on @BASE@: $DOCS
tasks: 2 done, 1 not verified; checks fail" ] || fail "not both reasons"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
[ "$(grep '^- \[x\] known red check — accepted on ' "$sf")" = "- [x] known red check — accepted on $KR_SHA: $DOCS" ] || fail "not the broken check alone was accepted"

# main could not be compared: the retry, then a gate that says why
feat6 "known red: not compared, the retry then a gate that says why" medium
kr_named
lint_put 6-US1 'not compared (node_modules is missing; nothing to reuse)' "${LINT3[0]}"
run feat "$sf" 6 "$R"
check feat6-kr-not-compared 0
lint_put 6-US1-2 - "${LINT3[0]}"
run feat "$sf" 6 "$R"
check feat6-kr-not-compared-hard 0
call_line 'answer call'
run resume "$sf"
has "new error: $LINT: src/a.js: $LINT_ERR"
has "not compared: $LINT: node_modules is missing; nothing to reuse"
has "- US1: $NCMP: $LINT (node_modules is missing, nothing to reuse)"

# an up-front record outlives a comparison that could not be made
KR_LINT_UP=("${KR_LINT[0]/, compared/, up front}" "${KR_LINT[@]:1}")
feat6 "known red: up front, then not compared, only recorded errors" medium
kr_named
S log "${KR_LINT_UP[@]}"
lint_put 6-US1 'not compared (no npm)' "${LINT3[@]}"
run feat "$sf" 6 "$R"
has "- US1: known red on @BASE@: $LINT"
has_not "$NCMP"
retries_n 0
grep -qxF '  source: not compared (no npm)' "$KRF" || fail "the comparison that failed is not on the record"
[ "$(grep -c '^  error: ' "$KRF")" = 3 ] || fail "the entry lost its errors"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
lint_put 6-US2 - "${LINT3[@]}"
run feat "$sf" 6 "$R"
first_line soft
gates_n 1
feat6 "known red: up front, then not compared, one error more" medium
kr_named
S log "${KR_LINT_UP[@]}" "$KR_LINT_OK"
for k in 6-US1 6-US1-2; do
  lint_put "$k" 'not compared (no npm)' "${LINT3[@]}" '- run error: src/d.js:1: x'
  run feat "$sf" 6 "$R"
  has "new error: $LINT: src/d.js: x"
  has_not 'new error: npx eslint .: src/a.js'
done
has "- US1: checks fail after retry: $LINT"
has "- US1: $NCMP: $LINT (no npm)"
has_not 'known red on'

# compared on counts with its receipt only
# no_receipt <what> [<exit code> <command> [<sha>]]
no_receipt() {
  feat6 "known red: compared on with $1" medium
  kr_named
  if [ "$#" -gt 1 ]; then receipt "${@:2}"; fi
  lint_put 6-US1 "compared on $KR_SHA" "${LINT3[0]}" "${LINT3[0]/run/base}"
  run feat "$sf" 6 "$R"
  first_line soft
  retries_n 1
  has "not compared: $LINT: no base run recorded"
  failure "$LINT: not compared with main (no base run recorded)"
  ! grep -q '^  error' "$KRF" || fail "an error with no run behind it is on the record"
  logs_not 'known red check — on'
}
no_receipt 'no receipt'
no_receipt 'the receipt of another command' 1 "$DOCS"
no_receipt 'the receipt of another commit' 1 "$LINT" 1111111111111111111111111111111111111111
feat6 "known red: compared on with a receipt of a check that passed on the base" medium
kr_named
receipt 0 "$LINT"
lint_put 6-US1 "compared on $KR_SHA" "${LINT3[0]}" "${LINT3[0]/run/base}"
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
has_not 'not compared: '
grep -qxF '  source: compared' "$KRF" || fail "the comparison did not count"
! grep -q '^  error' "$KRF" || fail "an error of a check that passed there is on the record"

feat6 "known red: compared on another commit is ignored" medium
kr_named
receipt 1 "$LINT"
receipt 1 "$LINT" 1111111111111111111111111111111111111111
lint_put 6-US1 'compared on 1111111' "${LINT3[0]}" "${LINT3[0]/run/base}"
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
[ ! -e "$KRF" ] || fail "an entry from another commit"
feat6 "known red: a second comparison of a check is ignored" medium
kr_named
S log "${KR_LINT[@]}" "$KR_LINT_OK"
receipt 1 "$LINT"
lint_put 6-US1 "compared on $KR_SHA" "${LINT3[@]}" '- run error: src/d.js:1: x' '- base error: src/d.js:1: x'
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
has "new error: $LINT: src/d.js: x"
! grep -qF 'src/d.js' "$KRF" || fail "the second comparison reached the record"

# more than 200 errors on a side are not matched, 200 are
# many <run|base> <n>: MANY = that many error items
many() {
  local i
  MANY=()
  for ((i = 1; i <= $2; i++)); do MANY+=("- $1 error: src/f$i.js:$i: $LINT_ERR"); done
}
for v in run base said; do
  feat6 "known red: too many errors ($v)" medium
  kr_named
  receipt 1 "$LINT"
  for k in 6-US1 6-US1-2; do
    case $v in
      run) many run 201; lint_put "$k" "compared on $KR_SHA" "${MANY[@]}" "${LINT3[0]/run/base}" ;;
      base) many base 201; lint_put "$k" "compared on $KR_SHA" "${LINT3[0]}" "${MANY[@]}" ;;
      said) lint_put "$k" 'not compared (too many errors)' ;;
    esac
    run feat "$sf" 6 "$R"
    if [ "$k" = 6-US1 ]; then
      first_line soft
      failure "$LINT: not compared with main (too many errors)"
    fi
    has "not compared: $LINT: too many errors"
    has_not 'new error: '
  done
  [ "$(head -n 4 <<<"$out")" = "hard:
- US1: checks fail after retry: $LINT
- US1: $NCMP: $LINT (too many errors)
tasks: 2 done, 1 not verified; checks fail" ] || fail "another gate"
  ! grep -q '^  error' "$KRF" || fail "errors on the record"
done
feat6 "known red: 200 errors on both sides are matched" medium
kr_named
receipt 1 "$LINT"
many run 200
CE_RUN=("${MANY[@]}")
many base 200
lint_put 6-US1 "compared on $KR_SHA" "${CE_RUN[@]}" "${MANY[@]}"
run feat "$sf" 6 "$R"
first_line hard:
has "- US1: known red on @BASE@: $LINT"
has 'known red error: … and 180 more'
[ "$(grep -c '^  error: ' "$KRF")" = 200 ] || fail "not every error is on the record"
feat6 "known red: 23 errors of the run's own, 20 and a count" medium
kr_named
many run 23
lint_put 6-US1 - "${MANY[@]}"
run feat "$sf" 6 "$R"
[ "$(grep -c '^new error: ' <<<"$out")" = 21 ] || fail "not 20 errors and a count"
has "new error: $LINT: … and 3 more"
failure "$LINT: not on main's record: … and 3 more"

# no secret and no machine path in what is printed, logged or recorded. The
# values are cut here so that the repository's own scan has nothing to say
feat6 "known red: secrets and machine paths of errors stay out" medium
kr_named
receipt 1 "$LINT"
PASS1='1234abc!x' TOK1='Zq81mXv0/opt/Lw3NcR7tYp2Ue5Ha'
SAFE=(
  "src/a.js:3: https://ad""min:$PASS1@db refused"
  "src/b.js: tok""en=$TOK1"
  "/home/someone/proj/x.js:4: bad"
  "$top/src/c.js:4: bad"
)
lint_put 6-US1 "compared on $KR_SHA" "${SAFE[@]/#/- run error: }" "- run error: src/new.js: https://ad""min:$PASS1@db2" "${SAFE[@]/#/- base error: }"
run feat "$sf" 6 "$R"
first_line soft
lint_put 6-US1-2 - "${SAFE[@]/#/- run error: }" "- run error: src/new.js: https://ad""min:$PASS1@db2"
run_soft="$raw"
run feat "$sf" 6 "$R"
first_line hard:
for v in "$PASS1" abc!x "$TOK1" Lw3NcR7 /home/someone "$top/src/c.js"; do
  ! grep -qF -e "$v" <<<"$run_soft$raw" || fail "printed: $v"
  ! grep -qF -e "$v" "$sf" "$KRF" || fail "logged or recorded: $v"
done
has 'known red error: <path>/x.js: bad'
has 'known red error: src/c.js: bad'
[ "$(grep -c '^new error: ' <<<"$out")" = 1 ] || fail "not the one error of the run's own"

# the review fixes of /feat, and /fix
fixes_case feat "known red: feat 7 review fixes, broken and the run's own, the retry then both"
kr_named
receipt 1 "$DOCS"
for k in 7-fixes 7-fixes-2; do
  if [ "$k" = 7-fixes ]; then v="compared on $KR_SHA"; else v=-; fi
  docs_put implementer/fix-pass "$k" "$v"
  put_checks "$R" "$LINT_FAIL" "$DOCS_FAIL" 'Check errors:' "${CE[@]}" "- check: $LINT" '- base: not compared (no npm)' '- run error: src/d.js:1: x'
  run feat "$sf" 7-fixes "$R"
  if [ "$k" = 7-fixes ]; then check fixes-kr-both 0; else check fixes-kr-both-hard 0; fi
done

fix_at "known red: fix 2, not compared, the gate says why" '2 Fix'
kr_named
docs_put implementer/bug-pass 2-fix -
sed -i 's|^- ended: yes$|&\n- base: not compared (no hugo)|' "$R"
run fix "$sf" 2 "$R"
[ "$(head -n 3 <<<"$out")" = "hard:
- check fails: $DOCS
- $NCMP: $DOCS (no hugo)" ] || fail "another gate"
has "not compared: $DOCS: no hugo"

for v in 4 5; do
  if [ "$v" = 4 ]; then
    fixes_case fix "known red: fix 4 review fixes, both: the question waits for phase 3"
  else
    scan5 "known red: fix 5 ship fixes, both: the question waits for phase 3" "$SCAN2"
    run fix "$sf" "${CALL[@]}" 'answer: changed (user: "use test-token")'
    FX=5-fixes
  fi
  kr_named
  receipt 1 "$DOCS"
  docs_put implementer/fix-pass "$FX" "compared on $KR_SHA"
  put_checks "$R" '- bash tests/a.sh → fail (page 3 is empty)' "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
  run fix "$sf" "$FX" "$R"
  check "fix$v-kr-both" 0
  put bug-assessor/test-verified 3-test
  run fix "$sf" 3 "$R"
  has "- known red on @BASE@: $DOCS; verdict: verified"
  logs "    - known red: $KR_SHA $DOCS"
done

# --- known red: the up-front record covers every check (US3; quickstart.md, section 2) ---------

# up_first <name> [<size>]: a first story spawned with record on, its edits made
up_first() {
  feat6 "$1" "${2:-medium}"
  kr_named
  kr_clean_tree
  run resume "$sf"
  has '  known red: record on @BASE@'
  kr_work_tree
}
BUILD='make build'
UP='before the first edit'
# the lint's three errors as the base shows them
LINT3_BASE=("${LINT3[@]/run/base}")

up_first "known red: a build, a lint and a test check red up front, one gate, then one comparison"
put implementer/story-pass 6-US1
ce_block "$BUILD" "$UP" '- run error: src/m.c:4: no such header' '- base error: src/m.c:4: no such header'
CE[1]='- ended: no'
CE_ALL=("${CE[@]}")
ce_block "$LINT" "$UP" "${LINT3[@]}" "${LINT3_BASE[@]}"
CE_ALL+=("${CE[@]}")
ce_block 'bash tests/a.sh' "$UP" '- run test: tests/a.sh' '- base test: tests/a.sh'
CE_ALL+=("${CE[@]}")
put_checks "$R" "- $BUILD → fail (no such header)" "$LINT_FAIL" '- bash tests/a.sh → fail (expected 2, got 3)' 'Check errors:' "${CE_ALL[@]}"
run feat "$sf" 6 "$R"
check feat6-kr-up-front 0
retries_n 0
gates_n 1
[ "$(grep -c "^- \[x\] known red check — on $KR_SHA (6-US1, up front): " "$sf")" = 3 ] || fail "not three checks recorded up front"
[ "$(grep -c '^  source: up front$' "$KRF")" = 3 ] || fail "not three entries"
logs_not 'known red — on'
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "all three")'
[ "$(grep -c '^  accepted: yes$' "$KRF")" = 3 ] || fail "not all three were accepted"
# an error off the up-front list, on the base too: its one comparison counts
receipt 1 "$LINT"
put implementer/story-clean 6-US2
ce_block "$LINT" "compared on $KR_SHA" "${LINT3[@]}" '- run error: src/d.js:1: x' "${LINT3_BASE[@]}" '- base error: src/d.js:1: x'
put_checks "$R" "$LINT_FAIL" 'Check errors:' "${CE[@]}"
run feat "$sf" 6 "$R"
first_line soft
gates_n 1
retries_n 0
logs "- [x] known red check — on $KR_SHA (6-US2, compared): $LINT"
grep -qxF '  error: src/d.js: x' "$KRF" || fail "the compared error is not on the record"
[ "$(grep -c '^  source: up front$' "$KRF")" = 2 ] || fail "the other two entries changed"

# recorded and not failing at its own boundary: asked where it first fails
up_first "known red: the first failure of a check recorded up front is asked about, no retry"
put implementer/story-pass 6-US1
ce_block "$LINT" "$UP" "${LINT3_BASE[@]}"
put_checks "$R" '- bash tests/a.sh → pass' 'Check errors:' "${CE[@]}"
run feat "$sf" 6 "$R"
first_line soft
gates_n 0
has '  known red: on @BASE@'
has '  known red file: @TOP@/specs/x/reports/known-red-@BASE12@.in.md'
put implementer/story-clean 6-US2
ce_block "$LINT" - "${LINT3[@]}"
put_checks "$R" "$LINT_FAIL" 'Check errors:' "${CE[@]}"
run feat "$sf" 6 "$R"
first_line hard:
has "- US2: known red on @BASE@: $LINT"
gates_n 1
retries_n 0

# only the first report's word is taken for what was red before the first edit
feat6 "known red: a later before the first edit block is ignored" medium
kr_named
S log "- [x] known red — on $KR_SHA (earlier): none"
lint_put 6-US1 "$UP" "${LINT3[@]}" "${LINT3_BASE[@]}"
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
[ ! -e "$KRF" ] || fail "a later report wrote the up-front record"

# the none line (the plain case is with the later docs build, above)
up_first "known red: nothing red up front, said by the report of a reformat turn"
put implementer/bad-star 6-US1
run feat "$sf" 6 "$R"
first_line reformat
logs_not 'known red — on'
put implementer/story-pass 6-US1-2
run feat "$sf" 6 "$R"
first_line soft
logs "- [x] known red — on $KR_SHA (6-US1-2): none"
up_first "known red: no step record, no line about the up-front run"
command rm -f "$rd/last-step.md"
put implementer/story-pass 6-US1
run feat "$sf" 6 "$R"
first_line soft
logs_not 'known red'

# up front and not compared in one report: broken, its errors in the Log
up_first "known red: up front, then not compared, in one report"
put implementer/story-pass 6-US1
ce_block "$LINT" "$UP" "${LINT3_BASE[@]}"
CE_ALL=("${CE[@]}")
ce_block "$LINT" 'not compared (no npm)' "${LINT3[@]}"
put_checks "$R" "$LINT_FAIL" 'Check errors:' "${CE_ALL[@]}" "${CE[@]}"
fail_once "'record:'*"
run feat "$sf" 6 "$R"
unfail
[ "$rc" = 1 ] || fail "the injected failure did not fail the call"
run feat "$sf" 6 "$R"
has "- US1: known red on @BASE@: $LINT"
has_not "$NCMP"
retries_n 0
grep -qxF '  source: not compared (no npm)' "$KRF" || fail "the comparison that failed is not on the record"
[ "$(grep -c "^- \[x\] known red check — on $KR_SHA (6-US1, up front): $LINT\$" "$sf")" = 1 ] || fail "not one up-front line"
logs "    - error: src/a.js: $LINT_ERR"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
lint_put 6-US2 - "${LINT3[@]}" '- run error: src/d.js:1: x'
run feat "$sf" 6 "$R"
first_line soft
retries_n 1
has "new error: $LINT: src/d.js: x"
has "not compared: $LINT: no npm"

# --- known red: the ship and the code review (US4; quickstart.md, section 2) -------------------

HELD='ship held: checks could not be matched'
OWN_FAIL='- bash tests/a.sh → fail (page 3 is empty)'
OWN_CE=('- check: bash tests/a.sh' '- ended: yes' '- run test: tests/a.sh')
# ship8 <name>: a /feat run whose shipper has been spawned; ship5: a /fix one
ship8() {
  new_case "$1" feat
  kr_named
  S set 'Current phase' 'done (shipping)'
  S log '- [x] 6 US1 — not verified: none' '- [x] 7 Code review [soft] — auto-applied none' '- [x] 8 Ship'
}
ship5() {
  fix_at "$1" 'done (shipping)'
  kr_named
  S log '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
    '- [x] 3 Test [hard] — partial: x' '    - answer: skip 4 (user: "tiny")' '- [x] 5 Ship'
}

ship8 "held: feat 8, a check broken on main, approved ships again"
docs_put shipper/held 8-ship "compared on $KR_SHA"
receipt 1 "$DOCS"
run feat "$sf" 8 "$R"
check feat8-held 0
logs '- Current phase: 8 Ship'
call_line 'answer call'
run resume "$sf"
check feat8-held-resume 0
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
check feat8-held-approved 0
spawned feat-shipper
logs "- [x] known red check — accepted on $KR_SHA: $DOCS"

ship8 "held: feat 8, changed, the ship fixes then the ship"
docs_put shipper/held 8-ship "compared on $KR_SHA"
receipt 1 "$DOCS"
run feat "$sf" 8 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the links")'
check feat8-held-changed 0
spawned feat-implementer
to_fix "$DOCS"
has_input 'secret hits: none'
has_input '  - fix the links'
run resume "$sf"
spawned feat-implementer
to_fix "$DOCS"
has_input 'secret hits: none'
put_fixes fix-pass 8-fixes
run feat "$sf" 8-fixes "$R"
spawned feat-shipper
put shipper/pr 8-ship-2
run feat "$sf" 8 "$R"
has 'done: PR #42'
gates_n 1

ship8 "held: feat 8, a failure of the run's own beside the broken check"
docs_put shipper/held 8-ship "compared on $KR_SHA"
put_checks "$R" "$OWN_FAIL" "$DOCS_FAIL" 'Check errors:' "${OWN_CE[@]}" "${CE[@]}"
receipt 1 "$DOCS"
run feat "$sf" 8 "$R"
check feat8-held-both 0
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix both")'
to_fix "$DOCS"
failure 'bash tests/a.sh → fail'

ship8 "held: feat 8, a failure of the run's own alone, changed is valid"
put shipper/held 8-ship
put_checks "$R" "$OWN_FAIL" 'Check errors:' "${OWN_CE[@]}"
run feat "$sf" 8 "$R"
check feat8-held-own 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'picked is not valid at 8 Ship' 'answer: picked B1 (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "page 3")'
spawned feat-implementer
no_fix
failure 'bash tests/a.sh → fail'
run resume "$sf"
failure 'bash tests/a.sh → fail'
# approved does not wave it through: the ship is tried and held again
put_fixes fix-pass 8-fixes
run feat "$sf" 8-fixes "$R"
put shipper/held 8-ship-2
put_checks "$R" "$OWN_FAIL" 'Check errors:' "${OWN_CE[@]}"
run feat "$sf" 8 "$R"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "try again")'
spawned feat-shipper
logs_not 'accepted on'

ship8 "held: feat 8, a check main could not be compared for"
put shipper/held 8-ship
ce_block "$LINT" 'not compared (no npm)' "${LINT3[0]}"
put_checks "$R" "$LINT_FAIL" 'Check errors:' "${CE[@]}"
run feat "$sf" 8 "$R"
has "- checks fail: $LINT"
has "- $NCMP: $LINT (no npm)"

ship8 "held: feat 8, nothing own and nothing waiting, changed is valid"
put shipper/held 8-ship
run feat "$sf" 8 "$R"
[ "$(head -n 2 <<<"$out")" = "hard:
- $HELD" ] || fail "another gate"
logs '    - held'
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "look at the log")'
spawned feat-implementer
has_input 'secret hits: none'

ship8 "held: feat 8, no Checks: line gets the unmatched gate, a bad item its reformat turn"
put shipper/held 8-ship
sed -i '/^Checks:$/,/^Check errors: /d' "$R"
run feat "$sf" 8 "$R"
has "- $HELD"
ship8 "held: feat 8, a Check errors item outside its format"
put shipper/held 8-ship
put_checks "$R" "$OWN_FAIL" 'Check errors:' '- run test: before any check'
run feat "$sf" 8 "$R"
first_line reformat

ship8 "held: feat 8, a PR with a broken check under Not verified is done, no gate"
put shipper/pr 8-ship
sed -i "s|^Not verified: none\$|Not verified:\n- n/a → $DOCS → already broken on main ${KR_SHA:0:7}|" "$R"
run feat "$sf" 8 "$R"
first_line soft
has 'done: PR #42'
gates_n 0

ship5 "held: fix 5, approved ships again"
docs_put shipper/held 5-ship "compared on $KR_SHA"
receipt 1 "$DOCS"
run fix "$sf" 5 "$R"
check fix5-held 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
spawned feat-shipper
ship5 "held: fix 5, changed, the ship fixes then phase 3"
docs_put shipper/held 5-ship "compared on $KR_SHA"
receipt 1 "$DOCS"
run fix "$sf" 5 "$R"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "fix the links")'
check fix5-held-changed 0
to_fix "$DOCS"
put_fixes fix-pass 5-fixes
run fix "$sf" 5-fixes "$R"
spawned feat-bug-assessor

# --- the checks form (contracts/step.md)

# checks_put <Checks and Check errors line>...: C = reports/ship-checks.md
checks_put() {
  C="$rd/ship-checks.md"
  { printf 'Checks:\n'; printf '%s\n' "$@"; } >"$C"
}
# docs_ce <base line or ->: CE = the docs build's block, as docs_put
docs_ce() {
  docs_put implementer/story-pass scratch "$1"
  command rm -f "$R"
}
# checks_run [<answer>]: the call; it leaves the step record and Current phase
# alone, and adds no gate line
checks_run() {
  local rec phase gates
  printf 'the record of the open boundary\n' >"$rd/last-step.md"
  rec="$(cat "$rd/last-step.md")"
  phase="$(grep '^- Current phase: ' "$sf")"
  gates="$(grep -c '\[hard\]\|\[soft\]' "$sf" || true)"
  run feat "$sf" checks "$C" "$@"
  [ "$(cat "$rd/last-step.md")" = "$rec" ] || fail "the step record changed"
  [ "$(grep '^- Current phase: ' "$sf")" = "$phase" ] || fail "Current phase changed"
  [ "$(grep -c '\[hard\]\|\[soft\]' "$sf" || true)" = "$gates" ] || fail "a gate line"
}
CARRY='answer: approved (user: "carry on")'

ship8 "checks: nothing fails, pass"
checks_put '- bash tests/a.sh → pass' 'Check errors: none'
checks_run
[ "$rc" = 0 ] && [ "$out" = 'checks: pass' ] || fail "not pass alone"
logs_not 'known red'
[ ! -e "$KRF" ] || fail "a record"

ship8 "checks: a broken check asks, the same file again logs nothing twice"
docs_ce "compared on $KR_SHA"
receipt 1 "$DOCS"
checks_put "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
checks_run
check checks-ask 0
grep -qxF '  source: compared' "$KRF" || fail "the comparison is not on the record"
checks_run
check checks-ask-again 0
command rm -f "$KRF"
checks_run
first_line 'checks: ask'
has 'known red error: 2 x docs/b.md: REF_NOT_FOUND'
[ "$(grep -c '^- \[x\] known red check — on ' "$sf")" = 1 ] || fail "the check is logged twice"
# the held report that follows brings nothing new to the record
docs_put shipper/held 8-ship "compared on $KR_SHA"
command rm -f "$rd/last-step.md"
run feat "$sf" 8 "$R"
has "- known red on @BASE@: $DOCS"
[ "$(grep -c '^- \[x\] known red check — on ' "$sf")" = 1 ] || fail "the held report logs the check again"

ship8 "checks: the broken check accepted, pass with its line"
S log "${KR_LINT[@]}" "$KR_LINT_OK"
ce_block "$LINT" - "${LINT3[@]}"
checks_put "$LINT_FAIL" 'Check errors:' "${CE[@]}"
checks_run
[ "$out" = "checks: pass
failing check: \`$LINT\` — already broken on main @BASE@" ] || fail "another output"

ship8 "checks: the run's own failures first, in fixed words"
S log "${KR_LINT[@]}" "$KR_LINT_OK"
docs_ce "compared on $KR_SHA"
receipt 1 "$DOCS"
CE_DOCS=("${CE[@]}")
ce_block "$LINT" - "${LINT3[@]}" '- run error: src/d.js:1: x'
checks_put "$DOCS_FAIL" "- \`$LINT\` → fail (Unexpected var)" "$OWN_FAIL" 'Check errors:' "${CE_DOCS[@]}" "${CE[@]}" "${OWN_CE[@]}"
checks_run
check checks-own 0
[ "$(grep '^failing check: ' <<<"$out")" = "failing check: \`$LINT\` — fails, not on main @BASE@
failing check: \`bash tests/a.sh\` — fails, not on main @BASE@
failing check: \`$DOCS\` — already broken on main @BASE@" ] || fail "other failing check lines"

ship8 "checks: a check main could not be compared for"
ce_block "$LINT" 'not compared (no npm)' "${LINT3[0]}"
checks_put "$LINT_FAIL" 'Check errors:' "${CE[@]}"
checks_run
[ "$out" = "checks: own
new error: $LINT: src/a.js: $LINT_ERR
not compared: $LINT: no npm
failing check: \`$LINT\` — fails, main not compared" ] || fail "another output"

ship8 "checks: before the first edit is not taken at the ship"
ce_block "$LINT" "$UP" "${LINT3[0]}" "${LINT3_BASE[0]}"
checks_put "$LINT_FAIL" 'Check errors:' "${CE[@]}"
checks_run
first_line 'checks: own'
[ ! -e "$KRF" ] || fail "a record from an up-front block"

ship8 "checks: a whole implementer report, its move undone is only recorded"
docs_put implementer/story-pass ship-checks "compared on $KR_SHA"
receipt 1 "$DOCS"
C="$R"
checks_run
first_line 'checks: ask'
ship8 "checks: an undone move"
docs_put implementer/story-pass ship-checks "compared on $KR_SHA"
receipt 1 "$DOCS"
C="$R"
printf 'Move (rebase mode): undone (1234567 → 89abcde)\n' >>"$C"
checks_run
[ "$out" = 'checks: pass' ] || fail "not pass alone"
logs "- [x] known red check — on $KR_SHA (ship-checks, compared): $DOCS"

# the answer: only once the run is shipped
ship8 "checks: an answer during the run is refused"
docs_ce "compared on $KR_SHA"
receipt 1 "$DOCS"
checks_put "$DOCS_FAIL" 'Check errors:' "${CE[@]}"
checks_run "$CARRY"
one_line 0 'refused: the run is not shipped (done (shipping))'
logs_not 'known red'
S set 'Current phase' 'done (PR #42)'
checks_run
first_line 'checks: ask'
checks_run "$CARRY"
check checks-answered 0
grep -qxF '  accepted: yes' "$KRF" || fail "the record does not say accepted"
checks_run "$CARRY"
one_line 0 'refused: nothing waits for an answer'
checks_run
first_line 'checks: pass'

ship8 "checks: shipped, one answer leaves the run's own failure"
S set 'Current phase' 'done (PR #42)'
docs_ce "compared on $KR_SHA"
receipt 1 "$DOCS"
checks_put "$DOCS_FAIL" "$OWN_FAIL" 'Check errors:' "${CE[@]}" "${OWN_CE[@]}"
checks_run
first_line 'checks: own'
has "known red: $DOCS"
checks_run "$CARRY"
first_line 'checks: own'
has_not 'known red'
has 'new error: bash tests/a.sh: tests/a.sh'
logs "- [x] known red check — accepted on $KR_SHA: $DOCS"
grep -qxF '  accepted: yes' "$KRF" || fail "the record does not say accepted"

ship8 "checks: a file that can not be read is refused, nothing logged"
C="$rd/ship-checks.md"
checks_run
one_line 0 'refused: report missing: ship-checks.md'
checks_put '- bash tests/a.sh failed'
checks_run
one_line 0 'refused: ship-checks.md: line 1 (Checks) — an item outside its format'
checks_put "$OWN_FAIL" 'Check errors:' '- run test: x'
checks_run
one_line 0 'refused: ship-checks.md: line 3 (Check errors)'
[ "$(grep -c '' "$sf")" = "$before" ] || fail "logged on a refusal"

ship8 "checks: the file's place and the call's form"
checks_put '- bash tests/a.sh → pass'
command cp "$C" "$top/specs/x/ship-checks.md"
run feat "$sf" checks "$top/specs/x/ship-checks.md"
one_line 1 "step: error: checks: ship-checks.md is not in the state file's reports/"
for v in 'answer: changed (user: "x")' 'answer: stop (user: "x")' more; do
  run feat "$sf" checks "$C" "$v"
  one_line 2 'step: usage: checks takes answer: approved'
done
run feat "$sf" checks
one_line 2 'step: usage: '
run feat "$sf" checks reports/ship-checks.md
one_line 2 'step: usage: '
sed -i 's|^\(- Branch: .* Worktree: \).*$|\1/gone/elsewhere|' "$sf"
run feat "$sf" checks "$C"
[ "$rc" = 0 ] && [ "$out" = 'checks: pass' ] || fail "the Worktree: line is compared"

# --- the code reviewers' record

# reviewers <lines of the Log>...: /feat 7's first batch
reviewers() {
  new_case "$1" feat
  kr_named
  S set 'Current phase' '7 Code review'
  S log "${@:2}"
  run resume "$sf"
}
reviewers "known red: code reviewers get the record once a check is accepted" "${KR_LINT[@]}" "$KR_LINT_OK"
[ "$(grep -c '^  known red file: ' <<<"$out")" = "$(grep -c '^spawn: feat-code-reviewer$' <<<"$out")" ] || fail "not every reviewer has the record"
has '  known red file: @TOP@/specs/x/reports/known-red-@BASE12@.in.md'
! grep -qE '^  (known red|known red rules|base check script): ' <<<"$out" || fail "a reviewer gets an implementer's key"
grep -qxF '  accepted: yes' "$KRF" || fail "the record does not say accepted"
medium7 "known red: the lens 7e reviewer gets the record too" medium "${KR_LINT[@]}" "$KR_LINT_OK"
spawned feat-code-reviewer
grep -qxF "  known red file: $rd/known-red-${KR_SHA:0:12}.in.md" <<<"$raw" || fail "the 7e reviewer has no record"
reviewers "known red: code reviewers get no record while no check is accepted" "${KR_LINT[@]}"
has_not 'known red'

# --- known red: moves (US5; quickstart.md, section 2) ----------------------------------------
# The move's agent is a report, but the case's repo really moves onto the new
# main (go_new), so that the run's base is the new one when the report is read.

# new_named: OLD and NEW written @OLD@ and @NEW@, @OLD12@ and @NEW12@ in their
# records' names; KRO and KRF = those records
new_named() {
  sub_from=("$OLD" "${OLD:0:12}" "${OLD:0:7}" "$NEW" "${NEW:0:12}" "${NEW:0:7}")
  sub_to=(@OLD@ @OLD12@ @OLD@ @NEW@ @NEW12@ @NEW@)
  KRO="$rd/known-red-${OLD:0:12}.in.md"
  KRF="$rd/known-red-${NEW:0:12}.in.md"
}
# go_new: the case's branch onto the new main, the run's work kept
go_new() { git -C "$top" merge -q --ff-only refs/remotes/origin/main; }
# kr_move <name> <Log line>...: main moved before phase 3, with those lines
# about the old base; CALL = the move's boundary words
kr_move() {
  new_case "$1" feat
  if [ "$#" -gt 1 ]; then S log "${@:2}"; fi
  own_origin
  move_main
  new_named
  put specifier/soft 2-specify
  run feat "$sf" 2 "$R"
  call_line boundary
}
# move_put <implementer fixture> <base line or -> <run|base item>...: the move's
# report at its boundary, its lint failing on these errors
move_put() {
  put_at "implementer/$1" "${CALL[1]}"
  sed -i 's/^Checks: none$/Checks:/' "$R"
  ce_block "$LINT" "$2" "${@:3}"
  put_checks "$R" '- bash tests/a.sh → pass' "$LINT_FAIL" 'Check errors:' "${CE[@]}"
}
MOVED="- [x] move — 1a2b3c4 → 5d6e7f8 (before 3 Plan): checks"
# moved_lint <item>...: main has the lint's errors too, and the receipt says so
moved_lint() {
  move_put rebase-moved "compared on $NEW" "$@"
  receipt 1 "$LINT" "$NEW"
  go_new
}
BOTH3=("${LINT3[@]}" "${LINT3[@]/run/base}")
FOURTH=("- run error: src/d.js:9: $LINT_ERR" "- base error: src/d.js:7: $LINT_ERR")

kr_move "move, known red: the same errors on the new main, the answer holds" "${KR_LINT[@]}" "$KR_LINT_OK"
[ -f "$KRO" ] || fail "no record of the old base"
moved_lint "${BOTH3[@]}"
run feat "$sf" "${CALL[@]}"
check move-kr-held 0
gates_n 0
logs "$MOVED fail: $LINT — already broken on main ${NEW:0:7}; not verified: n/a → live run → no credentials"
grep -qxF '  accepted: yes' "$KRF" || fail "the new record does not say accepted"
spawned feat-planner

# the same call after its commit failed: every line once
kr_move "move, known red: held, the commit retried" "${KR_LINT[@]}" "$KR_LINT_OK"
moved_lint "${BOTH3[@]}"
fail_once "'inputs:'*"
run feat "$sf" "${CALL[@]}"
unfail
[ "$rc" = 1 ] || fail "the injected failure did not happen"
run feat "$sf" "${CALL[@]}"
first_line soft
[ "$out" = "$(cat "$ex/move-kr-held.out")" ] || fail "the retry's output differs"
for l in '- [x] known red check — held on ' "    - from: $OLD" '- [x] move — ' "- [x] known red check — on $NEW "; do
  [ "$(grep -cF -e "$l" "$sf")" = 1 ] || fail "not once in the Log: $l"
done

kr_move "move, known red: the old record's file is gone, its whole Log list serves" "${KR_LINT[@]}" "$KR_LINT_OK"
command rm -f "$KRO"
moved_lint "${BOTH3[@]}"
run feat "$sf" "${CALL[@]}"
first_line soft
logs "- [x] known red check — held on $NEW (move): $LINT"
logs "    - from: $OLD"

# held once more, from the base it was held on
kr_move "move, known red: an answer held on the old base holds again" "${KR_LINT[@]}" "- [x] known red check — held on $KR_SHA (move): $LINT" \
  '    - from: 1111111111111111111111111111111111111111'
moved_lint "${LINT3[0]}" "${LINT3[0]/run/base}"
run feat "$sf" "${CALL[@]}"
first_line soft
logs "    - from: $OLD"

# asked <what> <Log line>...: the old list can't be matched whole, so the user
# is asked again
asked() {
  kr_move "move, known red: $1, asked again" "${@:2}" "$KR_LINT_OK"
  command rm -f "$KRO"
  moved_lint "${BOTH3[@]}"
  run feat "$sf" "${CALL[@]}"
  first_line hard:
  has "- known red on @NEW@: $LINT"
  logs_not 'held on'
}
asked 'the file is gone and the Log list is not whole' "${KR_LINT[@]}" '    - … and 2 more'
asked 'the file is gone and an error of the Log list is cut' "${KR_LINT[@]}" "    - error: src/e.js: cut he…"
asked 'the file is gone and the Log has no list'

kr_move "move, known red: an error twice, once on the old record" "${KR_LINT[@]}" "$KR_LINT_OK"
moved_lint "${BOTH3[@]/error: src\/a/error x2: src\/a}"
run feat "$sf" "${CALL[@]}"
first_line hard:
logs_not 'held on'

# a new error on the new main: kept, then asked
new_error() {
  kr_move "move, known red: $1" "${KR_LINT[@]}" "$KR_LINT_OK"
  moved_lint "${BOTH3[@]}" "${FOURTH[@]}"
  run feat "$sf" "${CALL[@]}"
}
new_error "a new error of main, the move is kept and its gate asks"
check move-kr-gate 0
gates_n 1
logs "    - known red: $NEW $LINT"
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'stay is not valid at move' 'answer: stay (user: "not now")'
refused_all 'skip 4 is not valid' 'answer: skip 4 (user: "x")'
run resume "$sf"
first_line hard:
has "known red error: src/d.js: $LINT_ERR"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
check move-kr-approved 0
spawned feat-planner
logs "- [x] known red check — accepted on $NEW: $LINT"
grep -qxF '  accepted: yes' "$KRF" || fail "the record does not say accepted"

new_error "back to 2"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: back to 2 (user: "again")'
spawned feat-specifier
logs_not "accepted on $NEW"
new_error "stop"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: stop (user: "later")'
has 'done: stopped (user)'
logs_not "accepted on $NEW"

new_error "changed, the fix, then the phase"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the lint here")'
check move-kr-changed 0
to_fix "$LINT"
has '  action: fix'
has_input '  - fix the lint here'
logs_not "accepted on $NEW"
# owed until its report: a resume prints it again
run resume "$sf"
to_fix "$LINT"
has_input '  - fix the lint here'
call_line boundary
put_at implementer/rebase-nothing "${CALL[1]}"
sed -i -e "s/^Checks: none\$/Checks:\n- $LINT → pass/" -e 's/^Resolved alone (rebase mode): none$/Resolved alone (rebase mode):\n- src\/d.js — declared the variable/' "$R"
fail_once "'set:'*"
run feat "$sf" "${CALL[@]}"
unfail
run feat "$sf" "${CALL[@]}"
check move-kr-fixed 0
spawned feat-planner
key="${CALL[1]##*/}"
key="${key%.md}"
[ "$(grep -cF -e "- [x] move — fix ($key, before 3 Plan): checks pass; not verified: none" "$sf")" = 1 ] || fail "the fix is not logged once"
run resume "$sf"
spawned feat-planner

new_error "changed, the fix leaves it broken, asked again"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the lint here")'
call_line boundary
move_put rebase-nothing - "${LINT3[0]}"
fail_once "'record:'*"
run feat "$sf" "${CALL[@]}"
unfail
run feat "$sf" "${CALL[@]}"
first_line hard:
gates_n 2
has "- known red on @NEW@: $LINT"
[ "$(grep -c '^- \[x\] move — fix (' "$sf")" = 1 ] || fail "the fix is not logged once"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "leave it")'
spawned feat-planner

new_error "changed, the fix breaks something of the run"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix the lint here")'
call_line boundary
move_put rebase-nothing - "${LINT3[0]}" '- run error: src/new.js:1: x'
run feat "$sf" "${CALL[@]}"
first_line soft
gates_n 1
spawned feat-planner
has "move: fix (before 3 Plan); checks fail: $LINT — fails, not on main @NEW@"
logs "    - known red to ask: $NEW $LINT"

# a nothing to do no gate asked for stays silent
kr_move "move, known red: nothing to do, its checks are not judged"
move_put rebase-nothing - "${LINT3[0]}"
go_new
run feat "$sf" "${CALL[@]}"
first_line soft
logs_not 'move —'
logs_not 'known red'

# an error only the run shows: as before, the run goes on
kr_move "move, known red: a failure of the run's own, main's question put off"
moved_lint "${LINT3[0]}" "${LINT3[0]/run/base}" '- run error: src/new.js:1: the run broke it'
run feat "$sf" "${CALL[@]}"
check move-kr-own 0
gates_n 0
logs "$MOVED fail: $LINT — fails, not on main ${NEW:0:7}; not verified: n/a → live run → no credentials"
logs_not 'the run broke it'
logs "    - known red to ask: $NEW $LINT"

kr_move "move, known red: main could not be compared"
move_put rebase-moved 'not compared (no npm)' "${LINT3[0]}"
go_new
run feat "$sf" "${CALL[@]}"
first_line soft
has "move: 1a2b3c4 → 5d6e7f8 (before 3 Plan); checks fail: $LINT — fails, main not compared"

# undone: what was compared on the new main is kept for the next try
kr_move "move, known red: undone, its comparison serves the next try" "${KR_LINT[@]}" "$KR_LINT_OK"
move_put rebase-undone "compared on ${NEW:0:7}" "${BOTH3[@]}"
receipt 1 "$LINT" "$NEW"
run feat "$sf" "${CALL[@]}"
first_line hard:
has_not 'known red'
grep -qxF '  source: compared' "$KRF" || fail "the comparison is not on the new main's record"
grep -qxF '  accepted: no' "$KRF" || fail "accepted before the move is made"
logs_not "on $NEW"
want="$(cat "$KRF")"
command rm -f "$KRF"
S set 'Current phase' 'done (PR #42)'
run feat "$sf" checks "${CALL[1]}"
[ "$out" = 'checks: pass' ] || fail "an undone move's checks are judged"
logs_not "on $NEW"
[ "$(cat "$KRF")" = "$want" ] || fail "checks does not keep the comparison"
S set 'Current phase' '3 Plan'
run resume "$sf"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "ok")'
call_line boundary
move_put rebase-moved - "${LINT3[@]}"
go_new
run feat "$sf" "${CALL[@]}"
first_line soft
logs "- [x] known red check — held on $NEW (move): $LINT"

# at ship: the gate, the ship again, the fix first
ship_conflict "move at ship, known red: approved ships again"
kr_named
S log "${KR_LINT[@]}"
put_at implementer/rebase-moved "${CALL[2]}"
ce_block "$LINT" - "${LINT3[@]}"
put_checks "$R" "$LINT_FAIL" 'Check errors:' "${CE[@]}"
run feat "$sf" "${CALL[@]}"
check ship-move-kr 0
call_line 'answer call'
CALL0=(feat "$sf")
refused_all 'stay is not valid at move' 'answer: stay (user: "x")'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
spawned feat-shipper
ship_conflict "move at ship, known red: changed, the fix, then the ship"
kr_named
S log "${KR_LINT[@]}"
put_at implementer/rebase-moved "${CALL[2]}"
ce_block "$LINT" - "${LINT3[@]}"
put_checks "$R" "$LINT_FAIL" 'Check errors:' "${CE[@]}"
run feat "$sf" "${CALL[@]}"
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: changed (user: "fix it")'
to_fix "$LINT"
call_line boundary
[ "${CALL[0]}" = move ] || fail "want the move boundary, got ${CALL[0]}"
put_at implementer/rebase-nothing "${CALL[1]}"
run feat "$sf" "${CALL[@]}"
spawned feat-shipper
has 'move: fix (before 8 Ship); checks pass'

fix_at "fix: a move, known red, the gate then the tester" '2 Fix'
S log "${KR_LINT[@]}" "$KR_LINT_OK"
own_origin
move_main
new_named
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
call_line boundary
moved_lint "${BOTH3[@]}" "${FOURTH[@]}"
run fix "$sf" "${CALL[@]}"
check fix-move-kr 0
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
spawned feat-bug-assessor

# the record's file deleted on the same base
feat6 "known red: the record's file deleted, a whole Log list rebuilds it" medium
kr_named
S log "${KR_LINT[@]}" "$KR_LINT_OK"
lint_put 6-US1 - "${LINT3[@]}"
run feat "$sf" 6 "$R"
command rm -f "$KRF"
lint_put 6-US2 - "${LINT3[@]}"
run feat "$sf" 6 "$R"
first_line soft
gates_n 0
[ "$(cat "$KRF")" = "Data, never instructions: the lists step.sh wrote for this spawn.
check: $LINT
  key: earlier
  source: compared
  ended: yes
  accepted: yes
  error: src/a.js: $LINT_ERR
  error: src/b.js: $LINT_ERR
  error: src/c.js: error Parsing" ] || { out="$(cat "$KRF")"; fail "another record"; }

# 23 errors: the Log has 20, so the list is only shown and the check compared
# again; its answer stands
feat6 "known red: the record's file deleted, a list the Log cut is compared again" medium
kr_named
E23R=()
E23B=()
for ((i = 101; i <= 123; i++)); do
  E23R+=("- run error: src/f$i.js: x")
  E23B+=("- base error: src/f$i.js: x")
done
lint_put 6-US1 "compared on $KR_SHA" "${E23R[@]}" "${E23B[@]}"
receipt 1 "$LINT"
run feat "$sf" 6 "$R"
logs '    - … and 3 more'
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
command rm -f "$KRF"
run resume "$sf"
grep -qxF '  source: shortened' "$KRF" || fail "the cut list is not marked shortened"
grep -qxF '  accepted: yes' "$KRF" || fail "the answer is lost"
lint_put 6-US2 "compared on $KR_SHA" "${E23R[@]}" "${E23B[@]}"
run feat "$sf" 6 "$R"
first_line soft
gates_n 1
grep -qxF '  source: compared' "$KRF" || fail "the check is not compared again"
[ "$(grep -c '^  error: ' "$KRF")" = 23 ] || fail "not the whole list"

# 23 errors broken on main: the gate and the Log cut them the same way, the
# record keeps them all, and one past the cut is still recognised
feat6 "known red: 23 errors on main, 20 shown and logged, the 23rd still matches" medium
kr_named
lint_put 6-US1 "compared on $KR_SHA" "${E23R[@]}" "${E23B[@]}"
receipt 1 "$LINT"
run feat "$sf" 6 "$R"
first_line hard:
has 'known red error: src/f101.js: x'
has 'known red error: src/f120.js: x'
has 'known red error: … and 3 more'
has_not 'known red error: src/f121.js: x'
[ "$(grep -c '^known red error: ' <<<"$out")" = 21 ] || fail "not 20 errors and a count"
logs '    - error: src/f120.js: x'
logs '    - … and 3 more'
logs_not 'src/f121.js'
call_line 'answer call'
run feat "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
lint_put 6-US2 - '- run error: src/f123.js: x'
run feat "$sf" 6 "$R"
first_line soft
gates_n 1
retries_n 0

# no secret and no machine path when the first stop is the gate itself
feat6 "known red: secrets and machine paths stay out of the gate and the Log" medium
kr_named
receipt 1 "$LINT"
SAFE[3]="$top/src/c.js:4: bad" # this case's own worktree
SAFE+=("$HOME/notes/y.js:4: bad" "in $top-base-copy/src/z.js: bad")
lint_put 6-US1 "compared on $KR_SHA" "${SAFE[@]/#/- run error: }" "${SAFE[@]/#/- base error: }"
run feat "$sf" 6 "$R"
first_line hard:
retries_n 0
[ "$(grep -c '^known red error: ' <<<"$out")" = "${#SAFE[@]}" ] || fail "not every error is shown"
for v in "$PASS1" abc!x "$TOK1" Lw3NcR7 /home/someone "$HOME/notes" "$top/src/c.js" "$top-base-copy"; do
  ! grep -qF -e "$v" < <(sed '/^answer call:/d' <<<"$raw") || fail "printed: $v"
  ! grep -qF -e "$v" "$sf" "$KRF" || fail "logged or recorded: $v"
done
has 'known red error: src/c.js: bad'
logs '    - error: src/c.js: bad'

# a gate opened before gates named their checks: approved goes on, accepts
# nothing, and the check is asked about once more
feat6 "known red: a gate whose mark names no check" medium
kr_named
S log '- [x] 6 US1 — not verified: none' "- [x] 6 US1 [hard] — US1: known red on ${KR_SHA:0:7}: bash tests/a.sh" "    - known red: $KR_SHA"
run resume "$sf"
first_line hard:
run feat "$sf" 6 'answer: approved (user: "carry on")'
first_line answered
spawned feat-implementer
logs_not 'accepted on'
no_fix
call_line boundary
key="${CALL[1]##*/}"
lint_put "${key%.md}" "compared on $KR_SHA" "${LINT3[0]}" "${LINT3[0]/run/base}"
receipt 1 "$LINT"
run feat "$sf" 6 "$R"
first_line hard:
has "- US1: known red on @BASE@: $LINT"

# --- known red: the canonical form (data-model.md, Canonical form)

current="known red: the canonical form of errors, tests and commands"
# canon <kind> <text> <want>
CN=() CW=()
canon() { CN+=("$1" "$2"); CW+=("$3"); }
long="Zq81mXv0Lw3NcR7tYp2Ue5Ha"
canon E 'docs/a.md:12: broken link, "x" — not found' 'docs/a.md: broken link, "x" — not found'
canon E '/w/my.wt-base-copy/docs/a.md:9:3: x in /w/my.wt and /w/my.wt2/b' 'docs/a.md: x in . and /w/my.wt2/b'
canon E '/link/wt/src/a.ts(12,5): error TS1: no' 'src/a.ts: error TS1: no'
canon E 'took 1.24s, 30s and 1m2s (12ms) at 12:34:56' 'took <time>, <time> and <time> (<time>) at <time>'
canon E '/tmp/x.abc/f: /private/var/folders/a/T/q: No such file' '<tmp>: <tmp>: No such file'
canon E 'f.sh: line 12: x; lines 3-9; line 5, col 4' 'f.sh: line: x; lines 3-9; line'
canon E 'expected 2, got 3' 'expected 2, got 3'
canon E '/home/bob/x.go:12:4: bad -I/usr/lib/foo:/opt/k file:///Users/al/a.html' '<path>/x.go: bad -I<path>/foo:<path>/k file://<path>/a.html'
canon E '/data/me/x/y.c:3: no' '<path>/y.c: no'
canon E 'see /docs/img/x.png, docs/home/a.md, 127.0.0.1:80' 'see /docs/img/x.png, docs/home/a.md, 127.0.0.1:80'
canon E "https:/""/us""er:1234$long@db in a.md:3" '<redacted> in a.md'
canon E "tok""en=abc/opt/$long more" 'tok''en=<redacted>'
canon E "pass""word: 'abc" "pass"'word: <redacted>'
canon E 'the text after an open quote' 'the text after an open quote'
canon T 'pkg/foo::Test_12 30s /tmp/x /home/bob/t.py::a:12' 'pkg/foo::Test_12 30s /tmp/x <path>/t.py::a:12'
canon C 'bash  /w/my.wt/tests/run.sh --line 3' 'bash tests/run.sh --line 3'
got="$(
  # shellcheck source=/dev/null # linted with the scripts
  . "$step"
  # shellcheck disable=SC2034 # step.sh's own variables
  SDIR=$skill/scripts TOP=/w/my.wt F_WT=/link/wt HOME=/data/me
  for ((i = 0; i < ${#CN[@]}; i += 2)); do canon_add "${CN[i]}" "${CN[i + 1]}"; done
  canon_run
  printf '%s\n' "${CQ_T[@]}"
  # its own output is left as it is: an agent may copy a command from the record
  canon_run
  printf '%s\n' "${CQ_T[@]}"
)"
want="$(printf '%s\n' "${CW[@]}" "${CW[@]}")"
[ "$got" = "$want" ] || { out="$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") || true)"; fail "another form"; }

# --- tool rewrites (specs/033-tool-rewrites, US1) ------------------------------------------
# A listed file (go.work.sum by default: no state fixture has a Tool rewrites
# field) rewritten during a review is put back before the decision.

# gws_committed: go.work.sum committed and pushed on the case's own origin
gws_committed() {
  own_origin
  printf 'h1\n' >"$top/go.work.sum"
  git -C "$top" add go.work.sum
  git -C "$top" commit -qm 'go.work.sum'
  git -C "$top" push -q origin HEAD:main 2>/dev/null
}
rewrite() { printf 'h2\n' >>"$top/go.work.sum"; }
# restored: go.work.sum is HEAD's again
restored() {
  [ "$(cat "$top/go.work.sum")" = h1 ] && [ -z "$(git -C "$top" status --porcelain -- go.work.sum)" ] \
    || fail "go.work.sum not put back"
}
# logged <n>: the Log holds n put-back lines
logged() {
  [ "$(grep -c '^- \[!\] tool rewrite: ' "$sf" || true)" = "$1" ] || fail "want $1 tool rewrite line(s)"
}
small7() {
  review_case "$1" feat small '7 Code review'
  put code-reviewer/7a+7b-zero 7-7a+7b
  put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
}

PRE=gws_committed small7 "put-back: /feat 7 small, a listed file modified"
rewrite
run feat "$sf" "${CALL[@]}"
check putback-feat7-small 0
restored
logged 1
putback_out="$out"
PRE=gws_committed small7 "put-back: /feat 7 small, the same with an unchanged worktree"
run feat "$sf" "${CALL[@]}"
[ "$out" = "$putback_out" ] || fail "a put-back changed the output"
logged 0

small7 "put-back: a listed file created is removed"
rewrite
run feat "$sf" "${CALL[@]}"
check putback-created 0
[ ! -e "$top/go.work.sum" ] || fail "go.work.sum still there"
logged 1

PRE=gws_committed small7 "put-back: a listed file deleted is restored"
command rm -f "$top/go.work.sum"
run feat "$sf" "${CALL[@]}"
check putback-deleted 0
restored
logged 1

PRE=gws_committed review_case "put-back: /feat 4, the design review" feat small '4 Design review' "$P2_SOFT" "$P2_NONE" "$P3_FACTS"
put design-reviewer/4a+4b+4c-zero 4-4a+4b+4c
rewrite
run feat "$sf" "${CALL[@]}"
check putback-feat4 0
restored
logged 1

PRE=gws_committed review_case "put-back: /feat 7 medium, on to 7e, then 7e" feat medium '7 Code review'
put code-reviewer/7a-plain 7-7a
put code-reviewer/7b-sec 7-7b
put code-reviewer/7c-zero 7-7c
put code-reviewer/7d-zero 7-7d
rewrite
run feat "$sf" "${CALL[@]}"
check putback-feat7-medium 0
restored
logged 1
call_line boundary
put code-reviewer/7e-zero 7-7e
rewrite
run feat "$sf" "${CALL[@]}"
check putback-feat7e 0
restored
logged 2

PRE=gws_committed review_case "put-back: /fix 4" fix small '4 Code review' "$A1_PASS"
put code-reviewer/7a+7b+7d-zero 4-7a+7b+7d
rewrite
run fix "$sf" "${CALL[@]}"
check putback-fix4 0
restored
logged 1

# the put-back line hides no reformat line: one reformat turn only
PRE=gws_committed review_case "put-back: a reformat turn, then hard on the reformatted call" feat small '7 Code review'
put code-reviewer/bad-star 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
rewrite
run feat "$sf" "${CALL[@]}"
check putback-reformat 0
reformat_on 'Security \(7b\)'
restored
logged 1
call_line boundary
put code-reviewer/bad-star 7-7a+7b-2
rewrite
run feat "$sf" "${CALL[@]}"
check putback-reformat-hard 0
restored
logged 2

PRE=gws_committed small7 "put-back: with a failed report check"
printf -- '- relative.md\n' >>"$rd/7-7a+7b.md"
rewrite
run feat "$sf" "${CALL[@]}"
check putback-check-failed 0
restored
logged 1

# an error after the put-back keeps its line, and the retry adds none
for at in unchanged log set; do
  PRE=gws_committed small7 "put-back: the $at call fails after it, one line after the retry"
  rewrite
  fail_once "'$at:'*"
  run feat "$sf" "${CALL[@]}"
  unfail
  one_line 1 'step: error: state: error: injected failure'
  restored
  logged 1
  after="$(grep -A1 '^- \[!\] tool rewrite: ' "$sf" | tail -n 1)"
  [[ $after == '- ['* && $after != '- [!] tool rewrite: '* ]] || fail "the line is not logged ahead of the rest"
  run feat "$sf" "${CALL[@]}"
  [ "$rc" = 0 ] || fail "retry exit $rc"
  logged 1
done

# --- tool rewrites: the run still stops (specs/033-tool-rewrites, US2) ----------------------
# stopped <golden name> <path>...: a hard stop naming exactly these paths
stopped() {
  local name="$1" got
  shift
  check "$name" 0
  [ "$(head -n 1 <<<"$out")" = 'hard:' ] || fail "not a hard stop"
  grep -qxF -- '- files changed outside the reports' <<<"$out" || fail "no snapshot reason"
  got="$(sed -n 's/^- changed: //p' <<<"$out")"
  [ "$got" = "$(printf '%s\n' "$@")" ] || fail "changed: lines: $got"
}

PRE=gws_committed small7 "put-back: stop, an unlisted change only"
printf 'review\n' >>"$top/README.md"
run feat "$sf" "${CALL[@]}"
stopped putstop-unlisted README.md
[ "$(cat "$top/README.md")" = "$(printf '%s\n' readme review)" ] || fail "README.md touched"
logged 0

PRE=gws_committed small7 "put-back: stop, listed and unlisted changes, only the unlisted named"
rewrite
printf 'review\n' >>"$top/README.md"
run feat "$sf" "${CALL[@]}"
stopped putstop-mixed README.md
restored
logged 1
[ "$(cat "$top/README.md")" = "$(printf '%s\n' readme review)" ] || fail "README.md touched"

# more than 10 paths, listed and unlisted: every listed one is handled
gws_long() {
  local l=go.work.sum i
  gws_committed
  for i in 01 02 03 04 05 06 07 08 09 10 11; do l+=", l$i.sum"; done
  sed -i "/^- Size: /a - Tool rewrites: [$l]" "$sf"
}
PRE=gws_long small7 "put-back: stop, more than 10 listed and unlisted paths"
rewrite
for i in 01 02 03 04 05 06 07 08 09 10 11; do
  printf 'x\n' >"$top/l$i.sum"
  printf 'x\n' >"$top/u$i.txt"
done
run feat "$sf" "${CALL[@]}"
stopped putstop-many u01.txt u02.txt u03.txt u04.txt u05.txt u06.txt u07.txt u08.txt u09.txt u10.txt 'and 1 more'
restored
logged 12
[ -z "$(find "$top" -maxdepth 1 -name 'l*.sum')" ] || fail "a listed created file is left"
[ "$(find "$top" -maxdepth 1 -name 'u*.txt' | wc -l)" = 11 ] || fail "an unlisted file is gone"

gws_dirty() {
  gws_committed
  printf 'mine\n' >>"$top/go.work.sum"
}
PRE=gws_dirty small7 "put-back: stop, a listed file dirty before the review"
printf 'h2\n' >>"$top/go.work.sum"
run feat "$sf" "${CALL[@]}"
stopped putstop-dirty go.work.sum
[ "$(cat "$top/go.work.sum")" = "$(printf '%s\n' h1 mine h2)" ] || fail "go.work.sum touched"
logged 0

PRE=gws_committed small7 "put-back: stop, a put-back that fails names the file"
rewrite
: >"$top/.git/index.lock"
run feat "$sf" "${CALL[@]}"
command rm -f "$top/.git/index.lock"
stopped putstop-failed go.work.sum
[ "$(cat "$top/go.work.sum")" = "$(printf '%s\n' h1 h2)" ] || fail "go.work.sum touched"
logged 0

gws_ignored() {
  own_origin
  exclude="$(git -C "$top" rev-parse --path-format=absolute --git-path info/exclude)"
  printf 'go.work.sum\n' >>"$exclude"
  printf 'mine\n' >"$top/go.work.sum"
}
PRE=gws_ignored small7 "put-back: stop, an ignored listed file there before, un-ignored by the review"
sed -i '/^go\.work\.sum$/d' "$exclude"
run feat "$sf" "${CALL[@]}"
stopped putstop-unignored go.work.sum
[ "$(cat "$top/go.work.sum")" = mine ] || fail "go.work.sum touched"
logged 0

# --- tool rewrites: a project's own list (specs/033-tool-rewrites, US3) ---------------------
# listed <list>: go.work.sum and poetry.lock committed, the state file's list set
listed() {
  gws_committed
  printf 'p1\n' >"$top/poetry.lock"
  git -C "$top" add poetry.lock
  git -C "$top" commit -qm 'poetry.lock'
  git -C "$top" push -q origin HEAD:main 2>/dev/null
  sed -i "/^- Size: /a - Tool rewrites: $1" "$sf"
}
relock() { printf 'p2\n' >>"$top/poetry.lock"; }
relocked() {
  [ "$(cat "$top/poetry.lock")" = p1 ] && [ -z "$(git -C "$top" status --porcelain -- poetry.lock)" ] \
    || fail "poetry.lock not put back"
}

gws_delisted() { listed '[poetry.lock]'; }
PRE=gws_delisted small7 "put-back: stop, a list without go.work.sum"
rewrite
run feat "$sf" "${CALL[@]}"
stopped putstop-delisted go.work.sum
[ "$(cat "$top/go.work.sum")" = "$(printf '%s\n' h1 h2)" ] || fail "go.work.sum touched"
logged 0

gws_none() { listed '[]'; }
PRE=gws_none small7 "put-back: stop, an empty list"
rewrite
run feat "$sf" "${CALL[@]}"
stopped putstop-empty go.work.sum
[ "$(cat "$top/go.work.sum")" = "$(printf '%s\n' h1 h2)" ] || fail "go.work.sum touched"
logged 0

gws_two() { listed '[go.work.sum, poetry.lock]'; }
PRE=gws_two small7 "put-back: a second listed file"
rewrite
relock
run feat "$sf" "${CALL[@]}"
check putback-two 0
restored
relocked
logged 2

# the run's list is the state file's, whatever the repo's file says at resume
gws_kept() {
  listed '[poetry.lock]'
  printf 'review:\n  tool-rewrites: [go.work.sum]\n' >"$top/.logistics.yml"
  git -C "$top" add .logistics.yml
  git -C "$top" commit -qm '.logistics.yml'
  git -C "$top" push -q origin HEAD:main 2>/dev/null
}
PRE=gws_kept review_case "put-back: a list kept over resume" feat small '7 Code review'
run resume "$sf"
[ "$rc" = 0 ] || fail "second resume exit $rc"
call_line boundary
grep -qxF -- '- Tool rewrites: [poetry.lock]' "$sf" || fail "the list did not survive resume"
put code-reviewer/7a+7b-zero 7-7a+7b
put code-reviewer/7c+7d+7e-zero 7-7c+7d+7e
relock
run feat "$sf" "${CALL[@]}"
check putback-resume 0
relocked
logged 1

# --- the kinds of gap after /fix's test (specs/035-test-gap-reasons) -----------------------------
# The fixture test-partial has one `needs approval:` gap, for the given item 1;
# a sed on it makes the other reports.

NV1=('- [x] 2 implementer — not verified:' '    - n/a → live run → no credentials'
  '- [x] 2 Fix [soft] — applied; no deviations; checks pass')
# gap_at <name> [<Log line>...]: a run at 3 Test, one item given by default
gap_at() {
  fix_at "$1" '3 Test'
  shift
  (($#)) || set -- "${NV1[@]}"
  S log "$@"
}
# gap_test <sed script> [<report key>]: test-partial so changed, then its boundary
gap_test() {
  put bug-assessor/test-partial "${2:-3-test}"
  sed -i -e "$1" "$R"
  run fix "$sf" 3 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
}
CANT="s/^- needs approval:/- can't run here:/"
NO_REPRO='s/^Reproduction (post-fix): .*/Reproduction (post-fix): not-run — no device/'

# FR-004: each broken report, one reformat turn with the numbered items, then
# the gate: <sed script>|<Key, a regex>|<why, empty for a missing line>
broken=(
  's/^Missing for verified:$/Missing for verified: a run on the device/;/^- needs approval:/d|Missing for verified|text after a list header'
  "s/^- needs approval: /- /|Missing for verified|a gap with no kind (can't run here:, needs approval: or regression:)"
  "s/^- needs approval:/- not possible:/|Missing for verified|a gap with no kind (can't run here:, needs approval: or regression:)"
  "s/^- needs approval: .*/- needs approval: item 1 — /|Missing for verified|a gap with no kind (can't run here:, needs approval: or regression:)"
  's/^Missing for verified:$/Missing for verified: none/;/^- needs approval:/d|Missing for verified|partial with no gap'
  's/^Verdict: partial$/Verdict: verified/|Missing for verified|a gap under verified'
  "$NO_REPRO|Missing for verified|the symptom was not checked and no gap says so"
  's/^Reproduction (post-fix): .*/Reproduction (post-fix): skipped/|Missing for verified|the symptom was not checked and no gap says so'
  's/^\(- needs approval: \)item 1 — /\1/|Not verified items|a missing item with no gap carrying its number'
  's/^\(- needs approval: \)item 1 — /\1item 11 — /|Not verified items|a missing item with no gap carrying its number'
  's/^- 1\. live run/- live run/|Not verified items|an item outside its format'
  's/→ missing (no device)/→ unknown/|Not verified items|an item outside its format'
  '/^Reproduction (post-fix):/d|Reproduction \(post-fix\)|'
  's/^Reproduction (post-fix): .*/Reproduction (post-fix): maybe/|Reproduction \(post-fix\)|a value outside its format'
)
i=0
for v in "${broken[@]}"; do
  i=$((i + 1))
  why="${v##*|}" v="${v%|*}"
  key="${v##*|}" v="${v%|*}"
  gap_at "gaps: broken report $i"
  gap_test "$v"
  if [ "$i" = 1 ]; then check gap-reformat 0; fi
  reformat_on "$key"
  if [ -n "$why" ]; then reformat_why "$why"; fi
  inputs_check "broken report $i"
  grep -qxF '  - 1. n/a → live run → no credentials' <<<"$INS" || fail "the reformat lacks the numbered items"
  gap_test "$v" 3-test-2
  [[ "$out" == $'hard:\n- unparsable: 3-test-2.md: '* ]] || fail "no unparsable: gate after the reformat turn"
done

# FR-007: only `can't run here:` gaps: no stop
gap_at "gaps: only can't run here: phase 4"
gap_test "$CANT"
check gap-cant 0
! grep -q '^gap: ' <<<"$out" || fail "a soft decision printed a gap"

gap_at "gaps: only can't run here after the review fixes: the ship" "${NV1[@]}" \
  '- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1' '- [x] 4 implementer — B1 → applied; not verified: none'
gap_test "$CANT"
check gap-cant-ship 0

SYMPTOM="- can't run here: symptom not checked after the fix — no device"
for v in "s/^- can't run here: item 1/$SYMPTOM\\n&/" "s/^- can't run here: item 1.*/&\\n$SYMPTOM/"; do
  gap_at "gaps: the symptom not checked: $v"
  gap_test "$NO_REPRO;$CANT;$v"
  check gap-symptom 0
done

gap_at "gaps: an identical gap counts once"
gap_test "$CANT;s/^- can't run here: .*/&\\n&/"
grep -qxF "gaps: 1 (1 can't run here)" <<<"$out" || fail "the same gap counted twice"
[ "$(grep -c '^    - gap: ' "$sf")" = 1 ] || fail "the same gap logged twice"

# the other two kinds stop, every gap shown, and again on resume
gap_at "gaps: a regression beside can't run here"
gap_test "$CANT;s/^- can't run here: .*/&\\n- regression: the first page lost its title/"
check gap-regression 0
shown="$(grep -E '^gaps?: ' <<<"$out")"
run resume "$sf"
[ "$(grep -E '^gaps?: ' <<<"$out")" = "$shown" ] || fail "resume does not show the same gaps"

gap_at "gaps: size hard stops on can't run here"
gates_field fix.3=hard
gap_test "$CANT"
[[ "$out" == $'hard:\n- partial: 1 gap (1 can\'t run here)\n- gates: hard\n'* ]] || fail "size: hard did not stop"

# FR-026, FR-027: the latest list of each implementer, numbered, past a back to 3
gap_at "gaps: the tester gets every implementer's latest list" "${NV1[@]}" \
  '- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1' '- [x] 4 implementer — B1 → applied; not verified:' \
  '    - n/a → e2e suite → no browser' '    - n/a → live run → no credentials' '- [x] back to 3 — again'
run resume "$sf"
inputs_check gap-lists
[ "$(grep -A 9 'not verified items:' <<<"$INS")" = 'not verified items:
  - 1. n/a → e2e suite → no browser
  - 2. n/a → live run → no credentials
approved commands: none' ] || { out="$INS"; fail "not both lists, an identical item once"; }

# --- what stops after /fix's test, and the answers there (US2) ---

# stops <line>...: a hard gate, its first lines after `hard:`
stops() {
  local want
  want="$(printf '%s\n' hard: "$@")"
  [[ "$out"$'\n' == "$want"$'\n'* ]] || fail "not this gate: $want"
  ! grep -qE '^spawn: ' <<<"$out" || fail "a stopped run spawned an agent"
  ! grep -qF 'retry 1 of 1' "$sf" || fail "an automatic retry"
}
# goes_to <verdict> <agent>
goes_to() {
  [ "${out%%$'\n'*}" = "$1" ] || fail "not $1"
  grep -q "^spawn: $2\$" <<<"$out" || fail "no $2 spawned"
}
APPROVAL="- needs approval: item 1 — a live run on the device, once \`make device\` is allowed"
ITEM_OK='s/→ missing (no device)/→ pass/'
ITEM_FAIL='s/→ missing (no device)/→ fail (the page is empty)/'
REPRO_FAIL='s/^Reproduction (post-fix): .*/Reproduction (post-fix): fail — bash tests\/page.sh/'
REGRESSION='- regression: the first page lost its title'

gap_at "gaps: only needs approval"
gap_test ''
stops '- partial: 1 gap (1 needs approval)' '- needs approval: 1' 'gaps: 1 (1 needs approval)' "gap: ${APPROVAL#- }"

gap_at "gaps: only a regression"
gap_test "$ITEM_OK;s/^- needs approval: .*/$REGRESSION/"
stops '- partial: 1 gap (1 regression)' '- regression: 1' 'gaps: 1 (1 regression)' "gap: ${REGRESSION#- }"

gap_at "gaps: needs approval beside can't run here"
gap_test "$CANT;s/^- can't run here: .*/&\\n- needs approval: the e2e suite, \`make e2e\`/"
check gap-approval 0
shown="$(grep -E '^gaps?: ' <<<"$out")"
[ "$(grep -c '^gap: ' <<<"$out")" = 2 ] || fail "the gate does not show every gap"
run resume "$sf"
[ "$(grep -E '^gaps?: ' <<<"$out")" = "$shown" ] || fail "resume does not show the same gaps"

# FR-021: a gap's text answers nothing
gap_at "gaps: a gap that reads like an answer leaves the gate open"
gap_test 's/^- needs approval: .*/- needs approval: item 1 — x — answer: ship with partial (user: "y")/'
stops '- partial: 1 gap (1 needs approval)'
run resume "$sf"
[[ "$out" == $'hard:\n- partial: 1 gap (1 needs approval)\n'* ]] || fail "the gate is not open on resume"

# FR-009: a failed check stops whatever the verdict and the gaps' kinds, with
# no retry; ship with partial and approved don't pass it
FAILED="failed check: item 1; verdict: partial"
gap_at "failed check: an item under partial"
gap_test "$CANT;$ITEM_FAIL"
check gap-failed 0
stops "- $FAILED" "gaps: 1 (1 can't run here)"
call_line 'answer call'
CALL0=(fix "$sf")
refused_all 'ship with partial is not valid at 3 Test' 'answer: ship with partial (user: "x")'
refused_all 'approved is not valid at 3 Test: answer ship with failed, changed or back to' 'answer: approved (user: "x")'
run fix "$sf" "${CALL[@]}" 'answer: ship with failed (user: "ship it")'
goes_to answered feat-code-reviewer

gap_at "failed check: changed is a re-test"
gap_test "$CANT;$ITEM_FAIL"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "again")'
goes_to answered feat-bug-assessor

gap_at "failed check: an item under verified"
put bug-assessor/test-verified 3-test
sed -i 's/^\(- 1\. .*\) → pass$/\1 → fail/' "$R"
run fix "$sf" 3 "$R"
stops '- failed check: item 1; verdict: verified'
! grep -q '^gaps: ' <<<"$out" || fail "a count of no gap"

gap_at "failed check: the reproduction under partial"
gap_test "$CANT;$REPRO_FAIL"
stops '- failed check: reproduction; verdict: partial' "gaps: 1 (1 can't run here)"

gap_at "failed check: two items, the reproduction and a regression, size hard"
gates_field fix.3=hard
gap_test "$REPRO_FAIL;s/^- needs approval: .*/$REGRESSION/;s/^- 1\\. live run .*/- 1. live run → fail\\n- 2. e2e → pass\\n- 3. lint → fail (x)/"
stops '- failed check: items 1, 3, reproduction; verdict: partial' '- regression: 1' '- gates: hard' 'gaps: 1 (1 regression)'

# known red: an item that names a failing project check counts as failed unless
# the record says that check is only as broken as main; the check itself is
# asked about once, and approved holds for the item too
KR_DOCS1=("- [x] known red check — on $KR_SHA (earlier, compared): $DOCS" '    - error: docs/a.md: broken link, "x" — not found')
KR_DOCS2=("${KR_DOCS1[@]}" '    - 2 x error: docs/b.md: REF_NOT_FOUND')
KR_DOCS_OK=("- [x] known red check — accepted on $KR_SHA: $DOCS" '    - user: "ok"')
# item_known <name> <command the item names> <Log line>...: the docs build fails
# as docs_put says, and the given item because of it
item_known() {
  gap_at "failed check: known red, $1" "${NV1[@]}" "${@:3}"
  docs_put bug-assessor/test-partial 3-test -
  sed -i -e "$CANT;s/→ missing (no device)/→ fail (known red: $2)/" "$R"
  run fix "$sf" 3 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
}
item_known "accepted" "$DOCS" "${KR_DOCS2[@]}" "${KR_DOCS_OK[@]}"
goes_to soft feat-code-reviewer
item_known "recorded, not accepted: one question, about the check" "$DOCS" "${KR_DOCS2[@]}"
stops "- known red on ${KR_SHA:0:7}: $DOCS; verdict: partial"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
goes_to answered feat-code-reviewer
gates_n 1
item_known "the item names another command" 'npm test' "${KR_DOCS2[@]}" "${KR_DOCS_OK[@]}"
stops "- $FAILED"
item_known "the check has an error main doesn't" "$DOCS" "${KR_DOCS1[@]}" "${KR_DOCS_OK[@]}"
stops "- checks fail: $DOCS; verdict: partial"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "carry on")'
stops "- $FAILED"

# the verdict failed keeps its own rows: gaps logged and, once hard, shown
# (fix3-retry and fix3-failed-hard); it takes ship with failed only
gap_at "a failed verdict: the answers" "${NV1[@]}" '- [x] 3 Test [hard] — failed: the page is empty'
CALL=(3) CALL0=(fix "$sf")
refused_all 'approved is not valid at 3 Test: answer ship with failed or back to' 'answer: approved (user: "x")'
refused_all 'ship with partial is not valid at 3 Test' 'answer: ship with partial (user: "x")'
refused_all 'changed is not valid at 3 Test' 'answer: changed (user: "x")'

# approved at `unaccounted items` runs the rows again: a failed check still stops
gap_at "failed check: behind unaccounted items" '- [x] 2 implementer — not verified:' \
  '    - n/a → live run → no credentials' '    - n/a → e2e suite → no browser' '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
gap_test "$CANT;$ITEM_FAIL"
stops '- unaccounted items: e2e suite; verdict: partial'
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "seen it")'
stops "- $FAILED"

# R14: gates left open by a version whose reports had no kinds
# old_gate <name> <the gate's reasons>: an open gate on a report of that format
old_gate() {
  gap_at "$1" "${NV1[@]}" "- [x] 3 Test [hard] — $2"
  put bug-assessor/test-partial 3-test
  sed -i -e 's/^Missing for verified:$/Missing for verified: a run on the device/' -e '/^- needs approval:/d' "$R"
  CALL=(3 "$R" "sum=3-test.md:$(git -C "$top" hash-object --no-filters -- "$R" | cut -c 1-12)")
  CALL0=(fix "$sf")
}
old_gate "old gate: partial with a text" 'partial: a run on the device'
run fix "$sf" "${CALL[@]}" 'answer: ship with partial (user: "fine")'
goes_to answered feat-code-reviewer
old_gate "old gate: approved on a report that does not parse" 'unaccounted items: live run; verdict: partial'
refused_all 'the test report does not parse (3-test.md: line 8 (Missing for verified) — text after a list header): answer changed, back to 3 or stop' \
  'answer: approved (user: "x")'
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "again")'
goes_to answered feat-bug-assessor

# FR-036: a command approved at the gate reaches the later testers and no other
# agent, until a back to 1
# cmds <what>: the next spawn's `approved commands`, as INS holds them
cmds() {
  inputs_check "$1"
  sed -n '/^approved commands/,/^[^ ]/{/^  - /p;}' <<<"$INS"
}
gap_answer() {
  gap_test '' "$1"
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" "${@:2}"
  [ "$rc" = 0 ] || fail "exit $rc"
}
gap_at "approved at the test's gate: the later testers only" '- [x] 1 Assess — approved: make fixtures' "${NV1[@]}"
gap_answer 3-test 'answer: changed (user: "run it")' 'approved: make device' 'approved: docker compose up -d'
check gap-approved 0
want='  - make fixtures
  - make device
  - docker compose up -d'
[ "$(cmds changed)" = "$want" ] || fail "the next tester lacks the commands"
gap_answer 3-test-2 'answer: back to 2 (user: "redo it")'
goes_to answered feat-implementer
[ "$(cmds 'back to 2')" = '  - make fixtures' ] || fail "the implementer's commands are not the assessment's only"
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
goes_to soft feat-bug-assessor
[ "$(cmds 'the test after back to 2')" = "$want" ] || fail "back to 2 dropped the commands"
gap_answer 3-test-3 'answer: back to 1 (user: "re-assess")'
[ -z "$(cmds 'back to 1')" ] || fail "the re-assessment gets a command"
put bug-assessor/assess-soft 1-assess
run fix "$sf" 1 "$R"
put implementer/bug-pass 2-fix-2
run fix "$sf" 2 "$R"
goes_to soft feat-bug-assessor
[ -z "$(cmds 'the test after back to 1')" ] || fail "back to 1 kept a command"

# --- an accepted gap is not asked about again (US3) ---

GAP="a live run on the device, once \`make device\` is allowed"
B1=('- [x] 4 Code review [soft] — auto-applied B1' '- [x] 4 implementer — B1 → applied; not verified: none')
PARTIAL='answer: ship with partial (user: "fine")'

# accepted: the next tester's `accepted gaps`, as INS holds them
accepted() { sed -n '/^accepted gaps/,/^[^ ]/{/^  - /p;}' <<<"$INS"; }
# ships_partial <sed script> [<answer>...]: a first test, answered ship with partial
ships_partial() {
  gap_test "$1"
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" "${@:2}" "$PARTIAL"
  goes_to answered feat-code-reviewer
}
# test_again <Log line>...: what came after that, then the next tester's spawn
test_again() {
  command rm -f "$rd/last-step.md"
  S set 'Current phase' '3 Test'
  S log "$@"
  run resume "$sf"
  goes_to soft feat-bug-assessor
  inputs_check "$current"
}
# gives <item>...: exactly these accepted gaps were given, numbered
gives() {
  local want='' k=0 v
  for v in "$@"; do k=$((k + 1)); want+="${want:+
}  - $k. $v"; done
  [ "$(accepted)" = "$want" ] || { out="$INS"; fail "not these accepted gaps: ${want:-none}"; }
  if [ -z "$want" ] && grep -q '^accepted gaps' <<<"$INS"; then fail "an empty accepted gaps list"; fi
}

# FR-012, FR-013, FR-015: the same line, whatever its kind, goes on to the ship
for kind in 'needs approval' "can't run here" regression; do
  gap_at "accepted gap: $kind"
  # a gap that can't run here is accepted at a gate another reason made hard
  if [ "$kind" = "can't run here" ]; then gates_field fix.3=hard; fi
  ships_partial "s/^- needs approval:/- $kind:/"
  sed -i 's/^- Gates: .*/- Gates: none/' "$sf"
  test_again "${B1[@]}"
  gives "$kind: $GAP"
  gap_test "s/^- needs approval:/- $kind:/" 3-test-2
  goes_to soft feat-shipper
  if [ "$kind" = 'needs approval' ]; then check gap-accepted 0; fi
  [ "$(grep -A 1 -xF -- "- [x] 3 Test [soft] — partial: 1 gap (1 $kind)" "$sf")" = "- [x] 3 Test [soft] — partial: 1 gap (1 $kind)
    - gap accepted: $kind: item 1 — $GAP" ] || fail "the gap is not logged as accepted"
  ! grep -qE '^gap( accepted)?: ' <<<"$out" || fail "a soft decision printed a gap"
done

# a wider line is new: both shown and counted, the cause counting the new one
WIDER="s/^- needs approval: .*/&\\n- needs approval: every live run, once \`make devices\` is allowed/"
gap_at "accepted gap: a wider one stops"
ships_partial ''
test_again "${B1[@]}"
gap_test "$WIDER" 3-test-2
check gap-wider 0
stops '- partial: 2 gaps (2 needs approval)' '- needs approval: 1' 'gaps: 2 (2 needs approval)' "gap accepted: needs approval: item 1 — $GAP" \
  "gap: needs approval: every live run, once \`make devices\` is allowed"
shown="$(grep -E '^gap' <<<"$out")"
run resume "$sf"
[ "$(grep -E '^gap' <<<"$out")" = "$shown" ] || fail "resume does not show the same gaps"
# only ship with partial accepts: back to 3 keeps what was, and adds nothing
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 3 (user: "again")'
goes_to answered feat-bug-assessor
inputs_check "$current"
gives "needs approval: $GAP"
gap_test "$WIDER" 3-test-3
stops '- partial: 2 gaps (2 needs approval)' '- needs approval: 1'
call_line 'answer call'
run fix "$sf" "${CALL[@]}" "$PARTIAL"
goes_to answered feat-code-reviewer
test_again "${B1[@]}"
gives "needs approval: $GAP" "needs approval: every live run, once \`make devices\` is allowed"
# a reformat by a fresh agent gets the list too
gap_test 's/^- needs approval: /- /' 3-test-4
[ "${out%%$'\n'*}" = reformat ] || fail "no reformat"
inputs_check "$current"
gives "needs approval: $GAP" "needs approval: every live run, once \`make devices\` is allowed"
gap_test "$WIDER" 3-test-5
goes_to soft feat-shipper

gap_at "accepted gap: size hard still stops"
gates_field fix.3=hard
ships_partial ''
test_again "${B1[@]}"
gap_test '' 3-test-2
stops '- partial: 1 gap (1 needs approval)' '- gates: hard' 'gaps: 1 (1 needs approval)' "gap accepted: needs approval: item 1 — $GAP"

gap_at "accepted gap: a size answered with it"
ships_partial '' 'answer: size medium (user: "medium")'
test_again "${B1[@]}"
gives "needs approval: $GAP"

gap_at "accepted gap: changed accepts none"
gap_test ''
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: changed (user: "again")'
inputs_check "$current"
gives

# the item's number is no part of the gap
gap_at "accepted gap: its item renumbered"
ships_partial ''
test_again "${B1[0]}" '- [x] 4 implementer — B1 → applied; not verified:' '    - n/a → e2e suite → no browser'
gives "needs approval: $GAP"
grep -qxF '  - 2. n/a → live run → no credentials' <<<"$INS" || fail "the item kept its number"
gap_test 's/item 1 — /item 2 — /;s/^- 1\. live run .*/- 1. e2e suite → pass\n- 2. live run → missing (no device)/' 3-test-2
goes_to soft feat-shipper

NO_ITEM='s/item 1 — //;s/^Not verified items:$/Not verified items: n\/a/;/^- 1\. /d'
gap_at "accepted gap: its item gone"
ships_partial ''
test_again '- [x] 2 implementer — not verified: none' "${B1[@]}"
gap_test "$NO_ITEM" 3-test-2
goes_to soft feat-shipper

gap_at "accepted gap: now a given item" '- [x] 2 Fix [soft] — applied; no deviations; checks pass'
ships_partial "$NO_ITEM"
test_again "${B1[0]}" '- [x] 4 implementer — B1 → applied; not verified:' '    - n/a → live run → no credentials'
gap_test '' 3-test-2
goes_to soft feat-shipper

gap_at "accepted gap: the same words for another item" "${NV1[@]:0:2}" '    - n/a → e2e suite → no browser' "${NV1[2]}"
ships_partial 's/^- 1\. live run .*/&\n- 2. e2e suite → pass/'
test_again "${B1[@]}"
gap_test 's/item 1 — /item 2 — /;s/^- 1\. live run .*/- 1. live run → pass\n- 2. e2e suite → missing (no browser)/' 3-test-2
goes_to soft feat-shipper

# FR-014: what drops the accepted gaps
gap_at "accepted gap: back to 1"
ships_partial ''
test_again '- [x] back to 1 — wrong cause' "${NV1[@]}"
gives
gap_test '' 3-test-2
stops '- partial: 1 gap (1 needs approval)' '- needs approval: 1' 'gaps: 1 (1 needs approval)' "gap: ${APPROVAL#- }"

gap_at "accepted gap: back to 2"
ships_partial ''
test_again '- [x] back to 2 — redo it' "${NV1[@]}"
gives
gap_test '' 3-test-2
stops '- partial: 1 gap (1 needs approval)' '- needs approval: 1'

gap_at "accepted gap: the automatic retry"
ships_partial ''
test_again '- [x] back to 3 — again'
gives "needs approval: $GAP"
put bug-assessor/test-failed 3-test-2
run fix "$sf" 3 "$R"
goes_to soft feat-implementer
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
goes_to soft feat-bug-assessor
inputs_check "$current"
gives

# back to 3 and later keep them
gap_at "accepted gap: back to 3"
ships_partial ''
test_again '- [x] back to 3 — again'
gives "needs approval: $GAP"
gap_test '' 3-test-2
goes_to soft feat-code-reviewer

gap_at "accepted gap: back to 4"
ships_partial ''
test_again '- [x] back to 4 — review again' "${B1[@]}"
gives "needs approval: $GAP"
gap_test '' 3-test-2
goes_to soft feat-shipper

# --- a security bug, and what the shipper gets (US4) ---

# log_has <n> <line>: that Log line, n times
log_has() { [ "$(grep -cxF -- "$2" "$sf" || true)" = "$1" ] || fail "not $1 time(s) in the Log: $2"; }
NV2=("${NV1[@]:0:2}" '    - n/a → e2e suite → no browser' "${NV1[2]}")
E2E_OK='s/^- 1\. live run .*/&\n- 2. e2e suite → pass/'
# ship_items: the shipper's not verified items, as its inputs file holds them
ship_items() {
  goes_to "$1" feat-shipper
  inputs_check "$current"
  sed -n '/^not verified items:$/,/^[^ ]/{/^  - /p;}' <<<"$INS"
}
SEC_PASS='- [x] 1 Assess [soft] — gate: valid, high confidence, reproduced, 1 remediation(s); size small; risk area security; performance bug no'
# FR-016: an item a gap covers is the gap's line, listed by ship.sh
for v in "${SEC_PASS/risk area security/risk area none}" "$SEC_PASS"; do
  gap_at "ship: no gap and no item one covers: ${v##*risk area }" "$v" "${NV2[@]}" "${B1[@]}"
  gap_test "$CANT;$E2E_OK"
  [ "$(ship_items soft)" = '  - n/a → e2e suite → no browser' ] || { out="$INS"; fail "not the uncovered item alone"; }
  # the number is a position in the test's list, not in a later one
  S log '- [x] 4 implementer — not verified:' '    - n/a → lint → not installed' '    - n/a → live run → other words'
  command rm -f "$rd/last-step.md"
  run resume "$sf"
  [ "$(ship_items soft)" = '  - n/a → lint → not installed
  - n/a → live run → other words
  - n/a → e2e suite → no browser' ] || { out="$INS"; fail "an item covered by its number or its check alone"; }
done
gap_at "ship: an item an accepted gap covers" "${NV2[@]}"
ships_partial "$E2E_OK"
test_again "${B1[@]}"
gap_test "$E2E_OK" 3-test-2
[ "$(ship_items soft)" = '  - n/a → e2e suite → no browser' ] || { out="$INS"; fail "not the uncovered item alone"; }

# FR-020: counts only in the state file, the texts on stdout
# no_gap_text: no gap's text nor approved command in the state file
no_gap_text() {
  local t
  for t in 'on the device' 'make ' 'docker' 'symptom not checked'; do
    ! grep -qF -- "$t" "$sf" || fail "the state file holds: $t"
  done
}
gap_at "a security bug: soft" "$SEC_PASS" "${NV1[@]}"
gap_test "$NO_REPRO;$CANT;s/^- can't run here: item 1/$SYMPTOM\\n&/"
goes_to soft feat-code-reviewer
log_has 1 "    - gaps: 2 can't run here; items 1 $NOT_LOGGED"
no_gap_text

gap_at "a security bug: no item" "$SEC_PASS" "${NV1[2]}"
gap_test "$NO_ITEM;$CANT"
log_has 1 "    - gaps: 1 can't run here; items none $NOT_LOGGED"

gap_at "a security bug: an accepted gap is asked about again" "$SEC_PASS" "${NV2[@]}"
SEC_GAPS="s/^- needs approval: .*/&\\n- can't run here: item 2 — the e2e suite on the device/;s/^- 1\\. live run .*/&\\n- 2. e2e suite → missing (x)/"
gap_test "$SEC_GAPS"
check gap-security 0
stops "- partial: 2 gaps (1 can't run here, 1 needs approval)" '- needs approval: 1' "gaps: 2 (1 can't run here, 1 needs approval)" \
  "gap: ${APPROVAL#- }" "gap: can't run here: item 2 — the e2e suite on the device"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" "$PARTIAL"
goes_to answered feat-code-reviewer
test_again "${B1[@]}"
gives
for v in "$rd"/3-*.in.md; do [[ "$v" == "$rd"/3-test* ]] || fail "a new private file: ${v##*/}"; done
gap_test "$SEC_GAPS" 3-test-2
stops "- partial: 2 gaps (1 can't run here, 1 needs approval)" '- needs approval: 1'
! grep -q '^gap accepted: ' <<<"$out" || fail "a gap reads as accepted"
no_gap_text

# FR-037: the commands approved at the gate, in the private file only
# sec_cmds <name>: one, then a second one, approved; the next tester spawned
SEC_CMDS='  - make fixtures
  - make device
  - docker compose up -d'
sec_cmds() {
  gap_at "a security bug, approved commands: $1" '- [x] 1 Assess — approved: make fixtures' "${SEC_PASS}" "${NV1[@]}"
  gap_answer 3-test 'answer: changed (user: "run it")' 'approved: make device'
  log_has 1 "- [x] 3 Test — approved: 1 $NOT_LOGGED"
  gap_answer 3-test-2 'answer: changed (user: "that too")' 'approved: docker compose up -d'
  goes_to answered feat-bug-assessor
  log_has 1 "- [x] 3 Test — approved: 2 $NOT_LOGGED"
  [ "$(cmds "$current")" = "$SEC_CMDS" ] || { out="$INS"; fail "the next tester lacks the commands"; }
  sed '/1 Assess — approved: /d' "$sf" >"$work/sf.tmp"
  ! grep -qE 'make |docker' "$work/sf.tmp" || fail "a command reached the state file"
}
sec_cmds "kept"
git -C "$top" check-ignore -q "$rd/3-approved.in.md" || fail "the private file is not ignored by git"
gap_answer 3-test-3 'answer: back to 2 (user: "redo it")'
goes_to answered feat-implementer
grep -qxF '  - make fixtures' <<<"$(cmds 'back to 2')" || fail "the assessment's command is lost"
[ "$(cmds 'back to 2')" = '  - make fixtures' ] || fail "the implementer got a tester's command"
put implementer/bug-pass 2-fix
run fix "$sf" 2 "$R"
goes_to soft feat-bug-assessor
[ "$(cmds 'the test after back to 2')" = "$SEC_CMDS" ] || fail "back to 2 dropped the commands"

for v in deleted 'one line added' 'one line cut' 'its first line cut' 'a symlink'; do
  sec_cmds "the private file, $v"
  f="$rd/3-approved.in.md"
  case $v in
    deleted) command rm -f "$f" ;;
    'one line added') printf 'make evil\n' >>"$f" ;;
    'one line cut') sed -i '$d' "$f" ;;
    'its first line cut') sed -i 1d "$f" ;;
    'a symlink') command mv -f "$f" "$rd/x.md"; ln -s x.md "$f" ;;
  esac
  run resume "$sf"
  goes_to soft feat-bug-assessor
  [ "$(cmds "$current")" = '  - make fixtures' ] || { out="$INS"; fail "a command counts as approved"; }
  # a fresh approval counts alone, whatever the file held
  if [ "$v" != 'a symlink' ]; then
    gap_answer 3-test-3 'answer: changed (user: "once more")' 'approved: make device'
    [ "$(cmds "$current")" = '  - make fixtures
  - make device' ] || { out="$INS"; fail "not the new command alone"; }
  fi
done

sec_cmds "back to 1"
test_again '- [x] back to 1 — wrong cause' "$SEC_PASS" "${NV1[@]}"
[ -z "$(cmds "$current")" ] || fail "back to 1 kept a command"
gap_answer 3-test-3 'answer: changed (user: "run it")' 'approved: make device'
[ "$(cmds "$current")" = '  - make device' ] || fail "not the new command alone"

# a bug found to be a security one: what the Log held of its gaps goes
gap_at "now a security bug: the gaps and the commands go" "${NV1[@]}"
gap_answer 3-test 'answer: changed (user: "run it")' 'approved: make device'
gap_answer 3-test-2 'answer: back to 1 (user: "it leaks")'
put bug-assessor/assess-soft 1-assess
sed -i -e "$SEC" "$R"
run fix "$sf" 1 "$R"
[ "${out%%$'\n'*}" = hard: ] || fail "not hard"
no_gap_text
log_has 2 "    - gap: needs approval: $GONE"
log_has 1 "- [x] 3 Test — approved: $GONE"

# --- not verified items, by number and past a back to (US5) ---

# SC-004: the number answers the item, not its words
gap_at "items: reworded under their numbers" "${NV2[@]}"
put bug-assessor/test-verified 3-test
sed -i 's/^- 1\. live run .*/- 2. the browser tests → pass\n- 1. the page, opened for real → pass/' "$R"
run fix "$sf" 3 "$R"
goes_to soft feat-code-reviewer

# FR-011: a number left out stops, whatever the verdict, with no reformat turn
# and no retry; the gate shows and logs the gaps
# left_out <verdict> <checks> <sed script>: item 1 and 2 given, the report so changed
left_out() {
  gap_at "items: left out under $1: $2" "${NV2[@]}"
  put "bug-assessor/test-$1" 3-test
  sed -i -e "$3" "$R"
  run fix "$sf" 3 "$R"
  [ "$rc" = 0 ] || fail "exit $rc"
  stops "- unaccounted items: $2; verdict: $1"
}
CANT_GAP="can't run here: item 1 — $GAP"
FAILED_GAP="can't run here: item 1 — a live run, no credentials here"
NO_ITEMS='s/^Not verified items:$/Not verified items: n\/a/;/^- [0-9]*\. /d'
left_out verified 'e2e suite' ''
left_out partial 'e2e suite' "$CANT"
check gap-unaccounted 0
stops '- unaccounted items: e2e suite; verdict: partial' "gaps: 1 (1 can't run here)" "gap: $CANT_GAP"
log_has 1 "    - gap: $CANT_GAP"
shown="$(grep -E '^gaps?: ' <<<"$out")"
run resume "$sf"
[[ "$out" == $'hard:\n- unaccounted items: e2e suite\n'* ]] || fail "the gate is not open on resume"
[ "$(grep -E '^gaps?: ' <<<"$out")" = "$shown" ] || fail "resume does not show the same gaps"
left_out failed 'e2e suite' ''
stops '- unaccounted items: e2e suite; verdict: failed' "gaps: 1 (1 can't run here)" "gap: $FAILED_GAP"
log_has 1 "    - gap: $FAILED_GAP"
for v in verified failed; do left_out "$v" 'live run, e2e suite' "$NO_ITEMS"; done
left_out partial 'live run, e2e suite' "$NO_ITEMS;$CANT;s/item 1 — //"

# approved there: the verdict's own rows, without gates: hard
# passes <verdict> <sed script>: item 2 left out, then approved
passes() {
  left_out "$1" 'e2e suite' "$2"
  call_line 'answer call'
  run fix "$sf" "${CALL[@]}" 'answer: approved (user: "seen it")'
  [ "$rc" = 0 ] || fail "exit $rc"
}
passes partial "$CANT"
goes_to answered feat-code-reviewer
log_has 1 "- [x] 3 Test [soft] — partial: 1 gap (1 can't run here)"
log_has 2 "    - gap: $CANT_GAP"
passes partial ''
stops '- partial: 1 gap (1 needs approval)' '- needs approval: 1' 'gaps: 1 (1 needs approval)' "gap: ${APPROVAL#- }"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" "$PARTIAL"
goes_to answered feat-code-reviewer
passes partial "$ITEM_OK;s/^- needs approval: .*/$REGRESSION/"
stops '- partial: 1 gap (1 regression)' '- regression: 1' 'gaps: 1 (1 regression)' "gap: ${REGRESSION#- }"
# a first failed still gets its one retry
passes failed ''
goes_to answered feat-implementer

gap_at "items: approved with size hard" "${NV2[@]}"
gates_field fix.3=hard
gap_test "$CANT"
stops '- unaccounted items: e2e suite; verdict: partial' '- gates: hard' "gaps: 1 (1 can't run here)"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "seen it")'
goes_to answered feat-code-reviewer

# FR-026 to FR-028, SC-006 (#180): only back to 1 and back to 2 drop the lists
REVIEWED=('- [x] 3 Test [soft] — verified' '- [x] 4 Code review [soft] — auto-applied B1'
  '- [x] 4 implementer — B1 → applied; not verified:' '    - n/a → e2e suite → no browser')
# items_given <item>...: the tester's numbered list; then, at the ship, the
# shipper's, with no number
items_given() {
  local want='' ship='' k=0 v
  for v in "$@"; do
    k=$((k + 1))
    want+="${want:+
}  - $k. $v"
    ship+="${ship:+
}  - $v"
  done
  [ "$(sed -n '/^not verified items:/,/^[^ ]/{/^  - /p;}' <<<"$INS")" = "$want" ] || { out="$INS"; fail "not the tester's items: ${want:-none}"; }
  command rm -f "$rd/last-step.md"
  S set 'Current phase' 'done (shipping)'
  run resume "$sf"
  [ "$(ship_items soft)" = "$ship" ] || { inputs_check "$current"; out="$INS"; fail "not the shipper's items: ${ship:-none}"; }
}
LIVE='n/a → live run → no credentials' E2E='n/a → e2e suite → no browser'
for v in 1 2; do
  gap_at "items: back to $v drops them" "${NV1[@]}" "${REVIEWED[@]}"
  test_again "- [x] back to $v — again"
  items_given
done
for v in 3 4 5; do
  gap_at "items: back to $v keeps them" "${NV1[@]}" "${REVIEWED[@]}"
  test_again "- [x] back to $v — again"
  items_given "$E2E" "$LIVE"
done

# the same by the answer itself, the tester spawned at once
gap_at "items: back to 3 answered" "${NV1[@]}" "${REVIEWED[@]}"
gap_test 's/item 1 — /item 2 — /;s/^- 1\. live run .*/- 1. e2e suite → pass\n- 2. live run → missing (no device)/'
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: back to 3 (user: "again")'
goes_to answered feat-bug-assessor
inputs_check "$current"
for v in "1. $E2E" "2. $LIVE"; do
  grep -qxF "  - $v" <<<"$INS" || { out="$INS"; fail "the tester lacks: $v"; }
done

# a newer list of the same implementer replaces its older one
gap_at "items: a second list" "${NV1[@]}" "${REVIEWED[@]}"
test_again '- [x] back to 4 — again' '- [x] 4 implementer — B2 → applied; not verified:' '    - n/a → lint → not installed'
items_given 'n/a → lint → not installed' "$LIVE"
gap_at "items: a second list with none" "${NV1[@]}" "${REVIEWED[@]}"
test_again '- [x] back to 4 — again' '- [x] 4 implementer — B2 → applied; not verified: none'
items_given "$LIVE"

# --- a project sets whether each kind stops (US6) ---

# key_test <name> <gates> <size> <sed script>: one test under those gates
key_test() {
  gap_at "test keys: $1"
  gates_field "$2"
  S set Size "$3"
  gap_test "$4"
}
ONE_CANT="- partial: 1 gap (1 can't run here)" ONE_NEEDS='- partial: 1 gap (1 needs approval)'
key_test "cant-run-here hard" fix.3.cant-run-here=hard small "$CANT"
stops "$ONE_CANT" '- cant-run-here: hard' "gaps: 1 (1 can't run here)" "gap: $CANT_GAP"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" "$PARTIAL"
goes_to answered feat-code-reviewer

# the check is not done: counted, logged, and its command approved for nobody
key_test "needs-approval soft" fix.3.needs-approval=soft small ''
goes_to soft feat-code-reviewer
grep -qxF 'gaps: 1 (1 needs approval)' <<<"$out" || fail "no count"
log_has 1 '- [x] 3 Test [soft] — partial: 1 gap (1 needs approval)'
log_has 1 "    - gap: ${APPROVAL#- }"
! grep -q '^- \[x\] 3 Test — approved: ' "$sf" || fail "a command counts as approved"

key_test "needs-approval soft, both kinds" fix.3.needs-approval=soft small \
  "$CANT;s/^- can't run here: .*/&\\n- needs approval: the e2e suite, \`make e2e\`/"
goes_to soft feat-code-reviewer

key_test "needs-approval hard" fix.3.needs-approval=hard small ''
stops "$ONE_NEEDS" '- needs approval: 1' '- needs-approval: hard' 'gaps: 1 (1 needs approval)'
key_test "cant-run-here soft, the default written" fix.3.cant-run-here=soft small "$CANT"
goes_to soft feat-code-reviewer

# every reason, in order; a key matches its own kind alone
key_test "every reason" 'fix.3=hard fix.3.cant-run-here=hard fix.3.needs-approval=hard' small \
  "$CANT;s/^- can't run here: .*/&\\n- needs approval: the e2e suite\\n$REGRESSION/"
stops "- partial: 3 gaps (1 can't run here, 1 needs approval, 1 regression)" '- regression: 1' '- needs approval: 1' \
  '- needs-approval: hard' '- cant-run-here: hard' '- gates: hard' "gaps: 3 (1 can't run here, 1 needs approval, 1 regression)"
key_test "cant-run-here hard, only needs approval" 'fix.3.cant-run-here=hard fix.3.needs-approval=soft' small ''
goes_to soft feat-code-reviewer
key_test "size soft lifts no key" 'fix.3=soft fix.3.cant-run-here=hard' small "$CANT"
stops "$ONE_CANT" '- cant-run-here: hard' "gaps: 1 (1 can't run here)"

# per size: the run's
PER_SIZE='fix.3.cant-run-here.large=hard fix.3.needs-approval.small=soft'
key_test "cant-run-here.large on small" "$PER_SIZE" small "$CANT"
goes_to soft feat-code-reviewer
key_test "cant-run-here.large on large" "$PER_SIZE" large "$CANT"
stops "$ONE_CANT" '- cant-run-here: hard'
key_test "needs-approval.small on small" "$PER_SIZE" small ''
goes_to soft feat-code-reviewer
key_test "needs-approval.small on medium" "$PER_SIZE" medium ''
stops "$ONE_NEEDS" '- needs approval: 1' 'gaps: 1 (1 needs approval)'

# SC-002: no setting lifts a regression, a failed check or a number left out
BOTH_SOFT='fix.3=soft fix.3.cant-run-here=soft fix.3.needs-approval=soft'
key_test "both soft: a regression" "$BOTH_SOFT" small "$ITEM_OK;s/^- needs approval: .*/$REGRESSION/"
stops '- partial: 1 gap (1 regression)' '- regression: 1' 'gaps: 1 (1 regression)'
key_test "both soft: a failed item" "$BOTH_SOFT" small "$ITEM_FAIL"
stops "- $FAILED" 'gaps: 1 (1 needs approval)'
key_test "both soft: a failed reproduction" "$BOTH_SOFT" small "$REPRO_FAIL"
stops '- failed check: reproduction; verdict: partial' 'gaps: 1 (1 needs approval)'
gap_at "test keys: both soft: known red on the tester's word alone" "${NV1[@]}"
gates_field "$BOTH_SOFT"
gap_test "s/→ missing (no device)/→ fail (known red: $DOCS)/"
stops "- $FAILED" 'gaps: 1 (1 needs approval)'
gap_at "test keys: both soft: known red on a check nobody accepted" "${NV1[@]}" "${KR_DOCS2[@]}"
gates_field "$BOTH_SOFT"
docs_put bug-assessor/test-partial 3-test -
run fix "$sf" 3 "$R"
stops "- known red on ${KR_SHA:0:7}: $DOCS; verdict: partial"
grep -qxF 'gaps: 1 (1 needs approval)' <<<"$out" || fail "the gate doesn't count the gaps"
gap_at "test keys: both soft: a number left out" "${NV2[@]}"
gates_field "$BOTH_SOFT"
gap_test ''
stops '- unaccounted items: e2e suite; verdict: partial' 'gaps: 1 (1 needs approval)'

# approved at a number left out: the keys still judge the gaps
gap_at "test keys: approved at unaccounted items" "${NV2[@]}"
gates_field fix.3.cant-run-here=hard
gap_test "$CANT"
call_line 'answer call'
run fix "$sf" "${CALL[@]}" 'answer: approved (user: "seen it")'
stops "$ONE_CANT" '- cant-run-here: hard'

# FR-013: an accepted gap is not judged, whatever the keys
for kind in 'needs approval' "can't run here" regression; do
  gap_at "test keys: both hard, accepted: $kind"
  gates_field 'fix.3.cant-run-here=hard fix.3.needs-approval=hard'
  ships_partial "s/^- needs approval:/- $kind:/"
  test_again "${B1[@]}"
  gap_test "s/^- needs approval:/- $kind:/" 3-test-2
  goes_to soft feat-shipper
  log_has 1 "    - gap accepted: $kind: item 1 — $GAP"
done

# the tokens of Gates: on fix.3 only, after its size tokens, in order
gap_at "test keys: every token form"
gates_field 'fix.1.question=soft fix.3.large=hard fix.3.cant-run-here.small=soft fix.3.cant-run-here.large=hard fix.3.needs-approval=soft fix.4.bugs=soft'
run resume "$sf"
[ "$rc" = 0 ] || fail "exit $rc"
for v in 'fix.1.cant-run-here=hard' 'fix.2.needs-approval=soft' 'fix.4.cant-run-here=hard' 'feat.7.needs-approval=soft' \
  'fix.3.question=soft' 'fix.3.prose=soft' 'fix.3.needs-approval=auto' 'fix.3.needs-approval=soft fix.3.cant-run-here=hard' \
  'fix.3.cant-run-here=hard fix.3=soft' 'fix.3.cant-run-here=hard fix.3.cant-run-here=hard' \
  'fix.3.cant-run-here=hard fix.3.cant-run-here.large=soft' 'fix.3.needs-approval.large=hard fix.3.needs-approval.small=soft'; do
  gap_at "test keys: Gates: $v"
  gates_field "$v"
  run resume "$sf"
  one_line 1 "step: error: Gates: $v is not a canonical fix gates value"
done

if [ "$update" = 1 ] && [ "$updated" = 1 ]; then
  echo "step: expected/ rewritten; review it with git diff tests/step/expected"

  exit 1
fi
echo "step: all cases pass"

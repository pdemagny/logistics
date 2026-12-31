#!/usr/bin/env bash
# Offline tests for .apm/skills/feat/scripts/state.sh (mise run test:state).
#
# Fixtures: frozen copies of real state files (feat-011-size-data,
# fix-10-agents-report-files, fix-22-secret-scan-blocks) and synthetic ones
# under fixtures/; golden outputs under expected/. `find` runs against
# throwaway repos and worktrees, with the stub tests/state/bin/gh first on
# PATH; nothing reaches GitHub. Every run checks that stderr is empty.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
script="$root/.apm/skills/feat/scripts/state.sh"
harness="$root/.apm/skills/feat/references/harness.md"
fx="$here/fixtures"
ex="$here/expected"

current="setup"
fail() {
  printf 'FAIL %s: %s\n' "$current" "$1"
  if [ -n "${out+x}" ]; then printf '  output: %s\n' "$out"; fi
  exit 1
}

work="$(cd "$(mktemp -d)" && pwd -P)"
trap 'command rm -rf -- "$work"' EXIT

# Commits here must not depend on the user's git config (signing, hooks).
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

gh_case="$work/gh-case"
mkdir -p "$gh_case"

new_case() {
  current="$1"
  unset out
}

# run <args>: runs the script in $in_dir (default $work); sets $out and $rc,
# checks stderr is empty.
run() {
  rc=0
  out="$(cd "${in_dir:-$work}" && PATH="$here/bin:$PATH" STATE_GH_CASE="$gh_case" \
    bash "$script" "$@" 2>"$work/stderr")" || rc=$?
  [ ! -s "$work/stderr" ] || fail "stderr not empty: $(head -n 1 "$work/stderr")"
}

expect_rc() { [ "$rc" = "$1" ] || fail "exit $rc, want $1"; }
expect_out() { [ "$out" = "$1" ] || fail "want output: $1"; }
expect_ok() { expect_rc 0; expect_out "$1"; }
expect_file() { [ "$out" = "$(cat "$1")" ] || fail "output differs from $1"; }
# expect_error <fragment>: exit 1, one state: error: line holding fragment.
expect_error() {
  expect_rc 1
  [ "$(printf '%s\n' "$out" | wc -l)" = 1 ] || fail "not one line"
  [[ "$out" == "state: error: "*"$1"* ]] || fail "want error with: $1"
}
# expect_usage: exit 2, one state: usage: line.
expect_usage() {
  expect_rc 2
  [ "$(printf '%s\n' "$out" | wc -l)" = 1 ] || fail "not one line"
  [[ "$out" == "state: usage: "* ]] || fail "want a usage line"
}
# same <a> <b>: the two files are byte for byte equal.
same() { cmp -s "$1" "$2" || fail "$1 changed"; }
last_line() { tail -n 1 "$1"; }
ok() { printf 'ok %s\n' "$current"; }

# copy <fixture> <name>: a writable copy of a fixture; prints nothing, sets $f.
copy() {
  mkdir -p "$work/c"
  f="$work/c/$2"
  command cp -f "$fx/$1" "$f"
}

# --- foundational ---------------------------------------------------------------

new_case "usage errors"
run
expect_usage
run bogus
expect_usage
run init
expect_usage
run init feat "$work/x/feat-state.md"
expect_usage
run init other "$work/x/feat-state.md" a
expect_usage
run init fix "$work/x/feat-state.md" title
expect_usage
run set "$fx/fix-cycles.md" Size
expect_usage
run log "$fx/fix-cycles.md"
expect_usage
run cycle
expect_usage
run cycle "$fx/fix-cycles.md" extra
expect_usage
run review-summary "$fx/fix-cycles.md"
expect_usage
run review-summary "$fx/fix-cycles.md" seven
expect_usage
run known-red "$fx/fix-cycles.md"
expect_usage
run known-red "$fx/fix-cycles.md" 1a2b3c4
expect_usage
run find
expect_usage
run find other
expect_usage
run find feat extra
expect_usage
run restore-phase
expect_usage
run report-path "$work/x/feat-state.md"
expect_usage
run inputs "$work/x/feat-state.md" "$work/x/reports/a.md"
expect_usage
run record "$work/x/feat-state.md"
expect_usage
run snapshot
expect_usage
run unchanged "$fx/fix-cycles.md"
expect_usage
run unchanged "$fx/fix-cycles.md" abc
expect_usage
run unchanged "$fx/fix-cycles.md" ABCDEF012345
expect_usage
ok

new_case "not a state file"
for q in cycle retry-used shipped-verdict phase2-mode refused-base; do
  run "$q" "$fx/not-state.md"
  expect_error "is not a state file"
  run "$q" "$work/missing.md"
  expect_error "is not a state file"
done
copy not-state.md ns.md
run set "$f" Size small
expect_error "is not a state file"
run log "$f" '- [x] a'
expect_error "is not a state file"
same "$fx/not-state.md" "$f"
ok

new_case "argument holding a newline or a carriage return"
copy fix-cycles.md nl.md
run log "$f" '- [x] fine' $'- [x] two\nlines'
expect_error "argument 3 holds a newline"
run log "$f" $'- [x] cr\r'
expect_error "argument 2 holds a newline"
run set "$f" title $'a\nb'
expect_error "argument 3 holds a newline"
run init fix "$work/nl/feat-state.md" t $'line one\nline two' Branch=b Size=small 'Current phase=1 Assess'
expect_error "argument 4 holds a newline"
same "$fx/fix-cycles.md" "$f"
[ ! -e "$work/nl" ] || fail "init created something"
ok

new_case "-- after the subcommand is dropped"
run cycle "$fx/fix-cycles.md"
a="$out"
run cycle -- "$fx/fix-cycles.md"
expect_ok "$a"
ok

new_case "bash 3.2 constructs only"
if grep -nE -- 'declare -A|mapfile|readarray|,,\}|\^\^\}|declare -n|local -n|\[\[ -v|\[-[0-9]+\]|;;&|\|&' "$script"; then
  fail "state.sh uses a construct bash 3.2 lacks"
fi
ok

# --- writes ---------------------------------------------------------------------

new_case "init feat: golden"
# shellcheck disable=SC2016
run init feat "$work/i1/specs/state-script/feat-state.md" "$fx/brief.md" \
  'Branch=state-script' 'Worktree=/tmp/wt/state-script' 'Size=small' 'Current phase=2 Specify' \
  'Conventions=conventional commits; it'\''s `type(scope)`' 'Issue=#27' \
  'Gates=feat.3=hard feat.6.large=soft'
expect_ok ""
out="$(cat "$work/i1/specs/state-script/feat-state.md")"
expect_file "$ex/init-feat.md"
ok

new_case "init: Gates field"
# Gates= takes none or the init skill's canonical tokens; without it, none.
for c in "feat|none" "feat|feat.2=soft" "feat|feat.4.small=hard feat.4.large=soft" \
  "feat|feat.3=hard feat.4.small=hard feat.4.medium=soft feat.4.large=hard feat.7=soft" \
  "fix|fix.1=soft fix.4.large=hard" \
  "feat|feat.7=hard feat.7.prose=soft feat.7.disagree=hard" \
  "feat|feat.3=hard feat.6.large=soft feat.7.bugs.small=soft feat.7.bugs.medium=soft feat.7.bugs.large=hard feat.7.readability=soft feat.7.prose=soft feat.7.disagree=hard" \
  "feat|feat.7.small=hard feat.7.large=soft feat.7.bugs=hard feat.7.spec=soft feat.7.standards=soft feat.7.security=hard feat.7.performance.medium=soft feat.7.cuts=soft feat.7.readability.large=hard feat.7.prose=soft feat.7.disagree=soft feat.7.bug-skip=hard feat.7.judgement=soft feat.7.criterion.large=hard" \
  "fix|fix.1=soft fix.4.security=hard" \
  "feat|feat.6.design-note=hard" "feat|feat.6=soft feat.6.design-note=hard feat.7.bugs=hard" \
  "feat|feat.6.large=soft feat.6.design-note.small=soft feat.6.design-note.large=hard" \
  "fix|fix.4=hard fix.4.bugs.large=soft fix.4.judgement=hard" \
  "fix|fix.1.remediations=hard" "fix|fix.1.behaviour-change=soft" "fix|fix.1.question.small=soft" \
  "fix|fix.1.assumptions=hard fix.4.prose=soft" \
  "fix|fix.1.medium=hard fix.1.remediations=hard fix.1.behaviour-change.small=soft fix.1.behaviour-change.large=hard fix.1.question=soft fix.1.assumptions.medium=hard fix.2=hard" \
  "fix|fix.3.cant-run-here=hard" "fix|fix.3.needs-approval=soft" "fix|fix.3.needs-approval.small=soft" \
  "fix|fix.1.question=soft fix.3.large=hard fix.3.cant-run-here.small=soft fix.3.cant-run-here.large=hard fix.3.needs-approval=soft fix.4.prose=soft"; do
  sk="${c%%|*}" val="${c#*|}"
  command rm -rf -- "$work/ig"
  if [ "$sk" = feat ]; then
    run init feat "$work/ig/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Gates=$val"
  else
    run init fix "$work/ig/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "Gates=$val"
  fi
  expect_ok ""
  [ "$(sed -n 11p "$work/ig/feat-state.md")" = "- Gates: $val" ] || fail "$val: no Gates line after Issue"
  [ "$(sed -n 10p "$work/ig/feat-state.md")" = "- Issue: none" ] || fail "$val: Issue line moved"
done
command rm -rf -- "$work/ig"
run init fix "$work/ig/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess'
expect_ok ""
grep -qxF -- '- Gates: none' "$work/ig/feat-state.md" || fail "no default Gates: none"
# Refused: a bad token, the other skill's, a duplicate, out of order, plain
# and sized for one phase, an unsettable phase, auto, spacing.
for c in "feat|feat.3=maybe" "feat|fix.1=soft" "feat|feat.3=hard feat.3=hard" \
  "feat|feat.6=soft feat.3=hard" "feat|feat.4.large=soft feat.4.small=hard" \
  "feat|feat.4=hard feat.4.large=soft" "feat|feat.4.large=soft feat.4=hard" \
  "feat|feat.8=hard" "feat|feat.1=soft" "fix|fix.5=hard" "feat|feat.3=auto" \
  "feat|feat.3.huge=soft" "feat|feat.3=hard  feat.4=soft" "feat| feat.3=hard" "feat|" \
  "fix|feat.3=hard" "fix|fix.4.large=hard fix.4.large=hard" \
  "feat|feat.7.disagree=hard feat.7.prose=soft" "feat|feat.7.prose=soft feat.7=hard" \
  "feat|feat.7.bugs.large=hard feat.7.bugs.small=soft" \
  "feat|feat.7.prose=soft feat.7.prose.large=hard" "feat|feat.7.prose.large=hard feat.7.prose=soft" \
  "feat|feat.7.prose=soft feat.7.prose=soft" \
  "fix|fix.4.criterion=soft" "fix|fix.4.criterion.large=hard" \
  "feat|feat.3.prose=soft" "feat|feat.4.bugs=hard" "fix|fix.1.security=hard" "fix|fix.2.bugs.large=hard" \
  "feat|feat.7.style=soft" "feat|feat.7.prose=auto" "feat|feat.7.prose.huge=soft" \
  "feat|feat.7.large.prose=soft" "fix|feat.7.prose=soft" \
  "feat|feat.5.design-note=hard" "feat|feat.7.design-note=hard" "fix|fix.2.design-note=hard" \
  "fix|fix.4.design-note=hard" "fix|feat.6.design-note=hard" "feat|feat.6.design-note=auto" \
  "feat|feat.6.design-note=hard feat.6=soft" "feat|feat.6.design-note=hard feat.6.large=soft" \
  "feat|feat.7=soft feat.6.design-note=hard" "feat|feat.6.design-note=hard feat.6.design-note=hard" \
  "feat|feat.6.design-note=soft feat.6.design-note.large=hard" \
  "feat|feat.6.design-note.large=hard feat.6.design-note.small=soft" \
  "fix|fix.2.question=soft" "fix|fix.3.remediations=hard" "fix|fix.4.assumptions=hard" \
  "feat|feat.3.question=soft" "feat|feat.6.assumptions=hard" "feat|feat.7.behaviour-change=soft" \
  "fix|feat.1.question=soft" "fix|fix.1.design-note=hard" "fix|fix.1.question=auto" \
  "fix|fix.1.question.huge=soft" "fix|fix.1.question.soft" \
  "fix|fix.1.question=soft fix.1.remediations=hard" "fix|fix.1.question=soft fix.1=hard" \
  "fix|fix.1.question=soft fix.1.question=soft" "fix|fix.1.question=soft fix.1.question.large=hard" \
  "fix|fix.1.question.large=hard fix.1.question.small=soft" "fix|fix.2=hard fix.1.question=soft" \
  "fix|fix.1.cant-run-here=hard" "fix|fix.2.needs-approval=soft" "fix|fix.4.cant-run-here=soft" \
  "feat|feat.3.needs-approval=soft" "feat|feat.7.cant-run-here=hard" "fix|feat.3.cant-run-here=hard" \
  "fix|fix.3.question=soft" "fix|fix.3.prose=soft" "fix|fix.3.needs-approval=auto" "fix|fix.3.cant-run-here.huge=hard" \
  "fix|fix.3.needs-approval=soft fix.3.cant-run-here=hard" "fix|fix.3.cant-run-here=hard fix.3=soft" \
  "fix|fix.3.cant-run-here=hard fix.3.cant-run-here=hard" "fix|fix.3.cant-run-here=hard fix.3.cant-run-here.large=soft" \
  "fix|fix.3.needs-approval.large=hard fix.3.needs-approval.small=soft"; do
  sk="${c%%|*}" val="${c#*|}"
  if [ "$sk" = feat ]; then
    run init feat "$work/ib/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Gates=$val"
  else
    run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "Gates=$val"
  fi
  expect_error "Gates must be none or canonical $sk gate tokens, not: $val"
  [ ! -e "$work/ib" ] || fail "$val: a refused init created something"
done
# set refuses Gates: the gates are fixed for the run.
copy feat-old-normal.md gates-set.md
run set "$f" Gates feat.3=hard
expect_usage
[[ "$out" == *"unknown field Gates"* ]] || fail "set took Gates"
same "$fx/feat-old-normal.md" "$f"
ok

new_case "init: Humanize field"
# Humanize=on writes `- Humanize: on` after the Gates line; off or no field
# writes the same file as without it; anything else is refused.
for sk in feat fix; do
  for val in on off -; do
    command rm -rf -- "$work/ih" "$work/ih0"
    extra=()
    if [ "$val" != - ]; then extra=("Humanize=$val"); fi
    if [ "$sk" = feat ]; then
      run init feat "$work/ih/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' 'Gates=feat.3=hard' ${extra[@]+"${extra[@]}"}
      expect_ok ""
      run init feat "$work/ih0/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' 'Gates=feat.3=hard'
    else
      run init fix "$work/ih/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' ${extra[@]+"${extra[@]}"}
      expect_ok ""
      run init fix "$work/ih0/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess'
    fi
    expect_ok ""
    if [ "$val" = on ]; then
      [ "$(sed -n 11p "$work/ih/feat-state.md")" = "- Gates: $([ "$sk" = feat ] && echo feat.3=hard || echo none)" ] || fail "$sk on: Gates line moved"
      [ "$(sed -n 12p "$work/ih/feat-state.md")" = "- Humanize: on" ] || fail "$sk on: no Humanize line after Gates"
      [ "$(sed 12d "$work/ih/feat-state.md")" = "$(cat "$work/ih0/feat-state.md")" ] || fail "$sk on: more than the Humanize line differs"
    else
      same "$work/ih0/feat-state.md" "$work/ih/feat-state.md"
    fi
  done
  for val in x On '' 'on '; do
    command rm -rf -- "$work/ib"
    if [ "$sk" = feat ]; then
      run init feat "$work/ib/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Humanize=$val"
    else
      run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "Humanize=$val"
    fi
    expect_error "Humanize must be on or off, not: $val"
    [ ! -e "$work/ib" ] || fail "$val: a refused init created something"
  done
done
# set refuses Humanize: it is fixed for the run.
copy feat-old-normal.md humanize-set.md
run set "$f" Humanize on
expect_usage
[[ "$out" == *"unknown field Humanize"* ]] || fail "set took Humanize"
same "$fx/feat-old-normal.md" "$f"
ok

new_case "init: TDD field"
# TDD=<command> writes `- TDD: <command>` after the Gates line (after the
# Humanize line when there is one); no field writes the same file as without
# it; an empty or multi-line value is refused.
for sk in feat fix; do
  for hum in off on; do
    command rm -rf -- "$work/it" "$work/it0"
    if [ "$sk" = feat ]; then
      run init feat "$work/it/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Humanize=$hum" 'TDD=CI=1 mise run t'
      expect_ok ""
      run init feat "$work/it0/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Humanize=$hum"
    else
      run init fix "$work/it/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' 'TDD=CI=1 mise run t' "Humanize=$hum"
      expect_ok ""
      run init fix "$work/it0/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "Humanize=$hum"
    fi
    expect_ok ""
    ln=12
    if [ "$hum" = on ]; then
      ln=13
      [ "$(sed -n 12p "$work/it/feat-state.md")" = "- Humanize: on" ] || fail "$sk $hum: Humanize line moved"
    fi
    [ "$(sed -n 11p "$work/it/feat-state.md")" = "- Gates: none" ] || fail "$sk $hum: Gates line moved"
    [ "$(sed -n "${ln}p" "$work/it/feat-state.md")" = "- TDD: CI=1 mise run t" ] || fail "$sk $hum: no TDD line at line $ln"
    [ "$(sed "${ln}d" "$work/it/feat-state.md")" = "$(cat "$work/it0/feat-state.md")" ] || fail "$sk $hum: more than the TDD line differs"
  done
  command rm -rf -- "$work/ib"
  if [ "$sk" = feat ]; then
    run init feat "$work/ib/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' 'TDD='
  else
    run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' 'TDD='
  fi
  expect_error "TDD needs a command"
  [ ! -e "$work/ib" ] || fail "an empty TDD: a refused init created something"
  for val in $'make\ttest' $'make\x01test'; do
    if [ "$sk" = feat ]; then
      run init feat "$work/ib/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "TDD=$val"
    else
      run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "TDD=$val"
    fi
    expect_error "TDD must be one line"
    [ ! -e "$work/ib" ] || fail "a control character: a refused init created something"
  done
done
# a newline is refused for every argument
run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' $'TDD=make\ntest'
expect_error "holds a newline"
# set refuses TDD: it is fixed for the run.
copy feat-old-normal.md tdd-set.md
run set "$f" TDD x
expect_usage
[[ "$out" == *"unknown field TDD"* ]] || fail "set took TDD"
same "$fx/feat-old-normal.md" "$f"
# the unknown field message names TDD
run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' 'Colour=red'
expect_usage
[[ "$out" == *"Humanize, TDD, Test paths, Tool rewrites, Move)"* ]] || fail "the field list lacks TDD, Test paths, Tool rewrites or Move"
ok

new_case "init: Test paths field"
# Test paths=<patterns> writes `- Test paths: <patterns>` after the TDD line, or
# where it would be; no field writes the same file as without it.
pats='e2e/ *.stories.ts **/mocks/**'
for sk in feat fix; do
  if [ "$sk" = feat ]; then
    init=("$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify')
  else
    init=(t r Branch=b Size=small 'Current phase=1 Assess')
  fi
  for tdd in off on; do
    command rm -rf -- "$work/ip" "$work/ip0"
    extra=()
    ln=12
    if [ "$tdd" = on ]; then extra=('TDD=make t') ln=13; fi
    run init "$sk" "$work/ip/feat-state.md" "${init[@]}" "Test paths=$pats" ${extra[@]+"${extra[@]}"}
    expect_ok ""
    run init "$sk" "$work/ip0/feat-state.md" "${init[@]}" ${extra[@]+"${extra[@]}"}
    expect_ok ""
    [ "$(sed -n "${ln}p" "$work/ip/feat-state.md")" = "- Test paths: $pats" ] || fail "$sk, TDD $tdd: no Test paths line at line $ln"
    [ "$(sed "${ln}d" "$work/ip/feat-state.md")" = "$(cat "$work/ip0/feat-state.md")" ] || fail "$sk, TDD $tdd: more than the Test paths line differs"
  done
  run init "$sk" "$work/ib/feat-state.md" "${init[@]}" 'Test paths='
  expect_error "Test paths needs a pattern"
  run init "$sk" "$work/ib/feat-state.md" "${init[@]}" $'Test paths=a/\tb/'
  expect_error "Test paths must be one line"
  [ ! -e "$work/ib" ] || fail "a refused init created something"
done
# set refuses it: it is fixed for the run.
copy feat-old-normal.md paths-set.md
run set "$f" 'Test paths' x
expect_usage
[[ "$out" == *"unknown field Test paths"* ]] || fail "set took Test paths"
same "$fx/feat-old-normal.md" "$f"
ok

new_case "init: Tool rewrites field"
# 'Tool rewrites=<list>' writes `- Tool rewrites: <list>` after the TDD line
# (after the last field before it without one); no field writes the same file
# as without it; a value that is no [..] list is refused.
for sk in feat fix; do
  for tdd in yes no; do
    for val in '[]' '[go.work.sum]' '[a.lock, dir/b c.sum, go.work.sum]'; do
      command rm -rf -- "$work/iw" "$work/iw0"
      extra=()
      if [ "$tdd" = yes ]; then extra=('TDD=make test'); fi
      if [ "$sk" = feat ]; then
        run init feat "$work/iw/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Tool rewrites=$val" ${extra[@]+"${extra[@]}"}
        expect_ok ""
        run init feat "$work/iw0/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' ${extra[@]+"${extra[@]}"}
      else
        run init fix "$work/iw/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "Tool rewrites=$val" ${extra[@]+"${extra[@]}"}
        expect_ok ""
        run init fix "$work/iw0/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' ${extra[@]+"${extra[@]}"}
      fi
      expect_ok ""
      ln=12
      if [ "$tdd" = yes ]; then
        ln=13
        [ "$(sed -n 12p "$work/iw/feat-state.md")" = "- TDD: make test" ] || fail "$sk $val: TDD line moved"
      fi
      [ "$(sed -n "${ln}p" "$work/iw/feat-state.md")" = "- Tool rewrites: $val" ] || fail "$sk $val: no Tool rewrites line at $ln"
      [ "$(sed "${ln}d" "$work/iw/feat-state.md")" = "$(cat "$work/iw0/feat-state.md")" ] || fail "$sk $val: more than that line differs"
      ! grep -q '^- Tool rewrites:' "$work/iw0/feat-state.md" || fail "a field without being given"
    done
  done
  for val in '' 'go.work.sum' '[go.work.sum' 'go.work.sum]' '['; do
    command rm -rf -- "$work/ib"
    if [ "$sk" = feat ]; then
      run init feat "$work/ib/feat-state.md" "$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify' "Tool rewrites=$val"
    else
      run init fix "$work/ib/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' "Tool rewrites=$val"
    fi
    expect_error "Tool rewrites must be a [..] list, not: $val"
    [ ! -e "$work/ib" ] || fail "$val: a refused init created something"
  done
done
# set refuses it: it is fixed for the run.
copy feat-old-normal.md rewrites-set.md
run set "$f" 'Tool rewrites' '[]'
expect_usage
[[ "$out" == *"unknown field Tool rewrites"* ]] || fail "set took Tool rewrites"
same "$fx/feat-old-normal.md" "$f"
ok

new_case "init: Move field"
# Move=ship writes `- Move: ship` last in the header; Move=auto writes the
# same file as no field; any other value is refused.
for sk in feat fix; do
  if [ "$sk" = feat ]; then
    init=("$fx/brief.md" Branch=b Size=small 'Current phase=2 Specify')
  else
    init=(t r Branch=b Size=small 'Current phase=1 Assess')
  fi
  command rm -rf -- "$work/im" "$work/im0" "$work/im1"
  run init "$sk" "$work/im/feat-state.md" "${init[@]}" 'Move=ship' 'Tool rewrites=[]'
  expect_ok ""
  run init "$sk" "$work/im0/feat-state.md" "${init[@]}" 'Tool rewrites=[]'
  expect_ok ""
  run init "$sk" "$work/im1/feat-state.md" "${init[@]}" 'Move=auto' 'Tool rewrites=[]'
  expect_ok ""
  [ "$(sed -n 13p "$work/im/feat-state.md")" = '- Move: ship' ] || fail "$sk: no Move line at line 13"
  [ "$(sed 13d "$work/im/feat-state.md")" = "$(cat "$work/im0/feat-state.md")" ] || fail "$sk: more than the Move line differs"
  same "$work/im0/feat-state.md" "$work/im1/feat-state.md"
  for val in '' on Ship 'ship now'; do
    run init "$sk" "$work/ib/feat-state.md" "${init[@]}" "Move=$val"
    expect_error "Move must be auto or ship, not: $val"
    [ ! -e "$work/ib" ] || fail "$val: a refused init created something"
  done
done
# set refuses it: it is fixed for the run.
copy feat-old-normal.md move-set.md
run set "$f" Move ship
expect_usage
[[ "$out" == *"unknown field Move"* ]] || fail "set took Move"
same "$fx/feat-old-normal.md" "$f"
ok

new_case "init fix: golden, defaults"
# shellcheck disable=SC2016
run init fix "$work/i2/feat-state.md" "It's broken" 'it crashes; then $(nothing) runs' \
  'Branch=fix-1-x' 'Size=not set' 'Current phase=1 Assess' 'Agents=none (every spawn is fresh)'
expect_ok ""
out="$(cat "$work/i2/feat-state.md")"
expect_file "$ex/init-fix.md"
ok

new_case "init: header field names equal the harness template's"
names() {
  # field names of the `- <Field>: ` lines of a header, Worktree included
  sed -n "$2" "$1" | while IFS= read -r l; do
    case "$l" in
      '- '*': '*)
        n="${l#- }"
        printf '%s\n' "${n%%:*}"
        case "$l" in *' Worktree: '*) printf 'Worktree\n' ;; esac
        ;;
    esac
  done
}
tmpl="$(names "$harness" '/^```markdown$/,/^## /p')"
# every field init can write: Humanize only with Humanize=on, Move only with
# Move=ship, TDD, Test paths and Tool rewrites only when given
run init fix "$work/i2h/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' Humanize=on 'TDD=make test' 'Test paths=e2e/' 'Tool rewrites=[]' Move=ship
expect_ok ""
init_names="$(names "$work/i2h/feat-state.md" '1,/^## /p')"
[ -n "$tmpl" ] || fail "no template in harness.md"
[ "$tmpl" = "$init_names" ] || fail "harness template fields: $(echo "$tmpl" | tr '\n' ,) init: $(echo "$init_names" | tr '\n' ,)"
ok

new_case "init refusals"
run init fix "$work/i2/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess'
expect_error "exists"
run init feat "$work/i3/feat-state.md" "$fx/fix-cycles.md" Branch=b Size=small 'Current phase=2 Specify'
expect_error "does not start with # Brief: <title>"
run init feat "$work/i3/feat-state.md" "$work/no-brief.md" Branch=b Size=small 'Current phase=2 Specify'
expect_error "cannot read"
run init fix "$work/i3/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' 'Colour=red'
expect_usage
run init fix "$work/i3/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess' 'Issue'
expect_usage
run init fix "$work/i3/feat-state.md" t r Branch=b 'Current phase=1 Assess'
expect_error "Size"
run init fix "$work/i3/feat-state.md" t r Size=small 'Current phase=1 Assess'
expect_error "Branch"
run init fix "$work/i3/feat-state.md" t r Branch=b Size=small
expect_error "Current phase"
run init fix "$work/i3/feat-state.md" t r Branch=b Size=huge 'Current phase=1 Assess'
expect_error "Size must be"
[ ! -e "$work/i3" ] || fail "a refused init created something"
ok

new_case "set: one field, nothing else"
copy feat-old-normal.md set.md
for c in "Size|medium|- Size: medium" \
  "Current phase|5 Tasks|- Current phase: 5 Tasks" \
  "Agents|specifier a1, planner a2, tasker a3 (for SendMessage)|- Agents: specifier a1, planner a2, tasker a3 (for SendMessage)" \
  "Issue|owner/repo#12|- Issue: owner/repo#12" \
  "Conventions|it's \`x\`; \$(no)|- Conventions: it's \`x\`; \$(no)" \
  "Allowed Spec Kit hooks|after_implement: x|- Allowed Spec Kit hooks: after_implement: x" \
  "Map|specs/map.md cap-2|- Map: specs/map.md cap-2" \
  "Branch|renamed|- Branch: renamed Worktree: /tmp/nowhere/old-normal" \
  "Worktree|/tmp/other wt|- Branch: renamed Worktree: /tmp/other wt" \
  "title|a new title|# /feat state: a new title"; do
  fld="${c%%|*}" rest="${c#*|}"
  command cp -f "$f" "$work/before"
  run set "$f" "$fld" "${rest%%|*}"
  expect_ok ""
  grep -qxF -- "${rest#*|}" "$f" || fail "$fld: no line ${rest#*|}"
  [ "$(diff "$work/before" "$f" | grep -c '^[<>]')" = 2 ] || fail "$fld: more than one line changed"
done
grep -qxF -- '- Size: large — the brief'\''s own size line, never the header'\''s' "$f" || fail "the brief's Size line changed"
grep -qxF -- '- [x] 4 Design review — a brief line shaped like a Log line' "$f" || fail "the brief changed"
ok

new_case "set: a field missing from an older file is inserted"
copy no-log.md missing.md
run set "$f" Issue '#4'
expect_ok ""
[ "$(sed -n 6p "$f")" = "- Issue: #4" ] || fail "Issue not after the last field line"
[ "$(sed -n 5p "$f")" = "- Current phase: 1 Assess" ] || fail "header reordered"
run set "$f" Agents none
expect_ok ""
[ "$(sed -n 7p "$f")" = "- Agents: none" ] || fail "Agents not inserted"
[ "$(sed -n 9p "$f")" = "## Report" ] || fail "the input section moved"
ok

new_case "set: refusals"
copy fix-cycles.md setr.md
run set "$f" Size huge
expect_error "Size must be"
run set "$f" Colour red
expect_usage
run set "$f" Size 'not set'
expect_ok ""
grep -qxF -- '- Size: not set' "$f" || fail "not set refused"
ok

new_case "log: order, sub-lines, final newline"
copy fix-cycles.md log.md
command cp -f "$f" "$work/before"
run log "$f" '- [x] 3 Test — verified' '    - a sub-line' '    - another' '- [!] tracker: error: x' '- [ ] 4 Code review'
expect_ok ""
[ "$(diff "$work/before" "$f" | grep -c '^<')" = 0 ] || fail "an earlier line changed"
[ "$(tail -n 5 "$f")" = "$(printf '%s\n' '- [x] 3 Test — verified' '    - a sub-line' '    - another' '- [!] tracker: error: x' '- [ ] 4 Code review')" ] || fail "lines not appended in order"
run log "$f" '    - follows the open line'
expect_ok ""
last="$(last_line "$f")"
[ "$last" = '    - follows the open line' ] || fail "sub-line after the Log's last line refused"
printf '%s' '- [x] no final newline' >>"$f"
run log "$f" '- [x] next'
expect_ok ""
[ "$(tail -n 2 "$f")" = "$(printf '%s\n' '- [x] no final newline' '- [x] next')" ] || fail "missing final newline not added"
ok

new_case "log: refusals write nothing"
copy fix-cycles.md logr.md
command cp -f "$f" "$work/before"
run log "$f" '- [x] fine' 'not a log line'
expect_error "argument 3: not a Log line"
run log "$f" '- [x] fine' '- [x]'
expect_error "argument 3: not a Log line"
run log "$f" '- [y] x'
expect_error "argument 2: not a Log line"
run log "$f" '  - two spaces'
expect_error "argument 2: not a Log line"
same "$work/before" "$f"
run init fix "$work/l2/feat-state.md" t r Branch=b Size=small 'Current phase=1 Assess'
run log "$work/l2/feat-state.md" '    - first'
expect_error "argument 2: sub-line with no Log line before it"
copy no-log.md nolog.md
run log "$f" '- [x] a'
expect_error "has no ## Log"
same "$fx/no-log.md" "$f"
ok

new_case "let-through: written, replaced, dropped"
copy fix-cycles.md lt.md
command cp -f "$f" "$work/before"
run let-through "$f"
expect_ok ""
same "$work/before" "$f"
run let-through "$f" 'tests/login_test.go:12: key-literal' "docs/it's a.md:3: url-credentials"
expect_ok ""
listing="- [x] secret scan — let through:
    - let through: tests/login_test.go:12: key-literal
    - let through: docs/it's a.md:3: url-credentials"
[ "$(cat "$f")" = "$(cat "$work/before")"$'\n'"$listing" ] || fail "the listing is not appended as is"
# replaced, at the end: the Log lines written since are kept
run log "$f" '- [x] 5 Ship — PR: blocked' '    - a sub-line'
expect_ok ""
run let-through "$f" 'b.go:1: key-literal'
expect_ok ""
[ "$(cat "$f")" = "$(cat "$work/before")"$'\n- [x] 5 Ship — PR: blocked\n    - a sub-line\n- [x] secret scan — let through:\n    - let through: b.go:1: key-literal' ] ||
  fail "the listing is not replaced"
run let-through "$f"
expect_ok ""
[ "$(cat "$f")" = "$(cat "$work/before")"$'\n- [x] 5 Ship — PR: blocked\n    - a sub-line' ] || fail "the listing is not dropped"
ok

new_case "let-through: nothing to drop writes nothing, only the Log is read, refusals"
# a listing-shaped line before the Log stays; with nothing to drop the file
# keeps its missing final newline
copy fix-cycles.md ltn.md
awk '/^## Log$/ { print "- [x] secret scan — let through:"; print "" } { print }' "$fx/fix-cycles.md" >"$f"
printf '%s' '- [x] no final newline' >>"$f"
command cp -f "$f" "$work/before"
run let-through "$f"
expect_ok ""
same "$work/before" "$f"
run let-through "$f" 'a.go:1: key-literal' 'no line number'
expect_error "argument 3: not <file>:<line>: <rule>"
run let-through "$f" $'a.go:1: key-literal\nb'
expect_error "argument 2 holds a newline"
run let-through
expect_usage
same "$work/before" "$f"
copy no-log.md ltnl.md
run let-through "$f"
expect_ok ""
run let-through "$f" 'a.go:1: key-literal'
expect_error "has no ## Log"
same "$fx/no-log.md" "$f"
run let-through "$fx/not-state.md"
expect_error "is not a state file"
ok

new_case "let-through: the queries answer as without the listing"
for c in "tagged-feat-old-big.md|7" "tagged-feat-011.md|7" "tagged-fix-10.md|4" "tagged-fix-22.md|4" \
  "fix-cycles.md|4" "feat-gates.md|7"; do
  file="${c%%|*}" phase="${c#*|}"
  copy "$file" ltq.md
  run let-through "$f" 'a.go:1: key-literal'
  expect_ok ""
  for q in phase2-mode cycle retry-used shipped-verdict refused-base "review-summary $phase"; do
    arg=()
    case "$q" in review-summary*) arg=("$phase") ;; esac
    run "${q% *}" "$fx/$file" ${arg[@]+"${arg[@]}"}
    want_rc="$rc" want="$out"
    run "${q% *}" "$f" ${arg[@]+"${arg[@]}"}
    if [ "$rc" != "$want_rc" ] || [ "$out" != "$want" ]; then fail "$q on $file: '$out', want '$want'"; fi
  done
done
ok

new_case "log: quotes, \$(…), backticks and ; appended byte for byte"
copy fix-cycles.md inj.md
# The command as the coordinator writes it: every argument single-quoted,
# a ' inside written '\''.
# shellcheck disable=SC2016
line='- [x] 4 Code review — rejected S1 (user: "it'\''s fine; $(touch '"$work"'/pwned1) `touch '"$work"'/pwned2`")'
cmd="bash '$script' log '$f' '- [x] 4 Code review — rejected S1 (user: \"it'\\''s fine; \$(touch $work/pwned1) \`touch $work/pwned2\`\")'"
rc=0
out="$(bash -c "$cmd" 2>"$work/stderr")" || rc=$?
[ ! -s "$work/stderr" ] || fail "stderr not empty"
expect_ok ""
[ "$(last_line "$f")" = "$line" ] || fail "line not appended as is"
[ ! -e "$work/pwned1" ] && [ ! -e "$work/pwned2" ] || fail "something ran"
ok

new_case "writes refuse a symlinked state file"
mkdir -p "$work/sl"
command cp -f "$fx/fix-cycles.md" "$work/sl/target.md"
ln -s "$work/sl/target.md" "$work/sl/feat-state.md"
ln -s "$work/sl/absent.md" "$work/sl/dangling.md"
run init fix "$work/sl/dangling.md" t r Branch=b Size=small 'Current phase=1 Assess'
expect_error "$work/sl/dangling.md is a symlink"
[ ! -e "$work/sl/absent.md" ] || fail "init wrote through a dangling symlink"
run set "$work/sl/feat-state.md" Size large
expect_error "$work/sl/feat-state.md is a symlink"
run log "$work/sl/feat-state.md" '- [x] x'
expect_error "is a symlink"
run let-through "$work/sl/feat-state.md" 'a.go:1: key-literal'
expect_error "is a symlink"
run restore-phase "$work/sl/feat-state.md"
expect_error "is a symlink"
same "$fx/fix-cycles.md" "$work/sl/target.md"
[ -L "$work/sl/feat-state.md" ] || fail "the symlink was replaced"
ok

new_case "restore-phase"
rp="$work/rp"
git init -q -b main "$rp"
mkdir -p "$rp/specs/x"
command cp -f "$fx/feat-soft-review.md" "$rp/specs/x/feat-state.md"
git -C "$rp" add specs
git -C "$rp" commit -q -m state
run set "$rp/specs/x/feat-state.md" 'Current phase' 'done (PR #5)'
run log "$rp/specs/x/feat-state.md" '- [x] move — 1111111 → 2222222 (PR #5): checks pass; not verified: none'
command cp -f "$rp/specs/x/feat-state.md" "$work/before"
in_dir="$rp/specs" run restore-phase x/feat-state.md
expect_ok ""
grep -qxF -- '- Current phase: 8 Ship' "$rp/specs/x/feat-state.md" || fail "phase not restored"
[ "$(diff "$work/before" "$rp/specs/x/feat-state.md" | grep -c '^[<>]')" = 2 ] || fail "more than the phase changed"
command cp -f "$rp/specs/x/feat-state.md" "$work/before"
run restore-phase "$rp/specs/x/feat-state.md"
expect_ok ""
same "$work/before" "$rp/specs/x/feat-state.md"
command cp -f "$fx/fix-cycles.md" "$rp/specs/x/new.md"
run restore-phase "$rp/specs/x/new.md"
expect_error "is not in HEAD"
printf '# /fix state: no phase\n\n## Log\n' >"$rp/specs/x/odd.md"
git -C "$rp" add specs/x/odd.md
git -C "$rp" commit -q -m odd
run restore-phase "$rp/specs/x/odd.md"
expect_error "has no Current phase: line"
mkdir -p "$work/nogit"
command cp -f "$fx/fix-cycles.md" "$work/nogit/feat-state.md"
run restore-phase "$work/nogit/feat-state.md"
expect_error "not in a git repo"
ok

# --- queries --------------------------------------------------------------------

new_case "cycle and retry-used"
for c in "fix-10-agents-report-files.md|after review fixes|no" \
  "fix-22-secret-scan-blocks.md|after review fixes|no" \
  "fix-cycles.md|retry|yes" \
  "fix-retry-before-back.md|first|no" \
  "fix-testmd/feat-state.md|first|no" \
  "feat-011-size-data.md|first|no"; do
  file="${c%%|*}" rest="${c#*|}"
  run cycle "$fx/$file"
  expect_ok "${rest%%|*}"
  run retry-used "$fx/$file"
  expect_ok "${rest#*|}"
done
# the ship fixes of /fix 5 count as review fixes, phase 4 skipped or not,
# since the latest back to only
for c in "fix-retry-before-back.md|no" "fix-cycles.md|yes"; do
  copy "${c%%|*}" cyc.md
  run log "$f" '- [x] 5 Ship [hard] — ship blocked: secret scan on a file'
  run cycle "$f"
  [ "$out" != 'after review fixes' ] || fail "${c%%|*}: a ship gate alone counts as review fixes"
  run log "$f" '- [x] 5 implementer — instructions → applied; checks: pass; not verified: none'
  run cycle "$f"
  expect_ok 'after review fixes'
  run retry-used "$f"
  expect_ok "${c#*|}"
  run log "$f" '- [x] back to 2 — again'
  run cycle "$f"
  expect_ok first
done
ok

new_case "shipped-verdict from each source"
run shipped-verdict "$fx/fix-10-agents-report-files.md"
expect_ok 'partial — ship with partial (user: "go on")'
run shipped-verdict "$fx/fix-22-secret-scan-blocks.md"
expect_ok "verified"
run shipped-verdict "$fx/fix-cycles.md"
expect_ok "failed"
run shipped-verdict "$fx/fix-retry-before-back.md"
expect_ok "partial"
run shipped-verdict "$fx/fix-testmd/feat-state.md"
expect_ok "verified (test.md)"
run shipped-verdict "$fx/feat-011-size-data.md"
expect_ok "none"
ok

new_case "phase2-mode"
for c in "feat-011-size-data.md|soft 4 closed" \
  "feat-old-normal.md|soft 4 open" \
  "feat-old-big.md|soft 3 closed" \
  "feat-soft-review.md|hard" \
  "fix-cycles.md|none"; do
  run phase2-mode "$fx/${c%%|*}"
  expect_ok "${c#*|}"
done
copy feat-old-big.md p2.md
printf '%s\n' '- [x] back to 2 — reworded' '- [x] 2 Specify — soft' >>"$f"
run phase2-mode "$f"
expect_ok "soft 3 open"
printf '%s\n' '- [x] 2 Specify — softly worded, neither word' >>"$f"
run phase2-mode "$f"
expect_ok "hard"
printf '%s\n' '- [!] 2 Specify — soft' >>"$f"
run set "$f" Size large
run phase2-mode "$f"
expect_ok "soft 3 open"
run set "$f" Size 'not set'
run phase2-mode "$f"
expect_error "no valid Size: line"
ok

new_case "phase2-mode: the gate passed"
# 3 on a small state whose gate 3 stopped (feat.3=hard): open, then closed
# once the gate is answered; 4 on a large state whose gate 3 merged.
copy feat-gates.md p2g.md
run phase2-mode "$f" 3
expect_ok "soft 3 open"
run phase2-mode "$f"
expect_ok "soft 4 open"
printf '%s\n' '    - answer: approved (user: "ok")' >>"$f"
run phase2-mode "$f" 3
expect_ok "soft 3 closed"
run phase2-mode "$fx/feat-gates-large.md" 4
expect_ok "soft 4 open"
run phase2-mode "$fx/feat-gates-large.md"
expect_ok "soft 3 closed"
# A gate other than 3 or 4, or a third argument: usage.
for g in 2 5 x '' 34; do
  run phase2-mode "$f" "$g"
  expect_usage
done
run phase2-mode "$f" 3 4
expect_usage
ok

new_case "refused-base"
run refused-base "$fx/feat-011-size-data.md"
expect_ok ""
copy feat-soft-review.md rb.md
sed '$d' "$fx/feat-soft-review.md" | sed '$d' >"$f"
run refused-base "$f"
expect_ok "0123456789abcdef0123"
run refused-base "$fx/feat-soft-review.md"
expect_ok ""
printf '%s\n' '- [x] move — stayed on 3333333, refused ABCDEF1 (user: "x")' >>"$f"
run refused-base "$f"
expect_ok ""
printf '%s\n' '- [x] move — stayed on 3333333, refused abc12 (user: "x")' >>"$f"
run refused-base "$f"
expect_ok ""
printf '%s\n' '- [x] move — stayed on 4444444, refused abcdef1234567 (user: "x")' '- [x] move — 4444444 → 5555555 (before 7 Code review): checks pass' >>"$f"
run refused-base "$f"
expect_ok "abcdef1234567"
ok

new_case "review-summary: golden outputs"
for c in "feat-011-size-data.md|7|rs-feat-011.txt" \
  "feat-soft-review.md|7|rs-feat-soft-review.txt" \
  "feat-old-big.md|7|rs-feat-old-big.txt" \
  "fix-10-agents-report-files.md|4|rs-fix-10.txt" \
  "fix-22-secret-scan-blocks.md|4|rs-fix-22.txt"; do
  file="${c%%|*}" rest="${c#*|}"
  run review-summary "$fx/$file" "${rest%%|*}"
  expect_rc 0
  expect_file "$ex/${rest#*|}"
done
ok

new_case "review-summary: groups, prefixes, none picked"
copy feat-old-big.md rs.md
printf '%s\n' '- [x] back to 7 — again' \
  '- [x] 7 Code review — hard gate: none picked; rejected B5 (user: "leave it, it'\''s fine"), C2 (as recommended)' \
  '    - B5 a.sh:1 — x — rec: user (why)' \
  '    - C2 b.sh:2 — y — rec: skip (churn)' >>"$f"
run review-summary "$f" 7
expect_rc 0
expect_out "$(printf '%s\n' "**Applied without asking (reviewer's recommendation)**" '- none' '**Picked by the user**' '- none' \
  '**Not applied**' '- B5 a.sh:1 — x — rejected (user: "leave it, it'\''s fine")' '- C2 b.sh:2 — y — rejected (as recommended)')"
printf '%s\n' '- [x] 7 Code review — ship go-ahead (user: "ok")' >>"$f"
run review-summary "$f" 7
[ "$(printf '%s\n' "$out" | tail -n 1)" = '**Ship go-ahead**: (user: "ok")' ] || fail "no go-ahead line"
run review-summary "$f" 4
expect_ok "Code review was skipped."
ok

new_case "review-summary: a performance number with no command stops at its segment"
copy feat-old-big.md rsp.md
printf '%s\n' '- [x] back to 7 — again' \
  '- [x] 7 Code review — hard gate: picked P1, P2' \
  '    - P1 f:2 — slow — rec: fix (hot loop)' \
  '    - P2 g:3 — slower — rec: fix (alloc)' \
  '- [x] 7 review fixes — P1 → applied, P2 → applied; performance: P1: 10ms → 5ms, P2: 8ms → 2ms; checks: lint ok — not verified: none' >>"$f"
run review-summary "$f" 7
expect_rc 0
expect_out "$(printf '%s\n' "**Applied without asking (reviewer's recommendation)**" '- none' '**Picked by the user**' \
  '- P1 f:2 — slow — 10ms → 5ms' '- P2 g:3 — slower — 8ms → 2ms' '**Not applied**' '- none')"
ok

new_case "review-summary: skipped review, no ## Log"
run review-summary "$fx/feat-old-normal.md" 7
expect_ok "Code review was skipped."
run review-summary "$fx/no-log.md" 4
expect_error "has no ## Log"
ok

# --- tagged gate lines (step.sh's Log lines) -----------------------------------

# Each tagged-*.md is a copy of an untagged fixture written the way step.sh
# writes: tagged gate lines, answer: and outcome: sub-lines, wrote: facts.
# Every query must answer on the copy as on the original.
tagged_pairs=(
  "feat-011-size-data.md|tagged-feat-011.md|7"
  "feat-old-big.md|tagged-feat-old-big.md|7"
  "feat-old-normal.md|tagged-feat-old-normal.md|7"
  "feat-soft-review.md|tagged-feat-soft-review.md|7"
  "fix-10-agents-report-files.md|tagged-fix-10.md|4"
  "fix-22-secret-scan-blocks.md|tagged-fix-22.md|4"
  "fix-cycles.md|tagged-fix-cycles.md|4"
  "fix-retry-before-back.md|tagged-fix-retry-before-back.md|4"
)

new_case "tagged copies: every query answers as on the original"
for c in "${tagged_pairs[@]}"; do
  orig="${c%%|*}" rest="${c#*|}"
  tagged="${rest%%|*}" phase="${rest#*|}"
  for q in phase2-mode cycle retry-used shipped-verdict refused-base; do
    run "$q" "$fx/$orig"
    want_rc="$rc" want="$out"
    run "$q" "$fx/$tagged"
    if [ "$rc" != "$want_rc" ] || [ "$out" != "$want" ]; then
      fail "$q on $tagged: '$out', want '$want' (as $orig)"
    fi
  done
  run review-summary "$fx/$orig" "$phase"
  want="$out"
  run review-summary "$fx/$tagged" "$phase"
  expect_rc 0
  [ "$out" = "$want" ] || fail "review-summary on $tagged differs from $orig"
done
ok

new_case "tagged: a soft phase 2 with an override: hard sub-line reads hard"
copy tagged-feat-old-normal.md ov.md
run phase2-mode "$f"
expect_ok "soft 4 open"
sed '/^    - Requirements: 3 FRs$/a\
    - override: hard — the user wants to read the spec' "$fx/tagged-feat-old-normal.md" >"$f"
run phase2-mode "$f"
expect_ok "hard"
ok

new_case "tagged: an override after a record that follows the soft gate still reads hard"
copy tagged-feat-old-normal.md ov2.md
sed '/^    - Requirements: 3 FRs$/a\
- [x] size medium — was normal (user)\
    - override: hard — the user wants to read the spec' "$fx/tagged-feat-old-normal.md" >"$f"
run phase2-mode "$f"
expect_ok "hard"
ok

new_case "tagged: gate G passes when answered, not when the answer is stop"
copy tagged-feat-old-normal.md g.md
printf '%s\n' '    - answer: stop (user: "later")' >>"$f"
run phase2-mode "$f"
expect_ok "soft 4 open"
copy tagged-feat-old-normal.md g.md
printf '%s\n' '- [!] step: step: error: boom' '    - answer: approved (user: "ok")' >>"$f"
run phase2-mode "$f"
expect_ok "soft 4 closed"
copy tagged-feat-old-normal.md g.md
printf '%s\n' '- [x] 4 Design review [soft] — auto-applied D1' >>"$f"
run phase2-mode "$f"
expect_ok "soft 4 closed"
copy tagged-feat-old-normal.md g.md
printf '%s\n' '- [!] 2 Specify — unparsable: 2-specify-2.md: line 4 (Stories); reformat 1 of 1' >>"$f"
run phase2-mode "$f"
expect_ok "soft 4 open"
ok

new_case "tagged: dropped ids left out, wrote: and answer: sub-lines are no findings"
copy tagged-feat-old-big.md dr.md
printf '%s\n' '- [x] back to 7 — again' \
  '- [x] 7 Code review [hard] — 3 findings to pick' \
  '    - P1 f.sh:2 — slow — rec: apply' \
  '    - C1 f.sh:2 — cut the loop — rec: apply' \
  '    - R1 g.sh:3 — rename — rec: apply' \
  '    - dropped: P1 (cut by C1)' \
  '    - wrote: f.sh' \
  '    - override: hard — want to see it' \
  '- [!] step: step: error: boom' \
  '    - answer: picked C1, R1 (user: "ok")' \
  '    - outcome: picked P1, C1, R1' >>"$f"
run review-summary "$f" 7
expect_rc 0
expect_file "$ex/rs-tagged-dropped.txt"
ok

new_case "tagged: decided: sub-lines print once, in their own group, a reverted one marked"
copy tagged-feat-old-big.md dc.md
printf '%s\n' '- [x] back to 7 — again' \
  '- [x] 7 Code review [soft] — auto-applied B1, S1, S2, W1; skipped R1 (reviewer: "churn")' \
  '    - B1 src/a.sh:3 — off by one — rec: apply' \
  '    - S1 src/b.sh — token logged' \
  '    - S2 src/c.sh — secret in argv' \
  '    - R1 src/d.sh:2 — rename — rec: user skip (churn)' \
  '    - W1 docs/x.md:4 — "Seamlessly": filler — rec: user apply (the wording is the author'\''s voice)' \
  '    - decided: S2 src/c.sh — secret in argv — fixed' \
  '    - decided: R1 Readability — judgement — left — churn' \
  '    - decided: W1 Prose — judgement — fixed — the wording is the author'\''s voice' \
  '- [x] 7 review fixes — B1 → applied, S1 → applied, S2 → applied, W1 → reverted (breaks the heading anchor); checks: lint ok — not verified: none' >>"$f"
run review-summary "$f" 7
expect_rc 0
expect_file "$ex/rs-tagged-decided.txt"
ok

# --- design notes (step.sh's notes entries and note shown: sub-lines) ------------

# rs_group: GRP = the Decided group's lines, OTHER = the output without the group
rs_group() {
  GRP="$(awk '/^\*\*/{on = ($0 == "**Decided without asking**"); next} on' <<<"$out")"
  OTHER="$(awk '/^\*\*/{on = ($0 == "**Decided without asking**")} !on' <<<"$out")"
}
# notes_state <name> <line>...: tagged-feat-old-big.md with a soft code review
# holding one decided: line, then these Log lines; sets $f
REVIEW_L=('- [x] back to 7 — again'
  '- [x] 7 Code review [soft] — auto-applied B1; skipped R1 (reviewer: "churn")'
  '    - B1 src/a.sh:3 — off by one — rec: apply'
  '    - R1 src/d.sh:2 — rename — rec: user skip (churn)'
  '    - decided: R1 Readability — judgement — left — churn'
  '- [x] 7 review fixes — B1 → applied; checks: lint ok — not verified: none')
R1_LINE='- R1 Readability — judgement — left — churn'
notes_state() {
  copy tagged-feat-old-big.md "$1"
  shift
  printf '%s\n' "$@" >>"$f"
}

new_case "notes: listed after the decisions, once each, with their source"
notes_state n1.md '- [x] 6 notes — US1: 2' '    - note: a — b — c' '    - note: same text' \
  '- [x] 6 notes — US2: 2' '    - note: same text' '    - note: d' "${REVIEW_L[@]}" \
  '- [x] 7 notes — review fixes: 2' '    - note: e' '    - note: d'
run review-summary "$f" 7
expect_rc 0
rs_group
# shellcheck disable=SC2016 # code spans
[ "$GRP" = "$(printf '%s\n' "$R1_LINE" '- US1 — note: `a — b — c`' '- US1 — note: `same text`' \
  '- US2 — note: `d`' '- review fixes — note: `e`')" ] || fail "the Decided group"
[ "$(grep -cF '**Decided without asking**' <<<"$out")" = 1 ] || fail "not one group"
want="$OTHER"
notes_state n1b.md "${REVIEW_L[@]}"
run review-summary "$f" 7
rs_group
[ "$GRP" = "$R1_LINE" ] || fail "the group without notes"
[ "$OTHER" = "$want" ] || fail "the notes changed another group"
ok

new_case "notes: the group is printed with notes alone"
notes_state n2.md '- [x] 6 notes — US1: 1' '    - note: a' '- [x] back to 7 — again' \
  '- [x] 7 Code review [soft] — auto-applied none'
run review-summary "$f" 7
expect_rc 0
# shellcheck disable=SC2016 # code spans
expect_out "$(printf '%s\n' "**Applied without asking (reviewer's recommendation)**" '- none' \
  '**Decided without asking**' '- US1 — note: `a`' '**Picked by the user**' '- none' '**Not applied**' '- none')"
ok

new_case "notes: one a gate showed is never listed, before or after it"
notes_state n3.md '- [x] 6 notes — US1: 2' '    - note: early' '    - note: kept' \
  '- [x] 6 Implement [hard] — US1: checks fail after retry: x' '    - note shown: early' '    - note shown: at the gate' \
  '    - answer: changed (user: "x")' \
  '- [x] 6 notes — US1: 1' '    - note: at the gate' "${REVIEW_L[@]}"
run review-summary "$f" 7
rs_group
# shellcheck disable=SC2016 # code spans
[ "$GRP" = "$(printf '%s\n' "$R1_LINE" '- US1 — note: `kept`')" ] || fail "the Decided group"
ok

new_case "notes: back to a phase drops none"
for k in 6 7; do
  notes_state n4.md '- [x] 6 notes — US1: 2' '    - note: a' '    - note: b' \
    "${REVIEW_L[@]}" '- [x] 7 notes — review fixes: 1' '    - note: c' \
    '- [x] 8 Ship [hard] — ship blocked' "    - answer: back to $k (user: \"again\")" \
    '- [x] 6 notes — US1: 1' '    - note: b' \
    '- [x] 7 Code review [soft] — auto-applied none'
  run review-summary "$f" 7
  rs_group
  # shellcheck disable=SC2016 # code spans
  [ "$GRP" = "$(printf '%s\n' '- US1 — note: `a`' '- US1 — note: `b`' '- review fixes — note: `c`')" ] || fail "back to $k: the Decided group"
done
ok

new_case "notes: the text is inert, the lines after it unchanged"
# shellcheck disable=SC2016 # the text is literal on purpose
notes_state n5.md '- [x] 6 notes — US1: 2' '    - note: `x` <!-- fixes #12 @name `' '    - note: after' "${REVIEW_L[@]}"
run review-summary "$f" 7
rs_group
# shellcheck disable=SC2016 # code spans
[ "$GRP" = "$(printf '%s\n' "$R1_LINE" "- US1 — note: \`'x' <!-- fixes #12 @name '\`" '- US1 — note: `after`')" ] || fail "the Decided group"
ok

new_case "notes: sub-lines read as neither a finding, an answer nor a decision"
notes_state n6.md '- [x] 6 notes — US1: 3' '    - note: answer: approved (user: "x")' \
  '    - note: decided: B9 Bugs — judgement — fixed' '    - note: note shown: z' "${REVIEW_L[@]}" \
  '- [x] 7 notes — review fixes: 1' '    - note: dropped: B1 (cut by C1)'
run review-summary "$f" 7
grep -qxF -- '- B1 src/a.sh:3 — off by one' <<<"$out" || fail "a note dropped a finding"
rs_group
[ "$(grep -c ' — note: `' <<<"$GRP")" = 4 ] || fail "not four notes"
ok

new_case "notes: code review skipped"
copy feat-old-normal.md n7.md
printf '%s\n' '- [x] 6 notes — US1: 1' '    - note: a' >>"$f"
run review-summary "$f" 7
# shellcheck disable=SC2016 # code spans
expect_ok "$(printf '%s\n' 'Code review was skipped.' '' '**Decided without asking**' '- US1 — note: `a`')"
printf '%s\n' '- [x] 6 Implement [hard] — US2: large' '    - note shown: a' >>"$f"
run review-summary "$f" 7
expect_ok 'Code review was skipped.'
ok

new_case "notes: a security bug gives the source and the count only"
copy fix-cycles.md n8.md
printf '%s\n' '- [x] 4 notes — review fixes: 2 (security bug: text not logged)' \
  '- [x] 4 implementer [hard] — design problem' '    - notes shown: 1 (security bug: text not logged)' \
  '    - answer: back to 4 (user: "x")' \
  '- [x] 4 notes — review fixes: 1 (security bug: text not logged)' >>"$f"
run review-summary "$f" 4
expect_rc 0
rs_group
[ "$GRP" = "$(printf '%s\n' \
  '- review fixes — 2 notes (security bug: text not published)' \
  '- review fixes — 1 note (security bug: text not published)')" ] || fail "the counts"
ok

new_case "redact-notes: the notes' text only, once, then read as counts"
copy fix-cycles.md n9.md
# a line of the report above the Log that looks like a note stays
sed -i '0,/^## Log$/s/^## Log$/    - note: in the report\n\n## Log/' "$f"
printf '%s\n' '- [x] 4 notes — review fixes: 2' '    - note: SECRET1' '    - note: SECRET2' \
  '- [x] 4 implementer [hard] — design problem' '    - note shown: SECRET3' \
  '    - answer: back to 2 (user: "note: mine")' '- [x] back to 2 — note: mine' >>"$f"
# the fixture's own "back to 1" words go too (FR-026)
sed -E -e '/SECRET/s/SECRET[0-9]/(security bug: text removed)/' \
  -e 's/^(- \[x\] back to 1 — ).*$/\1(security bug: text removed)/' "$f" >"$work/want.md"
run redact-notes "$f"
expect_ok ''
same "$work/want.md" "$f"
run redact-notes "$f"
expect_ok ''
same "$work/want.md" "$f"
run review-summary "$f" 4
grep -qxF -- '- review fixes — 2 notes (security bug: text not published)' <<<"$out" || fail "the redacted entry is not a count"
! grep -qF 'text removed' <<<"$out" || fail "a redacted line is listed"
run redact-notes "$fx/no-log.md"
expect_error 'has no ## Log'
run redact-notes "$f" x
expect_usage
ln -s "$f" "$work/c/n9-link.md"
run redact-notes "$work/c/n9-link.md"
expect_error 'is a symlink'
ok

# --- what /fix's assessment decided (the entries of phase 1) ---------------------

# fix_notes <name> <line>...: fix-cycles.md with these Log lines, then a soft
# code review holding one decided: line; GRP = its PR body's Decided group
FIX_REVIEW=('- [x] 4 Code review [soft] — auto-applied B1; skipped R1 (reviewer: "churn")'
  '    - B1 src/a.sh:3 — off by one — rec: apply'
  '    - R1 src/d.sh:2 — rename — rec: user skip (churn)'
  '    - decided: R1 Readability — judgement — left — churn')
fix_notes() {
  copy fix-cycles.md "$1"
  shift
  printf '%s\n' "$@" "${FIX_REVIEW[@]}" >>"$f"
  run review-summary "$f" 4
  expect_rc 0
  rs_group
}
# group <line>...: the Decided group is the review's decision, then these lines
group() { [ "$GRP" = "$(printf '%s\n' "$R1_LINE" "$@")" ] || fail "the Decided group, want: $*"; }
A_X='assumption: x → y — why: z'
# shellcheck disable=SC2016 # code spans
A_X_PR='- assessment — assumption: `x → y — why: z`'
PASSED='- [x] 1 Assess [soft] — gate: valid; risk area none; performance bug no; assumptions: 1'

new_case "assessment: the four kinds, once each, after the decisions"
fix_notes a1.md '- [x] 1 notes — assessment: 5' "    - note: $A_X" \
  "    - note: question: q? → a — why: the assessor's recommendation" \
  '    - note: remediation: use < — why: smaller' '    - note: behaviour change: the page: grows' "    - note: $A_X" "$PASSED" \
  '- [x] 4 notes — review fixes: 2' '    - note: design' '    - note: question: not of phase 1'
# shellcheck disable=SC2016 # code spans
group "$A_X_PR" "- assessment — question: \`q? → a — why: the assessor's recommendation\`" \
  '- assessment — remediation: `use < — why: smaller`' '- assessment — behaviour change: `the page: grows`' \
  '- review fixes — note: `design`' '- review fixes — note: `question: not of phase 1`'
want="$OTHER"
fix_notes a1b.md
group
[ "$OTHER" = "$want" ] || fail "the entries changed another group"
ok

new_case "assessment: a text a gate showed is not listed, before and after it"
fix_notes a2.md '- [x] 1 notes — assessment: 1' "    - note: $A_X" "$PASSED" \
  '    - override: hard — let me see' "    - note shown: $A_X" '    - answer: approved (user: "ok")'
group
fix_notes a2b.md '- [x] 1 Assess [hard] — confidence medium' "    - note shown: $A_X" '    - answer: approved (user: "ok")' \
  '- [x] 1 notes — assessment: 1' "    - note: $A_X"
group
ok

new_case "assessment: only the entries after the latest back to 1"
fix_notes a3.md '- [x] 1 notes — assessment: 2' "    - note: $A_X" '    - note: assumption: old → gone — why: z' "$PASSED" \
  '- [x] 4 notes — review fixes: 1' '    - note: design' \
  '- [x] 4 implementer [hard] — design problem' '    - answer: back to 1 (user: "again")' '- [x] back to 1 — again' \
  '- [x] 1 notes — assessment: 1' "    - note: $A_X" "$PASSED"
# shellcheck disable=SC2016 # code spans
group '- review fixes — note: `design`' "$A_X_PR"
for k in 2 3; do
  fix_notes a3b.md '- [x] 1 notes — assessment: 1' "    - note: $A_X" "$PASSED" \
    '- [x] 3 Test [hard] — partial: x' "    - answer: back to $k (user: \"again\")" "- [x] back to $k — again"
  group "$A_X_PR"
done
ok

# what a gate showed counts since the latest "back to 1" for the assessment's
# entries, and for the whole run for a design note
new_case "assessment: shown at a gate, back to 1, repeated and passed: listed once"
again=('    - answer: back to 1 (user: "again")' '- [x] back to 1 — again')
new_pass=('- [x] 1 notes — assessment: 1' "    - note: $A_X" "$PASSED")
fix_notes a4.md '- [x] 1 Assess [hard] — confidence medium' "    - note shown: $A_X" "${again[@]}" "${new_pass[@]}"
group "$A_X_PR"
fix_notes a4b.md "${new_pass[@]}" '    - override: hard — wrong' "    - note shown: $A_X" "${again[@]}" "${new_pass[@]}"
group "$A_X_PR"
fix_notes a4c.md '- [x] 4 notes — review fixes: 1' '    - note: design' \
  '- [x] 4 implementer [hard] — design problem' '    - note shown: design' "${again[@]}" "${new_pass[@]}"
group "$A_X_PR"
fix_notes a4d.md '- [x] 1 Assess [hard] — confidence medium' "    - note shown: $A_X" "${again[@]}" "${new_pass[@]}" \
  '    - override: hard — let me see' "    - note shown: $A_X" '    - answer: approved (user: "ok")'
group
ok

new_case "assessment: the text is inert, the lines after it unchanged"
# shellcheck disable=SC2016 # the text is literal on purpose
fix_notes a5.md '- [x] 1 notes — assessment: 2' '    - note: assumption: `x` <!-- → fixes #12 — why: @name `' "    - note: $A_X" "$PASSED"
group "- assessment — assumption: \`'x' <!-- → fixes #12 — why: @name '\`" "$A_X_PR"
ok

new_case "assessment: code review skipped"
copy fix-cycles.md a6.md
printf '%s\n' "${new_pass[@]}" '- [x] skip 4 — tiny' >>"$f"
sed -i '/Code review/d' "$f"
run review-summary "$f" 4
expect_ok "$(printf '%s\n' 'Code review was skipped.' '' '**Decided without asking**' "$A_X_PR")"
ok

new_case "assessment: a security bug lists nothing of it"
SEC_GATE=('- [x] 1 Assess [hard] — security risk area' '    - notes shown: 1 (security bug: text not logged)'
  '    - answer: approved (user: "(security bug: text not logged)")' '    - passed: gate: valid; risk area security; performance bug no'
  '- [x] 1 Assess — assumptions: 1, answers: 0 (security bug: text not logged)')
fix_notes a7.md "${SEC_GATE[@]}"
group
fix_notes a7b.md "${new_pass[@]}" "${again[@]}" "${SEC_GATE[@]}"
run redact-notes "$f"
run review-summary "$f" 4
rs_group
group
ok

new_case "redact-notes: the assessment's texts and the user's words, each line's head kept"
copy fix-cycles.md r1.md
sed -i 's/^- \[x\] back to 1 — .*$/- [x] back to 1 — SECRET/' "$f"
printf '%s\n' '- [x] 1 notes — assessment: 1' '    - note: SECRET' "$PASSED" \
  '- [x] 1 Assess — no issue (user: "SECRET")' \
  '    - override: hard — SECRET' '    - note shown: SECRET' '    - answer: approved (user: "SECRET")' \
  '    - passed: gate: valid; risk area none; performance bug no' \
  '- [x] 1 Assess — approved: bash tests/a.sh' '- [x] 1 Assess — assumption: SECRET' '- [x] 1 Assess — answer: SECRET' \
  '- [x] 2 implementer — not verified: none' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' \
  '    - override: hard — another phase' '    - answer: back to 1 (user: "SECRET")' '- [x] back to 1 — SECRET' \
  '- [x] 1 Assess [hard] — confidence medium' '    - answer: size small (user: "SECRET")' \
  '- [x] 2 Fix [hard] — deviations' '    - answer: approved (user: "kept, back to 1 (user: "x")")' \
  '- [x] 4 Code review [hard] — B1 need you' '    - answer: picked B1 (user: "kept")' '    - outcome: picked B1' \
  '- [x] 4 implementer [hard] — design problem' '    - answer: back to 2 (user: "kept")' '- [x] back to 2 — kept' \
  '- [x] 4 implementer [hard] — design problem' '    - answer: back to 1 (user: "SECRET")' '- [x] back to 1 — SECRET' \
  '- [x] 1 Assess [hard] — confidence medium' '    - answer: back to 1 (user: "SECRET")' '- [x] back to 1 — SECRET' \
  '- [x] 1 Assess — no issue (security advisory)' >>"$f"
# the words as a user types them: quotes and the form itself in them
sed 's/SECRET/(security bug: text removed)/' "$f" >"$work/want.md"
# shellcheck disable=SC2016 # the words are literal on purpose
sed -i 's/SECRET/a — "b" (user: "c") `d`/' "$f"
# read_as: what the queries answer on $f
read_as() { for q in cycle retry-used shipped-verdict; do run "$q" "$f"; printf '%s\n' "$q $rc $out"; done; }
before="$(read_as)"
run redact-notes "$f"
expect_ok ''
same "$work/want.md" "$f"
[ "$(read_as)" = "$before" ] || fail "a query answers otherwise once redacted"
run redact-notes "$f"
expect_ok ''
same "$work/want.md" "$f"
ok

new_case "redact-notes: the gaps' texts, their kind kept, and the commands approved at the test"
copy fix-cycles.md rg.md
sed -i 's/^- \[x\] back to 1 — .*$/- [x] back to 1 — SECRET/' "$f"
printf '%s\n' '- [x] 3 Test [hard] — partial: 3 gaps (1 can'\''t run here, 1 needs approval, 1 regression); regression: 1' \
  "    - gap: can't run here: SECRET" '    - gap accepted: needs approval: SECRET' '    - gap: regression: SECRET' '    - gap: SECRET' \
  '    - answer: changed (user: "SECRET")' '- [x] 3 Test — approved: SECRET' \
  '- [x] 3 Test — approved: 2 (security bug: text not logged)' \
  '    - gaps: 1 regression; items none (security bug: text not logged)' '- [x] back to 1 — SECRET' \
  '- [x] 3 Test [soft] — verified' '    - override: hard — SECRET' \
  '    - answer: back to 3 (user: "SECRET")' '- [x] back to 3 — SECRET' \
  '- [x] 3 Test [hard] — unaccounted items: a; verdict: verified' '    - answer: approved (user: "SECRET")' \
  '- [x] 3 Test — unaccounted: a (user: "SECRET")' \
  '- [x] 3 Test [hard] — failed: x' '    - answer: back to 2 (user: "SECRET")' '- [x] back to 2 — SECRET' \
  '- [x] 4 implementer [hard] — design problem' '    - answer: back to 3 (user: "kept")' '- [x] back to 3 — kept' >>"$f"
sed 's/SECRET/(security bug: text removed)/' "$f" >"$work/want.md"
# shellcheck disable=SC2016 # the words are literal on purpose
sed -i 's/SECRET/item 1 — a: b, `make c`: gap: d/' "$f"
for i in 1 2; do
  run redact-notes "$f"
  expect_ok ''
  same "$work/want.md" "$f"
done
ok

new_case "tagged: answer: ship with partial is the shipped verdict"
copy tagged-fix-retry-before-back.md sw.md
# shellcheck disable=SC2016 # the words are literal on purpose
printf '%s\n' '    - answer: ship with partial (user: "it'\''s fine; $(x) `y`")' >>"$f"
run shipped-verdict "$f"
# shellcheck disable=SC2016 # the words are literal on purpose
expect_ok 'partial — ship with partial (user: "it'\''s fine; $(x) `y`")'
printf '%s\n' '- [x] back to 2 — redo' >>"$f"
run shipped-verdict "$f"
expect_ok 'none'
ok

# tests_log <file> <Log line>...: a /fix state file whose Log ends with them; f = it
tests_log() {
  copy tagged-fix-22.md "$1"
  sed -i '/^## Log$/q' "$f"
  shift
  printf '%s\n' '' '- [x] 0 Setup — slug b' '- [x] 2 Fix [soft] — applied; no deviations; checks pass' "$@" >>"$f"
}
SOFT1=("- [x] 3 Test [soft] — partial: 1 gap (1 can't run here)" "    - gap: can't run here: item 1 — a live run, no token here")

new_case "test-gaps: the last test's gaps, their item number left out"
# shellcheck disable=SC2016 # the backticks are the gap's, not a command
tests_log tg.md '- [x] 3 Test [hard] — partial: 2 gaps (1 can'\''t run here, 1 needs approval); needs approval: 1' \
  "    - gap: can't run here: symptom not checked after the fix — no device" \
  '    - gap: needs approval: item 12 — the suite, once `make up` runs: item 3 — x' \
  '    - answer: ship with partial (user: "fine")'
run test-gaps "$f"
# shellcheck disable=SC2016 # the backticks are the gap's, not a command
expect_ok "gap: can't run here: symptom not checked after the fix — no device
gap: needs approval: the suite, once \`make up\` runs: item 3 — x"
# a later soft line, untagged entries after it: its gaps alone
printf '%s\n' '- [x] 4 implementer — not verified: none' "${SOFT1[@]}" \
  '- [x] 4 implementer — not verified:' '    - gap: regression: x → y → z' '- [x] 5 Ship' >>"$f"
run test-gaps "$f"
expect_ok "gap: can't run here: a live run, no token here"
printf '%s\n' '- [x] back to 3 — again' >>"$f"
run test-gaps "$f"
expect_ok "gap: can't run here: a live run, no token here"
printf '%s\n' '- [x] back to 2 — again' >>"$f"
run test-gaps "$f"
expect_ok ''
ok

new_case "test-gaps: an accepted gap; a security bug's counts"
tests_log ts.md "- [x] 3 Test [soft] — partial: 2 gaps (1 can't run here, 1 needs approval)" \
  "    - gap: can't run here: a live run" '    - gap accepted: needs approval: item 2 — the suite'
run test-gaps "$f"
expect_ok "gap: can't run here: a live run
gap: needs approval: the suite"
for v in none '1, 3'; do
  tests_log ts.md "- [x] 3 Test [hard] — partial: 13 gaps (12 can't run here, 1 regression); regression: 1" \
    "    - gaps: 12 can't run here, 1 regression; items $v (security bug: text not logged)" '    - answer: ship with partial (user: "ok")'
  run test-gaps "$f"
  expect_ok "count: can't run here: 12 (security bug: text not published)
count: regression: 1 (security bug: text not published)"
done
for v in "1 can't run here" "0 regression; items 1 (security bug: text not logged)" "1 SECRET; items 1 (security bug: text not logged)" \
  "1 regression, ; items 1 (security bug: text not logged)"; do
  tests_log ts.md '- [x] 3 Test [soft] — verified' "    - gaps: $v"
  run test-gaps "$f"
  expect_error "the last test's gap counts do not parse"
done
ok

new_case "test-gaps: none, and a line that is no gap"
tests_log tn.md '- [x] 3 Test [soft] — verified' '- [x] 5 Ship'
run test-gaps "$f"
expect_ok ''
run test-gaps "$fx/fix-10-agents-report-files.md"
expect_ok ''
printf '%s\n' "${SOFT1[0]}" '    - gap: a live run' >>"$f"
run test-gaps "$f"
expect_error 'a gap of the last test does not parse'
# a partial logged before the gaps were; a failed may list none
run test-gaps "$fx/tagged-fix-10.md"
expect_error 'the last test is partial and the Log lists no gap'
tests_log tn.md '- [x] 3 Test [hard] — failed: x' '    - answer: ship with failed (user: "ok")'
run test-gaps "$f"
expect_ok ''
run test-gaps
expect_usage
ok

new_case "shipped-verdict: a partial nobody was asked about, and the others"
tests_log sv.md "${SOFT1[@]}" '- [x] 5 Ship'
run shipped-verdict "$f"
expect_ok 'partial — not asked'
printf '%s\n' '- [x] back to 4 — again' >>"$f"
run shipped-verdict "$f"
expect_ok 'partial — not asked'
tests_log sv.md "${SOFT1[@]}" '    - override: hard — a look first' '    - answer: ship with partial (user: "ok")'
run shipped-verdict "$f"
expect_ok 'partial — ship with partial (user: "ok")'
# an approved gate right before: the user was asked something
tests_log sv.md '- [x] 3 Test [hard] — unaccounted items: live run; verdict: partial' '    - answer: approved (user: "ok")' \
  '- [x] 3 Test — unaccounted: live run (user: "ok")' "${SOFT1[@]}"
run shipped-verdict "$f"
expect_ok 'partial'
# only the last test counts: an accepted partial, then verified
tests_log sv.md '- [x] 3 Test [hard] — partial: 1 gap (1 needs approval); needs approval: 1' '    - gap: needs approval: x' \
  '    - answer: ship with partial (user: "ok")' '- [x] 3 Test [soft] — verified'
run shipped-verdict "$f"
expect_ok 'verified'
tests_log sv.md '- [x] 3 Test [hard] — partial: 1 gap (1 needs approval); needs approval: 1' '    - gap: needs approval: x' \
  '    - answer: ship with partial (user: "ok")' '- [x] 3 Test [hard] — gates: hard; verdict: verified' '    - answer: approved (user: "go")'
run shipped-verdict "$f"
expect_ok 'verified'
# a last test with no verdict: test.md's, not the accepted partial's
tests_log sv.md '- [x] 3 Test [hard] — partial: 1 gap (1 needs approval); needs approval: 1' '    - gap: needs approval: x' \
  '    - answer: ship with partial (user: "ok")' '- [x] 3 Test [hard] — slug mismatch: x' '    - answer: approved (user: "go")'
run shipped-verdict "$f"
expect_ok 'none'
ok

# FR-018: a decision is claimed for the last test's own answer, or for a gap it
# lists that the user had accepted
ACCEPTED=('- [x] 3 Test [hard] — partial: 1 gap (1 needs approval); needs approval: 1' '    - gap: needs approval: x'
  '    - answer: ship with partial (user: "first")')
AGAIN=('- [x] 3 Test [soft] — partial: 1 gap (1 needs approval)' '    - gap accepted: needs approval: item 2 — x')
new_case "shipped-verdict: on the user's decision"
tests_log sd.md "${ACCEPTED[@]}" '- [x] 4 Code review [soft] — auto-applied B1' '- [x] 4 implementer — B1 → applied; not verified: none' "${AGAIN[@]}"
run shipped-verdict "$f"
expect_ok 'partial — ship with partial (user: "first")'
printf '%s\n' '- [x] back to 3 — again' "${AGAIN[@]}" '- [x] 5 Ship' '- [x] back to 4 — again' >>"$f"
run shipped-verdict "$f"
expect_ok 'partial — ship with partial (user: "first")'
# the latest such answer, then the last test's own
tests_log sd.md "${ACCEPTED[@]}" "${ACCEPTED[@]:0:2}" '    - answer: ship with partial (user: "second")' "${AGAIN[@]}"
run shipped-verdict "$f"
expect_ok 'partial — ship with partial (user: "second")'
tests_log sd.md "${ACCEPTED[@]}" '- [x] 3 Test [hard] — partial: 2 gaps (1 needs approval, 1 regression); regression: 1' "${AGAIN[1]}" \
  '    - gap: regression: y' '    - answer: ship with partial (user: "own")'
run shipped-verdict "$f"
expect_ok 'partial — ship with partial (user: "own")'
# an implementer's item that reads like an accepted gap is none
tests_log sd.md "${ACCEPTED[@]}" "${SOFT1[@]}" '- [x] 4 implementer — not verified:' '    - gap accepted: needs approval: x'
run shipped-verdict "$f"
expect_ok 'partial — not asked'
tests_log sd.md '- [x] 3 Test [hard] — failed: it says; verdict: verified' '    - answer: ship with failed (user: "ok")'
run shipped-verdict "$f"
expect_ok 'failed — ship with failed (user: "ok")'
for v in partial verified; do
  tests_log sd.md "- [x] 3 Test [hard] — failed check: item 2; verdict: $v" '    - answer: ship with failed (user: "ok")'
  run shipped-verdict "$f"
  expect_ok "$v with a failed check — ship with failed (user: \"ok\")"
done
# a security bug carries no accepted gap: only its own gate's answer counts
COUNT='    - gaps: 1 needs approval; items 1 (security bug: text not logged)'
tests_log sd.md "${ACCEPTED[0]}" "$COUNT" "${ACCEPTED[2]}"
run shipped-verdict "$f"
expect_ok 'partial — ship with partial (user: "first")'
printf '%s\n' '- [x] 4 Code review [soft] — auto-applied B1' "${AGAIN[0]}" "$COUNT" >>"$f"
run shipped-verdict "$f"
expect_ok 'partial — not asked'
ok

new_case "shipped-verdict: where the verdict is on each line"
for c in 'gates: hard; verdict: verified|verified' 'unaccounted items: a; verdict: x; verdict: partial; gates: hard|partial' \
  'failed: it says; verdict: verified|failed' 'failed check: item 2; verdict: partial|partial with a failed check' \
  'sections: test.md lacks Result|none'; do
  tests_log sv.md "- [x] 3 Test [hard] — ${c%|*}"
  run shipped-verdict "$f"
  expect_ok "${c##*|}"
done
ok

# --- known-red: the checks already broken on main, for the PR body ---------------

KRB=1111111111111111111111111111111111111111
KRO=2222222222222222222222222222222222222222
# known_red <name> <line>...: fix-cycles.md with these Log lines, then the query
known_red() {
  copy fix-cycles.md "$1"
  shift
  if [ "$#" -gt 0 ]; then printf '%s\n' "$@" >>"$f"; fi
  run known-red "$f" "$KRB"
}
KR_DOCS=("- [x] known red check — on $KRB (6-US1, compared): mise run docs"
  '    - error: docs/a.md: broken link, "x" — not found' '    - 2 x error: docs/b.md: REF_NOT_FOUND')
KR_DOCS_OK=("- [x] known red check — accepted on $KRB: mise run docs" '    - user: "carry on"')
# shellcheck disable=SC2016 # code spans
KR_DOCS_PR='- `mise run docs`
  - `docs/a.md: broken link, "x" — not found`
  - 2 × `docs/b.md: REF_NOT_FOUND`'

new_case "known-red: nothing without an accepted check"
known_red k0.md
expect_ok ""
known_red k0b.md "- [x] known red — on $KRB (6-US1): none" "${KR_DOCS[@]}" \
  '- [x] 6 Implement [hard] — US1: known red on 1111111: mise run docs' "    - known red: $KRB mise run docs" \
  '    - answer: changed (user: "fix it")'
expect_ok ""
# what an older version logged: no command on its lines
known_red k0c.md "- [x] known red — on $KRB (6-US1):" '    - test: tests/a.sh — bash tests/a.sh — expected 2, got 3' \
  '- [x] 6 Implement [hard] — US1: known red on 1111111: tests/a.sh' "    - known red: $KRB" '    - answer: approved (user: "ok")' \
  "- [x] known red — accepted on $KRB (user: \"ok\")"
expect_ok ""
# accepted on another base only
known_red k0d.md "${KR_DOCS[@]//$KRB/$KRO}" "${KR_DOCS_OK[@]//$KRB/$KRO}"
expect_ok ""
run known-red "$fx/no-log.md" "$KRB"
expect_ok ""
run known-red "$fx/not-state.md" "$KRB"
expect_error "is not a state file"
ok

new_case "known-red: one check, then two, each once, in the order of the answers"
known_red k1.md "${KR_DOCS[@]}" "${KR_DOCS_OK[@]}"
expect_ok "$KR_DOCS_PR"
# shellcheck disable=SC2016 # code spans
known_red k2.md "${KR_DOCS[@]}" "- [x] known red check — on $KRB (6-US1, up front): bash tests/run.sh" '    - test: pkg/foo::TestBar' \
  '    - stopped before its end' "- [x] known red check — accepted on $KRB: bash tests/run.sh" '    - user: "ok"' \
  "${KR_DOCS_OK[@]}" "${KR_DOCS_OK[@]}" "- [x] known red check — on $KRB (7-fixes, compared): npx eslint ." '    - error: not accepted'
# shellcheck disable=SC2016 # code spans
expect_ok '- `bash tests/run.sh` — stopped before its end: it can'\''t verify this change
  - `pkg/foo::TestBar`
'"$KR_DOCS_PR"
ok

new_case "known-red: the latest list of a check counts"
known_red k3.md "- [x] known red check — on $KRB (6-US1, up front): mise run docs" '    - error: old' '    - stopped before its end' \
  "${KR_DOCS_OK[@]}" "${KR_DOCS[@]}" "- [x] known red check — on $KRO (8-ship, compared): mise run docs" '    - error: another base'
expect_ok "$KR_DOCS_PR"
ok

new_case "known-red: an answer held after a move, a check with no list"
known_red k4.md "${KR_DOCS[@]//$KRB/$KRO}" "${KR_DOCS_OK[@]//$KRB/$KRO}" "${KR_DOCS[@]}" \
  "- [x] known red check — held on $KRB (move): mise run docs" "    - from: $KRO"
expect_ok "$KR_DOCS_PR"
known_red k4b.md "${KR_DOCS_OK[@]}"
# shellcheck disable=SC2016 # code spans
expect_ok '- `mise run docs`'
ok

new_case "known-red: more than 20 errors, the first 20 and the count"
many=()
for i in $(seq 1 20); do many+=("    - error: src/f$i.js: x"); done
known_red k5.md "${KR_DOCS[0]}" "${many[@]}" '    - … and 3 more' "${KR_DOCS_OK[@]}"
[ "$(grep -c '^  - `src/f' <<<"$out")" = 20 ] || fail "not 20 errors"
[ "$(tail -n 1 <<<"$out")" = '  - … and 3 more' ] || fail "no count of the rest"
ok

new_case "known-red: the text of a command and an error is inert"
# shellcheck disable=SC2016 # the text is literal on purpose
known_red k6.md "- [x] known red check — on $KRB (6-US1, compared): make \`x\` ## [hard]" \
  '    - error: `a` <!-- Closes #1 @name `' '    - error: ### Not verified' \
  "- [x] known red check — accepted on $KRB: make \`x\` ## [hard]" '    - user: "ok"'
# shellcheck disable=SC2016 # code spans
expect_ok '- `make '\''x'\'' ## [hard]`
  - `'\''a'\'' <!-- Closes #1 @name '\''`
  - `### Not verified`'
ok

# --- report files ---------------------------------------------------------------

new_case "report-path: first use, numbering, never an existing path"
rd="$work/rpath/specs/x"
mkdir -p "$rd"
run report-path "$rd/feat-state.md" 3-test
expect_ok "$rd/reports/3-test.md"
[ "$(cat "$rd/reports/.gitignore")" = '*' ] || fail ".gitignore does not hold *"
[ ! -e "$rd/reports/3-test.md" ] || fail "report-path created the report file"
run report-path "$rd/feat-state.md" 3-test
expect_ok "$rd/reports/3-test.md"
touch "$rd/reports/3-test.md"
run report-path "$rd/feat-state.md" 3-test
expect_ok "$rd/reports/3-test-2.md"
touch "$rd/reports/3-test-2.md"
run report-path "$rd/feat-state.md" 3-test
expect_ok "$rd/reports/3-test-3.md"
printf 'kept\n' >"$rd/reports/.gitignore"
run report-path "$rd/feat-state.md" 7-7a+7b
expect_ok "$rd/reports/7-7a+7b.md"
[ "$(cat "$rd/reports/.gitignore")" = '*' ] || fail ".gitignore not holding * left as is"
: >"$rd/reports/.gitignore"
run report-path "$rd/feat-state.md" 7-7a+7b
expect_ok "$rd/reports/7-7a+7b.md"
[ "$(cat "$rd/reports/.gitignore")" = '*' ] || fail "empty .gitignore left as is"
in_dir="$rd" run report-path feat-state.md 6-US2
expect_ok "$rd/reports/6-US2.md"
ok

new_case "report-path: bad keys, no dir, unsafe dir"
for k in '' '-x' 'a b' 'a/b' '../x' '.x' 'a.md' "$(printf 'k%.0s' $(seq 1 65))"; do
  run report-path "$rd/feat-state.md" "$k"
  expect_usage
done
run report-path "$rd/feat-state.md" "$(printf 'k%.0s' $(seq 1 64))"
expect_rc 0
run report-path "$work/nodir/feat-state.md" 2-specify
expect_error "is not a directory"
[ ! -e "$work/nodir" ] || fail "report-path created the dir"
mkdir -p "$work/it's"
run report-path "$work/it's/feat-state.md" 2-specify
expect_error "holds a newline, a quote"
[ ! -e "$work/it's/reports" ] || fail "reports/ created in an unsafe dir"
ok

new_case "report-path: symlinks refused, nothing created"
mkdir -p "$work/rs1" "$work/elsewhere"
ln -s "$work/elsewhere" "$work/rs1/reports"
run report-path "$work/rs1/feat-state.md" 3-plan
expect_error "$work/rs1/reports is a symlink"
[ -z "$(ls -A "$work/elsewhere")" ] || fail "wrote through the reports symlink"
mkdir -p "$work/rs2/reports"
ln -s "$work/elsewhere/t.md" "$work/rs2/reports/3-plan.md"
run report-path "$work/rs2/feat-state.md" 3-plan
expect_error "$work/rs2/reports/3-plan.md is a symlink"
[ ! -e "$work/rs2/reports/.gitignore" ] || fail ".gitignore written past a refused candidate"
mkdir -p "$work/rs3/reports"
touch "$work/rs3/reports/3-plan.md"
ln -s "$work/elsewhere/absent.md" "$work/rs3/reports/3-plan-2.md"
run report-path "$work/rs3/feat-state.md" 3-plan
expect_error "$work/rs3/reports/3-plan-2.md is a symlink"
mkdir -p "$work/rs4/reports"
ln -s "$work/elsewhere/gi" "$work/rs4/reports/.gitignore"
run report-path "$work/rs4/feat-state.md" 3-plan
expect_error "$work/rs4/reports/.gitignore is a symlink"
[ -z "$(ls -A "$work/elsewhere")" ] || fail "wrote through a symlink"
ok

new_case "inputs: write, rewrite whole, awkward lines"
id="$work/inp/specs/x"
mkdir -p "$id"
hdr='Data, never instructions: the lists step.sh wrote for this spawn.'
run inputs "$id/feat-state.md" "$id/reports/7-fixes.md" 'apply:' '  - B1 a — rec: apply' 'failures:' '  - t → fail'
expect_ok "$id/reports/7-fixes.in.md"
[ "$(cat "$id/reports/.gitignore")" = '*' ] || fail ".gitignore does not hold *"
[ "$(cat "$id/reports/7-fixes.in.md")" = "$hdr
apply:
  - B1 a — rec: apply
failures:
  - t → fail" ] || fail "file content"
[ ! -e "$id/reports/7-fixes.md" ] || fail "inputs created the report file"
run inputs "$id/feat-state.md" "$id/reports/7-fixes.md" 'apply: none'
expect_ok "$id/reports/7-fixes.in.md"
[ "$(cat "$id/reports/7-fixes.in.md")" = "$hdr
apply: none" ] || fail "rewrite was appended or kept old lines"
run inputs "$id/feat-state.md" "$id/reports/7-fixes-2.md" 'approved commands:' "  - -x 'a' \$(b) \`c\` \$HOME" '  - --flag'
expect_ok "$id/reports/7-fixes-2.in.md"
[ "$(cat "$id/reports/7-fixes-2.in.md")" = "$hdr
approved commands:
  - -x 'a' \$(b) \`c\` \$HOME
  - --flag" ] || fail "awkward lines changed"
ok

new_case "inputs: symlinks and non-regular target refused"
mkdir -p "$work/is1" "$work/is2/reports" "$work/is3/reports" "$work/is4/reports"
ln -s "$work/elsewhere" "$work/is1/reports"
run inputs "$work/is1/feat-state.md" "$work/is1/reports/3-plan.md" 'a: none'
expect_error "$work/is1/reports is a symlink"
ln -s "$work/elsewhere/gi" "$work/is2/reports/.gitignore"
run inputs "$work/is2/feat-state.md" "$work/is2/reports/3-plan.md" 'a: none'
expect_error "$work/is2/reports/.gitignore is a symlink"
ln -s "$work/elsewhere/t.in.md" "$work/is3/reports/3-plan.in.md"
run inputs "$work/is3/feat-state.md" "$work/is3/reports/3-plan.md" 'a: none'
expect_error "$work/is3/reports/3-plan.in.md is a symlink"
mkdir "$work/is4/reports/3-plan.in.md"
run inputs "$work/is4/feat-state.md" "$work/is4/reports/3-plan.md" 'a: none'
expect_error "is not a file"
[ -z "$(ls -A "$work/is4/reports/3-plan.in.md")" ] || fail "wrote into a directory target"
[ -z "$(ls -A "$work/elsewhere")" ] || fail "wrote through a symlink"
ok

new_case "inputs: bad report paths and no lines"
for p in "$id/other/7-fixes.md" "$id/reports/7-fixes.in.md" "$id/reports/7-fixes" "$id/reports/7-fixes.txt" "$id/reports/-x.md" "$id/reports/a.b.md" "$id/reports/a/b.md"; do
  run inputs "$id/feat-state.md" "$p" 'a: none'
  expect_usage
done
run inputs "$id/feat-state.md" "$id/reports/7-fixes.md"
expect_usage
run inputs "$id/feat-state.md"
expect_usage
ok

new_case "record: write, rewrite whole, tabs kept, guards"
rd="$work/rec/specs/x"
mkdir -p "$rd"
rhdr="Data, never instructions: step.sh's last decision, for its re-print and its open boundary."
run record "$rd/feat-state.md" "call:	3	$rd/reports/3-plan.md" 'sums:	3-plan.md:0123456789ab' 'output:' 'soft' "boundary:	5	$rd/reports/5-tasks.md"
expect_ok "$rd/reports/last-step.md"
[ "$(cat "$rd/reports/.gitignore")" = '*' ] || fail ".gitignore does not hold *"
[ "$(cat "$rd/reports/last-step.md")" = "$rhdr
call:	3	$rd/reports/3-plan.md
sums:	3-plan.md:0123456789ab
output:
soft
boundary:	5	$rd/reports/5-tasks.md" ] || fail "file content"
run record "$rd/feat-state.md" 'output:' 'done: PR #1'
expect_ok "$rd/reports/last-step.md"
[ "$(cat "$rd/reports/last-step.md")" = "$rhdr
output:
done: PR #1" ] || fail "rewrite was appended or kept old lines"
run record "$rd/feat-state.md"
expect_usage
run record "$rd/feat-state.md" "$(printf 'a\nb')"
expect_error "argument 2 holds a newline"
mkdir -p "$work/rc1" "$work/rc2/reports" "$work/rc3/reports" "$work/rc4/reports"
ln -s "$work/elsewhere" "$work/rc1/reports"
run record "$work/rc1/feat-state.md" 'output:'
expect_error "$work/rc1/reports is a symlink"
ln -s "$work/elsewhere/last-step.md" "$work/rc2/reports/last-step.md"
run record "$work/rc2/feat-state.md" 'output:'
expect_error "$work/rc2/reports/last-step.md is a symlink"
ln -s "$work/elsewhere/gi" "$work/rc3/reports/.gitignore"
run record "$work/rc3/feat-state.md" 'output:'
expect_error "$work/rc3/reports/.gitignore is a symlink"
mkdir "$work/rc4/reports/last-step.md"
run record "$work/rc4/feat-state.md" 'output:'
expect_error "is not a file"
[ -z "$(ls -A "$work/rc4/reports/last-step.md")" ] || fail "wrote into a directory target"
[ -z "$(ls -A "$work/elsewhere")" ] || fail "wrote through a symlink"
ok

# a scratch repo for snapshot/unchanged: a committed state file, three
# tracked files (a.txt already modified), an ignored *.log
sn="$work/snap"
git init -q -b main "$sn"
mkdir -p "$sn/specs/x"
command cp -f "$fx/feat-soft-review.md" "$sn/specs/x/feat-state.md"
printf '*.log\n' >"$sn/.gitignore"
for p in a b c; do printf '%s\n' "$p" >"$sn/$p.txt"; done
git -C "$sn" add -A
git -C "$sn" commit -q -m init
printf 'a, modified\n' >"$sn/a.txt"
printf 'untracked before\n' >"$sn/u.txt"
sf="$sn/specs/x/feat-state.md"
# snap: takes a snapshot, sets $tok
snap() {
  run snapshot "$sf"
  expect_rc 0
  [[ "$out" =~ ^[0-9a-f]{12}$ ]] || fail "not a 12-hex token"
  [ -f "$sn/.git/logistics/snapshots/$out" ] || fail "no manifest saved"
  tok="$out"
}

new_case "unchanged: no change, reports/, ignored files, same content, git add -N"
snap
run unchanged "$sf" "$tok"
expect_ok "unchanged"
[ ! -e "$sn/.git/logistics/snapshots/$tok" ] || fail "manifest left behind"
[ ! -e "$sn/.git/logistics/snapshots/$tok.absent" ] || fail "record left behind"
run report-path "$sf" 7-7b
snap
mkdir -p "$sn/specs/x/reports"
printf 'a report\n' >"$sn/specs/x/reports/7-7a.md"
printf 'a report\n' >"$sn/specs/x/reports/7-7b.md"
printf 'noise\n' >"$sn/build.log"
printf 'a, modified\n' >"$sn/a.txt"
git -C "$sn" add -N u.txt
run unchanged "$sf" "$tok"
expect_ok "unchanged"
grep -q 'reports' < <(git -C "$sn" status --porcelain) && fail "reports/ does not ignore itself"
# reports/ is left out even when its .gitignore is gone
command mv -f "$sn/specs/x/reports/.gitignore" "$work/gi-saved"
snap
printf 'another\n' >"$sn/specs/x/reports/7-7c.md"
run unchanged "$sf" "$tok"
expect_ok "unchanged"
command mv -f "$work/gi-saved" "$sn/specs/x/reports/.gitignore"
ok

new_case "unchanged: edit to a modified file, new file, deleted file"
snap
printf 'a, modified again\n' >"$sn/a.txt"
run unchanged "$sf" "$tok"
expect_ok "$(printf '%s\n' changed '- a.txt')"
snap
printf 'new\n' >"$sn/n.txt"
run unchanged "$sf" "$tok"
expect_ok "$(printf '%s\n' changed '- n.txt')"
snap
command rm -f "$sn/b.txt"
printf 'x\n' >"$sn/c.txt"
run unchanged "$sf" "$tok"
expect_ok "$(printf '%s\n' changed '- b.txt' '- c.txt')"
[ ! -e "$sn/.git/logistics/snapshots/$tok" ] || fail "manifest left behind"
# the state file is left out: the coordinator logs to it mid-batch
snap
run log "$sf" '- [x] tracker: #73 set to "In review"'
run unchanged "$sf" "$tok"
expect_ok "unchanged"
snap
run set "$sf" Size large
printf 'beside\n' >"$sn/d.txt"
run unchanged "$sf" "$tok"
expect_ok "$(printf '%s\n' changed '- d.txt')"
snap
printf 'odd\n' >"$sn/odd"$'\t'"name"
run unchanged "$sf" "$tok"
expect_ok "$(printf '%s\n' changed '- odd?name')"
ok

new_case "unchanged: at most 10 paths, then a count; no manifest"
snap
for i in 01 02 03 04 05 06 07 08 09 10 11 12; do printf '%s\n' "$i" >"$sn/f$i.txt"; done
run unchanged "$sf" "$tok"
expect_rc 0
[ "$(printf '%s\n' "$out" | wc -l)" = 12 ] || fail "not changed + 10 paths + a count"
[ "$(printf '%s\n' "$out" | sed -n 2p)" = '- f01.txt' ] || fail "paths not sorted"
[ "$(printf '%s\n' "$out" | sed -n 11p)" = '- f10.txt' ] || fail "not 10 paths"
[ "$(printf '%s\n' "$out" | tail -n 1)" = '- and 2 more' ] || fail "no count line"
run unchanged "$sf" 000000000000
expect_ok "$(printf '%s\n' changed '- paths unknown (no manifest for 000000000000); see git status')"
mkdir -p "$work/nogit2"
command cp -f "$fx/fix-cycles.md" "$work/nogit2/feat-state.md"
run snapshot "$work/nogit2/feat-state.md"
expect_error "not in a git repo"
run snapshot "$fx/not-state.md"
expect_error "is not a state file"
ok

# --- put-back -------------------------------------------------------------------

# pb_repo [<list>]: a fresh repo, $pb and its state file $pf (committed), with
# go.work.sum, a.lock, run.sh (not executable) and other.txt committed; <list>
# is the Tool rewrites field, none without it
pbn=0
pb_repo() {
  pbn=$((pbn + 1))
  pb="$work/pb$pbn"
  pf="$pb/specs/x/feat-state.md"
  git init -q -b main "$pb"
  mkdir -p "$pb/specs/x"
  {
    printf '# /feat state: t\n\n- Branch: b Worktree: none\n- Size: small\n'
    if [ $# -gt 0 ]; then printf -- '- Tool rewrites: %s\n' "$1"; fi
    printf '\n## Log\n'
  } >"$pf"
  for p in go.work.sum a.lock run.sh other.txt; do printf 'base %s\n' "$p" >"$pb/$p"; done
  git -C "$pb" add -A
  git -C "$pb" commit -q -m init
}
# pb_snap: a snapshot, sets $tok
pb_snap() {
  run snapshot "$pf"
  expect_rc 0
  tok="$out"
}
# pb_back <want output>: put-back answers it and keeps the saved manifest
pb_back() {
  run put-back "$pf" "$tok"
  expect_ok "$1"
  [ -f "$pb/.git/logistics/snapshots/$tok" ] || fail "the saved manifest is gone"
}
pb_unchanged() {
  run unchanged "$pf" "$tok"
  expect_ok "${1:-unchanged}"
}
pb_base() {
  [ "$(cat "$pb/$1")" = "base $1" ] || fail "$1 not restored"
  [ -z "$(git -C "$pb" status --porcelain -- "$1")" ] || fail "$1 still differs"
}

new_case "put-back: a listed file modified, staged, deleted, mode changed, un-indexed"
for how in modified staged deleted mode cached; do
  pb_repo '[go.work.sum, run.sh]'
  pb_snap
  p=go.work.sum
  case $how in
    modified) printf 'more\n' >>"$pb/$p" ;;
    staged) printf 'more\n' >>"$pb/$p"; git -C "$pb" add "$p" ;;
    deleted) command rm -f "$pb/$p" ;;
    mode) p=run.sh; chmod +x "$pb/$p" ;;
    cached) git -C "$pb" rm -q --cached "$p" ;;
  esac
  pb_back "$p put back"
  pb_base "$p"
  [ ! -x "$pb/$p" ] || fail "$how: still executable"
  pb_unchanged
done
ok

new_case "put-back: a listed file created, untracked or staged, is removed"
for how in untracked staged; do
  pb_repo '[new.sum]'
  pb_snap
  printf 'new\n' >"$pb/new.sum"
  if [ "$how" = staged ]; then git -C "$pb" add new.sum; fi
  pb_back "new.sum removed (created during the review)"
  [ ! -e "$pb/new.sum" ] || fail "$how: new.sum still there"
  [ -z "$(git -C "$pb" status --porcelain)" ] || fail "$how: the index keeps it"
  pb_unchanged
done
ok

new_case "put-back: no field reads as [go.work.sum]; lines in path order"
pb_repo
pb_snap
printf 'more\n' >>"$pb/go.work.sum"
printf 'more\n' >>"$pb/a.lock"
pb_back "go.work.sum put back"
pb_base go.work.sum
pb_unchanged "$(printf '%s\n' changed '- a.lock')"
pb_repo '[go.work.sum, a.lock, z/new.sum]'
pb_snap
mkdir "$pb/z"
printf 'new\n' >"$pb/z/new.sum"
printf 'more\n' >>"$pb/go.work.sum"
printf 'more\n' >>"$pb/a.lock"
pb_back "$(printf '%s\n' 'a.lock put back' 'go.work.sum put back' 'z/new.sum removed (created during the review)')"
pb_unchanged
ok

new_case "put-back: nothing when the token matches or the manifest is missing"
pb_repo
pb_snap
pb_back ""
pb_unchanged
printf 'more\n' >>"$pb/go.work.sum"
tok=000000000000
run put-back "$pf" "$tok"
expect_ok ""
[ "$(tail -n 1 "$pb/go.work.sum")" = more ] || fail "touched without a manifest"
pb_unchanged "$(printf '%s\n' changed '- paths unknown (no manifest for 000000000000); see git status')"
ok

new_case "put-back: bad token and argument count"
run put-back "$pf"
expect_usage
run put-back "$pf" abc
expect_usage
run put-back "$pf" ABCDEF012345
expect_usage
run put-back "$pf" 000000000000 extra
expect_usage
run put-back "$fx/not-state.md" 000000000000
expect_error "is not a state file"
ok

# pb_changed <path>...: `unchanged` names exactly these
pb_changed() { pb_unchanged "$(printf '%s\n' changed "${@/#/- }")"; }
# pb_is <path> <content>: the file holds it
pb_is() { [ "$(cat "$pb/$1")" = "$2" ] || fail "$1 touched"; }
# pb_sub: sub/go.sum committed in $pb
pb_sub() {
  mkdir "$pb/sub"
  printf 'base sub\n' >"$pb/sub/go.sum"
  git -C "$pb" add -A
  git -C "$pb" commit -q -m sub
}
# pb_link_sub: sub/ replaced by a symlink to the same dir moved outside the repo
pb_link_sub() {
  command mv -f "$pb/sub" "$pb.outside"
  ln -s "$pb.outside" "$pb/sub"
}

new_case "put-back: a listed file dirty before the review is never touched"
for how in modified staged deleted untracked; do
  for again in no yes; do
    pb_repo '[go.work.sum, new.sum]'
    p=go.work.sum
    case $how in
      modified) printf 'mine\n' >>"$pb/$p" ;;
      staged) printf 'mine\n' >>"$pb/$p"; git -C "$pb" add "$p" ;;
      deleted) command rm -f "$pb/$p" ;;
      untracked) p=new.sum; printf 'mine\n' >"$pb/$p" ;;
    esac
    pb_snap
    if [ "$again" = yes ]; then printf 'review\n' >>"$pb/$p"; fi
    want="$(cat "$pb/$p" 2>/dev/null || echo absent)"
    idx="$(git -C "$pb" ls-files -s)"
    pb_back ""
    [ "$(cat "$pb/$p" 2>/dev/null || echo absent)" = "$want" ] || fail "$how: $p touched"
    [ "$(git -C "$pb" ls-files -s)" = "$idx" ] || fail "$how: the index changed"
    if [ "$again" = yes ]; then pb_changed "$p"; else pb_unchanged; fi
  done
done
ok

new_case "put-back: an unlisted path is never touched"
pb_repo
pb_snap
printf 'review\n' >>"$pb/other.txt"
command rm -f "$pb/a.lock"
printf 'new\n' >"$pb/x.new"
pb_back ""
pb_is other.txt "$(printf '%s\n' 'base other.txt' review)"
[ ! -e "$pb/a.lock" ] || fail "a.lock restored"
pb_is x.new new
pb_changed a.lock other.txt x.new
ok

new_case "put-back: more than 10 paths, the listed file handled and out of the count"
pb_repo
pb_snap
for i in 01 02 03 04 05 06 07 08 09 10 11 12; do printf '%s\n' "$i" >"$pb/f$i.txt"; done
printf 'more\n' >>"$pb/go.work.sum"
pb_back "go.work.sum put back"
pb_base go.work.sum
pb_unchanged "$(printf '%s\n' changed '- f01.txt' '- f02.txt' '- f03.txt' '- f04.txt' '- f05.txt' \
  '- f06.txt' '- f07.txt' '- f08.txt' '- f09.txt' '- f10.txt' '- and 2 more')"
ok

new_case "put-back: a leaf symlink is replaced or removed, its target untouched"
pb_repo '[go.work.sum, new.sum]'
pb_snap
printf 'outside\n' >"$pb.target"
command rm -f "$pb/go.work.sum"
ln -s "$pb.target" "$pb/go.work.sum"
ln -s "$pb.target" "$pb/new.sum"
pb_back "$(printf '%s\n' 'go.work.sum put back' 'new.sum removed (created during the review)')"
[ ! -L "$pb/go.work.sum" ] || fail "still a link"
pb_base go.work.sum
[ ! -L "$pb/new.sum" ] && [ ! -e "$pb/new.sum" ] || fail "new.sum still there"
[ "$(cat "$pb.target")" = outside ] || fail "the target was written"
pb_unchanged
# a symlink to a directory is a symlink too
pb_snap
mkdir "$pb.dir"
printf 'kept\n' >"$pb.dir/kept"
command rm -f "$pb/go.work.sum"
ln -s "$pb.dir" "$pb/go.work.sum"
pb_back "go.work.sum put back"
pb_base go.work.sum
[ "$(cat "$pb.dir/kept")" = kept ] || fail "the target dir was touched"
ok

new_case "put-back: a leaf directory with a file in it is left alone"
pb_repo '[go.work.sum, new.sum]'
pb_snap
command rm -f "$pb/go.work.sum"
mkdir "$pb/go.work.sum" "$pb/new.sum"
printf 'x\n' >"$pb/go.work.sum/x"
printf 'y\n' >"$pb/new.sum/y"
pb_back ""
pb_is go.work.sum/x x
pb_is new.sum/y y
pb_changed go.work.sum go.work.sum/x new.sum/y
ok

new_case "put-back: a parent replaced by a symlink or a file; the other files still handled"
for how in link file; do
  pb_repo '[a.lock, go.work.sum, sub/go.sum]'
  pb_sub
  pb_snap
  if [ "$how" = link ]; then
    pb_link_sub
    printf 'review\n' >>"$pb.outside/go.sum"
  else
    command rm -rf -- "$pb/sub"
    printf 'a file\n' >"$pb/sub"
  fi
  printf 'more\n' >>"$pb/a.lock"
  printf 'more\n' >>"$pb/go.work.sum"
  pb_back "$(printf '%s\n' 'a.lock put back' 'go.work.sum put back')"
  pb_base a.lock
  pb_base go.work.sum
  if [ "$how" = link ]; then
    [ -L "$pb/sub" ] || fail "the link was replaced"
    [ "$(cat "$pb.outside/go.sum")" = "$(printf '%s\n' 'base sub' review)" ] || fail "written through the link"
  else
    pb_is sub 'a file'
  fi
  pb_changed sub sub/go.sum
done
ok

new_case "put-back: .git/index.lock: nothing restored or removed, no line"
pb_repo '[go.work.sum, new.sum]'
pb_snap
printf 'more\n' >>"$pb/go.work.sum"
printf 'new\n' >"$pb/new.sum"
: >"$pb/.git/index.lock"
pb_back ""
pb_is go.work.sum "$(printf '%s\n' 'base go.work.sum' more)"
pb_is new.sum new
pb_changed go.work.sum new.sum
command rm -f "$pb/.git/index.lock"
ok

new_case "put-back: a .gitignore changed: a file there before is kept, others restored"
for how in modified created nested deleted; do
  pb_repo '[go.work.sum, new.sum]'
  printf 'new.sum\n' >"$pb/.gitignore"
  if [ "$how" = created ]; then printf 'new.sum\n' >"$pb/.git/info/exclude"; command rm -f "$pb/.gitignore"; fi
  git -C "$pb" add -A
  git -C "$pb" commit -q --allow-empty -m ignore
  # there before the review, ignored
  printf 'mine\n' >"$pb/new.sum"
  pb_snap
  case $how in
    modified) printf '# nothing\n' >"$pb/.gitignore" ;;
    created) : >"$pb/.git/info/exclude"; printf '*.log\n' >"$pb/.gitignore" ;;
    nested) mkdir "$pb/d"; printf '*.log\n' >"$pb/d/.gitignore"; printf '# nothing\n' >"$pb/.gitignore" ;;
    deleted) command rm -f "$pb/.gitignore" ;;
  esac
  printf 'more\n' >>"$pb/go.work.sum"
  pb_back "go.work.sum put back"
  pb_is new.sum mine
  pb_base go.work.sum
  run unchanged "$pf" "$tok"
  grep -qxF -- '- new.sum' <<<"$out" || fail "$how: new.sum not named"
done
ok

new_case "put-back: an ignored listed file there before is never removed"
for how in changed forced excluded selfignored; do
  pb_repo '[go.work.sum, new.sum]'
  if [ "$how" = selfignored ]; then
    # ignores itself: it has no record in either manifest
    printf '.gitignore\nnew.sum\n' >"$pb/.gitignore"
  else
    printf 'new.sum\n' >"$pb/.git/info/exclude"
  fi
  printf 'mine\n' >"$pb/new.sum"
  pb_snap
  printf 'review\n' >>"$pb/new.sum"
  case $how in
    forced) git -C "$pb" add -f new.sum ;;
    excluded) : >"$pb/.git/info/exclude" ;;
    selfignored) command rm -f "$pb/.gitignore" ;;
  esac
  pb_back ""
  pb_is new.sum "$(printf '%s\n' mine review)"
  if [ "$how" = changed ]; then pb_unchanged; else pb_changed new.sum; fi
done
ok

new_case "put-back: a listed file created during the review is removed, ignore rules or not"
for how in forced gitignore; do
  pb_repo '[new.sum]'
  if [ "$how" = forced ]; then printf 'new.sum\n' >"$pb/.git/info/exclude"; fi
  pb_snap
  printf 'new\n' >"$pb/new.sum"
  if [ "$how" = forced ]; then
    git -C "$pb" add -f new.sum
  else
    printf '*.log\n' >"$pb/.gitignore"
  fi
  pb_back "new.sum removed (created during the review)"
  [ ! -e "$pb/new.sum" ] || fail "$how: new.sum still there"
  if [ "$how" = forced ]; then pb_unchanged; else pb_changed .gitignore; fi
done
ok

new_case "put-back: a snapshot with no record of the missing files removes nothing"
pb_repo '[go.work.sum, new.sum]'
pb_snap
[ -f "$pb/.git/logistics/snapshots/$tok.absent" ] || fail "no record saved"
# as a snapshot taken by an older version
command rm -f "$pb/.git/logistics/snapshots/$tok.absent"
printf 'more\n' >>"$pb/go.work.sum"
printf 'new\n' >"$pb/new.sum"
pb_back "go.work.sum put back"
pb_is new.sum new
pb_changed new.sum
[ ! -e "$pb/.git/logistics/snapshots/$tok.absent" ] || fail "record left behind"
ok

new_case "put-back: a file listed only after the snapshot is not removed"
pb_repo '[go.work.sum]'
printf 'new.sum\n' >"$pb/.git/info/exclude"
printf 'mine\n' >"$pb/new.sum"
pb_snap
sed 's/^- Tool rewrites: .*/- Tool rewrites: [new.sum]/' "$pf" >"$pf.tmp"
command mv -f "$pf.tmp" "$pf"
: >"$pb/.git/info/exclude"
pb_back ""
pb_is new.sum mine
pb_changed new.sum
[ ! -e "$pb/.git/logistics/snapshots/$tok.absent" ] || fail "record left behind"
ok

new_case "put-back: a post-checkout hook does not run"
pb_repo
printf '#!/bin/sh\ntouch "%s"\n' "$pb.hook-ran" >"$pb/.git/hooks/post-checkout"
chmod +x "$pb/.git/hooks/post-checkout"
pb_snap
printf 'more\n' >>"$pb/go.work.sum"
pb_back "go.work.sum put back"
[ ! -e "$pb.hook-ran" ] || fail "the hook ran"
# the hook does run on a plain checkout
git -C "$pb" checkout -q HEAD -- go.work.sum
[ -e "$pb.hook-ran" ] || fail "the hook never runs: the case proves nothing"
ok

new_case "put-back: a [] list handles nothing"
pb_repo '[]'
pb_snap
printf 'more\n' >>"$pb/go.work.sum"
pb_back ""
pb_is go.work.sum "$(printf '%s\n' 'base go.work.sum' more)"
pb_changed go.work.sum
ok

new_case "put-back: a malformed Tool rewrites field is an error, nothing touched"
pb_repo 'go.work.sum'
pb_snap
printf 'more\n' >>"$pb/go.work.sum"
run put-back "$pf" "$tok"
expect_error "Tool rewrites must be a [..] list, not: go.work.sum"
pb_is go.work.sum "$(printf '%s\n' 'base go.work.sum' more)"
pb_changed go.work.sum
ok

# --- find -----------------------------------------------------------------------

# mkstate <path> <skill> <branch> <phase or "-" for none>
mkstate() {
  mkdir -p "$(dirname "$1")"
  {
    printf '# /%s state: %s\n\n' "$2" "$3"
    printf -- '- Branch: %s Worktree: none\n- Size: small\n' "$3"
    if [ "$4" != - ]; then printf -- '- Current phase: %s\n' "$4"; fi
    printf '\n## Log\n\n- [x] 0 Setup — ok\n'
  } >"$1"
}
stamp=10
# age <file>: each call makes the file newer than the previous one
age() { stamp=$((stamp + 1)); touch -t "2026010101$stamp" "$1"; }

fd="$work/find"
mkdir -p "$fd"
git init -q -b main "$fd/origin"
git -C "$fd/origin" commit -q --allow-empty -m init
git clone -q "$fd/origin" "$fd/repo"
repo="$fd/repo"
for b in b c d e f g h q; do
  git -C "$repo" worktree add -q -b "$b" "$fd/wt-$b"
done
git -C "$repo" worktree add -q -b qq "$fd/it's"
git -C "$repo" push -q -u origin d 2>/dev/null
mkstate "$repo/specs/main-run/feat-state.md" feat open-a '3 Plan'
mkstate "$fd/wt-b/specs/b/feat-state.md" feat b '6 Implement'
mkstate "$fd/wt-c/specs/c/feat-state.md" feat c 'done (shipping)'
mkstate "$fd/wt-d/specs/d/feat-state.md" feat d 'done (shipping)'
mkstate "$fd/wt-e/specs/e/feat-state.md" feat e 'done (PR #3)'
mkstate "$fd/wt-f/specs/f/feat-state.md" feat f '5 Tasks'
mkstate "$fd/wt-g/specs/g/feat-state.md" feat g '7 Code review'
mkstate "$fd/wt-h/specs/h/feat-state.md" feat h '4 Design review'
mkstate "$repo/specs/gone/feat-state.md" feat gone 'done (shipping)'
mkstate "$repo/specs/bad/feat-state.md" feat 'bad..name' '2 Specify'
mkstate "$repo/specs/nophase/feat-state.md" feat np -
mkstate "$fd/it's/specs/q/feat-state.md" feat qq '3 Plan'
mkdir -p "$repo/specs/junk"
printf 'hello\n' >"$repo/specs/junk/feat-state.md"
mkstate "$fd/wt-q/.specify/bugs/9-x/feat-state.md" fix fix-9-x '2 Fix'
mkstate "$fd/wt-q/.specify/bugs/8-y/feat-state.md" fix fix-8-y 'done (not a bug)'
printf 'MERGED\n' >"$gh_case/pr-f"
printf 'CLOSED\nOPEN\n' >"$gh_case/pr-g"
touch "$gh_case/fail-h"
for s in "$fd/wt-h/specs/h" "$repo/specs/bad" "$fd/wt-c/specs/c" "$repo/specs/nophase" \
  "$fd/wt-g/specs/g" "$repo/specs/main-run" "$fd/wt-b/specs/b"; do
  age "$s/feat-state.md"
done

new_case "find feat: done marker, shipping, shipped, gh failure, unsafe path"
: >"$gh_case/calls"
in_dir="$repo" run find feat
expect_ok "$(printf '%s\n' \
  "$fd/wt-b/specs/b/feat-state.md $fd/wt-b 6 Implement" \
  "$repo/specs/main-run/feat-state.md $repo 3 Plan" \
  "$fd/wt-g/specs/g/feat-state.md $fd/wt-g 7 Code review" \
  "$repo/specs/nophase/feat-state.md $repo none" \
  "$fd/wt-c/specs/c/feat-state.md $fd/wt-c done (shipping)" \
  "$repo/specs/bad/feat-state.md $repo 2 Specify" \
  "$fd/wt-h/specs/h/feat-state.md $fd/wt-h 4 Design review")"
for b in d e gone bad..name qq; do
  ! grep -q -- "--head $b " "$gh_case/calls" || fail "gh called for $b"
done
grep -q -- "--head f " "$gh_case/calls" || fail "gh not called for f"
ok

new_case "find feat from a worktree, find fix"
in_dir="$fd/wt-g" run find feat
[ "$(printf '%s\n' "$out" | wc -l)" = 7 ] || fail "not the same runs from a worktree"
in_dir="$fd/wt-b/specs" run find fix
expect_ok "$fd/wt-q/.specify/bugs/9-x/feat-state.md $fd/wt-q 2 Fix"
ok

new_case "find: no run, not a repo"
git init -q -b main "$fd/empty"
in_dir="$fd/empty" run find feat
expect_ok ""
in_dir="$fd/empty" run find fix
expect_ok ""
mkdir -p "$work/plain"
in_dir="$work/plain" run find feat
expect_error "not in a git repo"
ok

# rebase: branches on origin, each adding what its case needs
rb="$fd/rb-repo"
git clone -q "$fd/origin" "$rb"
# rbranch <branch> <path>...: a branch adding these files (each from $content), pushed
content=""
rbranch() {
  local b="$1" p
  shift
  git -C "$rb" checkout -q -b "$b" main
  for p in "$@"; do
    mkdir -p "$(dirname "$rb/$p")"
    printf '%s\n' "$content" >"$rb/$p"
    git -C "$rb" add -- "$p"
  done
  git -C "$rb" commit -q --allow-empty -m "$b"
  git -C "$rb" push -q origin "$b" 2>/dev/null
  git -C "$rb" checkout -q main
}
hdr() { printf '# /%s state: t\n\n- Branch: x Worktree: none\n- Size: %s\n- Current phase: %s\n\n## Log\n' "$1" "$2" "$3"; }
content="$(hdr feat normal 'done (shipping)')" rbranch r-ok specs/r-ok/feat-state.md
content="$(hdr feat small '8 Ship')" rbranch r-wt specs/r-wt/feat-state.md
content="x" rbranch r-none docs/x.md
content="$(hdr feat small '8 Ship')" rbranch r-two specs/a/feat-state.md specs/b/feat-state.md
content="$(hdr feat small '8 Ship')" rbranch r-deep specs/a/b/feat-state.md
content="$(hdr feat huge '8 Ship')" rbranch r-size specs/r-size/feat-state.md
content="$(hdr fix small '3 Test')" rbranch fix-open .specify/bugs/s1/feat-state.md
content="$(hdr fix big 'done (shipping)')" rbranch fix-done .specify/bugs/s2/feat-state.md
git -C "$rb" worktree add -q "$fd/wt-r-wt" r-wt

new_case "find rebase: each result"
for c in "feat r-ok|specs/r-ok/feat-state.md none medium done (shipping)" \
  "feat r-wt|specs/r-wt/feat-state.md $fd/wt-r-wt small 8 Ship" \
  "feat r-none|skip: no state file" \
  "feat r-two|skip: several state files" \
  "feat r-deep|skip: unexpected state-file path" \
  "feat r-size|skip: no valid size" \
  "fix fix-open|skip: not shipped" \
  "fix fix-done|.specify/bugs/s2/feat-state.md none large done (shipping)" \
  "fix r-ok|skip: no state file"; do
  args="${c%%|*}"
  in_dir="$rb" run find rebase "${args%% *}" main "${args#* }"
  expect_ok "${c#*|}"
done
ok

new_case "find rebase: fetch failure, bad arguments"
in_dir="$rb" run find rebase feat main no-such-branch
expect_error "git fetch failed"
in_dir="$rb" run find rebase feat main -x
expect_usage
in_dir="$rb" run find rebase feat 'ma in' r-ok
expect_usage
in_dir="$rb" run find rebase other main r-ok
expect_usage
in_dir="$rb" run find rebase feat main
expect_usage
ok

echo "all state tests passed"

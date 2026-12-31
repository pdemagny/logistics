#!/usr/bin/env bash
# Offline tests for .apm/skills/feat/scripts/base-check.sh (mise run
# test:base-check).
#
# Each case gets a throwaway repo ($repo) with one base commit ($base) and a
# worktree of it ($wt) that holds the run's work: an edited file, a staged one,
# an untracked one and an ignored folder. `run <arg>...` calls the script from
# another directory and checks that nothing goes to stderr.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
script="$root/.apm/skills/feat/scripts/base-check.sh"

current="setup"
fail() {
  printf 'FAIL %s: %s\n' "$current" "$1"
  if [ -n "${out+x}" ]; then printf '  output:\n%s\n' "$out"; fi
  if [ -s "${work:-/nonexistent}/stderr" ]; then printf '  stderr:\n%s\n' "$(cat "$work/stderr")"; fi
  exit 1
}
ok() { printf 'ok %s\n' "$current"; }

work="$(cd "$(mktemp -d)" && pwd -P)"
trap 'command rm -rf -- "$work"' EXIT

# Commits here must not depend on the user's git config (signing, hooks).
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
# The switches are the script's to set.
unset MISE_AUTO_INSTALL npm_config_offline UV_OFFLINE CARGO_NET_OFFLINE GOPROXY PIP_NO_INDEX

# --- harness -----------------------------------------------------------------------

n=0
# new_repo: $repo, its base commit $base, the worktree $wt with the run's work,
# $copy and $receipt
new_repo() {
  n=$((n + 1))
  repo="$work/$n/main" wt="$work/$n/wt"
  mkdir -p "$repo"
  git init -q -b main "$repo"
  printf 'node_modules/\nreports/\n*.log\n' >"$repo/.gitignore"
  printf 'base\n' >"$repo/a.txt"
  printf 'base\n' >"$repo/b.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -q -m base
  base="$(git -C "$repo" rev-parse HEAD)"
  git -C "$repo" worktree add -q -b feat "$wt"
  printf 'commit of the run\n' >"$wt/c.txt"
  git -C "$wt" add c.txt
  git -C "$wt" commit -q -m run
  printf 'edited\n' >"$wt/a.txt"
  printf 'staged\n' >"$wt/b.txt"
  git -C "$wt" add b.txt
  printf 'new\n' >"$wt/new.txt"
  mkdir -p "$wt/node_modules/x"
  printf 'dep\n' >"$wt/node_modules/x/index.js"
  copy="$wt-base-copy"
  receipt="$(git -C "$wt" rev-parse --absolute-git-dir)/logistics-base-check"
}

# facts: everything of the worktree a run must leave as it was
facts() {
  git -C "$wt" status --porcelain
  git -C "$wt" ls-files --stage
  git -C "$wt" symbolic-ref HEAD
  git -C "$wt" rev-parse HEAD
  git -C "$wt" worktree list --porcelain
  git -C "$wt" for-each-ref
}

# run <arg>...: rc and out
run() {
  rc=0
  out="$(cd "$work" && bash "$script" "$@" 2>"$work/stderr")" || rc=$?
  [ ! -s "$work/stderr" ] || fail "something on stderr"
}

want_rc() { [ "$rc" = "$1" ] || fail "exit $rc, expected $1"; }
has() { grep -qxF -- "$1" <<<"$out" || fail "no line: $1"; }
hasnt() { if grep -qF -- "$1" <<<"$out"; then fail "holds: $1"; fi; }
no_receipt() { [ ! -e "$receipt" ] || fail "a receipt was written: $(cat "$receipt")"; }
no_copy() { [ ! -e "$copy" ] && [ ! -L "$copy" ] || fail "the copy is still there"; }

current="base-check.sh holds no construct newer than bash 3.2, and no eval"
if grep -nE 'declare -A|local -n|mapfile|readarray|\|&|;;&|coproc|\$\{[a-zA-Z_]+(,,|\^\^)|(^|[^a-z_])eval ' "$script"; then fail "see above"; fi
ok

# --- run ---------------------------------------------------------------------------

current="a passing command"
new_repo
before="$(facts)"
run run "$wt" "$base" 'echo fine'
want_rc 0
[ "$out" = "fine

base-check: exit 0 on ${base:0:7}
base-check: not in the copy: node_modules/" ] || fail "another output"
[ "$(cat "$receipt")" = "$base 0 echo fine" ] || fail "receipt: $(cat "$receipt")"
[ "$(facts)" = "$before" ] || fail "the worktree changed"
no_copy
ok

current="a failing command: both streams, its code on the trailer, a second receipt line"
run run "$wt" "$base" 'echo to out; echo to err >&2; exit 7'
want_rc 0
has 'to out'
has 'to err'
has "base-check: exit 7 on ${base:0:7}"
[ "$(cat "$receipt")" = "$base 0 echo fine
$base 7 echo to out; echo to err >&2; exit 7" ] || fail "receipt: $(cat "$receipt")"
[ "$(facts)" = "$before" ] || fail "the worktree changed"
no_copy
ok

current="the check sees the base's files only, in a git worktree of its own"
run run "$wt" "$base" 'cat a.txt b.txt; ls -A | grep -v "^\.git$"; git rev-parse HEAD; pwd'
want_rc 0
[ "${out%%$'\n\n'*}" = "base
base
.gitignore
a.txt
b.txt
$base
$copy" ] || fail "another output"
ok

current="what the check writes in the copy goes with it, read-only directories too"
run run "$wt" "$base" 'mkdir -p out/sub; echo x >out/sub/f; echo y >a.txt; git add -A; chmod a-w out/sub'
want_rc 0
has "base-check: exit 0 on ${base:0:7}"
no_copy
[ "$(facts)" = "$before" ] || fail "the worktree changed"
ok

current="no input, and the offline switches"
# shellcheck disable=SC2016 # the check's own shell expands them
run run "$wt" "$base" 'cat; echo "$MISE_AUTO_INSTALL $npm_config_offline $UV_OFFLINE $CARGO_NET_OFFLINE $GOPROXY $PIP_NO_INDEX"'
want_rc 0
has 'false true 1 true off 1'
ok

current="hooks are off"
printf '#!/bin/sh\necho hooked >"%s/hooked"\n' "$work" >"$repo/.git/hooks/post-checkout"
chmod +x "$repo/.git/hooks/post-checkout"
run run "$wt" "$base" 'true'
want_rc 0
[ ! -e "$work/hooked" ] || fail "the post-checkout hook ran"
ok

current="the main checkout, and a path with a space"
mkdir "$work/a b"
git -C "$repo" worktree add -q --detach "$work/a b/wt" "$base"
rm -f "$repo/.git/hooks/post-checkout"
run run "$work/a b/wt/" "$base" 'pwd'
want_rc 0
has "$work/a b/wt-base-copy"
run run "$repo" "$base" 'pwd'
want_rc 0
has "$repo-base-copy"
grep -qxF "$base 0 pwd" "$repo/.git/logistics-base-check" || fail "no receipt in the main checkout's git dir"
ok

current="not in the copy: folders folded, the artifact folders' reports/ left out, 20 then a count"
new_repo
mkdir -p "$wt/specs/x/reports" "$wt/.specify/bugs/y/reports" "$wt/pkg/reports"
touch "$wt/specs/x/reports/r.md" "$wt/.specify/bugs/y/reports/r.md" "$wt/pkg/reports/r.md"
for ((i = 10; i < 33; i++)); do touch "$wt/z$i.log"; done
run run "$wt" "$base" 'true'
want_rc 0
has 'base-check: not in the copy: node_modules/'
hasnt 'specs/x'
hasnt 'bugs/y'
grep -qx 'base-check: not in the copy: pkg/reports/' <<<"$out" || fail "the project's own reports/ left out"
[ "$(grep -c '^base-check: not in the copy: ' <<<"$out")" = 21 ] || fail "not 21 lines"
has 'base-check: not in the copy: … and 5 more'
ok

current="nothing ignored: no such line"
new_repo
command rm -rf -- "$wt/node_modules"
run run "$wt" "$base" 'true'
want_rc 0
hasnt 'not in the copy'
ok

# --- signals -----------------------------------------------------------------------

for sig in TERM INT HUP; do
  current="$sig during the check: it is stopped, no receipt, no copy, the worktree as before"
  new_repo
  before="$(facts)"
  # the check ignores TERM and has a child: both must be gone. perl resets the
  # signals a background job of a shell without job control ignores (INT)
  perl -e '$SIG{INT} = "DEFAULT"; exec @ARGV' bash "$script" run "$wt" "$base" \
    "trap '' TERM; sleep 60 & echo \$! >'$work/$n/child'; echo \$\$ >'$work/$n/self'; while :; do sleep 0.1; done" \
    >"$work/$n/out" 2>&1 &
  pid=$!
  for ((i = 0; i < 100; i++)); do [ ! -s "$work/$n/self" ] || break; sleep 0.1; done
  [ -s "$work/$n/self" ] || fail "the check never started: $(cat "$work/$n/out")"
  [ -d "$copy" ] || fail "no copy during the check"
  kill -"$sig" "$pid"
  rc=0
  wait "$pid" 2>/dev/null || rc=$?
  [ "$rc" -gt 128 ] || fail "exit $rc"
  if kill -0 "$(cat "$work/$n/self")" 2>/dev/null; then fail "the check still runs"; fi
  if kill -0 "$(cat "$work/$n/child")" 2>/dev/null; then fail "the check's child still runs"; fi
  if grep -q 'base-check: exit' "$work/$n/out"; then fail "a trailer: $(cat "$work/$n/out")"; fi
  no_receipt
  no_copy
  [ "$(facts)" = "$before" ] || fail "the worktree changed"
  ok
done

current="a check that kills itself has ended: a receipt"
new_repo
run run "$wt" "$base" 'kill -TERM $$'
want_rc 0
has "base-check: exit 143 on ${base:0:7}"
grep -q "^$base 143 " "$receipt" || fail "no receipt"
ok

current="what the check leaves running is stopped"
run run "$wt" "$base" "sleep 60 >/dev/null 2>&1 & echo \$! >'$work/$n/child'"
want_rc 0
if kill -0 "$(cat "$work/$n/child")" 2>/dev/null; then fail "its child still runs"; fi
no_copy
ok

# --- a copy left behind ------------------------------------------------------------

# left_copy: a copy as a killed run leaves it, with a file of its own
left_copy() {
  git -C "$wt" worktree add -q --detach --lock --reason 'logistics base-check' "$copy" "$base"
  printf 'left\n' >"$copy/left.txt"
}

current="clean with no copy: nothing, exit 0"
new_repo
run clean "$wt"
want_rc 0
[ -z "$out" ] || fail "prints something"
ok

for gone in no yes; do
  current="a copy left behind (its directory gone: $gone) is removed by clean, replaced by run"
  new_repo
  before="$(facts)"
  left_copy
  [ "$gone" = no ] || command rm -rf -- "$copy"
  run clean "$wt"
  want_rc 0
  [ -z "$out" ] || fail "prints something"
  no_copy
  [ "$(facts)" = "$before" ] || fail "the worktree list changed"
  left_copy
  [ "$gone" = no ] || command rm -rf -- "$copy"
  run run "$wt" "$base" 'ls'
  want_rc 0
  hasnt 'left.txt'
  has 'a.txt'
  no_copy
  [ "$(facts)" = "$before" ] || fail "the worktree list changed"
  ok
done

# --- anything else at the path -----------------------------------------------------

# other <kind>: something that is not ours at $copy, with an uncommitted file
# where $keep says
other() {
  keep="$copy/keep.txt"
  case "$1" in
    'a plain directory') mkdir "$copy" ;;
    'a symlink to a copy of ours')
      git -C "$wt" worktree add -q --detach --lock --reason 'logistics base-check' "$work/$n/real" "$base"
      ln -s "$work/$n/real" "$copy" ;;
    'a worktree without the lock') git -C "$wt" worktree add -q --detach "$copy" "$base" ;;
    'a worktree locked with another reason')
      git -C "$wt" worktree add -q --detach --lock --reason 'logistics base-check of mine' "$copy" "$base" ;;
    'a worktree on a branch, with our lock')
      git -C "$wt" worktree add -q -b mine --lock --reason 'logistics base-check' "$copy" "$base" ;;
  esac
  printf 'mine\n' >"$keep"
}

for kind in 'a plain directory' 'a symlink to a copy of ours' 'a worktree without the lock' \
  'a worktree locked with another reason' 'a worktree on a branch, with our lock'; do
  for form in run clean; do
    current="$form leaves alone $kind"
    new_repo
    other "$kind"
    before="$(facts)"
    if [ "$form" = run ]; then run run "$wt" "$base" "touch '$work/$n/ran'"; else run clean "$wt"; fi
    want_rc 3
    [ "$out" = "base-check: error: $copy is not a copy base-check.sh made: left alone" ] || fail "another output"
    [ "$(cat "$keep")" = mine ] || fail "its file is gone"
    [ "$(facts)" = "$before" ] || fail "the worktree list changed"
    [ ! -e "$work/$n/ran" ] || fail "the check ran"
    no_receipt
    ok
  done
done

for form in run clean; do
  current="$form leaves alone a directory put where a deleted copy was, its modes too"
  new_repo
  left_copy
  command rm -rf -- "$copy"
  mkdir -p "$copy/locked"
  printf 'mine\n' >"$copy/keep.txt"
  chmod 555 "$copy/locked"
  if [ "$form" = run ]; then run run "$wt" "$base" 'true'; else run clean "$wt"; fi
  want_rc 3
  [ "$(cat "$copy/keep.txt")" = mine ] || fail "its file is gone"
  [ -n "$(find "$copy/locked" -perm 555)" ] || fail "its modes changed"
  no_receipt
  ok
done

current="a receipt that can't be written: exit 3, no copy left"
new_repo
mkdir "$receipt"
run run "$wt" "$base" 'true'
want_rc 3
has "base-check: error: can't write the receipt $receipt"
hasnt 'base-check: exit'
no_copy
ok

# --- usage -------------------------------------------------------------------------

new_repo
before="$(facts)"
ln -s "$wt" "$work/$n/link"
# usage_case <what> <arg>...
usage_case() {
  current="usage: $1"
  shift
  run "$@"
  want_rc 2
  case "$out" in "base-check: usage: "*) ;; *) fail "no usage line" ;; esac
  [ "$(wc -l <<<"$out")" -eq 1 ] || fail "more than one line"
  no_receipt
  no_copy
  [ "$(facts)" = "$before" ] || fail "the worktree changed"
  ok
}
usage_case 'no argument'
usage_case 'an unknown form' compare "$wt"
usage_case 'run without its command' run "$wt" "$base"
usage_case 'run with one argument too many' run "$wt" "$base" true more
usage_case 'clean with one argument too many' clean "$wt" more
usage_case 'a relative worktree' run wt "$base" true
usage_case 'a missing worktree' run "$work/$n/none" "$base" true
usage_case 'a symlink to the worktree' run "$work/$n/link" "$base" true
usage_case 'the same with a slash after it' run "$work/$n/link/" "$base" true
usage_case 'a directory below the top level' run "$wt/node_modules" "$base" true
usage_case 'a short sha' run "$wt" "${base:0:12}" true
usage_case 'a branch name' run "$wt" main true
usage_case 'a sha that is no commit here' run "$wt" "$(printf '0%.0s' {1..40})" true
usage_case 'a tree' run "$wt" "$(git -C "$wt" rev-parse "$base^{tree}")" true
usage_case 'an empty command' run "$wt" "$base" ''
usage_case 'a blank command' run "$wt" "$base" '  '
usage_case 'a command of two lines' run "$wt" "$base" $'true\ntrue'
usage_case 'clean on a symlink' clean "$work/$n/link"

printf 'base-check: all cases pass\n'

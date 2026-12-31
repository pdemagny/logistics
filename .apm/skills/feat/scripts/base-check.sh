#!/usr/bin/env bash
# base-check.sh - runs one of the project's checks on a clean copy of the run's
# base commit, so that its errors there can be compared with the run's own.
#
#   base-check.sh run <worktree> <base sha> <command>
#   base-check.sh clean <worktree>
#
# run: makes the copy, a detached worktree at `<worktree, resolved>-base-copy`
#   locked with a reason of its own; runs <command> there with `bash -c`, no
#   input, its output (both streams) on stdout as it comes, with the package
#   managers' offline switches set; appends the receipt `<sha> <exit code>
#   <command>` to `logistics-base-check` in the worktree's own git dir, only
#   when the command ended by itself (step.sh drops a comparison without one);
#   removes the copy on every way out, a signal included; then prints, after a
#   line break,
#     base-check: exit <n> on <sha7>
#     base-check: not in the copy: <path>
#   the second for each git-ignored path of <worktree> (directories folded, 20
#   at most, then `… and <n> more`): what an error on the copy may come from.
# clean: removes a copy a killed run left behind; prints nothing.
#
# A copy is ours, so removed, only when it is no symlink and `git worktree
# list` has that exact path, detached and locked with our reason. Anything
# else at the path is never touched. One run at a time per worktree: a second
# one takes the first one's copy for a left-over.
#
# Exit 0 the command ran, whatever its own exit code (clean: nothing left); 2
# one `base-check: usage: ...` line, nothing made; 3 one `base-check: error:
# ...` line, nothing left; 128 + n after a signal. Nothing is written in
# <worktree>, its index or its branch, and nothing read from a file is run.
#
# Bash 3.2 compatible on purpose (macOS's /bin/bash).

set -euo pipefail
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR

SYN='base-check.sh run <worktree> <base sha> <command> | clean <worktree>'
REASON='logistics base-check'
SHA_RE='^[0-9a-f]{40}([0-9a-f]{24})?$'
WT='' COPY='' PID='' HERE=''

usage() { printf 'base-check: usage: %s\n' "${1:-$SYN}"; exit 2; }
die() {
  local m=${1%%$'\n'*}
  printf 'base-check: error: %s\n' "${m//[[:cntrl:]]/ }"
  exit 3
}

# worktree_arg <path>: WT = the worktree, resolved, and COPY = its copy's path
worktree_arg() {
  local p=$1 top
  [[ $p == /* && $p != *[[:cntrl:]]* ]] || usage "the worktree must be an absolute path: $SYN"
  while [[ $p == */ && $p != / ]]; do p=${p%/}; done
  [[ ! -L $p && -d $p ]] || usage "the worktree is not a directory: $SYN"
  WT=$(cd -- "$p" 2>/dev/null && pwd -P) || usage "the worktree can't be read: $SYN"
  top=$(git -C "$WT" rev-parse --show-toplevel 2>/dev/null) || top=
  if [[ -n $top ]]; then top=$(cd -- "$top" 2>/dev/null && pwd -P) || top=; fi
  [[ $top == "$WT" ]] || usage "the worktree is not a git top level: $SYN"
  COPY=$WT-base-copy
}

# look: HERE = none, ours or other, what is at COPY
look() {
  local line mine=0 listed=0 detached=0 locked=0
  while IFS= read -r line; do
    case $line in
      "worktree $COPY") mine=1 listed=1 ;;
      'worktree '*) mine=0 ;;
      detached) if (( mine )); then detached=1; fi ;;
      "locked $REASON") if (( mine )); then locked=1; fi ;;
    esac
  done < <(git -C "$WT" worktree list --porcelain 2>/dev/null)
  HERE=none
  if [[ ! -L $COPY ]] && (( listed && detached && locked )); then
    HERE=ours
  elif (( listed )) || [[ -e $COPY || -L $COPY ]]; then
    HERE=other
  fi
}

# drop_copy: removes the copy when it is ours; 1 when that failed
drop_copy() {
  look
  [[ $HERE == ours ]] || return 0
  # a check can leave directories it made read-only; without a worktree's .git
  # file the directory is someone else's, put where a deleted copy was
  if [[ -f $COPY/.git && ! -L $COPY/.git ]]; then
    find "$COPY" -type d ! -perm -u+w -exec chmod u+w {} + 2>/dev/null || true
  fi
  # twice --force: a locked worktree, in one step
  git -C "$WT" worktree remove --force --force "$COPY" >/dev/null 2>&1
}

# clear_path: nothing left at COPY, or an error
clear_path() {
  drop_copy || die "can't remove the copy $COPY"
  [[ $HERE != other ]] || die "$COPY is not a copy base-check.sh made: left alone"
}

# end_check: the check's whole process group stopped, by force after 3 s
end_check() {
  local i
  [[ -n $PID ]] || return 0
  kill -TERM -- "-$PID" 2>/dev/null || { PID=; return 0; }
  for (( i = 0; i < 30; i++ )); do
    kill -0 -- "-$PID" 2>/dev/null || break
    sleep 0.1
  done
  kill -KILL -- "-$PID" 2>/dev/null || true
  PID=
}

# leave: the EXIT trap of run, whatever ends it
leave() {
  local rc=$?
  trap '' TERM INT HUP
  end_check
  drop_copy || true
  exit "$rc"
}

# missing_paths: the git-ignored paths of the worktree, which the copy lacks;
# the artifact folders' reports/ are the run's own
missing_paths() {
  local p n=0
  while IFS= read -r -d '' p; do
    [[ $p == '!! '* ]] || continue
    p=${p#'!! '}
    case $p in specs/*/reports/* | .specify/bugs/*/reports/*) continue ;; esac
    n=$((n + 1))
    if (( n <= 20 )); then printf 'base-check: not in the copy: %s\n' "${p//[[:cntrl:]]/ }"; fi
  done < <(git --no-optional-locks -C "$WT" status -z --no-renames --untracked-files=all --ignored=matching 2>/dev/null)
  if (( n > 20 )); then printf 'base-check: not in the copy: … and %s more\n' "$((n - 20))"; fi
}

do_run() {
  local base=$2 cmd=$3 rc=0 msg receipt
  worktree_arg "$1"
  [[ $base =~ $SHA_RE ]] || usage "the base must be a full sha: $SYN"
  [[ $(git -C "$WT" rev-parse -q --verify "$base^{commit}" 2>/dev/null) == "$base" ]] \
    || usage "the base is not a commit here: $SYN"
  [[ $cmd == *[![:space:]]* && $cmd != *$'\n'* && $cmd != *$'\r'* ]] || usage "the command must be one line: $SYN"
  receipt=$(git -C "$WT" rev-parse --git-path logistics-base-check 2>/dev/null) || die "no git dir for $WT"
  [[ $receipt == /* ]] || receipt=$WT/$receipt
  clear_path

  trap leave EXIT
  trap 'exit 143' TERM
  trap 'exit 130' INT
  trap 'exit 129' HUP
  msg=$(git -C "$WT" -c core.hooksPath=/dev/null worktree add --detach --lock --reason "$REASON" "$COPY" "$base" 2>&1 >/dev/null) \
    || die "no copy of ${base:0:7} could be made: ${msg##*$'\n'}"

  # its own process group (job control), so that everything it started stops
  # with it; in the background, so that a signal is handled while it runs
  set -m
  (
    cd -- "$COPY" || exit 1
    export MISE_AUTO_INSTALL=false npm_config_offline=true UV_OFFLINE=1
    export CARGO_NET_OFFLINE=true GOPROXY=off PIP_NO_INDEX=1
    exec bash -c "$cmd"
  ) </dev/null 2>&1 &
  PID=$!
  set +m
  wait "$PID" || rc=$?
  end_check

  { printf '%s %s %s\n' "$base" "$rc" "$cmd" >>"$receipt"; } 2>/dev/null || die "can't write the receipt $receipt"
  drop_copy || die "can't remove the copy $COPY"
  printf '\nbase-check: exit %s on %s\n' "$rc" "${base:0:7}"
  missing_paths
}

case ${1-} in
  run)
    (( $# == 4 )) || usage
    do_run "$2" "$3" "$4" ;;
  clean)
    (( $# == 2 )) || usage
    worktree_arg "$2"
    clear_path ;;
  *) usage ;;
esac

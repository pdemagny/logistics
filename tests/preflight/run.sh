#!/usr/bin/env bash
# Offline tests for .apm/skills/feat/scripts/preflight.sh (mise run
# test:preflight).
#
# One template is built per run: a bare origin whose main holds two commits
# (the base: .specify/ with the bug extension; then a brief,
# specs/briefs/x.md), and a clone of it on the branch EnterWorktree would
# make. Each case copies both (`cp -R`), points the copy's origin at its own
# bare repo and lays out a scratch install around it:
#   <case>/base/.claude/skills/feat/scripts/  a copy of preflight.sh and a
#                                             stub tracker.sh (its `check`
#                                             line and exit come from the
#                                             case's board-line, board-exit;
#                                             its `gates` line and exit from
#                                             gates-line, gates-exit, and it
#                                             records its arguments in
#                                             gates-args, its stdin in
#                                             gates-stdin; `tdd` the same
#                                             with tdd-line, tdd-exit,
#                                             tdd-args and tdd-stdin, the
#                                             line `tracker: tdd off` by
#                                             default; `secret-scan` too,
#                                             with paths-*, `tracker:
#                                             secret-scan none` by default;
#                                             `tool-rewrites` the same with
#                                             rewrites-*, `tracker:
#                                             tool-rewrites default` by
#                                             default; `move` with move-*,
#                                             `tracker: move auto` by default)
#   <case>/base/.claude/agents/               every feat-*.md agent
#   <case>/home/                              HOME, its Claude Code settings
#                                             holding the rule for a move's
#                                             temporary commit (no move note)
# `second_worktree` adds a worktree of the base commit (no brief) for the
# brief search. The stub tests/preflight/bin/gh is first on PATH and answers
# from the case's dir ($PF_CASE), logging its calls to gh-calls.
#
# Each case checks the exit code, that stderr stays empty, and the output:
# against expected/<case>.out where it names one (the case's dir written
# `@C@`, its top level `@TOP@`), else line by line. `UPDATE=1 bash
# tests/preflight/run.sh` writes the actual outputs over expected/ and exits
# non-zero, so it never passes CI; review the change with
# `git diff tests/preflight/expected`.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
src="$root/.apm/skills/feat/scripts"
ex="$here/expected"
update="${UPDATE:-0}"
updated=0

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
export GIT_AUTHOR_DATE='2026-01-01T00:00:00Z' GIT_COMMITTER_DATE='2026-01-01T00:00:00Z'
real_git="$(command -v git)"
export PATH="$here/bin:$PATH"
# The spawn note is off unless a case unsets or empties the variable.
export CLAUDE_CODE_FORK_SUBAGENT=0

FEAT_AGENTS="specifier planner design-reviewer tasker implementer code-reviewer shipper bug-assessor"

# brief <file> [<header line>...]: a brief with that header (default: title,
# size, short name x) and two sections of two lines each
brief() {
  local f="$1"
  shift
  if [ "$#" = 0 ]; then set -- '# Brief: Do x' '- Size: medium — ~10 tasks, one script' '- Short name: x'; fi
  mkdir -p "$(dirname "$f")"
  printf '%s\n' "$@" '' '## Why' 'Because.' '' '## Behaviour' '- one' '' '- two' '' \
    '## Acceptance' '- a' '- b' >"$f"
}

# --- the template ------------------------------------------------------------------

tmpl="$work/tmpl"
mkdir -p "$tmpl"
git init -q --bare "$tmpl/origin.git"
git -C "$tmpl/origin.git" symbolic-ref HEAD refs/heads/main
git clone -q "$tmpl/origin.git" "$tmpl/repo" 2>/dev/null
(
  cd "$tmpl/repo"
  git symbolic-ref HEAD refs/heads/main
  mkdir -p .specify/extensions/bug
  printf '%s\n' 'schema_version: "1.0"' 'extension:' '  id: bug' '  version: "1.4.2"' \
    'requires:' '  speckit_version: ">=0.9.0"' >.specify/extensions/bug/extension.yml
  printf 'readme\n' >README.md
  for s in assess fix test; do
    mkdir -p ".claude/skills/speckit-bug-$s"
    printf -- '---\nname: speckit-bug-%s\n---\n' "$s" >".claude/skills/speckit-bug-$s/SKILL.md"
  done
  git add -A
  git commit -q -m base
  git tag base
  brief specs/briefs/x.md
  git add -A
  git commit -q -m brief
  git push -q origin main 2>/dev/null
  # what a clone of a non-empty origin has (this one was cloned empty)
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  git checkout -q -b worktree-x
)

# skill_in <project|home> <name>...: a SKILL.md for each skill in the case's
# project (the top level) or in HOME
skill_in() {
  local d s
  if [ "$1" = home ]; then d="$HOME/.claude/skills"; else d="$top/.claude/skills"; fi
  shift
  for s in "$@"; do
    mkdir -p "$d/$s"
    printf -- '---\nname: %s\n---\n' "$s" >"$d/$s/SKILL.md"
  done
}

n=0
# new_case <name>: a fresh copy; c (the case dir), top, org, base, pf (the
# script), PF_CASE (the stubs' dir), HOME
new_case() {
  local a
  current="$1"
  unset out
  n=$((n + 1))
  c="$work/c/$n"
  mkdir -p "$c/case" "$c/home" "$c/base/.claude/skills/feat/scripts" "$c/base/.claude/agents"
  cp -R "$tmpl/origin.git" "$c/origin.git"
  cp -R "$tmpl/repo" "$c/repo"
  top="$(cd "$c/repo" && pwd -P)"
  org="$c/origin.git"
  git -C "$top" remote set-url origin "$org"
  pf="$c/base/.claude/skills/feat/scripts/preflight.sh"
  cp "$src/preflight.sh" "$pf"
  # shellcheck disable=SC2016 # the stub's own text, expanded when it runs
  printf '%s\n' '#!/usr/bin/env bash' 'c="${PF_CASE:?}"' \
    'if [ "${1:-}" = gates ]; then' \
    '  printf "%s\n" "$*" >>"$c/gates-args"' \
    '  cat >"$c/gates-stdin"' \
    '  if [ -e "$c/gates-line" ]; then cat "$c/gates-line"; else echo "tracker: gates none"; fi' \
    '  exit "$(cat "$c/gates-exit" 2>/dev/null || echo 0)"' \
    'fi' \
    'if [ "${1:-}" = tdd ]; then' \
    '  printf "%s\n" "$*" >>"$c/tdd-args"' \
    '  cat >"$c/tdd-stdin"' \
    '  if [ -e "$c/tdd-line" ]; then cat "$c/tdd-line"; else echo "tracker: tdd off"; fi' \
    '  exit "$(cat "$c/tdd-exit" 2>/dev/null || echo 0)"' \
    'fi' \
    'if [ "${1:-}" = secret-scan ]; then' \
    '  printf "%s\n" "$*" >>"$c/paths-args"' \
    '  cat >"$c/paths-stdin"' \
    '  if [ -e "$c/paths-line" ]; then cat "$c/paths-line"; else echo "tracker: secret-scan none"; fi' \
    '  exit "$(cat "$c/paths-exit" 2>/dev/null || echo 0)"' \
    'fi' \
    'if [ "${1:-}" = tool-rewrites ]; then' \
    '  printf "%s\n" "$*" >>"$c/rewrites-args"' \
    '  cat >"$c/rewrites-stdin"' \
    '  if [ -e "$c/rewrites-line" ]; then cat "$c/rewrites-line"; else echo "tracker: tool-rewrites default"; fi' \
    '  exit "$(cat "$c/rewrites-exit" 2>/dev/null || echo 0)"' \
    'fi' \
    'if [ "${1:-}" = move ]; then' \
    '  printf "%s\n" "$*" >>"$c/move-args"' \
    '  cat >"$c/move-stdin"' \
    '  if [ -e "$c/move-line" ]; then cat "$c/move-line"; else echo "tracker: move auto"; fi' \
    '  exit "$(cat "$c/move-exit" 2>/dev/null || echo 0)"' \
    'fi' \
    'if [ -e "$c/board-line" ]; then cat "$c/board-line"; else echo "tracker: off"; fi' \
    'exit "$(cat "$c/board-exit" 2>/dev/null || echo 0)"' >"$c/base/.claude/skills/feat/scripts/tracker.sh"
  for a in $FEAT_AGENTS; do printf -- '---\nname: feat-%s\n---\n' "$a" >"$c/base/.claude/agents/feat-$a.md"; done
  export PF_CASE="$c/case" HOME="$c/home"
  pf_path="$PATH"
  # the lens skills, where `npx skills add -g` puts them
  skill_in home security-and-hardening performance-optimization
  wip_rule "$HOME/.claude/settings.json"
}

# wip_rule <settings file>: a Claude Code settings file whose allow list holds
# the rule for a move's temporary commit
wip_rule() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' '{' '  "permissions": {' '    "allow": [' \
    '      "Bash(git -c commit.gpgsign=false commit --no-verify -m \"logistics-wip: *)"' \
    '    ]' '  }' '}' >"$1"
}

# git_wrap: from now on in this case, preflight's git calls go through a
# wrapper that logs them to $PF_CASE/git-calls; with $PF_CASE/fail-ls-remote
# present, `ls-remote --heads` fails as an unreachable remote does
git_wrap() {
  mkdir -p "$c/gitbin"
  # shellcheck disable=SC2016 # the wrapper's own text, expanded when it runs
  printf '%s\n' '#!/usr/bin/env bash' 'printf "%s\n" "$*" >>"${PF_CASE:?}/git-calls"' \
    'case " $* " in *" ls-remote --heads "*)' \
    '  if [ -e "$PF_CASE/fail-ls-remote" ]; then' \
    '    echo "fatal: unable to access origin: Could not resolve host" >&2; exit 128' \
    '  fi ;;' 'esac' \
    "exec '$real_git' \"\$@\"" >"$c/gitbin/git"
  chmod +x "$c/gitbin/git"
  pf_path="$c/gitbin:$PATH"
}

# no_git_network: no logged git call reached the remote
no_git_network() {
  local l
  [ -e "$PF_CASE/git-calls" ] || return 0
  while IFS= read -r l; do
    case " $l " in
      *' fetch '* | *' ls-remote '* | *' pull '* | *' push '* | *' clone '*) fail "git reached the remote: $l" ;;
    esac
  done <"$PF_CASE/git-calls"
}

# git_called <word>: a logged git call has that subcommand
git_called() {
  [ -e "$PF_CASE/git-calls" ] && grep -q -- " $1 " "$PF_CASE/git-calls"
}

# second_worktree: wt2, a worktree of the base commit (no brief in it)
second_worktree() {
  git -C "$top" worktree add -q --detach "$c/wt2" base 2>/dev/null
  wt2="$(cd "$c/wt2" && pwd -P)"
}

# on_origin <path> <line>...: commit that file with those lines on origin's
# main through a scratch clone, so only preflight's fetch brings it to the
# case's repo
on_origin() {
  local f="$1" d="$c/push"
  shift
  [ -d "$d" ] || git clone -q "$org" "$d" 2>/dev/null
  mkdir -p "$d/$(dirname "$f")"
  printf '%s\n' "$@" >"$d/$f"
  git -C "$d" add -A
  git -C "$d" commit -q -m "$f"
  git -C "$d" push -q origin HEAD:main 2>/dev/null
}

# issue7: the stub gh knows o/r#7
issue7() { printf 'MEMBER\tSave button crashes\n' >"$PF_CASE/issue-o-r-7"; }

# pre <args>...: preflight.sh with exactly these arguments, from the top
# level; rc, raw, out (the case dir written @C@, the top level @TOP@);
# stderr must stay empty
pre() { pre_in "$top" "$@"; }
pre_in() {
  local d="$1"
  shift
  rc=0
  raw="$(cd "$d" && PATH="$pf_path" bash "$pf" "$@" 2>"$work/stderr")" || rc=$?
  out="${raw//"$top"/@TOP@}"
  out="${out//"$c"/@C@}"
  [ ! -s "$work/stderr" ] || fail "stderr not empty"
}

expect_exit() { [ "$rc" = "$1" ] || fail "exit $rc, want $1"; }

# expect_line <line>: the output holds that exact line
expect_line() {
  local l
  while IFS= read -r l; do [ "$l" != "$1" ] || return 0; done <<<"$out"
  fail "no line: $1"
}

# expect_no_key <key>: no line starts `<key>: `
expect_no_key() {
  local l
  while IFS= read -r l; do [[ "$l" != "$1: "* ]] || fail "unexpected line: $l"; done <<<"$out"
}

# expect_last <line>: the last output line
expect_last() {
  local l
  l="$(printf '%s\n' "$out" | tail -n 1)"
  [ "$l" = "$1" ] || fail "last line: $l, want $1"
}

# expect_usage: exit 2, one `preflight: usage: ` line and nothing else
expect_usage() {
  expect_exit 2
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line"
  [[ "$out" == 'preflight: usage: '* ]] || fail "not a usage line"
}

# golden <name>: out against expected/<name>.out
golden() {
  if [ "$update" = 1 ]; then
    printf '%s\n' "$out" >"$ex/$1.out"
    updated=1
    return 0
  fi
  [ -f "$ex/$1.out" ] || fail "no golden $ex/$1.out"
  [ "$out" = "$(cat "$ex/$1.out")" ] || fail "output differs from expected/$1.out"
}

# case_run <exit> <golden> <args>...: pre, its exit code and its golden
case_run() {
  local want="$1" g="$2"
  shift 2
  pre "$@"
  expect_exit "$want"
  golden "$g"
}

no_gh() { [ ! -s "$PF_CASE/gh-calls" ] || fail "gh was called: $(head -n 1 "$PF_CASE/gh-calls")"; }
gh_calls() { [ -s "$PF_CASE/gh-calls" ] && cat "$PF_CASE/gh-calls"; }

# --- bash 3.2 ------------------------------------------------------------------------

current="bash 3.2 constructs only"
if grep -nE -- 'declare -A|mapfile|readarray|,,\}|\^\^\}|declare -n|local -n|\[\[ -v|\[-[0-9]+\]|;;&|\|&' \
  "$src/preflight.sh"; then
  fail "preflight.sh uses a construct bash 3.2 lacks"
fi
ok

current="nothing read is evaluated: no eval, no source of read text"
if grep -vE '^[[:space:]]*#' "$src/preflight.sh" |
  grep -nE -- '(^[[:space:]]*|[;&|(!{][[:space:]]*|(then|do|else)[[:space:]]+)(eval|source|\.)([[:space:]]|$)'; then
  fail "preflight.sh evaluates or sources text"
fi
ok

# --- usage ---------------------------------------------------------------------------

new_case "usage: no skill, an unknown skill, too many arguments"
pre
expect_usage
pre brief x
expect_usage
pre feat x y z
expect_usage
pre feat x notslug
expect_usage
ok

new_case "usage: slug= is refused by /feat"
pre feat x slug=a-b
expect_usage
pre feat 'button crashes' 'slug=button crashes'
expect_usage
no_gh
ok

new_case "not a git repository (both modes)"
mkdir -p "$c/plain"
pre_in "$c/plain" feat x
expect_exit 2
[ "$out" = 'preflight: error: not a git repository' ] || fail "want the error line"
pre_in "$c/plain" feat worktree x off
expect_exit 2
[ "$out" = 'preflight: error: not a git repository' ] || fail "want the error line"
ok

# --- argument kinds ------------------------------------------------------------------

new_case "empty argument (feat, fix)"
case_run 0 feat-empty feat
pre feat '  '
expect_exit 0
golden feat-empty
case_run 0 fix-empty fix ''
ok

new_case "resume and rebase (feat)"
case_run 0 feat-resume feat resume
case_run 0 feat-rebase feat rebase
case_run 0 feat-rebase-12 feat 'rebase 12'
ok

new_case "resume and rebase (fix)"
case_run 0 fix-resume fix resume
pre fix 'rebase https://github.com/o/r/pull/12'
expect_exit 0
expect_line 'rebase target: https://github.com/o/r/pull/12'
no_gh
ok

new_case "longer arguments starting with resume or rebase: idea (feat)"
pre feat 'resume button crashes'
expect_exit 1
golden feat-idea-resume
pre feat 'rebase breaks on merge commits'
expect_exit 1
expect_line 'kind: idea'
expect_line 'pointer: /brief "rebase breaks on merge commits"'
ok

new_case "longer arguments starting with resume or rebase: symptom (fix)"
case_run 0 fix-symptom-resume fix 'resume button crashes' 'slug=resume button'
pre fix 'rebase breaks on merge commits' 'slug=rebase merge commits'
expect_exit 0
expect_line 'kind: symptom'
expect_line 'author: user'
no_gh
ok

new_case "an issue given to /feat: refused (#N, owner/repo#N, URL, another URL)"
case_run 1 feat-issue feat '#7'
pre feat 'o/r#7'
expect_exit 1
expect_line 'kind: issue'
expect_line 'pointer: /brief o/r#7'
pre feat 'https://github.com/o/r/issues/7'
expect_exit 1
expect_line 'pointer: /brief https://github.com/o/r/issues/7'
pre feat 'https://gitlab.com/g/p/-/issues/3'
expect_exit 1
expect_line 'kind: issue'
expect_no_key install
no_gh
ok

new_case "a brief given to /fix: refused (path, file starting # Brief:)"
case_run 1 fix-brief fix specs/briefs/x.md
brief "$top/docs/elsewhere.md"
pre fix docs/elsewhere.md
expect_exit 1
expect_line 'kind: brief'
expect_line 'pointer: /feat docs/elsewhere.md'
expect_no_key install
ok

new_case "a brief path and a short name (feat)"
case_run 0 feat-brief feat specs/briefs/x.md
pre feat x
expect_exit 0
golden feat-brief
pre feat "$top/specs/briefs/x.md"
expect_exit 0
golden feat-brief
ok

new_case "a GitHub issue (fix): #N, owner/repo#N, URL forms"
printf 'MEMBER\tSave button crashes\n' >"$PF_CASE/issue-o-r-7"
case_run 0 fix-issue fix '#7'
[ "$(gh_calls)" = "$(printf '%s\n' 'repo view --json nameWithOwner --jq .nameWithOwner' \
  'api repos/o/r/issues/7 --jq [.author_association, .title] | @tsv')" ] || fail "gh calls: $(gh_calls)"
for arg in 'o/r#7' 'https://github.com/o/r/issues/7' 'https://github.com/o/r/issues/7/' \
  'https://github.com/o/r/issues/7#issuecomment-1' 'https://github.com/o/r/issues/7?x=1'; do
  pre fix "$arg"
  expect_exit 0
  expect_line 'kind: issue'
  expect_line 'github: yes'
  expect_line 'title: Save button crashes'
  expect_line 'author: MEMBER'
  expect_line 'issue: o/r#7'
done
ok

new_case "another URL (fix): github: no, its last path segment"
case_run 0 fix-other-url fix 'https://gitlab.com/g/p/-/issues/3?tab=x#note'
no_gh
pre fix 'https://github.com.evil/o/r/issues/1'
expect_exit 0
expect_line 'github: no'
expect_line 'author: unknown'
pre fix 'https://github.com/o/r/issues/1/comments'
expect_exit 0
expect_line 'github: no'
pre fix 'https://github.com/o/../issues/1'
expect_exit 0
expect_line 'github: no'
no_gh
ok

new_case "parts that fail the checks: not an issue (../x#1, o/..#1)"
pre fix '../x#1' 'slug=x one'
expect_exit 0
expect_line 'kind: symptom'
pre fix 'o/..#1' 'slug=x one'
expect_exit 0
expect_line 'kind: symptom'
pre fix '#0' 'slug=x zero'
expect_exit 0
expect_line 'kind: symptom'
pre feat '../x#1'
expect_exit 1
expect_line 'kind: idea'
no_gh
ok

new_case "an argument holding ' and \$(touch pwned): printed as data"
hostile="it's \$(touch pwned) and \`touch pwned2\`"
case_run 0 fix-hostile fix "$hostile" "slug=it's \$(touch pwned)"
pre feat "$hostile"
expect_exit 1
expect_line "pointer: /brief \"$hostile\""
[ ! -e "$top/pwned" ] && [ ! -e "$top/pwned2" ] && [ ! -e "$c/pwned" ] || fail "a command ran"
no_gh
ok

new_case "a symptom's title: its first ten words, one line"
pre fix "one two three four five six seven eight nine ten eleven"$'\n'"twelve" 'slug=one two'
expect_exit 0
expect_line 'title: one two three four five six seven eight nine ten'
pre fix 'a * glob' 'slug=a glob'
expect_line 'title: a * glob'
ok

# --- brief ---------------------------------------------------------------------------

new_case "brief fields with line counts, map and issue"
brief "$top/specs/briefs/full.md" '# Brief: Full one' '- Size: large — ~30 tasks, two scripts' \
  '- Short name: full' '- Kind: feat' '- Map: specs/maps/m.md#full' '- Issue: #12'
case_run 0 brief-full feat full
ok

new_case "normal reads as medium, big as large"
brief "$top/specs/briefs/n.md" '# Brief: N' '- Size: normal - older brief' '- Short name: n'
pre feat n
expect_exit 0
expect_line 'size: medium'
expect_line 'size note: older brief'
brief "$top/specs/briefs/b.md" '# Brief: B' '- Size: Big' '- Short name: b'
pre feat b
expect_exit 0
expect_line 'size: large'
expect_line 'size note: none'
ok

new_case "tiny and huge stop with their pointers"
brief "$top/specs/briefs/t.md" '# Brief: T' '- Size: tiny — one line' '- Short name: t'
case_run 1 brief-tiny feat t
brief "$top/specs/briefs/h.md" '# Brief: H' '- Size: huge' '- Short name: h'
pre feat h
expect_exit 1
expect_line "pointer: /brief @TOP@/specs/briefs/h.md"
expect_no_key size
expect_no_key install
ok

new_case "missing fields and an empty Behaviour stop"
printf '%s\n' '# Brief: Bare' '- Size: whatever' '' '## Behaviour' '' '## Acceptance' '- a' \
  >"$top/specs/briefs/bare.md"
case_run 1 brief-lacks feat bare
printf '%s\n' '# Brief: No sections' '- Size: small' '- Short name: ns' >"$top/specs/briefs/ns.md"
pre feat ns
expect_exit 1
expect_last 'stop: brief lacks behaviour, acceptance'
ok

new_case "no brief by that name: every path searched"
second_worktree
case_run 1 brief-none feat nope
ok

new_case "a name in two worktrees: several candidates, nothing else checked"
second_worktree
brief "$wt2/specs/briefs/x.md"
case_run 0 brief-several feat x
expect_no_key install
ok

new_case "brief in checkout: no for a brief in another worktree or elsewhere"
second_worktree
brief "$wt2/specs/briefs/y.md" '# Brief: Y' '- Size: small' '- Short name: y'
pre feat y
expect_exit 0
expect_line "brief: @C@/wt2/specs/briefs/y.md"
expect_line 'brief in checkout: no'
brief "$top/docs/x-copy.md"
pre feat docs/x-copy.md
expect_exit 0
expect_line 'brief: @TOP@/docs/x-copy.md'
expect_line 'brief in checkout: no'
ok

new_case "hostile text in a brief: printed as data"
brief "$top/specs/briefs/evil.md" "# Brief: \$(touch pwned) \`id\`"$'\t'"x"$'\r' '- Size: small'$'\r' \
  '- Short name: evil' "- Issue: #1; rm -rf ~"
case_run 0 brief-hostile feat evil
[ ! -e "$top/pwned" ] || fail "a command ran"
ok

# --- install -------------------------------------------------------------------------

new_case "missing .specify/"
command rm -rf -- "$top/.specify"
case_run 1 install-no-specify feat x
pre fix '#7'
expect_exit 1
expect_last 'stop: .specify/ is missing: run specify init --here --integration claude'
no_gh
ok

new_case "missing agents"
command rm -f -- "$c/base/.claude/agents/feat-shipper.md" "$c/base/.claude/agents/feat-tasker.md"
case_run 1 install-no-agent feat x
pre fix resume
expect_exit 1
expect_last 'stop: agents not installed: feat-shipper (install or update logistics)'
ok

new_case "agents found in every layout (.agent.md beside the skill, the project, HOME)"
command rm -rf -- "$c/base/.claude/agents"
mkdir -p "$c/base/.claude/agents" "$top/.claude/agents" "$HOME/.claude/agents"
printf 'x\n' >"$c/base/.claude/agents/feat-specifier.agent.md"
printf 'x\n' >"$c/base/.claude/agents/feat-planner.agent.md"
printf 'x\n' >"$top/.claude/agents/feat-design-reviewer.md"
printf 'x\n' >"$top/.claude/agents/feat-tasker.md"
for a in implementer code-reviewer shipper; do printf 'x\n' >"$HOME/.claude/agents/feat-$a.md"; done
pre feat x
expect_exit 0
expect_line 'install: ok'
ok

new_case "agents through a symlinked skill dir (the logical path)"
mkdir -p "$c/link/.claude/skills" "$c/link/.claude/agents"
ln -s "$c/base/.claude/skills/feat" "$c/link/.claude/skills/feat"
command rm -rf -- "$c/base/.claude/agents"
for a in $FEAT_AGENTS; do printf 'x\n' >"$c/link/.claude/agents/feat-$a.md"; done
pf="$c/link/.claude/skills/feat/scripts/preflight.sh"
pre feat x
expect_exit 0
expect_line 'install: ok'
ok

new_case "missing bug skills (fix): all three needed, project or HOME; unknown version"
command rm -rf -- "$top/.specify/extensions" "$top/.claude/skills"
case_run 1 install-no-bug fix '#7'
no_gh
skill_in home speckit-bug-assess
pre fix '#7'
expect_exit 1
expect_last 'stop: the bug extension is missing (speckit-bug-fix, speckit-bug-test not found): run specify extension add bug in this project'
skill_in project speckit-bug-fix
skill_in home speckit-bug-test
printf 'MEMBER\tT\n' >"$PF_CASE/issue-o-r-7"
pre fix '#7'
expect_exit 0
expect_line 'install: ok'
expect_line 'bug extension: unknown'
ok

new_case "bug extension: version from the extension: mapping, never speckit_version"
yml="$top/.specify/extensions/bug/extension.yml"
printf '%s\n' 'requires:' '  speckit_version: ">=0.9.0"' '  version: "9.9"' 'extension:' '  id: bug' \
  '  # a comment' '    version: nested' "  version: '2.0.1'  # pinned" 'hooks: {}' >"$yml"
pre fix resume
expect_exit 0
expect_line 'bug extension: 2.0.1'
printf '%s\n' 'extension:' '  id: bug' 'requires:' '  speckit_version: ">=0.9.0"' '  version: 3' >"$yml"
pre fix resume
expect_line 'bug extension: unknown'
# shellcheck disable=SC2016 # a hostile value, never expanded
printf '%s\n' 'extension:' '  version: "1.0 $(x)"' >"$yml"
pre fix resume
expect_line 'bug extension: unknown'
command rm -f -- "$yml"
pre fix resume
expect_exit 0
expect_line 'bug extension: unknown'
ok

# --- skills read by path -------------------------------------------------------------

INSTALL_LINE='npx -y skills@1.7.6 add https://github.com/addyosmani/agent-skills/tree/0.6.13/skills -s interview-me security-and-hardening performance-optimization -a claude-code -g -y'
# lens_stop <names>: the lens stop as the output shows it (@TOP@ for the top level)
lens_stop() {
  printf 'stop: skills not installed: %s (searched @TOP@/.claude/skills and ~/.claude/skills; a skill only a plugin provides isn'\''t found): %s' "$1" "$INSTALL_LINE"
}
HOOK_STOP_TAIL=': install the skill, or disable the hook in .specify/extensions.yml (enabled: false on its entry)'

new_case "skills: the lens skills in HOME"
pre feat x
expect_exit 0
expect_line "skill security-and-hardening: @C@/home/.claude/skills/security-and-hardening/SKILL.md"
expect_line "skill performance-optimization: @C@/home/.claude/skills/performance-optimization/SKILL.md"
ok

new_case "skills: the lens skills in the project"
command rm -rf -- "$HOME/.claude/skills"
skill_in project security-and-hardening performance-optimization
pre feat x
expect_exit 0
expect_line "skill security-and-hardening: @TOP@/.claude/skills/security-and-hardening/SKILL.md"
expect_line "skill performance-optimization: @TOP@/.claude/skills/performance-optimization/SKILL.md"
ok

new_case "skills: in both, the project's wins"
skill_in project security-and-hardening
pre feat x
expect_exit 0
expect_line "skill security-and-hardening: @TOP@/.claude/skills/security-and-hardening/SKILL.md"
expect_line "skill performance-optimization: @C@/home/.claude/skills/performance-optimization/SKILL.md"
ok

new_case "skills: a missing lens skill stops with the install line (each, both)"
command rm -rf -- "$HOME/.claude/skills/security-and-hardening"
pre feat x
expect_exit 1
expect_last "$(lens_stop security-and-hardening)"
expect_no_key install
skill_in home security-and-hardening
command rm -rf -- "$HOME/.claude/skills/performance-optimization"
pre feat x
expect_exit 1
expect_last "$(lens_stop performance-optimization)"
command rm -rf -- "$HOME/.claude/skills/security-and-hardening"
case_run 1 skills-no-lens feat x
expect_last "$(lens_stop 'security-and-hardening, performance-optimization')"
no_gh
ok

new_case "skills: no HOME searches the project only"
skill_in project security-and-hardening
saved_home="$HOME"
unset HOME
pre feat x
export HOME="$saved_home"
expect_exit 1
expect_last "$(lens_stop performance-optimization)"
ok

new_case "skills: an allowed hook's skill is resolved, one line for two hooks"
skill_in project speckit-docs-update
on_origin .specify/extensions.yml 'hooks:' '  before_implement:' '  - extension: docs' '    command: speckit.docs.update' \
  '  after_implement:' '  - extension: docs' '    command: speckit.docs.update'
pre feat x
expect_exit 0
expect_line "skill speckit-docs-update: @TOP@/.claude/skills/speckit-docs-update/SKILL.md"
[ "$(printf '%s\n' "$out" | grep -c '^skill speckit-docs-update:')" = 1 ] || fail "want one line for the skill"
ok

new_case "skills: an allowed hook's skill missing stops, naming the hook"
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: docs' '    command: speckit.docs.update'
case_run 1 skills-hook-missing feat x
expect_line 'hooks allowed: after_implement: docs.speckit.docs.update'
expect_last "stop: allowed hooks whose skill isn't installed: after_implement: docs.speckit.docs.update (speckit-docs-update not found)$HOOK_STOP_TAIL"
expect_no_key slug
ok

new_case "skills: a hook with a non-speckit command, none or an empty name maps to no skill"
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: ext' '    command: ext.run' \
  '  - extension: notes' '  - extension: bare' '    command: speckit.'
pre feat x
expect_exit 1
expect_last "stop: allowed hooks whose skill isn't installed: after_implement: ext.ext.run (maps to no skill), after_implement: notes (maps to no skill), after_implement: bare.speckit. (maps to no skill)$HOOK_STOP_TAIL"
ok

new_case "skills: a hook that would commit gets a line when found, never a stop"
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: git' '    command: speckit.git.commit' \
  '  - extension: git' '    command: git.nothing'
pre feat x
expect_exit 0
expect_no_key 'skill speckit-git-commit'
skill_in project speckit-git-commit
pre feat x
expect_exit 0
expect_line "skill speckit-git-commit: @TOP@/.claude/skills/speckit-git-commit/SKILL.md"
expect_line 'hooks allowed: none'
ok

new_case "skills: a hook that won't run gets no line and no stop"
skill_in project speckit-docs-update
on_origin .specify/extensions.yml 'hooks:' '  before_plan:' '  - extension: docs' '    command: speckit.docs.update' \
  '  after_tasks:' '  - extension: other' '    command: other.run'
pre feat x
expect_exit 0
expect_no_key 'skill speckit-docs-update'
expect_line "hook won't run: before_plan: docs.speckit.docs.update → run it by hand: /speckit-docs-update"
ok

new_case "skills: /fix prints the bug skills after the lens skills; one missing stops"
issue7
pre fix '#7'
expect_exit 0
expect_line "skill speckit-bug-assess: @TOP@/.claude/skills/speckit-bug-assess/SKILL.md"
expect_line "skill speckit-bug-fix: @TOP@/.claude/skills/speckit-bug-fix/SKILL.md"
expect_line "skill speckit-bug-test: @TOP@/.claude/skills/speckit-bug-test/SKILL.md"
[[ "$out" == *$'\nskill security-and-hardening: '*$'\nskill performance-optimization: '*$'\nskill speckit-bug-assess: '*$'\nskill speckit-bug-fix: '*$'\nskill speckit-bug-test: '*$'\nslug: '* ]] || fail "skill lines out of order"
command rm -rf -- "$top/.claude/skills/speckit-bug-test"
pre fix '#7'
expect_exit 1
expect_last 'stop: the bug extension is missing (speckit-bug-test not found): run specify extension add bug in this project'
ok

new_case "skills: rebase needs no lens or hook skill; /fix rebase still needs the bug skills"
command rm -rf -- "$HOME/.claude/skills"
printf '%s\n' 'hooks:' '  after_implement:' '  - extension: ext' '    command: ext.run' >"$top/.specify/extensions.yml"
pre feat rebase
expect_exit 0
expect_no_key 'skill security-and-hardening'
expect_line 'hooks allowed: after_implement: ext.ext.run'
pre fix rebase
expect_exit 0
expect_line "skill speckit-bug-fix: @TOP@/.claude/skills/speckit-bug-fix/SKILL.md"
expect_no_key 'skill performance-optimization'
command rm -rf -- "$top/.claude/skills/speckit-bug-fix"
pre fix rebase
expect_exit 1
expect_last 'stop: the bug extension is missing (speckit-bug-fix not found): run specify extension add bug in this project'
ok

new_case "skills: resume resolves from the checkout, hooks from its file"
skill_in project speckit-mine-docs
printf '%s\n' 'hooks:' '  after_implement:' '  - extension: mine' '    command: speckit.mine.docs' >"$top/.specify/extensions.yml"
pre feat resume
expect_exit 0
expect_line "skill speckit-mine-docs: @TOP@/.claude/skills/speckit-mine-docs/SKILL.md"
command rm -rf -- "$top/.claude/skills/speckit-mine-docs"
pre feat resume
expect_exit 1
expect_last "stop: allowed hooks whose skill isn't installed: after_implement: mine.speckit.mine.docs (speckit-mine-docs not found)$HOOK_STOP_TAIL"
ok

# --- issue ---------------------------------------------------------------------------

new_case "issue in another repo: author unknown; same repo in another case: counts"
printf 'OWNER\tElsewhere\n' >"$PF_CASE/issue-other-r-3"
printf 'COLLABORATOR\tHere\n' >"$PF_CASE/issue-O-R-4"
pre fix 'other/r#3'
expect_exit 0
expect_line 'title: Elsewhere'
expect_line 'author: unknown'
expect_line 'issue: other/r#3'
pre fix 'O/R#4'
expect_exit 0
expect_line 'author: COLLABORATOR'
ok

new_case "issue: a title with tabs and newlines (escaped by @tsv), an odd association"
printf 'NONE\tA\\tB\\nC\n' >"$PF_CASE/issue-o-r-5"
printf 'weird value\tT\n' >"$PF_CASE/issue-o-r-6"
pre fix '#5'
expect_line 'title: A\tB\nC'
expect_line 'author: NONE'
pre fix '#6'
expect_line 'author: unknown'
ok

new_case "issue: a gh failure stops"
touch "$PF_CASE/fail-api"
case_run 1 issue-gh-fail fix '#7'
command rm -f -- "$PF_CASE/fail-api"
pre fix '#404'
expect_exit 1
expect_last 'stop: gh failed: gh: Not Found (HTTP 404)'
touch "$PF_CASE/fail-repo"
pre fix 'o/r#7'
expect_exit 1
expect_last 'stop: gh failed: HTTP 502: Bad Gateway'
ok

# --- board and base ------------------------------------------------------------------

new_case "board: off without .logistics.yml, its line when the check passes"
issue7
pre feat x
expect_exit 0
expect_line 'board: off'
# The file only has to exist: the stub tracker decides check's line.
printf 'project: x\n' >"$top/.logistics.yml"
printf 'tracker: ok users/u/projects/2 (Todo, In progress, In review)\n' >"$PF_CASE/board-line"
pre fix '#7'
expect_line 'board: tracker: ok users/u/projects/2 (Todo, In progress, In review)'
ok

new_case "board: off for a tracker: off check line (no tracker: key)"
issue7
printf '%s\n' 'gates:' '  feat:' '    plan: { size: hard }' >"$top/.logistics.yml"
printf 'tracker: off (no tracker: in .logistics.yml)\n' >"$PF_CASE/board-line"
pre feat x
expect_exit 0
expect_line 'board: off'
pre fix '#7'
expect_exit 0
expect_line 'board: off'
ok

new_case "board: a failing check stops before the fetch"
# The file only has to exist: the stub tracker decides check's line.
printf 'project: x\n' >"$top/.logistics.yml"
printf 'tracker: error: board users/u/projects/9 not found\n' >"$PF_CASE/board-line"
printf '1\n' >"$PF_CASE/board-exit"
git_wrap
case_run 1 board-fail feat x
expect_no_key default
no_git_network
pre fix 'button crashes' 'slug=button crashes'
expect_exit 1
expect_last 'stop: board check failed: tracker: error: board users/u/projects/9 not found'
ok

new_case "base: the fetch brings origin's new commits"
git_wrap
on_origin docs/new.md 'new'
pre feat x
expect_exit 0
expect_line 'default: main'
expect_line 'fetch: ok'
git_called fetch || fail "no fetch"
git -C "$top" cat-file -e refs/remotes/origin/main:docs/new.md 2>/dev/null || fail "origin/main not fetched"
ok

new_case "base: a failing fetch stops (exit 1)"
git -C "$top" remote set-url origin "$c/nonexistent.git"
pre feat x
expect_exit 1
expect_line 'default: main'
expect_no_key fetch
expect_no_key 'hooks allowed'
[[ "$(printf '%s\n' "$out" | tail -n 1)" == 'stop: git fetch origin main failed: '?* ]] || fail "want the fetch stop"
ok

new_case "base: no origin/HEAD, found through ls-remote --symref"
issue7
git -C "$top" symbolic-ref -d refs/remotes/origin/HEAD
git -C "$org" symbolic-ref HEAD refs/heads/trunk
git -C "$org" branch trunk main
pre fix '#7'
expect_exit 0
expect_line 'default: trunk'
expect_line 'fetch: ok'
ok

new_case "base: an unreachable remote and no origin/HEAD (exit 2)"
git -C "$top" symbolic-ref -d refs/remotes/origin/HEAD
git -C "$top" remote set-url origin "$c/nonexistent.git"
pre feat x
expect_exit 2
expect_last 'preflight: error: no default branch found'
pre fix '#7'
expect_exit 2
expect_last 'preflight: error: no default branch found'
ok

new_case "base: a hostile default branch name (exit 2)"
git -C "$top" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/-x
pre feat x
expect_exit 2
expect_last 'preflight: error: no default branch found'
git -C "$top" symbolic-ref -d refs/remotes/origin/HEAD
git -C "$org" symbolic-ref HEAD 'refs/heads/@{-1}' 2>/dev/null ||
  git -C "$org" symbolic-ref HEAD refs/heads/-x
pre feat x
expect_exit 2
expect_last 'preflight: error: no default branch found'
ok

new_case "base: a refused argument, resume and rebase reach no remote"
git_wrap
for arg in '#7' 'an idea' 'https://github.com/o/r/issues/7' resume rebase; do
  pre feat "$arg"
  expect_no_key fetch
done
pre fix specs/briefs/x.md
expect_exit 1
pre fix resume
expect_exit 0
expect_no_key default
no_git_network
pre feat x
git_called fetch || fail "the wrapper logged no fetch"
ok

# --- gates ---------------------------------------------------------------------------

GATES_YML=('gates:' '  feat:' '    plan:' '      size: hard' '  fix:' '    code-review: { size: { large: soft } }')

new_case "gates: origin's file through tracker.sh gates <skill>, not the checkout's (brief, issue, symptom)"
issue7
on_origin .logistics.yml "${GATES_YML[@]}"
printf '%s\n' 'gates:' '  feat:' '    implement: { size: soft }' >"$top/.logistics.yml"
printf 'tracker: gates feat.3=hard | plan.size=hard\n' >"$PF_CASE/gates-line"
git -C "$top" show refs/remotes/origin/main:.logistics.yml >/dev/null 2>&1 && fail "origin/main already has the file"
pre feat x
expect_exit 0
expect_line 'gates: feat.3=hard'
expect_line 'gates shown: plan.size=hard'
[ "$(cat "$PF_CASE/gates-args")" = 'gates feat' ] || fail "tracker arguments: $(cat "$PF_CASE/gates-args")"
[ "$(cat "$PF_CASE/gates-stdin")" = "$(printf '%s\n' "${GATES_YML[@]}")" ] || fail "tracker stdin is not origin's blob"
# the slot: right after board, before default; gates shown: right after gates:
[[ "$out" == *$'\nboard: '*$'\ngates: feat.3=hard\ngates shown: plan.size=hard\ndefault: main\n'* ]] ||
  fail "gates: and gates shown: not between board: and default:"
command rm -f -- "$PF_CASE/gates-args" "$PF_CASE/gates-stdin"
printf 'tracker: gates fix.4.large=soft fix.4.prose=soft | code-review.size.large=soft code-review.prose=soft\n' >"$PF_CASE/gates-line"
for args in "fix #7" 'fix button-crashes slug=button'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'gates: fix.4.large=soft fix.4.prose=soft'
  expect_line 'gates shown: code-review.size.large=soft code-review.prose=soft'
  [ "$(tail -n 1 "$PF_CASE/gates-args")" = 'gates fix' ] || fail "tracker arguments: $(cat "$PF_CASE/gates-args")"
  [ "$(cat "$PF_CASE/gates-stdin")" = "$(printf '%s\n' "${GATES_YML[@]}")" ] || fail "tracker stdin is not origin's blob"
done
ok

new_case "gates: no file on origin gives none, tracker.sh not called; a checkout-only file is not read"
issue7
printf '%s\n' 'gates:' '  feat:' '    plan: { size: hard }' >"$top/.logistics.yml"
for args in 'feat x' "fix #7" 'fix button-crashes slug=button'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'gates: none'
  expect_no_key 'gates shown'
done
[ ! -e "$PF_CASE/gates-args" ] || fail "tracker.sh gates called with no file on origin"
# a file whose gates are all auto: none, and no gates shown:
on_origin .logistics.yml 'gates:' '  feat:' '    plan: { size: auto }'
printf 'tracker: gates none\n' >"$PF_CASE/gates-line"
pre feat x
expect_exit 0
expect_line 'gates: none'
expect_no_key 'gates shown'
ok

new_case "gates: the parser's error stops with origin's name (exit 1)"
issue7
on_origin .logistics.yml 'gates:' '  feat:' '    7: hard'
printf 'tracker: error: .logistics.yml line 3: gates.feat.7: phases are keyed by name: write code-review: { size: hard }\n' >"$PF_CASE/gates-line"
printf '1\n' >"$PF_CASE/gates-exit"
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 3: gates.feat.7: phases are keyed by name: write code-review: { size: hard }'
expect_no_key gates
expect_no_key 'gates shown'
expect_no_key 'hooks allowed'
pre fix '#7'
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 3: gates.feat.7: phases are keyed by name: write code-review: { size: hard }'
expect_no_key slug
ok

new_case "gates: the real tracker.sh parses origin's section"
issue7
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
on_origin .logistics.yml '# repo gates' 'gates:' '  feat:' '    plan:' '      size: hard' \
  '    implement: { size: { large: soft, small: hard } }  # note' '    code-review:' '      prose: soft' \
  '  fix:' '    code-review: { size: { large: soft }, bugs: hard }'
pre feat x
expect_exit 0
expect_line 'gates: feat.3=hard feat.6.small=hard feat.6.large=soft feat.7.prose=soft'
expect_line 'gates shown: plan.size=hard implement.size.small=hard implement.size.large=soft code-review.prose=soft'
pre fix '#7'
expect_exit 0
expect_line 'gates: fix.4.large=soft fix.4.bugs=hard'
expect_line 'gates shown: code-review.size.large=soft code-review.bugs=hard'
# design-note, implement's own reason
on_origin .logistics.yml 'gates:' '  feat:' '    implement:' '      design-note: hard'
pre feat x
expect_exit 0
expect_line 'gates: feat.6.design-note=hard'
expect_line 'gates shown: implement.design-note=hard'
# the assessment's own reasons, after its size
on_origin .logistics.yml 'gates:' '  fix:' '    assess:' '      question: { small: soft }' \
  '      behaviour-change: soft' '      size: { medium: hard }'
pre fix '#7'
expect_exit 0
expect_line 'gates: fix.1.medium=hard fix.1.behaviour-change=soft fix.1.question.small=soft'
expect_line 'gates shown: assess.size.medium=hard assess.behaviour-change=soft assess.question.small=soft'
# the test's own reasons, after its size
on_origin .logistics.yml 'gates:' '  fix:' '    test:' '      needs-approval: soft' \
  '      cant-run-here: { large: hard }' '      size: { medium: hard }'
pre fix '#7'
expect_exit 0
expect_line 'gates: fix.3.medium=hard fix.3.cant-run-here.large=hard fix.3.needs-approval=soft'
expect_line 'gates shown: test.size.medium=hard test.cant-run-here.large=hard test.needs-approval=soft'
# quickstart step 3.4: a malformed origin blob stops setup with its line
on_origin .logistics.yml 'gates:' '  feat:' '    8: soft'
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 3: gates.feat.8: phases are keyed by name (feat: specify, plan, design-review, tasks, implement, code-review)'
golden gates-malformed
ok

# Each refused form of FR-018 stops setup with its line, through the real
# tracker.sh, before any gates: line; for both skills (the other skill's
# section is parsed too).
new_case "gates: every refused form stops setup (real tracker.sh)"
issue7
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
FEAT_NAMES='specify, plan, design-review, tasks, implement, code-review'
CR_REASONS='size, bugs, spec, standards, security, performance, cuts, readability, prose, disagree, bug-skip, judgement'
# refused <want message> <line>...: origin's file of those lines stops both skills
refused() {
  local want="$1" args
  shift
  on_origin .logistics.yml "$@"
  for args in 'feat x' "fix #7"; do
    # shellcheck disable=SC2086 # the words are the arguments
    pre $args
    expect_exit 1
    expect_last "stop: origin/main:.logistics.yml $want"
    expect_no_key gates
    expect_no_key 'gates shown'
  done
}
refused 'line 3: gates.feat.7: phases are keyed by name: write code-review: { size: hard }' \
  'gates:' '  feat:' '    7: hard'
refused 'line 3: gates.fix.4: phases are keyed by name: write code-review: { size: hard }' \
  'gates:' '  fix:' '    4: hard'
refused 'line 3: gates.feat.4: phases are keyed by name: write design-review: { size: hard }' \
  'gates:' '  feat:' '    4: hard'
refused 'line 3: gates.feat.6: phases are keyed by name: write implement: { size: { large: soft } }' \
  'gates:' '  feat:' '    6: { large: soft }'
refused 'line 3: gates.feat.plan takes reasons, not a value: write plan: { size: hard }' \
  'gates:' '  feat:' '    plan: hard'
refused 'line 3: gates.feat.implement: sizes go under size: write implement: { size: { large: soft } }' \
  'gates:' '  feat:' '    implement: { large: soft }'
refused 'line 4: cant-run-here is a gates.fix.test reason: gates.fix.fix does not take it' \
  'gates:' '  fix:' '    fix:' '      cant-run-here: hard'
refused 'line 4: gates.fix.test.needs-approval must be soft, hard, auto or { <size>: <value>, ... } on one line' \
  'gates:' '  fix:' '    test:' '      needs-approval: maybe'
refused 'line 4: prose is a code-review reason: gates.feat.design-review takes size only' \
  'gates:' '  feat:' '    design-review:' '      prose: soft'
refused 'line 4: design-note is a gates.feat.implement reason: gates.feat.plan does not take it' \
  'gates:' '  feat:' '    plan:' '      design-note: hard'
refused 'line 4: question is a gates.fix.assess reason: gates.feat.plan does not take it' \
  'gates:' '  feat:' '    plan:' '      question: soft'
refused "line 4: unknown reason criterion in gates.fix.code-review ($CR_REASONS)" \
  'gates:' '  fix:' '    code-review:' '      criterion: soft'
refused "line 4: unknown reason style in gates.feat.code-review ($CR_REASONS, criterion)" \
  'gates:' '  feat:' '    code-review:' '      style: soft'
refused "line 3: unknown phase review in gates.feat ($FEAT_NAMES)" \
  'gates:' '  feat:' '    review:'
refused 'line 4: gates.feat.code-review.prose must be soft, hard, auto or { <size>: <value>, ... } on one line' \
  'gates:' '  feat:' '    code-review:' '      prose: maybe'
ok

new_case "gates: resume and rebase print no gates: line"
on_origin .logistics.yml "${GATES_YML[@]}"
printf '%s\n' "${GATES_YML[@]}" >"$top/.logistics.yml"
for args in 'feat resume' 'feat rebase' 'fix resume' 'fix rebase'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key gates
done
[ ! -e "$PF_CASE/gates-args" ] || fail "tracker.sh gates called on resume or rebase"
ok

# --- humanize (specs/023-humanize-prose, contracts/setting.md) ----------------------------

HUM_ARGS=('feat x' 'fix #7' 'fix button-crashes slug=button')

new_case "humanize: on in each spelling prints humanize: on after gates (brief, issue, symptom)"
issue7
for v in 'on' 'On' 'ON' '"on"' "'On'" 'on # comment' '"on" # c'; do
  on_origin .logistics.yml '# repo settings' "humanize: $v"
  for args in "${HUM_ARGS[@]}"; do
    current="humanize: on as $v, $args"
    # shellcheck disable=SC2086 # the words are the arguments
    pre $args
    expect_exit 0
    expect_line 'humanize: on'
    [[ "$out" == *$'\ngates: none\nhumanize: on\ndefault: main\n'* ]] || fail "humanize: not between gates: and default:"
  done
done
ok

new_case "humanize: off for every other value prints and checks nothing"
issue7
for args in "${HUM_ARGS[@]}"; do
  current="humanize: no file, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key humanize
done
on_origin .logistics.yml '# repo settings'
for args in "${HUM_ARGS[@]}"; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key humanize
  printf '%s\n' "$out" >"$work/hum-base-${args%% *}-${args##* }"
done
for line in 'humanize: off' 'humanize: yes' 'humanize: true' 'humanize:' 'humanize: ' 'humanize:on' \
  'humanize: "on' "humanize: 'on" 'humanize: onn' 'humanize: on-ish' 'humanize: off # on'; do
  on_origin .logistics.yml '# repo settings' "$line"
  for args in "${HUM_ARGS[@]}"; do
    current="humanize: off as '$line', $args"
    # shellcheck disable=SC2086 # the words are the arguments
    pre $args
    expect_exit 0
    expect_no_key humanize
    [ "$out" = "$(cat "$work/hum-base-${args%% *}-${args##* }")" ] || fail "output differs from the same case without the key"
  done
done
current="humanize: off for every other value prints and checks nothing"
ok

new_case "humanize: the first top-level key counts"
issue7
on_origin .logistics.yml 'humanize: off' 'humanize: on'
for args in "${HUM_ARGS[@]}"; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key humanize
done
on_origin .logistics.yml 'humanize: on' 'humanize: off'
for args in "${HUM_ARGS[@]}"; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'humanize: on'
done
ok

new_case "humanize: nested is refused by the real tracker.sh, never read"
issue7
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
on_origin .logistics.yml 'tracker:' '  humanize: on'
for args in "${HUM_ARGS[@]}"; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 1
  expect_last 'stop: origin/main:.logistics.yml line 2: unknown key'
  expect_no_key humanize
done
on_origin .logistics.yml 'gates:' '  humanize: on'
for args in "${HUM_ARGS[@]}"; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 1
  expect_last 'stop: origin/main:.logistics.yml line 2: unknown skill humanize (feat or fix)'
  expect_no_key humanize
done
# beside a real gates section, the top-level key is skipped by the parser
on_origin .logistics.yml "${GATES_YML[@]}" 'humanize: on'
pre feat x
expect_exit 0
expect_line 'gates: feat.3=hard'
expect_line 'humanize: on'
ok

new_case "humanize: on passes with nothing extra installed"
issue7
on_origin .logistics.yml 'humanize: on'
for args in "${HUM_ARGS[@]}"; do
  current="humanize: on, nothing installed, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  [[ "$out" == *$'\ngates: none\nhumanize: on\ndefault: main\n'* ]] || fail "humanize: not between gates: and default:"
  expect_no_key stop
done
current="humanize: on passes with nothing extra installed"
ok

new_case "humanize: resume and rebase print no humanize: line"
on_origin .logistics.yml 'humanize: on'
printf 'humanize: on\n' >"$top/.logistics.yml"
for args in 'feat resume' 'feat rebase' 'fix resume' 'fix rebase'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key humanize
done
ok

# --- tdd (specs/028-tdd-opt-in, contracts/setup.md) --------------------------------------------

TDD_ARGS=('feat x' 'fix #7' 'fix button-crashes slug=button')

# tdd_cmd <name>: an executable <name> in the case's tddbin (first on
# preflight's PATH from now on) that writes $PF_CASE/ran-<name> when run
tdd_cmd() {
  mkdir -p "$c/tddbin"
  # shellcheck disable=SC2016 # the stub's own text, expanded when it runs
  printf '%s\n' '#!/usr/bin/env bash' ': >"${PF_CASE:?}/ran-'"$1"'"' >"$c/tddbin/$1"
  chmod +x "$c/tddbin/$1"
  case ":$pf_path:" in *":$c/tddbin:"*) ;; *) pf_path="$c/tddbin:$pf_path" ;; esac
}

new_case "tdd: no file, no block, off print no tdd: line"
issue7
for args in "${TDD_ARGS[@]}"; do
  current="tdd: no file, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key tdd
done
[ ! -e "$PF_CASE/tdd-args" ] || fail "tracker.sh tdd called with no file on origin"
on_origin .logistics.yml '# repo settings'
for args in "${TDD_ARGS[@]}"; do
  current="tdd: no block, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key tdd
  [ "$(tail -n 1 "$PF_CASE/tdd-args")" = tdd ] || fail "tracker arguments: $(cat "$PF_CASE/tdd-args")"
  [ "$(cat "$PF_CASE/tdd-stdin")" = '# repo settings' ] || fail "tracker stdin is not origin's blob"
done
current="tdd: no file, no block, off print no tdd: line"
ok

new_case "tdd: on with a command that resolves prints tdd: after humanize, never runs it"
issue7
tdd_cmd fasttest
on_origin .logistics.yml 'humanize: on' 'tdd:' '  enabled: on' '  command: fasttest -x'
printf 'tracker: tdd on fasttest -x\n' >"$PF_CASE/tdd-line"
for args in "${TDD_ARGS[@]}"; do
  current="tdd: on, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'tdd: fasttest -x'
  [[ "$out" == *$'\ngates: none\nhumanize: on\ntdd: fasttest -x\ndefault: main\n'* ]] || fail "tdd: not between humanize: and default:"
  expect_no_key stop
done
[ ! -e "$PF_CASE/ran-fasttest" ] || fail "the tdd command was run"
current="tdd: on with a command that resolves prints tdd: after humanize, never runs it"
# without humanize: right after gates
on_origin .logistics.yml 'tdd:' '  enabled: on' '  command: fasttest -x'
pre feat x
expect_exit 0
[[ "$out" == *$'\ngates: none\ntdd: fasttest -x\ndefault: main\n'* ]] || fail "tdd: not between gates: and default:"
# a builtin, and a relative path resolved from the checkout's top level
printf 'tracker: tdd on test -n x\n' >"$PF_CASE/tdd-line"
pre feat x
expect_exit 0
expect_line 'tdd: test -n x'
# shellcheck disable=SC2016 # the script's own text, expanded when it runs
printf '#!/bin/sh\n: >"$PF_CASE/ran-local"\n' >"$top/run-tests"
chmod +x "$top/run-tests"
printf 'tracker: tdd on ./run-tests --fast\n' >"$PF_CASE/tdd-line"
pre_in "$top/specs" feat x
expect_exit 0
expect_line 'tdd: ./run-tests --fast'
[ ! -e "$PF_CASE/ran-local" ] || fail "the tdd command was run"
ok

new_case "tdd: leading VAR=value words are skipped"
issue7
tdd_cmd fasttest
on_origin .logistics.yml 'tdd:' '  enabled: on' '  command: x'
printf 'tracker: tdd on CI=1 FOO=bar fasttest x\n' >"$PF_CASE/tdd-line"
for args in "${TDD_ARGS[@]}"; do
  current="tdd: VAR=value words, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'tdd: CI=1 FOO=bar fasttest x'
done
[ ! -e "$PF_CASE/ran-fasttest" ] || fail "the tdd command was run"
current="tdd: leading VAR=value words are skipped"
# only VAR=value words: no first word, not found
printf 'tracker: tdd on CI=1 FOO=bar\n' >"$PF_CASE/tdd-line"
pre feat x
expect_exit 1
expect_last 'stop: tdd is on and CI=1 FOO=bar isn'\''t found'
# a later word looking like VAR=value is the command's own
printf 'tracker: tdd on nosuch-runner CI=1\n' >"$PF_CASE/tdd-line"
pre feat x
expect_exit 1
expect_last 'stop: tdd is on and nosuch-runner CI=1 isn'\''t found'
ok

new_case "tdd: a first word that doesn't resolve stops before the hooks"
issue7
on_origin .logistics.yml 'tdd:' '  enabled: on' '  command: x'
printf 'tracker: tdd on nosuch-runner --all\n' >"$PF_CASE/tdd-line"
for args in "${TDD_ARGS[@]}"; do
  current="tdd: not found, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 1
  expect_last 'stop: tdd is on and nosuch-runner --all isn'\''t found'
  expect_no_key tdd
  expect_no_key 'hooks allowed'
  expect_no_key slug
done
current="tdd: a first word that doesn't resolve stops before the hooks"
# preflight.sh's own functions are not commands
printf 'tracker: tdd on first_line x\n' >"$PF_CASE/tdd-line"
pre feat x
expect_exit 1
expect_last 'stop: tdd is on and first_line x isn'\''t found'
# a glob is a word, never expanded
printf 'tracker: tdd on * x\n' >"$PF_CASE/tdd-line"
pre feat x
expect_exit 1
expect_last 'stop: tdd is on and * x isn'\''t found'
ok

new_case "tdd: the parser's error stops with origin's name"
issue7
on_origin .logistics.yml 'tdd:' '  enabled: on'
printf 'tracker: error: .logistics.yml: tdd.enabled is on and tdd.command is missing\n' >"$PF_CASE/tdd-line"
printf '1\n' >"$PF_CASE/tdd-exit"
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml: tdd.enabled is on and tdd.command is missing'
# a tracker.sh that prints no tdd line
command rm -f -- "$PF_CASE/tdd-exit"
printf 'tracker: something else\n' >"$PF_CASE/tdd-line"
pre fix '#7'
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml: tracker.sh tdd printed no tdd line'
ok

new_case "tdd: the real tracker.sh reads origin's block"
issue7
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
tdd_cmd fasttest
on_origin .logistics.yml 'tdd:' '  enabled: on'
for args in "${TDD_ARGS[@]}"; do
  current="tdd: real tracker, no command, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 1
  expect_last 'stop: origin/main:.logistics.yml: tdd.enabled is on and tdd.command is missing'
done
on_origin .logistics.yml 'tdd:' '  command: fasttest'
for args in "${TDD_ARGS[@]}"; do
  current="tdd: real tracker, no enabled, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 1
  expect_last 'stop: origin/main:.logistics.yml: tdd needs enabled: on or off'
done
on_origin .logistics.yml 'tdd:' '  enabled: OFF' '  command: nosuch-runner'
for args in "${TDD_ARGS[@]}"; do
  current="tdd: real tracker, off, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key tdd
done
on_origin .logistics.yml "${GATES_YML[@]}" 'tdd:' '  enabled: on' '  command: CI=1 fasttest -q  # fast'
for args in "${TDD_ARGS[@]}"; do
  current="tdd: real tracker, on, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'tdd: CI=1 fasttest -q'
done
[ ! -e "$PF_CASE/ran-fasttest" ] || fail "the tdd command was run"
current="tdd: the real tracker.sh reads origin's block"
ok

new_case "tdd: resume and rebase never call tracker.sh tdd"
on_origin .logistics.yml 'tdd:' '  enabled: on' '  command: nosuch-runner'
printf '%s\n' 'tdd:' '  enabled: on' '  command: nosuch-runner' >"$top/.logistics.yml"
printf 'tracker: tdd on nosuch-runner\n' >"$PF_CASE/tdd-line"
for args in 'feat resume' 'feat rebase' 'fix resume' 'fix rebase'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key tdd
done
[ ! -e "$PF_CASE/tdd-args" ] || fail "tracker.sh tdd called on resume or rebase"
ok

# --- secret-scan test paths (specs/032-secret-scan-fakes, contracts/config.md) -----------------

PATHS_LINE='tracker: secret-scan test-paths e2e/ *.stories.ts **/mocks/**'

new_case "test paths: no file, none print no test paths: line"
issue7
for args in "${TDD_ARGS[@]}"; do
  current="test paths: no file, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'test paths'
done
[ ! -e "$PF_CASE/paths-args" ] || fail "tracker.sh secret-scan called with no file on origin"
on_origin .logistics.yml '# repo settings'
for args in "${TDD_ARGS[@]}"; do
  current="test paths: none, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'test paths'
  [ "$(tail -n 1 "$PF_CASE/paths-args")" = secret-scan ] || fail "tracker arguments: $(cat "$PF_CASE/paths-args")"
  [ "$(cat "$PF_CASE/paths-stdin")" = '# repo settings' ] || fail "tracker stdin is not origin's blob"
done
current="test paths: no file, none print no test paths: line"
ok

new_case "test paths: printed after tdd, never expanded"
issue7
tdd_cmd fasttest
: >"$top/a.stories.ts"
on_origin .logistics.yml '# repo settings'
printf '%s\n' "$PATHS_LINE" >"$PF_CASE/paths-line"
for args in "${TDD_ARGS[@]}"; do
  current="test paths: $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  [[ "$out" == *$'\ngates: none\ntest paths: e2e/ *.stories.ts **/mocks/**\ndefault: main\n'* ]] ||
    fail "test paths: not between gates: and default:"
done
printf 'tracker: tdd on fasttest -x\n' >"$PF_CASE/tdd-line"
pre feat x
expect_exit 0
[[ "$out" == *$'\ntdd: fasttest -x\ntest paths: e2e/ *.stories.ts **/mocks/**\ndefault: main\n'* ]] ||
  fail "test paths: not after tdd:"
current="test paths: printed after tdd, never expanded"
ok

new_case "test paths: the parser's error stops with origin's name"
issue7
on_origin .logistics.yml 'secret-scan:' '  allow: x'
printf 'tracker: error: .logistics.yml line 2: unknown key in secret-scan (test-paths)\n' >"$PF_CASE/paths-line"
printf '1\n' >"$PF_CASE/paths-exit"
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 2: unknown key in secret-scan (test-paths)'
expect_no_key 'hooks allowed'
command rm -f -- "$PF_CASE/paths-exit"
printf 'tracker: something else\n' >"$PF_CASE/paths-line"
pre fix '#7'
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml: tracker.sh secret-scan printed no secret-scan line'
ok

new_case "test paths: the real tracker.sh reads origin's section"
issue7
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
on_origin .logistics.yml "${GATES_YML[@]}" 'secret-scan:' '  test-paths: ["e2e/", "*.stories.ts", "**/mocks/**"]'
for args in "${TDD_ARGS[@]}"; do
  current="test paths: real tracker, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'test paths: e2e/ *.stories.ts **/mocks/**'
done
on_origin .logistics.yml 'secret-scan:' '  test-paths: e2e/'
for args in "${TDD_ARGS[@]}"; do
  current="test paths: real tracker, a bad value, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 1
  expect_last 'stop: origin/main:.logistics.yml line 2: secret-scan.test-paths must be a one-line list of paths: ["e2e/", "*.stories.ts"]'
done
current="test paths: the real tracker.sh reads origin's section"
ok

new_case "test paths: resume and rebase never call tracker.sh secret-scan"
on_origin .logistics.yml '# repo settings'
printf '# repo settings\n' >"$top/.logistics.yml"
printf '%s\n' "$PATHS_LINE" >"$PF_CASE/paths-line"
for args in 'feat resume' 'feat rebase' 'fix resume' 'fix rebase'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'test paths'
done
[ ! -e "$PF_CASE/paths-args" ] || fail "tracker.sh secret-scan called on resume or rebase"
ok

# --- tool rewrites (specs/033-tool-rewrites, contracts/setting.md) ---------------------------------

new_case "tool rewrites: no file and the default print no line"
issue7
for args in "${TDD_ARGS[@]}"; do
  current="tool rewrites: no file, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'tool rewrites'
done
[ ! -e "$PF_CASE/rewrites-args" ] || fail "tracker.sh tool-rewrites called with no file on origin"
on_origin .logistics.yml '# repo settings'
for args in "${TDD_ARGS[@]}"; do
  current="tool rewrites: default, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'tool rewrites'
  [ "$(tail -n 1 "$PF_CASE/rewrites-args")" = tool-rewrites ] || fail "tracker arguments: $(cat "$PF_CASE/rewrites-args")"
  [ "$(cat "$PF_CASE/rewrites-stdin")" = '# repo settings' ] || fail "tracker stdin is not origin's blob"
done
current="tool rewrites: no file and the default print no line"
ok

new_case "tool rewrites: a list and [] print after tdd:"
issue7
tdd_cmd fasttest
on_origin .logistics.yml 'review:' '  tool-rewrites: [go.work.sum, poetry.lock]'
printf 'tracker: tool-rewrites [go.work.sum, poetry.lock]\n' >"$PF_CASE/rewrites-line"
for args in "${TDD_ARGS[@]}"; do
  current="tool rewrites: a list, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  [[ "$out" == *$'\ngates: none\ntool rewrites: [go.work.sum, poetry.lock]\ndefault: main\n'* ]] || fail "tool rewrites: not between gates: and default:"
done
current="tool rewrites: a list and [] print after tdd:"
printf 'tracker: tdd on fasttest\n' >"$PF_CASE/tdd-line"
printf 'tracker: tool-rewrites []\n' >"$PF_CASE/rewrites-line"
pre feat x
expect_exit 0
[[ "$out" == *$'\ntdd: fasttest\ntool rewrites: []\ndefault: main\n'* ]] || fail "tool rewrites: not between tdd: and default:"
ok

new_case "tool rewrites: a refused value and unexpected parser output stop"
issue7
on_origin .logistics.yml 'review:' '  tool-rewrites: x'
printf 'tracker: error: .logistics.yml line 2: review.tool-rewrites must be a one-line list of files, such as [go.work.sum], or [] for none\n' >"$PF_CASE/rewrites-line"
printf '1\n' >"$PF_CASE/rewrites-exit"
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 2: review.tool-rewrites must be a one-line list of files, such as [go.work.sum], or [] for none'
expect_no_key 'tool rewrites'
expect_no_key 'hooks allowed'
command rm -f -- "$PF_CASE/rewrites-exit"
printf 'tracker: something else\n' >"$PF_CASE/rewrites-line"
pre fix '#7'
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml: tracker.sh tool-rewrites printed no tool-rewrites line'
ok

new_case "tool rewrites: resume and rebase never call tracker.sh tool-rewrites"
on_origin .logistics.yml 'review:' '  tool-rewrites: [a.lock]'
printf '%s\n' 'review:' '  tool-rewrites: [a.lock]' >"$top/.logistics.yml"
printf 'tracker: tool-rewrites [a.lock]\n' >"$PF_CASE/rewrites-line"
for args in 'feat resume' 'feat rebase' 'fix resume' 'fix rebase'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'tool rewrites'
done
[ ! -e "$PF_CASE/rewrites-args" ] || fail "tracker.sh tool-rewrites called on resume or rebase"
ok

new_case "tool rewrites: the real tracker.sh reads origin's list"
issue7
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
on_origin .logistics.yml 'review:' '  tool-rewrites: [go.work.sum, "a b.lock"]  # ours'
for args in "${TDD_ARGS[@]}"; do
  current="tool rewrites: real tracker, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'tool rewrites: [go.work.sum, a b.lock]'
done
on_origin .logistics.yml 'review:' '  tool-rewrites: [go/*]'
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 2: review.tool-rewrites: go/* is a glob: list each file by its exact path'
ok

# --- move: and the note on a move's temporary commit (bug 164) ---------------------------------------

# no_wip_rule: no settings file of the case holds the rule
no_wip_rule() { command rm -f -- "$HOME/.claude/settings.json" "$top/.claude/settings.json" "$top/.claude/settings.local.json"; }
# the rule as a settings file holds it
MOVE_RULE='"Bash(git -c commit.gpgsign=false commit --no-verify -m \"logistics-wip: *)"'
# has_move_note: one move note, naming the rule
has_move_note() {
  [ "$(grep -c '^move note: ' <<<"$out")" = 1 ] || fail "not one move note"
  [[ "$(grep '^move note: ' <<<"$out")" == *"add $MOVE_RULE to permissions.allow"* ]] || fail "the move note does not name the rule"
}

new_case "move: the note names the rule on each run that can move, and stops nothing"
issue7
no_wip_rule
for args in "${TDD_ARGS[@]}"; do
  current="move: no rule, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  has_move_note
  [[ "$out" == *'or set move: ship'* ]] || fail "the note does not name the setting"
  expect_no_key move
done
[ ! -e "$PF_CASE/move-args" ] || fail "tracker.sh move called with no file on origin"
for args in 'feat rebase' 'fix rebase'; do
  current="move: no rule, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  has_move_note
  [[ "$out" != *'move: ship'* ]] || fail "rebase moves whatever move: says"
done
for args in feat 'feat resume' 'fix resume'; do
  current="move: no rule, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_no_key 'move note'
done
[ ! -e "$HOME/.claude/settings.json" ] && [ ! -e "$top/.claude/settings.json" ] && [ ! -e "$top/.claude/settings.local.json" ] ||
  fail "a settings file was written"
current="move: the note names the rule on each run that can move, and stops nothing"
ok

new_case "move: no note when a settings file holds the rule"
for f in "$HOME/.claude/settings.json" "$top/.claude/settings.json" "$top/.claude/settings.local.json"; do
  no_wip_rule
  current="move: no rule before $f"
  pre feat x
  has_move_note
  current="move: the rule in $f"
  wip_rule "$f"
  for args in 'feat x' 'feat rebase'; do
    # shellcheck disable=SC2086 # the words are the arguments
    pre $args
    expect_exit 0
    expect_no_key 'move note'
  done
done
# another git path is a rule too; the text outside a rule is not
no_wip_rule
printf '%s\n' '{"permissions":{"allow":["Bash(/usr/bin/git -c commit.gpgsign=false commit --no-verify -m \"logistics-wip: *)"]}}' >"$top/.claude/settings.json"
pre feat x
expect_no_key 'move note'
printf '%s\n' '{"note":"logistics-wip: commits"}' >"$top/.claude/settings.json"
pre feat x
has_move_note
current="move: no note when a settings file holds the rule"
ok

new_case "move: ship is shown and prints no note"
issue7
no_wip_rule
on_origin .logistics.yml 'move: ship'
printf 'tracker: move ship\n' >"$PF_CASE/move-line"
for args in "${TDD_ARGS[@]}"; do
  current="move: ship, $args"
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  [[ "$out" == *$'\ngates: none\nmove: ship\ndefault: main\n'* ]] || fail "move: not between gates: and default:"
  expect_no_key 'move note'
  [ "$(tail -n 1 "$PF_CASE/move-args")" = move ] || fail "tracker arguments: $(cat "$PF_CASE/move-args")"
  [ "$(cat "$PF_CASE/move-stdin")" = 'move: ship' ] || fail "tracker stdin is not origin's blob"
done
printf 'tracker: move auto\n' >"$PF_CASE/move-line"
pre feat x
expect_no_key move
has_move_note
current="move: ship is shown and prints no note"
ok

new_case "move: a refused value and unexpected parser output stop"
issue7
on_origin .logistics.yml 'move: never'
printf 'tracker: error: .logistics.yml line 1: move must be auto (a run follows main) or ship (main comes in at the ship)\n' >"$PF_CASE/move-line"
printf '1\n' >"$PF_CASE/move-exit"
pre feat x
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml line 1: move must be auto (a run follows main) or ship (main comes in at the ship)'
expect_no_key 'hooks allowed'
command rm -f -- "$PF_CASE/move-exit"
printf 'tracker: something else\n' >"$PF_CASE/move-line"
pre fix '#7'
expect_exit 1
expect_last 'stop: origin/main:.logistics.yml: tracker.sh move printed no move line'
ok

new_case "move: the real tracker.sh reads origin's setting"
no_wip_rule
cp "$src/tracker.sh" "$src/secret-scan.sh" "$c/base/.claude/skills/feat/scripts/"
on_origin .logistics.yml 'move: "ship"  # ours'
pre feat x
expect_exit 0
expect_line 'move: ship'
on_origin .logistics.yml 'move: later'
pre feat x
expect_exit 1
# the first section read stops on it, with the same line
expect_last 'stop: origin/main:.logistics.yml line 1: move must be auto (a run follows main) or ship (main comes in at the ship)'
ok

# --- hooks ---------------------------------------------------------------------------

# Spec Kit's own layout (PyYAML: indentless lists), with a disabled hook and
# keys the reader skips
SPECKIT_HOOKS=(
  'installed:' '- git' '- docs' 'settings:' '  auto_execute_hooks: true' 'hooks:'
  '  before_specify:' '  - extension: git' '    command: speckit.git.feature' '    enabled: true'
  '    optional: false' '    prompt: Execute speckit.git.feature?' '    description: Create a feature branch'
  '    condition: null'
  '  after_implement:' '  - extension: git' '    command: speckit.git.commit' '    enabled: true'
  '  - extension: docs' '    command: speckit.docs.update'
  '  before_implement:' '  - extension: lint' '    command: speckit.lint.run' '    enabled: false'
  '  after_plan: []'
)

new_case "hooks: Spec Kit's file on origin (feat brief: won't run, would commit, allowed)"
skill_in project speckit-docs-update
on_origin .specify/extensions.yml "${SPECKIT_HOOKS[@]}"
case_run 0 hooks-feat feat x
ok

new_case "hooks: Spec Kit's file on origin (fix issue: only branch-or-commit hooks)"
issue7
skill_in project speckit-docs-update
on_origin .specify/extensions.yml "${SPECKIT_HOOKS[@]}"
case_run 0 hooks-fix fix '#7'
expect_no_key "hook won't run"
ok

new_case "hooks: indented lists, quotes, comments, a hook under two keys"
skill_in project speckit-docs-update
on_origin .specify/extensions.yml 'hooks:' '  # the hooks' '  after_implement:' \
  '    - extension: "docs"' "      command: 'speckit.docs.update'   # inline" '      enabled: Yes' \
  '      description: >' '        folded text: with a colon' '        and - more' \
  '    -' '      extension: sync' '      command: push-all' \
  '  before_implement: {}' '  after_tasks: null' '  before_analyze: ~' \
  '  before_tasks:' '    - extension: sync' '      command: push-all' '      enabled: OFF' \
  '  after_specify:' '    - extension: sync' '      command: push-all'
pre feat x
expect_exit 0
expect_line "hook won't run: after_specify: sync.push-all → run it by hand: /push-all"
expect_line 'hook would branch or commit: after_implement: sync.push-all → run it by hand: /push-all'
expect_line 'hooks allowed: after_implement: docs.speckit.docs.update'
[ "$(printf '%s\n' "$out" | grep -c "^hook won't run:")" = 1 ] || fail "a disabled hook listed"
ok

new_case "hooks: {}, an empty file, no file"
issue7
pre feat x
expect_line 'hooks allowed: none'
on_origin .specify/extensions.yml 'installed: []' 'hooks: {}'
pre feat x
expect_exit 0
expect_line 'hooks allowed: none'
on_origin .specify/extensions.yml ''
pre fix '#7'
expect_exit 0
expect_line 'hooks allowed: none'
ok

new_case "hooks: flagged by name (push, autocommit, open-pr, gitflow, pull requests, amend, squash, cherry-pick), not prompt or stage"
skill_in project speckit-ext-prompt speckit-ext-stage speckit-notes-list
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' \
  '  - extension: shipit' '    command: release.push' \
  '  - extension: ext' '    command: autocommit' \
  '  - extension: ext' '    command: ext.open-pr' \
  '  - extension: ext' '    command: speckit.ext.prompt' \
  '  - extension: ext' '    command: speckit.ext.stage' \
  '  - extension: ext' '    command: ext.tag_all' \
  '  - extension: worktree-tools' '    command: speckit.wt.add' \
  '  - extension: gitflow' '    command: start' \
  '  - extension: ext' '    command: ext.gitflow' \
  '  - extension: ext' '    command: create-pull-request' \
  '  - extension: ext' '    command: pull_request' \
  '  - extension: ext' '    command: openpullrequest' \
  '  - extension: ext' '    command: amend-last' \
  '  - extension: ext' '    command: squash' \
  '  - extension: ext' '    command: cherry-pick' \
  '  - extension: notes' '    command: speckit.notes.list'
pre fix 'button crashes' 'slug=button crashes'
expect_exit 0
expect_line 'hook would branch or commit: after_implement: shipit.release.push → run it by hand: /release-push'
expect_line 'hook would branch or commit: after_implement: ext.autocommit → run it by hand: /autocommit'
expect_line 'hook would branch or commit: after_implement: ext.ext.open-pr → run it by hand: /ext-open-pr'
expect_line 'hook would branch or commit: after_implement: ext.ext.tag_all → run it by hand: /ext-tag_all'
expect_line 'hook would branch or commit: after_implement: worktree-tools.speckit.wt.add → run it by hand: /speckit-wt-add'
expect_line 'hook would branch or commit: after_implement: gitflow.start → run it by hand: /start'
expect_line 'hook would branch or commit: after_implement: ext.ext.gitflow → run it by hand: /ext-gitflow'
expect_line 'hook would branch or commit: after_implement: ext.create-pull-request → run it by hand: /create-pull-request'
expect_line 'hook would branch or commit: after_implement: ext.pull_request → run it by hand: /pull_request'
expect_line 'hook would branch or commit: after_implement: ext.openpullrequest → run it by hand: /openpullrequest'
expect_line 'hook would branch or commit: after_implement: ext.amend-last → run it by hand: /amend-last'
expect_line 'hook would branch or commit: after_implement: ext.squash → run it by hand: /squash'
expect_line 'hook would branch or commit: after_implement: ext.cherry-pick → run it by hand: /cherry-pick'
expect_line 'hooks allowed: after_implement: ext.speckit.ext.prompt, after_implement: ext.speckit.ext.stage, after_implement: notes.speckit.notes.list'
ok

new_case "hooks: read from the fetched origin, not the checkout (brief, issue, symptom)"
issue7
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: git' '    command: speckit.git.commit'
printf '%s\n' 'hooks:' '  after_implement:' '  - extension: mine' '    command: mine.commit' \
  >"$top/.specify/extensions.yml"
! git -C "$top" cat-file -e refs/remotes/origin/main:.specify/extensions.yml 2>/dev/null ||
  fail "origin/main already has the file"
for args in 'feat x' "fix #7" 'fix button-crashes slug=button'; do
  # shellcheck disable=SC2086 # the words are the arguments
  pre $args
  expect_exit 0
  expect_line 'hook would branch or commit: after_implement: git.speckit.git.commit → run it by hand: /speckit-git-commit'
  if [[ "$out" == *mine* ]]; then fail "a local-only hook listed"; fi
done
ok

new_case "hooks: resume and rebase read the checkout's file (rebase: implement part only)"
skill_in project speckit-mine-plan speckit-mine-docs
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: git' '    command: speckit.git.commit'
printf '%s\n' 'hooks:' '  before_plan:' '  - extension: mine' '    command: speckit.mine.plan' \
  '  after_implement:' '  - extension: mine' '    command: mine.commit' '  - extension: mine' '    command: speckit.mine.docs' \
  >"$top/.specify/extensions.yml"
case_run 0 hooks-resume feat resume
case_run 0 hooks-rebase feat rebase
pre fix resume
expect_exit 0
expect_line 'hook would branch or commit: after_implement: mine.mine.commit → run it by hand: /mine-commit'
expect_line 'hooks allowed: before_plan: mine.speckit.mine.plan, after_implement: mine.speckit.mine.docs'
if [[ "$out" == *git.commit* ]]; then fail "origin's hook listed"; fi
ok

# hooks_bad <line> <file line>...: that file in the checkout stops `resume` at
# that line (exit 1)
hooks_bad() {
  local n="$1"
  shift
  printf '%s\n' "$@" >"$top/.specify/extensions.yml"
  pre feat resume
  expect_exit 1
  expect_last "stop: .specify/extensions.yml can't be read as data (line $n); it may hide a hook that commits"
  expect_no_key 'hooks allowed'
}

new_case "hooks: what the reader can't read stops (exit 1)"
hooks_bad 2 'hooks:' $'\tafter_implement: []'
hooks_bad 3 'hooks:' '  after_implement:' $'  -\textension: git'
hooks_bad 3 'hooks:' '  after_implement:' '  - {extension: git, command: x}'
hooks_bad 3 'hooks:' '  after_implement:' '  - extension: &a git'
hooks_bad 3 'hooks:' '  after_implement:' '  - extension: !!str git'
hooks_bad 5 'hooks:' '  after_implement:' '  - extension: x' '    command: a' '      b'
hooks_bad 2 'hooks:' '  Before-Implement: []'
hooks_bad 2 'hooks:' '  "after_implement": []'
hooks_bad 1 'hooks: {after_implement: []}'
hooks_bad 2 'hooks: {}' '  after_implement: []'
hooks_bad 4 'hooks:' '  after_implement:' '  - extension: x' ' stray'
hooks_bad 3 'hooks:' '  after_implement:' '  - command: speckit.x' '    enabled: true'
hooks_bad 4 'hooks:' '  after_implement:' '  - extension: x' '    enabled: maybe'
hooks_bad 4 'hooks:' '  after_implement:' '  - extension: x' '    enabled: "false"'
hooks_bad 3 'hooks:' '  after_implement:' '    extension: x'
hooks_bad 3 'hooks:' '  after_implement: []' '  - extension: x'
hooks_bad 1 'just text'
hooks_bad 2 'hooks:' '- extension: x'
ok

new_case "hooks: hostile values are refused or skipped, never run"
skill_in project speckit-docs-update
# shellcheck disable=SC2016 # hostile text, never expanded
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: docs' \
  '    command: speckit.docs.update' '    description: $(touch pwned) `touch pwned2`' \
  '    prompt: "; touch pwned3"'
pre feat x
expect_exit 0
expect_line 'hooks allowed: after_implement: docs.speckit.docs.update'
# shellcheck disable=SC2016 # hostile text, never expanded
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: docs' \
  '    command: $(touch pwned)'
case_run 1 hooks-hostile feat x
# shellcheck disable=SC2016 # hostile text, never expanded
on_origin .specify/extensions.yml 'hooks:' '  after_implement:' '  - extension: docs' \
  '    command: "x; touch pwned"'
pre fix '#7'
expect_exit 1
expect_last "stop: origin/main:.specify/extensions.yml can't be read as data (line 4); it may hide a hook that commits"
for p in pwned pwned2 pwned3; do
  [ ! -e "$top/$p" ] && [ ! -e "$c/$p" ] || fail "a command ran"
done
ok

# --- slug ----------------------------------------------------------------------------

# ls_remote_calls: how many `ls-remote --heads` calls the wrapper logged
ls_remote_calls() {
  if [ -e "$PF_CASE/git-calls" ]; then grep -c -- ' ls-remote --heads ' "$PF_CASE/git-calls" || true; else echo 0; fi
}

S7=7-save-button-crashes

new_case "slug: free, one ls-remote"
issue7
git_wrap
pre fix '#7'
expect_exit 0
expect_line "slug: $S7"
[ "$(ls_remote_calls)" = 1 ] || fail "ls-remote calls: $(ls_remote_calls)"
ok

new_case "slug: the bug dir in the fetched origin tree gives -2"
issue7
on_origin ".specify/bugs/$S7/assessment.md" 'x'
pre fix '#7'
expect_exit 0
expect_line "slug: $S7-2"
ok

new_case "slug: the bug dir in HEAD gives -2"
issue7
mkdir -p "$top/.specify/bugs/$S7"
printf 'x\n' >"$top/.specify/bugs/$S7/fix.md"
git -C "$top" add -A
git -C "$top" commit -q -m bug
pre fix '#7'
expect_exit 0
expect_line "slug: $S7-2"
ok

new_case "slug: a local branch gives -2"
issue7
git -C "$top" branch "fix-$S7"
pre fix '#7'
expect_exit 0
expect_line "slug: $S7-2"
ok

new_case "slug: a remote branch gives -2, two clashes -3, one ls-remote"
issue7
git_wrap
git -C "$org" branch "fix-$S7" main
git -C "$org" branch "fix-$S7-20" main
git -C "$org" branch "x/fix-$S7-2" main
pre fix '#7'
expect_exit 0
expect_line "slug: $S7-2"
git -C "$top" branch "fix-$S7-2"
pre fix '#7'
expect_exit 0
expect_line "slug: $S7-3"
on_origin ".specify/bugs/$S7-3/assessment.md" 'x'
git -C "$org" branch "fix-$S7-4" main
pre fix '#7'
expect_exit 0
expect_line "slug: $S7-5"
[ "$(ls_remote_calls)" = 3 ] || fail "ls-remote calls: $(ls_remote_calls) for 3 runs"
ok

new_case "slug: 40-character cap, two title words when three are too long, suffix trims"
printf 'MEMBER\tSupercalifragilistic expialidocious overflow here\n' >"$PF_CASE/issue-o-r-7"
pre fix '#7'
expect_exit 0
expect_line 'slug: 7-supercalifragilistic-expialidocious'
long='aaaaaaaaaa bbbbbbbbbb cccccccccc ddddddd'
pre fix 'long symptom' "slug=$long extra"
expect_exit 0
expect_line 'slug: aaaaaaaaaa-bbbbbbbbbb-cccccccccc-ddddddd'
git -C "$top" branch fix-aaaaaaaaaa-bbbbbbbbbb-cccccccccc-ddddddd
pre fix 'long symptom' "slug=$long"
expect_exit 0
expect_line 'slug: aaaaaaaaaa-bbbbbbbbbb-cccccccccc-ddddd-2'
# the trimmed base ends at a `-`, which is dropped
git -C "$top" branch fix-aaaaaaaaaa-bbbbbbbbbb-ccccccccccccccc-dd
pre fix 'long symptom' 'slug=aaaaaaaaaa bbbbbbbbbb ccccccccccccccc dd'
expect_exit 0
expect_line 'slug: aaaaaaaaaa-bbbbbbbbbb-ccccccccccccccc-2'
pre fix 'long symptom' "slug=$(printf 'a%.0s' {1..45})"
expect_exit 0
expect_line "slug: $(printf 'a%.0s' {1..40})"
ok

new_case "slug: a title with no word gives <N>; symptom words with none give bug"
printf 'MEMBER\t!!! ???\n' >"$PF_CASE/issue-o-r-7"
pre fix '#7'
expect_exit 0
expect_line 'slug: 7'
pre fix 'button crashes' 'slug=!!! ???'
expect_exit 0
expect_line 'slug: bug'
pre fix 'button crashes' "slug=Save it's \$(Broken)"
expect_exit 0
expect_line 'slug: save-it-s-broken'
ok

new_case "slug: a non-GitHub URL's last path segment (bug when it has no word)"
pre fix 'https://gitlab.com/g/p/-/issues/Login_Fails?tab=x#note'
expect_exit 0
expect_line 'slug: login-fails'
pre fix 'https://example.com/_/'
expect_exit 0
expect_line 'slug: bug'
no_gh
ok

new_case "slug: an unreachable remote during the check (exit 2)"
issue7
git_wrap
touch "$PF_CASE/fail-ls-remote"
pre fix '#7'
expect_exit 2
expect_last 'preflight: error: git ls-remote origin failed: fatal: unable to access origin: Could not resolve host'
expect_no_key slug
pre fix 'button crashes' 'slug=button crashes'
expect_exit 2
ok

new_case "slug: /fix ignores slug= for any kind but a symptom"
issue7
for arg in '#7' 'https://gitlab.com/g/p/-/issues/3' resume rebase 'rebase fails' specs/briefs/x.md; do
  pre fix "$arg"
  want_rc="$rc" want="$out"
  pre fix "$arg" slug=a-b
  [ "$rc" = "$want_rc" ] && [ "$out" = "$want" ] || fail "slug= changed the run of $arg (exit $rc, want $want_rc)"
done
pre fix '#7' slug=a-b
expect_exit 0
expect_line 'slug: 7-save-button-crashes'
pre fix 'rebase fails' 'slug=rebase fails'
expect_exit 0
expect_line 'kind: rebase'
expect_line 'rebase target: fails'
pre feat x slug=a-b
expect_usage
ok

new_case "slug: a /fix symptom without slug= takes its first four words"
pre fix 'Save button crashes on click, every time'
expect_exit 0
expect_line 'kind: symptom'
expect_line 'slug: save-button-crashes-on'
pre fix '../x#1'
expect_exit 0
expect_line 'kind: symptom'
expect_line 'slug: x-1'
pre fix '!!! ???'
expect_exit 0
expect_line 'slug: bug'
ok

# --- worktree mode -------------------------------------------------------------------

new_case "worktree: rename, then a rerun on the target branch"
case_run 0 wt-rename feat worktree x off
[ "$(git -C "$top" branch --show-current)" = x ] || fail "branch not renamed"
case_run 0 wt-rename feat worktree x off
pre fix worktree 12-save-crash off
expect_exit 0
expect_line 'branch: fix-12-save-crash'
[ "$(git -C "$top" branch --show-current)" = fix-12-save-crash ] || fail "branch not renamed"
ok

new_case "worktree: bad short name, slug and on|off (exit 2)"
for name in X -x 'a b' '' 'x/y'; do
  pre feat worktree "$name" off
  expect_usage
done
pre fix worktree "$(printf 'a%.0s' {1..41})" off
expect_usage
pre fix worktree Bad off
expect_usage
pre feat worktree x yes
expect_usage
pre feat worktree x
expect_usage
pre fix worktree x on extra
expect_usage
[ "$(git -C "$top" branch --show-current)" = worktree-x ] || fail "branch renamed"
pre fix worktree "$(printf 'a%.0s' {1..40})" off
expect_exit 0
ok

new_case "worktree: a local branch of that name, a bug dir in the worktree (exit 1)"
git -C "$top" branch taken
pre feat worktree taken off
expect_exit 1
expect_line 'worktree: @TOP@'
[[ "$(printf '%s\n' "$out" | tail -n 1)" == "stop: can't rename the branch to taken: "?* ]] || fail "want the rename stop"
mkdir -p "$top/.specify/bugs/12-save"
case_run 1 wt-bug-dir fix worktree 12-save on
[ "$(git -C "$top" branch --show-current)" = worktree-x ] || fail "branch renamed"
ok

new_case "worktree: the flag line when the board is on and .logistics.yml is missing"
case_run 0 wt-flag fix worktree 12-save on
pre feat worktree x off
expect_exit 0
expect_no_key flag
printf '%s\n' 'tracker:' '  project: x' >"$top/.logistics.yml"
pre feat worktree x on
expect_no_key flag
ok

new_case "worktree: the flag line when the worktree's .logistics.yml has no tracker: key"
printf '%s\n' '# tracker: off here' 'gates:' '  feat:' '    plan: { size: hard }' >"$top/.logistics.yml"
pre fix worktree 12-save on
expect_exit 0
expect_line 'flag: - [!] tracker: .logistics.yml in the worktree has no tracker: key; commit and push it (board moves skipped)'
pre feat worktree x off
expect_no_key flag
printf '%s\r\n' 'gates:' 'tracker:  # on' '  project: x' >"$top/.logistics.yml"
pre feat worktree x on
expect_no_key flag
ok

new_case "worktree: no network call"
git -C "$top" remote set-url origin "$c/nonexistent.git"
touch "$PF_CASE/fail-repo" "$PF_CASE/fail-api"
pre fix worktree 12-save on
expect_exit 0
expect_line 'branch: fix-12-save'
no_gh
ok

# --- spawn note ----------------------------------------------------------------------

new_case "spawn note: unset, feat resume"
unset CLAUDE_CODE_FORK_SUBAGENT
pre feat resume
export CLAUDE_CODE_FORK_SUBAGENT=0
expect_exit 0
golden feat-resume-note
ok

new_case "spawn note: empty"
CLAUDE_CODE_FORK_SUBAGENT='' pre feat resume
expect_exit 0
[[ "$out" == *$'\nspawn note: '* ]] || fail "no spawn note line"
ok

new_case "spawn note: 0, 1 and another value print none"
for v in 0 1 yes; do
  CLAUDE_CODE_FORK_SUBAGENT=$v pre feat resume
  expect_exit 0
  expect_no_key 'spawn note'
done
ok

new_case "spawn note: a refused kind keeps it, stop last"
CLAUDE_CODE_FORK_SUBAGENT='' pre feat 'some idea words'
expect_exit 1
[[ "$out" == *$'\nspawn note: '* ]] || fail "no spawn note line"
[[ "$(printf '%s\n' "$out" | tail -n 1)" == 'stop: '* ]] || fail "last line is not stop:"
ok

new_case "spawn note: worktree mode prints none"
CLAUDE_CODE_FORK_SUBAGENT='' pre fix worktree 12-save on
expect_exit 0
expect_no_key 'spawn note'
ok

if [ "$update" = 1 ] && [ "$updated" = 1 ]; then
  printf 'expected/ rewritten: review it, then run again without UPDATE\n'
  exit 1
fi
printf 'all preflight tests passed\n'

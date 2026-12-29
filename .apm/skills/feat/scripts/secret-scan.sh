#!/usr/bin/env bash
# Secret scan for the shipper, and the secret rules tracker.sh shares.
#
#   secret-scan.sh staged [<commit>]  the lines the index adds over HEAD, or
#                                     over <commit>
#   secret-scan.sh worktree <path>... the lines <path> adds over HEAD (every
#                                     line of an untracked file)
#   secret-scan.sh range <from> <to>  the lines git diff <from> <to> adds
#
# `--test-paths '<patterns>'` before the mode adds the project's own test
# paths, separated by spaces (what `tracker.sh secret-scan` prints).
#
# Paths are relative to the repo root; the script works from any directory
# of the repo. Removed lines never count. Each matched line is a stop or, when
# every match on it is an obvious fake, let through. Prints, never with the
# value, `<file>:<line>: <rule>` for a stop (the first rule that stops it) and
# `<file>:<line>: <rule> (let through)` for each rule let through. Exit 0 no
# stop, 1 a stop, 2 could not run (usage, not a git repo, git failed); errors
# go to stderr.
#
# Rules: the vendor prefixes (private-key, github-token, aws-key-id,
# slack-token, openai-key), and key-literal: a key named password, passwd,
# token, secret or api key (any case, `api_key`, `api-key` or `apikey`),
# then `:`, `=`, `:=` or `=>`, then a literal value: quoted, 8 or more
# characters with no `$` and no whitespace; or unquoted, 20 or more token
# characters (letters, digits, `_/+=.@-`) holding a digit and running to the
# end of the line. A variable, a call, an env-var reference or a short value
# is not a literal secret.
# Three more rules run after the vendor prefixes, which win where both match.
# bearer-token: the word Bearer or bearer, at the line start or after a
# character that is not a letter, digit, `_` or `-`, whitespace, then 16 or
# more token characters (letters, digits, `._~+/-`). jwt: a part starting eyJ of 10 or
# more base64url characters, a dot, a second part of 10 or more, a dot.
# url-credentials: a scheme and `://`, a user, a colon, a password of 6 or
# more characters not starting with `<`, `$` or `{`, then `@`.
#
# Obvious fakes, in any file: a URL whose whole password is a placeholder word
# (SECRET_PLACEHOLDER), and a key-literal value with no digit that only
# repeats words of the name it is assigned to. In a test file (the folders and
# names of secret_test_path, and --test-paths), also a key-literal value
# holding a whole word made of fake words (SECRET_FAKE), when no piece of the
# rest, split at punctuation, mixes letters and digits or has more than 6
# digits. Every other rule always stops.
#
# Sourced (tracker.sh does), it only defines functions and the rule
# variables; it runs nothing.

# Each pattern holds one bracketed letter, so its own text does not match
# it and this file passes its own scan.
SECRET_VENDOR=(
  private-key '-----BEGI[N]'
  github-token 'gh[opsur]_|github_pa[t]_'
  aws-key-id 'AKI[A]'
  slack-token 'xox[bp]-'
  openai-key '(^|[^A-Za-z0-9_])s[k]-'
  bearer-token '(^|[^A-Za-z0-9_-])[Bb]earer[[:space:]]+[A-Za-z0-9._~+/-]{16,}'
  jwt 'ey[J][A-Za-z0-9_-]{7,}[.][A-Za-z0-9_-]{10,}[.]'
  url-credentials '[A-Za-z][A-Za-z0-9+.-]{0,31}://[^/:@[:space:]]+:[^/@[:space:]<{$][^/@[:space:]]{5,}@'
)
# Matched case-insensitively (nocasematch: bash 3.2 has no lowercase
# expansion). Groups: 1 key, 2 separator, 3 value.
SECRET_KEY='(password|passwd|token|secret|api[_-]?key)["'\'']?[[:space:]]*(:=|=>|[:=])[[:space:]]*'
SECRET_QUOTED="$SECRET_KEY"'("[^"$[:space:]]{8,}"|'\''[^'\''$[:space:]]{8,}'\'')'
SECRET_BARE="$SECRET_KEY"'([a-z0-9_/+=.@-]{20,})[[:space:]]*$'

# secret_line_rule <line>: 0 and SECRET_RULE set to the rule's name when the
# line matches one, else 1.
secret_line_rule() {
  local i hit=1 nocase=0
  SECRET_RULE=""
  # the vendor prefixes match case-sensitively, the key literal in any case;
  # the caller's nocasematch is put back as it was
  if shopt -q nocasematch; then nocase=1; fi
  shopt -u nocasematch
  for ((i = 0; i < ${#SECRET_VENDOR[@]}; i += 2)); do
    if [[ "$1" =~ ${SECRET_VENDOR[i + 1]} ]]; then
      SECRET_RULE="${SECRET_VENDOR[i]}"
      hit=0
      break
    fi
  done
  if [ "$hit" = 1 ]; then
    shopt -s nocasematch
    if [[ "$1" =~ $SECRET_QUOTED ]] ||
      { [[ "$1" =~ $SECRET_BARE ]] && [[ "${BASH_REMATCH[3]}" =~ [0-9] ]]; }; then
      SECRET_RULE=key-literal
      hit=0
    fi
  fi
  if [ "$nocase" = 1 ]; then shopt -s nocasematch; else shopt -u nocasematch; fi
  return "$hit"
}

# secret_rule <text>: secret_line_rule over each line of <text>.
secret_rule() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    secret_line_rule "$line" && return 0
  done <<<"$1"
  return 1
}

# Judging a matched line: is each of its matches an obvious fake? Only the
# scanner below asks; the callers that source this file stay strict.

# The closed lists: a URL's placeholder passwords, and the fake words.
SECRET_PLACEHOLDER='^(password|passwd|secret|example|changeme|placeholder)$'
SECRET_FAKE='(example|test|fake|dummy|sample|placeholder|changeme|password|secret|mock)+'
# A rest that looks random: a letter next to a digit, or 7 digits in a row.
SECRET_RANDOM='[^0-9-][0-9]|[0-9][^0-9-]|[0-9]{7}'
# Another `@` before the URL's host ends: the match held only the start of
# the password.
SECRET_URL_MORE='^[^/?#[:space:]"'\''@]*@'

# secret_split <text>: sets SECRET_MARK, the text lowercased, `-` for each
# character but letters and digits, `|` at each camel-case hump and between a
# letter and a digit; and SECRET_REST, the same without the words made only
# of fake words, and without the `|`. The text goes in on stdin, so no
# process list shows it. A failed sed leaves both empty, which judges as real.
secret_split() {
  SECRET_MARK="" SECRET_REST=""
  {
    IFS= read -r SECRET_MARK
    IFS= read -r SECRET_REST
  } < <(printf '%s\n' "$1" | sed -nE \
    -e 's/[[:punct:] ]/-/g' \
    -e 's/([a-z])([A-Z])/\1|\2/g' \
    -e 's/([A-Z])([A-Z][a-z])/\1|\2/g' \
    -e 's/([^0-9|-])([0-9])/\1|\2/g' \
    -e 's/([0-9])([^0-9|-])/\1|\2/g' \
    -e 'y/ABCDEFGHIJKLMNOPQRSTUVWXYZ/abcdefghijklmnopqrstuvwxyz/' \
    -e p \
    -e ':a' \
    -e "s/(^|[-|])$SECRET_FAKE(\$|[-|])/\\1\\3/" \
    -e 'ta' \
    -e 's/[|]//g' \
    -e p) || true
}

# secret_repeats_name <value> <name>: 0 when the value holds no digit and
# only words of the name it is assigned to.
secret_repeats_name() {
  local word words name
  [[ "$1" != *[0-9]* ]] || return 1
  secret_split "$2"
  name=" ${SECRET_MARK//[-|]/ } "
  secret_split "$1"
  # letters, digits and spaces only: no glob to expand
  words="${SECRET_MARK//[-|]/ }"
  [ -n "${words// /}" ] || return 1
  for word in $words; do
    case "$name" in *" $word "*) ;; *) return 1 ;; esac
  done
}

# secret_fake_word <value>: 0 when the value holds a whole word made only of
# fake words and its rest doesn't look random. For test files only.
secret_fake_word() {
  local word="(^|[-|])$SECRET_FAKE(\$|[-|])"
  secret_split "$1"
  [[ "$SECRET_MARK" =~ $word ]] && ! [[ "$SECRET_REST" =~ $SECRET_RANDOM ]]
}

# The project's own test paths (--test-paths): `case` patterns, never evaluated.
SECRET_TEST_PATHS=()

# secret_path_matches <path> <pattern>: a pattern ending in `/` is a folder at
# any depth, any other is matched against the whole path (`*` crosses `/`); a
# leading `**/` also matches at the root.
secret_path_matches() {
  # shellcheck disable=SC2254 # the pattern is meant to match as one
  case "$2" in
    */) case "$1" in $2* | */$2*) return 0 ;; esac ;;
    *) case "$1" in $2) return 0 ;; esac ;;
  esac
  [[ "$2" == '**/'?* ]] && secret_path_matches "$1" "${2#??/}"
}

# secret_test_path <path>: 0 for a test file. The names are tried on the file
# name only, so a folder called x_test.d doesn't make its files tests.
secret_test_path() {
  local p
  case "${1##*/}" in *_test.* | test_*.py | *.test.* | *.spec.*) return 0 ;; esac
  for p in testdata/ test/ tests/ __tests__/ fixtures/ ${SECRET_TEST_PATHS[@]+"${SECRET_TEST_PATHS[@]}"}; do
    if secret_path_matches "$1" "$p"; then return 0; fi
  done
  return 1
}

# secret_urls_fake <line> <url-credentials pattern>: 1 when a match's password
# is not a placeholder; SECRET_SEEN counts the matches.
secret_urls_fake() {
  local text="$1" match pass fake
  while [[ "$text" =~ $2 ]]; do
    SECRET_SEEN=$((SECRET_SEEN + 1))
    match="${BASH_REMATCH[0]}"
    text="${text#*"$match"}"
    pass="${match#*://}" pass="${pass#*:}" pass="${pass%@}"
    fake=0
    shopt -s nocasematch
    if [[ "$pass" =~ $SECRET_PLACEHOLDER ]]; then fake=1; fi
    shopt -u nocasematch
    if [ "$fake" = 0 ] || [[ "$text" =~ $SECRET_URL_MORE ]]; then return 1; fi
  done
}

# secret_keys_fake <line> <quoted|bare> <0|1 test file>: 1 when a literal
# value could be real; SECRET_SEEN counts the matches. Each search starts
# again at the previous match's value, so a key inside a value is judged too.
secret_keys_fake() {
  local text="$1" kind="$2" test_file="$3" pattern="$SECRET_QUOTED"
  local match before upto_value value name found
  if [ "$kind" = bare ]; then pattern="$SECRET_BARE"; fi
  while :; do
    shopt -s nocasematch
    found=0
    if [[ "$text" =~ $pattern ]]; then found=1; fi
    shopt -u nocasematch
    [ "$found" = 1 ] || return 0
    match="${BASH_REMATCH[0]}" name="${BASH_REMATCH[1]}" value="${BASH_REMATCH[3]}"
    if [ "$kind" = bare ]; then
      # anchored to the line's end: the match is a suffix
      before="${text%"$match"}"
    else
      before="${text%%"$match"*}"
    fi
    # the match up to its value, whose last place in it is the value itself
    upto_value="${match%"$value"*}"
    text="${text:${#before}+${#upto_value}}"
    if [ "$kind" = bare ]; then
      [[ "$value" == *[0-9]* ]] || continue
    else
      value="${value:1:${#value}-2}"
    fi
    SECRET_SEEN=$((SECRET_SEEN + 1))
    if [ "$test_file" = 1 ] && secret_fake_word "$value"; then continue; fi
    # the start of the name, before the matched key word (the DB_ of DB_PASSWORD)
    [[ "$before" =~ [A-Za-z0-9_-]*$ ]]
    secret_repeats_name "$value" "${BASH_REMATCH[0]}$name" || return 1
  done
}

# secret_line_class <line> <0|1 test file>: SECRET_CLASS set to stop or pass,
# and SECRET_RULES to the first rule that stops, or to every rule let
# through, space-separated. A line where no match is found again stops.
secret_line_class() {
  local i url="" url_seen
  SECRET_CLASS=stop SECRET_RULES="" SECRET_SEEN=0
  for ((i = 0; i < ${#SECRET_VENDOR[@]}; i += 2)); do
    if [ "${SECRET_VENDOR[i]}" = url-credentials ]; then
      url="${SECRET_VENDOR[i + 1]}"
    elif [[ "$1" =~ ${SECRET_VENDOR[i + 1]} ]]; then
      SECRET_RULES="${SECRET_VENDOR[i]}"
      return 0
    fi
  done
  if ! secret_urls_fake "$1" "$url"; then
    SECRET_RULES="url-credentials"
    return 0
  fi
  if [ "$SECRET_SEEN" -gt 0 ]; then SECRET_RULES="url-credentials"; fi
  url_seen="$SECRET_SEEN"
  if ! secret_keys_fake "$1" quoted "$2" || ! secret_keys_fake "$1" bare "$2"; then
    SECRET_RULES=key-literal
    return 0
  fi
  if [ "$SECRET_SEEN" -gt "$url_seen" ]; then SECRET_RULES+="${SECRET_RULES:+ }key-literal"; fi
  if [ "$SECRET_SEEN" -gt 0 ]; then SECRET_CLASS=pass; else SECRET_RULES="$SECRET_RULE"; fi
}

# The scanner itself: runs only when the file is executed, not sourced.

scan_die() { printf 'secret-scan: error: %s\n' "$1" >&2; exit 2; }

# scan_report <file> <line number> <line>: print a match, never the value.
scan_report() {
  local rule test_file=0
  secret_line_rule "$3" || return 0
  if secret_test_path "$1"; then test_file=1; fi
  secret_line_class "$3" "$test_file"
  if [ "$SECRET_CLASS" = pass ]; then
    for rule in $SECRET_RULES; do printf '%s:%s: %s (let through)\n' "$1" "$2" "$rule"; done
  else
    printf '%s:%s: %s\n' "$1" "$2" "$SECRET_RULES"
    scan_found=1
  fi
}

# scan_diff <file>: the added lines of a `git diff -U0` saved in <file>.
scan_diff() {
  local line file="" num=0 in_hunk=0 re_hunk='^@@ -[0-9,]+ \+([0-9]+)(,[0-9]+)? @@'
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      'diff --git '*) file="" in_hunk=0 ;;
      '@@ '*)
        [[ "$line" =~ $re_hunk ]] || scan_die "unreadable hunk header in git diff"
        num="${BASH_REMATCH[1]}" in_hunk=1
        ;;
      *)
        if [ "$in_hunk" = 0 ]; then
          # git ends the header with a tab when the path holds a space.
          if [[ "$line" == '+++ '* ]]; then
            file="${line#+++ }" file="${file#b/}" file="${file%$'\t'}"
          fi
        elif [[ "$line" == +* ]]; then
          scan_report "$file" "$num" "${line:1}"
          num=$((num + 1))
        fi
        ;;
    esac
  done <"$1"
}

# scan_file <file>: every line of an untracked text file.
# shellcheck disable=SC2094 # scan_report only prints the file's name
scan_file() {
  local line num=0
  grep -qI '' -- "$1" 2>/dev/null || return 0 # binary or empty
  while IFS= read -r line || [ -n "$line" ]; do
    num=$((num + 1))
    scan_report "$1" "$num" "$line"
  done <"$1"
}

scan_main() {
  local mode root f usage
  usage="usage: secret-scan.sh [--test-paths '<patterns>'] staged [<commit>] | worktree <path>... | range <from> <to>"
  if [ "${1:-}" = --test-paths ]; then
    # split on spaces, never globbed
    set -f
    for f in ${2:-}; do SECRET_TEST_PATHS+=("$f"); done
    set +f
    [ "${#SECRET_TEST_PATHS[@]}" -gt 0 ] || scan_die "$usage"
    shift 2
  fi
  mode="${1:-}"
  case "$mode" in
    staged) [ "$#" -le 2 ] ;;
    worktree) [ "$#" -ge 2 ] ;;
    range) [ "$#" -eq 3 ] ;;
    *) false ;;
  esac || scan_die "$usage"
  shift

  root="$(git rev-parse --show-toplevel 2>/dev/null)" || scan_die "not a git repository"
  cd "$root"
  tmp="$(mktemp -d)" || scan_die "mktemp failed"
  trap 'command rm -rf -- "$tmp"' EXIT

  local diff_opts=(-c core.quotePath=false diff -U0 --no-color --no-ext-diff --no-textconv
    --no-relative --src-prefix=a/ --dst-prefix=b/ --diff-filter=ACMR)
  scan_found=0
  if [ "$mode" = staged ]; then
    git "${diff_opts[@]}" --cached --end-of-options ${1+"$1"} -- >"$tmp/diff" 2>"$tmp/err" ||
      scan_die "git diff failed: $(head -n 1 "$tmp/err")"
    scan_diff "$tmp/diff"
  elif [ "$mode" = range ]; then
    git "${diff_opts[@]}" --end-of-options "$1" "$2" -- >"$tmp/diff" 2>"$tmp/err" ||
      scan_die "git diff failed: $(head -n 1 "$tmp/err")"
    scan_diff "$tmp/diff"
  else
    git "${diff_opts[@]}" HEAD -- "$@" >"$tmp/diff" 2>"$tmp/err" ||
      scan_die "git diff failed: $(head -n 1 "$tmp/err")"
    scan_diff "$tmp/diff"
    git ls-files -z --others --exclude-standard -- "$@" >"$tmp/new" 2>"$tmp/err" ||
      scan_die "git ls-files failed: $(head -n 1 "$tmp/err")"
    while IFS= read -r -d '' f; do scan_file "$f"; done <"$tmp/new"
  fi
  return "$scan_found"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  export LC_ALL=C
  scan_main "$@"
fi

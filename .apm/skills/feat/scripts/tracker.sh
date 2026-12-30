#!/usr/bin/env bash
# Board tracking for /brief, /feat, /fix and /tiny: moves the feature's issue across the
# GitHub Projects board named in <repo root>/.logistics.yml. That file holds the
# `tracker`, `gates`, `tdd`, `secret-scan` and `review` sections, a top-level
# `move:`, and a top-level `humanize:` that tracker.sh ignores (read by
# preflight.sh).
#
#   tracker.sh check
#   tracker.sh read-issue <ref>
#   tracker.sh create-issue <brief-file | assessment-file> <owner/repo confirmed by the user>
#   tracker.sh set-status <brief|building|review> <ref>
#   tracker.sh gates <feat|fix>        (the config text on stdin; no gh, no repo)
#   tracker.sh tdd                     (the config text on stdin; no gh, no repo)
#   tracker.sh secret-scan             (the config text on stdin; no gh, no repo)
#   tracker.sh tool-rewrites           (the config text on stdin; no gh, no repo)
#   tracker.sh move                    (the config text on stdin; no gh, no repo)
#
# One line on stdout ("tracker: ..." or read-issue's JSON), nothing on
# stderr. Exit 0 ok/off/no change, 1 failure, 2 usage error. Only gh is
# called; the config is untrusted: nothing from it is evaluated, and values
# reach gh only as -f/-F variables of the fixed documents below. Bash 3.2.
set -euo pipefail

user_lc_all="${LC_ALL-}"
export LC_ALL=C
# user_locale: back to the caller's LC_ALL (call it in a subshell).
user_locale() { if [ -n "$user_lc_all" ]; then LC_ALL="$user_lc_all"; else unset LC_ALL; fi; }

RE_URL='^https://github\.com/(users|orgs)/([A-Za-z0-9][A-Za-z0-9-]{0,38})/projects/([1-9][0-9]{0,9})$'
RE_REF_SHORT='^#([1-9][0-9]{0,9})$'
RE_REF_FULL='^([A-Za-z0-9][A-Za-z0-9-]{0,38})/([A-Za-z0-9._-]{1,100})#([1-9][0-9]{0,9})$'
RE_REPO='^([A-Za-z0-9][A-Za-z0-9-]{0,38})/([A-Za-z0-9._-]{1,100})$'
RE_ID='^[A-Za-z0-9_=-]{1,200}$'
RE_KEY='^( *)([a-z0-9][a-z0-9-]*):(.*)$'
RE_NAME='^[a-z0-9][a-z0-9-]*$'
RE_SKIP_LINE='^ *(#.*)?$'
RE_ISSUE_URL='^https://github\.com/([A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100})/issues/([1-9][0-9]{0,9})$'
RE_AFTER_QUOTE='^ *(#.*)?$'
# a character refused in a secret-scan.test-paths entry
# shellcheck disable=SC2016 # the characters themselves, nothing to expand
RE_PATH_BAD='[^[:graph:]]|["'\''`\,${}]'
RE_SCOPE_PROJECT='(^|,) *project *(,|$)'
# Secret-looking values (the shipper's secret-scan rules, secret_rule): an
# assessment-derived issue body that matches one is refused.
# shellcheck source-path=SCRIPTDIR source=secret-scan.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/secret-scan.sh" 2>/dev/null ||
  { printf 'tracker: error: secret-scan.sh is missing next to tracker.sh\n'; exit 1; }

# GraphQL documents and --jq filters, verbatim from the contract
# (specs/001-board-tracking/contracts/tracker-cli.md). Never spliced into: each
# is a quoted heredoc, so nothing in it expands.
IFS= read -r -d '' Q_BOARD <<'EOF' || true
query TrackerBoard($login: String!, $number: Int!) {
  repositoryOwner(login: $login) {
    ... on ProjectV2Owner {
      projectV2(number: $number) {
        id
        viewerCanUpdate
        field(name: "Status") {
          ... on ProjectV2SingleSelectField { id options { id name } }
        }
      }
    }
  }
}
EOF
IFS= read -r -d '' J_BOARD <<'EOF' || true
.data.repositoryOwner.projectV2 // empty
| (["B", .id, (.viewerCanUpdate | tostring), (.field.id // "")] | @tsv),
  (.field.options // [] | .[] | ["O", .id, .name] | @tsv)
EOF

IFS= read -r -d '' Q_ITEM <<'EOF' || true
query TrackerItem($login: String!, $number: Int!, $owner: String!, $repo: String!, $issue: Int!) {
  repositoryOwner(login: $login) {
    ... on ProjectV2Owner {
      projectV2(number: $number) {
        id
        viewerCanUpdate
        field(name: "Status") {
          ... on ProjectV2SingleSelectField { id options { id name } }
        }
      }
    }
  }
  repository(owner: $owner, name: $repo) {
    issue(number: $issue) {
      id
      projectItems(first: 100) {
        nodes {
          id
          project { id }
          fieldValueByName(name: "Status") {
            ... on ProjectV2ItemFieldSingleSelectValue { optionId }
          }
        }
      }
    }
  }
}
EOF
IFS= read -r -d '' J_ITEM <<'EOF' || true
.data as $d
| ($d.repositoryOwner.projectV2 // empty) as $p
| ($p | (["B", .id, (.viewerCanUpdate | tostring), (.field.id // "")] | @tsv),
        (.field.options // [] | .[] | ["O", .id, .name] | @tsv)),
  ($d.repository.issue // empty
   | ([.projectItems.nodes[] | select(.project.id == $p.id)] | first) as $it
   | ["I", .id, ($it.id // ""), ($it.fieldValueByName.optionId // "")] | @tsv)
EOF

IFS= read -r -d '' M_ADD <<'EOF' || true
mutation TrackerAdd($project: ID!, $content: ID!) {
  addProjectV2ItemById(input: {projectId: $project, contentId: $content}) { item { id } }
}
EOF
J_ADD='.data.addProjectV2ItemById.item.id'

IFS= read -r -d '' M_SET <<'EOF' || true
mutation TrackerSet($project: ID!, $item: ID!, $field: ID!, $option: String!) {
  updateProjectV2ItemFieldValue(input: {projectId: $project, itemId: $item, fieldId: $field, value: {singleSelectOptionId: $option}}) { projectV2Item { id } }
}
EOF
J_SET='.data.updateProjectV2ItemFieldValue.projectV2Item.id'

# --- output -----------------------------------------------------------------

say() { printf 'tracker: %s\n' "$1"; }
die() { say "error: $1"; exit "${2:-1}"; }
usage() {
  die "usage: tracker.sh check | read-issue <ref> | create-issue <brief-file | assessment-file> <owner/repo> | set-status <brief|building|review> <ref> | gates <feat|fix> | tdd | secret-scan | tool-rewrites | move" 2
}

# Invisible format characters, as patterns over their UTF-8 bytes (so any
# locale matches them; use unquoted):
# U+00AD (soft hyphen), U+061C (Arabic letter mark), U+180E (Mongolian vowel
# separator), U+200B-200F, U+2028-2029 (line and paragraph separators),
# U+202A-202E (bidi embeddings), U+2060-2064 (word joiner, invisible
# operators), U+2066-2069 (bidi isolates), U+206A-206F (deprecated format
# characters), U+FEFF, U+E0000-E007F (tags).
INVISIBLE=(
  $'\xc2\xad' $'\xd8\x9c' $'\xe1\xa0\x8e'
  $'\xe2\x80\x8b' $'\xe2\x80\x8c' $'\xe2\x80\x8d' $'\xe2\x80\x8e' $'\xe2\x80\x8f'
  $'\xe2\x80\xa8' $'\xe2\x80\xa9'
  $'\xe2\x80\xaa' $'\xe2\x80\xab' $'\xe2\x80\xac' $'\xe2\x80\xad' $'\xe2\x80\xae'
  $'\xe2\x81\xa0' $'\xe2\x81\xa1' $'\xe2\x81\xa2' $'\xe2\x81\xa3' $'\xe2\x81\xa4'
  $'\xe2\x81\xa6' $'\xe2\x81\xa7' $'\xe2\x81\xa8' $'\xe2\x81\xa9'
  $'\xe2\x81\xaa' $'\xe2\x81\xab' $'\xe2\x81\xac' $'\xe2\x81\xad' $'\xe2\x81\xae'
  $'\xe2\x81\xaf' $'\xef\xbb\xbf'
  $'\xf3\xa0[\x80\x81]?'
)

# Control and invisible format characters -> "?", at most 60 characters (in
# the caller's locale).
clean() (
  local c
  s="$1"
  # shellcheck disable=SC2295 # the entries are patterns
  for c in "${INVISIBLE[@]}"; do s="${s//$c/?}"; done
  user_locale
  s="${s//[[:cntrl:]]/?}"
  printf '%s' "${s:0:60}"
)

# --- config -----------------------------------------------------------------

# statuses.<key> -> board option name (status_name <key> reads them)
st_brief="" st_building="" st_review=""
kind="" login="" number="" board_ref=""
# The gates section's cells: " <skill>.<n>[.<reason>][.<size>]=<v> " (the size
# reason has no reason part).
gcells=" "
# The phases by name, per skill (<n>:<name>), then the reasons of /fix's assess,
# of its test and of code review (criterion: feat only), each in canonical order.
# state.sh and step.sh hold a copy of the reasons.
PHASES_feat="2:specify 3:plan 4:design-review 5:tasks 6:implement 7:code-review"
PHASES_fix="1:assess 2:fix 3:test 4:code-review"
ASSESS_REASONS="remediations behaviour-change question assumptions"
TEST_REASONS="cant-run-here needs-approval"
FINDING_REASONS="bugs spec standards security performance cuts readability prose disagree bug-skip judgement criterion"
# 1 once parse_config has read a tracker section (board tracking on).
has_tracker=0
# The tdd section's values, as written (cmd_tdd gives them their meaning);
# has_tdd is 1 once parse_config has read a tdd: key.
tdd_enabled="" tdd_command="" has_tdd=0
# secret-scan.test-paths: its patterns joined with one space, or empty.
test_paths=""
# review.tool-rewrites as `[<path>, <path>]` or `[]`; empty without the key.
tool_rewrites=""
# move: auto (the default, a run follows main) or ship (main comes in at the
# ship).
move_mode=auto

# status_name <brief|building|review>: sets $sname.
sname=""
status_name() {
  case "$1" in
    brief) sname="$st_brief" ;;
    building) sname="$st_building" ;;
    review) sname="$st_review" ;;
  esac
}

cfg_err() { die ".logistics.yml line $1: $2"; }

# parse_value <text after "key:"> <line no> <key path> [empty]: sets $val;
# an empty value is refused unless the fourth argument is `empty`.
parse_value() {
  local r="$1" q inner after
  val=""
  [ -z "$r" ] || [[ "$r" == " "* ]] || cfg_err "$2" "no space after the colon"
  r="${r#"${r%%[! ]*}"}"
  case "$r" in
    \"* | \'*)
      q="${r:0:1}" inner="${r:1}"
      [[ "$inner" == *"$q"* ]] || cfg_err "$2" "unclosed quote"
      val="${inner%%"$q"*}"
      after="${inner#*"$q"}"
      [[ "$after" =~ $RE_AFTER_QUOTE ]] || cfg_err "$2" "junk after a quoted value"
      ;;
    \#* | "") ;;
    *)
      val="${r%% #*}"
      val="${val%"${val##*[! ]}"}"
      ;;
  esac
  [ -n "$val" ] || [ "${4:-}" = empty ] || cfg_err "$2" "empty $3"
}

# no_value <text after "key:"> <line no> <key path>: a section key takes none.
no_value() {
  local r="${1#"${1%%[! ]*}"}"
  case "$r" in "" | \#*) ;; *) cfg_err "$2" "$3 takes no value" ;; esac
}

# gate_word <text> : sets $val to the text unquoted ("x", 'x' or x), or
# empty when the quotes are unbalanced; the caller checks it is a value.
gate_word() {
  local w="$1" q
  val=""
  case "$w" in
    \"* | \'*)
      q="${w:0:1}"
      [ "${#w}" -ge 2 ] && [ "${w: -1}" = "$q" ] || return 0
      val="${w:1:${#w}-2}"
      ;;
    *) val="$w" ;;
  esac
}

# trim <text>: sets $val to the text without leading or trailing spaces.
trim() {
  val="${1#"${1%%[! ]*}"}"
  val="${val%"${val##*[! ]}"}"
}

# gv_err <line no> <message>: gate_value's refusal; in render mode
# (gv_mode=render) it returns 1 instead.
gv_mode=add gv_cells="" gv_shown="" rv=""
gv_err() {
  if [ "$gv_mode" = render ]; then return 1; fi
  cfg_err "$1" "$2"
}

# gate_value <text after "<key>:"> <line no> <key path> <token prefix>: one
# reason's value, a plain soft|hard|auto or a one-line { <size>: <value>, ... }
# mapping. Sets $gv_cells (its non-auto cells, "<prefix>[.<size>]=<v> ") and
# $gv_shown (the value rendered from its parse: `hard`, `{ large: soft }`).
# Nothing from inside the value is echoed but a size key that matched ^[a-z]+$.
gate_value() {
  local r="$1" ln="$2" p="$3" t="$4" inner after pair k v sizes=" " shown=""
  local must="$p must be soft, hard, auto or { <size>: <value>, ... } on one line"
  gv_cells="" gv_shown=""
  [ -z "$r" ] || [[ "$r" == " "* ]] || gv_err "$ln" "no space after the colon" || return 1
  trim "$r"
  r="$val"
  if [[ "$r" == "{"* ]]; then
    [[ "$r" == *"}"* ]] || gv_err "$ln" "$must" || return 1
    inner="${r#\{}"
    inner="${inner%%\}*}"
    after="${r#*\}}"
    [[ "$after" =~ $RE_AFTER_QUOTE ]] || gv_err "$ln" "bad size mapping in $p" || return 1
    trim "$inner"
    [ -n "$val" ] || gv_err "$ln" "empty size mapping in $p" || return 1
    inner="$val,"
    while [ -n "$inner" ]; do
      pair="${inner%%,*}"
      inner="${inner#*,}"
      [[ "$pair" == *:* ]] || gv_err "$ln" "bad size mapping in $p" || return 1
      trim "${pair%%:*}"
      k="$val"
      [[ "$k" =~ ^[a-z]+$ ]] || gv_err "$ln" "bad size mapping in $p" || return 1
      case "$k" in
        small | medium | large) ;;
        *) gv_err "$ln" "unknown size $k in $p (small, medium or large)" || return 1 ;;
      esac
      [[ "$sizes" != *" $k "* ]] || gv_err "$ln" "duplicate $p.$k" || return 1
      sizes="$sizes$k "
      trim "${pair#*:}"
      gate_word "$val"
      v="$val"
      case "$v" in soft | hard | auto) ;; *) gv_err "$ln" "$p.$k must be soft, hard or auto" || return 1 ;; esac
      [ "$v" = auto ] || gv_cells="$gv_cells$t.$k=$v "
      shown="$shown, $k: $v"
    done
    gv_shown="{ ${shown#, } }"
    return 0
  fi
  case "$r" in
    \"* | \'*)
      inner="${r:1}"
      [[ "$inner" == *"${r:0:1}"* ]] || gv_err "$ln" "$must" || return 1
      after="${inner#*"${r:0:1}"}"
      [[ "$after" =~ $RE_AFTER_QUOTE ]] || gv_err "$ln" "$must" || return 1
      v="${inner%%"${r:0:1}"*}"
      ;;
    *)
      v="${r%% #*}"
      v="${v%"${v##*[! ]}"}"
      ;;
  esac
  case "$v" in soft | hard | auto) ;; *) gv_err "$ln" "$must" || return 1 ;; esac
  [ "$v" = auto ] || gv_cells="$t=$v "
  gv_shown="$v"
}

# render_value <text after "<key>:">: $rv = the value rendered from its parse
# (gate_value's $gv_shown), or `<value>` when it doesn't parse. Never exits.
render_value() {
  gv_mode=render
  if gate_value "$1" 0 x x; then rv="$gv_shown"; else rv="<value>"; fi
  gv_mode=add
}

# phase_name <skill> <n>: $pname = phase n's name; returns 1 when there is none.
# phase_num <skill> <name>: $pnum = the phase's number; returns 1 when there is none.
# phase_names <skill>: $names = the skill's phase names, comma-separated.
pname="" pnum="" names="" reasons=""
phase_list() { if [ "$1" = feat ]; then plist="$PHASES_feat"; else plist="$PHASES_fix"; fi; }
phase_name() {
  local e plist
  phase_list "$1"
  for e in $plist; do
    if [ "${e%%:*}" = "$2" ]; then pname="${e#*:}"; return 0; fi
  done
  return 1
}
phase_num() {
  local e plist
  phase_list "$1"
  for e in $plist; do
    if [ "${e#*:}" = "$2" ]; then pnum="${e%%:*}"; return 0; fi
  done
  return 1
}
phase_names() {
  local e plist
  phase_list "$1"
  names=""
  for e in $plist; do names="$names, ${e#*:}"; done
  names="${names#, }"
}

# is_finding_reason <key>: one of the code-review reasons (criterion included).
is_finding_reason() { [[ " $FINDING_REASONS " == *" $1 "* ]]; }

# phase_reasons <skill> <phase name>: $reasons = the phase's reasons in
# canonical order, comma-separated.
phase_reasons() {
  local r
  reasons="size"
  [ "$1:$2" != feat:implement ] || reasons="size, design-note"
  [ "$1:$2" != fix:assess ] || reasons="size, ${ASSESS_REASONS// /, }"
  [ "$1:$2" != fix:test ] || reasons="size, ${TEST_REASONS// /, }"
  [ "$2" = code-review ] || return 0
  for r in $FINDING_REASONS; do
    [ "$r" != criterion ] || [ "$1" = feat ] || continue
    reasons="$reasons, $r"
  done
}

# The gates lines below a skill key (parse_config's locals, read and set by
# the three helpers): $skill, $phase and $pnum (the current phase), $pflow
# (1 once it had a flow line), $seen (the key paths read).

# gate_phase <key> <text after "key:"> <line no>: an indent-4 line under
# gates.<skill>: a phase name with no value (its reasons below) or one flow
# line of reasons. A number or a value of its own is refused with the line
# to write instead.
gate_phase() {
  local k="$1" r="$2" ln="$3" p
  if [[ "$k" =~ ^[0-9]+$ ]]; then
    if phase_name "$skill" "$k"; then
      render_value "$r"
      cfg_err "$ln" "gates.$skill.$k: phases are keyed by name: write $pname: { size: $rv }"
    fi
    phase_names "$skill"
    cfg_err "$ln" "gates.$skill.$k: phases are keyed by name ($skill: $names)"
  fi
  if ! phase_num "$skill" "$k"; then
    phase_names "$skill"
    cfg_err "$ln" "unknown phase $k in gates.$skill ($names)"
  fi
  p="gates.$skill.$k"
  [[ "$seen" != *" $p "* ]] || cfg_err "$ln" "duplicate $p"
  seen="$seen$p "
  phase="$k" pflow=0
  [ -z "$r" ] || [[ "$r" == " "* ]] || cfg_err "$ln" "no space after the colon"
  trim "$r"
  case "$val" in
    "" | \#*) ;;
    "{"*) pflow=1; gate_flow "$val" "$ln" ;;
    *)
      render_value "$r"
      cfg_err "$ln" "$p takes reasons, not a value: write $k: { size: $rv }"
      ;;
  esac
}

# gate_flow <flow text> <line no>: a phase's `{ <reason>: <value>, ... }`
# line, split at the commas outside braces, each pair read as a reason line.
gate_flow() {
  local r="$1" ln="$2" p="gates.$skill.$phase" i c depth=0 end=-1 inner cur="" allsz=1
  local pairs=() keys=()
  for ((i = 0; i < ${#r}; i++)); do
    c="${r:i:1}"
    if [ "$c" = "{" ]; then
      depth=$((depth + 1))
    elif [ "$c" = "}" ]; then
      depth=$((depth - 1))
      if [ "$depth" = 0 ]; then end=$i; break; fi
    fi
  done
  [ "$end" -ge 0 ] || cfg_err "$ln" "bad reason mapping in $p"
  [[ "${r:end+1}" =~ $RE_AFTER_QUOTE ]] || cfg_err "$ln" "bad reason mapping in $p"
  trim "${r:1:end-1}"
  [ -n "$val" ] || cfg_err "$ln" "empty reason mapping in $p"
  inner="$val" depth=0
  for ((i = 0; i < ${#inner}; i++)); do
    c="${inner:i:1}"
    case "$c" in
      "{") depth=$((depth + 1)) ;;
      "}") depth=$((depth - 1)) ;;
      ",")
        if [ "$depth" = 0 ]; then
          pairs+=("$cur")
          cur=""
          continue
        fi
        ;;
    esac
    cur="$cur$c"
  done
  pairs+=("$cur")
  for cur in "${pairs[@]}"; do
    [[ "$cur" == *:* ]] || cfg_err "$ln" "bad reason mapping in $p"
    trim "${cur%%:*}"
    [[ "$val" =~ $RE_NAME ]] || cfg_err "$ln" "bad reason mapping in $p"
    keys+=("$val")
    case "$val" in small | medium | large) ;; *) allsz=0 ;; esac
  done
  if [ "$allsz" = 1 ]; then
    render_value " ${r:0:end+1}"
    cfg_err "$ln" "$p: sizes go under size: write $phase: { size: $rv }"
  fi
  for i in "${!pairs[@]}"; do
    cur="${pairs[$i]}"
    trim "${cur#*:}"
    gate_reason "${keys[$i]}" " $val" "$ln"
  done
}

# gate_reason <key> <text after "key:"> <line no>: one reason of the current
# phase (an indent-6 line or a flow pair); adds its cells to $gcells.
gate_reason() {
  local k="$1" ln="$3" p="gates.$skill.$phase" tok
  if [ "$k" = design-note ]; then
    [ "$skill:$phase" = feat:implement ] || cfg_err "$ln" "$k is a gates.feat.implement reason: $p does not take it"
  elif [[ " $ASSESS_REASONS " == *" $k "* ]]; then
    [ "$skill:$phase" = fix:assess ] || cfg_err "$ln" "$k is a gates.fix.assess reason: $p does not take it"
  elif [[ " $TEST_REASONS " == *" $k "* ]]; then
    [ "$skill:$phase" = fix:test ] || cfg_err "$ln" "$k is a gates.fix.test reason: $p does not take it"
  elif [ "$k" != size ]; then
    phase_reasons "$skill" "$phase"
    if is_finding_reason "$k" && { [ "$k" != criterion ] || [ "$skill" = feat ]; }; then
      [ "$phase" = code-review ] || cfg_err "$ln" "$k is a code-review reason: $p takes $reasons only"
    else
      cfg_err "$ln" "unknown reason $k in $p ($reasons)"
    fi
  fi
  [[ "$seen" != *" $p.$k "* ]] || cfg_err "$ln" "duplicate $p.$k"
  seen="$seen$p.$k "
  tok="$skill.$pnum"
  [ "$k" = size ] || tok="$tok.$k"
  gate_value "$2" "$ln" "$p.$k" "$tok"
  gcells="$gcells$gv_cells"
}

# path_list <text after "test-paths:"> <line no>: sets $test_paths from a
# one-line list, `[<entry>, ...]`, each entry quoted or plain. A refused entry
# is never echoed.
path_list() {
  local r="$1" ln="$2" q e sep
  local must='secret-scan.test-paths must be a one-line list of paths: ["e2e/", "*.stories.ts"]'
  [ -z "$r" ] || [[ "$r" == " "* ]] || cfg_err "$ln" "no space after the colon"
  trim "$r"
  r="$val"
  [[ "$r" == "["* ]] || cfg_err "$ln" "$must"
  r="${r:1}"
  while :; do
    trim "$r"
    r="$val"
    case "$r" in
      \"* | \'*)
        q="${r:0:1}" r="${r:1}"
        [[ "$r" == *"$q"* ]] || cfg_err "$ln" "$must"
        e="${r%%"$q"*}"
        r="${r#*"$q"}"
        r="${r#"${r%%[! ]*}"}"
        ;;
      *)
        # up to the first comma or `]`
        e="${r%%[],]*}"
        r="${r:${#e}}"
        trim "$e"
        e="$val"
        ;;
    esac
    [ -n "$e" ] || cfg_err "$ln" "$must"
    case "$r" in "]"* | ","*) ;; *) cfg_err "$ln" "$must" ;; esac
    if [ "$e" = / ] || [[ "$e" =~ $RE_PATH_BAD ]]; then
      cfg_err "$ln" "secret-scan.test-paths: an entry can't be / or hold a space, quote, comma, brace, \$, \\ or backtick (write ? or * for it)"
    fi
    test_paths="$test_paths${test_paths:+ }$e"
    sep="${r:0:1}" r="${r:1}"
    [ "$sep" = "," ] || break
  done
  [[ "$r" =~ $RE_AFTER_QUOTE ]] || cfg_err "$ln" "$must"
}

# parse_rewrites <text after "tool-rewrites:"> <line no>: a one-line list of
# files. Sets $tool_rewrites. The whole value's shape is checked first, then
# each item, so the list setup shows is the list that is matched.
parse_rewrites() {
  local r="$1" ln="$2" item q c shown="" items=()
  local must="review.tool-rewrites must be a one-line list of files, such as [go.work.sum], or [] for none"
  [ -z "$r" ] || [[ "$r" == " "* ]] || cfg_err "$ln" "no space after the colon"
  r="${r#"${r%%[! ]*}"}"
  [[ "$r" == "["* ]] || cfg_err "$ln" "$must"
  r="${r:1}"
  r="${r#"${r%%[! ]*}"}"
  if [[ "$r" == "]"* ]]; then
    r="${r:1}"
  else
    while :; do
      r="${r#"${r%%[! ]*}"}"
      case "$r" in
        \"* | \'*)
          q="${r:0:1}" r="${r:1}"
          [[ "$r" == *"$q"* ]] || cfg_err "$ln" "$must"
          item="${r%%"$q"*}"
          r="${r#*"$q"}"
          r="${r#"${r%%[! ]*}"}"
          ;;
        *)
          item="${r%%[],]*}"
          r="${r:${#item}}"
          item="${item%"${item##*[! ]}"}"
          [[ "$item" != \#* && "$item" != *" #"* ]] || cfg_err "$ln" "$must"
          ;;
      esac
      [ -n "$item" ] || cfg_err "$ln" "$must"
      items+=("$item")
      c="${r:0:1}" r="${r:1}"
      case "$c" in
        ,) ;;
        "]") break ;;
        *) cfg_err "$ln" "$must" ;;
      esac
    done
  fi
  [[ "$r" =~ $RE_AFTER_QUOTE ]] || cfg_err "$ln" "$must"
  for item in ${items[@]+"${items[@]}"}; do
    check_rewrite "$item" "$ln"
    shown="$shown, $item"
  done
  tool_rewrites="[${shown#, }]"
}

# check_rewrite <path> <line no>: refuses a listed path that is not an exact
# file inside the repo, or that setup could not show as it is.
check_rewrite() {
  local p="$1" ln="$2" why="" c
  local unfit="holds a character a listed path can't have"
  case "$p" in
    /*) why='is absolute: write it from the repo'\''s top level' ;;
    *..*) why='holds "..": write it from the repo'\''s top level' ;;
    *[*?[]*) why='is a glob: list each file by its exact path' ;;
    */) why='is a directory: list each file by its exact path' ;;
    *[],\"\'\\\$\`{}]* | *[[:cntrl:]]* | *$'\xc2'[$'\x80'-$'\x9f']*) why=$unfit ;;
  esac
  for c in "${INVISIBLE[@]}"; do
    # shellcheck disable=SC2053 # the entries are patterns
    [[ "$p" != *$c* ]] || why="${why:-$unfit}"
  done
  [ -z "$why" ] || cfg_err "$ln" "review.tool-rewrites: $(clean "$p") $why"
}

# parse_config: reads $config (tracker, gates, tdd, secret-scan and review,
# each optional, any order, a top-level move:, and a top-level humanize: that
# tracker.sh ignores: preflight.sh reads it). Sets the tracker values (their
# checks only when tracker is present), $gcells, $test_paths, $tool_rewrites,
# $move_mode and the tdd values
# (their meaning only in
# cmd_tdd).
parse_config() {
  local line n=0 indent key rest path top="" skill="" section="" seen=" " k
  local phase="" pflow=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line="${line%$'\r'}"
    [[ "$line" =~ $RE_SKIP_LINE ]] && continue
    [[ "$line" != *$'\t'* ]] || cfg_err "$n" "tab in a key line"
    [[ "$line" =~ $RE_KEY ]] || cfg_err "$n" "not a key: value line"
    indent="${#BASH_REMATCH[1]}" key="${BASH_REMATCH[2]}" rest="${BASH_REMATCH[3]}"
    case "$indent" in 0 | 2 | 4 | 6) ;; *) cfg_err "$n" "bad indentation (0, 2, 4 or 6 spaces)" ;; esac
    # a top-level humanize: is preflight.sh's: skipped, its value not read,
    # repeats allowed; it closes the section above it, so a line indented
    # under it is refused, never read as that section's
    [ "$indent:$key" != 0:humanize ] || { top="" skill="" section="" phase=""; continue; }
    # review takes one key, and that key stands nowhere else
    if [ "$top" = review ] && [ "$indent" != 0 ]; then
      [ "$indent:$key" = 2:tool-rewrites ] || cfg_err "$n" "unknown key $key in review (it takes tool-rewrites)"
    elif [ "$key" = tool-rewrites ]; then
      cfg_err "$n" "tool-rewrites outside review"
    fi
    # indent 6: a reason line of the gates phase above it
    if [ "$indent" = 6 ]; then
      [ "$top" = gates ] && [ -n "$phase" ] || cfg_err "$n" "$key outside a gates phase"
      [ "$pflow" = 0 ] || cfg_err "$n" "gates.$skill.$phase has its reasons on one line already"
      gate_reason "$key" "$rest" "$n"
      continue
    fi
    phase="" pflow=0
    # indent 4 under a gates skill: a phase (gate_phase reads the line)
    if [ "$indent" = 4 ] && [ "$top" = gates ] && [ -n "$skill" ]; then
      gate_phase "$key" "$rest" "$n"
      continue
    fi
    if [ "$top" = secret-scan ] && [ "$indent" != 0 ] && [ "$key" != test-paths ]; then
      cfg_err "$n" "unknown key in secret-scan (test-paths)"
    fi
    case "$indent:$key" in
      0:secret-scan) path=secret-scan top=secret-scan skill="" section="" ;;
      *:test-paths)
        path="secret-scan.test-paths"
        [ "$indent:$top" = 2:secret-scan ] || cfg_err "$n" "test-paths outside secret-scan"
        ;;
      0:tracker | 0:gates) path="$key" top="$key" skill="" section="" ;;
      0:tdd) path=tdd top=tdd skill="" section="" has_tdd=1 ;;
      0:review) path=review top=review skill="" section="" ;;
      # a value of its own: a line indented under it is no section's
      0:move) path=move top="" skill="" section="" ;;
      *:move) cfg_err "$n" "move is a top-level key: write it with no indentation" ;;
      2:tool-rewrites) path=review.tool-rewrites ;;
      2:enabled | 2:command)
        path="tdd.$key"
        [ "$top" = tdd ] || cfg_err "$n" "$key outside tdd"
        ;;
      2:provider | 2:project | 2:statuses)
        path="tracker.$key"
        [ "$top" = tracker ] || cfg_err "$n" "$key outside tracker"
        section=""
        ;;
      4:brief | 4:building | 4:review)
        path="tracker.statuses.$key"
        [ "$top" = tracker ] && [ "$section" = statuses ] || cfg_err "$n" "$key outside statuses"
        ;;
      2:feat | 2:fix)
        path="gates.$key"
        [ "$top" = gates ] || cfg_err "$n" "$key outside gates"
        skill="$key"
        ;;
      4:*)
        [[ ! "$key" =~ ^[0-9]+$ ]] || cfg_err "$n" "$key outside gates.feat or gates.fix"
        case "$key" in
          feat | fix)
            if [ "$top" = gates ]; then cfg_err "$n" "unknown key"; fi
            cfg_err "$n" "$key outside gates"
            ;;
        esac
        cfg_err "$n" "unknown key"
        ;;
      0:feat | 0:fix) cfg_err "$n" "$key outside gates" ;;
      2:*)
        if [[ "$key" =~ ^[0-9]+$ ]]; then
          cfg_err "$n" "$key outside gates.feat or gates.fix"
        elif [ "$top" = gates ]; then
          cfg_err "$n" "unknown skill $key (feat or fix)"
        else
          cfg_err "$n" "unknown key"
        fi
        ;;
      *) cfg_err "$n" "unknown key" ;;
    esac
    [[ "$seen" != *" $path "* ]] || cfg_err "$n" "duplicate $path"
    seen="$seen$path "
    case "$path" in
      tracker | gates | gates.feat | gates.fix | tdd | secret-scan | review) no_value "$rest" "$n" "$path" ;;
      secret-scan.test-paths) path_list "$rest" "$n" ;;
      review.tool-rewrites) parse_rewrites "$rest" "$n" ;;
      move)
        parse_value "$rest" "$n" "$path" empty
        case "$val" in
          auto | ship) move_mode="$val" ;;
          *) cfg_err "$n" "move must be auto (a run follows main) or ship (main comes in at the ship)" ;;
        esac
        ;;
      tdd.enabled) parse_value "$rest" "$n" "$path" empty; tdd_enabled="$val" ;;
      tdd.command) parse_value "$rest" "$n" "$path" empty; tdd_command="$val" ;;
      tracker.statuses) no_value "$rest" "$n" "$path"; section=statuses ;;
      tracker.provider)
        parse_value "$rest" "$n" "$path"
        [ "$val" = github ] || cfg_err "$n" "provider must be github"
        ;;
      tracker.project)
        parse_value "$rest" "$n" "$path"
        [[ "$val" =~ $RE_URL ]] || cfg_err "$n" "project must be https://github.com/users|orgs/<login>/projects/<number>"
        kind="${BASH_REMATCH[1]}" login="${BASH_REMATCH[2]}" number="${BASH_REMATCH[3]}"
        ;;
      tracker.statuses.brief) parse_value "$rest" "$n" "$path"; st_brief="$val" ;;
      tracker.statuses.building) parse_value "$rest" "$n" "$path"; st_building="$val" ;;
      tracker.statuses.review) parse_value "$rest" "$n" "$path"; st_review="$val" ;;
    esac
  done <"$config"
  [[ "$seen" == *" tracker "* ]] || return 0
  has_tracker=1
  for k in tracker tracker.provider tracker.project tracker.statuses \
    tracker.statuses.brief tracker.statuses.building tracker.statuses.review; do
    [[ "$seen" == *" $k "* ]] || die ".logistics.yml: missing $k"
  done
  [[ "$number" =~ ^[0-9]+$ ]] || die ".logistics.yml: bad project number"
  board_ref="$kind/$login/projects/$number"
}

# cmd_gates <skill>: the skill's non-auto cells, canonical (phases
# ascending; within a phase the size reason, then design-note (feat.6 only),
# the assessment's reasons in ASSESS_REASONS order (fix.1 only), the test's in
# TEST_REASONS order (fix.3 only) or the finding reasons in FINDING_REASONS
# order; each a plain token, or size tokens in small, medium, large order),
# then ` | ` and the same cells by phase name.
cmd_gates() {
  local n r z t out="" shown="" s v
  for n in 1 2 3 4 5 6 7; do
    phase_name "$1" "$n" || continue
    for r in "" design-note $ASSESS_REASONS $TEST_REASONS $FINDING_REASONS; do
      for z in "" small medium large; do
        t="$1.$n${r:+.$r}${z:+.$z}"
        [[ "$gcells" == *" $t="* ]] || continue
        s="${gcells#*" $t="}"
        v="${s%% *}"
        out="$out $t=$v"
        shown="$shown $pname.${r:-size}${z:+.$z}=$v"
      done
    done
  done
  if [ -z "$out" ]; then
    say "gates none"
  else
    say "gates ${out# } | ${shown# }"
  fi
}

# cmd_tdd: the tdd section's meaning. No section, or enabled off in any
# case: off (the command ignored); on: the command, which must be there.
cmd_tdd() {
  local e
  if [ "$has_tdd" = 0 ]; then
    say "tdd off"
    return 0
  fi
  e="$(printf '%s' "$tdd_enabled" | tr '[:upper:]' '[:lower:]')"
  case "$e" in
    off) say "tdd off" ;;
    on)
      [ -n "$tdd_command" ] || die ".logistics.yml: tdd.enabled is on and tdd.command is missing"
      say "tdd on $tdd_command"
      ;;
    *) die ".logistics.yml: tdd needs enabled: on or off" ;;
  esac
}

# cmd_secret_scan: the project's test paths, in the one-line form setup, the
# state file and secret-scan.sh --test-paths carry.
cmd_secret_scan() {
  if [ -z "$test_paths" ]; then say "secret-scan none"; else say "secret-scan test-paths $test_paths"; fi
}

# cmd_tool_rewrites: the list the file sets, or `default` without the key.
cmd_tool_rewrites() { say "tool-rewrites ${tool_rewrites:-default}"; }

# cmd_move: auto (also without the key) or ship.
cmd_move() { say "move $move_mode"; }

# --- gh plumbing --------------------------------------------------------------

gh_out="" gh_reason="" errfile="" tmpfiles=()
cleanup() { [ "${#tmpfiles[@]}" -eq 0 ] || command rm -f -- "${tmpfiles[@]}"; }

# run_gh <args>: stdout into $gh_out; on failure stdout is dropped and the
# reason, taken from stderr's first line, goes into $gh_reason.
run_gh() {
  local first=""
  if gh_out="$(gh "$@" 2>"$errfile")"; then return 0; fi
  gh_out=""
  IFS= read -r first <"$errfile" || true
  case "$first" in
    *"gh auth login"*) gh_reason="gh not authenticated; run gh auth login" ;;
    *INSUFFICIENT_SCOPES* | *"required scopes"*)
      gh_reason="token lacks the project scope; run gh auth refresh -s project" ;;
    *"Could not resolve to a ProjectV2"*)
      gh_reason="board $board_ref not found or not visible to this account; check tracker.project" ;;
    *)
      first="${first#gh: }"
      first="${first#GraphQL: }"
      gh_reason="$(clean "$first")"
      ;;
  esac
  [ -n "$gh_reason" ] || gh_reason="gh failed"
  return 1
}

# current_repo: sets $cur_repo the way gh issue resolves it (FR-029).
cur_repo=""
current_repo() {
  run_gh repo view --json nameWithOwner --jq .nameWithOwner || return 1
  if [[ ! "$gh_out" =~ $RE_REPO ]]; then
    gh_reason="gh repo view gave no owner/repo"
    return 1
  fi
  cur_repo="$gh_out"
}

# parse_ref <ref>: sets $ref_owner, $ref_repo (empty for #N), $ref_num.
ref_owner="" ref_repo="" ref_num=""
parse_ref() {
  if [[ "$1" =~ $RE_REF_SHORT ]]; then
    ref_owner="" ref_repo="" ref_num="${BASH_REMATCH[1]}"
  elif [[ "$1" =~ $RE_REF_FULL ]]; then
    ref_owner="${BASH_REMATCH[1]}" ref_repo="${BASH_REMATCH[2]}" ref_num="${BASH_REMATCH[3]}"
  else
    die "malformed issue ref \"$(clean "$1")\" (want #N or owner/repo#N)" 2
  fi
}

# resolve_ref: fills $ref_owner/$ref_repo for #N from the current repo.
resolve_ref() {
  [ -z "$ref_owner" ] || return 0
  current_repo || return 1
  ref_owner="${cur_repo%%/*}" ref_repo="${cur_repo#*/}"
}

valid_id() { [[ "$1" =~ $RE_ID ]]; }

# read_rows <filter output>: the tab-separated lines of J_BOARD / J_ITEM.
#   B <board_id> <can_update> <field_id>   the board (sets $have_b)
#   O <option id> <option name>            one per Status option: opt_ids/opt_names
#   I <issue_id> <item_id> <cur_opt>       the issue (sets $have_i); item_id and
#                                          cur_opt are empty when it isn't on the board
have_b=0 have_i=0 board_id="" can_update="" field_id="" issue_id="" item_id="" cur_opt=""
opt_ids=() opt_names=()
read_rows() {
  local tag f1 f2 f3
  have_b=0 have_i=0 opt_ids=() opt_names=()
  while IFS=$'\t' read -r tag f1 f2 f3; do
    case "$tag" in
      B) have_b=1 board_id="$f1" can_update="$f2" field_id="$f3" ;;
      O) opt_ids+=("$f1") opt_names+=("$f2") ;;
      I) have_i=1 issue_id="$f1" item_id="$f2" cur_opt="$f3" ;;
    esac
  done <<<"$1"
}

# board_problem: true (and $reason set) when the board can't take moves.
reason=""
board_problem() {
  if [ "$have_b" = 0 ]; then
    reason="board $board_ref not found or not visible to this account; check tracker.project"
  elif [ "$can_update" != true ]; then
    reason="this account can't edit board $board_ref; ask for write access"
  elif [ -z "$field_id" ]; then
    reason="board $board_ref has no single-select Status field"
  elif ! valid_id "$board_id" || ! valid_id "$field_id"; then
    reason="unexpected ID in the board's response"
  else
    return 1
  fi
}

# option_id <name>: sets $opt to the ID of the option named exactly <name>.
opt=""
option_id() {
  local i
  for i in ${opt_names[@]+"${!opt_names[@]}"}; do
    if [ "${opt_names[$i]}" = "$1" ]; then
      opt="${opt_ids[$i]}"
      return 0
    fi
  done
  return 1
}

# --- subcommands --------------------------------------------------------------

cmd_check() {
  local line body="" in_body=0 name scopes="" have_scopes=0 k unknown="" list="" i
  run_gh api graphql --include -f query="$Q_BOARD" -f login="$login" -F number="$number" --jq "$J_BOARD" ||
    die "$gh_reason"
  while IFS= read -r line; do
    line="${line%$'\r'}"
    if [ "$in_body" = 1 ]; then
      body+="$line"$'\n'
    elif [ -z "$line" ]; then
      in_body=1
    else
      name="${line%%:*}"
      case "$name" in
        [Xx]-[Oo][Aa][Uu][Tt][Hh]-[Ss][Cc][Oo][Pp][Ee][Ss])
          have_scopes=1
          scopes="${line#*:}"
          ;;
      esac
    fi
  done <<<"$gh_out"
  if [ "$have_scopes" = 1 ] && [[ ! "$scopes" =~ $RE_SCOPE_PROJECT ]]; then
    die "token lacks the project scope; run gh auth refresh -s project"
  fi
  read_rows "$body"
  if board_problem; then die "$reason"; fi
  for k in brief building review; do
    status_name "$k"
    option_id "$sname" || unknown+="unknown status \"$(clean "$sname")\" (statuses.$k); "
  done
  if [ -n "$unknown" ]; then
    for i in ${opt_names[@]+"${!opt_names[@]}"}; do
      if [ "$i" -ge 10 ]; then
        list+=", ..."
        break
      fi
      [ -z "$list" ] || list+=", "
      list+="\"$(clean "${opt_names[$i]}")\""
    done
    die "${unknown}board options: ${list:-none}"
  fi
  say "ok $board_ref ($(clean "$st_brief"), $(clean "$st_building"), $(clean "$st_review"))"
}

cmd_read_issue() {
  parse_ref "$1"
  resolve_ref || die "$gh_reason"
  run_gh issue view "$ref_num" -R "$ref_owner/$ref_repo" --json number,title,body,labels,url ||
    die "$gh_reason"
  printf '%s\n' "$gh_out"
}

# trim_blank <text>: drops leading and trailing blank lines; sets $val.
trim_blank() {
  val="$1"
  while [[ "$val" == $'\n'* ]]; do val="${val#$'\n'}"; done
  while [[ "$val" == *$'\n' ]]; do val="${val%$'\n'}"; done
}

# doc_parts <file> <kind> <title prefix> <section 1> <section 2>: sets
# $title, $part1, $part2 (each section's text, outside-fence "## " lines
# start sections), or refuses (exit 2) naming <kind> and the section.
title="" part1="" part2=""
doc_parts() {
  local file="$1" kind="$2" prefix="$3" s1="$4" s2="$5"
  local line first=1 fence=0 section="" lines1="" lines2=""
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [ "$first" = 1 ]; then
      first=0
      [[ "$line" == "$prefix"* ]] || die "$kind has no \"$prefix\" first line" 2
      title="${line#"$prefix"}"
      continue
    fi
    if [ "$fence" = 0 ] && [[ "$line" == "## "* ]]; then
      case "${line%"${line##*[! ]}"}" in
        "$s1") section=1 ;;
        "$s2") section=2 ;;
        *) section="" ;;
      esac
      continue
    fi
    [[ "$line" != '```'* ]] || fence=$((1 - fence))
    case "$section" in
      1) lines1+="$line"$'\n' ;;
      2) lines2+="$line"$'\n' ;;
    esac
  done <"$file"
  [ -n "${title//[[:space:]]/}" ] || die "$kind title is empty" 2
  trim_blank "$lines1"; part1="$val"
  trim_blank "$lines2"; part2="$val"
  [ -n "${part1//[[:space:]]/}" ] || die "$kind has no ${s1#"## "} section" 2
  [ -n "${part2//[[:space:]]/}" ] || die "$kind has no ${s2#"## "} section" 2
}

# brief_label <file>: sets the caller's $label from the brief header's first
# "- Kind:" line (before the first "## " line): feat (also when there is
# none) or bug gives that label, none no label; anything else exits 2.
brief_label() {
  local line kind=feat
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    [[ "$line" != "## "* ]] || break
    if [[ "$line" == "- Kind:"* ]]; then
      kind="${line#- Kind:}"
      kind="${kind#"${kind%%[! ]*}"}"
      kind="${kind%"${kind##*[! ]}"}"
      break
    fi
  done <"$1"
  case "$kind" in
    feat | bug) label=(--label "$kind") ;;
    none) label=() ;;
    *) die "brief has a malformed Kind line (want feat, bug or none)" 2 ;;
  esac
}

RE_BRIEF_PATH='^specs/briefs/[a-z0-9][a-z0-9-]*\.md$'
RE_ASSESSMENT_PATH='^\.specify/bugs/([a-z0-9][a-z0-9-]*)/assessment\.md$'

cmd_create_issue() {
  local path="$1" confirmed="$2" kind sub dir want body url slug="" label=() note=""
  # The path decides the source: a brief, or a bug's assessment.
  if [[ "$path" =~ $RE_BRIEF_PATH ]]; then
    kind=brief sub=specs/briefs
  elif [[ "$path" =~ $RE_ASSESSMENT_PATH ]]; then
    slug="${BASH_REMATCH[1]}"
    kind=assessment sub=".specify/bugs/$slug"
  else
    die "brief path must be specs/briefs/<name>.md or .specify/bugs/<slug>/assessment.md" 2
  fi
  [[ "$confirmed" =~ $RE_REPO ]] || die "malformed repo \"$(clean "$confirmed")\" (want owner/repo)" 2
  # The directory must physically be <root>/<sub>: a symlinked parent
  # resolves elsewhere. A leaf symlink is refused outright.
  dir="$(cd -P -- "$root/$sub" 2>/dev/null && pwd -P)" || die "no $sub directory" 2
  want="$(cd -P -- "$root" && pwd -P)/$sub"
  [ "$dir" = "$want" ] || die "$sub resolves outside the repo" 2
  [ -f "$root/$path" ] && [ ! -L "$root/$path" ] || die "$kind is not a regular file" 2

  body="$(mktemp)"
  tmpfiles+=("$body")
  if [ "$kind" = brief ]; then
    doc_parts "$root/$path" brief "# Brief: " "## Why" "## Behaviour"
    printf '## Why\n%s\n\n## Behaviour\n%s\n\nBrief: %s\n' "$part1" "$part2" "$path" >"$body"
    brief_label "$root/$path"
  else
    doc_parts "$root/$path" assessment "# Bug Assessment: " "## Symptom" "## Root Cause Hypothesis"
    ! secret_rule "$part1"$'\n'"$part2" ||
      die "assessment's Symptom or Root Cause Hypothesis holds a secret-looking value; redact it first" 2
    printf '## Symptom\n%s\n\n## Root cause\n%s\n\nTrail: .specify/bugs/%s/\n' "$part1" "$part2" "$slug" >"$body"
    label=(--label bug)
  fi

  current_repo || die "could not create the issue ($gh_reason)"
  # The user confirmed a repo at the gate: never create it anywhere else.
  [ "$cur_repo" = "$confirmed" ] ||
    die "could not create the issue (current repo is $cur_repo, not $confirmed named at the gate)"
  # Never retried, but for a missing label: gh checks labels before it
  # creates anything, so that retry cannot duplicate the issue.
  if ! run_gh issue create -R "$cur_repo" --title "$title" --body-file "$body" ${label[@]+"${label[@]}"}; then
    [[ "${#label[@]}" != 0 && "$gh_reason" == *"could not add label"*"not found"* ]] ||
      die "could not create the issue ($gh_reason)"
    run_gh issue create -R "$cur_repo" --title "$title" --body-file "$body" ||
      die "could not create the issue ($gh_reason)"
    note=" (without the ${label[1]} label: $cur_repo has none)"
  fi
  url="$gh_out"
  [[ "$url" =~ $RE_ISSUE_URL ]] || die "could not create the issue (unexpected URL from gh: $(clean "$url"))"
  say "created ${BASH_REMATCH[1]}#${BASH_REMATCH[2]}$note"
}

# set_attempt <status name>: one try. Returns 0 done, 1 gh failure (worth a
# retry), 2 a result that a retry won't change. Sets $reason and $changed;
# sets $added once an add succeeds (the caller clears it, a retry keeps it).
added=0 changed=0
set_attempt() {
  changed=0
  if ! resolve_ref; then
    reason="$gh_reason"
    return 1
  fi
  if ! run_gh api graphql -f query="$Q_ITEM" -f login="$login" -F number="$number" \
    -f owner="$ref_owner" -f repo="$ref_repo" -F issue="$ref_num" --jq "$J_ITEM"; then
    reason="$gh_reason"
    return 1
  fi
  read_rows "$gh_out"
  if board_problem; then return 2; fi
  if ! option_id "$1"; then
    reason="unknown status \"$(clean "$1")\" on the board"
    return 2
  fi
  if [ "$have_i" = 0 ]; then
    reason="issue $ref not found"
    return 2
  fi
  if ! valid_id "$issue_id" || ! valid_id "$opt" || { [ -n "$item_id" ] && ! valid_id "$item_id"; }; then
    reason="unexpected ID in the issue's response"
    return 2
  fi
  if [ -z "$item_id" ]; then
    if ! run_gh api graphql -f query="$M_ADD" -f project="$board_id" -f content="$issue_id" --jq "$J_ADD"; then
      reason="$gh_reason"
      return 1
    fi
    if ! valid_id "$gh_out"; then
      reason="unexpected ID in the add response"
      return 2
    fi
    item_id="$gh_out" cur_opt="" added=1
  fi
  if [ "$cur_opt" != "$opt" ]; then
    if ! run_gh api graphql -f query="$M_SET" -f project="$board_id" -f item="$item_id" \
      -f field="$field_id" -f option="$opt" --jq "$J_SET"; then
      reason="$gh_reason"
      return 1
    fi
    changed=1
  fi
}

ref=""
cmd_set_status() {
  local name rc=0 delay="${TRACKER_RETRY_DELAY:-2}"
  status_name "$1"
  name="$sname"
  ref="$2"
  parse_ref "$ref"
  added=0
  set_attempt "$name" || rc=$?
  # One retry, and only for a gh failure (FR-017); results are final (FR-028).
  if [ "$rc" = 1 ]; then
    [[ "$delay" =~ ^[0-9]+$ ]] || delay=2
    sleep "$delay"
    rc=0
    set_attempt "$name" || rc=$?
  fi
  [ "$rc" = 0 ] || die "could not set $ref to \"$(clean "$name")\" ($reason); set it by hand"
  if [ "$changed" = 0 ]; then
    say "$ref already \"$(clean "$name")\""
    return 0
  fi
  local suffix=""
  [ "$added" = 0 ] || suffix=" (added to board)"
  say "$ref set to \"$(clean "$name")\"$suffix"
}

# --- main ---------------------------------------------------------------------

sub="${1:-}"
[ "$#" -eq 0 ] || shift
case "$sub" in
  check) [ "$#" -eq 0 ] || usage ;;
  read-issue) [ "$#" -eq 1 ] || usage ;;
  create-issue) [ "$#" -eq 2 ] || usage ;;
  set-status)
    [ "$#" -eq 2 ] || usage
    case "$1" in brief | building | review) ;; *) usage ;; esac
    ;;
  gates)
    [ "$#" -eq 1 ] || usage
    case "$1" in feat | fix) ;; *) usage ;; esac
    # The config text on stdin: no repo read, no gh.
    config=/dev/stdin
    parse_config
    cmd_gates "$1"
    exit 0
    ;;
  tdd)
    [ "$#" -eq 0 ] || usage
    # The config text on stdin: no repo read, no gh.
    config=/dev/stdin
    parse_config
    cmd_tdd
    exit 0
    ;;
  secret-scan)
    [ "$#" -eq 0 ] || usage
    # The config text on stdin: no repo read, no gh.
    config=/dev/stdin
    parse_config
    cmd_secret_scan
    exit 0
    ;;
  tool-rewrites)
    [ "$#" -eq 0 ] || usage
    # The config text on stdin: no repo read, no gh.
    config=/dev/stdin
    parse_config
    cmd_tool_rewrites
    exit 0
    ;;
  move)
    [ "$#" -eq 0 ] || usage
    # The config text on stdin: no repo read, no gh.
    config=/dev/stdin
    parse_config
    cmd_move
    exit 0
    ;;
  *) usage ;;
esac

root="$(git rev-parse --show-toplevel 2>/dev/null)" || root="$PWD"
config="$root/.logistics.yml"
if [ ! -e "$config" ]; then
  [ -e "$root/.feat-agent.yml" ] && die ".feat-agent.yml is now .logistics.yml; rename it"
  say "off (no .logistics.yml)"
  exit 0
fi
[ -f "$config" ] && [ -r "$config" ] || die ".logistics.yml is not a readable file"
parse_config
# A file with gates only (or neither key): tracking off, no gh call.
if [ "$has_tracker" = 0 ]; then
  say "off (no tracker: in .logistics.yml)"
  exit 0
fi

command -v gh >/dev/null 2>&1 || die "gh not found; install it (https://cli.github.com)"
trap cleanup EXIT
errfile="$(mktemp)"
tmpfiles+=("$errfile")

case "$sub" in
  check) cmd_check ;;
  read-issue) cmd_read_issue "$1" ;;
  create-issue) cmd_create_issue "$1" "$2" ;;
  set-status) cmd_set_status "$1" "$2" ;;
esac

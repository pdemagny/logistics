#!/usr/bin/env bash
# Offline tests for .apm/skills/feat/scripts/tracker.sh (mise run test:tracker).
#
# Each case gets a temp git repo (with or without .logistics.yml) and a case
# dir. The stub tests/tracker/bin/gh, first on PATH, answers `gh repo` and
# `gh issue` from case files and hands `gh api` to the real gh, whose config
# (GH_CONFIG_DIR) sends every request to fake_github.py on a unix socket: the
# real -f/-F handling and --jq filters run, and nothing reaches GitHub.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(cd "$here/../.." && pwd -P)"
script="$root/.apm/skills/feat/scripts/tracker.sh"
fixtures="$here/fixtures"

current="setup"
fail() {
  printf 'FAIL %s: %s\n' "$current" "$1"
  if [ -n "${out+x}" ]; then printf '  output: %s\n' "$out"; fi
  exit 1
}

real_gh="$(command -v gh)" || fail "install gh (mise install)"
command -v python3 >/dev/null || fail "python3 not found"

work="$(mktemp -d)"
endpoint_pid=""
finish() {
  if [ -n "$endpoint_pid" ]; then kill "$endpoint_pid" 2>/dev/null || true; fi
  command rm -rf -- "$work"
}
trap finish EXIT

CONFIG='tracker:
  provider: github
  project: https://github.com/users/alice/projects/2
  statuses:
    brief: Brief
    building: In progress
    review: In review
'

# new_case <name>: a fresh repo ($repo) and case dir ($case_dir).
new_case() {
  current="$1"
  local d="$work/$1"
  mkdir -p "$d/repo" "$d/case" "$d/ghcfg"
  git -C "$d/repo" init -q
  repo="$d/repo" case_dir="$d/case" ghcfg="$d/ghcfg"
  printf 'http_unix_socket: %s\n' "$case_dir/s" >"$ghcfg/config.yml"
  unset out
}

write_config() { printf '%s' "$1" >"$repo/.logistics.yml"; }

# fixture <file> <Op>: the endpoint's answer to operation <Op>.
fixture() { command cp -f "$fixtures/$1" "$case_dir/$2.json"; }

# tracker <args>: runs the script in $repo with the endpoint up; sets $out, $rc.
tracker() {
  python3 -I "$here/fake_github.py" "$case_dir/s" "$case_dir" &
  endpoint_pid=$!
  local i
  for i in $(seq 100); do
    [ -S "$case_dir/s" ] && break
    [ "$i" -lt 100 ] || fail "fake endpoint did not start"
    sleep 0.05
  done
  rc=0
  out="$(cd "$repo" && env -u GH_HOST -u GH_REPO -u GITHUB_TOKEN -u GH_ENTERPRISE_TOKEN \
    PATH="$here/bin:$PATH" TRACKER_REAL_GH="$real_gh" TRACKER_CASE="$case_dir" \
    GH_CONFIG_DIR="$ghcfg" GH_TOKEN=test GH_NO_UPDATE_NOTIFIER=1 GH_PROMPT_DISABLED=1 \
    TRACKER_RETRY_DELAY=0 bash "$script" "$@" 2>"$case_dir/stderr")" || rc=$?
  kill "$endpoint_pid" 2>/dev/null || true
  wait "$endpoint_pid" 2>/dev/null || true
  endpoint_pid=""
  command rm -f -- "$case_dir/s"
  [ ! -s "$case_dir/stderr" ] || fail "stderr not empty: $(head -n 3 "$case_dir/stderr")"
}

expect_rc() { [ "$rc" = "$1" ] || fail "exit $rc, want $1"; }
expect_out() { [ "$out" = "$1" ] || fail "want output: $1"; }
expect_no_calls() { [ ! -e "$case_dir/calls" ] || fail "gh was called: $(head -n 1 "$case_dir/calls")"; }

# ops: the operation names the endpoint received, space-separated.
ops() {
  [ -e "$case_dir/requests" ] || return 0
  sed -n 's/^{"op": "\([A-Za-z]*\)".*/\1/p' "$case_dir/requests" | paste -sd ' ' -
}
expect_ops() { [ "$(ops)" = "$1" ] || fail "requests: '$(ops)', want '$1'"; }

ok() { printf 'ok %s\n' "$current"; }

# --- cases -------------------------------------------------------------------

# 1. No config: off, and gh is never called.
new_case "no config"
tracker check
expect_rc 0
expect_out "tracker: off (no .logistics.yml)"
tracker set-status building '#1'
expect_rc 0
expect_out "tracker: off (no .logistics.yml)"
expect_no_calls
ok

# 1b. Old config name: check fails and says to rename it.
new_case "old config name"
printf 'x' >"$repo/.feat-agent.yml"
tracker check
expect_rc 1
expect_out "tracker: error: .feat-agent.yml is now .logistics.yml; rename it"
expect_no_calls
ok

# bad_config <config> <want output>: check fails on it before any gh call.
bad_config() {
  write_config "$1"
  tracker check
  expect_rc 1
  expect_out "$2"
  expect_no_calls
}
err_line='tracker: error: .logistics.yml line'

# 2. Malformed line: each error names the line or the key; gh never runs.
new_case "malformed line"
bad_config "${CONFIG/  provider/   provider}" "$err_line 2: bad indentation (0, 2, 4 or 6 spaces)"
bad_config "${CONFIG/    review:/$'\t'review: }" "$err_line 7: tab in a key line"
bad_config "$CONFIG  owner: alice"$'\n' "$err_line 8: unknown key"
bad_config "$CONFIG    review: Done"$'\n' "$err_line 8: duplicate tracker.statuses.review"
bad_config "${CONFIG/    review: In review$'\n'/}" \
  "tracker: error: .logistics.yml: missing tracker.statuses.review"
bad_config "${CONFIG/provider: github/provider: linear}" "$err_line 2: provider must be github"
ok

# 3. Bad project URL: only https://github.com/users|orgs/<login>/projects/<n>.
new_case "bad project URL"
want="$err_line 3: project must be https://github.com/users|orgs/<login>/projects/<number>"
good='https://github.com/users/alice/projects/2'
for url in 'https://github.com/alice/app' 'http://github.com/users/alice/projects/2' \
  'https://gitlab.com/users/alice/projects/2' 'https://github.com/users/alice/projects/2/views/1' \
  'https://github.com/users/alice/projects/2/'; do
  bad_config "${CONFIG/"$good"/"$url"}" "$want"
done
ok

# 4. Unknown status: named, and at most 10 board options listed.
new_case "unknown status"
write_config "${CONFIG/review: In review/review: In Review}"
fixture board-12.json TrackerBoard
tracker check
expect_rc 1
expect_out 'tracker: error: unknown status "In Review" (statuses.review); board options: "Backlog", "Todo", "Brief", "Ready", "In progress", "Blocked", "In review", "QA", "Staging", "Released", ...'
expect_ops "TrackerBoard"
ok

# 5. Repeat: the item is already at the target, so no mutation.
new_case "repeat"
write_config "$CONFIG"
printf 'alice/app\n' >"$case_dir/repo"
printf 'repo, project\n' >"$case_dir/scopes"
fixture board.json TrackerBoard
tracker check
expect_rc 0
expect_out "tracker: ok users/alice/projects/2 (Brief, In progress, In review)"
command rm -f -- "$case_dir/requests"
fixture item-at-brief.json TrackerItem
tracker set-status brief '#11'
expect_rc 0
expect_out 'tracker: #11 already "Brief"'
expect_ops "TrackerItem"
for frag in '"owner": "alice"' '"repo": "app"' '"issue": 11' '"login": "alice"' '"number": 2'; do
  grep -qF "$frag" "$case_dir/requests" || fail "TrackerItem variables lack $frag"
done
ok

# 6. Item missing: added to the board, then set.
new_case "item missing"
write_config "$CONFIG"
printf 'alice/app\n' >"$case_dir/repo"
fixture item-missing.json TrackerItem
fixture add.json TrackerAdd
fixture set.json TrackerSet
tracker set-status brief '#11'
expect_rc 0
expect_out 'tracker: #11 set to "Brief" (added to board)'
expect_ops "TrackerItem TrackerAdd TrackerSet"
grep -q '"option": "opt_brief"' < <(grep '"op": "TrackerSet"' "$case_dir/requests") ||
  fail "TrackerSet's option is not the Brief option ID"
grep -q '"item": "PVTI_new1"' < <(grep '"op": "TrackerSet"' "$case_dir/requests") ||
  fail "TrackerSet's item is not the added item"
ok

# 7. Hostile value: nothing from the config is evaluated or sent to gh, and
# echoed values are cleaned.
new_case "hostile value"
write_config "${CONFIG/brief: Brief/brief: \$(touch pwned)}"
fixture board.json TrackerBoard
tracker check
expect_rc 1
expect_out "tracker: error: unknown status \"\$(touch pwned)\" (statuses.brief); board options: \"Brief\", \"In progress\", \"In review\", \"Done\""
[ -z "$(find "$work" "${TMPDIR:-/tmp}" -maxdepth 4 -name pwned 2>/dev/null)" ] || fail "pwned was created"
! grep -q pwned "$case_dir/requests" || fail "pwned reached gh"
write_config "${CONFIG/building: In progress/building: In$'\e'[31mprogress}"
tracker check
expect_rc 1
expect_out 'tracker: error: unknown status "In?[31mprogress" (statuses.building); board options: "Brief", "In progress", "In review", "Done"'
write_config "${CONFIG/building: In progress/building: In$'\xe2\x80\xae'pro$'\xe2\x81\xa6'g$'\xe2\x80\x8b'ress}"
tracker check
expect_rc 1
expect_out 'tracker: error: unknown status "In?pro?g?ress" (statuses.building); board options: "Brief", "In progress", "In review", "Done"'
ok

# 8. Retry then success: the first read fails once (502), the retry goes on.
new_case "retry then success"
write_config "$CONFIG"
printf 'alice/app\n' >"$case_dir/repo"
fixture item-other.json TrackerItem
fixture set.json TrackerSet
: >"$case_dir/TrackerItem.fail"
tracker set-status review '#11'
expect_rc 0
expect_out 'tracker: #11 set to "In review"'
expect_ops "TrackerItem TrackerItem TrackerSet"
[ ! -e "$case_dir/TrackerItem.fail" ] || fail "the fault was not hit"
ok

# 9. Upstream repo: the issue goes where gh resolves the repo (a fork's
# upstream) only when that is the repo the user confirmed, and the body keeps
# a fenced "## " line inside Behaviour.
new_case "upstream repo"
write_config "$CONFIG"
printf 'up/r\n' >"$case_dir/repo"
printf 'https://github.com/up/r/issues/7\n' >"$case_dir/issue-url"
mkdir -p "$repo/specs/briefs"
printf '%s\n' '# Brief: Add a widget' '- Size: small' '' \
  '## Why' 'Users need widgets.' '' \
  '## Today' 'No widgets.' '' \
  '## Behaviour' '- A widget shows.' '```markdown' '## not a heading' '```' '- It stays.' '' \
  '## Out of scope' '- Gadgets.' >"$repo/specs/briefs/add-widget.md"
tracker create-issue specs/briefs/add-widget.md alice/app
expect_rc 1
expect_out "tracker: error: could not create the issue (current repo is up/r, not alice/app named at the gate)"
! grep -q '^issue create' "$case_dir/calls" || fail "an issue was created in an unconfirmed repo"
tracker create-issue specs/briefs/add-widget.md up/r
expect_rc 0
expect_out "tracker: created up/r#7"
grep -q '^issue create -R up/r --title Add a widget --body-file ' "$case_dir/calls" ||
  fail "issue create call: $(grep '^issue create' "$case_dir/calls" || true)"
grep -q '^issue create .* --label feat$' "$case_dir/calls" || fail "a brief without Kind is not labelled feat"
for frag in '## Why' 'Users need widgets.' '## Behaviour' '- A widget shows.' '## not a heading' \
  '- It stays.' 'Brief: specs/briefs/add-widget.md'; do
  grep -qxF -- "$frag" "$case_dir/body" || fail "body lacks: $frag"
done
[ "$(tail -n 1 "$case_dir/body")" = 'Brief: specs/briefs/add-widget.md' ] || fail "body's last line is not the Brief: line"
for frag in 'No widgets.' 'Gadgets.' '# Brief: Add a widget'; do
  ! grep -qF -- "$frag" "$case_dir/body" || fail "body holds: $frag"
done
ok

# 9b. Tiny brief: /tiny's cut-down brief (header, Why, Behaviour,
# Acceptance) is a brief to create-issue, unchanged; its Kind names the label.
new_case "tiny brief"
write_config "$CONFIG"
printf 'up/r\n' >"$case_dir/repo"
printf 'https://github.com/up/r/issues/12\n' >"$case_dir/issue-url"
mkdir -p "$repo/specs/briefs"
printf '%s\n' '# Brief: Fix the install link' '- Size: tiny — one link in README' \
  '- Short name: install-link' '- Kind: bug' '' \
  '## Why' 'The link 404s.' '' \
  '## Behaviour' '- The link opens the install page.' '' \
  '## Acceptance' '- The link resolves.' >"$repo/specs/briefs/install-link.md"
tracker create-issue specs/briefs/install-link.md up/r
expect_rc 0
expect_out "tracker: created up/r#12"
grep -q '^issue create -R up/r --title Fix the install link --body-file .* --label bug$' "$case_dir/calls" ||
  fail "issue create call: $(grep '^issue create' "$case_dir/calls" || true)"
for frag in 'The link 404s.' '- The link opens the install page.' 'Brief: specs/briefs/install-link.md'; do
  grep -qxF -- "$frag" "$case_dir/body" || fail "body lacks: $frag"
done
for frag in 'Size: tiny' 'Kind:' 'The link resolves.'; do
  ! grep -qF -- "$frag" "$case_dir/body" || fail "body holds: $frag"
done
ok

# 9c. Brief Kind: none gives no label; a Kind other than feat, bug or none
# is refused before any gh call; a Kind line inside a section is not the
# header's; a repo without the feat label gets the issue without it.
new_case "brief kind"
write_config "$CONFIG"
printf 'up/r\n' >"$case_dir/repo"
printf 'https://github.com/up/r/issues/13\n' >"$case_dir/issue-url"
mkdir -p "$repo/specs/briefs"
# write_brief <Kind line>: a brief with that header line ('' for none).
write_brief() {
  printf '%s\n' '# Brief: Tidy the docs' '- Size: tiny — wording' "$1" '' \
    '## Why' 'Docs are messy.' '- Kind: bug' '' \
    '## Behaviour' '- Docs read well.' >"$repo/specs/briefs/tidy.md"
}
write_brief '- Kind:  none '
tracker create-issue specs/briefs/tidy.md up/r
expect_rc 0
expect_out "tracker: created up/r#13"
grep -q '^issue create -R up/r --title Tidy the docs --body-file ' "$case_dir/calls" ||
  fail "issue create call: $(grep '^issue create' "$case_dir/calls" || true)"
! grep -q -- '--label' "$case_dir/calls" || fail "Kind: none got a label"
for kind in '- Kind: fix' '- Kind: feat | bug | none' '- Kind:' '- Kind: Feat'; do
  command rm -f -- "$case_dir/calls"
  write_brief "$kind"
  tracker create-issue specs/briefs/tidy.md up/r
  expect_rc 2
  expect_out "tracker: error: brief has a malformed Kind line (want feat, bug or none)"
  expect_no_calls
done
command rm -f -- "$case_dir/calls"
: >"$case_dir/no-label"
write_brief ''
tracker create-issue specs/briefs/tidy.md up/r
expect_rc 0
expect_out "tracker: created up/r#13 (without the feat label: up/r has none)"
[ "$(grep -c '^issue create' "$case_dir/calls")" = 2 ] || fail "want two issue create calls"
grep -q -- '--label feat$' < <(grep '^issue create' "$case_dir/calls" | head -n 1) || fail "the first call lacks --label feat"
grep -qv -- '--label' < <(grep '^issue create' "$case_dir/calls" | tail -n 1) || fail "the retry kept --label"
ok

# 10. Symlinked path: specs/briefs points outside the repo, so the brief is
# refused before any gh call.
new_case "symlinked path"
write_config "$CONFIG"
mkdir -p "$repo/specs" "$work/outside"
printf '%s\n' '# Brief: X' '## Why' 'w' '## Behaviour' 'b' >"$work/outside/x.md"
ln -s "$work/outside" "$repo/specs/briefs"
tracker create-issue specs/briefs/x.md up/r
expect_rc 2
expect_out "tracker: error: specs/briefs resolves outside the repo"
expect_no_calls
ok

# 11. Read issue: #N resolves to the current repo and gh's JSON is printed
# as is.
new_case "read issue"
write_config "$CONFIG"
printf 'o/r\n' >"$case_dir/repo"
fixture issue.json issue
tracker read-issue '#5'
expect_rc 0
expect_out "$(cat "$fixtures/issue.json")"
grep -qx 'issue view 5 -R o/r --json number,title,body,labels,url' "$case_dir/calls" ||
  fail "issue view call: $(grep '^issue view' "$case_dir/calls" || true)"
ok

# 12. Missing project scope: check refuses a token without it (read:project
# is not enough) and names the fix.
new_case "missing project scope"
write_config "$CONFIG"
printf 'repo, read:project\n' >"$case_dir/scopes"
fixture board.json TrackerBoard
tracker check
expect_rc 1
expect_out "tracker: error: token lacks the project scope; run gh auth refresh -s project"
expect_ops "TrackerBoard"
ok

# write_assessment <slug> <lines...>: .specify/bugs/<slug>/assessment.md.
write_assessment() {
  local slug="$1"
  shift
  mkdir -p "$repo/.specify/bugs/$slug"
  printf '%s\n' "$@" >"$repo/.specify/bugs/$slug/assessment.md"
}

# 13. Bug issue: an assessment gives a `bug`-labelled issue whose body holds
# the Symptom (a fenced "## " line included) and the Root Cause Hypothesis,
# and nothing else; an unconfirmed repo still creates nothing.
new_case "bug issue"
write_config "$CONFIG"
printf 'up/r\n' >"$case_dir/repo"
printf 'https://github.com/up/r/issues/8\n' >"$case_dir/issue-url"
write_assessment login-timeout '# Bug Assessment: Login times out' '' \
  '## Report (verbatim or summarized)' 'It hangs at login.' '' \
  '## Symptom' 'Login spins for 30s.' '```text' '## not a heading' '```' '' \
  '## Reproduction' '1. Open /login.' '' \
  '## Suspected Code Paths' '- auth/session.py' '' \
  '## Root Cause Hypothesis' 'The session lock is never released (confidence: medium).' '' \
  '## Proposed Remediation' 'Release the lock.'
tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
expect_rc 0
expect_out "tracker: created up/r#8"
grep -q '^issue create -R up/r --title Login times out --body-file .* --label bug$' "$case_dir/calls" ||
  fail "issue create call: $(grep '^issue create' "$case_dir/calls" || true)"
for frag in '## Symptom' 'Login spins for 30s.' '## not a heading' '## Root cause' \
  'The session lock is never released (confidence: medium).' 'Trail: .specify/bugs/login-timeout/'; do
  grep -qxF -- "$frag" "$case_dir/body" || fail "body lacks: $frag"
done
[ "$(tail -n 1 "$case_dir/body")" = 'Trail: .specify/bugs/login-timeout/' ] || fail "body's last line is not the Trail: line"
for frag in 'It hangs at login.' 'Open /login.' 'auth/session.py' 'Release the lock.' '# Bug Assessment'; do
  ! grep -qF -- "$frag" "$case_dir/body" || fail "body holds: $frag"
done
command rm -f -- "$case_dir/calls"
tracker create-issue .specify/bugs/login-timeout/assessment.md other/r
expect_rc 1
expect_out "tracker: error: could not create the issue (current repo is up/r, not other/r named at the gate)"
! grep -q '^issue create' "$case_dir/calls" || fail "an issue was created in an unconfirmed repo"
ok

# 14. Bad assessment path: a .specify/bugs symlinked outside the repo, or a
# path that is not <slug>/assessment.md, is refused before any gh call.
new_case "bad assessment path"
write_config "$CONFIG"
mkdir -p "$repo/.specify" "$work/outside-bugs/x"
printf '%s\n' '# Bug Assessment: X' '## Symptom' 's' '## Root Cause Hypothesis' 'h' \
  >"$work/outside-bugs/x/assessment.md"
ln -s "$work/outside-bugs" "$repo/.specify/bugs"
tracker create-issue .specify/bugs/x/assessment.md up/r
expect_rc 2
expect_out "tracker: error: .specify/bugs/x resolves outside the repo"
expect_no_calls
tracker create-issue .specify/bugs/x/fix.md up/r
expect_rc 2
expect_out "tracker: error: brief path must be specs/briefs/<name>.md or .specify/bugs/<slug>/assessment.md"
expect_no_calls
ok

# 15. Missing section: an assessment without a Root Cause Hypothesis is
# refused, naming the section, before any gh call.
new_case "missing section"
write_config "$CONFIG"
write_assessment login-timeout '# Bug Assessment: Login times out' '' \
  '## Symptom' 'Login spins for 30s.' '' \
  '## Proposed Remediation' 'Release the lock.'
tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
expect_rc 2
expect_out "tracker: error: assessment has no Root Cause Hypothesis section"
expect_no_calls
ok

# 16. Missing bug label: gh refuses --label before creating anything, so the
# script retries once without it and says so; any other failure is not retried.
new_case "missing bug label"
write_config "$CONFIG"
printf 'up/r\n' >"$case_dir/repo"
printf 'https://github.com/up/r/issues/9\n' >"$case_dir/issue-url"
: >"$case_dir/no-label"
write_assessment login-timeout '# Bug Assessment: Login times out' '' \
  '## Symptom' 'Login spins for 30s.' '' \
  '## Root Cause Hypothesis' 'The session lock is never released.'
tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
expect_rc 0
expect_out "tracker: created up/r#9 (without the bug label: up/r has none)"
[ "$(grep -c '^issue create' "$case_dir/calls")" = 2 ] || fail "want two issue create calls"
grep -qv -- '--label' < <(grep '^issue create' "$case_dir/calls" | tail -n 1) || fail "the retry kept --label"
command rm -f -- "$case_dir/calls" "$case_dir/issue-url"
tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
expect_rc 1
[ "$(grep -c '^issue create' "$case_dir/calls")" = 2 ] || fail "want the label retry only"
command rm -f -- "$case_dir/calls" "$case_dir/no-label"
tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
expect_rc 1
[ "$(grep -c '^issue create' "$case_dir/calls")" = 1 ] || fail "a failure other than the label was retried"
ok

# 17. Secret in the body: an assessment whose Symptom or Root Cause holds a
# secret-looking value (secret-scan.sh's rules) is refused before any gh
# call; a key with no literal value is not a secret. The samples are built
# by concatenation, so this file passes the secret scan itself.
new_case "secret in body"
write_config "$CONFIG"
want="tracker: error: assessment's Symptom or Root Cause Hypothesis holds a secret-looking value; redact it first"
for value in "pass""word=\"hunter2024\"" "\"tok""en\": 'abcd1234efgh'" \
  "API_""KEY=0123456789abcdefghij0123" 'key gh''s_abc' 's''k-proj123' '-----BEG''IN RSA PRIVATE KEY-----'; do
  write_assessment login-timeout '# Bug Assessment: Login times out' '' \
    '## Symptom' 'Login spins.' "$value" '' \
    '## Root Cause Hypothesis' 'The lock is held.'
  tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
  expect_rc 2
  expect_out "$want"
  expect_no_calls
done
printf 'up/r\n' >"$case_dir/repo"
printf 'https://github.com/up/r/issues/9\n' >"$case_dir/issue-url"
for value in 'pass''word=hunter2' '"tok''en": "abc"' "tok""en: \${{ secrets.GH_TOKEN }}" \
  'sec''ret := cfg.GetString("sec''ret")'; do
  write_assessment login-timeout '# Bug Assessment: Login times out' '' \
    '## Symptom' 'Login spins.' "$value" '' \
    '## Root Cause Hypothesis' 'The lock is held.'
  tracker create-issue .specify/bugs/login-timeout/assessment.md up/r
  expect_rc 0
  expect_out "tracker: created up/r#9"
done
ok

# gates <args> < <text>: runs `tracker.sh gates` on stdin (no endpoint, the
# stub gh first on PATH so a call would show); sets $out, $rc.
gates() {
  rc=0
  out="$(cd "$repo" && PATH="$here/bin:$PATH" TRACKER_CASE="$case_dir" \
    bash "$script" gates "$@" 2>"$case_dir/stderr")" || rc=$?
  [ ! -s "$case_dir/stderr" ] || fail "stderr not empty: $(head -n 3 "$case_dir/stderr")"
}

# The fixture's gates lines, `<tokens> | <shown>`, per skill.
FX_FEAT="tracker: gates feat.3=hard feat.4.small=hard feat.4.large=soft feat.6.large=soft feat.7.bugs.large=hard feat.7.prose=soft | plan.size=hard design-review.size.small=hard design-review.size.large=soft implement.size.large=soft code-review.bugs.large=hard code-review.prose=soft"
FX_FIX="tracker: gates fix.1=soft fix.4.medium=hard fix.4.disagree=hard | assess.size=soft code-review.size.medium=hard code-review.disagree=hard"

# 18. Gates (specs/030-gate-reasons, contracts/config.md): phases by name, block
# and flow lines, both skills, comments and quoted values, any order; canonical
# tokens (phases ascending, the size reason then the finding reasons in their
# order, sizes small, medium, large), auto left out, then the same cells by
# phase name; no gh call and no repo file read.
new_case "gates section"
write_config 'gates:
  feat:
    plan:
      size: soft
'
gates feat <"$fixtures/gates.yml"
expect_rc 0
expect_out "$FX_FEAT"
gates fix <"$fixtures/gates.yml"
expect_rc 0
expect_out "$FX_FIX"
expect_no_calls
ok

new_case "gates beside tracker"
# gates before and after tracker: both sections read.
gates feat <<<"gates:
  feat:
    tasks:
      size: hard
$CONFIG"
expect_rc 0
expect_out "tracker: gates feat.5=hard | tasks.size=hard"
gates fix <<<"${CONFIG}gates:
  fix:
    fix:
      size: \"hard\" # quoted
"
expect_rc 0
expect_out "tracker: gates fix.2=hard | fix.size=hard"
# A tracker-only text has no gates.
gates feat <<<"$CONFIG"
expect_rc 0
expect_out "tracker: gates none"
expect_no_calls
ok

new_case "gates sizes and auto"
# A mapping naming all three sizes gives three tokens.
gates feat <<<'gates:
  feat:
    code-review: { size: { small: hard, medium: hard, large: hard } }'
expect_rc 0
expect_out "tracker: gates feat.7.small=hard feat.7.medium=hard feat.7.large=hard | code-review.size.small=hard code-review.size.medium=hard code-review.size.large=hard"
# A section of auto only, an empty phase, an empty gates:, an empty skill
# section: none.
gates feat <<<'gates:
  feat:
    specify:
      size: auto
    plan:
    implement: { size: { large: auto } }
    code-review:
      bugs: auto'
expect_rc 0
expect_out "tracker: gates none"
gates fix <<<'gates:'
expect_rc 0
expect_out "tracker: gates none"
gates fix <<<'gates:
  fix:
  feat:'
expect_rc 0
expect_out "tracker: gates none"
expect_no_calls
ok

new_case "gates reasons"
# The brief's example (specs/briefs/gate-reasons.md), both skills.
BRIEF_GATES='gates:
  feat:
    plan:
      size: hard
    implement:
      size: { large: soft }
    code-review:
      prose: soft
      readability: soft
      bugs: { small: soft, medium: soft, large: hard }
      disagree: hard
  fix:
    assess:
      size: soft
    code-review:
      prose: soft'
gates feat <<<"$BRIEF_GATES"
expect_rc 0
expect_out "tracker: gates feat.3=hard feat.6.large=soft feat.7.bugs.small=soft feat.7.bugs.medium=soft feat.7.bugs.large=hard feat.7.readability=soft feat.7.prose=soft feat.7.disagree=hard | plan.size=hard implement.size.large=soft code-review.bugs.small=soft code-review.bugs.medium=soft code-review.bugs.large=hard code-review.readability=soft code-review.prose=soft code-review.disagree=hard"
gates fix <<<"$BRIEF_GATES"
expect_rc 0
expect_out "tracker: gates fix.1=soft fix.4.prose=soft | assess.size=soft code-review.prose=soft"
# Every code-review reason, written out of order in one flow line and in
# block lines: canonical order out; criterion under feat.
gates feat <<<'gates:
  feat:
    code-review: { criterion: soft, judgement: hard, bug-skip: { large: hard }, disagree: soft, size: hard }
  fix:
    code-review:
      judgement: soft
      prose: hard
      readability: soft
      cuts: hard
      performance: { small: soft, medium: soft }
      security: hard
      standards: soft
      spec: hard
      bugs: soft
      bug-skip: hard
      disagree: soft
      size: soft'
expect_rc 0
expect_out "tracker: gates feat.7=hard feat.7.disagree=soft feat.7.bug-skip.large=hard feat.7.judgement=hard feat.7.criterion=soft | code-review.size=hard code-review.disagree=soft code-review.bug-skip.large=hard code-review.judgement=hard code-review.criterion=soft"
gates fix <<<'gates:
  fix:
    code-review:
      judgement: soft
      prose: hard
      readability: soft
      cuts: hard
      performance: { small: soft, medium: soft }
      security: hard
      standards: soft
      spec: hard
      bugs: soft
      bug-skip: hard
      disagree: soft
      size: soft'
expect_rc 0
expect_out "tracker: gates fix.4=soft fix.4.bugs=soft fix.4.spec=hard fix.4.standards=soft fix.4.security=hard fix.4.performance.small=soft fix.4.performance.medium=soft fix.4.cuts=hard fix.4.readability=soft fix.4.prose=hard fix.4.disagree=soft fix.4.bug-skip=hard fix.4.judgement=soft | code-review.size=soft code-review.bugs=soft code-review.spec=hard code-review.standards=soft code-review.security=hard code-review.performance.small=soft code-review.performance.medium=soft code-review.cuts=hard code-review.readability=soft code-review.prose=hard code-review.disagree=soft code-review.bug-skip=hard code-review.judgement=soft"
# Every phase of each skill by name, flow and block mixed.
gates feat <<<'gates:
  feat:
    specify: { size: soft }
    plan: { size: hard }
    design-review:
      size: { medium: hard }
    tasks: { size: soft }
    implement:
      size: hard
    code-review: { size: soft }'
expect_rc 0
expect_out "tracker: gates feat.2=soft feat.3=hard feat.4.medium=hard feat.5=soft feat.6=hard feat.7=soft | specify.size=soft plan.size=hard design-review.size.medium=hard tasks.size=soft implement.size=hard code-review.size=soft"
gates fix <<<'gates:
  fix:
    assess: { size: soft }
    fix:
      size: hard
    test: { size: { large: soft } }
    code-review:
      size: hard'
expect_rc 0
expect_out "tracker: gates fix.1=soft fix.2=hard fix.3.large=soft fix.4=hard | assess.size=soft fix.size=hard test.size.large=soft code-review.size=hard"
expect_no_calls
ok

new_case "gates design-note"
# Under feat's implement only, after the size cells whatever the order read;
# block and flow form, plain and by size; auto writes nothing.
gates feat <<<'gates:
  feat:
    implement:
      design-note: hard
      size: { large: soft }
    code-review: { prose: soft }'
expect_rc 0
expect_out "tracker: gates feat.6.large=soft feat.6.design-note=hard feat.7.prose=soft | implement.size.large=soft implement.design-note=hard code-review.prose=soft"
gates feat <<<'gates:
  feat:
    implement: { design-note: { large: hard, small: soft }, size: hard }'
expect_rc 0
expect_out "tracker: gates feat.6=hard feat.6.design-note.small=soft feat.6.design-note.large=hard | implement.size=hard implement.design-note.small=soft implement.design-note.large=hard"
gates feat <<<'gates:
  feat:
    implement: { design-note: "soft" }  # the default, written'
expect_rc 0
expect_out "tracker: gates feat.6.design-note=soft | implement.design-note=soft"
gates feat <<<'gates:
  feat:
    implement:
      design-note: auto'
expect_rc 0
expect_out "tracker: gates none"
expect_no_calls
ok

new_case "gates assess reasons"
# contracts/config.md of assess-reasons: under fix's assess only, after the
# size cells, in one order whatever the order read.
gates fix <<<'gates:
  fix:
    assess:
      question: { small: soft }
      behaviour-change: soft
      size: { medium: hard }'
expect_rc 0
expect_out "tracker: gates fix.1.medium=hard fix.1.behaviour-change=soft fix.1.question.small=soft | assess.size.medium=hard assess.behaviour-change=soft assess.question.small=soft"
gates fix <<<'gates:
  fix:
    assess: { assumptions: hard, question: "soft", behaviour-change: { large: hard, small: soft }, remediations: hard, size: soft } # c
    code-review: { prose: soft }'
expect_rc 0
expect_out "tracker: gates fix.1=soft fix.1.remediations=hard fix.1.behaviour-change.small=soft fix.1.behaviour-change.large=hard fix.1.question=soft fix.1.assumptions=hard fix.4.prose=soft | assess.size=soft assess.remediations=hard assess.behaviour-change.small=soft assess.behaviour-change.large=hard assess.question=soft assess.assumptions=hard code-review.prose=soft"
# each key alone, in every accepted value, block and flow
for k in remediations behaviour-change question assumptions; do
  for v in soft hard; do
    for text in $'gates:\n  fix:\n    assess:\n      '"$k: $v" $'gates:\n  fix:\n    assess: { '"$k: $v }"; do
      gates fix <<<"$text"
      expect_rc 0
      expect_out "tracker: gates fix.1.$k=$v | assess.$k=$v"
    done
  done
  gates fix <<<$'gates:\n  fix:\n    assess:\n      '"$k: auto"
  expect_rc 0
  expect_out "tracker: gates none"
  for text in $'gates:\n  fix:\n    assess:\n      '"$k: { large: hard, medium: auto, small: soft }" \
    $'gates:\n  fix:\n    assess: { '"$k: { large: hard, medium: auto, small: soft } }"; do
    gates fix <<<"$text"
    expect_rc 0
    expect_out "tracker: gates fix.1.$k.small=soft fix.1.$k.large=hard | assess.$k.small=soft assess.$k.large=hard"
  done
done
expect_no_calls
ok

new_case "gates test reasons"
# contracts/config.md of test-gap-reasons: under fix's test only, after the
# size cells, in one order whatever the order read.
gates fix <<<'gates:
  fix:
    test:
      needs-approval: { small: soft }
      size: { large: hard }
      cant-run-here: hard'
expect_rc 0
expect_out "tracker: gates fix.3.large=hard fix.3.cant-run-here=hard fix.3.needs-approval.small=soft | test.size.large=hard test.cant-run-here=hard test.needs-approval.small=soft"
gates fix <<<'gates:
  fix:
    assess: { assumptions: hard }
    test: { needs-approval: "soft", cant-run-here: { large: hard, small: soft }, size: soft } # c
    code-review: { prose: soft }'
expect_rc 0
expect_out "tracker: gates fix.1.assumptions=hard fix.3=soft fix.3.cant-run-here.small=soft fix.3.cant-run-here.large=hard fix.3.needs-approval=soft fix.4.prose=soft | assess.assumptions=hard test.size=soft test.cant-run-here.small=soft test.cant-run-here.large=hard test.needs-approval=soft code-review.prose=soft"
# each key alone, in every accepted value, block and flow
for k in cant-run-here needs-approval; do
  for v in soft hard; do
    for text in $'gates:\n  fix:\n    test:\n      '"$k: $v" $'gates:\n  fix:\n    test: { '"$k: $v }"; do
      gates fix <<<"$text"
      expect_rc 0
      expect_out "tracker: gates fix.3.$k=$v | test.$k=$v"
    done
  done
  gates fix <<<$'gates:\n  fix:\n    test:\n      '"$k: auto"
  expect_rc 0
  expect_out "tracker: gates none"
  for text in $'gates:\n  fix:\n    test:\n      '"$k: { large: hard, medium: auto, small: soft }" \
    $'gates:\n  fix:\n    test: { '"$k: { large: hard, medium: auto, small: soft } }"; do
    gates fix <<<"$text"
    expect_rc 0
    expect_out "tracker: gates fix.3.$k.small=soft fix.3.$k.large=hard | test.$k.small=soft test.$k.large=hard"
  done
done
expect_no_calls
ok

# bad_gates <text> <want output>: `gates feat` refuses the text, exit 1.
bad_gates() {
  gates feat <<<"$1"
  expect_rc 1
  expect_out "$2"
}

# 18b. Each error row of contracts/config.md (specs/030-gate-reasons), its line
# number named and its hint word for word; a key is echoed only once it
# matched ^[a-z0-9][a-z0-9-]*$, a value only rendered from its parse.
new_case "gates errors"
G=$'gates:\n  feat:\n'
F=$'gates:\n  fix:\n'
P="${G}    plan:"$'\n'
CR="${G}    code-review:"$'\n'
FEAT_NAMES='specify, plan, design-review, tasks, implement, code-review'
FIX_NAMES='assess, fix, test, code-review'
CR_REASONS='size, bugs, spec, standards, security, performance, cuts, readability, prose, disagree, bug-skip, judgement'
# indentation not 0, 2, 4 or 6
bad_gates $'gates:\n   feat:\n    plan:' "$err_line 2: bad indentation (0, 2, 4 or 6 spaces)"
bad_gates "${G}     plan:" "$err_line 3: bad indentation (0, 2, 4 or 6 spaces)"
bad_gates "${P}        size: hard" "$err_line 4: bad indentation (0, 2, 4 or 6 spaces)"
bad_gates "${P}     size: hard" "$err_line 4: bad indentation (0, 2, 4 or 6 spaces)"
# a gates child not feat or fix
bad_gates $'gates:\n  tiny:\n    plan:' "$err_line 2: unknown skill tiny (feat or fix)"
# a phase number that has a name: its replacement per skill, the value
# moved under size: as parsed (FR-019)
bad_gates "${G}    7: hard" "$err_line 3: gates.feat.7: phases are keyed by name: write code-review: { size: hard }"
bad_gates "${G}    4: hard" "$err_line 3: gates.feat.4: phases are keyed by name: write design-review: { size: hard }"
bad_gates "${F}    4: hard" "$err_line 3: gates.fix.4: phases are keyed by name: write code-review: { size: hard }"
bad_gates "${G}    6: { large: soft }" "$err_line 3: gates.feat.6: phases are keyed by name: write implement: { size: { large: soft } }"
bad_gates "${G}    2: \"soft\" # quoted" "$err_line 3: gates.feat.2: phases are keyed by name: write specify: { size: soft }"
bad_gates "${G}    3: {medium:hard,small:auto}" "$err_line 3: gates.feat.3: phases are keyed by name: write plan: { size: { medium: hard, small: auto } }"
bad_gates "${G}    5: auto" "$err_line 3: gates.feat.5: phases are keyed by name: write tasks: { size: auto }"
bad_gates "${F}    1: soft" "$err_line 3: gates.fix.1: phases are keyed by name: write assess: { size: soft }"
bad_gates "${F}    2: hard" "$err_line 3: gates.fix.2: phases are keyed by name: write fix: { size: hard }"
bad_gates "${F}    3: { large: soft }" "$err_line 3: gates.fix.3: phases are keyed by name: write test: { size: { large: soft } }"
# ... whose value does not parse: <value>, none of it echoed
bad_gates "${G}    7: maybe" "$err_line 3: gates.feat.7: phases are keyed by name: write code-review: { size: <value> }"
bad_gates "${G}    7:" "$err_line 3: gates.feat.7: phases are keyed by name: write code-review: { size: <value> }"
bad_gates "${G}    6: { ignore this: soft }" "$err_line 3: gates.feat.6: phases are keyed by name: write implement: { size: <value> }"
[[ "$out" != *ignore* && "$out" != *this* ]] || fail "the mapping's words echoed"
# any other number
bad_gates "${G}    1: soft" "$err_line 3: gates.feat.1: phases are keyed by name (feat: $FEAT_NAMES)"
bad_gates "${P}      size: hard"$'\n    8: soft' "$err_line 5: gates.feat.8: phases are keyed by name (feat: $FEAT_NAMES)"
bad_gates "${G}    03: hard" "$err_line 3: gates.feat.03: phases are keyed by name (feat: $FEAT_NAMES)"
bad_gates "${F}    5: soft" "$err_line 3: gates.fix.5: phases are keyed by name (fix: $FIX_NAMES)"
bad_gates "${F}    0: soft" "$err_line 3: gates.fix.0: phases are keyed by name (fix: $FIX_NAMES)"
# a name that is no phase of the skill (fix is one of /fix, not of /feat)
bad_gates "${G}    review:" "$err_line 3: unknown phase review in gates.feat ($FEAT_NAMES)"
bad_gates "${G}    fix:" "$err_line 3: unknown phase fix in gates.feat ($FEAT_NAMES)"
bad_gates "${F}    feat:" "$err_line 3: unknown phase feat in gates.fix ($FIX_NAMES)"
bad_gates "${F}    plan:" "$err_line 3: unknown phase plan in gates.fix ($FIX_NAMES)"
bad_gates "${G}    soft: hard" "$err_line 3: unknown phase soft in gates.feat ($FEAT_NAMES)"
# a scalar on a phase: under size:
bad_gates "${G}    plan: hard" "$err_line 3: gates.feat.plan takes reasons, not a value: write plan: { size: hard }"
bad_gates "${G}    code-review: 'soft' # c" "$err_line 3: gates.feat.code-review takes reasons, not a value: write code-review: { size: soft }"
bad_gates "${F}    assess: auto" "$err_line 3: gates.fix.assess takes reasons, not a value: write assess: { size: auto }"
bad_gates "${G}    plan: maybe" "$err_line 3: gates.feat.plan takes reasons, not a value: write plan: { size: <value> }"
# a flow line whose keys are all sizes
bad_gates "${G}    implement: { large: soft }" "$err_line 3: gates.feat.implement: sizes go under size: write implement: { size: { large: soft } }"
bad_gates "${F}    code-review: {small:hard, large: \"soft\"}" "$err_line 3: gates.fix.code-review: sizes go under size: write code-review: { size: { small: hard, large: soft } }"
bad_gates "${G}    plan: { small: maybe }" "$err_line 3: gates.feat.plan: sizes go under size: write plan: { size: <value> }"
# a finding reason on a phase but code-review (design-review included)
bad_gates "${P}      bugs: soft" "$err_line 4: bugs is a code-review reason: gates.feat.plan takes size only"
bad_gates "${G}    design-review: { prose: soft }" "$err_line 3: prose is a code-review reason: gates.feat.design-review takes size only"
bad_gates "${G}    implement:"$'\n      criterion: hard' "$err_line 4: criterion is a code-review reason: gates.feat.implement takes size, design-note only"
bad_gates "${F}    test:"$'\n      bug-skip: soft' "$err_line 4: bug-skip is a code-review reason: gates.fix.test takes size, cant-run-here, needs-approval only"
bad_gates "${F}    fix: { bugs: soft }" "$err_line 3: bugs is a code-review reason: gates.fix.fix takes size only"
# criterion under fix, or any other key
bad_gates "${F}    code-review:"$'\n      criterion: soft' "$err_line 4: unknown reason criterion in gates.fix.code-review ($CR_REASONS)"
# design-note anywhere but gates.feat.implement, and implement's other keys
for p in specify plan design-review tasks code-review; do
  bad_gates "${G}    $p:"$'\n      design-note: hard' "$err_line 4: design-note is a gates.feat.implement reason: gates.feat.$p does not take it"
done
for p in assess fix test code-review; do
  bad_gates "${F}    $p: { design-note: { large: hard } }" "$err_line 3: design-note is a gates.feat.implement reason: gates.fix.$p does not take it"
done
bad_gates "${G}    implement:"$'\n      bugs: hard' "$err_line 4: bugs is a code-review reason: gates.feat.implement takes size, design-note only"
bad_gates "${G}    implement: { style: soft }" "$err_line 3: unknown reason style in gates.feat.implement (size, design-note)"
bad_gates "${G}    implement:"$'\n      design-note: maybe' "$err_line 4: gates.feat.implement.design-note must be soft, hard, auto or { <size>: <value>, ... } on one line"
bad_gates "${G}    implement: { design-note: { huge: hard } }" "$err_line 3: unknown size huge in gates.feat.implement.design-note (small, medium or large)"
bad_gates "${G}    implement: { design-note: soft, design-note: hard }" "$err_line 3: duplicate gates.feat.implement.design-note"
# the assessment's reasons anywhere but gates.fix.assess, and assess's other keys
A_REASONS='size, remediations, behaviour-change, question, assumptions'
for k in remediations behaviour-change question assumptions; do
  for p in specify plan design-review tasks implement code-review; do
    bad_gates "${G}    $p:"$'\n      '"$k: hard" "$err_line 4: $k is a gates.fix.assess reason: gates.feat.$p does not take it"
  done
  for p in fix test code-review; do
    bad_gates "${F}    $p: { $k: { large: hard } }" "$err_line 3: $k is a gates.fix.assess reason: gates.fix.$p does not take it"
  done
  bad_gates "${F}    assess:"$'\n      '"$k: maybe" "$err_line 4: gates.fix.assess.$k must be soft, hard, auto or { <size>: <value>, ... } on one line"
  bad_gates "${F}    assess: { $k: { huge: hard } }" "$err_line 3: unknown size huge in gates.fix.assess.$k (small, medium or large)"
  bad_gates "${F}    assess: { $k: soft, $k: hard }" "$err_line 3: duplicate gates.fix.assess.$k"
done
bad_gates "${F}    assess: { prose: soft }" "$err_line 3: prose is a code-review reason: gates.fix.assess takes $A_REASONS only"
bad_gates "${F}    assess: { criterion: soft }" "$err_line 3: unknown reason criterion in gates.fix.assess ($A_REASONS)"
bad_gates "${F}    assess: { style: soft }" "$err_line 3: unknown reason style in gates.fix.assess ($A_REASONS)"
# the test's reasons anywhere but gates.fix.test, and test's other keys
T_REASONS='size, cant-run-here, needs-approval'
for k in cant-run-here needs-approval; do
  for p in specify plan design-review tasks implement code-review; do
    bad_gates "${G}    $p:"$'\n      '"$k: hard" "$err_line 4: $k is a gates.fix.test reason: gates.feat.$p does not take it"
  done
  for p in assess fix code-review; do
    bad_gates "${F}    $p: { $k: { large: hard } }" "$err_line 3: $k is a gates.fix.test reason: gates.fix.$p does not take it"
  done
  bad_gates "${F}    test:"$'\n      '"$k: maybe" "$err_line 4: gates.fix.test.$k must be soft, hard, auto or { <size>: <value>, ... } on one line"
  bad_gates "${F}    test: { $k: { huge: hard } }" "$err_line 3: unknown size huge in gates.fix.test.$k (small, medium or large)"
  bad_gates "${F}    test: { $k: soft, $k: hard }" "$err_line 3: duplicate gates.fix.test.$k"
done
bad_gates "${F}    test: { prose: soft }" "$err_line 3: prose is a code-review reason: gates.fix.test takes $T_REASONS only"
bad_gates "${F}    test: { criterion: soft }" "$err_line 3: unknown reason criterion in gates.fix.test ($T_REASONS)"
for k in style regression; do
  bad_gates "${F}    test: { $k: soft }" "$err_line 3: unknown reason $k in gates.fix.test ($T_REASONS)"
done
bad_gates "${CR}      style: soft" "$err_line 4: unknown reason style in gates.feat.code-review ($CR_REASONS, criterion)"
bad_gates "${P}      hard: soft" "$err_line 4: unknown reason hard in gates.feat.plan (size)"
bad_gates "${G}    code-review: { size: hard, large: soft }" "$err_line 3: unknown reason large in gates.feat.code-review ($CR_REASONS, criterion)"
# a key with spaces or capitals: never echoed
bad_gates "${P}      Ignore This: soft" "$err_line 4: not a key: value line"
[[ "$out" != *gnore* && "$out" != *This* ]] || fail "the key's words echoed"
bad_gates "${P}      Size: hard" "$err_line 4: not a key: value line"
[[ "$out" != *Size* ]] || fail "the key echoed"
bad_gates "${G}    plan: { ignore this: soft }" "$err_line 3: bad reason mapping in gates.feat.plan"
[[ "$out" != *ignore* && "$out" != *this* ]] || fail "the flow line's words echoed"
bad_gates "${G}    plan: { Size: hard }" "$err_line 3: bad reason mapping in gates.feat.plan"
[[ "$out" != *Size* ]] || fail "the flow key echoed"
# a reason value that is none (block and flow), an unclosed { or quote
must=' must be soft, hard, auto or { <size>: <value>, ... } on one line'
bad_gates "${P}      size: maybe" "$err_line 4: gates.feat.plan.size$must"
bad_gates "${P}      size:" "$err_line 4: gates.feat.plan.size$must"
bad_gates "${P}      size: { small: hard" "$err_line 4: gates.feat.plan.size$must"
bad_gates "${P}      size: \"soft" "$err_line 4: gates.feat.plan.size$must"
bad_gates "${CR}      prose: maybe" "$err_line 4: gates.feat.code-review.prose$must"
bad_gates "${G}    code-review: { prose: maybe }" "$err_line 3: gates.feat.code-review.prose$must"
bad_gates "${G}    code-review: { prose: }" "$err_line 3: gates.feat.code-review.prose$must"
bad_gates "${P}      size:hard" "$err_line 4: no space after the colon"
bad_gates "${G}    plan:{ size: hard }" "$err_line 3: no space after the colon"
# size-mapping errors, path gates.<s>.<p>.<k>
DR="${G}    design-review:"$'\n'
bad_gates "${DR}      size: {}" "$err_line 4: empty size mapping in gates.feat.design-review.size"
bad_gates "${DR}      size: { }" "$err_line 4: empty size mapping in gates.feat.design-review.size"
for m in '{ small hard }' '{ Small: hard }' '{ s1: hard }' '{ : hard }' \
  '{ small: hard, }' '{ small: hard } x' '{ small: hard }}'; do
  bad_gates "${DR}      size: $m" "$err_line 4: bad size mapping in gates.feat.design-review.size"
done
bad_gates "${CR}      bugs: { ignore this: soft }" "$err_line 4: bad size mapping in gates.feat.code-review.bugs"
[[ "$out" != *ignore* && "$out" != *this* ]] || fail "the mapping's words echoed"
bad_gates "${DR}      size: { huge: hard }" "$err_line 4: unknown size huge in gates.feat.design-review.size (small, medium or large)"
bad_gates "${G}    code-review: { bugs: { huge: hard } }" "$err_line 3: unknown size huge in gates.feat.code-review.bugs (small, medium or large)"
bad_gates "${DR}      size: { small: maybe }" "$err_line 4: gates.feat.design-review.size.small must be soft, hard or auto"
bad_gates "${CR}      prose: { small: }" "$err_line 4: gates.feat.code-review.prose.small must be soft, hard or auto"
bad_gates "${DR}      size: { small: hard, large: soft, small: soft }" "$err_line 4: duplicate gates.feat.design-review.size.small"
# a malformed or empty flow line
for m in '{ size: hard' '{ size hard }' '{ size: hard, }' '{ size: hard } x' '{ size: hard }}' \
  '{ : hard }' '{ size: hard,, prose: soft }' '{ size: { large: soft }'; do
  bad_gates "${G}    code-review: $m" "$err_line 3: bad reason mapping in gates.feat.code-review"
done
bad_gates "${G}    code-review: {}" "$err_line 3: empty reason mapping in gates.feat.code-review"
bad_gates "${G}    code-review: {  } # none" "$err_line 3: empty reason mapping in gates.feat.code-review"
# a reason twice (block, flow), a phase twice
bad_gates "${P}      size: hard"$'\n      size: soft' "$err_line 5: duplicate gates.feat.plan.size"
bad_gates "${G}    code-review: { prose: soft, size: hard, prose: hard }" "$err_line 3: duplicate gates.feat.code-review.prose"
bad_gates "${P}      size: hard"$'\n    plan:' "$err_line 5: duplicate gates.feat.plan"
bad_gates "${G}    plan: { size: hard }"$'\n    plan:' "$err_line 4: duplicate gates.feat.plan"
# an indent-6 line after a flow line
bad_gates "${G}    plan: { size: hard }"$'\n      size: soft' "$err_line 4: gates.feat.plan has its reasons on one line already"
# an indent-6 line not under a phase
bad_gates "${G}      size: hard" "$err_line 3: size outside a gates phase"
bad_gates $'gates:\n      size: hard' "$err_line 2: size outside a gates phase"
bad_gates "${P}      size: hard"$'\n  fix:\n      size: hard' "$err_line 6: size outside a gates phase"
bad_gates "${CONFIG}      brief: x" "$err_line 8: brief outside a gates phase"
bad_gates "${P}humanize: on"$'\n      size: hard' "$err_line 5: size outside a gates phase"
# the same skill or gates twice
bad_gates "${P}      size: hard"$'\n  feat:' "$err_line 5: duplicate gates.feat"
bad_gates "${P}      size: hard"$'\ngates:' "$err_line 5: duplicate gates"
# a skill key with no gates above it
bad_gates $'feat:\n  plan:' "$err_line 1: feat outside gates"
bad_gates "${CONFIG}  fix:" "$err_line 8: fix outside gates"
# a phase key with no skill above it
bad_gates $'gates:\n  3: hard' "$err_line 2: 3 outside gates.feat or gates.fix"
bad_gates "${CONFIG}  3: hard" "$err_line 8: 3 outside gates.feat or gates.fix"
bad_gates $'gates:\n    3: hard' "$err_line 2: 3 outside gates.feat or gates.fix"
bad_gates $'gates:\n  plan:' "$err_line 2: unknown skill plan (feat or fix)"
# a tracker key under gates
bad_gates $'gates:\n  provider: github' "$err_line 2: provider outside tracker"
bad_gates "${G}    brief: Brief" "$err_line 3: unknown phase brief in gates.feat ($FEAT_NAMES)"
bad_gates $'gates:\n    brief: Brief' "$err_line 2: brief outside statuses"
# gates or a skill key with a value
bad_gates $'gates: soft' "$err_line 1: gates takes no value"
bad_gates $'gates:\n  feat: soft' "$err_line 2: gates.feat takes no value"
# any other key
bad_gates $'gates:\nowner: alice' "$err_line 2: unknown key"
bad_gates $'gates:\ncode-review:' "$err_line 2: unknown key"
# the other skill's section is parsed too
bad_gates "${F}    4: { large: soft }" "$err_line 3: gates.fix.4: phases are keyed by name: write code-review: { size: { large: soft } }"
gates fix <<<"${G}    7: hard"
expect_rc 1
expect_out "$err_line 3: gates.feat.7: phases are keyed by name: write code-review: { size: hard }"
gates fix <<<"${G}    9: soft"
expect_rc 1
expect_out "$err_line 3: gates.feat.9: phases are keyed by name (feat: $FEAT_NAMES)"
expect_no_calls
# check refuses a bad gates section beside tracker before any gh call
bad_config "${CONFIG}${G}    7: hard"$'\n' "$err_line 10: gates.feat.7: phases are keyed by name: write code-review: { size: hard }"
bad_config "${CONFIG}${F}    code-review:"$'\n      criterion: soft\n' "$err_line 11: unknown reason criterion in gates.fix.code-review ($CR_REASONS)"
bad_config "${CONFIG}${G}    plan: hard"$'\n' "$err_line 10: gates.feat.plan takes reasons, not a value: write plan: { size: hard }"
ok

new_case "gates usage"
for args in "" "bad" "feat fix" "Feat"; do
  # shellcheck disable=SC2086 # word splitting is the point: each case's arguments
  gates $args <<<'gates:'
  expect_rc 2
  expect_out "tracker: error: usage: tracker.sh check | read-issue <ref> | create-issue <brief-file | assessment-file> <owner/repo> | set-status <brief|building|review> <ref> | gates <feat|fix> | tdd | secret-scan | tool-rewrites | move"
done
expect_no_calls
ok

# 18d. No tracker key: every board subcommand is off, with no gh call, for a
# gates-only file and for a file with neither key.
new_case "gates only, tracker off"
printf '# a brief\n' >"$repo/brief.md"
for cfg in "$(cat "$fixtures/gates.yml")"$'\n' $'# nothing here\n\n' ''; do
  write_config "$cfg"
  for args in "check" "read-issue #11" "create-issue brief.md alice/app" \
    "set-status building #11"; do
    current="gates only, tracker off: $args"
    # shellcheck disable=SC2086 # word splitting is the point: each case's arguments
    tracker $args
    expect_rc 0
    expect_out "tracker: off (no tracker: in .logistics.yml)"
  done
done
current="gates only, tracker off"
expect_no_calls
ok

# 18e. Tracker plus gates: check as today, the gates section ignored.
new_case "tracker plus gates"
write_config "$CONFIG$(cat "$fixtures/gates.yml")"$'\n'
printf 'alice/app\n' >"$case_dir/repo"
printf 'repo, project\n' >"$case_dir/scopes"
fixture board.json TrackerBoard
tracker check
expect_rc 0
expect_out "tracker: ok users/alice/projects/2 (Brief, In progress, In review)"
expect_ops "TrackerBoard"
ok

# 18f. A top-level humanize: (specs/023-humanize-prose, contracts/setting.md) is
# skipped: check and gates give the same line as without it, whatever its
# value and however often it repeats; nested, it is still refused.
new_case "humanize key"
HUM=$'humanize: on\n'
HUM2=$'humanize: off\n# twice\nhumanize: on\n'
HUM3=$'humanize: "weird # x"\n'
write_config "$HUM$CONFIG$HUM2$(cat "$fixtures/gates.yml")"$'\n'"$HUM3"
printf 'alice/app\n' >"$case_dir/repo"
printf 'repo, project\n' >"$case_dir/scopes"
fixture board.json TrackerBoard
tracker check
expect_rc 0
expect_out "tracker: ok users/alice/projects/2 (Brief, In progress, In review)"
expect_ops "TrackerBoard"
write_config "$HUM"
tracker check
expect_rc 0
expect_out "tracker: off (no tracker: in .logistics.yml)"
gates feat <<<"$HUM$(cat "$fixtures/gates.yml")
$HUM2$HUM3"
expect_rc 0
expect_out "$FX_FEAT"
gates fix <<<"$HUM3$(cat "$fixtures/gates.yml")"
expect_rc 0
expect_out "$FX_FIX"
gates feat <<<"$HUM"
expect_rc 0
expect_out "tracker: gates none"
# nested: under gates, under tracker, under a gates skill, under a phase
bad_gates $'gates:\n  humanize: on' "$err_line 2: unknown skill humanize (feat or fix)"
bad_gates "${CONFIG}  humanize: on" "$err_line 8: unknown key"
bad_gates $'gates:\n  feat:\n    humanize: on' "$err_line 3: unknown phase humanize in gates.feat (specify, plan, design-review, tasks, implement, code-review)"
bad_gates $'gates:\n  feat:\n    plan:\n      humanize: on' "$err_line 4: unknown reason humanize in gates.feat.plan (size)"
# a line indented under a top-level humanize: is not the section above's
bad_gates $'gates:\n  feat:\nhumanize: on\n    3: hard' "$err_line 4: 3 outside gates.feat or gates.fix"
bad_gates $'gates:\n  feat:\n    plan:\nhumanize: on\n      size: hard' "$err_line 5: size outside a gates phase"
bad_gates $'gates:\nhumanize: on\n  feat:' "$err_line 3: feat outside gates"
bad_gates $'tracker:\n  provider: github\nhumanize: on\n  project: https://github.com/users/alice/projects/2' "$err_line 4: project outside tracker"
ok

# tdd <args> < <text>: runs `tracker.sh tdd` on stdin (no endpoint, the stub
# gh first on PATH so a call would show); sets $out, $rc.
tdd() {
  rc=0
  out="$(cd "$repo" && PATH="$here/bin:$PATH" TRACKER_CASE="$case_dir" \
    bash "$script" tdd "$@" 2>"$case_dir/stderr")" || rc=$?
  [ ! -s "$case_dir/stderr" ] || fail "stderr not empty: $(head -n 3 "$case_dir/stderr")"
}

# 18g. The tdd: section (specs/028-tdd-opt-in, contracts/setup.md): its shape in
# parse_config, its meaning in `tracker.sh tdd`; no gh call, no repo file read.
new_case "tdd off"
write_config $'tdd:\n  enabled: on\n  command: make test\n'
for text in '' "$CONFIG" "$(cat "$fixtures/gates.yml")" $'humanize: on'; do
  tdd <<<"$text"
  expect_rc 0
  expect_out "tracker: tdd off"
done
for v in off OFF Off '"off"' "'Off'" 'off # comment'; do
  tdd <<<$'tdd:\n  enabled: '"$v"$'\n  command: make test'
  expect_rc 0
  expect_out "tracker: tdd off"
  tdd <<<$'tdd:\n  enabled: '"$v"
  expect_rc 0
  expect_out "tracker: tdd off"
done
expect_no_calls
ok

new_case "tdd on"
tdd <<<$'tdd:\n  enabled: on\n  command: mise run test-fast'
expect_rc 0
expect_out "tracker: tdd on mise run test-fast"
tdd <<<$'tdd:\n  command: "pytest -x -q"   # quoted\n  enabled: ON'
expect_rc 0
expect_out "tracker: tdd on pytest -x -q"
tdd <<<$'tdd:\n  enabled: "On"\n  command: npm test # the fast suite'
expect_rc 0
expect_out "tracker: tdd on npm test"
tdd <<<$'tdd:\n  enabled: on\n  command: CI=1 mise run test-fast'
expect_rc 0
expect_out "tracker: tdd on CI=1 mise run test-fast"
# beside the other sections, in any order
tdd <<<"${CONFIG}tdd:
  enabled: on
  command: make check
$(cat "$fixtures/gates.yml")
humanize: on"
expect_rc 0
expect_out "tracker: tdd on make check"
# gates still reads its own section beside a tdd: block
gates feat <<<"tdd:
  enabled: on
  command: make check
$(cat "$fixtures/gates.yml")"
expect_rc 0
expect_out "$FX_FEAT"
expect_no_calls
ok

new_case "tdd errors"
missing='tracker: error: .logistics.yml: tdd.enabled is on and tdd.command is missing'
needs='tracker: error: .logistics.yml: tdd needs enabled: on or off'
for text in $'tdd:\n  enabled: on' $'tdd:\n  enabled: on\n  command:' $'tdd:\n  enabled: on\n  command: ""' \
  $'tdd:\n  enabled: on\n  command: # nothing'; do
  tdd <<<"$text"
  expect_rc 1
  expect_out "$missing"
done
for text in $'tdd:' $'tdd:\n  command: make test' $'tdd:\n  enabled:\n  command: make test' \
  $'tdd:\n  enabled: yes\n  command: make test' $'tdd:\n  enabled: true' $'tdd:\n  enabled: onn'; do
  tdd <<<"$text"
  expect_rc 1
  expect_out "$needs"
done
# the shape: parse_config's line errors
tdd <<<'tdd: on'
expect_rc 1
expect_out "$err_line 1: tdd takes no value"
tdd <<<$'tdd:\n  runner: x'
expect_rc 1
expect_out "$err_line 2: unknown key"
tdd <<<$'enabled: on'
expect_rc 1
expect_out "$err_line 1: unknown key"
tdd <<<$'gates:\n  enabled: on'
expect_rc 1
expect_out "$err_line 2: enabled outside tdd"
tdd <<<$'gates:\n  command: x'
expect_rc 1
expect_out "$err_line 2: command outside tdd"
tdd <<<"${CONFIG}  command: x"
expect_rc 1
expect_out "$err_line 8: command outside tdd"
tdd <<<$'tdd:\n  enabled: on\n  command: a\n  command: b'
expect_rc 1
expect_out "$err_line 4: duplicate tdd.command"
tdd <<<$'tdd:\n  enabled: on\ntdd:'
expect_rc 1
expect_out "$err_line 3: duplicate tdd"
tdd <<<$'tdd:\n    enabled: on'
expect_rc 1
expect_out "$err_line 2: unknown key"
expect_no_calls
ok

new_case "tdd usage"
tdd extra <<<''
expect_rc 2
expect_out "tracker: error: usage: tracker.sh check | read-issue <ref> | create-issue <brief-file | assessment-file> <owner/repo> | set-status <brief|building|review> <ref> | gates <feat|fix> | tdd | secret-scan | tool-rewrites | move"
expect_no_calls
ok

# rewrites <args> < <text>: runs `tracker.sh tool-rewrites` on stdin, the stub
# gh first on PATH so a call would show; sets $out, $rc.
rewrites() {
  rc=0
  out="$(cd "$repo" && PATH="$here/bin:$PATH" TRACKER_CASE="$case_dir" \
    bash "$script" tool-rewrites "$@" 2>"$case_dir/stderr")" || rc=$?
  [ ! -s "$case_dir/stderr" ] || fail "stderr not empty: $(head -n 3 "$case_dir/stderr")"
}
# review_value <text after "tool-rewrites:">: the section with that value
review_value() { rewrites <<<$'review:\n  tool-rewrites:'"$1"; }

# 18i. The review: section (specs/033-tool-rewrites, contracts/setting.md): no gh
# call, no repo file read.
new_case "tool rewrites accepted"
write_config $'review:\n  tool-rewrites: [from-the-repo]\n'
for text in '' "$CONFIG" "$(cat "$fixtures/gates.yml")" $'review:' $'review:  # nothing' $'humanize: on'; do
  rewrites <<<"$text"
  expect_rc 0
  expect_out "tracker: tool-rewrites default"
done
for v in ' []' ' [ ]' ' []  # none' ' [ ]# none'; do
  review_value "$v"
  expect_rc 0
  expect_out "tracker: tool-rewrites []"
done
for v in ' [go.work.sum, poetry.lock]' ' [ go.work.sum ,poetry.lock ]' \
  ' ["go.work.sum", '\''poetry.lock'\'']' ' [go.work.sum, "poetry.lock"]   # comments are fine' \
  '    [go.work.sum,poetry.lock]#c'; do
  review_value "$v"
  expect_rc 0
  expect_out "tracker: tool-rewrites [go.work.sum, poetry.lock]"
done
# a space or a `#` inside a name, and a non-ASCII name, are a path's own
review_value ' [sub/a b.lock, a#b, "#c", été.lock]'
expect_rc 0
expect_out "tracker: tool-rewrites [sub/a b.lock, a#b, #c, été.lock]"
# beside the other sections, in any order
rewrites <<<"${CONFIG}review:
  tool-rewrites: [a.lock]
$(cat "$fixtures/gates.yml")
tdd:
  enabled: off
humanize: on"
expect_rc 0
expect_out "tracker: tool-rewrites [a.lock]"
section=$'review:\n  tool-rewrites: [a.lock]\n'
gates feat <<<"$section$(cat "$fixtures/gates.yml")"
expect_rc 0
expect_out "$FX_FEAT"
tdd <<<"$section"
expect_rc 0
expect_out "tracker: tdd off"
write_config "$section"
tracker check
expect_rc 0
expect_out "tracker: off (no tracker: in .logistics.yml)"
expect_no_calls
ok

new_case "tool rewrites refused"
list='review.tool-rewrites must be a one-line list of files, such as [go.work.sum], or [] for none'
for v in '' ' go.work.sum' ' # none' ' [a' ' ["a]' ' [a] x' ' [a], [b]' ' [a, ]' ' [, a]' ' [a,, b]' \
  ' [""]' ' [#a]' ' [a #b]' ' ["a" b]' ' [a[0]]'; do
  review_value "$v"
  expect_rc 1
  expect_out "$err_line 2: $list"
done
# refused <item as written> <path as printed> <why>
refused() {
  review_value " [ok.lock, $1]"
  expect_rc 1
  expect_out "$err_line 2: review.tool-rewrites: $2 $3"
}
top_hint="write it from the repo's top level"
exact="list each file by its exact path"
bad="holds a character a listed path can't have"
refused /etc/x /etc/x "is absolute: $top_hint"
refused ../x ../x "holds \"..\": $top_hint"
refused a..b a..b "holds \"..\": $top_hint"
refused 'a/*' 'a/*' "is a glob: $exact"
refused 'a?' 'a?' "is a glob: $exact"
refused '"a[b]"' 'a[b]' "is a glob: $exact"
refused 'dir/' 'dir/' "is a directory: $exact"
refused '"a,b"' 'a,b' "$bad"
refused '"a'\''b"' "a'b" "$bad"
refused 'a"b' 'a"b' "$bad"
refused 'a\b' 'a\b' "$bad"
# shellcheck disable=SC2016 # literal characters
refused 'a$b' 'a$b' "$bad"
# shellcheck disable=SC2016 # literal characters
refused 'a`b' 'a`b' "$bad"
refused 'a{b' 'a{b' "$bad"
refused 'a}' 'a}' "$bad"
refused '"a]"' 'a]' "$bad"
refused $'a\x01b' 'a?b' "$bad"
refused $'a\xe2\x80\xaeb' 'a?b' "$bad"
refused $'a\xe2\x80\x8bb' 'a?b' "$bad"
refused $'a\xef\xbb\xbfb' 'a?b' "$bad"
refused $'a\xe2\x81\xa0b' 'a?b' "$bad"
refused $'a\xd8\x9cb' 'a?b' "$bad"
# a tag character (U+E0041), matched as a range
refused $'a\xf3\xa0\x81\x81b' 'a?b' "$bad"
# a C1 control character, refused whatever the locale prints for it
review_value $' [a\xc2\x9bb]'
expect_rc 1
[[ "$out" == *"$bad" ]] || fail "C1 control not refused"
# several rules broken: the first of the table wins
refused '"/a/../*/"' '/a/../*/' "is absolute: $top_hint"
# the shape of the section
rewrites <<<'review: x'
expect_rc 1
expect_out "$err_line 1: review takes no value"
rewrites <<<$'review:\n  other: x'
expect_rc 1
expect_out "$err_line 2: unknown key other in review (it takes tool-rewrites)"
rewrites <<<$'review:\n    tool-rewrites: []'
expect_rc 1
expect_out "$err_line 2: unknown key tool-rewrites in review (it takes tool-rewrites)"
rewrites <<<$'review:\n  tool-rewrites: []\n      size: hard'
expect_rc 1
expect_out "$err_line 3: unknown key size in review (it takes tool-rewrites)"
for text in $'tool-rewrites: []' $'gates:\n  tool-rewrites: []' $'tdd:\n  tool-rewrites: []'; do
  rewrites <<<"$text"
  expect_rc 1
  [[ "$out" == "$err_line "*": tool-rewrites outside review" ]] || fail "not refused outside review: $text"
done
review_value '[a]'
expect_rc 1
expect_out "$err_line 2: no space after the colon"
# a block list is refused at the key's own line
rewrites <<<$'review:\n  tool-rewrites:\n    - go.work.sum'
expect_rc 1
expect_out "$err_line 2: $list"
rewrites <<<$'review:\n  tool-rewrites: []\n  tool-rewrites: []'
expect_rc 1
expect_out "$err_line 3: duplicate review.tool-rewrites"
rewrites <<<$'review:\nreview:'
expect_rc 1
expect_out "$err_line 2: duplicate review"
# every parser of the file refuses a wrong value
wrong=$'review:\n  tool-rewrites: [/x]'
gates feat <<<"$wrong"
expect_rc 1
expect_out "$err_line 2: review.tool-rewrites: /x is absolute: $top_hint"
tdd <<<"$wrong"
expect_rc 1
expect_out "$err_line 2: review.tool-rewrites: /x is absolute: $top_hint"
write_config "$wrong"
tracker check
expect_rc 1
expect_out "$err_line 2: review.tool-rewrites: /x is absolute: $top_hint"
expect_no_calls
ok

new_case "tool rewrites usage"
rewrites extra <<<''
expect_rc 2
expect_out "tracker: error: usage: tracker.sh check | read-issue <ref> | create-issue <brief-file | assessment-file> <owner/repo> | set-status <brief|building|review> <ref> | gates <feat|fix> | tdd | secret-scan | tool-rewrites | move"
expect_no_calls
ok

# 18h. A well-formed tdd: block, even a half-written one, no longer fails
# check: its meaning is read only by `tracker.sh tdd`.
new_case "tracker plus tdd"
printf 'alice/app\n' >"$case_dir/repo"
printf 'repo, project\n' >"$case_dir/scopes"
fixture board.json TrackerBoard
for block in $'tdd:\n  enabled: on\n  command: make test\n' $'tdd:\n  command: make test\n'; do
  write_config "$CONFIG$block"
  tracker check
  expect_rc 0
  expect_out "tracker: ok users/alice/projects/2 (Brief, In progress, In review)"
done
write_config $'tdd:\n  enabled: on\n'
tracker check
expect_rc 0
expect_out "tracker: off (no tracker: in .logistics.yml)"
ok

# 18i. The secret-scan: section (contracts/config.md): `tracker.sh secret-scan`
# on stdin prints its patterns in one canonical line; no gh call.
# paths <args> < <text>: runs it; sets $out, $rc.
paths() {
  rc=0
  out="$(cd "$repo" && PATH="$here/bin:$PATH" TRACKER_CASE="$case_dir" \
    bash "$script" secret-scan "$@" 2>"$case_dir/stderr")" || rc=$?
  [ ! -s "$case_dir/stderr" ] || fail "stderr not empty: $(head -n 3 "$case_dir/stderr")"
}
PATHS=$'secret-scan:\n  test-paths: '

new_case "secret-scan none"
write_config "${PATHS}[\"e2e/\"]"$'\n'
for text in '' "$CONFIG" "$(cat "$fixtures/gates.yml")" 'humanize: on' 'secret-scan:' 'secret-scan: # later'; do
  paths <<<"$text"
  expect_rc 0
  expect_out "tracker: secret-scan none"
done
expect_no_calls
ok

new_case "secret-scan test-paths"
for v in '["e2e/", "*.stories.ts", "**/mocks/**"]' "['e2e/','*.stories.ts' , '**/mocks/**']   # ours" \
  '[ e2e/, *.stories.ts ,**/mocks/** ]' '[e2e/, "*.stories.ts", '"'**/mocks/**'"']# x'; do
  paths <<<"$PATHS$v"
  expect_rc 0
  expect_out "tracker: secret-scan test-paths e2e/ *.stories.ts **/mocks/**"
done
paths <<<"${PATHS}[\"src/[ab]?.ts\"]"
expect_rc 0
expect_out "tracker: secret-scan test-paths src/[ab]?.ts"
# beside the other sections, in any order; each still reads its own
all="${PATHS}[e2e/]
$CONFIG$(cat "$fixtures/gates.yml")
tdd:
  enabled: on
  command: make check
humanize: on"
paths <<<"$all"
expect_rc 0
expect_out "tracker: secret-scan test-paths e2e/"
gates feat <<<"$all"
expect_rc 0
expect_out "$FX_FEAT"
tdd <<<"$all"
expect_rc 0
expect_out "tracker: tdd on make check"
expect_no_calls
ok

new_case "secret-scan errors"
# bad_paths <text> <line and message>
bad_paths() {
  paths <<<"$1"
  expect_rc 1
  expect_out "$err_line $2"
}
must='secret-scan.test-paths must be a one-line list of paths: ["e2e/", "*.stories.ts"]'
char="secret-scan.test-paths: an entry can't be / or hold a space, quote, comma, brace, \$, \\ or backtick (write ? or * for it)"
for v in '' 'e2e/' '"e2e/"' '[]' '[ ]' '[""]' '["e2e/", ]' '[, e2e/]' '[e2e/,, x/]' '["e2e/]' "['e2e/\"]" \
  '[e2e/' '["e2e/"' '["e2e/"] x' '["e2e/" "x/"]' '["e2e/"x]' '{ a: b }' '# none'; do
  bad_paths "$PATHS$v" "2: $must"
done
bad_paths "$PATHS"$'\n    - e2e/' "2: $must"
# shellcheck disable=SC2016 # the characters themselves, nothing to expand
for v in '/' '"/"' '"my dir/"' 'my dir/' '"a,hidden"' "\"it's\"" 'a"b' '"{hidden,b}/"' '$HOME/' '"a\b"' '"a`b`"' \
  $'"caf\xc3\xa9/"' $'"a\x01b"'; do
  bad_paths "${PATHS}[ok/, $v]" "2: $char"
done
bad_paths $'secret-scan:\n  test-paths:["e2e/"]' "2: no space after the colon"
for k in 'paths: [e2e/]' 'enabled: on' 'feat:' 'allow: x' '  brief: x'; do
  bad_paths $'secret-scan:\n  '"$k" "2: unknown key in secret-scan (test-paths)"
done
bad_paths 'secret-scan: on' "1: secret-scan takes no value"
bad_paths "${PATHS}[a/]"$'\n  test-paths: [b/]' "3: duplicate secret-scan.test-paths"
bad_paths "${PATHS}[a/]"$'\nsecret-scan:' "3: duplicate secret-scan"
bad_paths 'test-paths: [a/]' "1: test-paths outside secret-scan"
bad_paths $'gates:\n  test-paths: [a/]' "2: test-paths outside secret-scan"
bad_paths "${CONFIG}  test-paths: [a/]" "8: test-paths outside secret-scan"
bad_paths $'secret-scan:\nhumanize: on\n  test-paths: [a/]' "3: test-paths outside secret-scan"
expect_no_calls
# every subcommand that reads the file refuses a bad section
bad_config "$CONFIG${PATHS}[]"$'\n' "$err_line 9: $must"
bad_gates "${PATHS}[/]" "$err_line 2: $char"
tdd <<<"${PATHS}[/]"
expect_rc 1
expect_out "$err_line 2: $char"
ok

new_case "secret-scan usage"
paths extra <<<''
expect_rc 2
[[ "$out" == 'tracker: error: usage: tracker.sh check '*' | secret-scan | tool-rewrites | move' ]] || fail "not the usage line"
ok

# move_key <args> < <text>: runs `tracker.sh move` on stdin, the stub gh first
# on PATH so a call would show; sets $out, $rc.
move_key() {
  rc=0
  out="$(cd "$repo" && PATH="$here/bin:$PATH" TRACKER_CASE="$case_dir" \
    bash "$script" move "$@" 2>"$case_dir/stderr")" || rc=$?
  [ ! -s "$case_dir/stderr" ] || fail "stderr not empty: $(head -n 3 "$case_dir/stderr")"
}

# 18j. The top-level move: key (bug 164): no gh call, no repo file read.
new_case "move accepted"
write_config $'move: ship\n'
for text in '' "$CONFIG" "$(cat "$fixtures/gates.yml")" 'humanize: on' 'move: auto' "move: 'auto'  # the default"; do
  move_key <<<"$text"
  expect_rc 0
  expect_out "tracker: move auto"
done
for text in 'move: ship' 'move: "ship"' 'move:   ship   # at the end' "${CONFIG}move: ship" \
  $'move: ship\nreview:\n  tool-rewrites: []\ntdd:\n  enabled: off'; do
  move_key <<<"$text"
  expect_rc 0
  expect_out "tracker: move ship"
done
# the other readers of the file take it too
gates feat <<<$'move: ship\ngates:\n  feat:\n    plan:\n      size: hard'
expect_rc 0
expect_out "tracker: gates feat.3=hard | plan.size=hard"
expect_no_calls
ok

new_case "move refused"
move_must='move must be auto (a run follows main) or ship (main comes in at the ship)'
for v in '' ' never' ' Ship' ' on' ' [ship]' '  # none' ' ship now'; do
  move_key <<<"move:$v"
  expect_rc 1
  expect_out "$err_line 1: $move_must"
done
move_key <<<'move:ship'
expect_rc 1
expect_out "$err_line 1: no space after the colon"
move_key <<<$'move: auto\nmove: ship'
expect_rc 1
expect_out "$err_line 2: duplicate move"
# in the wrong place, and a line indented under it
for text in $'gates:\n  move: ship' $'tdd:\n  move: ship' $'tracker:\n  statuses:\n    move: ship'; do
  move_key <<<"$text"
  expect_rc 1
  [[ "$out" == "$err_line "*": move is a top-level key: write it with no indentation" ]] || fail "not refused: $text"
done
for text in $'review:\n  move: ship' $'secret-scan:\n  move: ship' $'gates:\n  feat:\n    move: ship' \
  $'gates:\n  feat:\n    plan:\n      move: ship' $'move: ship\n  enabled: on'; do
  move_key <<<"$text"
  expect_rc 1
  [[ "$out" == "$err_line "* ]] || fail "not refused: $text"
done
# every parser of the file refuses a wrong value
bad_config "${CONFIG}move: never"$'\n' "$err_line 8: $move_must"
bad_gates 'move: never' "$err_line 1: $move_must"
expect_no_calls
ok

new_case "move usage"
move_key extra <<<''
expect_rc 2
[[ "$out" == 'tracker: error: usage: tracker.sh check '*' | tool-rewrites | move' ]] || fail "not the usage line"
ok

# 19. Bash 3.2: tracker.sh uses none of the constructs bash 3.2 lacks (the
# list tests/step/run.sh greps step.sh for).
current="bash 3.2 constructs only"
if grep -nE -- 'declare -A|mapfile|readarray|,,\}|\^\^\}|declare -n|local -n|\[\[ -v|\[-[0-9]+\]|;;&|\|&' "$script"; then
  fail "tracker.sh uses a construct bash 3.2 lacks"
fi
ok

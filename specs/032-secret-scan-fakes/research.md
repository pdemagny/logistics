# Research: the secret scan lets obvious fakes ship

No open question was left in the technical context. These are the choices
the code forced.

## R1. Judge after the strict match, don't change it

**Decision**: `secret_line_rule` stays as it is; the scanner calls a second
function only on a line it matched.
**Rationale**: `tracker.sh`, `trail.sh` and `ship.sh`'s message and body
checks source the same functions and must stay strict (FR-024). A line
that matches nothing costs nothing more, and no new line can start to match.
**Alternatives**: a mode argument on `secret_line_rule`: every caller would
have to pass the right one, and forgetting it would be lenient.

## R2. Look at every match

**Decision**: walk all matches of each rule; for `key-literal`, search again
from just after the key and separator.
**Rationale**: today's function stops at the first rule, so a real value
next to a fake one would go through with it (FR-009). Restarting after the
key rather than after the value also judges a key nested in a value.
Finding nothing where the strict rule matched counts as a stop.

The URL pattern ends at the first `@`, and a URL parser reads the password
up to the last one. A match followed by another `@` in the same authority
therefore stops: only the start of its password was judged. The pattern
itself doesn't change (R1).

## R3. Split words with one `sed`

**Decision**: one `sed -nE` per judged value marks humps, digits and
punctuation, then takes the fake words out.
**Rationale**: checked with a throwaway prototype: all nine rows of the
spec's table, the name pairs and the URL cases come out as specified. It
is short, runs with BSD `sed`, and the value goes in on stdin, so it never
shows in a process list.
**Alternatives**: a character loop in Bash 3.2 (longer, slow on a long
value); `awk` (used by none of these scripts).

A capital run is split before its last capital (`APIToken` is `api`,
`token`), the usual reading of a camel-case hump. `OAuthToken` then reads
`o`, `auth`, `token`, so `oauth-token` stops: the stricter side, and
`changed` covers it.

## R4. One scan before the commits

**Decision**: `prepare` stages everything the notes list, scans the index
against the merge base once, writes the listing, then commits.
**Rationale**: scanning commit by commit stops at the first commit with a
hit, but the gate must show all of them (FR-019). The state file usually
goes in the first commit, so its listing has to be known before. Against
the merge base rather than `HEAD`, a retry that finds commits already made
rebuilds the whole listing.
**Alternatives**: collect during the commits, then fix up the state file's
commit: an extra commit and autosquash on every ship with a fake value.

## R5. Replace the listing, don't append

**Decision**: a `state.sh let-through` subcommand drops the earlier entry
and writes the new one.
**Rationale**: a ship retried after a fixture was rewritten would leave
stale or doubled lines (FR-017). `state.sh` is the state file's only
writer besides `ship.sh`'s path rewrites, so the replacement belongs there.
**Alternatives**: `state.sh log` with a check for duplicates: a hit whose
line moved is listed twice.

## R6. Listing lines are not scanned

**Decision**: `ship.sh` ignores scan entries on its own listing lines, in
the state file only, and the items of the PR body's section. A line is one
of them only when its last field is a rule name of the scanner and its file
is a path of the index, `HEAD` or the merge base.
**Rationale**: a path can match a vendor prefix, and the list must never
stop the ship. Such a line holds a path, a number and a rule name; the
path is in the pushed tree anyway. The form alone would accept any text
where the path goes, a key and its value included, and so be an allow-list
marker in that file. A rebase needs the check too, on the body it fetches:
it holds the section an earlier ship published.
**Alternatives**: teach the scanner the form: it would be a marker anyone
could write in any file (FR-025). Hide such paths: the user couldn't check
them.

## R7. All hits on the one `!` line

**Decision**: join the hits with `; ` on `Command for the user:`.
**Rationale**: the report format, the shipper's prompt and the parser stay
as they are, and one hit reads as today. The skill lists them one per line
at the gate.
**Alternatives**: a new list field in the shipper's report: a format
change in five places for the same content.

## R8. The state file carries the setting to `ship.sh`

**Decision**: `ship.sh` reads `- Test paths:` from the state file it is
already given; in a rebase it reads the base branch itself.
**Rationale**: no flag, no spawn key, no shipper change, and nothing for an
agent to forget. A lost setting would only make the scan stricter. In a
rebase, `prepare` has just fetched the base, which is "at the time of the
rebase" (FR-015).
**Alternatives**: a setup step for `rebase` in `preflight.sh`: it reaches
no remote today, and the coordinator would have to carry the value across
a batch of PRs. It would find a bad value before the move instead of after
it; both are before any push.

## R9. Its own boundary for the ship fixes

**Decision**: tokens `8-fixes` and `5-fixes`, `Current phase` staying at
ship.
**Rationale**: reusing `7-fixes` and `4-fixes` would count the review's
retry, respawn the review's findings, and on resume start a second code
review. The report, the spawn row and most of `dec_fixes` are shared, and
so is the way the start of the fixes is found (`fixes_start`): counting
from the ship gate alone would miss a second `changed`, given at the `8
ship fixes` gate, and a resume would ship without those fixes.

## R10. Restricted characters in `test-paths`

**Decision**: refuse spaces, quotes, commas, braces, `$`, `\` and
backticks, with a hint to write `?` or `*`.
**Rationale**: the patterns travel on one line, joined with spaces, through
a state file and shell commands, from a repository the user may not have
written. Braces are not a `case` pattern: `{a,b}` would silently match
nothing.

## R11. The whole file is parsed

**Decision**: `/tiny` and a rebase stop on any error in the base's
`.logistics.yml`, not only one under `secret-scan:`.
**Rationale**: the parser reads the file as a whole, and `/feat`, `/fix`
and board tracking already stop the same way. A reader for one section
would be a second parser (FR-013).

## R12. The branch's history is scanned too

**Decision**: before the push, ship and fix mode scan each commit of the
branch against its parent, besides the end state. A stop there is a plain
`ship blocked`, with no `changed`.
**Rationale**: the other scans compare end states. Once an implementer has
rewritten a file, they are clean, but a commit made before the ship still
holds the value and is pushed with it. A new commit can't fix that, so the
message asks for the history to be rewritten.
**Cost**: one scan per commit of the branch, a `git diff` each.
**Alternatives**: scan the history only: a value added by one commit and
still there would be named by commit, and `changed` could not be offered.
In a rebase too: the PR's commits are on GitHub already, so a stop there
would protect nothing and block a PR that rebases today.

## R13. The PR body's list is capped, a rebase has none

**Decision**: 50 items in the PR body, then the count of the rest; the
state file keeps the whole list. A rebase lists nothing.
**Rationale**: GitHub refuses a body over 65,536 characters, a block that
no answer at the gate could fix, and a recorded fixture can hold hundreds
of fake values. A rebase itself adds only check fixes and one Log line: a
new fake value there is very rare, and listing it took a second range scan,
a handoff field and a new note form.
**Alternatives**: a cap on the state file as well: nowhere would the list
be complete.

## R14. No value in an answer

**Decision**: the gate asks for `<file>:<line>`, and the coordinator writes
`<value>` for a stopped value the user types all the same.
**Rationale**: `step.sh` logs the words as they are in the state file, which
is committed and pushed. A bare value with no key name matches no rule, so
the next scan would not catch it.
**Alternatives**: `step.sh` scanning the words: it would miss exactly those
bare values.

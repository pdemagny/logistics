# Contract: `secret-scan.sh`

The rules live here and nowhere else (FR-001). `SECRET_VENDOR`,
`SECRET_KEY`, `SECRET_QUOTED`, `SECRET_BARE`, `secret_line_rule` and
`secret_rule` don't change: `tracker.sh`, `trail.sh` and `ship.sh`'s
message and body checks keep calling them, strict as today (FR-024).

## Command line

```text
secret-scan.sh [--test-paths '<patterns>'] staged [<commit>]
secret-scan.sh [--test-paths '<patterns>'] worktree <path>...
secret-scan.sh [--test-paths '<patterns>'] range <from> <to>
```

- `--test-paths`: the project's patterns, separated by single spaces (the
  canonical form `tracker.sh secret-scan` prints, [config.md](config.md)).
  Read with `set -f`, never evaluated. Given empty: a usage error.
- `staged <commit>`: the lines the index adds over `<commit>` instead of
  `HEAD` (new; `ship.sh prepare` uses it).

## Output

One line per matched line, in diff order, never a value:

```text
<file>:<line>: <rule>                  a stop, as today
<file>:<line>: <rule> (let through)    let through
```

- A stopped line prints one entry: the first rule that stops it, in
  today's order (vendor list, then `key-literal`). Its let-through matches
  are not listed.
- A let-through line prints one entry per distinct rule on it
  (`url-credentials`, then `key-literal`).
- The suffix is read from the end of the line, so a file name can't fake it.

Exit 0: no stop (let-through lines may be printed). 1: at least one stop.
2: could not run. All stops are printed, not only the first (FR-019).

## Judging a line

`scan_report` calls `secret_line_rule` first; a line it doesn't match costs
nothing more. On a match, `secret_line_class <line> <0|1 test file>` sets
`SECRET_CLASS` (`stop` or `pass`) and `SECRET_RULES`:

1. Any vendor pattern but `url-credentials` matches: stop (FR-002).
2. Every `url-credentials` match on the line, left to right, each search
   starting after the previous match: its password is the text between the
   first `:` after `://` and the closing `@`; it passes only when,
   lowercased, it equals a word of the closed list of FR-003, and no other
   `@` follows the closing one before the next `/`, `?`, `#`, whitespace,
   `"`, `'` or end of line. The pattern ends at the first `@`, a URL parser
   at the last: with another one, the text judged is only the start of the
   password, and the match stops.
3. Every `SECRET_QUOTED` match, then every `SECRET_BARE` match whose value
   holds a digit (today's condition). Each search starts again right after
   the previous match's key and separator, so a key inside a value is
   judged too. A value (quotes off) passes on the name rule, or, in a test
   file, on the fake-word rule.
4. All matches pass, and at least one was found: `pass`. Anything else,
   including no match found here, is `stop` (fails closed).

The bare pattern is anchored to the end of the line, so the text before
its match is taken by removing it as a suffix; the others are removed at
their first literal occurrence.

## Words

`secret_split <text>` (one `sed -nE`, the text on stdin, never in an
argument) sets two values:

- `SECRET_MARK`: lowercased, every character but letters and digits
  written `-`, and `|` put at each camel-case hump (lower then upper; or
  the last capital of a run, before a lower) and between a letter and a
  digit. A byte outside printable ASCII counts as a letter.
- `SECRET_REST`: the same with each word made only of fake words taken
  out, then the `|` dropped (taking a word out doesn't split the rest).

**Name rule (FR-004)**, any file: the value holds no digit, has at least
one word, and each of its words is a word of the name. The name is the key
plus the letters, digits, `_` and `-` just before it (`keyAccessToken`,
`"access-token"`); a `.` ends it. A value of punctuation only stops.

**Fake-word rule (FR-005 to FR-008)**, test files: `SECRET_MARK` holds a
word made only of fake words (the closed list of FR-006), and
`SECRET_REST` has no letter next to a digit and no run of 7 digits.

| Value | Name rule | Fake-word rule |
|---|---|---|
| `example-0123`, `test-access-token`, `Password123!`, `testpassword`, `test_qZkPmWxRtYbNcVd` | – | pass |
| `test_9fK2mQ7xLp4R`, `Protest99`, `Summer2024!`, `abcd1234efgh`, `test-1234567`, `abcTest123` | – | stop |
| `unknownSecret` for `UnknownSecret`; `access-token` for `keyAccessToken`; `api-token` for `APIToken` | pass | – |
| `accessTokens` for `access_token`; `unknownSecret1` for `UnknownSecret`; eight `*` | stop | – |

**URL passwords (FR-003)**, every file; each stop is a case of
`tests/secret-scan`, built by concatenation:

| Password in the URL | Result |
|---|---|
| each word of the closed list, in any case | pass |
| `password1`, `testpass` | stop |
| `secret@Xk9mQ7xLp4R` (a raw `@`: the match ends after `secret`) | stop |

## Test files

`secret_test_path <path>` returns 0 for a test file; matching is
case-sensitive (`nocasematch` off) and uses `case`, `extglob` off.

- Default folders, as folder patterns: `testdata/`, `test/`, `tests/`,
  `__tests__/`, `fixtures/`.
- Default names, against the file name only, never a folder's:
  `*_test.*`, `test_*.py`, `*.test.*`, `*.spec.*`.
- Then each project pattern `<p>` (FR-011), against the whole path:
  - `<p>` ending in `/`: `<p>*` or `*/<p>*`;
  - any other: `<p>`;
  - `<p>` starting `**/`: the same test again without that prefix.

| Pattern | Matches | Doesn't |
|---|---|---|
| `e2e/` | `e2e/a.ts`, `web/e2e/a.ts` | `e2e.ts`, `my-e2e/a.ts` |
| `*.stories.ts` | `src/x/Button.stories.ts` | `src/x/stories.ts` |
| `**/mocks/**` | `mocks/x.ts`, `src/mocks/x.ts` | `mocks.ts` |

The path is the new file's, as the diff names it.

## Names

Every new function and variable starts `secret_`, `SECRET_` or `scan_`:
`trail.sh`, `tracker.sh` and `ship.sh` source the file and have their own
`trim`, `nocase`, `clean` and `scan`. No line of the file may match its own
rules (the self test).

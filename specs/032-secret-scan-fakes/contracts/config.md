# Contract: the `secret-scan:` setting

## `.logistics.yml`

```yaml
secret-scan:
  test-paths: ["e2e/", "*.stories.ts", "**/mocks/**"]
```

- `secret-scan:` is a top-level section, any order, takes no value of its
  own. Its only key is `test-paths`. A section with no key is as good as
  none.
- `test-paths` is a one-line list: `[`, one or more entries separated by
  commas, `]`, then nothing or a `# comment`. An entry is `"…"`, `'…'` or
  plain; a plain one ends at a comma or `]`.
- An entry is printable ASCII with no space and none of
  `` " ' ` \ , $ { } ``, not empty and not `/` alone.

## `tracker.sh`

`parse_config` reads the section with the others, so every subcommand that
reads the file refuses a bad one (`check`, `gates`, `tdd`, …). New
subcommand, config on stdin, no gh, no repo:

```text
tracker.sh secret-scan
```

| Config | Output | Exit |
|---|---|---|
| none, empty, no section, no key | `tracker: secret-scan none` | 0 |
| the example above | `tracker: secret-scan test-paths e2e/ *.stories.ts **/mocks/**` | 0 |
| another key in the section | `tracker: error: .logistics.yml line <n>: unknown key in secret-scan (test-paths)` | 1 |
| not a one-line list, an empty list or entry, an unclosed quote | `tracker: error: .logistics.yml line <n>: secret-scan.test-paths must be a one-line list of paths: ["e2e/", "*.stories.ts"]` | 1 |
| a refused character or a lone `/` | `tracker: error: .logistics.yml line <n>: secret-scan.test-paths: an entry can't be / or hold a space, quote, comma, brace, $, \ or backtick (write ? or * for it)` | 1 |
| the key or the section twice | `… duplicate secret-scan[.test-paths]` | 1 |
| `test-paths` outside the section | `… test-paths outside secret-scan` | 1 |

A refused entry is never echoed. The patterns are printed joined with one
space: that string is the canonical form every later step carries.

## `preflight.sh`

`step_secret_scan`, after `step_tdd`, for the kinds `brief`, `issue` and
`symptom`: `CFG_TEXT` (the file on `origin/<default>`) through `tracker.sh
secret-scan`. `none` prints nothing; else `test paths: <patterns>`, in
`tdd`'s output slot, after it. A refused section already stops in
`step_gates` (`stop: origin/<default>:.logistics.yml line <n>: …`); this
step stops the same way on its own error. `resume` and `rebase` print no
such line and still reach no remote.

## State file

`state.sh init … 'Test paths=<patterns>'` writes `- Test paths:
<patterns>` after `- TDD:` (or where it would be). Not given: no line.
Empty or holding a control character: an error, as for `TDD`. `state.sh
set` refuses the field, so the run keeps it to its end (FR-013).

## Who reads it

| Reader | Source |
|---|---|
| `ship.sh`, ship and fix mode | the state file's header line; none: the defaults |
| `ship.sh`, rebase mode | `git show <base>:.logistics.yml` through `tracker.sh secret-scan`, `<base>` being the fetched `origin/<default>` (FR-015); the header line is ignored |
| `/tiny` | `git show origin/<default>:.logistics.yml`, piped to `tracker.sh secret-scan` in Frame, before its first write |

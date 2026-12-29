# Data model: the secret scan lets obvious fakes ship

No storage beyond text the scripts already carry.

## Match

| Field | Values |
|---|---|
| file | the new path, as the diff names it |
| line | its number in the new file |
| rule | a `SECRET_VENDOR` name or `key-literal` |
| value | judged in memory, never printed, logged or passed as an argument |

## Line outcome

| Matches on the line | Outcome | Listed as |
|---|---|---|
| none | nothing | – |
| any always-stop rule | stop | that rule |
| all others, at least one not fake | stop | the first rule with a match that isn't fake |
| all fake | let through | each distinct rule |

Always-stop rules: `private-key`, `github-token`, `aws-key-id`,
`slack-token`, `openai-key`, `bearer-token`, `jwt`.

## What makes a match fake

| Rule | Any file | Test file, besides |
|---|---|---|
| `url-credentials` | the whole password, up to the URL's last `@`, is a placeholder word | nothing more |
| `key-literal` | the value repeats words of its name, no digit | a fake word, and a rest that doesn't look random |

Closed lists, in `secret-scan.sh` only: the placeholder passwords (FR-003),
the fake words (FR-006), the default folders and names (FR-010).

## Setting

`secret-scan.test-paths`: one or more patterns, canonical form joined with
one space.

`.logistics.yml` on the base → `tracker.sh secret-scan` → `preflight.sh`
`test paths:` → `state.sh init` → the state file's `- Test paths:` →
`ship.sh` → `secret-scan.sh --test-paths`. A rebase and `/tiny` read the
first two steps and pass the result on themselves.

## Listing

| Place | Form | Numbers | Life |
|---|---|---|---|
| state file, ship and fix | `- [x] secret scan — let through:` with `    - let through: <file>:<line>: <rule>` | when committed | replaced at each scan before commits, so a retry lists a hit once |
| state file, ship gate | `    - blocked: <file>:<line>: <rule>` under the gate line | when blocked | kept, read by the ship fixes |
| PR body | the `### Let through by the secret scan` section, 50 items at most, then the count of the rest | as pushed | written once |

A rebase lists nothing. `/tiny` has the PR body only; past 50 it counts the
rest per file.

A line counts as the listing's own, and isn't scanned, only when its last
field is one of the scanner's rule names and its file is a path of the
branch or its merge base ([contracts/ship.md](contracts/ship.md)).

## Ship gate states

```text
ship blocked: secret scan on a file
  approved → ship
  changed  → ship fixes → /feat: ship | /fix: test → verified → ship
  back to N, stop
8 ship fixes (/feat only: checks fail after the retry, broken report, known red)
  approved → ship
  changed  → ship fixes again, with a retry of their own
  back to N, stop
ship blocked (anything else, a value only in the branch's history included)
  approved → ship
  back to N, stop
```

The ship fixes start at the latest `changed` of the first two gates; what
is owed and whether the retry is used are read after it.

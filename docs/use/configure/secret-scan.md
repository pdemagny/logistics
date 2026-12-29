---
title: The secret scan
weight: 47
---

# The secret scan

**For**: anyone whose ship stopped on a secret, or whose tests live in an unusual place. It answers what stops a ship, what is let through and where it is listed, and how to add your own test paths.

Before anything is committed or pushed, `/feat`, `/fix`, their `rebase` and
`/tiny` scan the lines they add for secrets. Each match is either a **stop**
(nothing is pushed until you decide) or an obvious fake that is **let
through** and listed for you to check. A line with several matches is let
through only when every one of them is a fake. The value itself is never
shown, only its file, line and rule.

## What always stops

In every file, tests included: private keys, GitHub, AWS, Slack and OpenAI
keys, bearer tokens and JWTs. No setting changes that.

## What is let through

| Match | Let through when | Where |
| --- | --- | --- |
| A URL with a password (`url-credentials`) | the whole password is `password`, `passwd`, `secret`, `example`, `changeme` or `placeholder`, in any case | any file |
| A key named password, passwd, token, secret or api key holding a literal value (`key-literal`) | the value has no digit and only repeats words of the name it is given to: `unknownSecret` for `UnknownSecret` | any file |
| The same | the value holds a fake word and the rest doesn't look random | test files |

The fake words are `example`, `test`, `fake`, `dummy`, `sample`,
`placeholder`, `changeme`, `password`, `secret` and `mock`, in any case and
as whole words. The rest looks random when, split at punctuation, a piece
mixes letters and digits or has more than 6 digits:

| Value in a test file | Result |
| --- | --- |
| `example-0123` | let through |
| `test-access-token` | let through |
| `Password123!` | let through |
| `testpassword` | let through |
| `test_qZkPmWxRtYbNcVd` | let through: letters alone are accepted, even random ones |
| `test_9fK2mQ7xLp4R` | stop: the rest looks random |
| `Protest99` | stop: `test` is not a whole word there |
| `Summer2024!` | stop: no fake word |
| `abcd1234efgh` | stop: no fake word |

**Where it is listed.** The PR body gets a `### Let through by the secret
scan` section, with 50 hits at most and the count of the rest; the state
file's Log lists them all. `/tiny` has no state file, so its PR body gives
the count of the rest per file. With no hit, nothing is added. A `rebase`
uses the same rules but lists nothing.

Commit messages, PR bodies and new issues stay strict: any match there
stops, fake or not.

## Test files

By default a test file is:

- anything under a folder named `testdata`, `test`, `tests`, `__tests__` or
  `fixtures`, at any depth;
- a file named `*_test.*`, `test_*.py`, `*.test.*` or `*.spec.*`.

If your tests live elsewhere, add the places to `.logistics.yml`, beside
`tracker:` and `gates:` or alone:

```yaml
secret-scan:
  test-paths: ["e2e/", "*.stories.ts", "**/mocks/**"]
```

They add to the defaults, never replace them. The list stays on one line.

| Pattern | Matches | Doesn't |
| --- | --- | --- |
| `e2e/` (ends in `/`): a folder of that name, at any depth | `e2e/a.ts`, `web/e2e/a.ts` | `e2e.ts`, `my-e2e/a.ts` |
| `*.stories.ts`: the whole path from the repo's root, `*` crossing `/` | `src/x/Button.stories.ts` | `src/x/stories.ts` |
| `**/mocks/**`: a leading `**/` also matches at the root | `mocks/x.ts`, `src/mocks/x.ts` | `mocks.ts` |

An entry can't be empty, be `/` alone, or hold a space, quote, comma, brace,
`$`, `\` or backtick: write `?` or `*` for that character.

Commit and push it: setup reads the list from `origin/<default>`, shows
`Secret-scan test paths (from origin/<default>:.logistics.yml): <patterns>`,
and the run keeps it to its end (an edit takes effect on the next run). A
`rebase` reads the list as it is on the default branch at that time.

Setup stops the run on a list it can't read, and `/tiny` stops before it
edits anything:

| `.logistics.yml` | Setup says |
| --- | --- |
| another key under `secret-scan:` | `unknown key in secret-scan (test-paths)` |
| not a one-line list, an empty list or entry | `secret-scan.test-paths must be a one-line list of paths: …` |
| a refused character or a lone `/` | `secret-scan.test-paths: an entry can't be / or hold a space, …` |

## What the setting can't do

`test-paths` only says which files are test files. Even `["*"]` lets through
no key of the list that always stops, and no value without a fake word
(unless it only repeats its name). There is no marker to put on a line, no
list of ignored values and no switch to turn the scan off.

## When a ship stops

In `/feat` and `/fix` the gate lists every hit at once, as
`<file>:<line>: <rule>`. Answer:

- `changed`, with what to do: "in `src/login.go:14`, use a value the scan
  accepts". A fresh agent rewrites those places and the lines that must
  follow (an assertion, a golden file), then the run ships again; `/fix`
  tests the fix again first. There is no second code review.
- `approved`, once you edited the files yourself.
- `stop`.

Name the hits by file and line, and **never type the value**: your answer is
logged in the state file, which is committed and pushed.

`changed` is for a hit in a file only. A value that an earlier commit of the
branch added and a later one removed would still be published, so it stops
the ship too, naming the commit: rewrite the branch's history, then answer
`approved`. If the value was real, revoke it.

# Feature Specification: The secret scan lets obvious fakes ship and lists them

**Feature Branch**: `secret-scan-fakes`

**Created**: 2026-12-29

**Status**: Draft

**Input**: Brief `specs/briefs/secret-scan-fakes.md` (issue #118): the secret scan stops ship only on values that could be real, lists the fake ones it lets through, and lets the user have a fixture rewritten at the gate.

## Overview

Over 145 `/feat` and `/fix` runs, 13 of the 19 ship blocks came from the secret scan, all on fake values or placeholders: a made-up password in a test fixture, a placeholder in a documentation URL, a constant whose value is its own name. A stop that is always wrong teaches the user to approve without reading. This feature splits every match in the files being shipped into a **stop** (as today) or **let through** (the ship goes on and the hit is listed, except in a rebase, which lists nothing). Commit messages, PR bodies, new issues and bug-trail redaction keep today's strict behaviour.

## Clarifications

### Session 2026-12-29

- Q: The brief lists every let-through hit, with no limit. Cap the list? → A: Yes: 50 in the PR body, then the count; the state file keeps them all (FR-016).
- Q: The brief lists what a rebase lets through under `### Rebases` and in the state file. Keep it? → A: No: a rebase scans and stops, and lists nothing (FR-018).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Placeholders no longer stop a ship, and are listed (Priority: P1)

A user ships a change whose files hold a documentation URL with a placeholder password, or a constant whose value repeats its own name. The ship goes on. The PR body and the state file name each hit as file, line and rule, so the user can check them at review.

**Why this priority**: half of the traced false stops are these two kinds, in any file, and the listing is what keeps letting them through honest.

**Independent Test**: ship a change holding only such hits in ordinary (non-test) files; the ship completes and each hit is listed, with no value anywhere in the output.

**Acceptance Scenarios**:

1. **Given** a file with a URL whose whole password is one of the placeholder words (any case), **When** the run ships, **Then** the ship goes on and the hit is listed with the rule `url-credentials`.
2. **Given** `UnknownSecret` set to `unknownSecret`, or `keyAccessToken` set to `access-token`, **When** the run ships, **Then** the ship goes on and each hit is listed with the rule `key-literal`.
3. **Given** a URL password that is not on the placeholder list, or a key whose literal value adds anything to the words of its name or holds a digit, in a non-test file, **When** the run ships, **Then** the ship stops as today.
4. **Given** a ship with no let-through hit, **When** it completes, **Then** nothing is added to the PR body or the state file.
5. **Given** a URL whose password is `secret@Xk9mQ7xLp4R` (a placeholder word, a raw `@`, then more), in any file, **When** the run ships, **Then** the ship stops.
6. **Given** a `/feat` or `/fix` ship with 60 let-through hits, **When** it completes, **Then** the PR body lists 50 of them and says 10 more are in the state file, which lists all 60.

---

### User Story 2 - Fake values in test files ship (Priority: P1)

A user's tests hold made-up credentials such as `test-access-token`. In a test file, a literal value holding a fake word, whose rest doesn't look random, goes through and is listed. The same value in any other file stops.

**Why this priority**: the other half of the traced false stops are in test files.

**Independent Test**: scan each value of the table below in a test file and in an ordinary file.

| Value in a test file | Result |
|---|---|
| `example-0123` | let through |
| `test-access-token` | let through |
| `Password123!` | let through |
| `testpassword` | let through |
| `test_qZkPmWxRtYbNcVd` | let through (accepted: letters only) |
| `test_9fK2mQ7xLp4R` | stop (the rest looks random) |
| `Protest99` | stop (`test` is not a whole word there) |
| `Summer2024!` | stop (no fake word) |
| `abcd1234efgh` | stop (no fake word) |

**Acceptance Scenarios**:

1. **Given** a test file under a default test path, **When** it holds a literal value marked "let through" above, **Then** the ship goes on and the hit is listed.
2. **Given** the same file, **When** it holds a value marked "stop" above, **Then** the ship stops.
3. **Given** `example-0123` in a file that is not a test file, **When** the run ships, **Then** the ship stops.
4. **Given** a test file with a URL password `testpass`, **When** the run ships, **Then** the ship stops.

---

### User Story 3 - A real-looking value still stops, and every blocking hit is shown (Priority: P1)

A user ships a change holding values that could be real. The ship stops and the gate lists every blocking hit at once, so the user fixes them in one pass.

**Why this priority**: letting fakes through must not let one real value through with them.

**Independent Test**: ship a change with two blocking hits in different files, plus a line holding one fake and one real-looking value; the gate names all of them.

**Acceptance Scenarios**:

1. **Given** a private key, a GitHub, AWS, Slack or OpenAI key, a bearer token or a JWT, in any file including a test file, **When** the run ships, **Then** the ship stops.
2. **Given** a line with one fake match and one match that is not fake, **When** the run ships, **Then** the line is a stop.
3. **Given** two blocking hits, **When** the ship blocks, **Then** the gate names both, each as file, line and rule, never the value.
4. **Given** a ship retried after a block, **When** it completes, **Then** each let-through hit is listed once.
5. **Given** a branch where one commit adds a real-looking value and a later one removes it, **When** the run ships, **Then** the ship stops with nothing pushed, and the message names the first commit and says the branch's history must be rewritten.

---

### User Story 4 - Have the fixture rewritten from the gate (Priority: P2)

When the scan blocks on a file, the user answers `changed` with instructions instead of editing by hand. A fresh fix-mode implementer applies them, and the run ships again.

**Why this priority**: the test-file rule is strict on purpose, so some fixtures still stop, and the hand edit is the original complaint.

**Independent Test**: at a `ship blocked` gate caused by a file hit, answer `changed` in a `/feat` and in a `/fix` run and check which agents are spawned, in which order.

**Acceptance Scenarios**:

1. **Given** a `/feat` run blocked by the scan on a file, **When** the user answers `changed`, **Then** a fresh fix-mode implementer applies the instructions, then the shipper runs again, with the project's checks and no second code review.
2. **Given** a `/fix` run blocked by the scan on a file, **When** the user answers `changed`, **Then** a fresh fix-mode implementer applies the instructions, then the fix is verified again (phase 3), then the shipper runs, with no second code review.
3. **Given** a `ship blocked` gate caused by anything else (a refused push, a `gh` error, a hit in a commit message or PR body, a value found only in the branch's history, a scan that could not run), **When** the user answers `changed`, **Then** it is refused as today.
4. **Given** a gate caused by a file hit, **When** it is shown, **Then** it asks the user to name the hits by file and line and not to type the value; **and when** the user types it all the same, **Then** the value is in neither the state file nor the implementer's inputs.
5. **Given** a stopped fixture value that a test's assertion or a golden file repeats, **When** the implementer rewrites it, **Then** it changes those lines too, so the checks still pass, and nothing else.
6. **Given** instructions that can only be met by hiding the value from the scan (splitting it, encoding it, renaming its key, moving it) without asking for that, **When** the implementer applies them, **Then** it reports them as not applied, with the reason.
7. **Given** a `/feat` rewrite whose checks fail twice, **When** the run stops, **Then** the user can answer `changed` with new instructions, `approved` to ship as it is, `back to N` or `stop`; after `changed`, a resumed run applies the new instructions before it ships.

---

### User Story 5 - A project adds its own test paths (Priority: P2)

A project whose tests live somewhere unusual lists those places under `secret-scan:` / `test-paths:` in `.logistics.yml`. They add to the defaults.

**Why this priority**: without it, an unusual layout keeps stopping with no way out.

**Independent Test**: set `test-paths: ["e2e/", "*.stories.ts", "**/mocks/**"]` on the base branch and check which files get the test-file rule.

**Acceptance Scenarios**:

1. **Given** that setting, **When** a run starts, **Then** setup shows it in one line.
2. **Given** that setting, **When** `example-0123` sits in `e2e/a.ts`, `web/e2e/a.ts`, `src/x/Button.stories.ts`, `mocks/x.ts` or `src/mocks/x.ts`, **Then** it is let through.
3. **Given** a listed path, **When** it holds a value matching an always-stop rule, or a literal value with no fake word that does not repeat its name, **Then** the ship stops.
4. **Given** an unknown key under `secret-scan:` or a bad value, **When** a run starts, **Then** setup stops with the line and a hint.

---

### User Story 6 - `/tiny` and `rebase` follow the same rules (Priority: P2)

The same fixture passes or stops the same way whether the change goes through `/feat`, `/fix`, their `rebase`, or `/tiny`.

**Why this priority**: a fixture that passes one workflow and stops another would be a new source of wrong stops.

**Independent Test**: run the same fixtures through `/tiny` and through a `rebase`.

**Acceptance Scenarios**:

1. **Given** a fixture `/feat` lets through, a `test-paths` one included, **When** `/tiny` ships it, **Then** `/tiny` lets it through and lists it in the PR body.
2. **Given** a bad `secret-scan:` value on the base branch, **When** `/tiny` starts, **Then** it stops before editing anything.
3. **Given** a `/feat rebase` or `/fix rebase` whose files hold a value that is let through with the base branch's `test-paths` at that time, **When** it pushes, **Then** the push goes on, and neither the PR body nor the state file gets a line about it.
4. **Given** a scan block during a rebase, **When** the gate or the message is shown, **Then** it behaves as today, without `changed`.

### Edge Cases

- A line matched by an always-stop rule and also by a lenient one (a vendor key assigned to a test-named key) is a stop.
- A line with several matches of the same rule (two literal values, two URLs) is let through only when each one is fake.
- A value made only of fake words joined together (`testpassword`) counts as a fake word; a fake word inside a longer unrelated word (`Protest99`) does not.
- A leftover piece that mixes letters and digits, or has more than 6 digits, stops the value even though it holds a fake word.
- A URL placeholder password is exactly one list word; a word with anything added to it (`password1`, or a raw `@` and more) stops, in every file.
- A project with no `.logistics.yml`, or none of the `secret-scan:` key, gets the lenient rules and the default test paths.
- A change to `.logistics.yml` on the run's own branch does not apply to that run: the setting comes from the base branch.
- A hit that is let through in the state file itself is listed like any other.
- The list of let-through hits never makes the scan of the state file or of the PR body stop the ship, nor a later rebase that finds it in the PR body. A line that only looks like the list, with a value where the path should be, is scanned like any other.
- Blocking hits that fall in different commits of one ship are all listed in the same gate.

## Requirements *(mandatory)*

### Functional Requirements

**Stop or let through**

- **FR-001**: Every match in the files being shipped MUST be classed as **stop** or **let through**, in `/feat`, `/fix`, their `rebase` and `/tiny`, with one set of rules kept in one place (the secret scan).
- **FR-002**: Private keys, GitHub, AWS, Slack and OpenAI keys, bearer tokens and JWTs MUST stop in every file.
- **FR-003**: A `url-credentials` match MUST be let through, in any file, only when the whole password, in any case, is one of `password`, `passwd`, `secret`, `example`, `changeme`, `placeholder`. The whole password runs to the last `@` before the host, so one that holds a raw `@` stops. The list is closed, and test files get nothing more for URL passwords.
- **FR-004**: A `key-literal` match MUST be let through, in any file, when the value only repeats words of the name it is assigned to and holds no digit.
- **FR-005**: In a test file, a `key-literal` match MUST also be let through when the value holds a fake word and the rest doesn't look random, as FR-006 to FR-008 define.
- **FR-006**: The fake words are a closed list, in any case: `example`, `test`, `fake`, `dummy`, `sample`, `placeholder`, `changeme`, `password`, `secret`, `mock`.
- **FR-007**: Only a whole word counts as a fake word. Words end at punctuation, at a digit and at a camel-case hump. A word made only of fake words joined together counts too.
- **FR-008**: The rest of the value is checked by taking the fake words out and splitting what is left at punctuation: no piece may mix letters and digits or have more than 6 digits. Letters alone are accepted, even random ones; there is no entropy or length test.
- **FR-009**: A line MUST go through only when every match on it, of every rule, is let through.

**Test files**

- **FR-010**: By default a test file is anything under a folder named `testdata`, `test`, `tests`, `__tests__` or `fixtures`, at any depth, or a file named `*_test.*`, `test_*.py`, `*.test.*` or `*.spec.*`.
- **FR-011**: A project MUST be able to add patterns under `secret-scan:` / `test-paths:` in `.logistics.yml`. They add to the defaults and never replace them. A pattern ending in `/` matches every file under a folder of that name, at any depth. Any other pattern is matched against the whole path from the repository's root, with `*` crossing `/`; a leading `**/` also matches at the root. Beyond those two additions, patterns follow shell `case` matching.
- **FR-012**: `test-paths` MUST only widen where the test-file rule applies: no value of it lets through an always-stop match, or a value with no fake word that FR-003 and FR-004 would not let through.
- **FR-013**: The setting MUST be read from the base branch by the same parser as the other settings, shown in one line at setup when set, and kept to the run's end. An unknown key under `secret-scan:` or a bad value MUST stop the run at setup, with its line and a hint.
- **FR-014**: `/tiny` MUST read the setting from the base branch, show the same line, and stop on a bad value before it edits anything.
- **FR-015**: `/feat rebase` and `/fix rebase` MUST read `test-paths` from the base branch at the time of the rebase.

**Listing and stopping**

- **FR-016**: Every let-through hit MUST be listed as file, line and rule, never the value: in the PR body and the state file for `/feat` and `/fix`, in the PR body for `/tiny`. The PR body lists at most 50 hits, then says how many more there are; the state file lists them all, and `/tiny`, which has none, gives the count of the rest per file. With no such hit, nothing is added.
- **FR-017**: The committed state file keeps the line numbers as found when the files were committed; the PR body has those of the pushed commits. A ship retried after a block lists each hit once.
- **FR-018**: A rebase MUST scan what it pushes with these rules and stop as today; it lists no let-through hit, in the PR body or the state file.
- **FR-019**: A scan stop MUST list every blocking hit among the files being shipped, not only the first, each as file, line and rule, never the value.
- **FR-029**: A `/feat` or `/fix` ship MUST also stop, with nothing pushed, on a real-looking value that a commit about to be pushed adds, even when a later commit removes it. The message names the commit, the file, the line and the rule, and says the branch's history must be rewritten.
- **FR-031**: The scan of the state file and of the PR body MUST skip the list's own lines, and only those: a line counts as one only when it holds a path of the branch or its merge base, a line number and one of the scan's rule names, and nothing else.

**The `changed` answer**

- **FR-020**: In `/feat` and `/fix`, the `ship blocked` gate MUST accept `changed` when the secret scan blocked on a file, and spawn a fresh fix-mode implementer that applies the user's instructions.
- **FR-021**: After that implementer, `/feat` MUST ship again (rerunning the project's checks) and `/fix` MUST verify the fix again (phase 3) then ship. Neither runs a second code review.
- **FR-022**: For any other ship block (FR-029's included), and for any block during a rebase, `changed` MUST be refused or not offered, as today.
- **FR-023**: No fixture may be rewritten without the user asking.
- **FR-030**: Every gate that takes `changed` for a scan hit MUST ask the user to name hits by file and line and never to type the value, since the answer is kept in the committed state file. A stopped value typed all the same MUST be replaced by `<value>` before the answer is logged or handed to an agent.
- **FR-032**: The implementer MUST apply the instructions to the listed places and to the lines that have to change with them for the checks to pass, and to nothing else. It MUST replace or remove the value itself: never split or encode it, rename its key or move it to get past the scan, unless the instructions ask for exactly that. An instruction it can't meet otherwise is reported as not applied, with the reason.

**Unchanged, and delivery**

- **FR-024**: Commit messages, PR bodies and new issues MUST keep today's strict rules, and bug-trail redaction MUST keep hiding every match, fake or not. No new detection rule is added.
- **FR-025**: There MUST be no inline allow-list marker, ignored-value list or switch that turns the scan off.
- **FR-026**: The setting and the rules MUST be documented in `docs/use/configure/`, with a line in its "I want to | See" table.
- **FR-027**: The scan, ship and boundary scripts MUST stay Bash 3.2 with no jq and no Python; `/tiny`'s instructions MUST stay within the length cap that lint enforces.
- **FR-028**: Offline tests MUST cover the rules (both sides of each), the ship listing and its cap, a rebase that lists nothing, a value left in the branch's history, a line that only looks like the list, the gate answer and a resume after it, and a valid, unknown-key and bad-value `test-paths`; their secret-looking samples are built by concatenation, so the feature's own files pass the scan.

### Key Entities

- **Match**: a place in a shipped file where a detection rule applies; it has a file, a line, a rule and a value that is never shown.
- **Stop / let through**: the two outcomes of a match. A stop blocks the ship; a let-through hit is listed, except in a rebase.
- **Always-stop rules**: private keys, GitHub, AWS, Slack and OpenAI keys, bearer tokens, JWTs.
- **Test file**: a file matching a default test path or a project's `test-paths` pattern.
- **Fake word**: a whole word from the closed list of FR-006.
- **Placeholder password**: a URL password equal to a word of the closed list of FR-003.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: All nine values of the test-file table give the listed result in a test file.
- **SC-002**: Of the 12 traced false stops' kinds (fake values in test files, placeholder URL passwords, values repeating a name), an example of each ships without a stop.
- **SC-003**: Every always-stop rule still stops in a default test path and in a listed one, and a line with one fake and one real-looking value stops.
- **SC-004**: No matched value appears in any output, PR body or state file the scan contributes to.
- **SC-005**: A ship with several blocking hits shows all of them in one stop.
- **SC-006**: A user whose ship is blocked on a file can get it shipped by answering the gate, with no hand edit.
- **SC-007**: The existing tests for commit messages, PR bodies, new issues and redaction pass unchanged, lint and the offline tests pass, and the changed scripts pass their own scan.

## Assumptions

- A project with no `secret-scan:` key gets the lenient rules and default test paths. This is a deliberate exception to epic #177's rule that an unset setting keeps today's behaviour (brief, Constraints).
- `test-paths` is written as a one-line list of quoted or plain strings, as in the brief's example; any other shape, or an empty entry, is a bad value.
- Default folder and file names are matched case-sensitively.
- "Repeats words of the name" compares whole words, ignoring case, split the same way as in FR-007; order does not matter.
- Taking a fake word out of a value (FR-008) does not by itself split the rest: only punctuation does, the stricter reading.
- A bad `secret-scan:` value found by a rebase stops it before anything is pushed, as at setup.
- A run started before this feature has no recorded setting and uses the default test paths.
- After `changed`, the usual gates of the phases that run again (the implementer's, `/fix`'s verification) apply unchanged, and `changed` can be answered again if the scan blocks again.
- No time budget is set for the scan: the new judging applies only to lines that already match a rule.

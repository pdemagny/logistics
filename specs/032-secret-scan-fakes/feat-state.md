# /feat state: the secret scan lets obvious fakes ship and lists them

- Branch: secret-scan-fakes Worktree: /home/pierre/Projects/logistics/.claude/worktrees/secret-scan-fakes
- Size: medium
- Agents: specifier ae9527b7cd1c5f11e, planner a3b4226addfdacb20, tasker a1b32772e3bdc5f24 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional Commits, type(scope): short message, one logical change per commit, concise; feat and fix subjects become CHANGELOG entries, so write them for users, ! marks a breaking change. Never co-author commits (no Co-Authored-By or attribution trailer: the user is the only author). Stage only files of this task. Closes #118 goes in the PR body, never in a commit message. zsh: quote variables; rm, cp and mv are interactive aliases, use command rm -f, command cp -f, command mv -f; never pkill -f. Git: call /usr/bin/git directly, one plain command per call, no heredocs, pipes or globs. Checks: mise run lint and mise run test:apm before committing, plus the mise run test:* tasks of the scripts touched. Scripts under .apm/skills/feat/scripts are Bash 3.2, no jq, no Python, shellcheck clean, with tests under tests/. Never hand-edit sizes.tsv, text between sizes-start and sizes-end, CHANGELOG.md or the release versions; mise run diagrams regenerates and commits docs/diagrams with docs/img. step.sh parses agent reports: change agent, step.sh, tests/step and skills together. Keep /feat-only words out of harness.md, rebase.md and move.md. Docs live in README.md and docs/, rules in .claude/CLAUDE.md and docs/develop/contributing/writing-docs.md. Repo is public: never name private projects.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #118
- Gates: none

## Brief

- Size: medium — ~40 to 45 tasks expected: the scan's rules, the ship script, a config key, one gate answer, `/tiny`, docs, and tests for each
- Short name: secret-scan-fakes
- Kind: feat
- Issue: #118

## Why
`/feat` and `/fix` runs stop at the very end, at ship, because the secret
scan matches values that are plainly not secrets: a made-up password in a
test fixture, a placeholder in a documentation URL, a constant whose value
is its own name. The user then edits the file by hand and ships again.
Over 145 runs (2026-11-23 to 2026-12-26), 13 of the 19 ship blocks were
this scan, all 13 on fake values or placeholders. A stop that is always
wrong teaches the user to approve without reading.

## Today
- `secret-scan.sh` applies the same rules to every file. It doesn't know
  what a test file or a fake value is. `ship.sh` blocks on any match and
  shows only the first (`scan()`).
- `secret_line_rule` reports the first rule a line matches, so a second
  value on the same line is never looked at.
- The `ship blocked` gate takes `approved`, `back to N` and `stop`. It
  refuses `changed` (`answer_valid` in `step.sh`), so no agent can be asked
  to rewrite the fixture.
- The rules are shared. `tracker.sh create-issue` refuses a brief that
  matches, `trail.sh redact` hides matches in the bug trail, `/tiny` runs
  the scan before its commit, and `ship.sh` checks commit messages and the
  PR body.
- Of the 12 hits that could be traced, 6 were in test files. The other 6
  were placeholder passwords in URLs (docs, specs, the state file) and
  constants whose value is a name.

## Behaviour
- Every match in the files being shipped is either a **stop**, as today, or
  **let through**: the ship goes on and the hit is listed. This holds for
  `/feat`, `/fix` (their `rebase` included) and `/tiny`.
- **Always a stop, in every file:** private keys, GitHub, AWS, Slack and
  OpenAI keys, bearer tokens and JWTs.
- **Password in a URL (`url-credentials`), any file:** let through when the
  whole password, in any case, is one of `password`, `passwd`, `secret`,
  `example`, `changeme`, `placeholder`. The list is closed. Test files get
  nothing more here: a URL password such as `testpass` stops there too.
- **Key with a literal value (`key-literal`), any file:** let through when
  the value only repeats words of the name it is assigned to, with no
  digit. `UnknownSecret` set to `unknownSecret` and `keyAccessToken` set to
  `access-token` go through.
- **`key-literal` in a test file:** also let through when the value holds a
  fake word and the rest doesn't look random.
  - The fake words, a closed list, in any case: `example`, `test`, `fake`,
    `dummy`, `sample`, `placeholder`, `changeme`, `password`, `secret`,
    `mock`.
  - Only a whole word counts: words end at punctuation, at a digit and at a
    camel-case hump. A word made only of fake words joined together
    (`testpassword`) counts too; `Protest99` does not.
  - To check the rest, take the fake words out and split what is left at
    punctuation: no piece may mix letters and digits, or have more than 6
    digits. Letters alone are accepted, even random ones: long random
    tokens nearly always hold a digit, so there is no entropy test.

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

- **A line goes through only when every match on it is fake.** One value
  that isn't makes the line a stop.
- **Test files by default:** anything under a folder named `testdata`,
  `test`, `tests`, `__tests__` or `fixtures`, at any depth, and files named
  `*_test.*`, `test_*.py`, `*.test.*` or `*.spec.*`.
- **A project adds its own** in `.logistics.yml`:

  ```yaml
  secret-scan:
    test-paths: ["e2e/", "*.stories.ts", "**/mocks/**"]
  ```

  They are added to the defaults and never replace them. A pattern ending
  in `/` matches every file under a folder of that name, at any depth. Any
  other pattern is matched against the whole path from the repository's
  root, `*` crossing `/`; a leading `**/` also matches at the root.
- **Setup shows the setting** in one line when it is set. An unknown key or
  a bad value stops the run at setup, with its line and a hint. `/tiny`,
  which has no setup phase, reads it from the base branch through
  `tracker.sh`, shows the same line, and stops on a bad value before it
  edits anything.
- **Every hit let through is listed** as file, line and rule, never the
  value: in the PR body and the state file for `/feat` and `/fix`, in the
  PR body for `/tiny`. With no such hit, nothing is added. The committed
  state file keeps the line numbers as found when the files were committed;
  the PR body has those of the pushed commits. A ship retried after a block
  lists each hit once.
- **`/feat rebase` and `/fix rebase`** read `test-paths` from the base
  branch at that time, and add newly let-through hits under the PR's
  `### Rebases` section and to the state file. A block there behaves as
  today, without `changed`.
- **When a hit does stop the ship**, the gate lists every blocking hit, not
  only the first.
- **The `ship blocked` gate takes `changed`** in `/feat` and `/fix` when
  the secret scan blocked on a file: a fresh fix-mode implementer applies
  the user's instructions. `/feat` then ships again, which reruns the
  project's checks. `/fix` first verifies the fix again (phase 3), since
  the rewritten fixture can be the bug's own test, then ships. Neither runs
  a second code review. For any other ship block, `changed` is refused as
  today.

## Out of scope
- Commit messages, PR bodies and new issues: they keep today's strict rules.
- Redaction in the bug trail: it keeps hiding every match, fake or not.
- New detection rules, or an organisation's own token formats.
- Rewriting a fixture without asking the user.

## Alternatives rejected
- An inline allow-list marker, an ignored-value list, or a key that turns
  the scan off — a project could use them to hide real secrets.
- In a test file, letting through any value that doesn't look random —
  passwords people really choose (`Summer2024!`) would be pushed.
- In a test file, letting through all the vendor rules don't catch — random
  tokens with no known prefix would be pushed.
- Counting any value that contains a fake word — `test_9fK2mQ7xLp4R` could
  be a real token of a test environment.
- Matching a fake word anywhere in the value — `Protest99` would count as
  holding `test`.
- An entropy or length test on letters-only values — more rules for tokens
  that nearly always hold a digit anyway.
- The test-file rule for URL passwords too — none of the counted hits
  needed it, and `changed` covers the rare case.
- Allowing only fake words, digits and punctuation — `test-access-token`
  would keep stopping.
- Lenient ship script, strict `/tiny` — the same fixture would pass in one
  workflow and stop the other.
- Lenient everywhere — nothing has to put a credential-like value in a
  message, a PR body or an issue; rewording costs little.
- Go's test files only (`_test.go`, `testdata/`) as the default — every
  Python or JS project would have to set `test-paths` first.
- Wide defaults with no setting — an unusual layout would keep stopping
  with no way out.
- `changed` at every ship block — a refused push or a `gh` error leaves no
  code to change.
- No `changed` at all — the test-file rule is strict on purpose, so some
  fixtures still stop, and the hand edit is the original complaint.

## Acceptance
- `tests/secret-scan` covers each kind on both sides of the line: every
  value of the table above, a placeholder and a real-looking password in a
  URL, a value repeating its name and one that doesn't, and `testpass` in a
  URL in a test file, which stops.
- `e2e/` matches a file under that folder at the root and deeper,
  `*.stories.ts` matches at any depth, and `**/mocks/**` matches both
  `mocks/x.ts` and `src/mocks/x.ts`.
- The same `example-0123` value goes through in a default test path and in
  a listed `test-paths` path, and stops in any other file.
- Each always-stop rule still stops in a default test path and in a listed
  one.
- A line with one fake and one real-looking value stops.
- `tests/ship`: a ship whose hits are all fake goes on, and the PR body and
  the state file list each as file, line and rule; no value appears in any
  output. A ship with two blocking hits names both.
- `tests/step`: `changed` at a `ship blocked` gate caused by a file hit
  spawns the fix-mode implementer, then the shipper in `/feat`, and the
  tester then the shipper in `/fix`; after another ship block it is
  refused.
- `tests/ship`, rebase mode: a newly let-through hit is listed under
  `### Rebases` and in the state file.
- `/tiny` lets the same fixture through as `/feat`, a `test-paths` one
  included.
- `tests/tracker` and `tests/preflight` cover a valid `test-paths`, an
  unknown key under `secret-scan:` and a bad value.
- The existing tests for commit messages, PR bodies, `create-issue` and
  redaction pass unchanged.
- `mise run lint` and the offline tests pass, and the changed scripts pass
  their own scan.

## Constraints / decisions already made
- Epic #177's rules for settings apply: `tracker.sh` parses the key, setup
  reads it from the base branch and shows it, and the run keeps it to its
  end. **One exception, on purpose:** the epic says leaving a setting out
  keeps today's behaviour exactly; here a project with no `secret-scan:`
  key gets the lenient rules and the default test paths too.
- `test-paths` only widens where the test-file rule applies. A repository
  the user didn't write can set it, and no value of it can let through an
  always-stop rule or a value without a fake word.
- `test-paths` entries become shell patterns (Bash 3.2 `case`) with the
  two additions above (a trailing `/`, a leading `**/`).
- `mise run lint` caps the length of `/tiny`'s `SKILL.md`, and the file is
  close to the cap: the new step has to fit.
- `secret-scan.sh`, `ship.sh` and `step.sh` stay Bash 3.2, with no jq and
  no Python; the rules stay in one place, `secret-scan.sh`.
- `url-credentials` sits in the scan's vendor list today but is not an
  always-stop rule here.
- Tests build secret-looking samples by concatenation, as today, so this
  feature's own files don't stop its ship.
- Documented in `docs/use/configure/`, with a line in its "I want to | See"
  table.

## Log

- [x] 0 Setup — brief confirmed, medium, issue #118 set to In progress, no hooks, gates none, worktree from origin/main 8a1ab69
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 Placeholders no longer stop a ship, and are listed (P1); US2 Fake values in test files ship (P1); US3 A real-looking value still stops, and every blocking hit is shown (P1); US4 Have the fixture rewritten from the gate (P2); US5 A project adds its own test paths (P2); US6 /tiny and rebase follow the same rules (P2)
    - Requirements: 28; vendor keys, bearer tokens and JWTs always stop; a line goes through only when every match is fake; test-paths only widens the test-file rule; hits listed as file, line and rule, never the value; changed accepted only on a file scan block; messages, issues and redaction stay strict
    - Spec assumptions: 1. no secret-scan key still gets the lenient rules, an exception to epic #177 (recommended: keep as written); 2. test-paths is a one-line list, any other shape or an empty entry is a bad value (recommended: keep as written); 3. default folder and file names are case-sensitive (recommended: keep as written); 4. a value repeating its name is compared word by word, any order and case (recommended: keep as written); 5. removing a fake word does not split the rest, only punctuation does, the stricter reading (recommended: keep as written); 6. a rebase's new let-through hits are those on lines its own commits add (recommended: keep as written); 7. a bad value found by a rebase stops it before any push (recommended: keep as written); 8. a run started before this feature uses the default test paths (recommended: keep as written); 9. phases rerun after changed keep their usual gates and changed can be answered again (recommended: keep as written); 10. no time budget for the scan (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [hard] — D6, D7 need you
    - D1 contracts/scan.md: Judging a line (step 2) — A real URL password holding a raw `@` is let through in any file: the `url-credentials` pattern stops at the first `@`, so in a Postgres URL with user `admin` and password `secret@Xk9mQ7xLp4R` before `@db`, the judged password is only `secret`, a placeholder word, while URL parsers end the password at the last `@`; checked against today's pattern, whose match ends at the first `@`
    - D2 contracts/prompts.md: Skills — The user's `changed` words are logged verbatim in the state file (`answer: changed (user: "<words>")`, `step.sh` line 5010), which is committed and pushed: an instruction such as "replace <the value> with example-0123" publishes the very value the scan stopped, and a bare value with no key name before it matches no rule
    - D3 contracts/ship.md: `publish` — A secret already in a commit of the branch is pushed in its history after `changed`: the scan against the merge base and `scan range <base> HEAD` both compare end states only, so once the implementer rewrites the file both are clean, and unless the new commit has the same subject as the old one (a fixup) the earlier commit still holds the value; "every hit of the ship, in whichever commit, is in this one scan" is false for such a commit
    - D4 contracts/ship.md: `scan <arguments>` — The listing exemption accepts more than a path, a number and a rule: `.+` and `[a-z-]+` match any text, so a state file line like `    - let through: <key and real value>:1: x` is dropped from the stops, as is any such line of the fetched PR body, which makes the form an allow-list marker in that file (against FR-025)
    - D5 contracts/prompts.md: Agents — The ship fixes have no second code review, and the implementer's rules only forbid a marker or an ignore list: it can satisfy the scan by splitting the value into concatenated strings (this repo's own test habit), encoding it, renaming the key or moving it to a test path, and a real secret then ships unlisted
    - D6 contracts/ship.md: `publish` (PR body section) and `state.sh let-through` — The let-through list has no bound: a recorded fixture with many fake values puts one line per hit in the PR body and the state file (which the coordinator's scripts and later agents carry), and a body over GitHub's 65,536 characters fails `gh pr create`, a block that offers no `changed` — rec: user (FR-016 asks for every let-through hit to be listed)
    - D7 contracts/ship.md: Rebase mode; spec.md: FR-018 and US6 scenario 3 — Listing during a rebase (FR-018) costs a second range scan, an `Own commits:` handoff line that shifts `read_handoff`'s fixed positions in all three modes, new `add_note` output, an exemption for listing lines of the fetched PR body, and its own tests, while the only lines a rebase itself adds are check fixes and one Log line, so a new fake value there should be very rare — rec: user (removes a requirement and an acceptance line the brief asks for)
    - D8 contracts/ship.md: `scan <arguments>` — `scan` sorts into `STOPS` and `LET` with "no duplicate", but one diff yields one stop per line and one let-through entry per distinct rule per line, so the dedupe never removes anything and is a quadratic loop in Bash 3.2 on a long list — rec: apply
    - D9 contracts/gate.md: The ship fixes (the `owed_ship_fixes` paragraph) — `owed_ship_fixes` is defined from the latest ship gate only, so after `changed` at a hard `8 ship fixes` gate the first round's who-line (and the gate line itself) already follows the ship gate, and a resume runs the shipper without the fixes just asked for; the retry count has the same problem, since `fixes_start` and `fixes_retry_used` in `step.sh` hardcode the review heads — rec: apply
    - D10 contracts/prompts.md: Agents (`feat-implementer.agent.md`) — The implementer is told to apply the instructions at the listed `<file>:<line>` places and nowhere else, but a fixture value is often repeated on lines that are not stops (the test's assertion, a golden file), so rewriting only the stopped line breaks the checks — rec: apply
    - D11 contracts/ship.md: Rebase mode (last bullet) — The rebase body check drops fetched lines "in one of the two listing forms above", which can mean the state-file regex under `scan` (it never matches a PR body line) or the two PR-body forms; a fetched body may also end its lines in CR, as `add_note` already allows for — rec: apply
    - D12 contracts/prompts.md: Skills (`feat/SKILL.md` and `fix/SKILL.md`) — `/feat` gains a new hard gate, `8 ship fixes`, but the skill changes only describe the `ship blocked` gate, so nobody is told what the coordinator shows or recommends there — rec: apply
    - D13 contracts/prompts.md: Skills (phase 8 gate text) — The `changed` words are logged in the committed state file, which the next ship scans: instructions that paste the key and the value make a new stop in the state file, which is not a test file — rec: apply
    - D14 contracts/prompts.md: Skills (`tiny/SKILL.md`) — `/tiny` is told to show "the harness's line", but it has no `harness.md`, and with humanize on it runs the PR body it writes through the prose rules, which could rewrite the let-through list — rec: apply
    - answer: approved (user: "apply both, ok")
    - answer: fix D6 (user: "apply both, ok")
    - answer: fix D7 (user: "apply both, ok")
    - outcome: picked D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14
- [x] 3 Plan — amended (D1, D2, D3, D4, D5, D6, D7, D8, D9, D10, D11, D12, D13, D14); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] move — 8a1ab69 → 7d559f8 (before 5 Tasks): checks pass; not verified: none
- [x] 5 Tasks [soft] — 38 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: tests/ship/expected/ship-let-through.out
    - wrote: specs/032-secret-scan-fakes/tasks.md
- [x] known red — on 7d559f8c90f642b07c72441fea83a7c6964b658f (6-US1): none
- [x] 6 US2 — not verified: none
    - wrote: specs/032-secret-scan-fakes/tasks.md
- [x] 6 US3 — not verified: none
    - wrote: tests/ship/expected/ship-blocked-all.out
    - wrote: specs/032-secret-scan-fakes/tasks.md
- [x] 6 US4 — not verified: none
    - wrote: tests/step/expected/feat8-scan-again.in
    - wrote: tests/step/expected/feat8-scan-again.log
    - wrote: tests/step/expected/feat8-scan-again.out
    - wrote: tests/step/expected/feat8-scan-approved.in
    - wrote: tests/step/expected/feat8-scan-approved.log
    - wrote: tests/step/expected/feat8-scan-approved.out
    - wrote: tests/step/expected/feat8-scan-changed.in
    - wrote: tests/step/expected/feat8-scan-changed.log
    - wrote: tests/step/expected/feat8-scan-changed.out
    - wrote: tests/step/expected/feat8-scan-fixed.log
    - wrote: tests/step/expected/feat8-scan-fixed.out
    - wrote: tests/step/expected/feat8-scan-hard.log
    - wrote: tests/step/expected/feat8-scan-hard.out
    - wrote: tests/step/expected/feat8-scan-kr-spawn.in
    - wrote: tests/step/expected/feat8-scan-kr-spawn.log
    - wrote: tests/step/expected/feat8-scan-kr-spawn.out
    - wrote: tests/step/expected/feat8-scan-kr.log
    - wrote: tests/step/expected/feat8-scan-kr.out
    - wrote: tests/step/expected/feat8-scan-resume.in
    - wrote: tests/step/expected/feat8-scan-resume.log
    - wrote: tests/step/expected/feat8-scan-resume.out
    - wrote: tests/step/expected/feat8-scan-retry-resume.in
    - wrote: tests/step/expected/feat8-scan-retry-resume.log
    - wrote: tests/step/expected/feat8-scan-retry-resume.out
    - wrote: tests/step/expected/feat8-scan-retry.in
    - wrote: tests/step/expected/feat8-scan-retry.log
    - wrote: tests/step/expected/feat8-scan-retry.out
    - wrote: tests/step/expected/feat8-scan-second-resume.in
    - wrote: tests/step/expected/feat8-scan-second-resume.log
    - wrote: tests/step/expected/feat8-scan-second-resume.out
    - wrote: tests/step/expected/feat8-scan-second-retry.in
    - wrote: tests/step/expected/feat8-scan-second-retry.log
    - wrote: tests/step/expected/feat8-scan-second-retry.out
    - wrote: tests/step/expected/feat8-scan-second.in
    - wrote: tests/step/expected/feat8-scan-second.log
    - wrote: tests/step/expected/feat8-scan-second.out
    - wrote: tests/step/expected/feat8-scan.log
    - wrote: tests/step/expected/feat8-scan.out
    - wrote: tests/step/expected/fix5-scan-changed.in
    - wrote: tests/step/expected/fix5-scan-changed.log
    - wrote: tests/step/expected/fix5-scan-changed.out
    - wrote: tests/step/expected/fix5-scan-fixed.log
    - wrote: tests/step/expected/fix5-scan-fixed.out
    - wrote: tests/step/expected/fix5-scan-resume.in
    - wrote: tests/step/expected/fix5-scan-resume.log
    - wrote: tests/step/expected/fix5-scan-resume.out
    - wrote: tests/step/expected/fix5-scan-verified.log
    - wrote: tests/step/expected/fix5-scan-verified.out
    - wrote: tests/step/expected/fix5-scan.log
    - wrote: tests/step/expected/fix5-scan.out
    - wrote: specs/032-secret-scan-fakes/tasks.md
- [x] 6 US5 — not verified: none
    - wrote: specs/032-secret-scan-fakes/tasks.md
- [x] 6 US6 — not verified:
    - n/a → a live /tiny session showing the setting and the PR body section → needs an interactive session and a GitHub remote; only its commands were run
    - wrote: docs/use/configure/secret-scan.md
    - wrote: specs/032-secret-scan-fakes/tasks.md
- [x] 6 Implement [soft] — tasks done: 38 (1 not verified); checks pass
- [x] move — 7d559f8 → 2f5a384 (before 7 Code review): checks pass; not verified: none
    - resolved: .apm/skills/feat/references/harness.md — kept both added paragraphs, main's Design problems then the run's Secret scan
    - resolved: .apm/skills/feat/scripts/state.sh — kept both added subcommands, redact-notes and let-through (header, usage line, function, dispatch)
    - resolved: .apm/skills/feat/scripts/step.sh — dec_fixes combines main's blockers and notes with the run's ship fixes; ship-fix notes are logged under their own source, `ship fixes`, in live_notes and shown_override too, and an answered ship gate starts their count again
    - resolved: docs/develop/workflow/fix.md — kept main's code review row and blocker text, and the run's ship row and Ship bullet
    - resolved: docs/develop/workflow/state-file.md — kept both added sections; `ship fixes` added as a notes source
    - resolved: tests/step/run.sh — merged the two versions of the records pattern, with the ship fixes' notes entries; added five cases (blockers and notes, /feat and /fix)
    - resolved: .apm/agents/feat-implementer.agent.md — merged by git; added that a ship-fix instruction that can't be met is `reverted (<why>)`, not a `blocks:` item, as FR-032 and main's new labels could be read either way
    - resolved: .apm/skills/feat/SKILL.md — merged by git; `design problem` and the notes line added to the `8 ship fixes` gate
    - resolved: .apm/skills/fix/SKILL.md — merged by git; main's rules on blockers and notes said to cover the ship fixes
    - resolved: docs/develop/workflow/_index.md, docs/develop/workflow/feat-phases.md, docs/use/configure/gates.md, docs/use/run/answer-a-gate.md — the ship fixes named beside the review fixes where main describes blockers and notes
- [x] 7 Code review [hard] — A1 need you
    - B1 .apm/skills/feat/scripts/step.sh:5334-5337 — `back to <ship phase>` at the ship fixes' own gate ships at once: `enter 8` / `enter 5` goes straight to `enter_ship`, so after a failed or unparsable fix report (where only `back to N` or `stop` is taken, and harness.md recommends `back to N` as a fresh spawn of the same agent) the user's instructions are never applied, and in `/fix` a possibly half-rewritten tree ships without phase 3 (against FR-021) — rec: apply
    - B2 .apm/skills/feat/scripts/secret-scan.sh:113 — A URL password that starts with a placeholder word, then a raw `@`, then text holding a `]` before the last `@` is let through in every file: `SECRET_URL_MORE` stops looking at `]`, which neither FR-003 nor contracts/scan.md lists as an end (checked: the same value stops without the `]` and passes with it) — rec: apply
    - S1 .apm/skills/feat/scripts/secret-scan.sh — A URL password holding a raw `@` and then a `]` is still judged on its first part only, so it can be let through in any file
    - A1 - — US1.5 placeholder word, raw `@`, then more stops — rec: user apply (criterion not met)
    - C1 .apm/skills/feat/SKILL.md:396-402 — reuse: the rule on never typing a stopped value and writing `<value>` is written out in both skills, while the harness already has a **Secret scan** paragraph for what /feat and /fix share — rec: apply
    - C2 .apm/skills/feat/scripts/step.sh:4155-4157 — shrink: `owed_ship_fixes` is a one-line wrapper with one caller, plus its two comment lines — rec: apply
    - R1 .apm/skills/feat/scripts/ship.sh:772-778 — say why the listing is emptied before the scan — rec: apply
    - R2 .apm/skills/feat/scripts/ship.sh:1277-1284 — rename the local `let` in scan_history to `range_let` — rec: apply
    - R3 .apm/skills/feat/scripts/ship.sh:676-691 — rename the counter `n` in scan_sort to `stops_seen` — rec: apply
    - R4 .apm/skills/feat/scripts/secret-scan.sh:210-235 — name secret_keys_fake's second and third arguments — rec: apply
    - R5 .apm/skills/feat/scripts/secret-scan.sh:225-237 — give the match's prefix its own name and say what the last lines rebuild — rec: apply
    - R6 .apm/skills/feat/scripts/secret-scan.sh:245-265 — rename secret_line_class's `before` to `url_seen` — rec: apply
    - R7 .apm/skills/feat/scripts/step.sh:4211-4245 — rename dec_fixes's local `gh` to `gate_head` — rec: apply
    - R8 .apm/skills/feat/scripts/step.sh:4911 — unfold the ship-block branch in dec_ship and say why HITS is cleared — rec: apply
    - R9 .apm/skills/feat/scripts/step.sh:4858-4875 — rename scan_hits's `p` to `piece` — rec: apply
    - R10 .apm/skills/feat/scripts/tracker.sh:505-507 — stop reusing path_list's quote variable for the separator — rec: apply
    - [std]1 .apm/skills/feat/SKILL.md:396-402 — hard: the rule on stopped values (name hits by file and line, never type the value, write `<value>`, keep the replacement as a bare word) is written out in full in both skills — rec: apply
    - [std]2 .apm/skills/feat/scripts/step.sh:3738-3755 — judgement: `spawn_ship_fixes` repeats `spawn_fixes` (same row, `who`, known red, failures, inputs and boundary steps; only the key, the `who` and the lists differ) — rec: skip (two short functions side by side read more easily than one with four varying values)
    - answer: approved (user: "ok, apply them all and skip the duplicate function one")
    - outcome: picked B1, B2, S1, A1, C1, C2, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, [std]1; rejected [std]2 (as recommended)
- [x] 7 review fixes — B1 → applied (specs contracts/gate.md left as written, it still names owed_ship_fixes and does not describe back to the ship phase), B2 → applied, S1 → applied, A1 → applied (by B2), [std]1 → applied, C1 → applied, C2 → applied, R1 → applied, R2 → applied, R3 → applied, R4 → applied, R5 → applied, R6 → applied, R7 → applied, R8 → applied, R9 → applied, R10 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:measure → pass, mise run test:secret-scan → pass, mise run test:story → pass, mise run test:state → pass, mise run test:step → pass, mise run test:sizes → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:trail → pass; not verified: none
- [x] 8 Ship

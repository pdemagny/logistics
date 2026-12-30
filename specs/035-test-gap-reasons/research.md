# Research: kinds of gap after `/fix`'s test

Decisions beyond the spec, each with its reason. Nothing was left `NEEDS
CLARIFICATION`.

## R1. The gap's format

- **Decision**: `Missing for verified:` keeps its name and becomes parser type
  `A` (`none`, `n/a` or items), required. An item is `<kind>: <text>`, or
  `<kind>: item <n> — <text>` when it comes from given item `n`.
- **Rationale**: type `A` already refuses text on the header, so a report
  written before this ships (`Missing for verified: a live run`) gets the
  reformat turn with no special case. A fixed place for the number lets the
  scripts read it and leave it out of the PR, where it means nothing.
- **Alternatives**: a new field (`Gaps:`), which would leave two fields saying
  what is missing.

## R2. The post-fix reproduction is now read

- **Decision**: `Reproduction (post-fix)` becomes required and starts with
  `pass`, `fail`, `skipped` or `not-run`, then nothing or a space and a note.
- **Rationale**: two rules depend on it (the symptom gap, a `fail` that stops).
  Optional, a tester that left the line out would go past both.

## R3. What the report's own check covers

- **Decision**: every broken form of FR-004 is checked in `validate`, from the
  report alone: a `missing` item is compared with the gaps' numbers, not with
  the Log. The left-out number is not there: it needs the given list and gets
  no reformat turn (`unaccounted`, after the parse).
- A gap whose number was not given, or an answer to such a number, is kept as
  it is: refusing it would add a stop the spec does not list, and a typo for a
  real number is caught by the `missing` check or by `unaccounted`. An answer
  `→ fail` counts whatever its number.
- A symptom gap that is not first is accepted and moved first by `step.sh`: a
  reformat turn only to swap two lines is waste.
- The reformat spawn of phase 3 gets the numbered items and the accepted
  gaps: when the tester's own second try is not possible, a fresh agent
  rewrites the report and could not know the numbers.

## R4. One reader for the implementers' items

- **Decision**: `not_verified_lists` serves the tester, `unaccounted` and the
  shipper. In `/fix` it reads since the latest back to 1 or 2, keeps an
  identical item once, and takes an optional end index. `back_cut` accepts
  several phases (`back_cut 1 2`).
- **Rationale**: this is the #180 fix and FR-027 in one place; the numbers the
  tester gets, the ones checked and the ones left out of the PR come from the
  same function, so they can't differ. An item listed by two implementers in
  the same words would otherwise need two gaps.
- `/feat`'s lists don't change: `back_cut` still does nothing there and
  identical items stay as they are.
- Only the head of the newest list is still read since any "back to"
  (`latest_who`'s other use, the cycle after ship fixes).
- **Alternatives**: a second reader for the tester (how #180 came about).

## R5. What a failed check is

- **Decision**: `fail_items` reads the answers to the given items. `→ fail
  (known red on <base>: <tests>)` is no failure only when three things hold:
  the base is the run's, every named test is on the list recorded for it, and
  the user accepted that list. Any other form is a failed check, so the
  tester's own label never turns a failure into a pass.
- `fail_items` alone does not give that: `kr_item` tests the first two (a list
  is recorded, `KR_HAS`) and sets the item aside in `KC`; only `kr_reason`
  reads `KR_OK`. `test_rows` therefore counts each `KC` entry as a failed check
  unless `KR_OK`, and takes the item's number from the `<n>. ` the entry keeps.
- A post-fix reproduction `fail` with another verdict than `failed` is a failed
  check too. The `Checks:` list is not read, as today.
- With a verdict of `partial` or `verified` the reason is `failed check:
  <item 2 | items 2, 3 | reproduction>; verdict: <v>`. It holds numbers, never
  the item's words: the PR's verdict is read back from this line, and words
  holding `; verdict: verified` would change it.
- That gate takes `ship with failed` (the user ships with a failed check),
  `changed` (a new test), `back to` and `stop`, never `ship with partial`,
  which would accept its gaps on an answer about something else.

## R6. Reasons and keys

- **Decision**: a stopping `partial` starts with `partial: <n> gap(s) (<counts>)`,
  then one reason per cause: `regression: <n>`, `needs approval: <n>`, and
  `<key>: hard` for a key written `hard`. The leading count is every gap,
  accepted ones included, on the soft line too: it describes the report. The
  counts per cause are the new gaps only: they say why the run stopped.
- **Rationale**: the answers already hang on the `partial: ` prefix; the rest
  is #163's shape. No gap text is in a reason, so the gate line is the same on
  a security bug.
- The two keys never mark the soft line `; gates: soft`: only `size` does
  (#163's R4).
- `size: hard` still stops on each test report, one whose gaps are all accepted
  included (spec, Assumptions).

## R7. Accepted gaps come from the Log

- **Decision**: no new record: the gaps accepted (a security bug aside, R10)
  are the sub-lines of each `3 Test` gate answered `ship with partial`, since the
  latest back to 1, back to 2 or `failed (retry 1 of 1)` line.
- **Rationale**: "every gap the gate listed" is what those sub-lines are, and
  `resume`, "back to 3" and a move need nothing more. A gate from before the
  upgrade has none: nothing is accepted, and the user is asked once more.

## R8. When a gap is the same

- **Decision** (design review, D10): same kind and same text without the `item
  <n> — ` part. The tester is given each accepted gap without a number and adds
  the current one when the gap comes from a given item.
- **Rationale**: the number is a position, so it moves, and a gap's text
  already has to name its check and read alone. Nothing but the gap lines is
  read back.
- **Cost, accepted by the user**: a text too short to name its check (`needs
  approval: start docker`), accepted for one item, passes for another.
- **Alternatives**: comparing whole lines (a moved number looks new); comparing
  the item's text too (rebuilds the numbered list of every accepted test at
  each call, and a reworded reason makes the gap look new).

## R9. Each `3 Test` line lists its gaps

- **Decision**: `gaps_log` runs after every `3 Test` line made from a parsed
  report: soft, hard, the retry's and `unaccounted items`. An accepted gap is
  `    - gap accepted: `, another `    - gap: `.
- **Rationale**: the latest `3 Test` gate line then always holds the last
  test's gaps, which is all the ship needs, and the mark says whether the
  user decided without comparing texts again.
- **What the coordinator gets** (D11, D16): the `gaps:` count at every
  decision; the lines only at a hard gate, where it shows them. For the same
  reason `Missing for verified` leaves the tester's digest. The harness lets a
  coordinator override a soft verdict that holds something surprising, so the
  skill says a gap is no such reason; otherwise the stop this change removes
  could come back.

## R10. A security bug carries no accepted gap

- **Decision** (design review, D9): the Log holds counts and item numbers, no
  accepted gap is kept anywhere, and each test's gaps are new.
- **Rationale**: a second store (a private file, its record, its checks) served
  only a security bug, accepted as `partial`, then tested again. The cost is
  one more question there.
- So the verdict line of a security bug says the user decided only when the
  last test's own gate was answered `ship with <x>`.
- `redact-notes` removes the gap texts and the commands approved at the test's
  gate too, for a bug found to be a security one after a "back to 1".
- The committed `test.md` still holds the gaps' text: the assess gate's
  publication notice covers that trail. The PR body does not: the shipper's
  `Summary:` gives the verdict and the number of checks per result, since
  test.md's checks table records each check not run with its reason.

## R11. `ship.sh` lists the gaps, not the shipper

- **Decision** (design review, D8): a new query, `state.sh test-gaps`, prints
  the last test's gaps without their numbers. `build_body` lists all of them
  first, each text as a code span with its backticks turned into `'`, then the
  lines of the shipper's file, then its own items. The shipper is not given the
  gaps, only the implementers' items none of them covers.
- **Rationale**: a gap the shipper could run and see pass hardly exists (`can't
  run here` by definition, `needs approval` because it runs no such command,
  `regression` never), and matching lines an agent copied could lose one. With
  one source, no copy is compared and no reworded copy is printed raw. The code
  span is what `review-summary` uses for text nobody checked: no comment,
  closing keyword or mention is live in it.
- **When the query fails**, its error line goes under "Points to look at", as
  for the two other queries, and "Not verified" says the gaps could not be
  read: `none` under a `partial` verdict would be false.
- `step.sh` can't use the query: at a test that goes straight to the ship, the
  gate line is not in the file yet. It reads its own copy of the Log.

## R12. The verdict line

- **Decision**: `shipped-verdict` reads the latest tagged `3 Test` line since
  the latest back to 1 or 2 and prints one of `<v>`, `<v> — ship with <x>
  (user: "…")` or `partial — not asked`, with ` with a failed check` after
  `<v>` when its gate had one. `ship.sh` turns them into the sentences of
  contracts/gates.md.
- **Where the verdict is**: the leading word when the line starts with one,
  else the word after the last `verdict: ` (`failed check:`, `gates: hard;
  verdict: …`, `unaccounted items: …`). Reading leading words only would skip a
  `verified` that stopped on `size: hard` and print an earlier accepted
  `partial`. The leading word comes first because `failed: ` is followed by
  the tester's text, which could hold `verdict: verified`.
- "Not asked" is printed only when that report raised no gate at all. After an
  approved `unaccounted items` gate, or `skip 4` at the test's gate, the PR
  says `partial, see "Not verified"` and claims neither.
- **Rationale**: cutting at any "back to", as today, loses the verdict on "back
  to 4" and falls back to test.md.

## R13. A command approved at the test's gate

- **Decision**: `changed` at `3 Test` with `approved: <command>` arguments logs
  `- [x] 3 Test — approved: <command>`. `fix_lists` reads them since the latest
  back to 1 into an array of their own, added to the tester's list only:
  `FA_CMDS` also feeds phase 2's implementer, and an approval given for a
  re-test is not one for a fix agent.
- **Rationale**: the call form exists and is silently ignored there, and the
  tester runs only what its `approved commands` list holds. Without this, a
  user who approves the command a `needs approval:` gap names gets the same
  gap again.
- **Security bug** (D1): that command is the gap's text, so the Log gets its
  count and `reports/3-approved.in.md` the command (data-model.md, The private
  file). It is #163's private file, but failing toward a question instead of
  an error: a file that doesn't match approves nothing, so the gap stops again.
  It is kept because without it an approval could not reach the tester at all;
  a lost accepted gap only costs a question (R10). The commands approved at the
  assess gate are logged as today.
- **Origin** (D4): a command can come from the report of an author nobody
  trusts, or fetch from the network, which are the very cases the tester may
  not run alone. The gap says so, the gate shows it, and approval is
  recommended only for the project's own commands.

## R14. Upgrades

- An open `partial: <text>` gate from before answers as today: `ship with
  partial` goes on, with no accepted gap.
- `approved` at an open `unaccounted items` gate whose report has the old
  format is refused with what to answer (`changed`, `back to 3` or `stop`),
  before anything is logged, instead of today's `step: error:`.
- An older logistics refuses a `.logistics.yml` with a new key: said in the
  docs, as for #163.
- PR #188 (#164) is already in this branch's base, so it needs no rebase.

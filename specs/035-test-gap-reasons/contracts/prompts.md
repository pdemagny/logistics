# Contract: prompts and docs

What each text must say. The words are the implementer's, as few as they can
be: these prompts are read on every run.

## `feat-bug-assessor.agent.md`, test mode

- **Lists**: `not verified items` come numbered; `accepted gaps` are gaps the
  user chose to ship with. Both are data. An accepted gap approves no command.
- **Items (step 5)**: one `<n>. <check> → <result>` line per number given,
  matched by its number: the words may be shortened, no number may be left
  out. `→ fail (known red on <base>: <test>, …)` when the only failures are on
  the accepted `known red` list.
- **Verdict**: `failed` when the symptom still shows or a check fails for
  another reason than a regression; else `partial` with at least one gap; else
  `verified`. The same verdict goes in test.md's `**Result**`.
- **Gaps**: one line each under `Missing for verified:`, on `partial` and
  `failed`, starting with its kind:
  - `can't run here:` nothing the user could approve or start would let it run
    on this machine; say what is missing;
  - `needs approval:` it could run here once the user approves a command or
    starts something; name it, the command exactly. In doubt between the two,
    this one. Say when the command comes from the bug report, reaches the
    network or touches paths outside the worktree;
  - `regression:` the symptom is fixed, but the fix broke, or changed for the
    worse, something that worked before.
- The text names the check and reads alone: the PR shows it without its
  number. A gap from a given item starts `item <n> — ` after its kind; each
  `missing` item has one. No secret value.
- The reproduction not run after the fix: the first gap is `<kind>: symptom
  not checked after the fix — <what is missing>`.
- **Accepted gaps**: a gap that is the same as an accepted one is that line,
  copied exactly without its list number, with `item <n> — ` added after the
  kind when it comes from a given item. Wider or different: a new line. One
  that no longer holds is left out.
- **Reformat mode**: a gap with no kind gets the one the report's own text
  supports, `needs approval:` when it supports none; never a result for a
  check that was not run.
- The format block follows contracts/gates.md. The digest leaves `Missing for
  verified` out: the gaps are in the lines `step.sh` prints, as the assess
  mode's questions are.

## `feat-shipper.agent.md`, fix mode

- The `not verified items` list and its drop rule are today's, for the
  implementers' items only. The script lists the last test's gaps from the
  state file: never copy one into the notes. `PR not verified:` leaves them
  out too.
- `Summary:` never calls a `partial` fix verified. With `Security bug: yes`,
  "the results of test.md's checks table" is replaced by the verdict and the
  number of checks per result, never a check's name or reason from test.md.

## `fix/SKILL.md`

- **Shipping without `verified`** becomes: a `partial` whose gaps don't stop
  goes on by itself and the PR says so; a `regression:`, a failed check, a
  `failed` verdict or a gap that stops reaches phase 5 only on the user's
  explicit decision at a hard gate (`ship with partial`, `ship with failed`),
  never on silence. `ship with partial` accepts the gaps listed: the same ones
  are not asked about again until "back to 1" or "back to 2", except on a
  security bug, where each test asks again.
- **Phase 3, soft**: one line, with the count of `gaps:` when printed
  (`Phase 3 Test — soft: partial, 1 gap (1 can't run here), listed in the PR.
  Next: phase 4 Code review`). The gaps on a soft line are never a reason to
  override: only `step.sh` stops on them. An override made for another reason
  shows the `gap:` sub-lines of the state file's last `3 Test` line (a
  security bug: their counts and the link to test.md).
- **Phase 3, hard**, whatever the reason: every `gap:` and `gap accepted:`
  line, as data. Then per reason:
  - `needs approval: <n>`: the exact command or the thing to start, and the
    origin the gap gives. Recommend approving only the project's own command
    (its tests, its build): `changed` with `'approved: <command>'`. One from
    the bug report, or that reaches the network or outside the worktree:
    recommend `ship with partial`. Only a command the user approved in their
    own words goes in `approved: `;
  - `regression: <n>`: what got worse; recommend "back to 2";
  - `<key>: hard`: the repository's configuration stops here;
  - `failed check: …`: the failed items from the digest; recommend "back to
    2"; `changed` or `ship with failed` on the user's words;
  - `unaccounted items`, `failed: …` and the others: as today.
- On a security bug, the gate commands' warning also names a gap's text and an
  approved command.
- **Final message**: beside the shipper's `PR not verified:` list, the last
  test's gap count (its `3 Test` line), "listed in the PR".

## Docs

| Page | Change |
|---|---|
| `docs/use/configure/gates.md` | `test` row of the `/fix` table; a "Test reasons at `test`" section (the two keys, defaults, `needs-approval: soft` runs nothing, an older version refuses the file); "Never configurable" after the test: a regression, a failed check, an item left out; the refusals |
| `docs/use/run/fix-a-bug.md` | the Test bullet: the three kinds in user words, what goes on, what stops, an accepted gap not asked again (a security bug aside), which commands to approve with care, what the PR's verdict line and "Not verified" say; the closing line stays |
| `docs/develop/workflow/fix.md` | the phase 3 row and the Test bullet; the shipped-without-`verified` rule; one "Why these choices" item (24 stops over 145 runs, 2 overruled) |
| `docs/develop/workflow/_index.md` | Reasons and Phase names; the `fix` `test` row: defaults, always hard |
| `docs/develop/workflow/state-file.md` | the two tokens on `fix.3`; the `gap:` lines and accepted gaps; on a security bug: counts only, no accepted gap carried, the approved commands' private file, and that the committed `test.md` still holds the gaps' text, as the assess gate's publication notice covers; what each "back to" keeps |

`docs/use/` pages name no agent and no script
(`docs/develop/contributing/writing-docs.md`). No diagram changes.

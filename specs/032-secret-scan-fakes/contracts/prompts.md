# Contract: prompts and docs

Meaning is fixed here, wording is the implementer's. Each line added must
earn its tokens (principle V).

## Agents

- `feat-implementer.agent.md`: `instructions` and `secret hits` join the
  lists of its `inputs:` file. Fix mode gains a short paragraph for a spawn
  that has them: the ship's secret scan stopped on those `<file>:<line>:
  <rule>` places (FR-032).
  - Apply the user's instructions to those places, and to the lines that
    must change with them so the checks still pass (the same value asserted
    or expected elsewhere: a test's assertion, a golden file); nothing
    else.
  - Replace or remove the value itself. Never split it, encode it, rename
    its key or move it to get past the scan, unless the instructions ask
    for exactly that; build no marker or ignore list. An instruction that
    can't be met otherwise is `reverted (why)`.
  - A `<value>` in the instructions stands for a stopped value the
    coordinator took out: read it at the hit's place. Write no value in the
    report, the digest or a file name.
  - `Fixes (fix mode)` reads `instructions → applied | reverted (why)`. In
    `/fix` it doesn't touch `fix.md` (the current rule).
- `feat-shipper.agent.md`: a `! secret scan: <file>:<line> …` line (from
  `prepare` or `publish`) or a `! secret scan: history: …` one is the
  result as it is: never edit the file or the history to get past it
  (FR-023). Its one line may name several hits. Nothing else changes: no
  flag, no format.

## Shared harness (`harness.md`)

- A **Secret scan** paragraph next to **TDD**: setup's `test paths:` line,
  when printed, is shown as `Secret-scan test paths (from
  origin/<default>:.logistics.yml): <patterns>` and goes to `S init` as
  `'Test paths=<patterns>'`; no line, no argument; fixed for the run.
- The state file template gets the `- Test paths:` line, written only when
  setup printed it.
- `rebase.md` and `move.md`: no change (`ship.sh` reads the setting).

## Skills

- `feat/SKILL.md` and `fix/SKILL.md`: setup keeps and shows `test paths:`;
  `S init` takes `['Test paths=<test paths:>']`.
- Both, phase 8 (5 in `/fix`), `ship blocked: secret scan on a file`:
  - it lists each hit of the `command:` line on its own line, never a
    value;
  - `changed` with what to change (a fresh fix-mode implementer; `/feat`
    ships again, `/fix` verifies again then ships; no second review), or
    `approved` after editing by hand, or `stop`;
  - it asks the user to name the hits by `<file>:<line>` and never to type
    the value: the answer is logged in the state file, which is committed
    and pushed, and which the next ship scans;
  - a stopped value typed all the same: the coordinator writes `<value>`
    for it in the words of the answer call, and never repeats it. The
    replacement the user asks for stays, as a bare word without its key
    name; when it isn't clear which of the two a value is, it is `<value>`
    too (FR-030).
- Both: any other `ship blocked` as today, without `changed`; a `history:`
  line means the user rewrites the branch's history, then answers
  `approved`.
- `feat/SKILL.md`, phase 8, the `8 ship fixes` gate (`/fix` has none, its
  phase 3 settles the checks). Its reasons: `checks fail after retry: …`,
  `Not verified line missing`, `known red on <base7>: …`, or a failed
  report check (only `back to N` or `stop` there, as at any gate). Its
  answers: `changed` with new instructions, recommended,
  under the same rule on values (a fresh implementer, then the ship);
  `approved` ships as it is; `back to N`; `stop`. For the rest it points to
  phase 7's **Review fixes** paragraph instead of repeating it.
- `tiny/SKILL.md`, 198 lines today, 200 at most: rewrap and trim elsewhere
  to make room. It has no `harness.md`, so it holds its own text.
  - Frame step 6, after the fetch and before EnterWorktree: `git show
    origin/<default>:.logistics.yml | bash <tracker.sh> secret-scan` (no
    file: `none`). Exit ≠ 0: stop and show its line. Patterns: keep them
    and show `Secret-scan test paths (from
    origin/<default>:.logistics.yml): <patterns>`, written out in the
    file.
  - Ship step 2: `bash <secret-scan.sh> [--test-paths '<patterns>']
    staged`; on exit 1 show every line that doesn't end `(let through)`.
  - Ship step 4, after the rebase: the same scan with `range
    origin/<default> HEAD`, same stop, nothing pushed; its `(let through)`
    lines go in the PR body under `### Let through by the secret scan`, in
    [ship.md](ship.md)'s form; none: no section. Past 50, the first 50,
    then one line per file with the count of the rest (`- … and <n> more in
    <file>`): there is no state file to hold them (FR-016).
  - Ship step 5, humanize on: that section is copied as it is, like the
    fresh review's findings.

## Docs

- New `docs/use/configure/secret-scan.md` (`title`, `weight: 47`,
  `**For**:`): what always stops, what is let through and where it is
  listed, the test-file table, the default test paths, `test-paths` with
  its pattern rules and errors, what the setting can't do, answering the
  gate with `changed`. The listing's part says the PR body stops at 50 and
  that a rebase lists nothing. Its line in `docs/use/configure/_index.md`'s
  "I want to | See" table (FR-026), and in the page's opening sentence.
- `docs/use/run/answer-a-gate.md`: `changed` at a ship stopped by the scan;
  name the hits by `<file>:<line>` and never type the value, since the
  answer is logged in the state file, which is pushed.
- `docs/use/run/troubleshooting.md`: at setup, the two refusals; at the
  end, a ship stopped on a file, and one stopped on the branch's history
  (rewrite it, then answer `approved`).
- `docs/use/run/tiny-change.md` and `docs/develop/workflow/tiny.md`: the
  setting and the listing.
- `docs/develop/workflow/`: `_index.md` (the two ship rows),
  `feat-phases.md` (setup, phase 8: one scan before the commits, the
  history scan, listing, `changed`, the `8 ship fixes` gate), `fix.md`
  (shipper bullet, phase 5), `rebase.md` (the push: the base's
  `test-paths`, nothing listed), `state-file.md` (`Test paths:`, the
  let-through entry, `blocked:`).

Samples in docs and prompts must pass today's strict scan: no URL with a
password in it, no quoted value after a key name; describe them in words
or give the value alone. No generated file changes: the ship gate is not
in the diagrams, and `sizes.json` is untouched.

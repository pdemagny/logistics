# Contract: `references/tdd.md`, the four prompts and the coordinators

## `.apm/skills/feat/references/tdd.md`

One file, one part per reader; each prompt reads "All agents" and its own
part only. Logistics' own words, condensed from addyosmani/agent-skills'
`test-driven-development` (the copy at
`~/.claude/skills/test-driven-development/SKILL.md` is the source to read).
About 90–130 lines. Sections, in order:

1. Title and one line: what the file is, that the spawn's `tdd command:` is
   the working suite and the shipper still runs the full checks.
2. **All agents**: the cycle (red, green, refactor); a test is written from
   the spec's behaviour (or the assessment's symptom), never from the code;
   a red run fails for the expected reason (an assertion about the missing
   behaviour, or the missing symbol the task adds), and a typo, a broken
   import or an unrelated failure is no red run: fix the test and run it
   again; good tests: state not interactions, one concept per test,
   descriptive names, real implementations over mocks where cheap,
   arrange-act-assert, DAMP over DRY. The project's conventions win.
3. **Tasker**: each story's section lists its test tasks before its
   implementation tasks, overriding the template's "tests are optional";
   each test task names the acceptance scenario it covers and the test
   file; a story with no behaviour to test (docs, config, a pure refactor)
   gets none and one `Tests (tdd)` item `US<n>: tests: none — <why>`.
4. **Implementer**: per new test: write it, run it before the code
   (narrowed the way the conventions narrow tests, e.g. `go test -run
   '^TestX$' ./pkg/...`; otherwise the whole `tdd command`), note what it
   showed, write the code, run it green, refactor with the checks green.
   The three `Red runs (tdd)` forms and when each applies (`passed first`:
   the test passed before the code; `not run`: neither the narrowed run nor
   the command could run it, e.g. a service not up). `<test>` in each item
   is `<project-relative file>::<test name as the runner prints it>`, the
   file alone when the runner has no test names (one example). How a red
   test yields to the prompt's rules 1-3 (research R11): while a new test
   is red on purpose, the check run after its task group leaves it out and
   "fix what fails" does not apply to it; a test task is ticked when its
   test is green, together with its implementation task; a test still red
   after its code is written is a `Design problems:` line, never a weakened
   test. Review fixes: the same for each test a fix adds (a test for code
   already written usually `passed first`; say so). Bug mode: before
   `speckit-bug-fix`, when `assessment.md` has a `## Reproduction test`
   section, write the test at the path the conventions give tests of that
   module, then delete the bug-dir copy with one plain `rm -f '<path>'`
   call only when its resolved path (`realpath`, or `pwd -P` from its
   directory) is a regular file strictly under the bug dir you were given
   (the spawn's, not the section's text), is not `assessment.md`, `test.md`
   or a report, and equals the section's path; otherwise delete nothing and
   write a `Design problems:` line naming the refused path. Run it red on
   the unfixed code, then apply the fix; a test you can't place by the
   conventions: a `Design problems:` line, the copy left where it is. No
   section (none written, a security bug's test withheld, or a runner that
   can't run it from the bug dir): write the tests the fix adds first, from
   the assessment's symptom, and run them red like any new test. Not
   covered here (already in the prompt): never weaken a test, use the
   project's commands.
5. **Bug assessor** (assess mode):
   - Re-assess (an `assessment.md` exists) or an `invalid` verdict: before
     `rotate '<bug dir>' assessment`, delete the test the existing
     `assessment.md`'s `## Reproduction test` section names, under item 4's
     path checks (one plain `rm -f '<path>'` call); an `invalid` verdict
     writes no new test.
   - Risk area naming security: write no test into the bug dir and no
     section; report `Repro test: none — security bug: test withheld`
     (reproduce as today, a scratch test under the system temp dir
     included). Decide the risk area (assess step 6) before this step.
   - Otherwise, after the stage wrote `assessment.md` and before the
     `slug`, `redact` and `sections` calls: write the reproduction test
     into the bug dir with Write and run it red on the unfixed code there,
     in place, with the runner taking a path to it. A runner that can't
     (it needs the test beside its package): `Repro test: none — runner
     needs the test beside its package`, no file left; never copy the
     worktree. With a test: Read the report just written, then Write it
     again with the stage's text copied unchanged from that Read result and
     a `## Reproduction test` section (path, command, the failure line)
     appended at its end; no `rotate`. No test can reach the bug, or it
     can't be run red: `Repro test: none — <why>`, no file left.
6. **Code reviewer** (lens 7a): read every implementer report in
   `<feature dir>/reports/` (`6-*.md`, `7-fixes*.md`; `/fix`: `2-fix*.md`,
   `4-fixes*.md`) for its `Red runs (tdd):` items, and match each new test
   in the diff to an item by `<test>`, `<project-relative file>::<test name
   as the runner prints it>` (the file alone when the runner has no test
   names). In `Standards (7a)`, `standard: tdd rules`: a new behaviour in
   the diff with no test → `hard`, rec `apply`; a new test with no red run
   in any report → `judgement`, rec `user (no red run reported)`; a `passed
   first` test → `judgement: weak test`, rec `apply` when a stronger
   assertion is clear (the fix names it), else `user`.
7. Credit: `(Adapted from addyosmani/agent-skills' test-driven-development,
   MIT.)`

Left out of the source: the test pyramid and sizes, browser testing,
subagents for testing, TypeScript examples, the rationalizations and red
flag tables.

## The four prompts

Each gains one short paragraph, read only with a `tdd rules:` line:
"**TDD** (only when your prompt has a `tdd rules:` line): read that file's
*All agents* and *<part>* parts and follow them; `tdd command:` is the
working suite." Plus:

- `feat-tasker.agent.md`: `Tests (tdd):` in the format block (before
  `Skipped hooks`), the report rules (only with `tdd rules:`; `none` when
  every story has tests) and the digest list.
- `feat-implementer.agent.md`: `Red runs (tdd):` in the format block
  (before `Skipped hooks`), the report rules (story, fix and bug mode, only
  with `tdd rules:`; `none` when no new test; `<test>` as
  `<file>::<name>`), the digest list ("`Red runs (tdd)` items other than
  `red: <failure>`"). Its TDD paragraph also says, in one sentence, that a
  test red on purpose is left out of rule 2's check run and not fixed, is
  ticked when green with its implementation task, and a test still red
  after its code is a `Design problems:` line (rule 3 holds).
- `feat-bug-assessor.agent.md`: the first rule's "write only inside the bug
  dir" names the reproduction test and the one rewrite allowed: with a
  `tdd rules:` line, the assessor may rewrite the `assessment.md` it just
  wrote, before `slug`, `redact` and `sections`, with no `rotate`, copying
  the stage's text unchanged from a Read and only appending the `##
  Reproduction test` section; "Never edit an existing `assessment.md`"
  names that exception. The rotate rule gains one line: with a `tdd
  rules:` line, before rotating an `assessment.md` (and on an `invalid`
  verdict), delete the test its `## Reproduction test` section names,
  under the implementer's path checks. A security risk area: no test, `none
  — security bug: test withheld`. `Repro test:` in the assess-mode format
  (before `Skipped hooks`) and its digest list; `Wrote:` lists the test
  file.
- `feat-code-reviewer.agent.md`: one sentence at the end of 7a's
  **Spec** pass pointing at the rules' reviewer part. No report change.
- The six Last step paragraphs stay identical (`mise run lint`).

## Coordinators

- `harness.md` (no `/feat`-only words: lint greps them), after
  **Humanize**: "**TDD.** Setup's `tdd:` line, when printed, is shown in one
  line: `TDD on: <command> (from origin/<default>:.logistics.yml)`, and goes
  to `S init` as `'TDD=<command>'` (a `'` written `'\''`); no line, no
  argument. Fixed for the run like the gates: `step.sh` reads it from the
  state file and prints every spawn it changes." The state file template
  gains `- TDD: <command> <this line only when setup printed tdd:>`.
- `feat/SKILL.md` setup steps 1 and 4 and phase 2 step 1: keep `tdd:`, show
  it (harness, TDD), pass `['TDD=<tdd:>']` to `S init`. Phase 5: "With a
  `Tests (tdd)` list in the digest, its items under the line (soft or
  hard)."
- `fix/SKILL.md` setup steps 2, 5 and 6: the same. Phase 1 gate: "a `Repro
  test:` line in the digest: show it." The hard reasons list gains
  "`repro test on a security bug`: the assessor kept a reproduction test
  for a security bug, which must never ship; recommend 'back to 1' (the
  re-assess deletes it)." The **Security bug** rules gain one line: with
  TDD on, no reproduction test ships for a security bug (the assessor
  withholds it); the visibility paragraph is unchanged.

## Docs

- New `docs/use/configure/write-tests-first.md` (title "Writing tests
  first", weight 45, `**For**:` line): the block, on/off, the three setup
  stops, the first-word-only check (`mise run test` proves mise is
  installed, not the task; a relative path is the checkout's; a quoted
  value with a space such as `PYTEST_ADDOPTS="-x -q" pytest` stops with a
  misleading `isn't found`, and `cd sub && npm test` checks only `cd`: put
  env settings or a `cd` in a script or task and name that as the
  command), what changes per phase (`/feat` 5, 6, 7; `/fix` 1, 2, 4, and
  that a security bug's reproduction test never ships), what never changes
  (the shipper's full checks, `/tiny`, `/brief`, rebase), the cost (the
  rules file read by four agents, one red run per new test), the credit
  line, a link to `tdd.md` by absolute GitHub URL. A row in
  `docs/use/configure/_index.md`'s table and its `**For**` line.
- `docs/develop/workflow/state-file.md`: the `TDD:` field.
- `docs/develop/workflow/feat-phases.md`, `fix.md` and `_index.md`: one or
  two sentences each, pointing at the configure page (`_index.md`: after
  the humanize paragraph, hand-written, outside markers).
- `docs/use/run/troubleshooting.md`: three rows, one per setup stop
  message: `tdd.enabled is on and tdd.command is missing`, `tdd needs
  enabled: on or off`, `tdd is on and <command> isn't found`.
- Credits: `docs/use/start/install.md` (the "built into" paragraph names
  the TDD rules from `test-driven-development`), README's credits line,
  `THIRD_PARTY_NOTICES.md` (Agent Skills: add `references/tdd.md` from
  `test-driven-development`).
- `mise.toml` `test:apm`: `test -f .claude/skills/feat/references/tdd.md`.

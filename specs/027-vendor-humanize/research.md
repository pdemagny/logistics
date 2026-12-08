# Research: Ship logistics' own prose rules and drop the humanizer dependency

Every unknown below was resolved by reading the code and the installed
upstream skill (v4.0.0 at `~/.claude/skills/humanizer/SKILL.md`, used here
only to map pattern numbers). No NEEDS CLARIFICATION remains.

## R1. Where `step.sh` finds the file

- **Decision**: `${SDIR%/*}/references/humanize.md`, the pattern `move_md`
  already uses for `references/move.md`. `SDIR` is set in `main` from
  `BASH_SOURCE[0]`'s directory through `cd … && pwd -P`, so a symlinked
  skill directory (`install.sh` links `.apm/skills/feat` into
  `~/.claude/skills/feat`) resolves to the main checkout, never to the
  run's worktree or `TOP`.
- **Rationale**: FR-004; no lookup, no `git rev-parse`, no `HOME`.
- **Alternatives considered**: keeping a `TOP`-relative or main-checkout
  lookup (what `hum_skill` does today): the brief rejects agents or
  lookups resolving the path; `SDIR` is what `step.sh` already trusts for
  `state.sh`, `story.sh`, `sizes.tsv` and `move.md`.

## R2. When the file is checked

- **Decision**: lazily, at the first spawn that needs it, exactly where
  `hum_skill` is called today (`spawn_group` when the lenses include 7f
  and Humanize is on; `enter_ship` when on). A `[[ -f ]]` test, no read.
  Missing: `die "humanize is on and the prose rules are missing: <path>"`
  (printed `step: error: …`, one line, exit 1).
- **Rationale**: FR-006 and FR-017 (off costs nothing: the function is
  never called). Same timing as today, so the goldens move by one line.
- **Alternatives considered**: a check in `preflight.sh` at setup: FR-001
  and FR-014 say setup loses the lookup and never stops for it; a file
  shipped beside `step.sh` is missing only in a broken install, which the
  first spawn reports just as well.

## R3. What humanizer v4.0.0's §11, §19 and §25 are, and why the file needs them

- **Finding**: §11 is "passive voice and missing subjects", §19 "bold as
  decoration" (bold labels), §25 "writing about the document instead of
  its subject" (it names "was added to replace" as a tell). §18 is
  "avoiding is, are and has" (the "serves as"/"features" pattern).
- **Decision**: `humanize.md` covers §19 with examples (the Acceptance
  check and US2 count it as a strong tell), and §11 and §25 as one line
  each, so that FR-011's exceptions have a rule to qualify. FR-008–FR-010
  do not list them; FR-011, US2 scenario 2 and SC-004 need them.
- **Alternatives considered**: leaving them out and writing the
  exceptions as free-standing notes: an exception to a rule the file never
  states reads as noise, and §19 would go unflagged in the side by side.

## R4. The test layout for "missing" and "decoy"

- **Finding**: `tests/step/run.sh` builds a scratch skill
  (`$work/skill/feat`, with copies of the scripts and a stub
  `references/move.md`) and rewrites `$skill` as `@SKILL@` in every
  output. The step script under test is the copy, so its `SDIR` is the
  scratch skill.
- **Decision**: the scratch layout gains a stub
  `references/humanize.md`; the goldens print
  `prose rules: @SKILL@/references/humanize.md`. A "missing" case removes
  the stub and puts it back after its check. The decoy case writes a
  `humanize.md` under `TOP` (at `.apm/skills/feat/references/` and at the
  top level) and in a linked worktree, and checks the line still names
  `@SKILL@`, and that with the stub removed the decoy does not save the
  run (the one-line error names `@SKILL@`).
- **Finding**: the goldens `hum-feat7e-missing` and `hum-fix4-missing`
  are "a review report missing" cases, not "humanizer missing" ones; the
  humanizer-missing cases are the `one_line "$NOT_INSTALLED"` checks
  (`/feat` 7 medium and small, `/fix` 5, the worktree-only copy).
- **Decision**: FR-016's "`-missing` cases" are those `NOT_INSTALLED`
  checks; they become "`humanize.md` missing" checks. The two
  report-missing goldens only swap the line.
- The `HHOME` plumbing in `run()`/`new_case` exists only for the
  humanizer lookup; it goes with it.

## R5. Pattern ownership and licence

- **Finding**: upstream `LICENSE` is MIT, "Copyright (c) 2025 Siqi Chen";
  its own Source section credits Wikipedia's "Signs of AI writing"
  (WikiProject AI Cleanup; CC BY-SA).
- **Decision**: `humanize.md` ends with a `## Sources` section: one line
  crediting blader/humanizer v4.0.0 (link) and Wikipedia's "Signs of AI
  writing" (link, WikiProject AI Cleanup) as the sources of the patterns,
  then the MIT copyright line and permission notice as upstream states
  them (the notice is the licence's own text, which MIT requires be kept;
  it is not a passage of the skill). Every rule and every before/after
  example is written fresh, on logistics-like material (doc lines, commit
  messages, PR bodies), never adapted sentence by sentence from either
  source.
- **Alternatives considered**: no notice (the text is new): the spec
  (FR-013) and the brief ask for it; it costs a dozen lines.

## R6. The mentions that must go (SC-003)

`grep -ri humanizer` outside `specs/` and `CHANGELOG.md` today matches 33
files. Each is handled in plan.md's change list. Two need a call:

- `docs/develop/design-notes.md`'s third-party skill table has a
  `humanizer` row. **Decision**: delete the row; the table lists the
  third-party skills logistics runs, and SC-003 allows no other mention.
- `docs/use/configure/humanize-the-prose.md` links to blader/humanizer as
  the skill doing the work. **Decision**: the page describes logistics'
  own rules and links the file in the repo; the credit lives in
  `humanize.md` alone.

`docs/use/run/answer-a-gate.md` and `docs/use/configure/sizes-and-models.md`
(named in the brief) mention `humanize:` but not humanizer: no change.
`loads` is validated by `docs/diagrams/sizes.py` but rendered nowhere, so
`mise run diagrams` should regenerate `sizes.tsv` and the docs with no
diff; it still runs.

## R7. The side by side (US5)

- **Decision**: a one-off implement task. Pick 5 texts from past
  logistics PRs (`gh pr list --state merged`, `gh pr view`, `git log`): two
  PR bodies, two commit messages, one doc edit with its unchanged
  surroundings as the writing sample. Run each through the installed
  upstream skill in embedded mode, then, in a separate pass, through
  `humanize.md`. Record in `specs/027-vendor-humanize/side-by-side.md`: the
  original, both outputs, a table of strong tells (not X but Y, one-line
  closers, dashes, bold labels) flagged by each, and facts lost (none
  expected). A miss is fixed in `humanize.md` and the text rerun. The
  shipper carries the file into the PR body (a `<details>` block after the
  summary). Nothing is kept under `tests/` (Out of scope).
- **Alternatives considered**: a kept eval: rejected by the brief.

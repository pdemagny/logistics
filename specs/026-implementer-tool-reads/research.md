# Research: implementer tool reads and measure's split columns

No `NEEDS CLARIFICATION` was left in the Technical Context; each item
below is a decision the spec left open.

## R1. Where the read, edit and search rule sits in the prompt

- **Decision**: one new paragraph directly above the existing "Write files
  with Write or Edit, never through the shell …" paragraph of
  `.apm/agents/feat-implementer.agent.md`, and the "One turn" paragraph
  rewritten in place.
- **Rationale**: FR-006 asks for the rule next to the shell-write paragraph;
  a paragraph above it reads "how to read, search, run" then "how to
  write", and leaves that paragraph and its worktree-guard sentence
  byte-for-byte unchanged. "One turn" stays where it is (every mode reads
  it before its own mode section).
- **Alternatives considered**: merging both into the shell-write paragraph
  (would reword the kept paragraph, which FR-006 keeps); a new `**Tools**`
  heading (one more labelled block in a prompt read on every spawn, for
  the same text).

## R2. How the pilot's hypothesis and fallback are written

- **Decision**: the last two sentences of "One turn": the one-Bash-call
  sharing named as the pilot's hypothesis with its reason (a Read needs no
  auto-mode verdict, so it may run even when the Bash call beside it is
  rewritten by a hook and refused), then the fallback (every Bash call
  alone in its turn; only Read, Edit and Write batched).
- **Rationale**: FR-005 asks for it "in the rationale for whoever reworks
  it"; next to the rule it qualifies, the reworker finds both together.
  It names no hook product (FR-007): "a hook" rewrites the call.
- **Alternatives considered**: a code comment-like HTML comment (the model
  reads it anyway, and Hugo does not render agents); keeping it out of the
  prompt in the docs only (FR-005 asks for the prompt).

## R3. How git is named in the Bash rule

- **Decision** (the user's, at the design gate): "git as the conventions
  name it (plain `git` otherwise), one command per call", the wording
  `harness.md` already uses ("`git` here is the git the conventions
  name").
- **Rationale**: a project may require a git path for a reason (this
  repo's `/usr/bin/git` keeps the rtk hook's `rtk git` rewrite, which the
  worktree guard refuses, off its git calls), and the conventions the
  coordinator passes carry it; the prompt defers to them instead of
  dropping the rule. No shipped file hardcodes `/usr/bin/git` (checked with
  grep over `.apm`, `docs`, README.md), an absolute path is the workaround
  the brief rejected for search binaries ("path differs across systems"),
  and rebase mode's `git …` steps stay unchanged (FR-006), read the same
  way.
- **Alternatives considered**: hardcoded `/usr/bin/git` (an absolute path
  in a public package, FR-007); bare plain `git` (would override a
  project's required path, the user's objection).

## R4. Splitting the Bash classifier

- **Decision**: `bash_read(command) -> bool` becomes
  `bash_kind(command) -> "file_read" | "search" | None`, same prefix
  stripping (`_BASH_PREFIX`), same first-word rule; `READ_WORDS` becomes
  `FILE_READ_WORDS = ("cat", "head", "tail")` (plus `sed -n`) and
  `SEARCH_WORDS = ("grep", "rg", "find", "ls", "wc")`.
- **Rationale**: one pass, one function, the two sets disjoint, so a
  command counts in at most one column and the old total equals the sum of
  the new two (a check the implementer can run on old goldens).
- **Alternatives considered**: two predicates called twice (two scans of
  the same prefix); keeping `bash reads` as a third column (FR-008
  replaces it).

## R5. Cost per task

- **Decision**: `cost_task(spawns, weights, missing)` next to
  `calls_task`: over the same spawns (`a["tasks"]` truthy), the sum of
  `call_units` of their calls over the sum of their tasks;
  `share_or_none` gives `None` when no spawn lists an ID. Computed in
  `run_figures` only for `IMPLEMENTER`, medianed in `aggregate` through
  `TYPE_KEYS`, formatted with `funits` (the report's cost-unit format).
- **Rationale**: FR-010's "same filtered spawns" and "same weights": it
  reuses `call_units` (weights and the unweighted-model fallback, noted in
  `missing` once as today). A ratio of sums, like `calls/task`.
- **Alternatives considered**: mean of per-spawn ratios (differs from
  `calls/task`'s definition); USD per task (only when prices are given;
  units are always there).

## R6. Non-implementer `cost/task` cell

- **Decision**: in the normal, `--all` and `--session` tables, `cost/task`
  prints `-` for every type but the implementer (FR-010, US3-3); the
  `calls/task` cell stays blank for them, as today. In `--compare-since`,
  the `cost/task` row is printed only under the implementer, as the
  `calls/task` row is.
- **Rationale**: the spec says `-` in three places; changing the existing
  blank `calls/task` cell is outside the spec and would rewrite every
  golden's other rows. The compare view's gating follows "gated like
  `calls/task`".
- **Alternatives considered**: blank like `calls/task` (contradicts
  FR-010); `-` in both (changes `calls/task`, not asked). Recorded as
  assumption 2.

## R7. Fixtures

- **Decision**: extend `tests/measure/fixtures/tool-use/app/sess-tool-1`'s
  implementer `agent-t13.jsonl` (its report says `Tasks done: n/a`) with
  five Bash calls, one per model call: `cat SECRET-f`, `find . -name
  SECRET-y`, `awk '{print}' SECRET-f`, `nl SECRET-f`, `sed s/SECRET-a/b/
  SECRET-f`, each with its `tool_result`. The existing t11 (`rtk grep`
  after `cd … &&`, `sed -n`, `git status`) and t12 (3 and 2 task IDs) keep
  their roles.
- **Rationale**: one spawn proves three things at once: `cat` and `find`
  land in their columns, `awk`, `nl` and plain `sed` in neither (SC-002),
  and an ID-less spawn with more calls changes neither `calls/task` nor
  `cost/task` (SC-003). Every call in sess-tool-1 is 10 input + 10 output
  tokens on a sonnet model (60 × 3 = 180 units), so t11 + t12 give
  `cost/task` = 15 × 180 / 5 = 540.
- **Alternatives considered**: a new session fixture (more files, a new
  run that changes `tool-use-report` medians for no gain); putting the
  commands in t11 (changes `calls/task`).

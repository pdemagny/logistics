# Contract: the implementer's tool rules

Target text for `.apm/agents/feat-implementer.agent.md`. The implementer
may re-wrap lines to the file's width and tighten words; every rule below
must stay, and nothing else in the file changes but bug mode step 2's
"in one turn" (frontmatter, rebase mode,
the "Write files with Write or Edit …" paragraph, the report format).

## "One turn" (replaces lines 43-51)

> **One turn** (every mode). Send independent tool calls in one turn: any
> number of Read, Edit and Write calls, and at most one Bash call next to
> Read calls; two Bash calls never share a turn. Story mode: the first turn
> sends `git status --short` with, as Read calls, your skill's Spec Kit
> reads and the existing files on `story.sh`'s `files:` line (skip missing
> ones). Bug mode: `git status --short` with Read calls for the bug report,
> `assessment.md` and `speckit-bug-fix`'s `SKILL.md`, then the files it
> lists in the next turn, with the Spec Kit reads after that `SKILL.md`.
> Then, in both, batch the reads and searches before a task (one Bash call
> at most), the Edit and Write calls to different files and one task
> group's ticks. Fix and rebase mode: the first sentence only. One Bash call
> beside Reads is a pilot's hypothesis: a Read needs no auto-mode verdict,
> so it may run even when a hook rewrites the Bash call beside it and that
> call is refused. If those Reads are refused too, fall back: every Bash
> call alone in its turn, only Read, Edit and Write calls batched.

Covers FR-004 (tools named, at most one Bash next to Reads), FR-005
(hypothesis and fallback), US1-2, US1-3, US1-4.

## Read, edit, search, Bash (new paragraph, directly above "Write files with Write or Edit …")

> Read files with Read (`offset` and `limit` for a part), never `cat`,
> `head`, `tail` or `sed -n`; edit with Edit and Write, never an
> interpreter heredoc (`python3 -`), `cat >>` or `sed -i`. Search with Grep
> and Glob when they are in your tool list, else with plain `grep` or
> `find` in Bash, one search per call. Bash is otherwise only for the
> project's checks, the scripts you are told to run (`step.sh`, the trail
> script) and git as the conventions name it (plain `git` otherwise), one
> command per call.

Covers FR-001, FR-002, FR-003, US1-1, US1-5, US1-6. Names no rtk command
and no absolute binary path; git is the git the conventions name, as the
harness words it (FR-007, research R3).

## Bug mode step 2 (the one-turn pair)

Today: "Then, in one turn, `slug '<bug dir>' '<slug>' '<fix.md path>'` …
and `redact '<fix.md path>'`". Two Bash calls in one turn break the "One
turn" first sentence, so "in one turn" becomes "one call per turn" (or
"then, one after the other,"); the rest of the step (arguments, the
`ok` / `mismatch` handling, the uncounted redaction) stays word for word.

Covers FR-003's last clause, US1-8.

## Checks (by reading the file)

- The "Write files with Write or Edit, never through the shell …" paragraph
  is unchanged, and the new paragraph is the one right before it (FR-006).
- `git diff` of the file touches only the "One turn" paragraph and bug
  mode step 2's "in one turn", and adds the one paragraph; frontmatter and
  rebase mode lines are untouched.
- `grep -n 'rtk' .apm/agents/feat-implementer.agent.md` prints nothing,
  and the new paragraph names git as "git as the conventions name it
  (plain `git` otherwise)", words wrapped as the file needs; it adds no
  absolute binary path (FR-007).
- "Fix and rebase mode: the first sentence only" still holds with the
  longer first sentence: rebase mode runs one git command per call and
  sends no Bash call next to Reads it would batch, so the Bash-batching
  rule fits it unchanged; fix mode reads, edits and runs checks one per
  call, which fits too. The only mode that batched Bash calls was bug
  mode's step 2 (`slug` and `redact`), changed above (US1-8).

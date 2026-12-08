# Quickstart: validate implementer-tool-reads

Run from the worktree root.

## 1. Checks (SC-001)

```sh
mise run lint
mise run test:apm
mise run test:measure
```

All pass. `test:measure` covers the tool-use goldens of
[contracts/tool-use-output.md](contracts/tool-use-output.md), the
full-golden cases (their Tool use tables only changed) and the `docs` case
(the page names the three columns and no longer `bash reads/spawn`).

## 2. Only Tool use lines changed in the full goldens

```sh
git diff --stat tests/measure/expected
git diff -U0 tests/measure/expected
```

Every changed line in `report.txt`, `compare.txt`, `compare-empty.txt`,
`project.txt`, `all.txt`, `session.txt`, `weights.txt`,
`weights-prices.txt` and `left-out.txt` is a Tool use header or row.

## 3. The prompt (US1)

Read `.apm/agents/feat-implementer.agent.md` against
[contracts/implementer-tool-rules.md](contracts/implementer-tool-rules.md):
each rule is there, the "Write files with Write or Edit …" paragraph and
rebase mode are unchanged, git is named "as the conventions name it
(plain `git` otherwise)", and bug mode step 2 sends `slug` and `redact`
one per turn. Then

```sh
git diff .apm/agents/feat-implementer.agent.md
grep -n 'rtk' .apm/agents/feat-implementer.agent.md
```

shows only the two paragraphs and bug mode step 2's "in one turn"
changed, and the grep prints no match.

## 4. Baseline before merge (SC-004, manual)

On the maintainer's machine (real transcripts, read-only):

```sh
python3 .apm/skills/feat/scripts/measure.py --all --since 2026-11-20
```

Note, from the `/feat` total block's Tool use table, the implementer's
`cost/task`, `bash file reads/spawn`, `bash searches/spawn`, `calls/task`
and `refused/spawn`, and record them on issue #133.

## 5. Pilot and judgment after merge (SC-005, SC-006, manual)

After the first 2 runs: `measure --compare-since <merge date>` shows the
implementer's file reads down; the transcripts show whether Reads sent with
a rewritten Bash call were refused (if so, apply the prompt's fallback).
After 5 finished runs with a task-listing implementer spawn, judge with the
same command against the baseline on #133.

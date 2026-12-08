# Quickstart: validate the change

Run from the worktree root. Every command is offline except `test:apm`
(fetches with APM) and the side by side (reads past PRs with `gh`).

## 1. The offline tests (US1, US3, SC-001, SC-002)

```sh
mise run test:step       # prose rules: line in every hum-* block, decoy unused, missing → one line
mise run test:preflight  # humanize: on passes with no skill installed
mise run test:sizes      # fixture loads without humanizer
```

Expected: each prints its "all cases pass" line. In the step goldens, the
only diff against `main` is the swapped line:

```sh
/usr/bin/git diff --stat main -- tests/step/expected   # 16 files, 1 line each
```

## 2. Generated files and lint (US4, SC-005)

```sh
mise run diagrams
/usr/bin/git status --short   # no change under docs/img, sizes.tsv or docs/develop/workflow/_index.md beyond what was committed
mise run lint                 # shellcheck, sizes --check, /tiny ≤ 200 lines, harness.md word grep, plugin validate
mise run test:apm             # the APM install has feat/references/humanize.md
```

## 3. No trace left (US4, SC-003)

```sh
grep -rli humanizer . --exclude-dir=.git
```

Expected: only `.apm/skills/feat/references/humanize.md`, `CHANGELOG.md`,
files under `specs/` (history, this feature's artifacts and the brief).

## 4. The file itself (US2)

Read `.apm/skills/feat/references/humanize.md` against
[contracts/prose-rules.md](contracts/prose-rules.md): each section
present, each FR-011 exception written into its rule, none of FR-012's
items present, the Sources section with both credits and the MIT notice,
no passage copied from either source.

## 5. The side by side (US5, SC-004)

`specs/027-vendor-humanize/side-by-side.md` holds 5 texts from past logistics
PRs, each with the upstream skill's embedded-mode output and
`humanize.md`'s, a table of strong tells flagged by each, and a "facts
lost" line. Pass: every strong tell the upstream output fixed is fixed by
`humanize.md` too, and no fact is lost. The PR body carries the file.

## 6. A live run (optional, US1)

In a scratch project with `humanize: on` pushed and no humanizer in
`.claude/skills` or `~/.claude/skills` (move it aside), start `/tiny` on a
one-line doc change: setup passes and the prose rules are read from the
installed `feat/references/`.

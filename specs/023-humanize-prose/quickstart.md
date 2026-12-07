# Quickstart: validating humanize-prose

## Offline (CI and before every commit)

```sh
mise run diagrams            # regenerates sizes.tsv and the matrices; models.svg unchanged
git diff --stat docs/img     # expect nothing
mise run lint                # shellcheck, sizes.py --check, /tiny under 200 lines, harness words
mise run test:sizes          # variant rows and groups, the refusals (contracts/sizes.md)
mise run test:step           # every existing golden unchanged; the humanize cases (contracts/spawns.md)
mise run test:preflight      # the parse cases and the missing-skill stop (contracts/setting.md)
mise run test:tracker        # humanize: lines accepted, nested still refused
mise run test:state          # Humanize=on|off|other
mise run test:apm            # asserts .claude/skills/humanizer/SKILL.md lands (research R10)
```

Expected: all pass; `git diff tests/step/expected` shows only new files.

## Manual sample run (recorded in the PR)

Prerequisites: a scratch project with Spec Kit and logistics installed,
`humanizer` installed (`npx -y skills@1.7.6 add
https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a
claude-code -g -y`), and `CLAUDE.md` saying dashes are allowed in docs.

1. Commit and push `.logistics.yml` with `humanize: on`.
2. `/feat` a small brief whose change edits a docs page. Expect: setup
   shows `Humanize on (from origin/<default>:.logistics.yml)`; the phase 7
   reviewer `7c+7d+7e+7f` carries a `skill humanizer:` line; the gate
   lists `W` findings from `Prose (7f)`, each at a changed line; after the
   fixes, `git diff` touches no line outside the change; the shipper
   spawn is sonnet · medium; the PR body and commits show none of
   humanizer's section A patterns; the docs keep their dashes.
3. `/fix` a medium bug: phase 4 spawns a separate `4e` reviewer.
4. `/tiny` a README typo with humanize on: it loads humanizer and runs it
   on the edit, the commit and the PR body.
5. Remove humanizer and start `/feat`, `/fix` and `/tiny` again: each
   stops with the install line before any worktree or spawn.
6. Set `humanize: off` (or delete the line): the spawns, models and the
   state file are as before this feature; nothing mentions humanizer.

---
title: Tests and lint
weight: 30
---

# Tests and lint

**For**: contributors about to open a pull request. It answers which checks must pass and what else the pull request needs.

## The checks

These pass before you open a pull request. The `check` workflow runs the
same on every pull request.

- `mise run lint`: `shellcheck` on `install.sh`, the scripts and their bash
  tests, `actionlint` on the workflows, the Python syntax checks, the drift
  check of the generated size tables, the plugin validation, and the greps
  that keep each rule in the one file that owns it.
- `mise run test:apm`: installs this checkout with APM into a scratch
  directory and checks what landed.
- The offline tests, one task per script: `mise run test:tracker`,
  `mise run test:spec-number`, `mise run test:story`,
  `mise run test:state`, `mise run test:sizes`, `mise run test:step`,
  `mise run test:ship`, `mise run test:preflight`, `mise run test:trail`,
  `mise run test:base-check`, `mise run test:secret-scan` and `mise run test:measure`.

`mise tasks` lists them all.

## The pull request

- For a change to a skill or agent prompt, run it on a scratch project and
  say in the PR what you ran and what happened. There is no automated test
  for prompts.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org)
  (`type(scope): short message`), one logical change per commit.
  [CHANGELOG.md](https://github.com/pdemagny/logistics/blob/main/CHANGELOG.md)
  is generated from them: `feat` and `fix` subjects become its entries, so
  write those for users. A `!` after the type (`feat!:`) marks a breaking
  change.
- The PR says `Closes #N` for its issue.

By contributing, you agree that your contribution is licensed under the
[MIT License](https://github.com/pdemagny/logistics/blob/main/LICENSE).

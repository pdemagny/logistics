---
title: Updating and uninstalling
weight: 60
---

# Updating and uninstalling

**For**: anyone who has logistics installed. It answers how to move to a newer version and how to remove it.

## Updating

- APM: `apm update -g`. Plugin: `/plugin update logistics`. Clone:
  `git pull` (with `--copy`, rerun `./install.sh --copy`; each rerun moves
  the previous copies to the backups dir).
- Third-party skills installed with the skills CLI: `npx skills update -g`.
- Spec Kit: upgrade the CLI, then rerun `specify init --here --integration
  claude --force` in each project to refresh its templates and skills.

To stay on a release rather than the latest `main`, install its tag
([Installing logistics](../start/install.md#1-install-the-skills-and-agents)).

## Uninstalling

APM: `apm uninstall -g pdemagny/logistics`. Plugin: `/plugin uninstall
logistics`. Clone:

```sh
./install.sh uninstall               # or --target <dir>
```

Removes only the links that point into this repo. Copies are listed as
`kept` for you to remove; backups in `~/.claude/logistics-backups/` are
left as they are. Third-party skills stay: `npx skills remove <name>
--global` if you no longer want them.

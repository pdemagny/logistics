---
title: Distribution and releases
weight: 40
---

# Distribution and releases

**For**: contributors and maintainers. It answers how logistics reaches its users and how a release is made.

## Three installers, one source

The skills and agents are distributed three ways, for Claude Code only,
from one copy in APM's layout:

- an APM package (`apm.yml`), the only installer that also installs the
  third-party skills;
- a Claude Code plugin (`.claude-plugin/`). Its `agents` list is explicit,
  so adding or removing an agent means listing it in
  `.claude-plugin/plugin.json`;
- `install.sh`, symlinks for development (`mise run dev:install`).

Why it is built this way is in
[Design notes](../design-notes.md#distribution-one-source-three-installers).

## Third-party skills

Adding or removing a third-party skill touches every place that lists them:

- `dependencies` in `apm.yml`;
- `deps` in `install.sh`;
- the `npx skills add` line and its table in
  [Installing logistics](../../use/start/install.md#2-the-third-party-skills);
- the agent's `skills:` (or the lens in `feat-code-reviewer.md`);
- `loads` in `sizes.json`;
- for a lens skill, the lens list and install line in `preflight.sh`.

## Releases

[release-please](https://github.com/googleapis/release-please) keeps a
release pull request open with the next version and its CHANGELOG section,
from the commits merged since the last release. Merging it (maintainer
only) bumps the versions in `apm.yml`, `.claude-plugin/plugin.json`, the
README and the install page (each marked for it), tags the release and
publishes it on GitHub.

Never edit those versions or `.release-please-manifest.json` by hand.
Plugin users stay on the version they have until it changes. CHANGELOG.md
is generated from the commit messages, so it isn't edited by hand either.

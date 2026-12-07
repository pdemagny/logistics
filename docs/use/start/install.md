---
title: Installing logistics
weight: 10
aliases: [/docs/install/]
---

# Installing logistics

**For**: anyone setting logistics up for the first time. It answers what you need, how to install it and how to prepare each project.

Claude Code only. There are three ways to install; the design behind them
is in [Design notes](../../develop/design-notes.md#distribution-one-source-three-installers).

## Prerequisites

| Tool                            | Why                                                                                   | Install                                         |
| ------------------------------- | ------------------------------------------------------------------------------------- | ----------------------------------------------- |
| Claude Code (tested on 2.1.308) | runs `/feat` and its agents; older versions may ignore an agent's `effort` or `skills` | <https://code.claude.com/docs/en/setup>         |
| git ≥ 2.44                      | branches, worktrees, diffs; `rebase` moves runs, and the ship step renumbers with `rebase --autosquash` | your package manager                            |
| GitHub CLI `gh`, logged in      | the run pushes the branch and opens the PR; `rebase` lists your conflicting PRs and pushes with `--force-with-lease`; board tracking needs the `project` scope ([Board tracking](../configure/board-tracking.md)) | <https://cli.github.com>, then `gh auth login`  |
| Spec Kit CLI `specify`          | `/feat`'s spec, plan, tasks and code steps are Spec Kit skills; `/tiny` doesn't need it | `uv tool install specify-cli`                   |
| Spec Kit bug extension, `/fix` only (tested with bug 1.0.1 and 1.0.2) | `/fix`'s assess, fix and test steps are its skills       | `specify extension add bug` in each project     |
| APM (`apm`) or Node.js (`npx`)  | APM installs everything; `npx` installs the third-party skills for the other two ways | `uv tool install apm-cli`; <https://nodejs.org> |
| Python 3.11 or later, for `measure.py` only | measures what your runs cost ([Measuring what a run costs](../configure/measure-your-runs.md)); nothing else needs it | your package manager; <https://www.python.org> |

`uv tool install` puts commands in `~/.local/bin`; if `apm` or `specify`
isn't found afterwards, run `uv tool update-shell` and open a new shell.

In a clone of this repo, `mise install` installs all of these except git
and the bug extension (plus the linters) at the versions the release was
tested with; see [`mise.toml`](https://github.com/pdemagny/logistics/blob/main/mise.toml).

The workflow uses Opus and Sonnet, and Haiku to ship (Sonnet with
`humanize: on`, [Humanizing the prose](../configure/humanize-the-prose.md)).
Your plan must give access to them; if one isn't available, change it in
`sizes.tsv` ([Sizes and models](../configure/sizes-and-models.md#changing-a-model-or-effort)).

## 1. Install the skills and agents

Pick one of three ways. Use only one: two would load the workflow twice.

### With APM (recommended: dependencies included)

[APM](https://microsoft.github.io/apm/) (Microsoft's Agent Package Manager)
installs the skills, the agents and the third-party skills they use, in
one command:

```sh
uv tool install apm-cli          # or: pipx install apm-cli
apm install -g pdemagny/logistics -t claude
```

`-g` installs for your user (all projects) into `~/.claude/`. Without it,
inside a project, it installs there only and adds `apm.yml`,
`apm.lock.yaml` and `apm_modules/` to the project.

This installs the latest `main`. To stay on a release instead, name its tag
([releases](https://github.com/pdemagny/logistics/releases)); running it
again with another tag, or none, moves you:

<!-- x-release-please-start-version -->
```sh
apm install -g pdemagny/logistics#v1.1.0 -t claude
```
<!-- x-release-please-end -->

### As a Claude Code plugin

In Claude Code:

```
/plugin install logistics --marketplace pdemagny/logistics
```

or from a shell, `claude plugin install logistics --marketplace
pdemagny/logistics`. On Claude Code before 2.1.275, use two commands:

```sh
claude plugin marketplace add pdemagny/logistics
claude plugin install logistics@logistics
```

Plugins name everything after the plugin: the commands become
`/logistics:feat`, `/logistics:brief`, `/logistics:fix` and
`/logistics:tiny`, and the agents take the same `logistics:` prefix. The
skills handle both names. A plugin can't install the third-party skills,
so add them with the [skills CLI](https://github.com/vercel-labs/skills):

```sh
npx -y skills@1.7.6 add https://github.com/addyosmani/agent-skills/tree/0.6.13/skills -s interview-me security-and-hardening performance-optimization -a claude-code -g -y
```

and, only for projects with `humanize: on` ([Humanizing the
prose](../configure/humanize-the-prose.md)):

```sh
npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y
```

Update with `/plugin update logistics`.

### From a clone (to work on the workflow)

```sh
git clone https://github.com/pdemagny/logistics
cd logistics
./install.sh             # symlinks into ~/.claude, so edits apply at once
./install.sh deps        # the third-party skills (skills CLI)
```

`--copy` copies instead of linking; `--target ~/proj/.claude` installs for
one project (pass it again to `check`, `uninstall` and any rerun). Anything
already at a destination that isn't a link into this repo (for example an
older hand-written `feat` skill) is moved to
`~/.claude/logistics-backups/<name>.<timestamp>` first, never deleted.
Backups stay out of `skills/` and `agents/`, where Claude Code would load
them as a second skill or agent.

Restart Claude Code (or start a new session) after any of the three, then
[check your setup](check-your-setup.md).

## 2. The third-party skills

| Skill                      | Source                                                                | Used by                                                     |
| -------------------------- | --------------------------------------------------------------------- | ----------------------------------------------------------- |
| `interview-me`             | [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills) | `/brief`'s interview                                        |
| `security-and-hardening`   | addyosmani/agent-skills                                               | the security review of the design and of the code           |
| `performance-optimization` | addyosmani/agent-skills                                               | the performance review of the code                          |
| `humanizer`                | [blader/humanizer](https://github.com/blader/humanizer) (v4.0.0)      | the prose review of the code, the ship step and `/tiny`, only with `humanize: on` ([Humanizing the prose](../configure/humanize-the-prose.md)) |

They are declared in `apm.yml` (APM installs them) and in `install.sh`
(`./install.sh deps`).

The agents read these skills by path rather than through the Skill tool.
At setup `/feat` and `/fix` look for each in `<project>/.claude/skills/`,
then in `~/.claude/skills/`; a skill only a plugin provides is not found.
Setup stops when `security-and-hardening` or `performance-optimization` is
missing (except on `rebase`), naming it with the install line above;
when `humanizer` is missing in a project with `humanize: on` (`/tiny`
too; off, nothing looks for it); and when an allowed Spec Kit hook's skill
can't be found: install it, or set the hook to `enabled: false` in
`.specify/extensions.yml`.

Three more checklists are built into the code reviewer instead of being
installed: the standards and spec review (from Matt Pocock's
`code-review`), the over-engineering review (from the pre-v5
`ponytail-review`) and the readability review (from Addy Osmani's
`code-simplification`). All MIT, credited in the agent and the README.

## 3. Set up Spec Kit in each project

Once per project that will use `/feat`, with the Claude integration:

```sh
cd ~/your-project
specify init --here --integration claude
```

In a directory that already has files it asks to confirm (`y`). This adds
`.specify/` and the `speckit-*` skills in `.claude/skills/` (`/brief`
doesn't need them). The workflow uses `speckit-specify`,
`speckit-clarify`, `speckit-plan`, `speckit-tasks`, `speckit-analyze` and
`speckit-implement`. Writing a constitution (`/speckit-constitution`) is
optional but makes the plan's constitution check meaningful.

For `/fix`, also add Spec Kit's bundled bug extension (no network needed):

```sh
specify extension add bug
```

It adds `speckit-bug-assess`, `speckit-bug-fix` and `speckit-bug-test`;
`/fix` stops at setup and names this command when any of the three is
missing (a deliberate change: the extension directory alone, or one of
the skills, no longer passes). `/brief` and `/feat` don't need it.

## 4. Wait for each agent (optional)

By default `/feat` and `/fix` start their agents in the background, and
the session spends a model call waiting for each one (interactive
sessions). With Claude Code's fork mode off, each agent runs in the
foreground instead and returns its report directly: one model call less
per agent. Add this to a settings file:

```json
{ "env": { "CLAUDE_CODE_FORK_SUBAGENT": "0" } }
```

Where to put it:
- `<repo>/.claude/settings.local.json` (recommended): just you, just that
  repo, not committed.
- `~/.claude/settings.json`: every project; plain sessions change too, and
  the `fork` agent type goes away.
- Not `.logistics.yml`: it is committed and shared, and this is personal.

Setting it to `1` keeps background agents and hides the note setup prints
about it.

The trade-off: while an agent runs, a message you type waits. **Esc kills
the running agent** (it returns no report; the run makes its usual next
call and never starts that agent again on its own). Ctrl+B moves the
agent to the background and the run continues the async way.
`install.sh check` sees the value only from a Claude Code session
([Checking your setup](check-your-setup.md)).
[`measure.py`](../configure/measure-your-runs.md) shows the effect as
`text only after a spawn`.

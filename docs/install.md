---
title: Install
weight: 10
---

# Installing logistics

Claude Code only. Three ways to install; the design behind them:
[design.md](design.md#distribution-one-source-three-installers).

## Prerequisites

| Tool                            | Why                                                                                   | Install                                         |
| ------------------------------- | ------------------------------------------------------------------------------------- | ----------------------------------------------- |
| Claude Code (tested on 2.1.308) | runs `/feat` and its agents; older versions may ignore subagent `effort` or `skills`  | <https://code.claude.com/docs/en/setup>         |
| git ≥ 2.44                      | branches, worktrees, diffs; moves runs with `rebase`, phase 8 renumbers with `rebase --autosquash` | your package manager                            |
| GitHub CLI `gh`, logged in      | phase 8 pushes and opens the PR; `rebase` lists your conflicting PRs and pushes with `--force-with-lease`; board tracking needs the `project` scope ([section 5](#5-board-tracking-optional)) | <https://cli.github.com>, then `gh auth login`  |
| Spec Kit CLI `specify`          | phases 2–6 are Spec Kit skills; `/tiny` doesn't need it                               | `uv tool install specify-cli`                   |
| Spec Kit bug extension, `/fix` only (tested with bug 1.0.1 and 1.0.2) | `/fix`'s assess, fix and test phases are its skills       | `specify extension add bug` in each project     |
| APM (`apm`) or Node.js (`npx`)  | APM installs everything; `npx` installs the third-party skills for the other two ways | `uv tool install apm-cli`; <https://nodejs.org> |
| Python 3.11 or later, for `measure.py` only | measures what your runs cost ([measure.md](measure.md)); nothing else needs it | your package manager; <https://www.python.org> |

`uv tool install` puts commands in `~/.local/bin`; if `apm` or `specify`
isn't found afterwards, run `uv tool update-shell` and open a new shell.

In a clone of this repo, `mise install` installs all of these except git
and the bug extension (plus the linters) at the versions the release was
tested with; see [`mise.toml`](https://github.com/pdemagny/logistics/blob/main/mise.toml).

The workflow uses Opus and Sonnet, and Haiku to ship (Sonnet with
`humanize: on`, [section 8](#8-humanize-the-prose-optional)). Your plan must give
access to them; if one isn't available, change it in `sizes.tsv` (see [usage.md](usage.md#tuning)).

## 1. Install the skills and agents

Pick one of three ways. Use only one: two would load the workflow twice.

### With APM (recommended: dependencies included)

[APM](https://microsoft.github.io/apm/) (Microsoft's Agent Package Manager)
installs the 3 skills, the 9 agents and the 4 third-party skills they use,
in one command:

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
`/logistics:feat`, `/logistics:brief` and `/logistics:fix`, the agents
`logistics:feat-planner` and so on. The skills handle both names. A plugin
can't install the third-party skills, so add them with the [skills
CLI](https://github.com/vercel-labs/skills):

```sh
npx -y skills@1.7.6 add https://github.com/addyosmani/agent-skills/tree/0.6.13/skills -s interview-me security-and-hardening performance-optimization -a claude-code -g -y
```

and, only for projects with `humanize: on` ([section
8](#8-humanize-the-prose-optional)):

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
one project (pass it again to `check`, `uninstall` and any rerun). Anything already at a destination that isn't a link into this
repo (for example an older hand-written `feat` skill) is moved to
`~/.claude/logistics-backups/<name>.<timestamp>` first, never deleted.
Backups stay out of `skills/` and `agents/`, where Claude Code would load
them as a second skill or agent.

Restart Claude Code (or start a new session) after any of the three.

## 2. The third-party skills

| Skill                      | Source                                                                | Used by                                                     |
| -------------------------- | --------------------------------------------------------------------- | ----------------------------------------------------------- |
| `interview-me`             | [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills) | `/brief` (phase 1)                                          |
| `security-and-hardening`   | addyosmani/agent-skills                                               | `feat-design-reviewer` lens 4a, `feat-code-reviewer` lens 7b |
| `performance-optimization` | addyosmani/agent-skills                                               | `feat-code-reviewer` lens 7c                                |
| `humanizer`                | [blader/humanizer](https://github.com/blader/humanizer) (v4.0.0)      | `feat-code-reviewer` lens 7f, `feat-shipper`, `/tiny`, only with `humanize: on` ([section 8](#8-humanize-the-prose-optional)) |

They are declared in `apm.yml` (APM installs them) and in `install.sh`
(`./install.sh deps`).

The agents read these skills by path rather than through the Skill tool.
At setup `/feat` and `/fix` look for each in `<project>/.claude/skills/`,
then in `~/.claude/skills/`; a skill only a plugin provides is not found.
Setup stops when `security-and-hardening` or `performance-optimization` is
missing (except on `rebase`), naming it with the install line above,
when `humanizer` is missing in a project with `humanize: on` (`/tiny`
too; off, nothing looks for it), and when an allowed Spec Kit hook's skill can't be found: install it, or set
the hook to `enabled: false` in `.specify/extensions.yml`.

Three more checklists are built into `feat-code-reviewer` instead of being
installed: the standards and spec review of lens 7a (from Matt Pocock's
`code-review`), the over-engineering review of lens 7d (from the pre-v5
`ponytail-review`) and the readability review of lens 7e (from Addy
Osmani's `code-simplification`). All MIT, credited in the agent and the
README.

## 3. Set up Spec Kit in each project

Once per project that will use `/feat`, with the Claude integration:

```sh
cd ~/your-project
specify init --here --integration claude
```

In a directory that already has files it asks to confirm (`y`). This adds
`.specify/` and the `speckit-*` skills in `.claude/skills/`
(`/brief` doesn't need them). The workflow uses `speckit-specify`, `speckit-clarify`, `speckit-plan`,
`speckit-tasks`, `speckit-analyze` and `speckit-implement`. Writing a
constitution (`/speckit-constitution`) is optional but makes phase 3's
constitution check meaningful.

For `/fix`, also add Spec Kit's bundled bug extension (no network needed):

```sh
specify extension add bug
```

It adds `speckit-bug-assess`, `speckit-bug-fix` and `speckit-bug-test`;
`/fix` stops at setup and names this command when any of the three is
missing (a deliberate change: the extension directory alone, or one of
the skills, no longer passes).
`/brief` and `/feat` don't need it.

## 4. Check

```sh
git clone https://github.com/pdemagny/logistics
./logistics/install.sh check ~/your-project
```

It only reads, and works whichever way you installed. Each `MISSING` line
says how to fix it; without a project dir, the Spec Kit lines say
`skipped`. Exit code 0 means ready.

It also says whether Python 3.11 or later is there. Only
[`measure.py`](measure.md) needs it, so the line is a note that never
changes the exit code: `note python3 3.11 or later not found (needed by
measure.py only: docs/measure.md)`.

It also reports `CLAUDE_CODE_FORK_SUBAGENT`: `ok` when it is `0`, else a
`note` that never changes the exit code and never prints the value. Claude
Code sets the variable from its settings in its own sessions only, so run
the check from one (`! ./install.sh check`) to see it
([section 6](#6-wait-for-agents-optional)).

With a project dir it also lists the bug extension's skills. They are
needed by `/fix` only, so neither of these lines changes the exit code:
- `note skill <name> (needed by /fix only: specify extension add bug)`:
  the skill is not installed;
- `warn <name> differs from the names /fix was tested with (bug 1.0.1 and 1.0.2)`:
  an installed skill lacks a section heading or verdict word `/fix`
  relies on, usually a newer extension. `/fix` may still work; its assessor
  reports a missing section as an error.

## 5. Board tracking (optional)

`/brief` and `/feat` can move a brief's issue across a GitHub Projects
board: Brief when the brief is written, In progress while it is built, In
review from the code review on (`/fix` moves a bug's issue the same way:
[workflow.md](workflow.md#board-moments); `/tiny` the issue it is given or
creates from its tiny brief: [workflow.md](workflow.md#tiny)). Which moment sets which status:
[workflow.md](workflow.md#board-tracking). It is off unless the repo has a
`.logistics.yml` at its root with a `tracker:` section:

```yaml
tracker:
  provider: github            # only value accepted
  project: https://github.com/users/<login>/projects/<number>   # or /orgs/<org>/...
  statuses:                   # option names of the board's Status field, exact case
    brief: Brief
    building: In progress
    review: In review
```

Exactly this shape: comments and quoted values are fine, other keys
(but a `gates:` section, [section 7](#7-configure-the-gates-optional), and
a `humanize:` line, [section 8](#8-humanize-the-prose-optional)) or
indents are refused. Commit and push it: `/feat` builds in a worktree
branched from `origin/<default>`, which only sees what is pushed (without it
the run says so and skips its moves).

Then give `gh` (tested on 2.103.3) the `project` scope:

```sh
gh auth refresh -s project
```

That scope is broad: it grants read and write on every Projects board your
account can reach, not just this one. Without a `tracker:` section, nothing calls `gh`
for a board and the scope isn't needed.

On the board, in its workflows:
- **Enable "Item closed"** (sets Done). Merging the PR closes the issue and
  this moves the card. Without it, cards stop at In review and you move
  them to Done by hand.
- **Check what "Pull request linked to issue" sets.** It fires when phase 8
  opens the PR (`Closes #N`) and could move the card back from In review;
  turn it off or point it at In review. It also fires when a release PR
  built from commits (release-please) copies a `Closes #N` footer, and
  moves the closed card from Done back to In review: the shipper keeps
  closing keywords in the PR body for that reason, so keep them out of
  the commits you write by hand too.

**`feat` and `bug` labels in the repo.** The issues `/fix` creates are
labelled `bug` (one of GitHub's default labels); those `/brief` and `/tiny`
create take the label their brief's `Kind:` line names: `feat` (also when
the line is missing), `bug`, or none for `none` (a refactor or docs change
from `/tiny`). If the repo has no such label, the issue is created without
it and the run says so; create the labels (`gh label create feat`, `gh
label create bug`) to keep issues labelled.

**Repos you didn't write.** A repo's `.logistics.yml` and a brief's
`Issue:` line decide where the writes go: they can point at any board your
account can edit and add any issue you can read to it. Each run starts by
printing the board it will write to (`tracker: ok users/<login>/projects/<n>
...`); on a repo you didn't write, check that line before going on. The
same file can soften that repo's size gates (never a safety reason:
[section 7](#7-configure-the-gates-optional)); setup shows the gates in
force and where they come from (`Gates in force (from
origin/<default>:.logistics.yml): …`): check that line as you check the
tracker line.

## 6. Wait for agents (optional)

By default `/feat` and `/fix` spawn agents in the background and the
coordinator spends a model call waiting for each one (interactive
sessions). With Claude Code's fork mode off, the coordinators pass
`run_in_background: false`, so a spawn blocks and returns the report: one
model call less per agent spawn. Add this to a settings file:

```json
{ "env": { "CLAUDE_CODE_FORK_SUBAGENT": "0" } }
```

Where to put it:
- `<repo>/.claude/settings.local.json` (recommended): just you, just that
  repo, not committed.
- `~/.claude/settings.json`: every project; plain sessions change too, and
  the `fork` agent type goes away.
- Not `.logistics.yml`: it is committed and shared, and this is personal.

Setting it to `1` keeps background spawns and hides the setup note.

The trade-off: while an agent runs, a message you type waits. **Esc kills
the running agent** (it returns no report; the coordinator makes its usual
next call and never spawns it again on its own). Ctrl+B moves the agent to
the background and the run continues the async way. `install.sh check` sees
the value only from a Claude Code session ([section 4](#4-check)).
[`measure.py`](measure.md) shows the effect as `text only after a spawn`.

## 7. Configure the gates (optional)

By default a run's size decides where `/feat` and `/fix` stop for you (a
large feature stops after the plan, the design review, the tasks, each
story and the code review). A `gates:` section in the same
`.logistics.yml`, with or without `tracker:`, changes that per phase,
for every size or per size:

```yaml
gates:
  feat:
    3: hard                          # always stop after the plan
    6: { large: soft }               # no stop between stories on large
    4: { small: hard, large: soft }  # medium stays auto
  fix:
    1: "soft"                        # every size
```

Values are `soft`, `hard` or `auto` (the size's default); `/feat` 2–7 and
`/fix` 1–4 are settable, ship is not. `soft` lifts only the stop the size
adds: a finding that needs you, a security finding or any other safety
reason still stops the run. Comments and quoted values are fine; anything
else is refused with its line, and the run stops before it starts.

Commit and push it: setup reads it from `origin/<default>`, shows the
gates in force, and the run keeps them to its end (an edit takes effect on
the next run). What each setting changes, gate by gate:
[workflow.md](workflow.md#configuring-the-gates).

## 8. Humanize the prose (optional)

The prose a run writes into a project can read like AI wrote it:
not-X-but-Y contrasts, forced triads, one-line closers, inflated words.
[humanizer](https://github.com/blader/humanizer) (v4.0.0) is a skill that
lists those patterns and rewrites text without them. A project turns it on
with one top-level key in the same `.logistics.yml`, beside `tracker:` and
`gates:` or alone:

```yaml
humanize: on
```

`on` in any case, quoted or not, with a `# comment` after it if you like;
the key missing, or any other value, is off. Nested under another key it
is refused like any unknown key, and the run stops before it starts.

What it changes, when on:
- `/feat` phase 7 gains lens 7f (Prose) in the same reviewer as lens 7e,
  with no extra spawn. It reviews only the prose the run added or changed
  in the project's documentation (the changed lines and the sections
  around them), and its findings are fixed with the others.
- `/fix` phase 4 gains reviewer 4e (lens 7f): in the one reviewer at
  small, a reviewer of its own at medium and large.
- The shipper (`/feat` phase 8, `/fix` phase 5) runs on Sonnet instead of
  Haiku and passes the text it writes itself (doc entries, commit
  messages, the PR summary) through humanizer.
- `/tiny` loads humanizer and runs its doc edits, commit message and PR
  body through it before rereading them.

What it never touches: `spec.md`, `plan.md`, `tasks.md`, briefs,
capability maps, reports, state files, the bug trail, the issue body built
from a brief, code, code comments and strings in code, and existing text
the run did not change. Only humanizer's embedded mode is used (it returns
the rewritten text); never its file mode, which rewrites a whole file.

The cost: humanizer is about 8k tokens, read by the phase 7 reviewer that
holds lens 7f and by the shipper; the shipper moves from Haiku to Sonnet;
`/fix` at medium and large spawns one more Sonnet reviewer. Off, none of
this happens: no spawn, line, token or file read, and nothing checks
whether humanizer is installed.

Commit and push it: setup reads the value from `origin/<default>`, shows
`Humanize on (from origin/<default>:.logistics.yml)`, and the run keeps it
to its end (an edit takes effect on the next run).

Install humanizer with the skills CLI, the sure route:

```sh
npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y
```

(`./install.sh deps` in a clone runs the same line.) Setup looks for
`humanizer/SKILL.md` in the main checkout's `.claude/skills/` and in
`~/.claude/skills/` only, never in a copy inside the run's worktree, so a
branch can't change the text the agents follow. With humanize on and
humanizer not found, `/feat`, `/fix` and `/tiny` stop before they start
and print that line. A humanizer installed only as a Claude Code plugin
(humanizer's own plugin route) is not found by `/feat` and `/fix`;
`/tiny` loads humanizer with its `Skill` tool, which does see a plugin's
skills, so it runs while the other two stop. APM installs it as a skill
with logistics in a project scope install; a user scope install (`apm
install -g`) may land it as a plugin instead, with the same result: then
use the npx line.

Your conventions win. The lens, the shipper and `/tiny` follow the
project's `CLAUDE.md`, `AGENTS.md` and the docs they point to over
humanizer's rules (a project that allows dashes keeps its dashes), and
give humanizer the unchanged text around each edit as its writing sample;
a new file follows the conventions alone.

## Updating

- APM: `apm update -g`. Plugin: `/plugin update logistics`. Clone:
  `git pull` (with `--copy`, rerun `./install.sh --copy`; each rerun moves
  the previous copies to the backups dir).
- Third-party skills installed with the skills CLI: `npx skills update -g`.
- Spec Kit: upgrade the CLI, then rerun `specify init --here --integration
  claude --force` in each project to refresh its templates and skills.

## Uninstalling

APM: `apm uninstall -g pdemagny/logistics`. Plugin: `/plugin uninstall
logistics`. Clone:

```sh
./install.sh uninstall               # or --target <dir>
```

Removes only the links that point into this repo. Copies are listed as
`kept` for you to remove; backups in `~/.claude/logistics-backups/` are
left as they are. Third-party skills stay: `npx skills
remove <name> --global` if you no longer want them.

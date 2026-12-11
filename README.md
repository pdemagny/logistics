# logistics

[![Release](https://img.shields.io/github/v/release/pdemagny/logistics)](https://github.com/pdemagny/logistics/releases/latest)
[![check](https://github.com/pdemagny/logistics/actions/workflows/check.yml/badge.svg)](https://github.com/pdemagny/logistics/actions/workflows/check.yml)
[![docs](https://github.com/pdemagny/logistics/actions/workflows/docs.yml/badge.svg)](https://pdemagny.github.io/logistics/)
[![License: MIT](https://img.shields.io/github/license/pdemagny/logistics)](https://github.com/pdemagny/logistics/blob/main/LICENSE)
[![Claude Code plugin](https://img.shields.io/badge/Claude_Code-plugin-D97757)](https://pdemagny.github.io/logistics/use/start/install/)
[![Built on Spec Kit](https://img.shields.io/badge/built_on-Spec_Kit-6e40c9)](https://github.com/github/spec-kit)

### From idea to merge-ready PR on autopilot: an AI engineering team in your terminal, with spec-driven planning, right-sized models and smart gates that only stop you when it matters.

logistics is a set of Claude Code skills and agents, built on [Spec Kit](https://github.com/github/spec-kit).

## What it does for you

- **[Interviews you before it writes a line](docs/use/start/first-feature.md)**, so the build starts from what you meant.
- **[Writes the spec, plan, stories and tasks so you don't have to](docs/use/run/build-a-feature.md)**, then the code, one story at a time.
- **[Sends a swarm of specialised reviewers after your design and your code](docs/use/run/answer-a-gate.md)**: security, cost, correctness, performance, readability.
- **[Right-sizes every model](docs/use/configure/sizes-and-models.md)**: Sonnet for most of a small feature, Opus where a large one needs it.
- **[Stops you only when it matters, and never merges for you](docs/use/configure/gates.md)**.
- **[Keeps your PR on top of main](docs/use/run/when-main-moves.md)**, and stops only for a conflict that changes behaviour.
- **[Has a second agent check every bug fix](docs/use/run/fix-a-bug.md)** before it opens the PR.
- **[Tells you what each run cost](docs/use/configure/measure-your-runs.md)**, in tokens and time, from your transcripts.
- **[Handles a typo in one session](docs/use/run/tiny-change.md)**, with no pipeline for work too small to need one.
- **[Moves your issue across your board](docs/use/configure/board-tracking.md)** as the run goes.

## How it does it

- **Agentic multi-agent orchestration**: a thin coordinator skill spawns a specialised subagent for each phase and never reads your code itself.
- **Spec-driven development** on GitHub's Spec Kit: spec, plan and tasks are written and cross-checked before the first line of code.
- **Context engineering**: each phase starts in a fresh context window holding only what it needs, and the interview stays out of the build.
- **Dynamic model routing**: Opus, Sonnet or Haiku, and a reasoning effort, for every phase, picked from the feature's size.
- **Parallel LLM-as-a-judge review**: security, cost and fit reviewers on the design; correctness, security, performance, over-engineering and readability on the code; their findings merged into one list.
- **Fresh-eyes reviewers** after the Elephant-Goldfish model: agents that never saw your conversation read the brief and the design cold.
- **Human-in-the-loop gates**: it stops only for the calls that are yours, and never merges.
- **Deterministic control plane**: gates, merge rules and model choice live in an idempotent Bash script, not in a prompt.
- **Structured outputs**: every agent ends with a fixed report format that the script parses and checks; a report that doesn't parse is written again.
- **Git worktree isolation**: every run builds on its own branch and worktree, so your checkout stays untouched.
- **Autonomous rebase**: when main moves, the run moves onto it, reruns the checks and stops only for a conflict that changes behaviour.
- **Independent verification**: a second agent, in a fresh context, verifies every bug fix before the PR.
- **Shift-left security**: a security review of the design before any code, another of the code, and a secret scan before every commit.
- **Token observability**: reads your Claude Code transcripts and reports tokens, cost and time per run and per agent.
- **Resumable runs**: a state file records each phase, so `/feat resume` picks up where a run stopped.
- **Agent Skills, three ways**: skills and subagents installed with APM, as a Claude Code plugin, or from a clone.

## Commands

- **`/brief "<idea>"`** interviews you about a feature and writes a short brief.
- **`/feat <brief>`** takes the brief to a reviewed pull request on its own branch.
- **`/fix #N`** (or `/fix "<symptom>"`) assesses a bug, fixes it, has another agent verify it and opens a PR.
- **`/tiny "<change>"`** makes a trivial change in one session, and hands off when it isn't tiny.

## How a run goes

![A run in four stages: you talk (idea, then the brief you confirm), it designs (spec, plan, design reviews), it builds (tasks, implementation, code reviews), it ships (ship, then a pull request you merge).](/docs/img/flow.svg)

You decide at a few gates: the brief, an open question in the spec, the review findings that need your call; everything else runs on its own.
The run opens a pull request and stops there: nothing is ever merged for you. How the coordinator, its agents and the gates fit together: [Architecture](docs/develop/architecture.md).

## Quick start

You need [Claude Code](https://code.claude.com/docs/en/setup), git, the
[GitHub CLI](https://cli.github.com) logged in (`gh auth login`) and
[uv](https://docs.astral.sh/uv/).

```sh
uv tool install apm-cli                         # the package manager that installs logistics
uv tool install specify-cli                     # Spec Kit
apm install -g pdemagny/logistics -t claude    # skills, agents and the skills they use

cd ~/your-project
specify init --here --integration claude        # once per project
specify extension add bug                       # once per project, for /fix
claude
```

Then, in Claude Code:

```
/brief "let users export a report as CSV"
/clear
/feat specs/briefs/<name>.md
```

`/clear` starts the build with a fresh context, so the interview isn't carried into every later step.
For a bug: `/fix #42` or `/fix "export drops the last row"`. For a typo, a docs edit or an obvious fix: `/tiny "fix the install link"`, in one session.

Prefer a Claude Code plugin, or working from a clone? Both, and a command that checks your setup, are in [Installing logistics](docs/use/start/install.md).
Claude Code only: the workflow needs its subagents with a model and effort per call, and `EnterWorktree`.

## Documentation

- [Using logistics](docs/use/_index.md): install, run, configure. Also on the website: [pdemagny.github.io/logistics](https://pdemagny.github.io/logistics/).
- [Developing logistics](docs/develop/_index.md): how it works, and how to change it.
- [Roadmap](https://github.com/users/pdemagny/projects/2): known bugs and what is planned.
- [CONTRIBUTING.md](https://github.com/pdemagny/logistics/blob/main/CONTRIBUTING.md) and [SECURITY.md](https://github.com/pdemagny/logistics/blob/main/SECURITY.md): proposing changes, reporting a vulnerability privately.

## Status

Version 1.3.0. Tested with Claude Code 2.1.308 and Spec Kit (specify-cli) <!-- x-release-please-version -->
1.2.x. See [CHANGELOG.md](https://github.com/pdemagny/logistics/blob/main/CHANGELOG.md).

## License

MIT, see [LICENSE](https://github.com/pdemagny/logistics/blob/main/LICENSE). Some review checklists, prompts and the TDD rules are adapted from addyosmani/agent-skills,
mattpocock/skills, dietrichgebert/ponytail (MIT) and google/elephant-goldfish-model (Apache-2.0), and the `.specify/` files come from Spec Kit (MIT).
Credits and license texts are in [THIRD_PARTY_NOTICES.md](https://github.com/pdemagny/logistics/blob/main/THIRD_PARTY_NOTICES.md).
The third-party skills that get installed keep their own licenses.

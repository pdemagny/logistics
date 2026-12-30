---
title: When something goes wrong
weight: 70
---

# When something goes wrong

**For**: anyone whose install or run does not behave as expected. It answers what a message means and what to do about it.

Start with `install.sh check` ([Checking your setup](../start/check-your-setup.md)):
it lists what is missing and how to fix it.

## Installing

| What you see | What to do |
| --- | --- |
| `apm` or `specify`: command not found after installing | `uv tool update-shell`, then open a new shell |
| `/brief`, `/feat`, `/fix` or `/tiny` is not a known command | Restart Claude Code after installing. Installed as a plugin, they are `/logistics:brief` and so on. `install.sh check` lists what is missing ([Checking your setup](../start/check-your-setup.md)) |
| The commands show up twice, or an agent runs twice | Two install ways are active (say APM and the plugin). Keep one: [Updating and uninstalling](../configure/update-and-uninstall.md#uninstalling) |
| Your plan has no Opus (or no Sonnet) | Change the model in `sizes.tsv` ([Sizes and models](../configure/sizes-and-models.md#changing-a-model-or-effort)) |

## At setup

| What you see | What to do |
| --- | --- |
| A run stops at setup naming `security-and-hardening` or `performance-optimization` | Install the third-party skills with the line it prints ([The third-party skills](../start/install.md#2-the-third-party-skills)) |
| `/fix` stops at setup and names `specify extension add bug` | Run it in the project, then `/fix` again |
| A run stops at setup naming a Spec Kit hook's skill | Install that skill, or set the hook to `enabled: false` in `.specify/extensions.yml` |
| A run stops with `humanize is on and the prose rules are missing` | The install is incomplete: reinstall or update logistics ([Humanizing the prose](../configure/humanize-the-prose.md)); or remove `humanize: on` from `.logistics.yml` (and push) to run without it |
| A run stops with `tdd.enabled is on and tdd.command is missing` | Add a `command:` line under `tdd:` in `.logistics.yml` (the test suite the agents should run), or set `enabled: off`, and push ([Writing tests first](../configure/write-tests-first.md)) |
| A run stops with `tdd needs enabled: on or off` | Add `enabled: on` or `enabled: off` under `tdd:` in `.logistics.yml` and push: a command alone never turns TDD on ([Writing tests first](../configure/write-tests-first.md)) |
| A run stops with `tdd is on and <command> isn't found` | Install the tool the command starts with, or fix its first word; a quoted value with a space or a leading `cd` confuses the check: put them in a script or task and name that ([Writing tests first](../configure/write-tests-first.md#what-setup-checks-and-what-it-doesnt)) |
| A run stops with `unknown key in secret-scan (test-paths)` | `test-paths` is the only key under `secret-scan:` in `.logistics.yml`: fix the line it names and push ([The secret scan](../configure/secret-scan.md#test-files)) |
| A run stops with `secret-scan.test-paths must be a one-line list of paths` or `secret-scan.test-paths: an entry can't be …` | Write the list on one line, as `["e2e/", "*.stories.ts"]`, with `?` or `*` for a refused character, and push ([The secret scan](../configure/secret-scan.md#test-files)) |
| Setup says main moving needs a temporary commit that auto mode may refuse | The run goes on. Add the rule it names to your Claude Code settings, or set `move: ship` ([Moving onto a new main](../configure/moves.md)) |
| A run stops with `move must be auto … or ship …` or `move is a top-level key` | Write `move: auto` or `move: ship` in `.logistics.yml` with no indentation, and push ([Moving onto a new main](../configure/moves.md#leave-main-for-the-ship)) |
| `tracker: error: …` at the start of a run | Check `.logistics.yml` is committed and pushed, and `gh auth refresh -s project` ([Board tracking](../configure/board-tracking.md)); setup's `origin/<default>:.logistics.yml line <n>: …` names a line of the file as pushed (its `gates:` section included): fix that line and push it ([Configuring the gates](../configure/gates.md)) |
| `/feat <name>` says it found no brief | It names every path it searched: give the brief's path instead, or check its short name |
| `/feat` refuses a tiny brief | Run `/brief <its path>` to grow it into a full brief, or `/tiny <its path>` |

## During a run

| What you see | What to do |
| --- | --- |
| A `[!] tracker:` line at a gate | A board move failed; the run went on. Move the card by hand |
| A `[!] move — git fetch failed` line at a gate | Check the network; the run went on, on the base it had |
| A gate says the permission check refused a move's temporary commit | Nothing moved and your work is as it was. Add the rule the gate names, then answer `ok`; or answer `stay`, unless the ship itself conflicted ([Moving onto a new main](../configure/moves.md#when-the-commit-is-refused)) |
| A gate lists a check as Not verified | The agent could not run it (no credentials, a service down, a manual step). Run it yourself and tick its task; the PR body lists it too |
| The run stopped and you are not sure why | Read the gate's **Your call** lines: an empty or ambiguous answer is never taken as approval ([Answering a gate](answer-a-gate.md)) |
| The session closed, crashed or ran out of context mid-run | `/feat resume` (or `/fix resume`) continues from the state file ([Resuming a run](resume.md)) |

## At the end

| What you see | What to do |
| --- | --- |
| The run ends with a line starting `! cd … && bash … ship.sh prepare …` | The ship script was blocked in the session. Type that line as is: the `!` runs it in Claude Code |
| The run ends with `! spec-number: error: …` | Nothing was pushed. Fix the cause (usually `gh` auth or network), then `/feat resume` |
| The ship stops with `! secret scan: <file>:<line> matches <rule>` | Nothing was pushed. Answer `changed` with what to put there instead, or edit the file and answer `approved`; name hits by file and line, never by value ([The secret scan](../configure/secret-scan.md#when-a-ship-stops)) |
| The ship stops with `! secret scan: history: commit <hash> holds …` | An earlier commit of the branch holds the value, so editing the file isn't enough. Rewrite the branch's history without it, then answer `approved`; revoke the value if it was real |
| Your PR conflicts after another one merged | `/feat rebase <PR>` (or `/fix rebase <PR>`) ([When main moves](when-main-moves.md)) |
| `rebase` ends with `! push refused: …` | Someone pushed to the PR since the run started; nothing was overwritten and the branch is back on the PR's head. Look at what they pushed, then run `rebase` again |
| `rebase` ends with `! secret scan: …` or `! WIP commit …` | Nothing was pushed. Look at the file it names, or at the branch's last commits |

Still stuck? Open an issue: [github.com/pdemagny/logistics/issues](https://github.com/pdemagny/logistics/issues).

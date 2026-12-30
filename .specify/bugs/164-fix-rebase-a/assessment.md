# Bug Assessment: a move onto a new main stops when auto mode refuses its temporary commit

- **Slug**: 164-fix-rebase-a
- **Created**: 2026-12-30
- **Source**: pasted text, pdemagny/logistics#164 (https://github.com/pdemagny/logistics/issues/164; host github.com, allowlisted, read with `gh issue view`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

Title: "fix(rebase): a move onto a new main stops when auto mode refuses its temporary commit"

> When main moves during a run, the rebase-mode implementer saves the uncommitted work in a temporary `logistics-wip:` commit, rebases, then undoes that commit. Under Claude Code's auto mode, the permission check can refuse the temporary commit. The move is then undone and the run stops with `move undone`, although nothing conflicts. This caused 7 of the 10 `move undone` gates.
>
> Expected: the user learns about the missing permission once, before the run needs it, or never has to.

Proposed in the issue:

- Setup says that a move needs this commit, and which permission rule allows it.
- When the commit is refused mid-run, the gate says so in one line, names the rule, and takes `ok` (retry the move) or `stay` (leave it for the ship's own rebase).
- `docs/use/` documents the rule.
- A top-level key in `.logistics.yml`, `move: auto | ship`, default `auto`. With `ship`, the run doesn't move while it runs: the Log says `main moved: left for the ship`, the shipper's rebase brings main in, and setup prints no reminder. A real conflict always stops.
- Ruled out: another way to save the work that gets around the refusal. Allowing it is the user's decision.

The gate counts are the reporter's and were not checked here.

## Symptom

When auto mode refuses the move's temporary commit, the run stops at a hard gate reading `move undone (<old> → <new>)`, the same text as a real conflict. The gate doesn't mention a permission, and `ok` spawns the same move, which runs the same refused command. The user should be told of the permission before the run needs it, and a refusal should have a gate of its own that names the rule.

## Reproduction

1. Start a `/feat` or `/fix` run in auto mode, with no permission rule for the temporary commit.
2. While the run has uncommitted work, merge another PR into main.
3. Go on to the next phase. `step.sh` prints `base: moved` and spawns the move.
4. If the check refuses `git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: …"`, the move is reported `undone` and the run stops.

Step 4 depends on the permission check's verdict, so the refusal itself was not provoked here. What was run, in a scratch directory outside the repo:

- **The gate**, with the helpers and fixtures of `tests/step/run.sh`: a move report `undone (…)` whose only `Needs decision` item is the refused commit. The boundary prints `hard:` and `- move undone (1a2b3c4 → 5d6e7f8)`, nothing about a permission. `approved` prints a fresh `mode: rebase`, `action: move` spawn.
- **The refused step**, in a throwaway repo: after `git add -A` with no commit, the index holds all the work as staged and the pre-move ref doesn't exist. The documented undo (`git reset --hard <ref>`) fails with `unknown revision`. `git reset`, then `git add -N` on the noted new files, brings the index back, with the files untouched.

The trail of an earlier run records a real refusal: `.specify/bugs/82-reviewer-reports/feat-state.md` says "the WIP commit was refused by the permission classifier". There the agent chose another way to move by itself (a fast-forward without the commit), which nothing in its instructions covers.

`mise run test:step`'s script passes on the unchanged tree.

## Suspected Code Paths

- `.apm/agents/feat-implementer.agent.md`, rebase mode, step 4: `git add -A`, the commit, then `git update-ref <ref> HEAD`. It doesn't say what to do when the commit is refused. Step 9's undo needs the ref that step 4 never set.
- `.apm/agents/feat-implementer.agent.md`, report format: `Move (rebase mode)` has no value for a refusal, so the agent can only report `undone`.
- `.apm/skills/feat/scripts/step.sh:1496`: the values the parser accepts for `Move (rebase mode)`.
- `.apm/skills/feat/scripts/step.sh`, `dec_move`: every `undone (…)` becomes the reason `move undone (…)`.
- `.apm/skills/feat/scripts/step.sh:5561` and the `*:move` answer: `stay` is accepted only after `undone (`; any other accepted answer spawns the move again.
- `.apm/skills/feat/scripts/step.sh`, `base_check`: always spawns the move when main moved; no setting is read.
- `.apm/skills/feat/references/move.md` (Move gate) and `rebase.md` (steps 4 to 6): the gate shows conflicts only. `rebase` runs outside `step.sh`, so it reads the `Move:` line itself.
- `.apm/skills/feat/scripts/preflight.sh`: prints nothing about the permission.
- `.apm/skills/feat/scripts/tracker.sh`, `parse_config`: no `move` key. `tool-rewrites` shows the path a setting follows (`tracker.sh`, `preflight.sh`, `S init`, a header field in the state file).

## Root Cause Hypothesis

The move assumes that its temporary commit always succeeds. No instruction, report value or gate covers a refusal, so the agent folds it into `undone`, which `step.sh` and `move.md` treat as a conflict for the user to settle. Nothing tells the user beforehand that a move needs this command. Confidence: high for this. Why the check refuses the command on some runs and not on others is not known; `--no-verify` and `commit.gpgsign=false` may play a part, but that is a guess and the fix doesn't rely on it.

## Proposed Remediation

**Preferred**: treat a refused commit as an outcome of its own, announce the permission at setup, and add the `move:` setting.

1. **Rebase mode, step 4.** When the commit is refused, stop the move there. Don't try the commit in another form, split it, or move the work some other way. Put the index back (`git reset`, then `git add -N` on the noted paths), set no ref, run no `git reset --hard`, and report `Move: commit refused (<old> → <new>)` with the command that was refused, as it was typed up to `logistics-wip: `.
2. **`step.sh`.** Accept the new value. `dec_move` stops at a hard gate with a reason that says the permission check refused the move's temporary commit. The gate takes `approved` (the move again), `stay` (the existing `stayed on` log line, so this base isn't offered again) and `stop`. It refuses `changed`: there is no item to answer. A retry that is refused again stops at the same gate.
3. **`move.md` and `rebase.md`.** A short gate: one line for what happened, the rule to add, then `ok` or `stay`. The run never edits the user's settings. In `rebase`, a PR whose commit was refused waits like one with an undone move.
4. **The rule.** Claude Code resolves a narrow allow rule before auto mode's classifier runs, and matches it against the command as typed. For the documented command it is `Bash(git -c commit.gpgsign=false commit --no-verify -m "logistics-wip: *)`, in `permissions.allow`. A project whose conventions call git by another path needs that path in the rule, so the gate builds the rule from the refused command. A deny rule or `autoMode.classifyAllShell` still wins over it.
5. **`preflight.sh`.** For a run that can move, print one line that names the commit and the rule, unless a Claude Code settings file (user, project, project local) already holds a rule containing `logistics-wip:`. It only searches for that text: a miss prints a reminder that wasn't needed, and nothing stops.
6. **`move: auto | ship`.** `tracker.sh` parses it and refuses any other value with its line and a hint. `preflight.sh` reads it from `origin/<default>` and shows it, `S init` stores it in the state file, and `base_check` reads it there. Under `ship`, `base_check` still fetches; when main moved it logs `main moved: left for the ship`, prints no move and goes on. The path for a conflict at ship stays as it is.
7. **Docs.** A page in `docs/use/configure/` for the setting and the rule, plus `when-main-moves.md`, `troubleshooting.md` and the developer pages.

**Alternatives** (optional):

- Only the gate, the reminder and the docs, with `move:` as a separate change: smaller, but the issue lists the setting and its tests under "Done when".
- `move: ship` as the default: no commit is ever needed mid-run, but conflicts are found only at the end and every project's behaviour changes. The issue sets `auto` as the default.
- Rejected: saving the work another way (`git stash`, `commit-tree`, a patch file, the commit without `--no-verify`) once the commit is refused. It gets around the user's permission check.

**Files likely to change**:

- `.apm/agents/feat-implementer.agent.md`
- `.apm/skills/feat/scripts/step.sh`
- `.apm/skills/feat/scripts/state.sh`
- `.apm/skills/feat/scripts/tracker.sh`
- `.apm/skills/feat/scripts/preflight.sh`
- `.apm/skills/feat/references/harness.md`
- `.apm/skills/feat/references/move.md`
- `.apm/skills/feat/references/rebase.md`
- `.apm/skills/feat/SKILL.md`
- `.apm/skills/fix/SKILL.md`
- `docs/use/configure/_index.md` and a new page beside it
- `docs/use/run/when-main-moves.md`
- `docs/use/run/troubleshooting.md`
- `docs/develop/workflow/rebase.md`
- `docs/develop/workflow/state-file.md`
- `tests/step/`, `tests/state/`, `tests/tracker/`, `tests/preflight/`, `tests/ship/`

**Tests to add or update**:

- `tests/step`: a `commit refused` report stops at its own gate; `approved` spawns the move; `stay` logs the refused base and runs the phase; `changed` is refused; a second refusal stops again. The same report at a ship conflict.
- `tests/step`: main moves under `move: ship` (no move, one Log line) and under `auto` (as today). The existing `undone` cases pass unchanged.
- `tests/tracker`: `move: auto`, `move: ship`, no key, a bad value, the key in the wrong place.
- `tests/preflight`: the reminder with no rule, none when a settings file holds the rule, none under `ship`, a bad value stops setup.
- `tests/state`: the new header field, and `set` refusing it.
- `tests/ship`: the ship's rebase after a move that was left for it.
- By hand: a run in auto mode where the commit is refused, then retried with the rule added.

## Risks & Considerations

- **Uncommitted work.** The refused step leaves the run's only copy of its work in the working tree and the index. The way back must never use `git reset --hard`: with no ref, a guessed target such as `HEAD` would delete that work.
- **The user's permission check.** The fix must not get around it. The rule stays as narrow as the fixed start of the command, and only the user adds it.
- Auto mode presumes that `git reset --hard` discards work, so it may refuse step 9's undo or a repair too. The issue doesn't cover this. A refused undo leaves the pre-move ref in place, which the repair check finds.
- Under `move: ship`, a conflict at ship still starts a move, and that move may need the commit when the state file has new Log lines. Setup prints no reminder in that case, as the issue asks; the new gate covers it.
- `stay` at a ship conflict sends the run back to a ship that conflicts again. Check what it does today before offering it in the refused-commit gate at ship.
- `harness.md`, `move.md` and `rebase.md` are shared by both skills and must hold no `/feat`-only words.
- An older state file has no field for the setting and must read as `auto`.

## Open Questions

- None that blocks the fix. The issue's two questions are answered above: `preflight.sh` can search the settings files for the rule's text but can't prove that the rule applies, and `move: ship` lets a project skip moves during a run.

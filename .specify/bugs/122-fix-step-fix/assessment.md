# Bug Assessment: /fix ship spawn block says mode: ship, so the shipper calls ship.sh in ship mode

- **Slug**: 122-fix-step-fix
- **Created**: 2026-12-07
- **Source**: pdemagny/logistics#122 (https://github.com/pdemagny/logistics/issues/122; host github.com, allowlisted; read with `gh issue view`)
- **Verdict**: valid
- **Severity**: high

## Report (verbatim or summarized)

pdemagny/logistics#122, "fix(step): /fix ship spawn block says mode: ship, so the shipper calls ship.sh in ship mode".

Summary: in /fix phase 5, `step.sh fix <state> ...` prints the shipper's spawn block with `mode: ship` (row 5, `security bug: no`). The coordinator relays every key, so the shipper runs `ship.sh prepare ship ...`. ship.sh exits 2 (`--security-bug is refused in ship mode`), and on the retry (still ship mode) `--spec-number is required in ship mode`; nothing is committed and the run stops at `hard: ship blocked`. Expected: the /fix spawn block says `mode: fix`, and the shipper runs `prepare fix` / `publish fix` with `--security-bug` and no `--spec-number`. The report notes that `tests/step/expected/fix3-to-5.out:5` and other /fix outputs expect `mode: ship`, locking the bug in, and proposes passing the skill's mode in `enter_ship`.

Coordinator evidence: in session transcripts since commit a9e5817 (one step.sh call per boundary), every /fix shipper's first `ship.sh prepare` used mode `ship` and exited 2; most recovered on their one retry by switching to `fix`, but three recent runs in a downstream project retried still in `ship` mode and ended `PR: blocked`.

## Symptom

For /fix, the phase 5 spawn block carries `mode: ship`, so the shipper calls ship.sh in ship mode and gets exit 2 (security-bug refused, spec-number required); at best it burns its one retry, at worst the run ends `PR: blocked`. Expected: `mode: fix`.

## Reproduction

1. `bash tests/step/run.sh` uses the fixture behind `tests/step/expected/fix3-to-5.out`, whose expected output reads `spawn: feat-shipper` / `row: 5` / `mode: ship` / ... / `security bug: no` (the tests pass, so step.sh prints exactly that today).
2. A shipper following that block runs `ship.sh prepare ship ... --security-bug no`. Run here with throwaway values: `bash .apm/skills/feat/scripts/ship.sh prepare ship --worktree /tmp/fix122 --default main --state /tmp/fix122/s.md --security-bug no` prints `ship: usage: --security-bug is refused in ship mode`, rc=2.
3. Dropping `--security-bug` but staying in ship mode leads to the other required ship-mode flags (`--notes`, and `--spec-number` per the flag table), never to a fix-mode ship.

## Suspected Code Paths

- `.apm/skills/feat/scripts/step.sh:2046` (`enter_ship`) — `spawn_row "$SHIP" ship "$SHIP-ship"`: the mode is hard-coded to `ship` for both skills, though the same function adds `security bug:` only when `SKILL == fix` (2050-2057).
- `.apm/skills/feat/scripts/step.sh:1635` (`spawn_row`) — prints its second argument as `mode:`.
- `.apm/skills/feat/scripts/step.sh:1663` (`role_of`) — `fix:5) ROW=5 AGENT=shipper ;;` sets no MODE; the reformat spawn prints `mode: reformat` (via `spawn_row "$rows" reformat ...`, 1696), which the shipper's reformat mode handles, so the reformat path is not wrong in itself.
- `.apm/skills/feat/scripts/ship.sh:55-57` — flag table: `spec-number rxo`, `security-bug xrx`; fix mode needs `--security-bug`, refuses `--spec-number`.
- `.apm/agents/feat-shipper.agent.md:1-12, 65, 115-131` — opens with "You ship one finished feature in the /feat workflow", step 3 shows `prepare ship`, and fix mode is a trailing section ("Steps 1–7 with mode `fix`"); an explicit `mode: ship` key plus this framing steers a small model to ship mode.
- `.apm/skills/fix/SKILL.md:100, 409` — phase 5 is "`feat-shipper`, fix mode".
- `tests/step/expected/` — `fix3-to-5.out`, `fix3-old-risk-approved.out`, `fix4-soft-zero.out`, `fix-skip4-approved.out`, `hum-fix4-medium-zero.out`, `hum-fix5-medium.out`, `override-after-ship.out` and the row-5 blocks of `rows-per-size.out` expect `mode: ship` for the /fix shipper.

## Root Cause Hypothesis

`enter_ship` passes the literal `ship` as the spawn mode whatever the skill, so step.sh tells the /fix shipper it is in ship mode; the harness requires the coordinator to relay the key as printed, and the shipper's prompt makes ship mode the default, so the shipper calls ship.sh in ship mode, which ship.sh rejects for /fix's flags. The golden test outputs were written from that behaviour, so the suite never caught it. Confidence: high.

## Proposed Remediation

**Preferred**: in `enter_ship`, set a local mode from the skill (`fix` when `SKILL == fix`, else `ship`) and pass it to `spawn_row`. Update the /fix expected outputs in `tests/step/expected/` (the files listed above, row-5 blocks only; the /feat row-8 blocks keep `mode: ship`) to `mode: fix`. Check that nothing in step.sh keys on the shipper's spawn mode being `ship` (for example a later decision or log line), and that `/fix`'s SKILL.md and harness text agree. Optionally tighten `feat-shipper.agent.md` so its opening names both workflows and step 3 says `prepare <mode>` (the mode the spawn block gives), so the prompt no longer defaults a small model to ship mode.

**Alternatives** (optional):
- Leave step.sh alone and make the shipper ignore `mode:` when `security bug:` is present — fragile, keeps a lying spawn key and relies on the model's inference.
- Set `MODE=fix` for `fix:5` in `role_of` and use it in `enter_ship` — centralizes the mode per token, but `role_of`'s MODE also feeds other paths (reformat), so it needs care not to change the reformat block.

**Files likely to change**:
- `.apm/skills/feat/scripts/step.sh`
- `tests/step/expected/fix3-to-5.out`, `fix3-old-risk-approved.out`, `fix4-soft-zero.out`, `fix-skip4-approved.out`, `hum-fix4-medium-zero.out`, `hum-fix5-medium.out`, `override-after-ship.out`, `rows-per-size.out`
- possibly `.apm/agents/feat-shipper.agent.md`

**Tests to add or update**:
- The /fix expected outputs above read `mode: fix` for the row-5 shipper spawn; the /feat row-8 spawns still read `mode: ship`.
- `mise run test:step`, `mise run lint` (shellcheck) and `mise run test:apm` pass.

## Risks & Considerations

- Changes the spawn contract the /fix shipper sees; the agent already documents fix mode, so it aligns step.sh with the documented contract rather than changing it.
- Any coordinator or agent text that expects `mode: ship` for /fix must change together (CLAUDE.md: agent, step.sh, tests/step and skills together).
- No security, data or concurrency exposure: the failure mode is a blocked ship (exit 2, nothing committed), not a wrong push.

## Open Questions

- Should the shipper prompt also be reworded (opening line and step 3) to name the mode from the spawn block? Recommended: yes, a small edit, since haiku follows the default shown.

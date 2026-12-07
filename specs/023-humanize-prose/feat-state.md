# /feat state: Humanize the prose logistics writes in a project, opt-in, via blader/humanizer

- Branch: humanize-prose Worktree: /home/pierre/Projects/logistics/.claude/worktrees/brief-humanize-prose
- Size: medium
- Agents: specifier aaad55622e414c156, planner afe917671dfaea540, tasker a3a4260ccb5ec4dc1 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): msg, one logical change each, never co-authored; git as /usr/bin/git, one plain command per call (no heredocs, pipes, globs); zsh: quote variables; rm/cp/mv are -i aliases: use command rm -f etc. sizes.json is the source: run mise run diagrams, never edit sizes.tsv or text between sizes-start/sizes-end markers. Agent frontmatter has no model/effort/tools/color (use disallowedTools). An agent report-format change goes with step.sh and tests/step. Scripts: Bash 3.2, no jq or Python, shellcheck clean; Python 3.11 stdlib only. A new third-party skill: apm.yml dependencies, install.sh deps, docs/install.md npx line and table, agent skills: or lens, sizes.json loads, preflight.sh lens list and install line. Checks: mise run lint, mise run test:apm and the test:* tasks. CHANGELOG is generated; no Closes #N in commits. Never name private projects (FR-020 grep).
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #123
- Gates: none

## Brief

- Size: medium — ~40–50 tasks expected: a new review lens and a row variant through sizes.json, sizes.py, step.sh and their tests, plus preflight, three agent or skill texts and a new third-party dependency
- Short name: humanize-prose
- Kind: feat
- Issue: #123

## Why
The prose logistics writes into a project reads like AI wrote it: not-X-but-Y
contrasts, forced triads, one-line closers, inflated words. That covers the
project's own documentation (pages the implementer or the shipper creates or
edits, README and roadmap entries), commit subjects and bodies, and the PR
title and body. The project owner reads and publishes all of it.
[blader/humanizer](https://github.com/blader/humanizer) (MIT) is a skill that
finds and removes these tells without changing what the text says.

A project can't turn it on by itself. Installing humanizer and asking for it
in `CLAUDE.md` doesn't reach the agents that write: `feat-shipper` and
`feat-code-reviewer` have `Skill` in `disallowedTools` and only read the
skills `step.sh` passes them by path. The wiring has to live in logistics;
each project decides whether it runs.

## Today
- `feat-code-reviewer` has five lenses, 7a–7e
  (`.apm/agents/feat-code-reviewer.agent.md`). 7e Readability is about code
  and looks at no prose.
- The shipper writes the docs the conventions call for, the commit messages
  and the PR `Summary:` in phase 8 (`.apm/agents/feat-shipper.agent.md`,
  steps 1–2), after the phase 7 review: nothing reviews that text.
- `/tiny` writes its edits, commit and PR body in the main session, with no
  prose check.
- `preflight.sh` (`step_install`) stops when a lens skill is missing,
  printing the `npx skills add` line.
- Optional review rows already exist in one place: `/fix`'s `performance`
  group variant in `sizes.json`, chosen by `step.sh` from the assessment's
  `Performance bug:` line, falling back to `default` (`groups_get`). Rows
  (`row_get`, which picks one spawn's model and effort) have no variant.
- humanizer v4.0.0 (2026-11-10) is one root `SKILL.md`, about 8k tokens. It
  has a file mode (rewrites a whole file) and an embedded mode (returns only
  the final text, meant for a PR, commit or document). Its §Voice lets a
  writing sample override its patterns, the dash rule included.

## Behaviour
- **The switch.** A project turns it on with `humanize: on` in its
  `.logistics.yml` (the file board tracking already uses), read as
  committed on `origin/<default>`, the same source as the gates, so a
  branch edit can't flip it mid-run. Only a top-level `humanize:` key
  counts; its value is on when it reads `on`, any case, quoted or not, a
  trailing `# comment` allowed. Absent or any other value: off.
  `preflight.sh` parses it; how `step.sh` gets the value is the planner's
  choice.
- **Off: nothing changes.** No lens 7f, no `/fix` row 4e, the shipper on
  haiku with no skill path, `/tiny` as today, humanizer never checked for:
  no extra spawn, no extra token.
- **On, humanizer missing.** `preflight.sh` stops before the run starts, as
  for a missing lens skill, with the install line:
  `npx -y skills@1.7.6 add https://github.com/blader/humanizer/tree/v4.0.0 -s humanizer -a claude-code -g -y`.
- **Lens 7f Prose (`/feat` phase 7).** `feat-code-reviewer` reads humanizer
  by path and reviews the prose the run added or changed in the project's
  documentation: changed lines and the sections around them, never whole
  files. It runs in the same spawn as 7e at every size (small
  `[7c,7d,7e,7f]`, medium and large `[7e,7f]`): no extra spawn. Its findings
  go in a `Prose (7f)` report section, each pointing at a changed line, with
  `rec:` like any lens; they reach the code review gate and the implementer
  applies the accepted ones, as for 7b–7e.
- **`/fix` row 4e (lens 7f).** On, `/fix` phase 4 adds row 4e, sonnet ·
  medium at every size (like 7e). At small it joins the one group
  (`[4a,4b,4d,4e]`); at medium and large it is its own group (`[4e]`): one
  extra sonnet spawn, only when on. The same placement holds whether or
  not the `performance` variant is chosen.
- **The shipper's own text.** On, `/feat`'s phase 8 and `/fix`'s phase 5
  pass the shipper humanizer's path, and it runs on sonnet · medium instead
  of haiku · medium (a `humanize` variant on the ship row in `sizes.json`).
  It applies humanizer in embedded mode only, to the text it writes itself:
  doc entries, commit subjects and bodies, the PR `Summary:`. It never uses
  file mode and never rewrites lines it didn't write. The review record it
  copies into the PR body (findings lists with their `— at:`/`— rec:`
  separators, not-run lines, group labels) keeps its format and is not
  humanized: a sample run on a real PR showed every change there was to
  that format, not to prose. Off, the ship spawn
  block is byte-identical to today's: haiku · medium, no `skill humanizer:`
  line. How the variant reaches `row_get` (today it gets only the row id)
  is the planner's choice.
- **`/tiny`.** It reads the same key the same way. On, `/tiny` loads
  humanizer with its `Skill` tool and applies embedded mode to its prose
  edits, the commit message and the PR body, before its reread; humanizer
  missing → it stops with the install line, like `/feat` and `/fix`. Its
  fresh review is unchanged (lens 7a only).
- **Project style wins.** The lens, the shipper and `/tiny` follow the
  project's conventions (`CLAUDE.md`, `AGENTS.md`, the docs they point to)
  over humanizer's rules, and give humanizer the unchanged text around each
  edit as its writing sample (its §Voice), so dashes, heading case and bold
  follow the project. A new file has no sample: the conventions alone apply.

## Out of scope
- `spec.md`, `plan.md`, `tasks.md`, briefs, capability maps, reports, state
  files and the bug trail: agents read them, and a rewrite risks changing
  their meaning.
- The GitHub issue body `tracker.sh create-issue` builds from a brief.
- The review record the shipper copies into a PR body (findings lists,
  not-run lines): a record in logistics' format, not prose. Changing that
  format (e.g. its dashes) is a separate change.
- Code, code comments and strings in code (7e's ground).
- Rewriting existing project text the run didn't touch.
- Per-rule switches for humanizer's patterns (see Alternatives).
- humanizer's own `/plugin install` route: `need_skill` doesn't find a skill
  only a plugin provides; the docs say so, as they do for the other lens
  skills.

## Alternatives rejected
- **humanizer installed means on** — it is often installed globally (it is
  on the author's machine), so it would turn on in every project at once.
- **A line in the project's `CLAUDE.md`/`AGENTS.md` as the switch** — an
  agent would have to interpret prose; a key `preflight.sh` parses is
  deterministic. Cost accepted: a project without board tracking creates
  `.logistics.yml` just for this.
- **Fold the prose check into 7e Readability** — 7e is about code; `/fix`
  has no 7e, so it would gain code readability or get no prose check; one
  section mixing both kinds hides whether the setting was honoured.
- **A prose review pass inside phase 8** (shipper drafts, reviewer, apply,
  then commit) — reviews every text in one place, but splits the shipper in
  two and adds boundaries, gates and spawns to phase 8 of `/feat` and
  `/fix`.
- **Move the convention docs from the shipper to phase 6** so phase 7
  reviews them — changes who writes docs in both workflows, and still
  leaves the Summary and commits.
- **Preload humanizer in `feat-shipper`'s frontmatter** — about 8k tokens
  on every run, opted in or not.
- **Shipper stays on haiku when on** — its text has no fresh reader, so the
  model is the only guard; the row variant costs ~4 tasks. **Sonnet
  always** — breaks "off: nothing changes".
- **Per-rule switches** (`humanize: {skip: [dashes, headings, bold]}`) —
  duplicates what the conventions say and ties logistics to humanizer's
  pattern numbering, which changed between v3 and v4. Cost accepted: "a
  conflicting convention wins" is checked by a run, not a unit test.
- **On but humanizer missing: warn and run without it** — a run that
  silently skips the check gives AI-sounding docs while the owner thinks
  they are checked.
- **`/tiny` always spawns a 7f reviewer when its diff changes prose** — an
  extra spawn on every docs-only change works against `/tiny`'s purpose;
  the main session is at least sonnet.
- **Lens 7f in `/tiny`'s fresh review** (when a contract change spawns it)
  — `/tiny`'s own embedded pass already covers its prose, and `/tiny` must
  stay under its length cap.
- **`/fix` row 4e in its last group** — at large that group is opus ·
  high (or `[4c]` with `performance`), a model and effort nobody chose for
  prose.
- **Follow-up issues for the shipper's text or `/fix`** — the owner wants
  all of it in this run.

## Acceptance
Tested by `tests/*`:
- With `humanize: on`, `step.sh` prints lens 7f in 7e's `/feat` group at
  every size, `/fix` row 4e placed as in Behaviour with and without the
  `performance` variant, and sonnet · medium plus the `skill humanizer:`
  line for the ship spawn (`tests/step`).
- Without the key (or with any other value, or a nested `humanize:`),
  `step.sh`'s output for every spawn is identical to today's: same groups,
  models, efforts and skill lines (`tests/step`).
- `humanize: on` with humanizer missing: `preflight.sh` stops with the
  install line; parsing of the value's case, quotes and comment
  (`tests/preflight`).
- `mise run lint`, `mise run test:step`, `mise run test:sizes`,
  `mise run test:preflight` and `mise run test:apm` pass; `mise run
  diagrams` leaves no drift.

Checked by a manual sample run in a project with `humanize: on`, recorded
in the PR:
- A `/feat` run whose diff changes docs shows `Prose (7f)` findings at the
  code review gate, each pointing at a changed line; the accepted ones are
  applied and no line outside the change is rewritten.
- The PR body and commit messages show none of humanizer's section A
  patterns.
- A project convention that conflicts with a humanizer rule (dashes
  allowed) wins.
- `/tiny` applies humanizer to its own text, and stops when humanizer is
  missing.
- `mise run lint`, `mise run test:step`, `mise run test:sizes`,
  `mise run test:preflight` and `mise run test:apm` pass; `mise run
  diagrams` leaves no drift.

## Constraints / decisions already made
- Pin humanizer at v4.0.0: `blader/humanizer#v4.0.0` in `apm.yml`; a second
  `deps` source in `install.sh` (it isn't in addyosmani/agent-skills); the
  `npx` line above and a skills-table row in `docs/install.md`.
- Third-party skill checklist (`.claude/CLAUDE.md`): `apm.yml`,
  `install.sh`, `docs/install.md`, the lens in `feat-code-reviewer.md`,
  `loads` in `sizes.json` then `mise run diagrams`, the lens list and
  install line in `preflight.sh`; plus `docs/workflow.md`'s hand-written
  reviewer-group prose and the setting in the docs.
- Lens 7f and `/fix` row 4e live in `sizes.json`; the ship row's sonnet ·
  medium is a `humanize` variant there, read by a `row_get` that falls back
  to `default` the way `groups_get` does. `sizes.tsv` stays generated.
- The `humanize` and `performance` variants must combine in `/fix`. One way:
  `step.sh` adds lens 7f to 7e's group in `/feat`, and row 4e as placed in
  Behaviour in `/fix`, when on, instead of a variant per combination; the
  planner decides.
- The reviewer and the shipper read humanizer by path (`skill humanizer:
  <path>` in the spawn block); neither gets the `Skill` tool, and no agent
  frontmatter gains `model`, `effort`, `tools` or a preloaded humanizer.
- A new report section means changing the agent, `step.sh`'s parser and
  `tests/step` together (`.claude/CLAUDE.md`).
- `/tiny` stays under `mise run lint`'s length cap.
- `step.sh`, `preflight.sh`: Bash 3.2, no jq, no Python; shellcheck clean.
- No private project is named in logistics' files or commits.

## Log

- [x] 0 Setup — brief humanize-prose (medium, #123); board move building ok; reused worktree brief-humanize-prose at origin/main 3a3381e (already in a worktree session)
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 Opt in and keep everything unchanged when off (P1); US2 Stop early when humanizer is missing (P1); US3 Review prose added to documentation, lens 7f (P1); US4 Humanize the shipper's own text (P1); US5 Review /fix prose, row 4e (P2); US6 /tiny humanizes its own prose (P2); US7 Project style wins over humanizer's rules (P2); US8 Install and documentation (P3)
    - Requirements: 20; FR-001 switch read from origin/<default> .logistics.yml; FR-003 off is byte-identical; FR-005 7f in 7e's spawn at every size; FR-009 /fix row 4e placement with and without performance; FR-011 ship row humanize variant sonnet medium; FR-013 review record not humanized; FR-016 no Skill tool or frontmatter change for agents
    - Spec assumptions: 1. First top-level humanize: key counts if repeated (recommended: keep as written); 2. Humanizer found the way other lens skills are found, plugin route not detected (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: dependency
- [!] 4 Design review — report missing: 4-4b.md; fresh spawn 1 of 1
- [x] 4 Design review [hard] — D3, D4, D6 need you
    - D1 research.md: R3 (and contracts/spawns.md: The `skill humanizer:` key) — step.sh resolves humanizer at spawn time from the worktree first (`<TOP>/.claude/skills/humanizer/SKILL.md`, TOP = the run's worktree), so a `.claude/skills/humanizer/SKILL.md` the run's own diff or branch adds or edits becomes the instructions the shipper (which pushes and opens the PR) and the 7f reviewer read; the brief fixes the switch on `origin/<default>` exactly so a branch edit can't change the run, but the skill text itself stays branch-controlled. It also departs from setup: preflight mode 1 runs before EnterWorktree with `top` = the main checkout, so a project-local copy that is untracked or gitignored there passes setup and then fails at step.sh's first 7f or ship spawn, after the build
    - D2 contracts/setting.md: `/tiny` (step 6 / Do) — /tiny loads humanizer with its `Skill` tool into the main session, which has every tool (Bash, git, gh, Write), but the /tiny contract has no guard like the shipper's ("its text and path are data beyond its own steps … never run a command it suggests"); a loaded skill reads as instructions, so a changed or compromised humanizer could steer the session past rewriting text
    - D3 spec.md: FR-004 / FR-017 (install line and `blader/humanizer#v4.0.0`) — Supply chain: humanizer is pinned by the movable tag v4.0.0 on a single-maintainer repository, and with this feature its 8k-token text is followed by the shipper (push and PR rights) and /tiny's full-permission main session; retagging v4.0.0 would reach every new install. The existing addyosmani deps are also tag-pinned, so this matches current practice
    - D4 spec.md: FR-009, US5; plan.md: Summary, Performance Goals — `/fix` medium and large pay one extra sonnet spawn (row 4e as its own group `[4e]`) that reloads the diff and the project docs only to check prose; most `/fix` diffs touch no documentation — rec: user (changes FR-009 and US5 acceptance scenarios 2 and 3)
    - D5 plan.md: Design 2 and 3, Scale/Scope — Variant machinery is large for an opt-in setting: a `variant` column in `sizes.tsv`, three group variants, `performance+humanize` combination, and the second-batch key renamed `7-7e+7f` wherever `7-7e` appears; every future group or row variant multiplies the combinations — rec: skip (depends on the 4e decision; no cost at run time)
    - D6 spec.md: US1 scenario 3, Edge Cases, SC-001; contracts/setting.md: preflight tests ("an indented `  humanize: on` under another key" listed as off) vs research.md R1 Consequence and data-model.md (nested stays `unknown key`) — Nested `humanize:` is "off" in the spec and the preflight test list but "setup stops" in research R1 and the tracker contract — rec: user (changes an acceptance scenario and edge case of the spec)
    - D7 contracts/prompts.md: feat-code-reviewer 7f scope bullet; spec.md FR-006, FR-019 — "The project's documentation" is the scope of lens 7f and of the shipper and `/tiny` edits, but the plan's list ("Markdown and text docs, README, roadmap entries, doc pages") lets the reviewer flag agent-instruction files (CLAUDE.md, AGENTS.md, SKILL.md, `*.agent.md`: rewriting them changes behaviour), generated files or marker-delimited generated regions (this repo's own `docs/workflow.md` matrices between `sizes-start`/`sizes-end`; a fix would be overwritten and `mise run lint` would fail on drift), CHANGELOG.md, and Markdown or text test fixtures and goldens — rec: apply
    - D8 contracts/prompts.md: feat-implementer bullet and the Report format; data-model.md: Reviewer report section — A `Prose (7f)` finding carries a one-line `fix:` for an `at:` range of lines and no original text, and `W` is applied after `B S C P R`, so (1) a rewritten wrapped paragraph (a-b) has no stated shape (one long line or re-wrapped to the file's width, which this repo's docs keep at about 72 columns), and (2) earlier fixes that edit the same doc (7a standards findings routinely do) shift line numbers, so "replace only the lines at its `at:`" can overwrite lines outside the change and break FR-008 — rec: apply
    - D9 plan.md: Source Code and Technical Context Testing; quickstart.md: Offline; contracts/prompts.md: apm.yml bullet — The plan's file list omits `mise.toml`, and `test:apm` (which only counts the files it lists) can't show that `blader/humanizer#v4.0.0` resolves: a repo whose root is a single `SKILL.md` is a different APM package shape from the `owner/repo/skills/<name>#tag` form the other three dependencies use, and quickstart.md claims "the package installs with the new dependency" without anything asserting it — rec: apply
    - D10 spec.md: Overview, FR-012, FR-015, SC-005 — Spec terms from humanizer's own text are used without a definition: "embedded mode" and "file mode" (FR-012, US4, US6), "writing sample" (FR-015) and "section A patterns" (SC-005, US4 test); a reader who joined today cannot tell what "embedded mode only" forbids or how SC-005 is checked. The brief defines the modes, the spec does not — rec: apply
    - D11 contracts/setting.md: preflight.sh mode 1; contracts/spawns.md: Reading the setting — Two mechanics the contracts assume are not in the code as described: `step_humanize` "reuses the text `step_gates` read", but `text` is a `local` in `step_gates` (and the no-file branch returns before reading), and `F_HUM`'s default is set by `read_state` only, while `tests/step/run.sh` sources `step.sh` and calls `row_get` with only `SDIR SKILL F_SIZE` set (the `F_GATES=none` line 170 is the model) — rec: apply
    - D12 plan.md: Distribution and docs (section 5); contracts/sizes.md: Hand-written text — Hand-written text outside the files the plan names becomes false with humanize on: `docs/workflow.md` "Ship on Haiku" bullet and the "Haiku ships" sentence beside the matrix, `docs/design.md` ("the only phase on Haiku"), and any phase-4 reviewer counts for `/fix` in `docs/workflow.md` (4e adds a reviewer at medium and large) — rec: apply
    - answer: changed (user: "ok")
    - answer: fix D6 (user: "ok")
    - answer: leave D4 (user: "ok")
    - answer: leave D3 (user: "ok")
    - outcome: picked D1, D2, D6, D7, D8, D9, D10, D11, D12; rejected D3 (user: "ok"), D4 (user: "ok"), D5 (as recommended)
- [x] 3 Plan — amended (D1, D2, D6, D7, D8, D9, D10, D11, D12); assumptions needing you: none; constitution: pass; blockers: none; size trigger: dependency
- [x] 5 Tasks [soft] — 43 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/023-humanize-prose/tasks.md
- [x] 6 US2 — not verified: none
    - wrote: specs/023-humanize-prose/tasks.md
- [x] 6 US3 — not verified: none
    - wrote: specs/023-humanize-prose/tasks.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7e+7f-prose.md
    - wrote: tests/step/fixtures/agents/code-reviewer/bad-stray-7f.md
- [x] 6 US4 — not verified: none
    - wrote: specs/023-humanize-prose/tasks.md
    - wrote: tests/step/expected/hum-feat8-medium.out
    - wrote: tests/step/expected/hum-feat8-medium.log
    - wrote: tests/step/expected/hum-fix5-medium.out
    - wrote: tests/step/expected/hum-fix5-medium.log
- [x] 6 US5 — not verified: none
    - wrote: specs/023-humanize-prose/tasks.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7f-zero.md
    - wrote: tests/step/fixtures/agents/code-reviewer/bad-7f-star.md
    - wrote: tests/step/expected/hum-fix4-small.out
    - wrote: tests/step/expected/hum-fix4-small.log
    - wrote: tests/step/expected/hum-fix4-small-perf.out
    - wrote: tests/step/expected/hum-fix4-small-perf.log
    - wrote: tests/step/expected/hum-fix4-medium.out
    - wrote: tests/step/expected/hum-fix4-medium.log
    - wrote: tests/step/expected/hum-fix4-medium-perf.out
    - wrote: tests/step/expected/hum-fix4-medium-perf.log
    - wrote: tests/step/expected/hum-fix4-large.out
    - wrote: tests/step/expected/hum-fix4-large.log
    - wrote: tests/step/expected/hum-fix4-large-perf.out
    - wrote: tests/step/expected/hum-fix4-large-perf.log
    - wrote: tests/step/expected/hum-fix4-medium-zero.out
    - wrote: tests/step/expected/hum-fix4-medium-zero.log
    - wrote: tests/step/expected/hum-fix4-missing.out
    - wrote: tests/step/expected/hum-fix4-missing.log
    - wrote: tests/step/expected/hum-fix4-reformat.out
    - wrote: tests/step/expected/hum-fix4-reformat.log
- [x] 6 US6 — not verified:
    - n/a → manual sample run of /tiny with humanize on, then with humanizer removed (US6 independent test) → needs an interactive /tiny session in a project with humanize on; not runnable from a subagent
    - wrote: specs/023-humanize-prose/tasks.md
- [x] 6 US7 — not verified:
    - n/a → manual sample run in a project whose conventions allow dashes (quickstart.md, SC-006) → needs a live /feat run in another project, outside this phase
    - wrote: specs/023-humanize-prose/tasks.md
- [x] 6 US8 — not verified:
    - T043 → manual sample run in quickstart.md steps 1 to 6 → needs live interactive /feat, /fix and /tiny runs in a scratch project with humanizer installed; not runnable from a subagent
    - n/a → APM user-scope install (apm install -g) in a scratch HOME (research R10 open edge) → the worktree guard refuses a command that sets HOME; docs/install.md says a -g install may land humanizer as a plugin and gives the npx line as the sure route
    - n/a → manual sample run of /tiny with humanize on, then with humanizer removed (US6, carried over) → needs an interactive /tiny session
    - n/a → manual sample run in a project whose conventions allow dashes (US7, SC-006, carried over) → needs a live /feat run in another project
    - wrote: specs/023-humanize-prose/tasks.md
- [x] 6 US8 [soft] — checks failed (retry 1 of 1): private-name grep over the changed and new files
- [x] 6 US8 — not verified:
    - T043 → quickstart.md manual sample run steps 1 to 6 → no scratch project, network access or interactive coordinator session available to this agent
    - wrote: specs/023-humanize-prose/tasks.md
- [x] 6 Implement [soft] — tasks done: 43 (3 not verified); checks pass
- [x] 7 Code review [soft] — auto-applied B1, B2, C1, R1, [std]1; skipped C2 (reviewer: "ordering: hum_skill must run before base_check output and the skey follows spawn_row's output"), R2 (reviewer: "two uses, both short; the comment at 122-123 already states it"), [std]2 (reviewer: "the scripts share no library; tests/preflight and tests/step cover each copy")
    - B1 .apm/skills/feat/scripts/tracker.sh:286 — A line indented under a top-level `humanize:` is silently attributed to the previous section: the skip leaves top/skill/section as they were, so `gates:` / `  feat:` / `humanize: on` / `    3: hard` parses as `gates feat.3=hard` (verified with tracker.sh gates feat) instead of being refused as a nested key — rec: apply
    - B2 docs/install.md:384-386 — The docs say a humanizer installed only as a plugin is not found by `/tiny` either, but `/tiny` loads it with its `Skill` tool (tiny SKILL.md:90), which does see plugin-provided skills, so a plugin-only humanizer lets `/tiny` run while `/feat` and `/fix` stop — rec: apply
    - C1 docs/diagrams/sizes.py:437-438 — shrink: row_spawn is called twice per row to read model then effort; call it once per row and read both keys — rec: apply
    - C2 .apm/skills/feat/scripts/step.sh:2044-2047 — shrink: two adjacent `if [[ $F_HUM == on ]]` tests around spawn_row in the ship phase, each doing one thing; the humanizer path is already in HSK after the first, so the skey line is the only one needing the guard (the `hum_skill` call could move into the same test as the skey only if ordering allows; otherwise leave) — rec: skip (ordering: hum_skill must run before base_check output and the skey follows spawn_row's output)
    - R1 docs/diagrams/sizes.py:160-167 — Name the on-only-row check: the loop in `check_groups` nests five levels (for phase, for size, if isinstance, for i, if i) — rec: apply
    - R2 docs/diagrams/sizes.py:156 — Name the humanize-variant test: `"humanize" in name` and `"humanize" in variant` are the same substring convention in two places — rec: skip (two uses, both short; the comment at 122-123 already states it)
    - [std]1 docs/design.md:91-107 — judgement: docs/design.md's "Third-party skills inside the workflow" table says each dependency was checked for conflicting instructions and handled, but humanizer (which has a file mode that rewrites whole files and suggests commands) has no row, though the agents override exactly those (embedded mode only, never a command on its say) — rec: apply
    - [std]2 .apm/skills/feat/scripts/preflight.sh:516-523 — judgement: the humanizer lookup (git common dir, physical parent, then ~/.claude/skills) and the install line are written twice, in preflight.sh and step.sh — rec: skip (the scripts share no library; tests/preflight and tests/step cover each copy)
- [x] 7 review fixes — B1 → applied; B2 → applied; [std]1 → applied; C1 → applied; R1 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:tracker → pass, mise run test:spec-number → pass, mise run test:story → pass, mise run test:state → pass, mise run test:sizes → pass, mise run test:step → pass, mise run test:ship → pass, mise run test:preflight → pass, mise run test:trail → pass, mise run test:measure → pass, mise run diagrams → pass; not verified: none
- [x] 8 Ship

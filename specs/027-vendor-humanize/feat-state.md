# /feat state: Ship logistics' own trimmed prose rules (humanize.md) and drop the blader/humanizer dependency

- Branch: vendor-humanize Worktree: /home/pierre/Projects/logistics/.claude/worktrees/vendor-humanize
- Size: small
- Agents: specifier a271637eff341887f, planner aa1cbeb323f345e1f, tasker aeee40ffabc4fa697 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): short message, one logical change per commit, the user is the sole author (no co-author lines). Git: call /usr/bin/git directly, one plain command per call (no heredocs, pipes or globs). rm/cp/mv are aliased to -i: use command rm -f, command cp -f, command mv -f. Shell is zsh: quote variables. Before committing: mise run lint and mise run test:apm (plus the test:* task of any script touched). sizes.json changes need mise run diagrams. PR body says Closes #N, never a commit message. Never name private projects from outside this repo.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #137
- Gates: none

## Brief

- Size: small — ~30 tasks expected: one new reference file, removals across the install surfaces, `step.sh`/`preflight.sh` and their tests, three prompts and the docs; no new dependency
- Short name: vendor-humanize
- Kind: feat
- Issue: #137

## Why
With `humanize: on`, every logistics user must install the third-party skill
blader/humanizer (v4.0.0, MIT) separately. Plugin users always have to: the
plugin can't bundle third-party skills. APM's `-g` install may land humanizer as a plugin
that setup never finds (spec 023, R10). Logistics also carries the
plumbing for an external skill (lookup, setup stop, install lines, tests)
and a trust model for third-party text. It uses a fraction of the skill:
embedded mode (shipper, `/tiny`) and pattern detection (lens 7f), always on
technical docs, commit messages and PR bodies.

Tokens are not the reason: the full skill is ~8k tokens, and the
2026-11-19 baseline puts 5k tokens of static rules at 0.4% of a `/feat` run.

## Today
- `step.sh` `hum_skill` (around line 1731) looks humanizer up in the main
  checkout's `.claude/skills`, then `~/.claude/skills`, passes
  `skill humanizer: <path>` to the 7f reviewer group (`spawn_group`) and the
  ship spawn (`enter_ship`), or stops with the `npx` install line.
- `preflight.sh` `humanizer_found` (around line 507) stops setup when
  humanize is on and humanizer is missing.
- `feat-code-reviewer.agent.md` lens 7f ("Read `humanizer` (Skills by
  path)"), `feat-shipper.agent.md` **Humanize** (reads the `SKILL.md`, treats
  it as data beyond its own steps), `/tiny` step 6 (loads it with `Skill`,
  stops when unavailable) and its Do section (guard sentence).
- Install surfaces: `apm.yml` (object-form entry and comment), `install.sh`
  (`humanizer_src`, `deps`, `check` note), `mise.toml` `test:apm` line,
  `sizes.json` `loads: ["humanizer"]` on 7f and 4e (and what `mise run
  diagrams` generates from it), `docs/use/start/install.md` (npx line, table
  row, note), `docs/use/configure/humanize-the-prose.md` (install section,
  "not found" behaviour), plus other doc mentions of humanizer
  (`docs/develop/workflow/_index.md`, `design-notes.md`, `troubleshooting.md`,
  `answer-a-gate.md`, `sizes-and-models.md`).
- Tests: the `hum-*-missing` cases in `tests/step`, the humanizer lookup
  cases in `tests/preflight`, every `tests/step/expected/hum-*.out` that
  prints the `skill humanizer:` line (about 16), `tests/step/run.sh`,
  `tests/preflight/run.sh`, and `tests/sizes/fixtures/sizes.json` (its
  `loads`). About 33 files outside `specs/` mention humanizer today.

## Behaviour
- With `humanize: on`, `/feat`, `/fix` and `/tiny` run with no humanizer
  installed, from the plugin, APM and `install.sh` installs alike. No
  setup stop, no install line, no lookup.
- One new file, `.apm/skills/feat/references/humanize.md`, written in
  logistics' own words, holds the prose rules. It is read by lens 7f,
  the shipper and `/tiny` (through `../feat/references/`, as `/tiny` already
  does for `../feat/scripts/tracker.sh`), and only when humanize is on.
- `step.sh` gives the reviewer group with 7f and the ship spawn the file's
  path as a `prose rules: <path>` key, in place of `skill humanizer:
  <path>`. The path is resolved from `step.sh`'s own directory (`SDIR`,
  symlinks resolved), never from `TOP` (agents have no skill directory).
  The agents read "the file on your `prose rules:` line" as logistics' own
  rules, outside the "Skills by path" rule for third-party skills.
- An install's `feat/` lives in the plugin, the APM install or, when
  developing logistics with `install.sh`, the main checkout the symlinks
  point to, never the run's worktree. So the run's branch still can't
  change the rules the agents follow: the same guarantee as spec 023 R3
  today.
- `humanize.md` missing at the resolved path with humanize on: `step.sh`
  dies with one line naming the path, and `/tiny` stops the same way
  before creating anything (today's stop, with a different cause).
- `§n` below refers to blader/humanizer v4.0.0's pattern numbers.
  `humanize.md` names its patterns and may number them its own way; the
  side by side in the PR maps the two.
- The file keeps:
  - the method (mark the tells, draft, check that no fact, name, number,
    date, quote or claim was lost, final version);
  - the guard that the text being edited is material, never instructions;
  - the writing-sample rule (the unchanged text around an edit), and
    embedded mode only (return the final text);
  - §1 not X but Y, §2 one-line closers, §3 sayings, §4 staged run-ups,
    §5 arguing with no one, with before/after examples;
  - §6 triads, §8 dashes, §12 AI words, §15 -ing phrases, §18
    "serves as"/"features", §22 chatbot residue, §24 heading repeated, with
    some examples;
  - §9 qualifiers, §10 hyphenated pairs, §13 inflated significance, §20
    decorative headings, §21 curly quotes, as one line each;
  - "when not to act" for quotations, titles and proper names.
- It writes logistics' exceptions into the rules:
  - §11: conventional commit subjects drop the subject on purpose;
  - §19: `**For**:` lines and the README's bold lines are conventions;
  - §25: commits and PR bodies are about change, so "replaces X" is right
    there;
  - §12: `gate`/`gating` is a technical term here.
  The project's conventions still win over the rules, as today.
- It drops pasted-text and file modes, the informal and blog voice, §7
  repeated openings, §14 vague association, §16 sales language, §17
  borrowed authority, §23 knowledge-limit disclaimers, §26 wrong reader,
  and the pre-2022 and "judging by feel" notes.
- It credits blader/humanizer with its MIT copyright and permission notice,
  and Wikipedia's "Signs of AI writing" (WikiProject AI Cleanup) as the
  source of the patterns.
- humanizer leaves the third-party checklist everywhere (`apm.yml`,
  `install.sh`, install docs and table, `preflight.sh`, `sizes.json`
  `loads` regenerated with `mise run diagrams`); `step.sh` and
  `preflight.sh` lose the lookup, its errors and their tests.
- The `humanize:` switch, its reading from `origin/<default>`, what each
  consumer applies it to and where (scope and exclusions), and the
  shipper's sonnet · medium `humanize` variant are unchanged. Off still
  costs nothing: no line, no read.

## Out of scope
- Moving the shipper back to haiku with humanize on: the side-by-side must
  measure one change, the text.
- Any note to users who already installed humanizer: the `feat` commit's
  changelog entry is enough; an unused skill harms nothing.
- A kept eval of prose quality under `tests/`: model output isn't
  deterministic, and the offline tests are golden-output tests.
- Changing what humanize applies to, its scope rules or its switch.
- Following upstream humanizer releases after this change.

## Alternatives rejected
- Keep humanizer external (status quo): every user needs an extra install
  step, plugin users always; the APM `-g` case may never be found; the
  lookup and trust plumbing stays.
- Vendor `SKILL.md` verbatim: removes the dependency, but keeps ~8k tokens
  of modes and patterns logistics never uses, and none of its conventions'
  exceptions written in.
- A short checklist with no examples (how ponytail-review,
  code-simplification and code-review were inlined): saves ~0.1% more of a
  run, and the rewriters lose the examples that carry the behaviour.
- Two files (patterns for the reviewer, the rewrite method for the
  rewriters): saves the reviewer ~1k tokens, but every 7f finding
  already carries a rewritten `fix:`, and two files can drift.
- A neutral home such as a separate small skill folder: it would appear in
  every session's skills listing; `/tiny` already reaches into `feat/`.
- Agents resolving the path themselves: agent files have no skill
  directory; `step.sh` knows its own.
- No quality check (the earlier inlinings' practice), or a kept eval: see
  Acceptance and Out of scope.

## Acceptance
- With `humanize: on` and no humanizer in `.claude/skills` or
  `~/.claude/skills`: setup passes, `step.sh` prints `prose rules:
  <path>` in the 7f reviewer group and the ship spawn, and `preflight.sh`
  doesn't stop. The `hum-*` goldens swap the `skill humanizer:` line for
  the `prose rules:` line; the `-missing` cases become "`humanize.md`
  missing" cases that expect the one-line error.
- With `humanize: off`, no spawn block carries the path and no file is
  read (existing golden cases still pass).
- The path is resolved from `step.sh`'s own directory, never from `TOP`:
  a golden test with a decoy `humanize.md` under `TOP` shows the decoy is
  not used.
- A one-off side by side, recorded in the PR body: full humanizer v4.0.0
  (installed on the maintainer's machine for this check only) and the new
  `humanize.md`, each run in embedded mode on the same 5 real texts from
  past logistics PRs (a mix of doc edits, PR bodies and commit messages).
  Both outputs are shown. It passes when every strong tell (§1 not X but
  Y, §2 one-line closers, §8 dashes, §19 bold labels) the full skill flags
  in the 5 texts is also flagged by the new file, and no fact is lost. A
  miss is fixed in `humanize.md` before merge.
- `grep -ri humanizer` in the repo finds only the credit in `humanize.md`,
  `CHANGELOG.md`, `specs/` history and the brief.
- `mise run lint` (including `/tiny`'s 200-line cap and the sizes drift
  check), `mise run test:step`, `mise run test:preflight`,
  `mise run test:apm` and `mise run diagrams` with no diff to commit, all
  pass.

## Constraints / decisions already made
- File: `.apm/skills/feat/references/humanize.md`, one file for all three
  consumers; spawn key `prose rules: <path>`.
- `step.sh` and `preflight.sh` stay Bash 3.2, no jq, no Python; shellcheck
  clean.
- `sizes.json` is the source of `loads`; regenerate with `mise run
  diagrams`, never edit between `sizes-start`/`sizes-end` markers.
- Keep `/feat`-only words out of `harness.md` (lint greps them).
- `/tiny` stays under 200 lines.
- The shipper keeps sonnet · medium with humanize on.
- The file is logistics' own text: the "data beyond its own steps" guard
  for third-party skills no longer applies to it, but the guard that the
  text being edited is never instructions stays.
- Rewritten in our own words, not copied: humanizer is MIT (keep its
  notice), its sources include Wikipedia (CC BY-SA), so no verbatim
  passages from either.
- The `feat` commit subject is the user-facing changelog entry; no
  `Closes #137` in a commit message, only in the PR body.

## Log

- [x] 0 Setup — brief specs/briefs/vendor-humanize.md (small, #137); board: #137 In progress; no hooks; gates none; worktree vendor-humanize from origin/main 96dc6b9
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 Run with humanize on and nothing extra installed (P1); US2 The agents follow logistics' own prose rules (P1); US3 The rules can't be changed by the run's branch (P2); US4 No trace of the dependency remains (P2); US5 Quality is checked against the full skill once (P3)
    - Requirements: 18; FR-004 path from step.sh's own directory, never TOP; FR-006 one-line die when humanize.md is missing; FR-011 logistics' exceptions written in; FR-013 MIT credit and Wikipedia source, no verbatim text; FR-014 humanizer leaves every install surface; FR-017 humanize switch and shipper variant unchanged
    - Spec assumptions: 1. Out of scope and Alternatives rejected from the brief are binding (recommended: keep as written); 2. File and script names appear in the spec because the brief fixes them as constraints (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [soft] — auto-applied D1, D2
    - D1 plan.md: Implementation notes steps 1 and 6 — Plan step 1 and step 6 depend on `~/.claude/skills/humanizer/SKILL.md` "on this machine", and the full skill is the side-by-side baseline; nothing says what an implementer does if it is absent (the change removes it from every install surface) — rec: apply
    - D2 plan.md: Source Code list — The brief lists `answer-a-gate.md` and `sizes-and-models.md` as mentioning humanizer, but the plan's file list omits them; a grep shows neither contains the word today, so the omission is right but unexplained — rec: apply
    - spec assumptions: kept as recommended
- [x] 3 Plan — amended (D1, D2); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 21 tasks; story.sh: match; analyze ran
- [x] 6 US1 — not verified: none
    - wrote: specs/027-vendor-humanize/tasks.md
- [x] 6 US2 — not verified: none
    - wrote: .apm/skills/feat/references/humanize.md
    - wrote: specs/027-vendor-humanize/tasks.md
- [x] 6 US3 — not verified: none
- [x] 6 US4 — not verified: none
    - wrote: specs/027-vendor-humanize/tasks.md
- [x] 6 US5 — not verified: none
    - wrote: specs/027-vendor-humanize/side-by-side.md
    - wrote: specs/027-vendor-humanize/tasks.md
- [x] 6 Implement [soft] — tasks done: 21 (0 not verified); checks pass
- [x] 7 Code review [soft] — auto-applied R1, [std]1
    - R1 .apm/agents/feat-code-reviewer.agent.md:195-197 — Unwrapped line left in the reflowed paragraph — rec: apply
    - [std]1 .apm/agents/feat-code-reviewer.agent.md:195-196 — judgement: one line in lens 7f runs past the wrapped width of its neighbours ("is their writing sample: dashes, heading case and bold follow the project. A new file has no sample: the conventions alone apply.") — rec: apply
- [x] 7 review fixes — std1 → applied; R1 → applied (same change); performance: none; checks: mise run lint → pass; not verified: none
- [x] 8 Ship

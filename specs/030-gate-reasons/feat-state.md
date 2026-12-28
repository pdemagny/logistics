# /feat state: Gates set per reason: code review decides findings a project marks soft, by section or by why

- Branch: gate-reasons Worktree: /home/pierre/Projects/logistics/.claude/worktrees/gate-reasons
- Size: medium
- Agents: specifier ae22ca4c1b50012a7, planner a1465e7eef039a010, tasker a2443227fe3c9fa40 (for SendMessage)
- Current phase: done (shipping)
- Conventions: Conventional commits type(scope): short message, one logical change per commit, never co-authored, stage only task files; PR body says Closes #N, never a commit message. In the worktree call /usr/bin/git directly, one plain command per call (no pipes, heredocs, globs). rm/cp/mv are aliased -i: use command rm -f etc.; shell is zsh, quote variables. Before committing: mise run lint and mise run test:apm plus the offline tests (test:step, test:preflight, test:state, test:ship, test:sizes, ...). step.sh/ship.sh/preflight.sh: Bash 3.2, no jq, no Python, shellcheck clean; an agent report format change updates the agent, step.sh, tests/step and the skills together; /feat and /fix stay thin. sizes.json is the source (mise run diagrams regenerates sizes.tsv and marked blocks; never edit between sizes-start/end). harness.md, rebase.md, move.md hold no /feat-only words. /tiny length is capped by lint. New docs pages need title, weight, a For: line and a row in their folder table. CHANGELOG is generated; never bump versions by hand.
- Allowed Spec Kit hooks: none
- Map: none
- Issue: #161
- Gates: none

## Brief

- Size: medium — ~45 tasks expected: a new `gates:` notation (parser, names, refusals), per-reason resolution in `step.sh`, the reviewer's recommendation format, both skills, docs and the gates fixtures in four test suites; no new dependency or service
- Short name: gate-reasons
- Kind: feat
- Issue: #161

## Why
Over 145 `/feat` and `/fix` runs (2026-11-23 to 2026-12-26), 59 gates
stopped on a code-review finding, 26 for that reason alone, and none was
overruled. A security finding stops the run even when its `rec` is
`apply`, and "ok" doesn't answer a `user` finding, so the user is asked a
second time per id (7 times). #161 proposed that code review always decide
for itself. The maintainer does not want that as the default for every
user and every project: how much code review may decide without asking is
a choice each project makes, and within a project it differs by kind of
finding (prose and readability can be decided; bugs on a large feature,
or reviewers who disagree, should stop).

## Today
- `merge_rules` (`.apm/skills/feat/scripts/step.sh`, ~line 2947) turns a
  finding into `user (<why>)` when reviewers disagree on the same spot,
  when a high-confidence Bug is `skip`, when the `rec` is invalid, or when
  a Security finding is `skip`; the reviewer can also write `user (<why>)`
  itself (`feat-code-reviewer.agent.md`, *Recommendation*).
- `review_gate` (~line 3489) stops on any `user` finding, any Security
  finding whatever its `rec`, and (on `/feat`) any acceptance criterion
  not met. A `user` finding names no leaning, so "ok" can't answer it
  (`harness.md`, *Review findings*).
- `gates:` in `.logistics.yml` (parsed by `tracker.sh gates`, read by
  `preflight.sh step_gates`, cells checked by `canon_gates` in `step.sh`)
  takes one scalar per phase number (`soft | hard | auto`, or a per-size
  mapping). `soft` only removes the stop the size adds; no setting reaches
  a finding (`docs/use/configure/gates.md`). Phase numbers are ambiguous
  across skills: `4` is the design review in `/feat` and the code review in
  `/fix`.

## Behaviour
### Default (no setting), every project
- Every code-review finding ends with a leaning. A decision the reviewer
  can't make is `user apply (<why>)` or `user skip (<why>)`; `step.sh`'s
  own `user` cases carry the leaning the rules below give them.
- Decisions still stop the run, as today. "ok" at that gate takes every
  leaning (fixes `apply`, leaves `skip`, `user` included); `fix <id>` /
  `leave <id>` still override one. No second ask per id.
- Two kinds of finding are never covered by "ok" and each needs its own
  answer (`fix <id>` / `leave <id>`), whatever the configuration: a
  Security finding that would be left unfixed (#64), and a finding with no
  valid recommendation (it has no leaning to take). Each always stops.
- A Security finding with `apply` is fixed without stopping and listed in
  the PR.

### The `gates:` notation (one notation, breaking)
- Phases are keyed by their heading's name, in kebab-case, never by number:
  `/feat` `specify`, `plan`, `design-review`, `tasks`, `implement`,
  `code-review`; `/fix` `assess`, `fix`, `test`, `code-review`.
- A phase never takes a value of its own: it is a mapping of **reasons**,
  each `soft | hard | auto` or a per-size mapping (`{ small: soft, large:
  hard }`, a size left out is `auto`). Every reason means the same thing:
  does it stop the run at this gate.
- `size` is the reason "this run is this size", accepted on every settable
  phase: `size: hard` = this size stops here (was `3: hard`), `size: soft`
  = the size adds no stop here (was `3: soft`).
- `code-review` (both skills) also takes finding reasons:
  - section keys: `bugs`, `spec`, `standards`, `security`, `performance`,
    `cuts`, `readability`, `prose`;
  - why keys: `disagree` (reviewers disagree), `bug-skip` (a
    high-confidence bug the reviewer would skip), `judgement` (the reviewer
    wrote `user`), `criterion` (`/feat` only: an acceptance criterion not
    met; under `fix` it is refused as an unknown key).
- Refused, with its line and a hint, and the run stops before it starts:
  a phase number, a scalar on a phase, a finding key outside
  `code-review` (`design-review` included), `criterion` under `fix`, an
  unknown key or value.
- Migration: the refusal names the exact replacement for the old key, per
  skill, so the fix is a one-line edit: `feat` `2`…`7` → `specify`,
  `plan`, `design-review`, `tasks`, `implement`, `code-review`; `fix`
  `1`…`4` → `assess`, `fix`, `test`, `code-review` (`4` is
  `design-review` in `feat` but `code-review` in `fix`); a scalar or size
  mapping moves under `size:` (`feat: { 7: hard }` → "write `code-review:
  { size: hard }`"). Nothing in `.logistics.yml` besides `gates:` changes.

```yaml
gates:
  feat:
    plan:
      size: hard
    implement:
      size: { large: soft }
    code-review:
      prose: soft
      readability: soft
      bugs: { small: soft, medium: soft, large: hard }
      disagree: hard
  fix:
    assess:
      size: soft
    code-review:
      prose: soft
```

### How a finding resolves at code review
1. Any matching key the project **wrote** as `hard` → stops. A section
   key's `hard` matches every finding in that section, decision or not
   (`security: hard` brings back today's stop on every security finding).
2. Else any matching key written as `soft` → its leaning is taken and
   logged. A section key's `soft` matches that section's decisions only
   (its plain findings never stopped; the docs say so, so `prose: soft` is
   not read as "hide prose findings"); a why key's `soft` matches findings
   with that why, in any section.
3. Else the default: a decision (disagree, bug-skip, judgement, criterion)
   stops; a plain `apply`/`skip` finding doesn't.
- Never configurable (no key): a Security finding left unfixed, a finding
  with no valid recommendation, an unparsable report, a failed check.
- Leanings for `step.sh`'s own cases: reviewers split `apply`/`skip` →
  `apply` wins; two `apply` with different fixes → the fix of the earlier
  lens (7a, 7b … 7f), the other logged as not taken; `bug-skip` → the
  reviewer's skip; `criterion` → sent to the implementer as a fix.
- `size: hard` on `code-review` still stops the run there (what
  `7: hard` / `4: hard` did); the findings' own resolution is shown at
  that gate as today.

### Visible record
- Each decision taken without the user (a decision resolved `soft`, a
  Security `apply` fixed without a stop) is listed in the state file's
  code-review Log line and in the PR body's code-review record: id,
  section, why it was a decision, what was done (fixed / left) and the
  reviewer's why, so the PR's reviewer can disagree there. Security items
  keep today's form (id, file, title; no exploit detail).
- Where `step.sh` made the decision, the logged why is fixed wording:
  `reviewers disagree: <lens>'s fix taken, <lens>'s not` (or `apply taken
  over <lens>'s skip (<its why>)`), `bug-skip: reviewer's skip kept
  (<its why>)`, `criterion not met: sent to the implementer`.
- Setup's "Gates in force" line shows the reason keys as written, by phase
  name.

## Out of scope
- Finding reasons on other gates (`design-review`'s findings, `tasks`'
  CRITICAL/HIGH): the notation allows them later; this brief refuses them.
- A shared block for both skills' `code-review` (written once each).
- YAML anchors or other YAML beyond what the hand-written parser reads.
- The design-review gate's behaviour (unchanged; that is where the user
  overrules most).
- `/tiny`'s own flow beyond the reviewer's new `rec` format.

## Alternatives rejected
- #161 as written (code review always decides, default for everyone) —
  the maintainer won't impose silent approval on every project.
- Default exactly as today (only opt-in changes) — the second ask per id
  and the stop on a Security `apply` are friction no project wants, and
  no decision becomes silent by them.
- One axis only (sections, or why it became `user`) — the user wants both;
  the why is derivable in `step.sh` with no new report field.
- Severity/confidence as the axis — only Security and Bugs carry it.
- "Apply wins" or "most specific wins" when keys conflict — written `hard`
  beats written `soft`, so no single `soft` silences what the project
  marked `hard`, and there is no precedence table to remember.
- Plain "any `hard` wins", defaults included — the default `hard` on the
  why keys would make `prose: soft` do nothing.
- A section's `hard` matching only its decisions — then today's "stop on
  every security finding" could not be restored.
- A top-level `review:` block with `ask`/`apply` — it is a gate under
  another name; one vocabulary (`soft`/`hard`) and one place per gate.
- A phase scalar plus a reason mapping (`7: hard` beside `7: { prose:
  hard }`) — same words, two meanings in one file.
- A separate `reasons:` block, or flat dotted keys (`feat.7.prose`) — a
  gate spread over two places, or a second syntax.
- Keeping the old scalar / numeric form as a silent alias — two notations;
  the refusal's hint makes the edit one line, and `!` marks the break.
- Renaming headings for the keys (`apply-fix`, `story`) — keys would stop
  matching what the gate prints.
- Reviewers split 1–1: skip wins, or stop anyway on two different fixes —
  a found problem shipped unfixed by a silent decision is the worst
  outcome; stopping would make `disagree: soft` not soft.

## Acceptance
- A config using a phase number, a phase scalar, a finding key under
  `design-review` (or any phase but `code-review`), `criterion` under
  `fix`, or an unknown key/value is refused with its line and the
  replacement hint; `tests/tracker` (parser) and `tests/preflight` (setup
  stop) cover each.
- With no `gates:` section: a review whose only findings are plain
  `apply`/`skip` and Security `apply` goes on without a gate, the Security
  fix logged; a `user` finding stops, and "ok" alone answers it with its
  leaning; a finding with no valid recommendation stops and "ok" alone is
  refused until it has its own answer.
- `tests/step` covers: a Security `apply` (fixed, no stop), a Security
  `skip` (stops, needs its own answer, even under `security: soft`), a
  `judgement` decision under `prose: soft` (decided, logged), the same
  with `judgement: hard` (stops), `disagree: hard` beating
  `readability: soft`, `security: hard` stopping on a Security `apply`,
  per-size cells (`bugs: { large: hard }` on small vs large), the
  disagreement leanings (apply over skip; earlier lens's fix), and
  `size: hard` on `code-review`.
- The state file and the PR body list each decision taken without the
  user, with what was done and why (`tests/ship` or `tests/step` fixture).
- Every existing fixture and doc example using the numeric or scalar form
  is migrated; `mise run lint` and every `mise run test:*` pass.

## Constraints / decisions already made
- Shell rules hold: `step.sh`, `preflight.sh`, `tracker.sh` stay Bash 3.2,
  no jq, no Python; shellcheck clean.
- The parser keeps mapping names to the numeric cells `step.sh` reads;
  `canon_gates` gains the finding-reason cells.
- The reviewer's report format changes (`user apply|skip (<why>)`): change
  `feat-code-reviewer.agent.md`, `step.sh` (`REC_RE`, `merge_rules`),
  `tests/step`, `harness.md` *Review findings*, both skills and `/tiny`
  (its fresh review spawns that agent) together.
- Coordinators stay thin: the resolution lives in `step.sh`.
- A file in a repo you didn't write can soften any configurable reason,
  never one on the "Never configurable" list (Behaviour, *How a finding
  resolves*); setup shows what is in force.
- Breaking for anyone with a `gates:` section: the main commit is
  `feat!`, and `docs/use/configure/gates.md`, `docs/develop/workflow/`
  (*Configuring the gates*) and `answer-a-gate.md` are rewritten to the
  new notation.
- No `Closes #161` in a commit message; the PR body carries it.

## Log

- [x] 0 Setup — brief gate-reasons.md (medium, #161); board users/pdemagny/projects/2, #161 set to In progress; no hooks; gates none
- [x] 2 Specify [soft] — spec.md written
    - Stories: US1 Fewer, clearer stops at code review with no configuration (P1); US2 A project marks finding reasons soft or hard (P1); US3 One notation by phase name, with refusals that say the fix (P1); US4 The PR shows what was decided without the user (P2)
    - Requirements: 24; FR-003 Security-unfixed and no-valid-rec never covered by "ok"; FR-009 hard beats soft, section soft covers decisions only; FR-014 leanings for step's own decisions; FR-018/019 refusals with per-skill migration hints; FR-016 decision record in state Log and PR body
    - Spec assumptions: 1. Section keys are the eight sections the reviewer already prints (recommended: keep as written); 2. Reviewers split 1-1 resolve to apply (recommended: keep as written); 3. design-review and tasks findings keep today's behaviour (recommended: keep as written)
    - Unchecked checklist items: none
- [x] 3 Plan — merged with 4; assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 4 Design review [hard] — D3, D4, D5, D6, D9, D10 need you
    - D1 contracts/review.md: Lines printed and logged — A Security finding resolved `soft` as a decision (a `user apply (<why>)` in the Security section under `security: soft` or `judgement: soft`) matches the generic `decided:` form, which carries the reviewer's free-text why into the state file and the PR body; contracts/review.md only says the Security form applies to "Security (today's form)" and its example is a plain `apply`, so an implementer can write exploit detail into the PR, against FR-016's "no exploit detail"
    - D2 contracts/review.md: `state.sh review-summary <state file> <phase>`; research.md: R10, R11 — A Security `apply` now passes with no gate, and the `decided:` line records `fixed` at the gate, before the fix-mode implementer runs. The implementer may still report the id `reverted (<why>)` (feat-implementer.agent.md, Fixes (fix mode)), and step.sh does not stop on that. The Security finding then ships unfixed without the user ever seeing it, which breaks R10's "never a silent skip of a security finding", and the PR body's "Decided without asking" still says `fixed` while "Not applied" says `reverted`
    - D3 contracts/prompts.md: Prompts (feat-code-reviewer) and Docs (docs/use/configure/gates.md) — The reviewer's prompt makes a cut that deletes a test, a check or a file `user apply|skip`, never `apply`, so that removing a control always reaches the user. Under this design, `cuts: soft` or `judgement: soft` lets such a deletion through on its leaning with no stop. It is still logged in the PR, but a project that softens cuts for small simplifications also loses the stop on removing a validation or a guard test, and none of the documents mentions it
    - D4 plan.md: Design, Notation; research.md: R3 — Flow-line parser with one nested size mapping exists only so the migration hint is a one-line edit; it adds comma-outside-braces splitting, a both-forms-on-one-phase refusal and a second parse path in a Bash 3.2 hand parser — rec: user (FR-019 says the replacement is exact and the brief's example is a flow line; dropping flow input weakens the spec's one-line migration)
    - D5 spec.md: FR-006, US2 scenario 5; research.md: R1, R2 — Per-size mapping on every finding reason (12 reasons x 3 sizes, `feat.7.<reason>.<size>` tokens, `reason_cell` lookups, canonical-order checks in two copies of `canon_gates`) is the bulk of the token grammar; the only example needing it is `bugs: { large: hard }`, and no run history shows a per-size need — rec: user (removes an acceptance scenario and part of FR-006)
    - D6 research.md: R7, R9; spec.md: FR-014, FR-016 — Three rarely firing keys (`disagree`, `bug-skip`, `criterion`) each carry bespoke code: R9's earliest-apply pairing across three or more reports, the fixed record wordings of FR-016, and R7's `A<n>` findings with their own print and apply order, resume reader and implementer path; R9 itself notes a code-review disagreement is rare — rec: user (removes keys the spec and issue name)
    - D7 plan.md: Setup (FR-017; R6) — A second rendering of every cell by name (`<tokens> | <shown>`), a new `gates shown:` preflight line, and both skills and harness.md carrying two gate values exist only to print names in "Gates in force" — rec: skip (the plan already builds both in `cmd_gates` and the cost is small; the line split is covered by preflight tests)
    - D8 research.md: R11; plan.md: Record — A new `**Decided without asking**` group in `review-summary`, with `decided:` sub-lines that the reader must skip as finding text, adds a parser change and a PR-body section next to the existing `**Applied without asking**` group — rec: apply
    - D9 plan.md: Scale/Scope; spec.md: US2, US3 — Size is "~45 tasks" across four scripts, three prompts, seven docs pages and four suites for a setting that none of 145 runs showed a need for beyond the default change (which is the user-visible win in US1) — rec: user (splitting changes the brief's scope)
    - D10 spec.md: US2 scenario 5 and FR-015; contracts/review.md: Resolution at the gate — Acceptance scenario 2.5 and the brief's `bugs: { large: hard }` example cannot show anything on `/feat`: a large run already stops at code review through the size reason, and contracts/review.md adds `<key>: hard` and `need you` reasons on `/feat` only when the size reason is not in force. FR-015's "findings' own resolution is shown at that gate" is also undefined (what is printed when `size: hard` holds on `/feat`). Fix: reword scenario 2.5 to use `size: { large: soft }` with `bugs: { large: hard }`, or compare small and medium; say in review.md and in docs/use/configure/gates.md that on `/feat` finding reasons are not listed while the size reason holds, whereas `/fix` always lists them; define FR-015's "shown" as the finding lines with their final recs and no resolution reasons. The test must use the discriminating configuration. — rec: user (changes an acceptance scenario of the spec)
    - D11 contracts/prompts.md: `.apm/skills/tiny/SKILL.md`; spec.md: FR-003, FR-020 — `/tiny` never gates on a Security finding that would be left unfixed, but the reviewer prompt now says one "always stops for the user" (FR-003, FR-013, "whatever the configuration"). `/tiny` has no `step.sh`: its Gate line (.apm/skills/tiny/SKILL.md:167) names only a `user` finding or a red check, so a Security `skip` from the shared reviewer would be skipped silently, and a finding with no valid recommendation likewise. The plan's tiny change ("show a user finding's leaning") misses this. Fix: in prompts.md and the plan's tiny edit, have the Gate line also name a Security finding left unfixed and a finding whose `rec:` is not one of the four values; `/tiny` is 197 lines against a cap of 200, so fold it into the existing sentence. — rec: apply
    - D12 contracts/review.md: Merging table rule 3; research.md: R9 — Two reviewers that both lean `skip` on the same spot with different whys would still become a `disagree` decision, and "reviewers disagree: skip kept" (R9) stops by default. They agree on the outcome, so this adds a stop the feature is meant to remove. FR-014 covers only apply/skip splits and two applies with different fixes, so an implementer has to choose. The same applies to `apply` versus `user apply (<why>)` with an identical fix, where rule 2 compares `M_RAW`, finds them different, and logs the second as "not taken". Fix: in `merge_rules 0`, compare leaning rather than raw rec for rule 2. Same section, same spot, same leaning and (for apply) same fix drop the later one, keeping the earlier finding's why. Only a leaning split, or two applies with different fixes, is a `disagree`. Add a golden. — rec: apply
    - D13 contracts/review.md: Lines printed and logged, `state.sh review-summary`; research.md: R11 — The `**Decided without asking**` PR group repeats what "Applied without asking" already prints for the same ids. A soft gate's `auto-applied <ids>` already lists the Security fix (id, file, title) and every soft-resolved fix. For a plain Security `apply` the `decided:` line adds nothing, since FR-016 says Security items keep today's form. It adds a second sub-line kind that `log_apply`, `log_ids`, `rejected_lines` and `review-summary` must each skip. Fix: write `decided:` sub-lines only for decisions resolved soft (they carry section, why and the reviewer's why). In `review-summary`, print those ids once, in the Decided group, and not in the Applied or Skipped groups. A plain Security `apply` stays in the Applied list, still satisfying FR-004 and FR-016. Say this in review.md and data-model.md. — rec: apply
    - D14 plan.md: Source code and Design (Prompts); contracts/prompts.md: feat/SKILL.md and fix/SKILL.md bullets — The Phase 7 *Hard* paragraph of feat/SKILL.md (lines ~339-341) says "Your call: every finding with its `rec`, `user` first", and fix/SKILL.md:415 lists the reasons with `S<n> security` and "`user` first". The new harness order is own-answer findings first, then `user` ones. The plan edits the fix bullet but says feat's phase 7 Hard "stays a pointer". As written, feat/SKILL.md and harness.md would disagree on the order, and the mention of `S` findings as a reason no longer exists. Fix: add feat/SKILL.md's *Hard* paragraph to the plan's file list, and in both skills replace "`user` first" with "in the harness's order (Review findings)". The phrases `reviewers disagree`, `same spot` and `no valid recommendation` stay out of both skills and harness.md (mise.toml line 42 greps for them). — rec: apply
    - D15 spec.md: Overview, Key Entities, Edge Cases — "Decision", "leaning", "plain finding" and "own answer" carry the whole resolution model, but the spec defines "decision" only by a parenthetical list inside FR-009 and as a field in Key Entities. US1 and the Overview use "decisions" and "leaning" before that. Fix: add to Key Entities (or the Overview) one-line definitions: decision = a finding that has a why (disagree, bug-skip, judgement, criterion); plain finding = any other; leaning = apply or skip taken from the final rec. Also reword the Edge Case "Reviewers split 1-1 ... stopping is not forced" to "stops by default as a `disagree` decision, and resolves to `apply` when `disagree: soft`". — rec: apply
    - answer: approved (user: "ok")
    - answer: fix D3 (user: "ok")
    - answer: fix D10 (user: "ok")
    - answer: leave D4 (user: "ok")
    - answer: leave D5 (user: "ok")
    - answer: leave D6 (user: "ok")
    - answer: leave D9 (user: "ok")
    - answer: leave D8 (user: "ok")
    - outcome: picked D1, D2, D3, D10, D11, D12, D13, D14, D15; rejected D4 (user: "ok"), D5 (user: "ok"), D6 (user: "ok"), D7 (as recommended), D8 (user: "ok"), D9 (user: "ok")
- [x] 3 Plan — amended (D1, D2, D3, D10, D11, D12, D13, D14, D15); assumptions needing you: none; constitution: pass; blockers: none; size trigger: none
- [x] 5 Tasks [soft] — 45 tasks; story.sh: match; analyze ran
- [x] 6 US3 — not verified: none
    - wrote: specs/030-gate-reasons/tasks.md
- [x] known red — on 33e84dfbd0f73f721bac54e6a19b027254650717 (6-US3): none
- [x] 6 US1 — not verified: none
    - wrote: specs/030-gate-reasons/tasks.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-soft.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-user.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a-user.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-lean.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a-lean.md
    - wrote: tests/step/expected/feat7-large-user.out
    - wrote: tests/step/expected/feat7-large-user.log
    - wrote: tests/step/expected/fix4-large-user.out
    - wrote: tests/step/expected/fix4-large-user.log
    - wrote: tests/step/expected/merge-rule-2-lean.out
    - wrote: tests/step/expected/merge-rule-2-lean.log
    - wrote: tests/step/expected/review-default-soft.in
    - wrote: tests/step/expected/review-default-soft.log
    - wrote: tests/step/expected/review-default-soft.out
    - wrote: tests/step/expected/review-default-user-approved.in
    - wrote: tests/step/expected/review-default-user-approved.log
    - wrote: tests/step/expected/review-default-user-approved.out
    - wrote: tests/step/expected/review-default-user.log
    - wrote: tests/step/expected/review-default-user.out
- [x] 6 US2 — not verified: none
    - wrote: specs/030-gate-reasons/tasks.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7c+7d+7e+7f-gates.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7e-split.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a-bug.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-bug.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-notmet.md
    - wrote: tests/step/expected/gates-review-prose-soft.out
    - wrote: tests/step/expected/gates-review-prose-soft.log
    - wrote: tests/step/expected/gates-review-prose-soft.in
    - wrote: tests/step/expected/gates-review-judgement-hard.out
    - wrote: tests/step/expected/gates-review-judgement-hard.log
    - wrote: tests/step/expected/gates-review-disagree-hard.out
    - wrote: tests/step/expected/gates-review-disagree-hard.log
    - wrote: tests/step/expected/gates-review-security-hard.out
    - wrote: tests/step/expected/gates-review-security-hard.log
    - wrote: tests/step/expected/gates-review-bugs-large.out
    - wrote: tests/step/expected/gates-review-bugs-large.log
    - wrote: tests/step/expected/gates-review-fix4-hard-key.out
    - wrote: tests/step/expected/gates-review-fix4-hard-key.log
    - wrote: tests/step/expected/gates-review-criterion-soft.out
    - wrote: tests/step/expected/gates-review-criterion-soft.log
    - wrote: tests/step/expected/gates-review-criterion-soft.in
- [x] 6 US4 — not verified: none
    - wrote: specs/030-gate-reasons/tasks.md
    - wrote: tests/state/expected/rs-tagged-decided.txt
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-sec-user.md
    - wrote: tests/step/fixtures/agents/implementer/fix-sec-reverted.md
    - wrote: tests/step/expected/gates-review-security-decided.in
    - wrote: tests/step/expected/gates-review-security-decided.log
    - wrote: tests/step/expected/gates-review-security-decided.out
    - wrote: tests/step/expected/fixes-sec-reverted.log
    - wrote: tests/step/expected/fixes-sec-reverted.out
    - wrote: tests/step/expected/fixes-sec-reverted-approved.log
    - wrote: tests/step/expected/fixes-sec-reverted-approved.out
- [x] 6 Implement [soft] — tasks done: 45 (0 not verified); checks pass
- [!] 7 Code review — report missing: 7-7e.md; fresh spawn 1 of 1
- [x] 7 Code review [hard] — B1 need you; S1 security
    - B1 .apm/skills/feat/scripts/step.sh:3040-3050 — Rule 2 now drops any later skip-leaning finding on an overlapping spot in the same section, with no check on report, lens or title: two distinct findings from one reviewer (e.g. two Security `skip` findings on a.sh:10 and a.sh:8-12, or a high-confidence Bugs `skip` after a medium one) collapse into the earlier one, so the dropped Security finding is never shown, logged or published in the PR, and a `bug-skip` decision silently disappears (before, different whys kept them apart) — rec: user (contracts/review.md row 2 and FR-026 ask for this merge as written; narrowing it changes the design)
    - B2 .apm/skills/feat/scripts/state.sh:802-811 — The reverted rewrite for a decided record splits on the first ` — `, but a Security record is `<id> <file> — <title> — fixed` and a finding title may itself hold ` — ` (fsplit keeps it in FQ_TITLE); then `act` is part of the title, not `fixed`, and the PR body still says `fixed` for a Security fix the implementer reverted — rec: apply
    - S1 .apm/skills/feat/scripts/step.sh — An auto-applied S fix the fix-mode implementer leaves out of its Fixes line, or reports with a status other than `reverted`, ships unfixed with no stop (before this change every Security finding stopped at the gate; the Fixes field is only checked for presence, step.sh:1101)
    - C1 .apm/skills/feat/scripts/state.sh:104-107 and .apm/skills/feat/scripts/step.sh:290-293 — shrink: the reason names are written out twice in each canon_gates, once in the `re=` regex and once in `GATE_REASONS`; build the regex from the variable, `(\.(${GATE_REASONS// /|}))?`, which Bash 3.2 supports — rec: skip (no line saved; the lists are in sync today and tests cover both copies)
    - R1 .apm/skills/feat/scripts/tracker.sh:307-309 — Comment says "1 when it has none" but means the function returns status 1 and leaves the variable unset — rec: apply
    - R2 .apm/skills/feat/scripts/state.sh:106-129 — canon_gates locals `ri x zr k` say little, and `k` (the phase-and-reason sort key) is compared with `pk` — rec: skip (a rename in a function that step.sh duplicates; both copies would need it and the logic is short)
    - R3 .apm/skills/feat/scripts/tracker.sh:514-522 — The indent-4 branch nests a case with an if inside a final cfg_err, so the reader must know cfg_err exits to see that "unknown key" is the fall-through — rec: skip (messages and behaviour are covered by tests; the gain is small)
    - [std]1 .apm/skills/feat/scripts/step.sh:293; .apm/skills/feat/scripts/state.sh:107 — judgement: canon_gates spells the twelve reason names again in its regex, beside GATE_REASONS in the same function, so adding a reason means editing two lists per script (four in all) — rec: apply
    - answer: approved (user: "ok, fix B1")
    - answer: fix B1 (user: "ok, fix B1")
    - outcome: picked B1, B2, S1, R1, [std]1; rejected C1 (as recommended), R2 (as recommended), R3 (as recommended)
- [x] 7 review fixes — B1 → applied; S1 → applied; B2 → applied; [std]1 → applied; R1 → applied; performance: none; checks: mise run lint → pass, mise run test:apm → pass, mise run test:step → pass, mise run test:preflight → pass, mise run test:state → pass, mise run test:tracker → pass, mise run test:ship → pass, mise run test:sizes → pass, mise run test:trail → pass, mise run test:spec-number → pass, mise run test:story → pass, mise run test:measure → pass, mise run test:secret-scan → pass; not verified: none
    - wrote: tests/step/fixtures/agents/code-reviewer/7a+7b-sameskip.md
    - wrote: tests/step/fixtures/agents/code-reviewer/7a-sameskip.md
    - wrote: tests/step/fixtures/agents/implementer/fix-sec-missing.md
    - wrote: tests/step/expected/merge-rule-2-same-report.out
    - wrote: tests/step/expected/merge-rule-2-same-report.log
- [x] 8 Ship

# Contract: prompts and docs

What each file says after the change. No new file in `.apm/`; no agent
added; `sizes.json`, `plugin.json`, `apm.yml`, `install.sh` and the
diagrams unchanged (the diagrams already say "findings that need you").

## Prompts

- **`.apm/agents/feat-code-reviewer.agent.md`**, *Recommendation*: four
  values. `apply` and `skip (<why>)` as today; a decision you can't make
  is `user apply (<why>)` or `user skip (<why>)`: the way you lean, and
  why it is the user's call (scope creep the user may want to keep, a
  trade-off between two valid designs). A cut that deletes a test, a check
  or a file is `user apply` or `user skip`, never `apply`. The sentence "A
  security finding stops the run whatever its `rec`" becomes: a Security
  finding with `apply` is fixed without a stop and listed in the PR; one
  you would leave unfixed always stops for the user. *Report*: `<rec>` is
  `apply`, `skip (<why>)`, `user apply (<why>)` or `user skip (<why>)`.
- **`.apm/skills/feat/references/harness.md`**:
  - *Gates in force*: the shown value is setup's `gates shown:` line;
    `S init` still gets `'Gates=<gates: value>'`.
  - *Review findings*: final recs as above; a design finding may still be
    `user (<why>)`. At a hard gate list first the findings of a `need their
    own answer` reason (fix or leave each), then the `user` findings with
    the way they lean and the reviewer's why, then the others with their
    `rec`. "ok" takes every leaning (`apply` and `user apply` fixed, `skip`
    and `user skip` left); a `user (<why>)` finding (no leaning) and an `S`
    finding that leans `skip` each need their own answer (`fix <id>` /
    `leave <id>`), one follow-up naming them (`step.sh` refuses too). The
    reasons: `<ids> need their own answer`, `<ids> need you` (decisions),
    `<key>: hard (<ids>)` (the repository's gates stop them); "ok" covers
    all but the first. While the size reason holds, the gate may list no
    finding reason but the first: show every finding with its `rec` in the
    same order. After the review fixes, `<ids> need their own answer`
    names a security fix the implementer reverted: show its why;
    `approved` leaves it unfixed (logged with the user's words), any other
    answer as that gate takes. The `S` publication notice unchanged; add:
    a soft gate's `decided:` lines are listed in the PR body. No
    `/feat`-only word and none of the banned phrases.
- **`.apm/skills/feat/SKILL.md`**: Setup keeps `gates shown:` beside
  `gates:` and shows it (harness, Gates in force). Phase 7 *Hard*
  paragraph (lines ~339-341): "Your call: every finding with its `rec`
  (with `large` or `gates: hard` too), in the harness's order (Review
  findings), "ok" rule and follow-up and `S` publication notice per the
  harness" (`` `user` first `` goes); phase 4 unchanged.
- **`.apm/skills/fix/SKILL.md`**: Setup as `/feat`. Phase 4's reasons
  bullet (line ~415): `` `large`, `gates: hard`, `<ids> need you`, `<key>:
  hard (<ids>)`, `<ids> need their own answer` ``: list every finding with
  its `rec`, in the harness's order (Review findings) (`S<n> security`
  and `` `user` first `` go).
- In both skills and harness.md, the phrases `reviewers disagree`, `same
  spot` and `no valid recommendation` stay out (`mise.toml`'s lint grep).
- **`.apm/skills/tiny/SKILL.md`**: the *Gate* sentence (line ~167) folds
  in the two own-answer kinds: "**Gate** only on a `user` finding (show
  the way it leans as your recommendation), a Security finding left
  unfixed, a finding whose `rec:` is none of `apply`, `skip (…)`, `user
  apply (…)`, `user skip (…)`, or a check you can't get green; the user
  decides." At most one line added; the file stays at 200 lines or fewer
  (197 today).

## Docs

- **`docs/use/configure/gates.md`**: rewritten: the notation (phases by
  name, reasons, `size`, per-size cells, the flow line), the two phase
  tables, the code-review reasons (sections and whys) with what each
  means, the resolution order (written `hard` beats written `soft`; a
  section's `soft` covers that section's decisions only, its plain
  findings never stopped; a why's `soft` covers that why in any section),
  under `cuts` and under `judgement`: `soft` also lets through, on its
  leaning, a cut that deletes a test, a check or a file (the reviewer
  marks those `user apply|skip`); on `/feat` the finding reasons are not
  listed while the size reason holds (a large run, `size: hard`), on
  `/fix` always, so a finding key shows on a large `/feat` run only with
  `size: { large: soft }`; the never-configurable kinds (and a security
  fix reverted after the gate stops the review fixes), the default, a
  migration table (old key → new, per skill), the refusals, "Gates in
  force", repos you didn't write.
- **`docs/develop/workflow/_index.md`**, *Configuring the gates*: example
  and bullets in the new notation; the gate table keyed by name (`plan`,
  `code-review`…); the code-review rows: default decisions stop, a Security
  `apply` doesn't, the never-configurable kinds; a paragraph on finding
  reasons and the `decided:` Log lines; phases table row 7: "hard on a
  decision (`user`), a security finding left unfixed or a finding with no
  leaning; a security `apply` is fixed and listed".
- **`docs/use/run/answer-a-gate.md`**, *Review findings*: `user` leans
  apply or skip and "ok" takes it; a security finding left unfixed and a
  finding with no recommendation need their own answer; the code review
  stops on a decision or a security finding left unfixed; a project can
  soften or harden finding reasons (link).
- **`docs/develop/workflow/feat-phases.md`** (code review part),
  **`docs/develop/workflow/fix.md`** (rows 93, 141),
  **`docs/use/start/first-feature.md`** (line 81),
  **`docs/use/run/fix-a-bug.md`** (lines 40–41): "a security finding" →
  "a security finding left unfixed"; merge rules as in contracts/review.md.
- **`docs/develop/workflow/state-file.md`**: the `Gates:` field's reason
  tokens; the `decided:` sub-line.

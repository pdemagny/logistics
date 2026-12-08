# Side by side: full upstream skill vs `humanize.md` (US5, SC-004)

Baseline: `~/.claude/skills/humanizer/SKILL.md` (blader/humanizer v4.0.0,
embedded mode, present on this machine; nothing installed). Candidate:
`.apm/skills/feat/references/humanize.md`. Both were applied by the same
agent, by hand, to five passages quoted from merged logistics PRs. Writing
sample: the surrounding PR text (plain, backticks for code, no dashes).
Pattern numbers are the upstream skill's section numbers.

## Text 1 (PR #139, Why)

> On the website the badges stacked vertically and every sidebar group was
> expanded. The README listed `/feat rebase` as a command you type, when a run
> keeps its PR on main by itself. "How a run goes" was a bare arrow string,
> and nothing said how logistics works inside.

- Tells: none strong. §6 triad: no. §8: no dashes.
- Upstream output: unchanged.
- `humanize.md` output: unchanged.
- Mapping: no pattern fires in either. Same result.

## Text 2 (PR #126, summary)

> Logistics' docs now serve two readers. `docs/use/` tells someone enabling
> logistics how to install it, run a feature, a fix or a tiny change, and
> change its defaults. `docs/develop/` explains how the coordinator, the
> agents, `step.sh` and the reports fit together. The README is a product
> page: what it does for you, the commands, how a run goes, and the quick
> start.

- Tells: list of four items at the end (real items, each a README section);
  "serve two readers" is plain.
- Upstream output: unchanged (§6 needs forced items; these are real).
- `humanize.md` output: unchanged ("Forced triads": keep the items that are
  true).
- Mapping: §6 considered and rejected by both. Same result.

## Text 3 (PR #125, summary)

> Humanizer (blader/humanizer v4.0.0, MIT) removes the patterns that make
> AI-written prose read like AI wrote it, from the prose /feat, /fix and
> /tiny write into a project: its documentation, commit subjects and bodies,
> and the PR title and body. It is opt-in per project: `humanize: on` in the
> project's `.logistics.yml`, read as committed on the default branch. Absent
> or any other value, nothing changes: no lens 7f, no row 4e, the shipper
> stays on haiku with no skill path, /tiny is as before, and humanizer is
> never checked for.

- Tells: colons as joints (several in two sentences), "nothing changes: ..."
  list of consequences (all real facts). No strong tell.
- Upstream output: unchanged, or at most the second colon split into a
  full stop.
- `humanize.md` output: unchanged (a lone weak tell in a plain sentence stays).
- Mapping: nothing fires strongly in either. Same result.

## Text 4 (PR #135, summary)

> A turn holds at most one Bash call next to its Reads: this is the pilot's
> hypothesis, with a fallback (every Bash call alone in its turn) if the Reads
> are refused.

- Tells: none.
- Upstream output: unchanged.
- `humanize.md` output: unchanged.
- Mapping: no pattern fires. Same result.

## Text 5 (PR #134, body), with the strong tells in the PR #131 and #126 review records

> Root cause (hypothesis, confidence medium): the agent prompts never told a
> subagent to load a deferred Write with ToolSearch, so the agent either
> failed the call or skipped it. Circumstantial evidence only; the deferral
> can't be triggered on demand.

- Tells: none strong; the hedge is a real, reported doubt.
- Upstream output: unchanged (§9 keeps real hedges).
- `humanize.md` output: unchanged (when unsure, leave).
- Mapping: no pattern fires. Same result.

## Strong-tell check

The five real texts held no §1 to §5 sighting, because /feat PR text is
already plain. To confirm `humanize.md` catches them anyway, one constructed
passage with one tell of each strong kind (not a real PR text):

> Let's dive in. This isn't a cache, it's a contract between the run and its
> reviewers. You might think the file is optional. It isn't. Good defaults
> are the quiet foundation of every tool. Simple, safe and ready to scale.

- Upstream: flags §4 (run-up), §1 (not X but Y), §5 (arguing with no one),
  §3 (saying), §2 (closer) and §6 (triad); rewrite: "The config file fixes
  what each reviewer reads. Defaults decide what most users get, so the
  shipped ones are the safe ones."
- `humanize.md`: flags staged run-ups, not X but Y, arguing with no one,
  sayings, one-line closers (and the forced triad) in the same places;
  rewrite identical in content to the upstream one.
- No miss; `humanize.md` unchanged by this step.

## Result

On all five real texts both outputs are the same (unchanged); on the
constructed strong-tell passage both flag all five strong tells. No strong
tell missed, so no edit to `humanize.md`. Limit: the real texts hold no
strong tell, so the comparison on real prose rests on "no false positives
in either", not on rewrites.

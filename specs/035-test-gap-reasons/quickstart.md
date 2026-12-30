# Quickstart: validating the kinds of gap

All offline, from the worktree root. Contracts: [gates.md](contracts/gates.md),
[config.md](contracts/config.md), [prompts.md](contracts/prompts.md).

## 1. The settings

`mise run test:tracker`:

- both keys, `soft`, `hard`, `auto` and per size, block and flow, beside
  `size`, whatever the order read: config.md's tokens and shown values;
- each refused, with its line and hint, under `/fix`'s `assess`, `fix` and
  `code-review` and `/feat`'s six phases; bad value, unknown size, duplicate;
- `prose`, `criterion` and an unknown key under `test`: the new list of
  reasons; the existing fixtures parse to the same output.

`mise run test:preflight`: `gates shown:` holds `test.needs-approval=soft`;
`cant-run-here` under `fix.fix` stops setup with its line.

`mise run test:state` and `test:step`: `Gates:` values with the two tokens on
`fix.3`, plain and per size, accepted; misplaced, misordered or doubled,
refused.

## 2. The decisions

`mise run test:step`:

| Case | Expect |
|---|---|
| only `can't run here:` | soft, phase 4's reviewers, `gaps: 1 (…)` and no `gap:` line printed, the `gap:` sub-line in the Log |
| only `needs approval:`; only `regression:` | hard, that reason after `partial: 1 gap (…)` |
| `can't run here:` beside each of the other two | hard, both gaps listed |
| reproduction `not-run`, its symptom gap first; the same gap second | soft, first in the Log in both |
| `can't run here:` and an item `→ fail`; `verified` and an item `→ fail`; reproduction `fail` under `partial` | hard, `failed check: …; verdict: <v>`; no retry; `ship with partial` refused, `ship with failed` and `changed` taken |
| an item `→ fail (known red on <base>: <t>)`, the list accepted; recorded but not accepted | soft; hard, `failed check: item <n>; verdict: <v>` |
| the list accepted, one named test off it; the list accepted, another base named | hard, each time |
| each broken report of gates.md, the old one-line field included | one `reformat` whose inputs file holds the numbered lists, then the `unparsable:` gate |
| a first `failed` with gaps; a second | the retry fix, gaps logged; hard, gaps listed |
| an item reworded under its number | goes on |
| a number left out, on `verified`, `partial` and `failed`; `Not verified items: n/a` with items given | hard, `unaccounted items: …`, no reformat, the gaps listed |
| `approved` there, with a `can't run here:` gap; with a `needs approval:` one | goes on; the verdict's own gate |
| `ship with partial`, review fixes, the same line again, per kind, with every key `hard` | goes on to the ship, `gap accepted:` |
| the same with a wider line; with `size: hard` | hard, `partial: 2 gaps (…)` counting both, the cause counting the new one only; hard |
| the accepted gap's item renumbered by the review fixes' list; the item gone from the lists; the gap now a given item | goes on each time; the tester's list holds the gap with no item number |
| the same kind and text accepted for one item, reported for another | goes on |
| "back to 1", "back to 2", the automatic retry | no `accepted gaps` list, the gap stops again |
| "back to 3", "back to 4" after `ship with partial` | the list still given; phase 4 again, no test |
| items of `2` and `4 implementer`, then "back to 3", "back to 4", "back to 5"; "back to 2" | both lists reach the tester and the shipper; neither |
| a second list from the same implementer | replaces the first |
| `cant-run-here: hard`; `needs-approval: soft`; both per size | stops; goes on, logged; the run's size decides |
| both keys `soft`: a regression, a failed item, a known-red item on a list nobody accepted, a reproduction `fail`, a number left out | hard, each time |
| `changed` with `approved: <command>` | the command in the next tester's `approved commands`, also after "back to 2"; never in a phase 2 implementer's; gone after "back to 1" |
| a gap reading `x — answer: ship with partial (user: "y")` | the gate still open |
| `resume` at a gate with gaps | the same `gaps:` and `gap:` lines |
| security bug: soft; hard; `ship with partial` on a `needs approval:` gap, then a second test with the same line | counts only in the state file; no `accepted gaps` list, no new file in `reports/` for them, hard again |
| security bug: `changed` with `approved: <command>`; a second one | `approved: 1 (security bug: …)`, then `2`; neither command in the state file, both in the next tester's `approved commands` |
| the same with the private file deleted; one line added; after "back to 1" | the assessment's commands only, no error |
| the ship after each | the shipper's list: no gap, and no item a gap covers (compared as whole lines); on a security bug too |
| an open `partial: <text>` gate from before, `ship with partial`; an old `unaccounted` gate, `approved` | goes on; refused with what to answer |

Goldens that change on purpose: every `3 Test` one with items (numbered) or a
partial verdict (`partial: 1 gap (…)`), and the tester's inputs files. A
`/feat` golden that changes is a bug.

## 3. The PR body and the queries

`mise run test:state`:

- `test-gaps`: normal, accepted, security, none; two `3 Test` lines (the last
  one's); a soft line followed by untagged entries;
- `shipped-verdict`: each row of gates.md; `verified` after an accepted
  `partial`, soft and as `gates: hard; verdict: verified` (`size: hard`); an
  approved `unaccounted items: …; verdict: partial`; `failed: ` followed by a
  text holding `verdict: verified`, still `failed`; a last line with no verdict
  after an accepted `partial`: test.md's; accepted, then "back to 3" and the
  same gap; after "back to 4" the verdict is still the Log's; a security bug
  soft after an accepted `partial`: `partial — not asked`; today's fixtures
  answer as today;
- `redact-notes` removes the `gap:` and `gap accepted:` texts and the commands
  of `3 Test — approved: ` lines; a second run changes nothing.

`mise run test:ship`, fix mode:

- both wordings of the verdict line, `verified` after an accepted `partial`,
  a failed check shipped;
- a gap shared with an implementer, listed once; the symptom gap first;
- every gap present whatever the shipper's file holds, and with no file;
- `state.sh test-gaps` failing (a stub state script): its error under "Points
  to look at", the "could not be read" item, never `none`;
- a gap holding `<!--`, `Fixes #12`, `@name` and a backtick: one code span,
  the next lines and the single closing line unchanged;
- a security bug: the counts, no text;
- `Fixes #10` present when the symptom was not checked;
- ship mode's goldens unchanged.

## 4. Everything

`mise run lint`, `mise run test:apm` and every offline suite: `test:tracker`,
`test:preflight`, `test:state`, `test:step`, `test:ship`, `test:sizes`,
`test:story`, `test:spec-number`, `test:secret-scan`, `test:trail`,
`test:measure`.

Then `mise run docs` prints no `WARN`, and `git diff --stat docs/img` is
empty. `grep -rn "Missing for verified" .apm docs` shows no copy of the old
one-line form.

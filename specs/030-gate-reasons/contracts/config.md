# Contract: the `gates:` notation, tracker.sh, preflight.sh, state.sh

Amends specs/020-configurable-gates/contracts/config.md (its `gates:`
grammar, error rows and `gates` output). The rest of `.logistics.yml`
(`tracker:`, `tdd:`, `humanize:`) is unchanged.

## Grammar

```yaml
gates:                                   # indent 0, no value
  feat:                                  # indent 2: feat | fix, no value
    plan:                                # indent 4: a phase name, no value...
      size: hard                         # indent 6: <reason>: <value>
    implement: { size: { large: soft } } # ...or one flow line of reasons
    code-review:
      prose: soft
      bugs: { small: soft, medium: soft, large: hard }
      disagree: hard
  fix:
    assess:
      size: soft
```

- `<value>`: `soft`, `hard`, `auto` (quoted or not), or a one-line size
  mapping `{ <size>: <soft|hard|auto>, … }` (sizes `small`, `medium`,
  `large`, each once; a size left out is `auto`).
- Flow line on a phase: `{ <reason>: <value>, … }`, `<value>` a word or one
  nested size mapping; pairs split at the commas outside braces; an empty
  `{}` is refused. A phase with a flow line takes no indent-6 line.
- Indentation 0, 2, 4 or 6; 6 only under a gates phase. Comments, blank
  lines and the other sections as today; keys match
  `^[a-z0-9][a-z0-9-]*$`.

| Skill | Phase name → cell | Reasons |
|---|---|---|
| `feat` | `specify` 2, `plan` 3, `design-review` 4, `tasks` 5, `implement` 6 | `size` |
| `feat` | `code-review` 7 | `size`; sections `bugs spec standards security performance cuts readability prose`; whys `disagree bug-skip judgement criterion` |
| `fix` | `assess` 1, `fix` 2, `test` 3 | `size` |
| `fix` | `code-review` 4 | as `feat`'s `code-review` without `criterion` |

## Errors (`tracker: error: .logistics.yml line <n>: <message>`, exit 1)

`<s>` the skill, `<p>` the phase name, `<k>` a key (echoed only once it
matched the key pattern), `<v>` the line's value rendered from its parse
(`hard`, `{ large: soft }`), or `<value>` when it doesn't parse.

| Line | Message |
|---|---|
| a phase number that has a name (`feat` 2–7, `fix` 1–4) | `gates.<s>.<n>: phases are keyed by name: write <p>: { size: <v> }` |
| any other number | `gates.<s>.<n>: phases are keyed by name (<s>: <names>)` |
| a name that is no phase of the skill | `unknown phase <k> in gates.<s> (<names>)` |
| a scalar on a phase | `gates.<s>.<p> takes reasons, not a value: write <p>: { size: <v> }` |
| a flow line whose keys are all sizes | `gates.<s>.<p>: sizes go under size: write <p>: { size: <v> }` |
| a finding reason on a phase but `code-review` | `<k> is a code-review reason: gates.<s>.<p> takes size only` |
| `criterion` under `fix`, or any other key | `unknown reason <k> in gates.<s>.<p> (<reasons>)` |
| a reason value that is none | `gates.<s>.<p>.<k> must be soft, hard, auto or { <size>: <value>, ... } on one line` |
| size-mapping errors | today's messages, path `gates.<s>.<p>.<k>` (`bad size mapping in …`, `unknown size <z> in …`, `… must be soft, hard or auto`, `duplicate ….<z>`, `empty size mapping in …`) |
| a malformed flow line | `bad reason mapping in gates.<s>.<p>`; `empty reason mapping in gates.<s>.<p>` |
| a reason twice | `duplicate gates.<s>.<p>.<k>` |
| an indent-6 line after a flow line | `gates.<s>.<p> has its reasons on one line already` |
| an indent-6 line not under a phase | `<k> outside a gates phase` |
| bad indentation | `bad indentation (0, 2, 4 or 6 spaces)` |

`<names>`: `specify, plan, design-review, tasks, implement, code-review` or
`assess, fix, test, code-review`. `<reasons>`: the phase's reasons, in the
order of R2. The other rows of 020's table (`gates takes no value`,
`unknown skill`, `outside gates`, duplicate skill or section) keep their
messages; `fix` at indent 4 under `gates.fix` is the Fix phase.

Examples: `7: hard` under `feat` → `gates.feat.7: phases are keyed by
name: write code-review: { size: hard }`; `4: hard` under `fix` →
`gates.fix.4: phases are keyed by name: write code-review: { size: hard
}`, under `feat` → `… write design-review: { size: hard }`; `6: { large:
soft }` → `gates.feat.6: phases are keyed by name: write implement: {
size: { large: soft } }`.

## `tracker.sh gates <feat|fix>` (config on stdin)

One line: `tracker: gates none`, or `tracker: gates <tokens> | <shown>`.

- `<tokens>`: the cells of the skill, canonical (research R1, R2):
  `feat.3=hard feat.6.large=soft feat.7.bugs.small=soft
  feat.7.bugs.medium=soft feat.7.bugs.large=hard feat.7.readability=soft
  feat.7.prose=soft feat.7.disagree=hard`.
- `<shown>`: the same cells in the same order by phase name, the size
  reason written: `plan.size=hard implement.size.large=soft
  code-review.bugs.small=soft code-review.bugs.medium=soft
  code-review.bugs.large=hard code-review.readability=soft
  code-review.prose=soft code-review.disagree=hard`.

The other skill's section is parsed (and refused) too, as today.

## `preflight.sh` (mode 1)

`gates: <tokens> | none` as today (the part before ` | `), then, when not
`none`, `gates shown: <shown>` (same slot, emitted after `gates:`). A
refusal stops setup: `stop: origin/<default>:.logistics.yml line <n>:
<message>`.

## `state.sh init` and `step.sh` (`canon_gates`, both copies)

A token is `<skill>.<n>=<v>`, `<skill>.<n>.<size>=<v>`,
`<skill>.<n>.<reason>=<v>` or `<skill>.<n>.<reason>.<size>=<v>`; `<n>`
settable; `<reason>` only on `feat.7` / `fix.4`, `criterion` only on
`feat.7`; `<v>` `soft` or `hard`; order R2; per (phase, reason) one plain
token or size tokens, never both. Anything else: `state: error: Gates must
be none or canonical <skill> gate tokens, not: <value>` /
`step: error: Gates: <value> is not a canonical <skill> gates value`.

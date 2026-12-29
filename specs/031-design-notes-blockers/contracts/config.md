# Contract: `design-note` in `.logistics.yml`

Extends `specs/030-gate-reasons/contracts/config.md`; the grammar, values and
other refusals are unchanged.

```yaml
gates:
  feat:
    implement:
      size: { large: soft }
      design-note: hard            # or soft, auto, { large: hard }
```

The flow form works too: `implement: { design-note: { large: hard } }`.

| Skill | Phase | Reasons |
|---|---|---|
| `feat` | `implement` (6) | `size`, `design-note` |
| every other phase | | unchanged |

## Refusals (`.logistics.yml line <n>: <message>`)

| Line | Message |
|---|---|
| `design-note` on another `/feat` phase, or any `/fix` phase | `design-note is a gates.feat.implement reason: gates.<s>.<p> does not take it` |
| a code-review reason on a phase that is not `code-review` | `<k> is a code-review reason: gates.<s>.<p> takes <reasons> only` (`size`, or `size, design-note` on `gates.feat.implement`) |
| any other key under `gates.feat.implement` | `unknown reason <k> in gates.feat.implement (size, design-note)` |

A bad value, a duplicate and a bad size mapping give today's messages with
the path `gates.feat.implement.design-note`.

## Output of `tracker.sh gates feat`

Within phase 6 the size cells come first, then `design-note`, plain or by
size in small, medium, large order:

`tracker: gates feat.6.large=soft feat.6.design-note=hard |
implement.size.large=soft implement.design-note=hard`

`preflight.sh` splits it into `gates:` and `gates shown:` as today, so
"Gates in force" shows the key with no change there.

## Canonical tokens (`canon_gates`, `state.sh` and `step.sh`)

`feat.6.design-note[.<size>]=soft|hard` is accepted on `feat.6` only, after
the phase's size tokens, as one plain token or size tokens in order, never
both. Every value accepted today stays accepted.

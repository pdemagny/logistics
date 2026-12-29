# Contract: the assess reasons in `.logistics.yml`

Extends `specs/030-gate-reasons/contracts/config.md` and
`specs/031-design-notes-blockers/contracts/config.md`; the grammar, the
values and the other refusals are unchanged.

```yaml
gates:
  fix:
    assess:
      size: { medium: hard }        # today's stop on a medium size
      remediations: hard
      behaviour-change: soft
      question: { small: soft }
      assumptions: hard
```

| Skill | Phase | Reasons, in canonical order |
|---|---|---|
| `fix` | `assess` (1) | `size`, `remediations`, `behaviour-change`, `question`, `assumptions` |
| every other phase | | unchanged |

`auto` (or no key) is the default: `size` medium soft and large hard,
`remediations` soft, `behaviour-change` hard, `question` hard, `assumptions`
soft.

## Refusals (`.logistics.yml line <n>: <message>`)

| Line | Message |
|---|---|
| one of the four new keys on another `/fix` phase or any `/feat` phase | `<k> is a gates.fix.assess reason: gates.<s>.<p> does not take it` |
| a code-review reason under `gates.fix.assess` (not `criterion`) | `<k> is a code-review reason: gates.fix.assess takes size, remediations, behaviour-change, question, assumptions only` |
| any other key there | `unknown reason <k> in gates.fix.assess (size, remediations, behaviour-change, question, assumptions)` |

A bad value, a duplicate and a bad size mapping give today's messages with
the path `gates.fix.assess.<key>`. Every file valid today stays valid.

## Output of `tracker.sh gates fix`

`tracker: gates fix.1.medium=hard fix.1.behaviour-change=soft
fix.1.question.small=soft | assess.size.medium=hard
assess.behaviour-change=soft assess.question.small=soft`

`preflight.sh` splits it as today, so "Gates in force" shows the keys with no
change there.

## The copies of the names

One list, `ASSESS_REASONS="remediations behaviour-change question
assumptions"`, in `tracker.sh`, `state.sh` and `step.sh` (scripts can't
source each other), beside each one's list of code-review reasons.
`canon_gates` in the last two accepts them on `fix.1` only, after the size
tokens, each as one plain token or size tokens in order. The docs that list
the names: `gates.md`, `_index.md` and `state-file.md` (prompts.md).

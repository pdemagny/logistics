# Contract: the test reasons in `.logistics.yml`

Extends `specs/034-assess-reasons/contracts/config.md`; the grammar, the
values and the other refusals are unchanged.

```yaml
gates:
  fix:
    test:
      size: { large: hard }
      cant-run-here: hard            # default soft
      needs-approval: { small: soft } # default hard
```

| Skill | Phase | Reasons, in canonical order |
|---|---|---|
| `fix` | `test` (3) | `size`, `cant-run-here`, `needs-approval` |
| every other phase | | unchanged |

The size is the run's at the time of the gate. `auto` (or no key) is the
default. `soft` on `needs-approval` runs nothing: the check stays not done and
is listed in the PR. Neither key reaches a `regression:`, a failed check or an
unaccounted item, so a `.logistics.yml` from a repository the user did not
write can't lift them.

## Refusals (`.logistics.yml line <n>: <message>`)

| Line | Message |
|---|---|
| one of the two keys on another `/fix` phase or any `/feat` phase | `<k> is a gates.fix.test reason: gates.<s>.<p> does not take it` |
| a code-review reason under `gates.fix.test` (not `criterion`) | `<k> is a code-review reason: gates.fix.test takes size, cant-run-here, needs-approval only` |
| any other key there | `unknown reason <k> in gates.fix.test (size, cant-run-here, needs-approval)` |

A bad value, a duplicate and a bad size mapping give today's messages with the
path `gates.fix.test.<key>`. Every file valid today stays valid.

## Output of `tracker.sh gates fix`

`tracker: gates fix.3.cant-run-here=hard fix.3.needs-approval.small=soft |
test.cant-run-here=hard test.needs-approval.small=soft`

`preflight.sh` splits it as today, so "Gates in force" shows the keys with no
change there.

## The copies of the names

One list, `TEST_REASONS="cant-run-here needs-approval"`, in `tracker.sh`,
`state.sh` and `step.sh`, beside each one's `ASSESS_REASONS`. `canon_gates` in
the last two accepts them on `fix.3` only, after its size tokens, each as one
plain token or size tokens in order. The docs that list the names: `gates.md`,
`_index.md` and `state-file.md` (prompts.md).

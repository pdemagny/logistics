---
title: Checking your setup
weight: 30
---

# Checking your setup

**For**: anyone who has just installed logistics, or whose run stops at setup. It answers whether everything a run needs is in place.

```sh
git clone https://github.com/pdemagny/logistics
./logistics/install.sh check ~/your-project
```

It only reads, and works whichever way you installed. Each `MISSING` line
says how to fix it; without a project dir, the Spec Kit lines say
`skipped`. Exit code 0 means ready.

It also says whether Python 3.11 or later is there. Only
[`measure.py`](../configure/measure-your-runs.md) needs it, so the line is
a note that never changes the exit code: `note python3 3.11 or later not
found (needed by measure.py only: docs/use/configure/measure-your-runs.md)`.

It also reports `CLAUDE_CODE_FORK_SUBAGENT`: `ok` when it is `0`, else a
`note` that never changes the exit code and never prints the value. Claude
Code sets the variable from its settings in its own sessions only, so run
the check from one (`! ./install.sh check`) to see it
([Wait for each agent](install.md#4-wait-for-each-agent-optional)).

With a project dir it also lists the bug extension's skills. They are
needed by `/fix` only, so neither of these lines changes the exit code:
- `note skill <name> (needed by /fix only: specify extension add bug)`:
  the skill is not installed;
- `warn <name> differs from the names /fix was tested with (bug 1.0.1 and 1.0.2)`:
  an installed skill lacks a section heading or verdict word `/fix`
  relies on, usually a newer extension. `/fix` may still work; it reports
  a missing section as an error when it assesses the bug.

Something still wrong? See [When something goes wrong](../run/troubleshooting.md).

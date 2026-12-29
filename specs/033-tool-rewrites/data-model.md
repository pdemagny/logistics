# Data model

## Tool-rewrite list

| Form | Where | Value |
|---|---|---|
| setting | `.logistics.yml` on `origin/<default>`, `review:` `tool-rewrites:` | a one-line YAML list; optional |
| parser output | `tracker.sh tool-rewrites` | `tracker: tool-rewrites default` or `tracker: tool-rewrites <list>` |
| setup line | `preflight.sh` | `tool rewrites: <list>`; no line for the default |
| state file field | header, after `TDD:` (or after the last field before it) | `- Tool rewrites: <list>`; no line for the default |

`<list>` is `[]` or `[<path>, <path>]`: items in the order written, one `, `
between two, no quotes.

Rules:
- `state.sh init` writes the field once; `state.sh set` refuses it. The run
  keeps its list to its end, `resume` included.
- Field missing: `[go.work.sum]`. Field `[]`: nothing is ever put back.
- A field that does not start with `[` and end with `]` is an error at the
  next review boundary (`state: error: Tool rewrites must be a [..] list, not:
  <value>`); `init` refuses the same.

## Listed file change

The state of one listed path at a review's boundary, from the saved manifest
(start) and a fresh one (now). The snapshot also saves whether the file was on
disk, ignored or not (`<token>.absent` lists the listed paths that were not):

| At the start | Now | In `HEAD` | Outcome |
|---|---|---|---|
| no record | no record | any | nothing |
| no record | record | a file | put back, logged |
| no record, not on disk | record | absent | removed, logged |
| no record, on disk (ignored) or unknown | record | absent | left; the run stops, naming it |
| no record | record | a guard refuses, or git or `rm` fails | left; the run stops, naming it |
| record | same record | any | nothing |
| record | other record, or none | any | left; the run stops, naming it |

## Log line

```markdown
- [!] tool rewrite: go.work.sum put back
- [!] tool rewrite: go.work.sum removed (created during the review)
```

One line per file and per review that changed it, written by `step.sh` before
the lines of the decision it belongs to. The line has no sub-lines and no gate
tag; no query of the Log reads it.

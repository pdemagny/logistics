# Contract: the `tool-rewrites` setting

## `.logistics.yml`

```yaml
review:
  tool-rewrites: [go.work.sum, poetry.lock]   # comments are fine
```

Accepted: `[]`, `[ ]`, bare or quoted items, spaces around items, a trailing
comment, `review:` with nothing under it (the default). The section stands
beside the others in any order, or alone.

A quoted item runs to its closing quote; a bare one to the next `,` or `]`.

## Refusals

Each is `tracker: error: .logistics.yml line <n>: <message>`, exit 1, which
setup shows as `stop: origin/<default>:.logistics.yml line <n>: <message>`.
`<path>` is printed through `clean` (60 characters; control and invisible
format characters become `?`).

| Input | Message |
|---|---|
| `review: x` | `review takes no value` |
| another key or a deeper line under `review:` | `unknown key <key> in review (it takes tool-rewrites)` |
| `tool-rewrites:` elsewhere | `tool-rewrites outside review` |
| no space after the colon | `no space after the colon` |
| no value, a value not starting with `[`, no closing `]`, an unclosed quote, text after `]`, an empty item, a bare item starting with `#` or holding ` #` | `review.tool-rewrites must be a one-line list of files, such as [go.work.sum], or [] for none` |
| an item starting with `/` | `review.tool-rewrites: <path> is absolute: write it from the repo's top level` |
| an item holding `..` | `review.tool-rewrites: <path> holds "..": write it from the repo's top level` |
| an item holding `*`, `?` or `[` | `review.tool-rewrites: <path> is a glob: list each file by its exact path` |
| an item ending in `/` | `review.tool-rewrites: <path> is a directory: list each file by its exact path` |
| an item holding a comma, a quote, `\`, `$`, a backtick, `{`, `}`, `]`, a control character or an invisible format character (any entry of `tracker.sh`'s `INVISIBLE` array) | `review.tool-rewrites: <path> holds a character a listed path can't have` |
| the key or the section twice | `duplicate review.tool-rewrites`, `duplicate review` |

A block list (`- go.work.sum` on the lines below) is refused at the key's own
line, which has no value. When an item breaks several rules, the first of the
table wins.

## `tracker.sh tool-rewrites`

Config text on stdin; no argument, no repo read, no `gh`.

- `tracker: tool-rewrites default`: no key (exit 0).
- `tracker: tool-rewrites [go.work.sum, poetry.lock]` or `tracker:
  tool-rewrites []` (exit 0).
- An argument: the usage line, exit 2. The usage line ends `| gates
  <feat|fix> | tdd | tool-rewrites`.

`gates`, `tdd` and `check` accept the section and refuse a wrong one the same
way, since they share the parser.

## `preflight.sh`, mode 1

- Kinds `brief`, `issue` and `symptom`: `tool rewrites: <list>` after `tdd:`
  and before `default:`, only when the file sets the key (`[]` included).
- No file, or `default`: no line. `resume` and `rebase`: no line.
- The parser refuses: `stop:` as above, exit 1. In practice `step_gates`
  reports it first.
- Any other parser output: `stop: origin/<default>:.logistics.yml: tracker.sh
  tool-rewrites printed no tool-rewrites line`.

## Coordinators

- Shown in one line: `Files put back after reviews (from
  origin/<default>:.logistics.yml): <list>`.
- `S init … 'Tool rewrites=<list>'`, only when setup printed the line. The
  list holds no quote, so it needs no escaping.

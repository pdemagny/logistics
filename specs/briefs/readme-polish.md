# Brief: Polish the README and the website's sidebar
- Size: tiny — docs and site config only: one CSS rule, sidebar params, README text and one new rendered diagram
- Short name: readme-polish
- Kind: none
- Issue: pdemagny/logistics#138

## Why
On the website the badges stack vertically, every sidebar group is
expanded, the README lists `/feat rebase` as if you typed it on every run,
and "How a run goes" is a bare arrow string with no word on how logistics
works inside.

## Behaviour
- The README's badges sit on one line on the website, as on GitHub.
- The sidebar opens with every group collapsed, except Using logistics and
  Developing logistics; the group of the page you are on stays open.
- The README's Commands list drops `/feat rebase`: a run keeps its PR on
  main by itself, and the rebase command stays documented in "When main
  moves".
- "How a run goes" shows a small diagram, idea → brief → spec → plan →
  design reviews → tasks → implementation → code reviews → ship, grouped
  as you talk / it designs / it builds / it ships, drawn in D2 like the
  other diagrams (`docs/diagrams/flow.d2`, `docs/img/flow.svg`,
  rendered by `mise run diagrams`).
- A "How it does it" section after "What it does for you": one line per
  technique, in the AI field's own terms (agentic orchestration, context
  engineering, model routing, LLM-as-a-judge…), each one true of what
  logistics does.

## Acceptance
- `mise run docs` builds with no `WARN`; the home page's badges render
  inline; on the home page only Using and Developing are expanded.
- `mise run diagrams` leaves no diff; `mise run lint` passes.
- Every line of "How it does it" maps to a documented behaviour.

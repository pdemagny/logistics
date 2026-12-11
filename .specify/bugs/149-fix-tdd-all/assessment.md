# Bug Assessment: TDD tasker's all-tests-first order loses red runs in compiled languages

- **Slug**: 149-fix-tdd-all
- **Created**: 2026-12-11
- **Source**: pdemagny/logistics#149 (https://github.com/pdemagny/logistics/issues/149; host github.com, allowlisted; fetched with `gh issue view`)
- **Verdict**: valid
- **Severity**: medium

## Report (verbatim or summarized)

pdemagny/logistics#149, "fix(tdd): all-tests-first task order breaks red runs in compiled languages" (summarized):

In a TDD `/feat` run on a Go project, a story's tasks.md listed its six test tasks (all `[P]`) before its five implementation tasks, as the *Tasker* rule in `tdd.md` asks. One test used a symbol only a later implementation task adds; Go builds a package's tests as one unit, so every test in the package failed to build until that task was done. The implementer followed "a failure in another test is no red run" and reported 8 tests as `red: not run (the package did not build until … existed)`; two of them first ran after their code and failed for another cause. All 8 became Not verified items in the PR.

Expected: each new test gets its own red run, failing for its own missing behaviour or symbol, not because another task's test does not compile yet.

Likely fix proposed by the report: the tasker puts each test task right before the implementation task it drives (test, its code, next test), and test tasks of one package stop being `[P]` with each other; optionally the implementer, when a narrowed run cannot build because of another task's unbuilt symbol, writes that task's code first or moves the blocking test aside, and reports `not run` only for an environment that cannot run tests. Update `docs/use/configure/write-tests-first.md` and the tasker's `Tests (tdd)` fixtures in `tests/step` if their expected order changes. Related: #148.

## Symptom

With TDD on, the tasker lists all of a story's test tasks before all its implementation tasks, so in a compiled or type-checked language (Go, Rust, Java, TypeScript with type-checking) a test referencing a symbol another task adds stops the whole package's tests from building; the other new tests cannot run red for their own reason and are reported `red: not run`, each a Not verified item. Expected: every new test gets a red run that fails for its own missing behaviour or symbol.

## Reproduction

1. Enable TDD (`tdd:` block) on a project in a compiled language such as Go.
2. Run `/feat` on a feature whose story adds two or more tests to one package, each driving a different implementation task that adds a new symbol.
3. Phase 5: tasks.md lists every test task of the story (marked `[P]`) before its implementation tasks (`tdd.md` *Tasker*, line 33).
4. Phase 6: `speckit-implement` follows tasks.md order and writes all tests first; the package's test build fails on the first missing symbol, so no test of that package runs red for its own reason; the implementer reports them `red: not run`.

Not run here: it needs a full `/feat` run on a compiled-language project. The rule text causing it was confirmed in the repository (see below).

## Suspected Code Paths

- `.apm/skills/feat/references/tdd.md:33` (*Tasker*) — "In each user story's section, list its test tasks before its implementation tasks." This is the ordering the report names; it says nothing about pairing a test with the task it drives or about `[P]` between tests of one package.
- `.apm/skills/feat/references/tdd.md:15-18` (*All agents*) — a red run is the missing behaviour or "the missing symbol the task adds"; "a failure in another test is no red run". Correct on its own, but unsatisfiable when every test of a package is written before any code in a compiled language.
- `.apm/skills/feat/references/tdd.md:41-52` (*Implementer*) — per-test loop (write, run red, code, green), but `not run` is defined only for "a service not up, no runner on this machine"; it gives no way out when another task's unbuilt symbol blocks the build.
- `.apm/agents/feat-tasker.agent.md:54-57` — restates "Each user story's test tasks come before its implementation tasks".
- `.apm/agents/feat-implementer.agent.md:83-90` — TDD paragraph pointing at the *Implementer* rules.
- `docs/use/configure/write-tests-first.md:65` and `docs/develop/workflow/feat-phases.md:241` — user and developer docs describing the same all-tests-first order.
- `.apm/skills/feat/scripts/step.sh:1059,1375` — checks only the `Tests (tdd)` item format, not task order; `tests/step/fixtures/agents/tasker/tdd-match.md` holds no order, so step.sh and its fixtures likely need no change.

## Root Cause Hypothesis

The *Tasker* rule orders tasks per story as "all tests, then all code", taken from Spec Kit's tasks template, which suits languages where each test fails on its own (Python, JS). In a language that compiles a package's tests as one unit, the first test that references a symbol from a later task breaks the build for every test in that package, so the implementer, bound by "a failure in another test is no red run", cannot run the other tests red and falls back to `not run`. The *Implementer* rules give no recovery for this case. Confidence: high.

## Proposed Remediation

**Preferred**: Change the *Tasker* rule in `tdd.md` to interleave: within each story, put each test task immediately before the implementation task it drives (test, its code, next test, its code), and do not mark test tasks of the same package/module `[P]` with each other or with the code they precede. Mirror the wording in `feat-tasker.agent.md`, `docs/use/configure/write-tests-first.md` and `docs/develop/workflow/feat-phases.md`. Add to *Implementer* a short rule: when a narrowed red run cannot build because of another task's not-yet-written symbol, write that task's code first (or set the blocking test aside) and then run this test red; `not run` stays for an environment that cannot run tests. Apply the same note to bug mode ("write the tests the fix adds first"), which can hit the same build failure when a fix adds several tests to one package.

**Alternatives**:
- Implementer-only fix (keep the tasks order, let the implementer reorder or stub around blocking tests): smaller change but relies on each implementer improvising and leaves tasks.md misleading about execution order and `[P]`.
- Language-aware ordering (interleave only for compiled languages): keeps the current order where it works, but needs the tasker to detect the language and adds a branch to the rules; interleaving is harmless in Python/JS too.

**Files likely to change**:
- `.apm/skills/feat/references/tdd.md`
- `.apm/agents/feat-tasker.agent.md`
- `.apm/agents/feat-implementer.agent.md` (optional, if the recovery rule is restated there)
- `docs/use/configure/write-tests-first.md`
- `docs/develop/workflow/feat-phases.md`

**Tests to add or update**:
- No automated test covers prompt wording; `tests/step` checks only the `Tests (tdd)` item format, so its fixtures need no change unless a new parsed field is added. `mise run lint` (the `/feat`-word grep, markdown) and `mise run test:step` should stay green.
- Manual check: a TDD `/feat` run on a Go project with a story adding several tests to one package shows interleaved tasks and a `red: <failure>` for each new test.

## Risks & Considerations

- Behaviour change for TDD runs: tasks.md order and `[P]` markers change for every language, and `speckit-implement`'s own "tests before code" guidance must not override the interleaving; the rule should say it overrides the template, as it already does for "tests are optional".
- Losing `[P]` between test tasks of one package reduces parallelism slightly.
- Spec 028 (`specs/028-tdd-opt-in/spec.md` FR-009, SC-005, contracts/tdd-rules.md) states the all-tests-first order; whether to amend the shipped spec is a project choice.

## Open Questions

- Should the *Implementer* recovery rule (write the blocking task's code first or set the blocking test aside) ship with the tasker change? Recommended: yes, as a fallback for tasks.md files written before the fix or by hand.
- Should spec 028's FR-009 wording be amended? Recommended: no, leave shipped specs as history; the rules and docs carry the new order.

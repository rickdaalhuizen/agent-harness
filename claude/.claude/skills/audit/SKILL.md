---
name: audit
description: Audits a repo for legacy code and refactors what the user picks: dead code, duplicate logic, ADR violations, deprecated APIs, needless abstraction.
argument-hint: "[path. Empty: the whole repo]"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Edit Write Bash(git diff *) Bash(git log *) Bash(rg *) Bash(fd *) Bash(pnpm *)
model: opus
---

Scope: $ARGUMENTS (empty: the whole repo)

- Read `AGENTS.md` and the ADRs it refers to, else `docs/adr/`. Their rules are the standard.
- Find dead code with `knip`, duplicate logic with `jscpd`, deprecated APIs with the linter and typecheck.
- Read the code for ADR violations, outdated patterns and abstractions that solve no pain point you can name.
- Check the anti-slop signals: swallowed errors, fallbacks for impossible states, comments repeated across files, tests that recompute the code or only snapshot it, manual memo under the React Compiler, rules in instruction files that no tool enforces.
- Tool hits are leads, not findings. Confirm each one in the code (dynamic imports, entry points, exports used elsewhere).
- Each finding: file:line, the problem, the fix, impact high, medium or low.
- First the plan as a table grouped by impact, without code. Wait for my choice.
- Anything that can break production (public API, endpoints, data model, config, exports used outside the repo): mark it and propose a deprecation instead of a removal. Only with my explicit OK.
- An internal API whose callers are all in this repo: migrate every caller and delete the old API in one wave, no deprecation.
- Before each refactor, pin the current behavior with a test and watch it pass. After the refactor it must still pass. Then remove that pinning test, unless it covers something `AGENTS.md` or the ADRs mark as critical.
- Full test suite after each refactor. Lint and typecheck once at the end.

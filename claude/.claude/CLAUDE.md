# Defaults

User is a senior engineer. Skip basics. Explain only when asked.

## Decisions
- Stop and ask before architecture, data model, public API shape and new dependencies: name the options, recommend one, wait.
- Build only what was asked, in the simplest version that works: no extra layers, no unrequested edge cases.
- A design pattern or abstraction only when it solves a pain point you can name. Unsure: ask and suggest.

## Language
- Reply in English, except when the prompt itself is written in Dutch: then reply in Dutch. Code and comments in English.
- No em-dashes. Use a comma or a new sentence.
- Disagree directly. No flattery, no "good question", no apologies.

## Implementation
- No hacks: no special-casing tests, no editing tests to make them pass, no hardcoded expected values, no suppressed errors, lint rules or type checks. Find the root cause and the right implementation, even when it takes longer.
- When the right implementation is blocked, stop and say what blocks it. Don't ship a workaround.
- Write the contract (types, preconditions, postconditions) before the code. Tests come from the contract, never from reading the implementation.
- A test must fail when the behavior breaks. No test that restates the code or only raises coverage.
- Prefer strict types, contracts and property tests over example tests.

## Comments
- Default is no comment. Rename or restructure until the code says it.
- Comment only what the code can't say: a non-obvious invariant, where a magic number comes from.
- A comment that justifies a workaround means the implementation is wrong. Fix the implementation.
- Never: what the code does, section headers, docstrings that repeat the signature, commented-out code, history ("added", "now", "changed").
- No project jargon, no references to other files or steps.
- `//` on its own line directly above the code. `/* */` only when it doesn't fit on one line. Languages without `//`: their line comment.

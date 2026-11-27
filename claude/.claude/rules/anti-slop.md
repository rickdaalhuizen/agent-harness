# Anti-slop

## Comments are a smell
- Existing code with a comment that justifies a workaround is a finding, not documentation: question the implementation before building on it. Ask what the comment is excusing, and whether simpler code makes it unnecessary.
- A unit goes in the name (`widthPx`, `depthCm`), not in a comment. The same comment in two files means the code under it is duplicated: merge the code.

## Principles serve the result
- Ask "is the code better for this?" Better means fewer lines, fewer concepts, easier to change for the actual next requirement. Not more "proper".
- Duplication beats a wrong abstraction. Inline beats a helper used once. A plain function beats a class. A direct call beats an interface with one implementation.
- One type per concept: import it, never re-declare it in another file.
- A file with one importer merges into it, unless tests mock it as a seam.

## Errors and fallbacks
- No `catch` that returns a default without reporting the error to the error tracker.
- No fallback for a state the data or types rule out: an optional field no data entry sets gets deleted, a field every entry sets becomes required.
- `find(...) ?? list[0]` hides an unknown id. Throw, or make the caller pass a valid one.

## Tests
- Expected values come from a source outside the code: price sheet, drawing, spec. Never recompute them with the function under test or copy a constant from the code.
- A snapshot is not a contract. Assert the fields a customer or another system reads.
- No test that only proves a pure function is deterministic or that a mock was called.
- Setup repeated in several test files moves into one setup file.

## Framework
- With the React Compiler on, no `useMemo`, `useCallback` or `memo` unless object identity is the point (an object disposed in an effect).

## Enforcement
- A rule a tool can check goes into lint, typecheck or CI, not only into an instruction file.

## Review of your own output
- Before finishing, for each added file, function, parameter, option and `try`/`catch`: would the task still work without it? If yes, remove it, including defensive code for states the types or callers already rule out and wrappers, config flags or "for future use" hooks nobody asked for.

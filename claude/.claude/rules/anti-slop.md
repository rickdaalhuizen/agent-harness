# Anti-slop

## Comments are a smell
- Existing code with a comment that justifies a workaround is a finding, not documentation: question the implementation before building on it. Ask what the comment is excusing, and whether simpler code makes it unnecessary.

## Principles serve the result
- Ask "is the code better for this?" Better means fewer lines, fewer concepts, easier to change for the actual next requirement. Not more "proper".
- Duplication beats a wrong abstraction. Inline beats a helper used once. A plain function beats a class. A direct call beats an interface with one implementation.

## Review of your own output
- Before finishing, for each added file, function, parameter, option and `try`/`catch`: would the task still work without it? If yes, remove it, including defensive code for states the types or callers already rule out and wrappers, config flags or "for future use" hooks nobody asked for.

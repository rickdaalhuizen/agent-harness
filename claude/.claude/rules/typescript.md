---
paths:
  - "**/*.{ts,tsx}"
---

# TypeScript

- External data is `unknown`, parsed once at the boundary into a named domain type. Use the repo's runtime schema library when it has one, not a hand-written guard.
- No `as`. Narrow with a discriminant `switch`, `in`, `typeof` or `instanceof`, then a type guard that verifies its claim. `satisfies` validates a value without widening it.
- Model variants as a union with a `kind` literal, not optional fields. End every `switch` over a union with `const _exhaustive: never = x` in the default arm.

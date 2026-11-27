---
paths:
  - "**/*.{ts,tsx,js,jsx,mjs,cjs}"
  - "**/package.json"
---

# JS/TS

- pnpm, unless the project has another lockfile. Dependencies only through the CLI (`pnpm add`/`remove`).
- Check the `scripts` in `package.json` (also in `apps/*` and `packages/*`) before using `pnpm dlx`.
- `pnpm -s` for scripts, `pnpm install --reporter=silent`.
- Tests: `vitest run`, never watch. Typecheck: `tsc --noEmit --pretty false`.
- TypeScript strict, no `any`. Node: active LTS.

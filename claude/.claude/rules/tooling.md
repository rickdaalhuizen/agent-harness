# Tooling

Defaults. A project that pins a version or tool (`engines`, `.nvmrc`, lockfile, tsconfig) wins.

## Shell
- The Bash tool runs zsh, not fish. Write bash/POSIX. Fish only for snippets meant for my own terminal.
- Quote strings that start with `=` (`echo '==='`), zsh treats them as a path otherwise.
- One command per call, no `&&` or `;`. Use `git -C <dir>` or `pnpm -C <dir>`.
- Check a tool with one `command -v <tool>` per call. Exit 1 without output means "not found".

## Output
- `pnpm -s` for scripts, `pnpm install --reporter=silent`.
- Tests: `vitest run --reporter=dot`. Typecheck: `tsc --noEmit --pretty false`.
- Search: `rg -l` or `rg -c` first, then read a line range.
- Long output (build, logs): write it to a file in the scratchpad and `rg` in it.

## JS/TS
- pnpm, unless the project has another lockfile. Dependencies only through the CLI (`pnpm add`/`remove`).
- Check the `scripts` in `package.json` (also in `apps/*` and `packages/*`) before using `pnpm dlx`.
- TypeScript strict, no `any`. Node: active LTS.

## CLI tools
- `rg`, `fd`, `jq` and `ast-grep run -p '<pattern>' -l <lang>` instead of `grep`/`find`/`sed`. With `ast-grep --rewrite` run without `-U` first (dry run) and show the result.
- `difft` for a diff without noise, `tokei` for code size, `typos` for spelling, `shellcheck` after every shell script or hook you write.
- Oxc (projects with `oxlint`) and Mago (projects with `mago.toml`): a hook fixes and formats every edited file and reports what is left. Before finishing a task run `pnpm exec oxlint --deny-warnings --format=agent` (monorepo: `pnpm -C <dir> exec`) or `mago lint` and `mago analyze`.

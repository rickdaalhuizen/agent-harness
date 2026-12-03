# Tooling

Defaults. A project that pins a version or tool (`engines`, `.nvmrc`, lockfile, tsconfig) wins.

## Shell
- The Bash tool runs zsh, not fish. Write bash/POSIX. Fish only for snippets meant for my own terminal.
- Quote strings that start with `=` (`echo '==='`), zsh treats them as a path otherwise.
- One command per call, no `&&` or `;`. Use `git -C <dir>` or `pnpm -C <dir>`.
- Check a tool with one `command -v <tool>` per call.
- `pnpm -C <dir> <script>` runs a `package.json` script, `pnpm -C <dir> exec <bin>` only a binary in that package's `node_modules/.bin`. Check which one first: `jq .scripts <dir>/package.json`.

## Paths
- `~/.claude/settings.json`, `CLAUDE.md`, rules, hooks and skills are symlinks into `~/Code/Rick/agent-harness/claude/.claude/`. Edit the target path: Edit refuses to write through a symlink.

## Web
- WebSearch with `allowed_domains: ["reddit.com"]` fails with API error 400, reddit.com blocks the search user agent. Search without a domain filter.

## Output
- E2E (Playwright) once, at the end of a task, never in the edit loop: unit tests while working. A visual check goes through the browser MCP already open, not an E2E run.
- Search: `rg -l` or `rg -c` first, then read a line range.
- No Read of a file you just edited or already read unchanged: a repeat Read returns the whole file again.
- Long output (build, logs): write it to a file in the scratchpad and `rg` in it.

## CLI tools
- `rg`, `fd`, `jq` and `ast-grep run -p '<pattern>' -l <lang>` instead of `grep`/`find`/`sed`. With `ast-grep --rewrite` run without `-U` first (dry run) and show the result.
- `difft` for a diff without noise, `tokei` for code size, `typos` for spelling, `shellcheck` after every shell script or hook you write.
- Oxc (projects with `oxlint`) and Mago (projects with `mago.toml`): a hook fixes and formats every edited file when the turn ends and reports what is left. The standard run is the `qa` agent: `pnpm exec oxlint --deny-warnings --format=agent` (monorepo: `pnpm -C <dir> exec`) or `mago lint` and `mago analyze`.

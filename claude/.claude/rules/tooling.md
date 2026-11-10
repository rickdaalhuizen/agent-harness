# Tooling

Defaults. Een project dat een versie of tool afdwingt (`engines`, `.nvmrc`, lockfile, tsconfig) wint.

## Shell
- De Bash-tool draait zsh, geen fish. Schrijf bash/POSIX. Alleen snippets voor mijn eigen terminal in fish.
- Quote strings die met `=` beginnen (`echo '==='`), zsh maakt er anders een pad van.
- Draai elk commando los: geen `cd x && ...`, `;` of pipes naar `grep`/`cat`/`head`. Gebruik `git -C <pad>` of `pnpm -C <pad>`.
- Check een tool met één `command -v <tool>` per aanroep. Exit 1 zonder uitvoer betekent "niet gevonden".

## Output
- `pnpm -s` voor scripts, `pnpm install --reporter=silent`.
- Tests: `vitest run --reporter=dot`, nooit watch mode. Typecheck: `tsc --noEmit --pretty false`.
- Zoeken: eerst `rg -l` of `rg -c`, dan gericht lezen met een regelbereik.
- Lange output (build, logs): schrijf naar een bestand in de scratchpad en `rg` erin.

## JS/TS
- pnpm, tenzij het project een andere lockfile heeft. Dependencies alleen via de CLI (`pnpm add`/`remove`).
- Check de `scripts` in `package.json` (ook in `apps/*` en `packages/*`) voor je `pnpm dlx` gebruikt.
- TypeScript strict, geen `any`. Node: actieve LTS.

## CLI tools
- `rg`, `fd`, `jq` en `ast-grep run -p '<pattern>' -l <taal>` in plaats van `grep`/`find`/`sed`. Bij `ast-grep --rewrite` eerst zonder `-U` (dry-run) en laat het resultaat zien.
- `difft` voor een diff zonder ruis, `tokei` voor codegrootte, `typos` voor spelfouten, `shellcheck` na elk shell-script of hook dat je schrijft.
- Oxc (projecten met `oxlint`) en Mago (projecten met `mago.toml`): een hook fixt en formatteert elk bewerkt bestand. Draai voor je een taak afrondt `pnpm exec oxlint --deny-warnings --format=agent` (monorepo: `pnpm -C <pad> exec`) of `mago lint` en `mago analyze`.

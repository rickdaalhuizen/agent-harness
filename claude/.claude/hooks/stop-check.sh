#!/bin/sh
# Stop gate: lint and typecheck every package with uncommitted changes, block the stop while one is red.
# Opt in per project with { "env": { "CLAUDE_STOP_CHECK": "1" } } in .claude/settings.json.
[ "${CLAUDE_STOP_CHECK:-}" = 1 ] || exit 0
input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = true ] && exit 0
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

changed=$(git status --porcelain --untracked-files=all | cut -c4-)
[ -n "$changed" ] || exit 0

pkgs=$(printf '%s\n' "$changed" | while IFS= read -r f; do
  d=$(dirname "$f")
  while [ "$d" != "." ] && [ "$d" != "/" ] && [ ! -f "$d/package.json" ]; do d=$(dirname "$d"); done
  [ -f "$d/package.json" ] && echo "$d"
done | sort -u)
[ -n "$pkgs" ] || exit 0

red=0
for pkg in $pkgs; do
  for script in lint typecheck; do
    jq -e --arg s "$script" '.scripts[$s]' "$pkg/package.json" >/dev/null 2>&1 || continue
    out=$(pnpm -s -C "$pkg" "$script" 2>&1) && continue
    red=1
    # pnpm may print install output before the script runs, so prefer lines that look like diagnostics.
    lines=$(printf '%s\n' "$out" | rg -i 'error|warning|\bTS[0-9]+\b' | awk 'NR <= 10')
    [ -n "$lines" ] || lines=$(printf '%s\n' "$out" | tail -n 10)
    printf '%s failed in %s:\n%s\n' "$script" "$pkg" "$lines" >&2
  done
done

[ "$red" -eq 0 ] && exit 0
echo "Fix these before stopping, or say why they can stay red." >&2
exit 2

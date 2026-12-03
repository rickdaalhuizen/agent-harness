#!/bin/sh
# PreToolUse guard for Bash. Exit 2 blocks the call and hands stderr to Claude as the reason.
input=$(cat)
cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cmd" ] || exit 0

# Heredoc bodies are data, not commands: strip them before matching.
cmd=$(printf '%s\n' "$cmd" | awk '
  /<<-?[ \t]*['"'"'"]?[A-Za-z_][A-Za-z0-9_]*['"'"'"]?/ {
    tag = $0; sub(/.*<<-?[ \t]*['"'"'"]?/, "", tag); sub(/['"'"'"]?[^A-Za-z0-9_].*$/, "", tag)
    print; skip = 1; next
  }
  skip && $0 == tag { skip = 0; next }
  !skip { print }
')

block() {
  printf '%s\n' "$1" >&2
  exit 2
}

if printf '%s' "$cmd" | rg -q '(^|[;&|]\s*)cd\s+\S+\s*(&&|;)'; then
  block "Blocked: cd chained with && or ;. Run one command per call: git -C <dir>, pnpm -C <dir> <script> for a package.json script, pnpm -C <dir> exec <bin> for a binary in node_modules/.bin."
fi

if printf '%s' "$cmd" | rg -q '\|\s*(grep|cat)\b'; then
  block "Blocked: pipe into grep or cat. Use rg, the Read tool, or write long output to a file in the scratchpad and rg in it."
fi

# A quoted string is an argument, so a pipe character inside an rg or fd pattern is not a pipe.
unquoted=$(printf '%s\n' "$cmd" | rg --passthru -r '' -e "'[^']*'" -e '"[^"]*"')

if printf '%s' "$unquoted" | rg -q '(^|[;&|(]\s*|\b(exec|dlx|npx|bunx|pnpm|yarn|run)\s+|/\.bin/)vitest\b' && ! printf '%s' "$unquoted" | rg -q '\bvitest\s+run\b'; then
  block "Blocked: vitest without run starts watch mode and never exits. Use vitest run --reporter=dot."
fi

if printf '%s' "$unquoted" | rg -q '(^|[;&|(]\s*)pnpm\b'; then
  dir=$(printf '%s' "$cmd" | rg -o -r '$1' '\bpnpm\s+-C\s+(\S+)' | head -n 1 | tr -d "'\"")
  dir=${dir:-$cwd}
  case $dir in /*) ;; *) dir="$cwd/$dir" ;; esac
  while [ "$dir" != / ]; do
    [ -f "$dir/pnpm-lock.yaml" ] && break
    [ -f "$dir/package-lock.json" ] && block "Blocked: $dir has package-lock.json, so the project uses npm. Run npm, not pnpm."
    dir=$(dirname "$dir")
  done
fi

if printf '%s' "$cmd" | rg -q -- '--watch\b'; then
  block "Blocked: --watch never exits. Run the one-shot variant."
fi

exit 0

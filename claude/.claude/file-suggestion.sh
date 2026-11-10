#!/bin/bash
query=$(jq -r '.query // ""')
cd "${CLAUDE_PROJECT_DIR:-$PWD}" 2>/dev/null || exit 0

# git's index is much faster than walking the tree and already respects .gitignore
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git ls-files --cached --others --exclude-standard
else
  fd --type f --hidden --exclude .git
fi | fzf --filter="$query" --scheme=path | head -15

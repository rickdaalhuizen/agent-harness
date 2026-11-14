#!/bin/sh
# SessionStart after compact, resume or clear. Plain stdout becomes context.
# Mechanical git state only: a summary loses this, git does not.
# HARNESS_BASELINE=1 turns the hook off, so evals can compare against a run without it.
[ -z "${HARNESS_BASELINE:-}" ] || exit 0
input=$(cat)
source=$(printf '%s' "$input" | jq -r '.source // "unknown"')
cwd=$(printf '%s' "$input" | jq -r '.cwd // empty')
[ -n "$cwd" ] && cd "$cwd" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

branch=$(git branch --show-current 2>/dev/null)
upstream=$(git rev-parse --abbrev-ref '@{u}' 2>/dev/null)
counts=$(git rev-list --left-right --count '@{u}...HEAD' 2>/dev/null)

echo "Repo state at session $source (from git, not from the summary):"
printf 'branch: %s' "${branch:-detached}"
[ -n "$upstream" ] && printf ', upstream %s, behind/ahead %s' "$upstream" "$(printf '%s' "$counts" | tr '\t' '/')"
echo
echo "last commits:"
git log -5 --format='  %h %s' 2>/dev/null
status=$(git status --porcelain --untracked-files=all 2>/dev/null)
if [ -n "$status" ]; then
  total=$(printf '%s\n' "$status" | wc -l | tr -d ' ')
  echo "working tree ($total uncommitted, first 20):"
  printf '%s\n' "$status" | awk 'NR <= 20 { print "  " $0 }'
  echo "diff: $(git diff --shortstat 2>/dev/null | sed 's/^ *//')"
else
  echo "working tree: clean"
fi

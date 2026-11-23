#!/bin/sh
# Blocks an edit that adds a lint, type or shellcheck suppression.
# Exit 2 on a PreToolUse hook blocks the call and shows stderr to Claude.
# AGENT_ALLOW_SUPPRESSIONS=1 in the claude environment turns it off, for repos that follow an upstream style.
[ -z "$AGENT_ALLOW_SUPPRESSIONS" ] || exit 0

input=$(cat)
tool=$(printf '%s' "$input" | jq -r '.tool_name // empty')
file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
case "$file" in *.md | *.mdx | *.txt) exit 0 ;; esac

# The bracketed last letters keep this file from matching its own patterns.
pattern='eslint-disabl[e]|oxlint-disabl[e]|@ts-ignor[e]|@ts-expect-erro[r]|@ts-nochec[k]|# *noq[a]|# *type: *ignor[e]|# *pyright: *ignor[e]|#!?\[allow\(|@phpstan-ignor[e]|@mago[-]|shellcheck disabl[e]'

count() { printf '%s' "$1" | rg -o -e "$pattern" | wc -l | tr -d ' '; }

case "$tool" in
  Edit)
    old=$(printf '%s' "$input" | jq -r '.tool_input.old_string // empty')
    new=$(printf '%s' "$input" | jq -r '.tool_input.new_string // empty')
    ;;
  Write)
    old=
    [ -f "$file" ] && old=$(cat "$file")
    new=$(printf '%s' "$input" | jq -r '.tool_input.content // empty')
    ;;
  *) exit 0 ;;
esac

[ "$(count "$new")" -gt "$(count "$old")" ] || exit 0
echo "Blocked: this edit adds a suppression in $file. Fix the cause, or stop and say what blocks the fix." >&2
exit 2

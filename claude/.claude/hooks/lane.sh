#!/bin/sh
# Records this session's state for the statusline lane count: lane.sh working|waiting|end
input=$(cat)
session=$(printf '%s' "$input" | jq -r '.session_id // empty')
[ -n "$session" ] || exit 0
dir="$HOME/.claude/lanes"
if [ "$1" = end ]; then
  rm -f "$dir/$session"
  exit 0
fi
mkdir -p "$dir"
printf '%s\t%s\n' "$1" "$(printf '%s' "$input" | jq -r '.cwd // empty')" > "$dir/$session"

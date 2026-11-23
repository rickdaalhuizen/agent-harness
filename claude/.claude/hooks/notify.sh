#!/bin/sh
message="${1:-}"
title="Claude Code"

if [ -n "${TMUX_PANE:-}" ]; then
  session=$(tmux display-message -p -t "$TMUX_PANE" '#S' 2>/dev/null)
  [ -n "$session" ] && title="Claude Code: $session"
  pane_tty=$(tmux display-message -p -t "$TMUX_PANE" '#{pane_tty}' 2>/dev/null)
  # Hook stdout is not a tty, so ring the bell on the pane directly for monitor-bell.
  [ -n "$pane_tty" ] && printf '\a' >"$pane_tty"
fi

[ "${2:-}" = bell ] && exit 0

# tmux only forwards BEL to Ghostty for the attached session, so the banner and sound come from here.
osascript -e 'on run argv' \
  -e 'display notification (item 1 of argv) with title (item 2 of argv) sound name "Glass"' \
  -e 'end run' "$message" "$title"

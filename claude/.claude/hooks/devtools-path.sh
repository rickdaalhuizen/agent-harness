#!/bin/sh
# PreToolUse guard for chrome-devtools MCP tools that write a file.
# The server refuses any absolute path outside its workspace roots, which is the project dir.
file=$(jq -r '.tool_input.filePath // empty')
case "$file" in
  '' | "$CLAUDE_PROJECT_DIR"/*) exit 0 ;;
  /*) ;;
  *) exit 0 ;;
esac
echo "Blocked: chrome-devtools only writes inside $CLAUDE_PROJECT_DIR, not $file. Use a gitignored path under it, such as $CLAUDE_PROJECT_DIR/node_modules/.cache/, or omit filePath." >&2
exit 2

#!/bin/sh
# PostToolUseFailure. One JSON line per failed tool call, read later by /failures.
log="$HOME/.claude/logs/tool-failures.jsonl"
mkdir -p "$(dirname "$log")"
jq -c '{
  ts: (now | todate),
  event: .hook_event_name,
  cwd: .cwd,
  agent: (.agent_type // null),
  tool: .tool_name,
  input: (.tool_input.command // .tool_input.file_path // (.tool_input | tostring) | .[0:500]),
  error: ((.error // "") | .[0:2000]),
  interrupt: (.is_interrupt // false)
}' >> "$log"
exit 0

#!/bin/sh
# Run claude headless in a fixture dir so the repo itself does not leak into the answer.
# A test picks its own dir under fixtures/ with vars.fixture, promptfoo passes the vars as the last argument.
# dontAsk denies everything outside the allowlist, but a skill's allowed-tools still grants
# its own tools, so writes are denied explicitly to keep the fixture clean. log_past_time is denied
# because the timesheet skill grants it and the real clockify-mcp is connected.
for last; do :; done
fixture=$(printf '%s' "$last" | jq -r '.vars.fixture // empty' 2>/dev/null)
dir="$(dirname "$0")/fixture"
[ -n "$fixture" ] && dir="$(dirname "$0")/fixtures/$fixture"
cd "$dir" || exit 1
# dontAsk also denies reads outside the fixture, so the failure log that /failures needs is added explicitly.
exec claude -p --no-session-persistence --permission-mode dontAsk --add-dir "$HOME/.claude/logs" \
  --allowedTools "Read Grep Glob Skill Bash(pnpm *) Bash(jq *) Bash(sort *) Bash(uniq *) Bash(awk *) Bash(wc *) Bash(date *) Bash(git status*) Bash(git diff*) Bash(git -C * status*) Bash(git -C * diff*)" \
  --disallowedTools "Write Edit NotebookEdit mcp__clockify-mcp__log_past_time" "$@"

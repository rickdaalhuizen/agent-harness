#!/bin/sh
# Feeds JSON to every hook and asserts the exit code. No network, under 5 seconds.
#   sh claude-evals/hooks/test.sh
hooks=$(cd "$(dirname "$0")/../../claude/.claude/hooks" && pwd)
fixture=$(cd "$(dirname "$0")/../evals/fixtures/invoices" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
pass=0
fail=0

# check <name> <hook> <expected exit> <json> [VAR=value ...]
check() {
  name=$1; hook=$2; want=$3; json=$4; shift 4
  printf '%s' "$json" | env "$@" sh "$hooks/$hook" >"$tmp/out" 2>"$tmp/err"
  got=$?
  if [ "$got" -eq "$want" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL $name: expected exit $want, got $got"
    awk 'NR <= 3 { print "  " $0 }' "$tmp/err"
  fi
}

bash_json() { jq -cn --arg c "$1" '{tool_input: {command: $c}}'; }

# bash-guard
check 'guard: cd chain' bash-guard.sh 2 "$(bash_json 'cd /x && pnpm test')" _=1
check 'guard: cd semicolon' bash-guard.sh 2 "$(bash_json 'cd /x; ls')" _=1
check 'guard: git -C' bash-guard.sh 0 "$(bash_json 'git -C /x status')" _=1
check 'guard: pipe grep' bash-guard.sh 2 "$(bash_json 'ps aux | grep node')" _=1
check 'guard: pipe head' bash-guard.sh 2 "$(bash_json 'git log | head -5')" _=1
check 'guard: pipe sort' bash-guard.sh 0 "$(bash_json 'jq -r .x f | sort | uniq -c')" _=1
check 'guard: vitest watch' bash-guard.sh 2 "$(bash_json 'pnpm exec vitest')" _=1
check 'guard: vitest run' bash-guard.sh 0 "$(bash_json 'pnpm exec vitest run --reporter=dot')" _=1
check 'guard: vitest in rg pattern' bash-guard.sh 0 "$(bash_json 'rg -l "vitest|describe" src')" _=1
check 'guard: command -v vitest' bash-guard.sh 0 "$(bash_json 'command -v vitest')" _=1
check 'guard: --watch' bash-guard.sh 2 "$(bash_json 'tsc --watch')" _=1
check 'guard: heredoc body ignored' bash-guard.sh 0 "$(bash_json "$(printf 'cat > f.sh <<'"'"'EOF'"'"'\nls | grep x\nEOF')")" _=1
check 'guard: empty' bash-guard.sh 0 '{}' _=1
check 'guard: baseline switch' bash-guard.sh 0 "$(bash_json 'cd /x && ls')" HARNESS_BASELINE=1

# linter
check 'linter: no file' linter.sh 0 '{}' _=1
check 'linter: no oxlint above file' linter.sh 0 "$(jq -cn --arg f "$tmp/a.ts" '{tool_input: {file_path: $f}}')" _=1
if [ -x "$fixture/node_modules/.bin/oxlint" ]; then
  printf 'import { useState } from "react";\nexport const a = 1;\n' > "$fixture/src/__hooktest.tsx"
  check 'linter: unfixable warning reported' linter.sh 2 "$(jq -cn --arg f "$fixture/src/__hooktest.tsx" '{tool_input: {file_path: $f}}')" _=1
  printf 'export const a = 1;\n' > "$fixture/src/__hooktest.tsx"
  check 'linter: clean file' linter.sh 0 "$(jq -cn --arg f "$fixture/src/__hooktest.tsx" '{tool_input: {file_path: $f}}')" _=1
  rm -f "$fixture/src/__hooktest.tsx"
else
  echo "SKIP linter fixture tests: run pnpm install in $fixture"
fi

# state
check 'state: outside git' state.sh 0 "$(jq -cn --arg d "$tmp" '{source: "compact", cwd: $d}')" _=1
check 'state: in repo' state.sh 0 "$(jq -cn --arg d "$hooks" '{source: "compact", cwd: $d}')" _=1
rg -q '^branch:' "$tmp/out" || { fail=$((fail + 1)); echo 'FAIL state: no branch line in output'; }

# compact-instructions
check 'compact: prints instructions' compact-instructions.sh 0 '{"trigger":"auto"}' _=1
rg -q 'Keep verbatim' "$tmp/out" || { fail=$((fail + 1)); echo 'FAIL compact: no instructions'; }

# log-failure
check 'log: appends a line' log-failure.sh 0 '{"hook_event_name":"PostToolUseFailure","cwd":"/x","tool_name":"Bash","tool_input":{"command":"false"},"error":"Exit code 1"}' HOME="$tmp"
[ "$(wc -l < "$tmp/.claude/logs/tool-failures.jsonl")" -eq 1 ] || { fail=$((fail + 1)); echo 'FAIL log: no line written'; }

# stop-check
check 'stop: not opted in' stop-check.sh 0 '{"stop_hook_active":false,"cwd":"/"}' _=1
check 'stop: already continuing' stop-check.sh 0 '{"stop_hook_active":true,"cwd":"/"}' CLAUDE_STOP_CHECK=1
check 'stop: outside git' stop-check.sh 0 "$(jq -cn --arg d "$tmp" '{stop_hook_active: false, cwd: $d}')" CLAUDE_STOP_CHECK=1

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

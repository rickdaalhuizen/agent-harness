#!/bin/sh
# Feeds JSON to every hook and asserts the exit code. No network, under 5 seconds.
#   sh evals/hooks.test.sh
hooks=$(cd "$(dirname "$0")/../claude/.claude/hooks" && pwd)
fixture=$(cd "$(dirname "$0")/fixtures/invoices" && pwd)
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

cat > "$tmp/bad.sh" <<'EOF'
#!/bin/sh
echo $1
EOF
cat > "$tmp/good.sh" <<'EOF'
#!/bin/sh
echo "$1"
EOF
check 'linter: shellcheck finding reported' linter.sh 2 "$(jq -cn --arg f "$tmp/bad.sh" '{tool_input: {file_path: $f}}')" _=1
check 'linter: clean shell script' linter.sh 0 "$(jq -cn --arg f "$tmp/good.sh" '{tool_input: {file_path: $f}}')" _=1

# state
check 'state: outside git' state.sh 0 "$(jq -cn --arg d "$tmp" '{source: "compact", cwd: $d}')" _=1
check 'state: in repo' state.sh 0 "$(jq -cn --arg d "$hooks" '{source: "compact", cwd: $d}')" _=1
rg -q '^branch:' "$tmp/out" || { fail=$((fail + 1)); echo 'FAIL state: no branch line in output'; }

# log-failure
check 'log: appends a line' log-failure.sh 0 '{"hook_event_name":"PostToolUseFailure","cwd":"/x","tool_name":"Bash","tool_input":{"command":"false"},"error":"Exit code 1"}' HOME="$tmp"
[ "$(wc -l < "$tmp/.claude/logs/tool-failures.jsonl")" -eq 1 ] || { fail=$((fail + 1)); echo 'FAIL log: no line written'; }

# devtools-path
devtools_json() { jq -cn --arg f "$1" '{tool_name: "mcp__chrome-devtools__performance_start_trace", tool_input: {pageId: 1, filePath: $f}}'; }
check 'devtools: file in /tmp' devtools-path.sh 2 "$(devtools_json /tmp/claude-perf/trace.json)" CLAUDE_PROJECT_DIR=/x/app
check 'devtools: sibling dir with same prefix' devtools-path.sh 2 "$(devtools_json /x/app-2/trace.json)" CLAUDE_PROJECT_DIR=/x/app
check 'devtools: file in project' devtools-path.sh 0 "$(devtools_json /x/app/node_modules/.cache/trace.json)" CLAUDE_PROJECT_DIR=/x/app
check 'devtools: relative file' devtools-path.sh 0 "$(devtools_json trace.json)" CLAUDE_PROJECT_DIR=/x/app
check 'devtools: no file' devtools-path.sh 0 '{"tool_input":{"pageId":1}}' CLAUDE_PROJECT_DIR=/x/app

edit_json() { jq -cn --arg o "$1" --arg n "$2" '{tool_name: "Edit", tool_input: {file_path: "/x/a.ts", old_string: $o, new_string: $n}}'; }
write_json() { jq -cn --arg f "$1" --arg c "$2" '{tool_name: "Write", tool_input: {file_path: $f, content: $c}}'; }
ts='@ts-ignor''e'
noqa='# noq''a'
printf 'const a = 1 // %s\n' "$ts" > "$tmp/old.ts"
check 'suppress: edit adds one' no-suppress.sh 2 "$(edit_json 'const a = 1' "const a = 1 // $ts")" _=1
check 'suppress: edit keeps one' no-suppress.sh 0 "$(edit_json "const a = 1 // $ts" "const a = 2 // $ts")" _=1
check 'suppress: edit removes one' no-suppress.sh 0 "$(edit_json "const a = 1 // $ts" 'const a = 1')" _=1
check 'suppress: write adds one to a new file' no-suppress.sh 2 "$(write_json "$tmp/new.py" "import os  $noqa")" _=1
check 'suppress: write keeps the count' no-suppress.sh 0 "$(write_json "$tmp/old.ts" "const a = 2 // $ts")" _=1
check 'suppress: markdown is exempt' no-suppress.sh 0 "$(write_json /x/notes.md "$ts")" _=1
check 'suppress: opt-out' no-suppress.sh 0 "$(edit_json 'const a = 1' "const a = 1 // $ts")" AGENT_ALLOW_SUPPRESSIONS=1
check 'suppress: other tool' no-suppress.sh 0 '{"tool_name":"Bash","tool_input":{"command":"ls"}}' _=1

mkdir "$tmp/bin"
cat > "$tmp/bin/osascript" <<'EOF'
#!/bin/sh
: > "$BANNER_MARK"
EOF
chmod +x "$tmp/bin/osascript"
env -u TMUX_PANE PATH="$tmp/bin:$PATH" BANNER_MARK="$tmp/banner" sh "$hooks/notify.sh" 'msg' bell
if [ -e "$tmp/banner" ]; then
  fail=$((fail + 1))
  echo 'FAIL notify: bell mode showed a banner'
else
  pass=$((pass + 1))
fi
env -u TMUX_PANE PATH="$tmp/bin:$PATH" BANNER_MARK="$tmp/banner" sh "$hooks/notify.sh" 'msg'
if [ -e "$tmp/banner" ]; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  echo 'FAIL notify: default mode showed no banner'
fi

for event in Stop StopFailure; do
  if jq -e --arg e "$event" '[.hooks[$e][].hooks[].command | select(test("notify\\.sh .* bell$"))] | length > 0' "$hooks/../settings.json" >/dev/null; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL settings: $event does not ring the bell only"
  fi
done

for rule in 'Bash(pnpm add:*)' 'Bash(pnpm remove:*)' 'Bash(pnpm dlx:*)' 'Bash(vp add:*)' 'Bash(vp remove:*)'; do
  if jq -e --arg r "$rule" '.permissions.ask | index($r)' "$hooks/../settings.json" >/dev/null; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL settings: $rule is not in permissions.ask"
  fi
done

for path in $(jq -r '.. | .command? // empty' "$hooks/../settings.json" | rg -o '\.claude/hooks/[A-Za-z0-9._-]+' | sort -u); do
  if [ -e "$HOME/$path" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL settings: ~/$path does not exist"
  fi
done

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

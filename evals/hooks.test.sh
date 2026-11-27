#!/bin/sh
# Feeds JSON to every hook and transcripts to the failures script, and checks the result. No network, under 5 seconds.
#   sh evals/hooks.test.sh
hooks=$(cd "$(dirname "$0")/../claude/.claude/hooks" && pwd)
skills=$(cd "$(dirname "$0")/../claude/.claude/skills" && pwd)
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

# failures
session="$tmp/home/.claude/projects/-x/s"
mkdir -p "$session/subagents"
now=$(date -u +%Y-%m-%dT%H:%M:%S.000Z)
# call <ts> <id> <tool> <input json> <is_error> <result>
call() {
  jq -cn --arg ts "$1" --arg id "$2" --arg tool "$3" --argjson input "$4" --argjson err "$5" --arg out "$6" \
    '{type: "assistant", timestamp: $ts, message: {content: [{type: "tool_use", id: $id, name: $tool, input: $input}]}},
     {type: "user", timestamp: $ts, message: {content: [{type: "tool_result", tool_use_id: $id, is_error: $err, content: $out}]}}'
}
blocked='PreToolUse:Bash hook error: [~/.claude/hooks/bash-guard.sh]: Blocked: cd chained with && or ;. Run one command per call.'
{
  for i in 1 2 3; do
    jq -cn --arg ts "$now" --arg i "$i" '
      {type: "assistant", timestamp: $ts, message: {content: [
        {type: "tool_use", id: "toolu_tsc\($i)", name: "Bash", input: {command: "pnpm -C app\($i) exec tsc"}},
        {type: "tool_use", id: "toolu_ok\($i)", name: "Bash", input: {command: "pnpm -C app exec tsc"}}]}},
      {type: "user", timestamp: $ts, message: {content: [
        {type: "tool_result", tool_use_id: "toolu_tsc\($i)", is_error: true, content: "Exit code 2\nsrc/a.ts(1,1): error TS2345"},
        {type: "tool_result", tool_use_id: "toolu_ok\($i)", is_error: false, content: "ok"}]}}'
    call "$now" "repl_edit$i" Edit "$(jq -cn --arg f "/x/f$i.ts" '{file_path: $f, old_string: "a", new_string: "b"}')" true '<tool_use_error>String to replace not found in file.</tool_use_error>'
    call 2020-01-01T00:00:00.000Z "toolu_old$i" Bash '{"command":"pnpm -C app exec tsc"}' true 'Exit code 9'
    jq -cn --arg ts "$now" '{type: "assistant", isApiErrorMessage: true, timestamp: $ts, message: {content: [{type: "text", text: "API Error: Your computer went to sleep mid-response. The response above may be incomplete."}]}}'
  done
  call "$now" toolu_read1 Read '{"file_path":"/x/a"}' true 'File does not exist.'
  call "$now" toolu_read2 Read '{"file_path":"/x/b"}' true 'File does not exist.'
} > "$session.jsonl"
{
  call "$now" toolu_cd1 Bash '{"command":"cd /x && ls"}' true "Permission denied for Bash: $blocked"
  call "$now" repl_cd2 Bash '{"command":"cd /y; ls"}' true "$blocked"
  call "$now" repl_cd3 Bash '{"command":"cd /z && pnpm test"}' true "$blocked"
} > "$session/subagents/agent-a.jsonl"
HOME="$tmp/home" sh "$skills/failures/errors.sh" > "$tmp/clusters" 2>"$tmp/err"
got=$(jq -c -s 'map({tool, count}) | sort_by(.tool)' "$tmp/clusters")
want='[{"tool":"Bash","count":3},{"tool":"Bash","count":3},{"tool":"Edit","count":3},{"tool":"api","count":3}]'
if [ "$got" = "$want" ]; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  echo "FAIL failures: clusters $got, expected $want"
  awk 'NR <= 3 { print "  " $0 }' "$tmp/err"
fi
if jq -e -s 'any(.err | contains("bash-guard.sh"))' "$tmp/clusters" >/dev/null; then
  pass=$((pass + 1))
else
  fail=$((fail + 1))
  echo 'FAIL failures: no cluster names the blocking hook'
fi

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

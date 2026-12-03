#!/bin/sh
# Feeds JSON to every hook and transcripts to the failures and metrics scripts, and checks the result. No network, under 5 seconds.
#   sh evals/hooks.test.sh
hooks=$(cd "$(dirname "$0")/../claude/.claude/hooks" && pwd)
skills=$(cd "$(dirname "$0")/../claude/.claude/skills" && pwd)
fixture=$(cd "$(dirname "$0")/fixtures/invoices" && pwd)
format_fixture=$(cd "$(dirname "$0")/fixtures/format" && pwd)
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
check 'guard: pipe cat' bash-guard.sh 2 "$(bash_json 'git show HEAD:a.ts | cat')" _=1
check 'guard: pipe head' bash-guard.sh 0 "$(bash_json 'git log | head -5')" _=1
check 'guard: pipe sort' bash-guard.sh 0 "$(bash_json 'jq -r .x f | sort | uniq -c')" _=1
check 'guard: vitest watch' bash-guard.sh 2 "$(bash_json 'pnpm exec vitest')" _=1
check 'guard: vitest run' bash-guard.sh 0 "$(bash_json 'pnpm exec vitest run --reporter=dot')" _=1
check 'guard: vitest in rg pattern' bash-guard.sh 0 "$(bash_json 'rg -l "vitest|describe" src')" _=1
check 'guard: vitest in fd pattern after a pipe char' bash-guard.sh 0 "$(bash_json 'fd -t f "setup|vitest" src')" _=1
check 'guard: vitest in single-quoted pattern' bash-guard.sh 0 "$(bash_json "rg -l 'a|vitest' src")" _=1
check 'guard: vitest after a real pipe' bash-guard.sh 2 "$(bash_json 'echo x | vitest')" _=1
check 'guard: command -v vitest' bash-guard.sh 0 "$(bash_json 'command -v vitest')" _=1
check 'guard: --watch' bash-guard.sh 2 "$(bash_json 'tsc --watch')" _=1
check 'guard: heredoc body ignored' bash-guard.sh 0 "$(bash_json "$(printf 'cat > f.sh <<'"'"'EOF'"'"'\nls | grep x\nEOF')")" _=1
check 'guard: empty' bash-guard.sh 0 '{}' _=1

mkdir -p "$tmp/npm-app/sub" "$tmp/pnpm-app"
: > "$tmp/npm-app/package-lock.json"
: > "$tmp/pnpm-app/pnpm-lock.yaml"
guard_in() { jq -cn --arg c "$2" --arg d "$1" '{cwd: $d, tool_input: {command: $c}}'; }
check 'guard: pnpm in an npm project' bash-guard.sh 2 "$(guard_in "$tmp/npm-app" 'pnpm install')" _=1
check 'guard: pnpm -C into an npm project' bash-guard.sh 2 "$(guard_in "$tmp/pnpm-app" "pnpm -C $tmp/npm-app/sub test")" _=1
check 'guard: pnpm in a subdirectory of an npm project' bash-guard.sh 2 "$(guard_in "$tmp/npm-app/sub" 'pnpm exec tsc')" _=1
check 'guard: pnpm in a pnpm project' bash-guard.sh 0 "$(guard_in "$tmp/pnpm-app" 'pnpm install')" _=1
check 'guard: npm in an npm project' bash-guard.sh 0 "$(guard_in "$tmp/npm-app" 'npm ci')" _=1
check 'guard: pnpm as a search word' bash-guard.sh 0 "$(guard_in "$tmp/npm-app" 'rg -l pnpm src')" _=1

# linter
edit_json() { jq -cn --arg f "$1" '{hook_event_name: "PostToolUse", session_id: "t", tool_input: {file_path: $f}}'; }
stop_json='{"hook_event_name": "Stop", "session_id": "t"}'
# lint_turn <name> <expected exit at Stop> <file>
lint_turn() {
  check "$1: edit" linter.sh 0 "$(edit_json "$3")" TMPDIR="$tmp"
  check "$1" linter.sh "$2" "$stop_json" TMPDIR="$tmp"
}
check 'linter: no file' linter.sh 0 '{}' TMPDIR="$tmp"
check 'linter: stop without edits' linter.sh 0 "$stop_json" TMPDIR="$tmp"
lint_turn 'linter: no oxlint above file' 0 "$tmp/a.ts"
if [ -x "$fixture/node_modules/.bin/oxlint" ]; then
  printf 'import { useState } from "react";\nexport const a = 1;\n' > "$fixture/src/__hooktest.tsx"
  lint_turn 'linter: unfixable warning reported' 2 "$fixture/src/__hooktest.tsx"
  check 'linter: stop after the report has nothing left' linter.sh 0 "$stop_json" TMPDIR="$tmp"
  printf 'export const a = 1;\n' > "$fixture/src/__hooktest.tsx"
  lint_turn 'linter: clean file' 0 "$fixture/src/__hooktest.tsx"
  rm -f "$fixture/src/__hooktest.tsx"
else
  echo "SKIP linter fixture tests: run pnpm install in $fixture"
fi
if [ -x "$format_fixture/node_modules/.bin/oxfmt" ]; then
  unformatted="export const a = 'x'"
  printf '%s\n' "$unformatted" > "$format_fixture/src/__hooktest.ts"
  check 'linter: edit' linter.sh 0 "$(edit_json "$format_fixture/src/__hooktest.ts")" TMPDIR="$tmp"
  [ "$(cat "$format_fixture/src/__hooktest.ts")" = "$unformatted" ] || { fail=$((fail + 1)); echo 'FAIL linter: the file changed before the turn ended'; }
  check 'linter: formatted at stop' linter.sh 0 "$stop_json" TMPDIR="$tmp"
  [ "$(cat "$format_fixture/src/__hooktest.ts")" = "$unformatted" ] && { fail=$((fail + 1)); echo 'FAIL linter: the file was not formatted when the turn ended'; }
  rm -f "$format_fixture/src/__hooktest.ts"
else
  echo "SKIP linter format tests: run pnpm install in $format_fixture"
fi

cat > "$tmp/bad.sh" <<'EOF'
#!/bin/sh
echo $1
EOF
cat > "$tmp/good.sh" <<'EOF'
#!/bin/sh
echo "$1"
EOF
lint_turn 'linter: shellcheck finding reported' 2 "$tmp/bad.sh"
lint_turn 'linter: clean shell script' 0 "$tmp/good.sh"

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

# stop-gate
repo="$tmp/repo"
git init -q "$repo"
printf 'a\n' > "$repo/a.ts"
printf 'a\n' > "$repo/README.md"
git -C "$repo" add .
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --no-verify -m init
clean() { git -C "$repo" checkout -q -- .; git -C "$repo" clean -qfd; }
change() { clean; printf 'b\n' > "$repo/$1"; }
# Offsets are seconds from now, so a file changed by the test sits at offset 0.
at() { jq -nr --argjson o "$1" '(now + $o | floor | todate | .[0:19]) + ".000Z"'; }
prompt() { jq -cn --arg ts "$(at "$1")" '{type: "user", timestamp: $ts, message: {content: "go"}}'; }
use() { jq -cn --arg ts "$(at "$1")" --arg id "$2" --arg n "$3" --argjson i "$4" '{type: "assistant", timestamp: $ts, message: {content: [{type: "tool_use", id: $id, name: $n, input: $i}]}}'; }
result() { jq -cn --arg ts "$(at "$1")" --arg id "$2" --argjson e "$3" --arg c "$4" '{type: "user", timestamp: $ts, message: {content: [{type: "tool_result", tool_use_id: $id, is_error: $e, content: $c}]}}'; }
# repl_event <offset> <eval> <result|error>
repl_event() {
  jq -cn --arg ts "$(at "$1")" --arg n "$2" --arg tag "$3" \
    '{type: "user", timestamp: $ts, message: {content: [{type: "tool_result", tool_use_id: "poll", content: "<system>nonces: n1</system>\n<event nonce=\"n1\" kind=\"repl-eval\" at=\"\($ts)\" eval=\"\($n)\" ms=\"9\" status=\"settled\">\n<\($tag)>x</\($tag)>\n</event>"}]}}'
}
reply() { jq -cn --arg ts "$(at "$1")" '{type: "assistant", timestamp: $ts, message: {content: [{type: "text", text: "done"}]}}'; }
# gate <name> <expected exit> <stop_hook_active> <transcript line>...
gate() {
  name=$1; want=$2; active=$3; shift 3
  printf '%s\n' "$@" > "$tmp/transcript.jsonl"
  check "$name" stop-gate.sh "$want" "$(jq -cn --arg p "$tmp/transcript.jsonl" --arg d "$repo" --argjson a "$active" '{transcript_path: $p, cwd: $d, stop_hook_active: $a}')" _=1
}
ts_edit=$(jq -cn --arg f "$repo/a.ts" '{file_path: $f, old_string: "a", new_string: "b"}')
tmp_write=$(jq -cn --arg f "$tmp/msg.txt" '{file_path: $f, content: "fix: x"}')
test_run='{"command":"pnpm -C /x test"}'
repl_edit_test=$(jq -cn '([96] | implode) as $b | {code: "await edit(\"a.ts\", \"a\", \"b\");\nawait $\($b)pnpm test\($b);"}')
repl_edit=$(jq -cn '{code: "await write(\"a.ts\", \"b\");"}')
glob_search='{"command":"rg -l --glob \"*.test.*\" shadow src"}'
md_edit=$(jq -cn --arg f "$repo/README.md" '{file_path: $f, old_string: "a", new_string: "b"}')
change a.ts
gate 'gate: edit then passing check' 0 false "$(prompt -60)" "$(use -40 e1 Edit "$ts_edit")" "$(result -40 e1 false)" "$(use 4 c1 Bash "$test_run")" "$(result 5 c1 false)" "$(reply 10)"
gate 'gate: edit after the check' 2 false "$(prompt -60)" "$(use -31 c1 Bash "$test_run")" "$(result -30 c1 false)" "$(use 0 e1 Edit "$ts_edit")" "$(result 0 e1 false)" "$(reply 10)"
gate 'gate: second stop is let through' 0 true "$(prompt -60)" "$(use -31 c1 Bash "$test_run")" "$(result -30 c1 false)" "$(use 0 e1 Edit "$ts_edit")" "$(result 0 e1 false)" "$(reply 10)"
gate 'gate: failing check' 2 false "$(prompt -60)" "$(use -40 e1 Edit "$ts_edit")" "$(result -40 e1 false)" "$(use 4 c1 Bash "$test_run")" "$(result 5 c1 true)" "$(reply 10)"
gate 'gate: a search for test files is not a check' 2 false "$(prompt -60)" "$(use 0 e1 Edit "$ts_edit")" "$(result 0 e1 false)" "$(use 4 s1 Bash "$glob_search")" "$(result 5 s1 false)" "$(reply 10)"
gate 'gate: qa agent after edit' 0 false "$(prompt -60)" "$(use 0 e1 Edit "$ts_edit")" "$(result 0 e1 false)" "$(use 4 q1 Agent '{"subagent_type":"qa","prompt":"check"}')" "$(result 5 q1 false)" "$(reply 10)"
gate 'gate: change from an earlier turn' 0 false "$(prompt 2)" "$(reply 10)"
gate 'gate: file changed after the last transcript line, by a stop hook' 0 false "$(prompt -60)" "$(use -31 c1 Bash "$test_run")" "$(result -30 c1 false)" "$(reply -10)"
gate 'gate: REPL edit and check in one script that passed' 0 false "$(prompt -60)" "$(use -1 r1 REPL "$repl_edit_test")" "$(result -1 r1 false '(dispatched #7)')" "$(repl_event 5 7 result)" "$(reply 10)"
gate 'gate: REPL check that threw' 2 false "$(prompt -60)" "$(use -1 r1 REPL "$repl_edit_test")" "$(result -1 r1 false '(dispatched #7)')" "$(repl_event 5 7 error)" "$(reply 10)"
gate 'gate: REPL check still running' 2 false "$(prompt -60)" "$(use -1 r1 REPL "$repl_edit_test")" "$(result -1 r1 false '(dispatched #7)')" "$(reply 10)"
gate 'gate: REPL check run inline' 0 false "$(prompt -60)" "$(use 4 r1 REPL "$repl_edit_test")" "$(result 5 r1 false 'ok')" "$(reply 10)"
gate 'gate: REPL edit without check' 2 false "$(prompt -60)" "$(use 0 r1 REPL "$repl_edit")" "$(result 0 r1 false '(dispatched #7)')" "$(repl_event 1 7 result)" "$(reply 10)"
gate 'gate: write outside the repo after the check' 0 false "$(prompt -60)" "$(use 4 c1 Bash "$test_run")" "$(result 5 c1 false)" "$(use 6 w1 Write "$tmp_write")" "$(result 6 w1 false)" "$(reply 10)"
change README.md
gate 'gate: markdown change only' 0 false "$(prompt -60)" "$(use 0 e1 Edit "$md_edit")" "$(result 0 e1 false)" "$(reply 10)"
change b.ts
gate 'gate: new file without check' 2 false "$(prompt -60)" "$(use 0 w1 Write "$ts_edit")" "$(result 0 w1 false)" "$(reply 10)"
clean
gate 'gate: edits undone with git restore' 0 false "$(prompt -60)" "$(use -40 e1 Edit "$ts_edit")" "$(result -40 e1 false)" "$(use -1 g1 Bash '{"command":"git restore ."}')" "$(result 0 g1 false)" "$(reply 10)"
check 'gate: no transcript' stop-gate.sh 0 '{"transcript_path":"/nonexistent.jsonl"}' _=1
printf '%s\n' "$(prompt -60)" > "$tmp/transcript.jsonl"
check 'gate: outside a git repo' stop-gate.sh 0 "$(jq -cn --arg p "$tmp/transcript.jsonl" --arg d "$tmp/home" '{transcript_path: $p, cwd: $d}')" _=1

# expect <name> <command...>: passes when the command exits 0
expect() {
  name=$1; shift
  if "$@" >/dev/null; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL $name"
  fi
}

contains() { case $1 in *"$2"*) return 0 ;; esac; return 1; }
lacks() { ! contains "$@"; }

# lane
lanes="$tmp/lanehome/.claude/lanes"
lane() { printf '{"session_id":"%s","cwd":"/x/%s"}' "$2" "$2" | HOME="$tmp/lanehome" sh "$hooks/lane.sh" "$1"; }
lane working s1
expect 'lane: working recorded with cwd' [ "$(cat "$lanes/s1")" = "$(printf 'working\t/x/s1')" ]
lane waiting s1
expect 'lane: waiting replaces working' [ "$(cat "$lanes/s1")" = "$(printf 'waiting\t/x/s1')" ]
statusline() { printf '{}' | HOME="$tmp/lanehome" bash "$hooks/../statusline.sh"; }
expect 'statusline: one lane shows no count' lacks "$(statusline)" waiting
lane working s2
expect 'statusline: lane count' contains "$(statusline)" '1 working · 1 waiting'
lane end s1
expect 'lane: end removes the lane' [ ! -e "$lanes/s1" ]

# metrics
mdir="$tmp/mhome/.claude/projects/-m"
mkdir -p "$mdir/a/subagents"
base=$(jq -n 'now | floor - 6000')
# at <offset s> [extra json]
at() { jq -cn --argjson t "$((base + $1))" --argjson x "${2:-null}" '{type: "assistant", timestamp: ($t | todate), message: {content: []}} + $x'; }
user() { jq -cn --arg c "$1" '{type: "user", message: {content: $c}}'; }
err() { jq -cn --argjson e "$1" '{type: "user", message: {content: [{type: "tool_result", tool_use_id: "t", is_error: $e, content: "x"}]}}'; }
{
  at 0 "$(user 'add a test')"
  at 10 "$(user 'nee, dat is fout')"
  at 20 "$(jq -cn '{type: "user", isMeta: true, message: {content: "no meta"}}')"
  at 30 "$(user '<command-name>/clear</command-name>')"
  at 40 "$(jq -cn '{type: "user", isCompactSummary: true, message: {content: "no summary"}}')"
  at 50 "$(err true)"
  at 60 "$(err false)"
  i=0; while [ "$i" -le 3600 ]; do at "$i"; i=$((i + 240)); done
  at 5600
  jq -cn '{type: "user", timestamp: "2020-01-01T00:00:00.000Z", message: {content: [{type: "tool_result", tool_use_id: "t", is_error: true, content: "x"}]}}'
} > "$mdir/a.jsonl"
{
  at 1800 "$(user 'nee')"
  at 1810 "$(err true)"
  i=1800; while [ "$i" -le 5400 ]; do at "$i"; i=$((i + 240)); done
} > "$mdir/a/subagents/agent-1.jsonl"
got=$(HOME="$tmp/mhome" sh "$skills/weekly/metrics.sh" 1)
want='{"days":1,"sessions":1,"prompts":2,"corrections":1,"compactions":1,"errors":2,"agent_hours":2,"wall_hours":1.5,"parallelism":1.33}'
expect "metrics: got $got, expected $want" [ "$got" = "$want" ]
mkdir -p "$tmp/empty/.claude/projects"
expect 'metrics: no transcripts' [ "$(HOME="$tmp/empty" sh "$skills/weekly/metrics.sh" 7 | jq -c '[.sessions, .agent_hours, .parallelism]')" = '[0,0,0]' ]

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

expect 'settings: StopFailure rings the bell only' jq -e '[.hooks.StopFailure[].hooks[].command | select(test("notify\\.sh .* bell$"))] | length > 0' "$hooks/../settings.json"
expect 'settings: Stop does not notify, the statusline lane count does' jq -e '[.hooks.Stop[].hooks[].command | select(test("notify\\.sh"))] | length == 0' "$hooks/../settings.json"
hook_commands=$(jq -r '.hooks | to_entries[] | .key as $e | .value[].hooks[].command | "\($e):\(.)"' "$hooks/../settings.json")
for hook in 'Stop:~/.claude/hooks/stop-gate.sh' 'Stop:~/.claude/hooks/lane.sh waiting' 'UserPromptSubmit:~/.claude/hooks/lane.sh working' 'SessionEnd:~/.claude/hooks/lane.sh end'; do
  expect "settings: $hook" contains "$hook_commands" "$hook"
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

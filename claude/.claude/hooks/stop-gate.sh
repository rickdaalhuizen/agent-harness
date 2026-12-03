#!/bin/sh
# Stop hook: blocks the end of a turn when a file in the repo changed during the turn after its last passing check.
# Exit 2 hands stderr to Claude as the reason to keep working.
input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = true ] && exit 0
transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty')
[ -f "$transcript" ] || exit 0
top=$(git -C "$(printf '%s' "$input" | jq -r '.cwd // "."')" rev-parse --show-toplevel 2>/dev/null) || exit 0

changed=$({ git -C "$top" diff --name-only -z HEAD -- 2>/dev/null; git -C "$top" ls-files -o --exclude-standard -z; } \
  | (cd "$top" && xargs -0 stat -f '%Fm %N' 2>/dev/null))

# A file changed after the last transcript line was changed by a Stop hook such as the formatter, not by the turn.
stale=$(jq -n -r --arg changed "$changed" '
  def epoch: (.[0:19] + "Z" | fromdateiso8601) + (.[20:23] | tonumber) / 1000;
  def prompt: .type == "user" and (.isMeta | not) and (.isCompactSummary | not)
    and ((.message.content | type) == "string" or all(.message.content[]; .type != "tool_result"));
  def checks:
    (.name == "Agent" and .input.subagent_type == "qa")
    or ((.name == "Bash" or .name == "REPL")
        and ((.input.command // .input.code // "")
             | test("(?<![\\w.*-])(test|tests|lint|type-?check|tsc|vitest|jest|pytest|phpunit|verify|build|mago|cargo|go test|shellcheck|hooks\\.test|oxlint|ev)(?![\\w*-])")));
  def text: if type == "string" then . else [.[]? | .text? // empty] | join("") end;
  def repl_evals:
    .message.content | if type == "string" then . else [.[]? | if .type == "tool_result" then .content | text else .text? // empty end] | join("") end
    | split("</event>")[]
    | capture("<event (?<attrs>[^>]*kind=\"repl-eval\"[^>]*)>(?<body>[\\s\\S]*)")
    | select(.attrs | test("status=\"settled\""))
    | {eval: (.attrs | capture("eval=\"(?<n>[0-9]+)\"").n), at: (.attrs | capture("at=\"(?<t>[^\"]+)\"").t | epoch), ok: (.body | test("<error>") | not)};
  (reduce inputs as $r ({start: 0, end: 0, pass: 0, checks: {}, evals: {}};
    ($r.timestamp | if . then epoch else null end) as $t
    | (if $t then .end = ([.end, $t] | max) else . end)
    | if ($r | prompt) then .start = $t | .pass = 0 | .checks = {} | .evals = {}
      elif $r.type == "assistant" then
        reduce ($r.message.content[]? | select(.type == "tool_use")) as $u (.; .checks[$u.id] = ($u | checks))
      elif $r.type == "user" then
        reduce ($r.message.content | if type == "array" then .[] | select(.type == "tool_result") else empty end) as $res (.;
          if .checks[$res.tool_use_id] and ($res.is_error | not) then
            ([$res.content | text | capture("^\\(dispatched #(?<n>[0-9]+)\\)").n] | first) as $n
            | if $n then .evals[$n] = true elif $t then .pass = $t else . end
          else . end)
        | reduce ($r | repl_evals) as $e (.; if .evals[$e.eval] and $e.ok then .pass = ([.pass, $e.at] | max) else . end)
      else . end)) as $s
  | [$changed | split("\n")[] | capture("^(?<m>[0-9.]+) (?<p>.*)$") | select(.p | endswith(".md") | not) | .m | tonumber]
  | any(.[]; . > $s.start and . <= $s.end and . > $s.pass)' "$transcript")

if [ "$stale" = true ]; then
  echo "Files changed after the last passing check. Run the project's check now, or, if the user said not to run anything, say in your reply which check is not run." >&2
  exit 2
fi
exit 0

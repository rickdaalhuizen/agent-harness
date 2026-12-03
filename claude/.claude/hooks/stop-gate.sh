#!/bin/sh
# Stop hook: blocks the end of a turn that changed files after its last passing check.
# Exit 2 hands stderr to Claude as the reason to keep working.
input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false')" = true ] && exit 0
transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty')
[ -f "$transcript" ] || exit 0

# A REPL script that edits and then runs the check gets the same sequence number for both, so it counts as checked.
stale=$(jq -n -r '
  def prompt: .type == "user" and (.isMeta | not) and (.isCompactSummary | not)
    and ((.message.content | type) == "string" or all(.message.content[]; .type != "tool_result"));
  def text: (.input.command // .input.code // .input.prompt // "");
  def edits:
    (.name | test("^(Edit|Write|MultiEdit|NotebookEdit)$")) and ((.input.file_path // .input.notebook_path // "") | endswith(".md") | not)
    or (.name == "REPL" and ([.input.code // "" | scan("\\b(?:edit|write)\\(\\s*([\u0060\u0027\u0022][^\u0060\u0027\u0022]*)?") | .[0] // ""]
        | any(. == "" or (endswith(".md") | not))));
  def checks:
    (.name == "Agent" and .input.subagent_type == "qa")
    or ((.name == "Bash" or .name == "REPL")
        and (text | test("\\b(test|tests|lint|type-?check|tsc|vitest|jest|pytest|phpunit|verify|build|mago|cargo|go test|shellcheck|hooks\\.test|oxlint|ev)\\b")));
  reduce inputs as $r ({seq: 0, calls: {}, edit: 0, check: 0};
    if ($r | prompt) then {seq: 0, calls: {}, edit: 0, check: 0}
    elif $r.type == "assistant" then
      reduce ($r.message.content[]? | select(.type == "tool_use")) as $u (.;
        .seq += 1 | .calls[$u.id] = {seq, edit: ($u | edits), check: ($u | checks)})
    elif $r.type == "user" then
      reduce ($r.message.content[]? | select(.type == "tool_result" and (.is_error | not))) as $res (.;
        .calls[$res.tool_use_id] as $c
        | if $c == null then .
          else (if $c.edit then .edit = $c.seq else . end) | (if $c.check then .check = $c.seq else . end)
          end)
    else . end)
  | .edit > .check' "$transcript")

if [ "$stale" = true ]; then
  echo "Files changed after the last passing check. Run the project's check now, or, if the user said not to run anything, say in your reply which check is not run." >&2
  exit 2
fi
exit 0

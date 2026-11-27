def text: .message.content | if type == "string" then . else (map(select(.type == "text") | .text) | first // "") end;
def prompt: .type == "user" and (.isMeta | not) and (.isCompactSummary | not)
  and ((.message.content | type) == "string" or all(.message.content[]; .type != "tool_result"))
  and (text | startswith("<") | not);
select(.timestamp != null)
| {f: input_filename, t: (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdate)} as $l
| select($l.t >= now - $days * 86400)
| ($l.f | test("/subagents/")) as $sub
| $l + {
    p: (if ($sub | not) and prompt then 1 else 0 end),
    x: (if ($sub | not) and prompt and (text | test("^\\s*(no|nope|nee|niet|wrong|fout|stop|undo|revert|why did you|waarom|that.s not|dat is niet|don.t|doe niet)\\b"; "i")) then 1 else 0 end),
    c: (if ($sub | not) and .isCompactSummary then 1 else 0 end),
    e: ([.message.content[]? | objects | select(.type == "tool_result" and .is_error)] | length)
  }

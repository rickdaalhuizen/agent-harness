#!/bin/sh
# Clusters of 3 or more errors in the Claude Code transcripts of the last $1 days (default 14), largest first, one JSON object per line.
days=${1:-14}
fd --no-ignore -e jsonl --changed-within "${days}d" . "$HOME/.claude/projects" \
  -X rg --no-filename --no-line-number -F -e '"is_error":true' -e '"isApiErrorMessage":true' -e '"type":"tool_use"' |
  jq -n -c --argjson days "$days" '
    def key:
      split("\n")[0]
      | gsub("</?tool_use_error>|^(McpToolError: )?Permission denied for [^:]+: "; "")
      | split(". ")[0]
      | gsub("(?<![\\w~.])/[^\\s:,]+"; "<path>")
      | .[0:100];
    (now - $days * 86400 | todate) as $cut
    | reduce inputs as $r ({use: {}, err: []};
        if $r.isApiErrorMessage then
          .err += [select($r.timestamp >= $cut) | {tool: "api", input: "", error: $r.message.content[0].text}]
        elif $r.type == "assistant" then
          .use += ([$r.message.content[] | select(.type == "tool_use") | {(.id): {tool: .name, input: ((.input.command // .input.file_path // (.input | tostring))[0:500])}}] | add)
        elif $r.type == "user" then
          .err += [select($r.timestamp >= $cut) | $r.message.content[] | select(.type == "tool_result" and .is_error) | {id: .tool_use_id, error: .content}]
        else . end)
    | .use as $use
    | .err
    | map(($use[.id // ""] // {}) + . + {err: (.error | key)})
    | map(. + {cmd: (if .tool == "Bash" and (.err | startswith("Exit code")) then .input | split(" ") | map(select(. != "")) | .[0:2] | join(" ") else "" end)})
    | group_by([.tool, .err, .cmd])
    | map(select(length >= 3) | {count: length, tool: .[0].tool, err: .[0].err, cmd: .[0].cmd, example: (.[0].input[0:160]), error: (.[0].error | split("\n")[0:2] | join(" | ") | .[0:200])})
    | sort_by(-.count)
    | .[]'

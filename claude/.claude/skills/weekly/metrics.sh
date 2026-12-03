#!/bin/sh
# Agent activity from the Claude Code transcripts of the last $1 days (default 7), as one JSON object.
# Active time: consecutive lines of one transcript at most 1200 s apart. A longer pause ends the work block.
days=${1:-7}
fd --no-ignore -e jsonl --changed-within "${days}d" . "$HOME/.claude/projects" -X jq -c --argjson days "$days" -f "$(dirname "$0")/metrics.jq" |
  jq -n -c --argjson days "$days" '
    reduce inputs as $l ({file: null, open: null, spans: [], sessions: 0, prompts: 0, corrections: 0, compactions: 0, errors: 0};
      (if $l.f != .file then
         .spans += [.open | select(. != null)] | .file = $l.f | .open = [$l.t, $l.t]
         | .sessions += (if $l.f | test("/subagents/") then 0 else 1 end)
       elif $l.t - .open[1] <= 1200 then .open[1] = ([.open[1], $l.t] | max)
       else .spans += [.open] | .open = [$l.t, $l.t] end)
      | .prompts += $l.p | .corrections += $l.x | .compactions += $l.c | .errors += $l.e)
    | .spans += [.open | select(. != null)]
    | (.spans | map(.[1] - .[0]) | add // 0) as $agent
    | (.spans | sort | reduce .[] as $s ([]; if length > 0 and $s[0] <= .[-1][1] then .[-1][1] = ([.[-1][1], $s[1]] | max) else . + [$s] end)
       | map(.[1] - .[0]) | add // 0) as $wall
    | {days: $days, sessions, prompts, corrections, compactions, errors,
       agent_hours: ($agent / 36 | round / 100),
       wall_hours: ($wall / 36 | round / 100),
       parallelism: (if $wall > 0 then ($agent / $wall * 100 | round / 100) else 0 end)}'

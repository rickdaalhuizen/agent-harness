---
name: failures
description: Turns the tool-failure log into hooks, tests or rules, cluster by cluster, and saves confirmed lessons as memories.
argument-hint: "[days, default 14]"
disable-model-invocation: true
allowed-tools: Read Edit Write Bash(jq *) Bash(rg *) Bash(fd *) Bash(sort *) Bash(uniq *) Bash(sh ~/Code/Rick/agent-harness/evals/hooks.test.sh)
---

Clusters of 3 or more failed tool calls in the last $ARGUMENTS days (empty: 14), sorted by count:

!`jq -s -c '(now - (("$ARGUMENTS" | tonumber? // 14) * 86400)) as $cut | map(select((.ts | sub("\\.[0-9]+"; "") | fromdateiso8601) >= $cut) | . + {err: ((.error // "" | tostring | split("\n")[0]) as $l | ($l | capture("(?<k>Exit code [0-9]+)").k) // ($l | capture("(?<k>\\[[^\\]]+\\])").k) // $l[0:60]), cmd: (if (.input | type) == "string" then .input | split(" ") | map(select(. != "")) | .[0:2] | join(" ") else "" end)}) | group_by([.tool, .err, .cmd]) | map(select(length >= 3) | {count: length, tool: .[0].tool, err: .[0].err, cmd: .[0].cmd, example: (.[0].input | tostring | .[0:160]), error: (.[0].error // "" | tostring | split("\n")[0:2] | join(" | ") | .[0:200])}) | sort_by(-.count)' ~/.claude/logs/tool-failures.jsonl`

- Work from these clusters. Don't regroup the log yourself, read it only for detail on one cluster.
- Per cluster: the smallest fix.
- Fix order: a hook in `~/.claude/hooks/`, then a linter rule or test (its error names what to use instead), then a rule in `~/.claude/rules/` with its reason, then nothing (one-offs, outages, the classifier doing its job).
- Show one table with the columns #, Count, Cluster, Example, Fix, sorted by count, and wait for my pick.
- Per picked fix: first the failing case as a test in `~/Code/Rick/agent-harness/evals/hooks.test.sh` or `evals/tests.yaml`, then the fix, then run the test.
- Save each confirmed lesson as a memory of type feedback: what went wrong, why, how to apply.
- Report per cluster: fix, file, test result. Nothing else.

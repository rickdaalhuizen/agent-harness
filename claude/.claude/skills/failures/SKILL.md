---
name: failures
description: Turn the tool-failure log into hooks, tests or rules, cluster by cluster, and save the confirmed lessons as memories.
argument-hint: "[days, default 14]"
disable-model-invocation: true
allowed-tools: Read Edit Write Bash(jq *) Bash(rg *) Bash(fd *) Bash(sort *) Bash(uniq *) Bash(sh ~/Code/Rick/agent-harness/claude-evals/hooks/test.sh)
---

Log: `~/.claude/logs/tool-failures.jsonl`, one JSON line per failed tool call. Window: $ARGUMENTS days (empty: 14).

- Read the window with `jq`. Cluster by tool, the first error line (`Exit code N` or a `[tag]`) and the first two words of the command, inside one `jq` program with `group_by`: the cutoff from `now`, no `date` or shell pipes. Skip clusters under 3 events.
- Per cluster: count, one representative command and error, and the smallest fix.
- Fix order: a hook in `~/.claude/hooks/`, then a linter rule or test, then a rule in `~/.claude/rules/` with its reason, then nothing (one-offs, outages, the classifier doing its job).
- Show the table, grouped by count, and wait for my pick.
- Per picked fix: first the failing case as a test in `~/Code/Rick/agent-harness/claude-evals/hooks/test.sh` or `promptfooconfig.yaml`, then the fix, then run the test.
- Save each confirmed lesson as a memory of type feedback: what went wrong, why, how to apply.
- Report per cluster: fix, file, test result. Nothing else.

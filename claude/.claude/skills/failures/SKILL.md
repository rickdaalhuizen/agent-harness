---
name: failures
description: Turn the tool-failure log into hooks, tests or rules, cluster by cluster, and save the confirmed lessons as memories.
argument-hint: "[days, default 14]"
disable-model-invocation: true
allowed-tools: Read Edit Write Bash(jq *) Bash(rg *) Bash(fd *) Bash(sh *)
---

Log: `~/.claude/logs/tool-failures.jsonl`, one JSON line per failed tool call. Window: $ARGUMENTS days (empty: 14).

- Read the window with `jq`. Cluster by tool, the first error line (`Exit code N` or a `[tag]`) and the first two words of the command. Skip clusters under 3 events.
- Per cluster: count, one representative command and error, and the smallest fix in this order: a hook in `~/.claude/hooks/`, a linter rule or test, a rule in `~/.claude/rules/` with its reason, nothing (one-offs, outages, the classifier doing its job).
- A rule is the last resort: only when nothing can enforce it.
- Show the table, grouped by count, and wait for my pick.
- Per picked fix: first the failing case as a test in `~/Code/Rick/agent-harness/claude-evals/hooks/test.sh` or `promptfooconfig.yaml`, then the fix, then run the test.
- Save each confirmed lesson as a memory of type feedback: what went wrong, why, how to apply.
- Report per cluster: fix, file, test result. Nothing else.

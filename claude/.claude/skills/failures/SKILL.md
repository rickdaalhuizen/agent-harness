---
name: failures
description: Turns errors from the session transcripts (failed tool calls, hook blocks, permission denials, API errors) into hooks, tests or rules, cluster by cluster, and saves confirmed lessons as memories.
argument-hint: "[days, default 14]"
disable-model-invocation: true
allowed-tools: Read Edit Write Bash(jq *) Bash(rg *) Bash(fd *) Bash(sort *) Bash(uniq *) Bash(sh ~/.claude/skills/failures/errors.sh*) Bash(sh ~/Code/Rick/agent-harness/evals/hooks.test.sh)
---

Clusters of 3 or more errors from the session transcripts of the last $ARGUMENTS days (empty: 14), sorted by count. Tool `api` is an API error:

!`sh ~/.claude/skills/failures/errors.sh $ARGUMENTS`

- Work from these clusters. Don't regroup the errors yourself. For detail on one cluster, `rg -l` its error text in `~/.claude/projects`.
- Per cluster: the smallest fix.
- Fix order: a hook in `~/.claude/hooks/`, then a linter rule or test (its error names what to use instead), then a rule in `~/.claude/rules/` with its reason, then nothing (one-offs, outages, the classifier doing its job).
- Show one table with the columns #, Count, Cluster, Example, Fix, sorted by count, and wait for my pick.
- Per picked fix: first the failing case as a test in `~/Code/Rick/agent-harness/evals/hooks.test.sh` or `evals/tests.yaml`, then the fix, then run the test.
- Save each confirmed lesson as a memory of type feedback: what went wrong, why, how to apply.
- Report per cluster: fix, file, test result.

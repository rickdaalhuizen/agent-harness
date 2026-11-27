---
name: weekly
description: Weekly scorecard of the agent workflow, agent hours per logged hour, parallelism, PRs per logged day, compactions, corrections and errors, against the baseline and last week. Use at the end of a work week or when asked how the week went.
disable-model-invocation: true
model: sonnet
allowed-tools: Read Write Bash(sh ~/.claude/skills/weekly/metrics.sh*) Bash(sh ~/.claude/skills/failures/errors.sh*) Bash(gh search prs *) Bash(date *) mcp__clockify-mcp__get_current_user_profile mcp__clockify-mcp__get_summary_report
---

Transcript metrics of the last 7 days. `agent_hours` sums the active time of every session and subagent, `wall_hours` counts overlapping time once, `parallelism` is their ratio:

!`sh ~/.claude/skills/weekly/metrics.sh 7`

Error clusters of the last 7 days:

!`sh ~/.claude/skills/failures/errors.sh 7`

1. PRs merged: `gh search prs --author @me --merged --merged-at ">=<date 7 days ago>" --json repository,title --limit 200`. Count them.
2. Logged hours: `get_current_user_profile` for the user id, then `get_summary_report` with `dateRange: CUSTOM`, the same 7 days, `grouping: DATE` and `userIds: [<id>]`. Logged days are the dates with time.
3. Compute agent hours per logged hour and PRs per logged day. No logged hours: say so and skip both ratios.
4. Read `~/.claude/weekly.jsonl` for last week (missing on the first run).
5. One table, metric per row, columns this week, last week, baseline. Baseline from November 2026: 1.0 agent hour per logged hour, 7 PRs per logged day.
6. The top 3 error clusters, each with the smallest fix in one line. Don't fix them here: `/failures 7` does that.
7. Write `~/.claude/weekly.jsonl` back with this week appended as one JSON line: the date, the metrics object, PRs, logged hours and both ratios.
8. End with the one change with the largest expected gain for next week.

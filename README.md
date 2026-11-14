# agent-harness

Claude Code configuration, stowed into `~/.claude`, plus the evals that keep it honest.

```
claude/.claude/      CLAUDE.md, rules, hooks, skills, agents, workflows, settings.json
claude-evals/        promptfoo suite, fixtures, hook tests
fish/                ev and claude-usage functions
pi/                  system prompt for pi
```

## Evals

Each skill, CLAUDE.md and the frontend rule have a promptfoo test. Tests run `claude -p` headless in a read-only fixture.

```fish
ev                  # whole suite on sonnet medium
ev advice           # one skill
ev advice all       # one skill on every model and effort level
ev failed           # only the tests that failed last run
ev hooks            # hook unit tests, under a second
promptfoo view      # results side by side
```

Always use `ev`, not raw `promptfoo eval`: `claude -p --model` rewrites `~/.claude/settings.json`, and `ev` restores it.

Providers come from `availableModels` in `settings.json`, so a new model is in the next run automatically.

Every test is a full agent session, so spend them carefully:

- After a fix, rerun only what failed with `ev failed`.
- Run the full grid (`ev '' all`) only for a new model or a CLAUDE.md change.
- One run per cell is a sample. A difference of one or two tests is noise.

## Failure loop

`log-failure.sh` logs every failed tool call to `~/.claude/logs/tool-failures.jsonl`. `/failures` clusters that log and proposes a hook, a test, a rule, or nothing.

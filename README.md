# agent-harness

Claude Code configuration, stowed into `~/.claude`, plus the evals that keep it honest.

```
claude/.claude/      CLAUDE.md, rules, hooks, skills, agents, settings.json
evals/               promptfoo suite, fixtures, hook tests
fish/                ev function
pi/                  pi on Qwen for generic tasks: models.json, AGENTS.md, plus links to the adhd style and the unslop and advice skills
```

New files need a restow: `stow --no-folding --ignore='__pycache__' -d ~/Code/Rick/agent-harness -t ~ claude pi`.

## Hours

`/timesheet` logs hours in Clockify. One file, `skills/timesheet/SKILL.md`. Claude reads Claude sessions and local git commits at the moment of logging, and the `clockify-mcp` server reads and writes Clockify. Meetings that no commit or session covers you tell Claude yourself. You confirm every entry in the overview. The rules (evidence, window, overlap, days off, 38 hours a week) are instructions, nothing validates them. Days off you give Claude, and an entry that is wrong you delete in Clockify, because the server has no tool for either. Share the `skills/timesheet` folder with the team. Repos are found under `~/Code/Flux`, so change that path in the file if yours live elsewhere.

The Clockify API key lives in the macOS Keychain, read by the `clockify-mcp` server. Store it once, the prompt keeps it out of your shell history:

```sh
security add-generic-password -U -a "$USER" -s clockify-api-key -w
```

Claude removes sessions after 30 days. `settings.json` sets `cleanupPeriodDays` to 60, so a late or corrected month still has its sessions as evidence.

## Evals

Each skill, CLAUDE.md and the frontend, TypeScript and tooling rules have a promptfoo test. Tests run `claude -p` headless in a read-only fixture, or in a scratch copy for tests that edit files.

```fish
ev                  # whole suite on sonnet medium
ev advice           # one skill
ev advice all       # one skill on every model and effort level
ev failed           # only the tests that failed last run
ev hooks            # hook unit tests, under a second
ev controls         # the same prompts without CLAUDE.md or the skill, each must fail its rubric
promptfoo view      # results side by side
```

Always use `ev`, not raw `promptfoo eval`: `claude -p --model` rewrites `~/.claude/settings.json`, and `ev` restores it.

Providers come from `availableModels` in `settings.json`, so a new model is in the next run automatically.

`llm-rubric` assertions use Qwen on ninfer as judge, through `pi-judge.mjs`, so Claude never judges Claude. `promptfoo eval -c judge-calibration.yaml` checks the judge on 7 good and 7 bad answers and must pass 14 of 14. It runs no `claude -p`, so raw `promptfoo` is fine there.

Every test is a full agent session, so spend them carefully:

- After a fix, rerun only what failed with `ev failed`.
- Run the full grid (`ev '' all`) only for a new model or a CLAUDE.md change.
- One run per cell is a sample. A difference of one or two tests is noise.

## Failure loop

`/failures` clusters every error from the session transcripts in `~/.claude/projects` and proposes a hook, a test, a rule, or nothing. That covers failed tool calls (also the ones inside REPL scripts), hook blocks, permission denials and API errors. `skills/failures/errors.sh` does the clustering, 14 days takes about 13 seconds. Transcripts live 60 days (`cleanupPeriodDays`), so `/failures 60` is the longest window.

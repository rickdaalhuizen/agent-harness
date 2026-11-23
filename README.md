# agent-harness

Claude Code configuration, stowed into `~/.claude`, plus the evals that keep it honest.

```
claude/.claude/      CLAUDE.md, rules, hooks, skills, agents, settings.json
evals/               promptfoo suite, fixtures, hook tests
fish/                ev function
pi/                  models.json for pi
```

New files need a restow: `stow --no-folding --ignore='__pycache__' -d ~/Code/Rick/agent-harness -t ~ claude`.

## Hours

`/timesheet` logs hours in Clockify. One file, `skills/timesheet/timesheet.py`, standard library only, four commands: `sources`, `check`, `ensure-tag` and `delete`. It reads the sources at the moment of logging: Claude sessions, local git commits, and days off from Clockify (public holidays and approved Time Off). Meetings that no commit or session covers you tell Claude yourself, and they become `manual` entries with your words as the quote. Claude picks the project per entry from that evidence and your earlier entries, and you confirm it in the overview. `check` refuses any entry without evidence, with overlap, on a day off, outside the window or in a week over 38 hours, and prints the `log_past_time` calls that the `clockify-mcp` server then executes. Share the `skills/timesheet` folder with the team. There is no config file: Work from home counts as a working day, and `WORK_DIRS` at the top of `timesheet.py` is `~/Code/Flux`, so change that line if your repos live elsewhere.

The Clockify API key lives in the macOS Keychain, read by `timesheet.py` and by the `clockify-mcp` server. Store it once, the prompt keeps it out of your shell history:

```sh
security add-generic-password -U -a "$USER" -s clockify-api-key -w
python3 -m unittest discover -s ~/.claude/skills/timesheet/tests
```

Claude removes sessions after 30 days. `settings.json` sets `cleanupPeriodDays` to 60, so a late or corrected month still has its sessions as evidence.

## Evals

Each skill, CLAUDE.md and the frontend rule have a promptfoo test. Tests run `claude -p` headless in a read-only fixture.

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

`llm-rubric` assertions use Qwen on ninfer as judge, through `pi-judge.mjs`, so Claude never judges Claude. `promptfoo eval -c judge-calibration.yaml` checks the judge on 3 good and 3 bad answers and must pass 6 of 6. It runs no `claude -p`, so raw `promptfoo` is fine there.

Every test is a full agent session, so spend them carefully:

- After a fix, rerun only what failed with `ev failed`.
- Run the full grid (`ev '' all`) only for a new model or a CLAUDE.md change.
- One run per cell is a sample. A difference of one or two tests is noise.

## Failure loop

`log-failure.sh` logs every failed tool call to `~/.claude/logs/tool-failures.jsonl`. `/failures` clusters that log and proposes a hook, a test, a rule, or nothing.

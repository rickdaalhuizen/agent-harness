# agent-harness

Claude Code configuration, stowed into `~/.claude`, plus the evals that keep it honest.

```
claude/.claude/      CLAUDE.md, rules, hooks, skills, agents, workflows, settings.json
claude-evals/        promptfoo suite, fixtures, hook tests
fish/                ev and claude-usage functions
pi/                  system prompt for pi
setup-mcp.sh         registers user-scope MCP servers (clockify-mcp, key from the macOS Keychain)
```

## Hours

`/timesheet` logs hours in Clockify. One file, `skills/timesheet/timesheet.py`, standard library only, four commands: `sources`, `check`, `ensure-tag` and `delete`. It reads the sources at the moment of logging: Claude sessions, local git commits, the calendars the Google Calendar connector lists for you (the script reads the responses from the session transcript, nothing is copied), and days off from Clockify (public holidays and approved Time Off). Claude picks the project per entry from that evidence and your earlier entries, and you confirm it in the overview. `check` refuses any entry without evidence, with overlap, on a day off, outside the window or in a week over 38 hours, and prints the `log_past_time` calls that the `clockify-mcp` server then executes. Share the `skills/timesheet` folder with the team. There is no config file: Work from home counts as a working day, and `WORK_DIRS` at the top of `timesheet.py` is `~/Code/Flux`, so change that line if your repos live elsewhere.

The Clockify API key lives in the macOS Keychain, read by `timesheet.py` and by the `clockify-mcp` server (`setup-mcp.sh`). Store it once, the prompt keeps it out of your shell history:

```sh
security add-generic-password -U -a "$USER" -s clockify-api-key -w
./setup-mcp.sh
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

---
name: timesheet
description: Logs work hours in Clockify from Claude sessions and git commits, plus meetings the user names. Use when the user wants to log, fill in, check or correct hours, or mentions Clockify.
argument-hint: "[from] [to], default Monday of last week up to today"
allowed-tools: Read Write Edit Bash(python3 ~/.claude/skills/timesheet/timesheet.py *) Bash(date *) mcp__clockify-mcp__log_past_time
---

Log hours in Clockify for $ARGUMENTS. Empty means Monday of last week up to today. Hours are payroll data: log only what `check` accepts.

1. Run `timesheet.py sources --from <date> --to <date> --out <scratchpad>/sources.json` and read it. Run it again for the 4 weeks before: the user's own entries show which project a repo belongs to.
2. Write `<scratchpad>/proposal.json`: `{"entries": [{"day", "start", "end", "project", "description", "evidence": [ids]}], "manual": [{"id", "day", "start", "end", "quote"}]}`. Pick each `project` from `projects`.
3. Run `timesheet.py check <proposal>`. Fix every error. Never loosen a rule, the evidence or a source to pass.
4. Ask, one question per point: a project you can't tell, hours only a session or commit span supports, a block that overlaps an existing entry, a social event (team building, games, birthdays: not work unless the user says so), a meeting no commit or session covers (ask for day, start, end and what it was), a day under 6 hours or without evidence (offer the candidates), a week over 38 hours (offer to move hours, see below), pending or half-day Time Off (`day_off_note`). Hours the user gives that no source has become a `manual` item. `quote` is their exact words. The entry cites its id.
5. Show one overview: each entry (day, time, project and why, hours, description, evidence ids), day and week totals, days under 6 hours and warnings. Wait for an explicit yes.
6. Run `check` again. If `ok`, call `log_past_time` once per item in its `log_past_time` list, exactly as given. Then run `sources` for the range and report what was created, the totals and any error.

Rules:

- No evidence: ask, or leave the gap and say so.
- Days off come only from Clockify (`day_off`): public holidays and approved Time Off. On a day off never log and don't ask, whatever commits or sessions say. Work from home is a working day.
- `timesheet.py` warns there is no calendar: expected, the calendar connector is off. Ask for the meetings no commit or session covers.
- `check` says the `auto` tag is missing: ask, run `timesheet.py ensure-tag`, run `check` again.
- Work out gaps and day totals from `sources` yourself. Only `check` says a proposal is valid.
- Write only what `check` passed in this run. If a write fails, run `check` again: created entries show up as overlaps, so remove them.
- Delete only with `timesheet.py delete <ids>`. It refuses entries without the `auto` tag. Never edit entries you didn't create. Own entry wrong: delete it and propose again.
- A week over 38 hours is refused. Extra hours may move to an adjacent week that stays at 38 or less (previous week first). Example: 40 moves 2 hours to a week of 36, which becomes 38. Ask first. Put them on a workday in the target week, inside 09:00-19:00, no overlap, same project and description, as a `manual` item with the user's agreement as `quote`. No room: leave them out and say so.
- Don't pad days under 6 hours.
- Descriptions: Dutch, one to three short past-tense sentences about what the user or team notices. No tool names, issue numbers or jargon. Take the text from what the user said about it, else the commit subjects. Say no more than they say.

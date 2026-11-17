---
name: timesheet
description: Log work hours in Clockify from Claude sessions, git commits and Google Calendar. Use when the user wants to log, fill in, check or correct hours, or mentions Clockify.
argument-hint: "[from] [to], default Monday of last week up to today"
allowed-tools: Read Write Edit Bash(python3 ~/.claude/skills/timesheet/timesheet.py *) Bash(date *) mcp__claude_ai_Google_Calendar__list_calendars mcp__claude_ai_Google_Calendar__list_events mcp__clockify-mcp__log_past_time
---

Log hours in Clockify for $ARGUMENTS. Empty means Monday of last week up to today. Hours are payroll data: log only what `check` accepts.

1. Call `list_calendars`. Read the user's own calendar and shared team calendars (id ends in `@group.calendar.google.com`). Skip other people's and holiday calendars. Unsure: ask once. Call `list_events` for each with `calendarId`, `startTime` `<from>T00:00:00`, `endTime` `<to + 1 day>T00:00:00`, `orderBy` startTime, `pageSize` 250, `timeZone` Europe/Brussels. Don't copy the responses. The script reads them from this session's transcript.
2. Run `timesheet.py sources --from <date> --to <date> --session ${CLAUDE_SESSION_ID} --out <scratchpad>/sources.json` and read it. Run it again without `--session` for the 4 weeks before: the user's own entries show which project a repo or meeting belongs to.
3. Write `<scratchpad>/proposal.json`: `{"entries": [{"day", "start", "end", "project", "description", "evidence": [ids]}], "manual": [{"id", "day", "start", "end", "quote"}]}`. Pick each `project` from `projects`.
4. Run `timesheet.py check <proposal> --session ${CLAUDE_SESSION_ID}`. Fix every error. Never loosen a rule, the evidence or a source to pass.
5. Ask with AskUserQuestion, one question per point: a project you can't tell, hours only a session or commit span supports, a block that overlaps an existing entry, a social event (team building, games, birthdays: not work unless the user says so), a day under 6 hours or without evidence (offer the candidates), a week over 38 hours (offer to move hours, see below), pending or half-day Time Off (`day_off_note`). Hours the user gives that no source has become a `manual` item. `quote` is their exact words. The entry cites its id.
6. Show one overview: each entry (day, time, project and why, hours, description, evidence ids), day and week totals, days under 6 hours, warnings and `calendar_files`. Wait for an explicit yes.
7. Run `check` again. If `ok`, call `log_past_time` once per item in its `log_past_time` list, exactly as given. Then run `sources` for the range and report what was created, the totals and any error.

Rules:

- No evidence: ask, or leave the gap and say so.
- Days off come only from Clockify (`day_off`): public holidays and approved Time Off. On a day off never log and don't ask, whatever the calendar, commits or sessions say. An empty calendar day is not a day off. Work from home is a working day.
- GitHub commits and Claude sessions come first. If the calendar disagrees, go with GitHub and don't ask. The calendar only fills time they don't contradict, with its own project.
- `timesheet.py` warns there is no calendar: tell the user and don't write until they decide.
- `timesheet.py` reports a calendar error: call `list_events` again for that calendar and range. Never write or edit calendar data yourself.
- `check` says the `auto` tag is missing: ask, run `timesheet.py ensure-tag`, run `check` again.
- Work out gaps and day totals from `sources` yourself. Only `check` says a proposal is valid.
- Write only what `check` passed in this run. If a write fails, run `check` again: created entries show up as overlaps, so remove them.
- Delete only with `timesheet.py delete <ids>`. It refuses entries without the `auto` tag. Never edit entries you didn't create. Own entry wrong: delete it and propose again.
- A week over 38 hours is refused. Extra hours may move to an adjacent week that stays at 38 or less (previous week first). Example: 40 moves 2 hours to a week of 36, which becomes 38. Ask first. Put them on a workday in the target week, inside 09:00-19:00, no overlap, same project and description, as a `manual` item with the user's agreement as `quote`. No room: leave them out and say so.
- Don't pad days under 6 hours.
- Descriptions: Dutch, one to three short past-tense sentences about what the user or team notices. No tool names, issue numbers or jargon. Take the text from the calendar description (improved), else the calendar title, else the commit subjects. Say no more than they say.

---
name: timesheet
description: Logs work hours in Clockify from Claude sessions and git commits, plus meetings the user names. Use when the user wants to log, fill in, check or correct hours, or mentions Clockify.
argument-hint: "[from] [to], default Monday of last week up to today"
allowed-tools: Read Bash(git -C * log *) Bash(date *) Bash(env TZ=Europe/Brussels jq *) mcp__clockify-mcp__log_past_time
---

Log hours in Clockify for $ARGUMENTS. Empty means Monday of last week up to today. Hours are payroll data: log only what the evidence supports.

1. Collect, for the range plus the day before and after:
   - Sessions: every `~/.claude/projects/*/*.jsonl` changed in the range (`fd -e jsonl . ~/.claude/projects --changed-within <n>d`) whose `cwd` is under `~/Code/Flux`. One work block per line: `env TZ=Europe/Brussels jq -rs '(map(.cwd // empty) | first) as $cwd | map(select(.type == "user" or .type == "assistant") | .timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) | sort | reduce .[] as $t ([]; if length > 0 and $t - .[-1][1] <= 1200 then .[-1][1] = $t else . + [[$t, $t]] end) | .[] | "\(.[0] | localtime | strftime("%F %H:%M")) \(.[1] | localtime | strftime("%H:%M")) \($cwd)"' <file>`
   - Commits: `git -C <repo> log --all --since=<from> --until=<to + 1 day> --author=<user.email> --format='%aI %s'` for every repo from `fd -H -t d '^\.git$' ~/Code/Flux --max-depth 4`.
   - Clockify: the workspace from `get_current_user_profile`, `list_projects`, `list_tags`, and the existing entries of the whole weeks around the range from `get_detailed_report` (`CUSTOM`). Also the 4 weeks before: the user's own entries show which project a repo belongs to.
2. Propose entries: day, start, end, project, description, evidence. Check each one against the rules below yourself, nothing validates for you. Fix every failure.
3. Ask, one question per point: a project you can't tell, hours only a session or commit supports, a block that overlaps an existing entry, a social event (team building, games, birthdays: not work unless the user says so), a meeting no commit or session covers (ask for day, start, end and what it was), a day under 6 hours or without evidence (offer the candidates), a week over 38 hours (offer to move hours), the days off in the range (public holidays, Time Off, half days, pending requests: Clockify has no tool for them here).
4. Show one overview: each entry (day, time, project and why, hours, description, evidence), day and week totals including existing entries, days under 6 hours and warnings. Wait for an explicit yes.
5. Call `log_past_time` once per entry, in UTC, with the `auto` tag id. Then run `get_detailed_report` for the range and report what was created, the totals and any error.

Rules:

- Evidence: a session block covers its span plus 5 minutes either side, a commit 15 minutes either side, blocks less than 20 minutes apart merge. An entry lies inside that coverage. No evidence: ask, or leave the gap and say so.
- Hours the user gives that no source has are evidence too: show their exact words in the overview, add no detail they didn't give.
- A day off gets no hours and no question, whatever commits or sessions say. Work from home is a working day.
- Entries run 09:00-19:00 on a 5 minute grid, never overlap each other or an existing entry, and have exactly one matching project in `list_projects` and a description. Weekends only when the user says so.
- The calendar connector is off: ask for the meetings no commit or session covers.
- Tag every entry `auto`. The tag is missing from `list_tags`: ask the user to create it in Clockify.
- There is no delete or edit tool. An entry you created is wrong: give the user its day, time and project to remove in Clockify, then propose again. Never touch entries without the `auto` tag.
- If a write fails, read the existing entries again before retrying: created ones show up as overlaps.
- A week over 38 hours is refused. Extra hours may move to an adjacent week that stays at 38 or less (previous week first). Example: 40 moves 2 hours to a week of 36, which becomes 38. Ask first. Put them on a workday in the target week, inside 09:00-19:00, no overlap, same project and description, with the user's agreement as their words. No room: leave them out and say so.
- Don't pad days under 6 hours.
- Descriptions: Dutch, one to three short past-tense sentences about what the user or team notices. No tool names, issue numbers or jargon. Take the text from what the user said about it, else the commit subjects. Say no more than they say.

---
name: lanes
description: Runs up to 3 GitHub issues in parallel, each in its own worktree, rex window and Claude session, or one hard bug three times (best of 3), keeping the run whose check passes with the smallest diff.
argument-hint: "<issue numbers> | best-of-3 <issue number>"
disable-model-invocation: true
model: sonnet
allowed-tools: Read Bash(gh issue view *) Bash(git -C * fetch *) Bash(git -C * worktree add *) Bash(git -C * diff *) Bash(command -v rex) Bash(rex *) Bash(/Applications/Rex*)
---

Arguments: $ARGUMENTS

`rex` is `/Applications/Rex Beta.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex` when `command -v rex` finds nothing. `$REX_SESSION` names the current rex session.

## Lanes

1. At most 3 lanes, counting the ones already open (the statusline shows "N working · M waiting"). More issues: ask which 3.
2. Per issue: `gh issue view <n> --json title,body`. The issue is the plan. Without acceptance criteria that each name their check, skip the issue and say so.
3. `git -C <repo> fetch origin`, then `git -C <repo> worktree add ../<repo>-<n> -b issue/<n> origin/main`.
4. `rex window new -s "$REX_SESSION" <n> -c ../<repo>-<n> --focus=false -- claude "<prompt>"`, where the prompt is: "Implement issue #<n> (gh issue view <n>). Install dependencies first. Prove every acceptance criterion with the check it names. When the context passes 100k tokens, tick the done tasks in the issue with gh issue edit, then /clear and continue from the issue. Finish with /pr."
5. Report per lane: issue, worktree, window. Then stop: each lane runs on its own, you check it when the statusline shows it waiting.

## Best of 3

For a hard bug, one issue, three independent runs.

1. Steps 2 and 3 above three times, with `../<repo>-<n>-a`, `-b` and `-c` on branches `issue/<n>-a`, `-b` and `-c`.
2. Per worktree: `rex window new -s "$REX_SESSION" <n>-<x> -c <worktree> --focus=false -- claude -p "<prompt>" --permission-mode acceptEdits`, with the prompt from step 4 above minus /pr.
3. `rex wait` on the three windows.
4. Per worktree: run the check from the acceptance criteria and `git -C <worktree> diff --stat origin/main`.
5. Keep the run whose check passes with the smallest diff. None passes: report the three failures, keep none.
6. Report a table with run, check result and diff size, and which run you kept. The other worktrees stay for the user to remove.

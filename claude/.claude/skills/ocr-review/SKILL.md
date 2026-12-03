---
name: ocr-review
description: Reviews a diff with open-code-review on Qwen and reports only the findings it reproduces in the code. Use for a second review of the working tree, a branch or a commit.
argument-hint: "[empty: working tree | base branch | commit sha]"
disable-model-invocation: true
allowed-tools: Read Grep Glob Bash(fish -c 'ocr review *) Bash(git diff *) Bash(git log *) Bash(git show *) Bash(rg *)
---

Target: $ARGUMENTS

1. Pick the command. It goes through `fish -c`, because the Qwen endpoint and the Cloudflare headers live in the fish config, and a session started from Claude.app or an older shell doesn't have them:
   - empty: `fish -c 'ocr review --audience agent'` (staged, unstaged and untracked changes)
   - a branch: `fish -c 'ocr review --from <branch> --audience agent'`
   - a commit: `fish -c 'ocr review --commit <sha> --audience agent'`
2. Run it in one Bash call with `timeout: 600000`. A 2-file diff takes about 2 minutes.
3. ocr fails: quote the error line and stop. Don't review the diff yourself instead.
4. Qwen's findings are leads. Read the cited code for each one and confirm the problem is real: the line exists, the case can happen, nothing upstream already handles it.
5. Report:
   - Reproduced: `file:line`, the problem, the fix.
   - Not reproduced: one line each, with why.
6. Change nothing until I pick what to fix.

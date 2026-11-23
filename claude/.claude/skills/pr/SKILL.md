---
name: pr
description: Runs the checks, reviews the branch with three lenses, verifies each finding, then squashes into one commit and opens a GitHub PR when nothing blocks. Use on a finished feature branch with everything committed.
argument-hint: "[base branch, default main]"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Agent Bash(git status *) Bash(git diff *) Bash(git log *) Bash(git merge-base *) Bash(git rev-parse *) Bash(git reset --soft *) Bash(git commit *) Bash(gh pr create *)
---

Base branch: $ARGUMENTS (empty: `main`).

A step that returns nothing is not a pass: report it and stop.

1. Checks. Run the `qa` agent on `git diff --name-only <base>...HEAD`. Red: show its failures and stop. A red build makes the reviews moot.
2. Review. In one message, start 3 read-only `general-purpose` agents with `model: "sonnet"`, one per lens:
   - correctness: wrong logic, missed cases the change introduces, broken contracts between frontend and backend, type holes.
   - simplicity: needless abstractions or dependencies, duplicated code, code that does not match its surroundings. Always non-blocking.
   - security: injection, leaked secrets, missing auth checks, unsafe input handling.

   Each prompt: "Review `git diff <base>...HEAD`. Report only issues in the changed lines, at most 5, each as `file:line`, one sentence, and blocking or not. Blocking needs a concrete scenario: the input or state that leads to the wrong result. Without one it is non-blocking. Edit no files. Empty list when nothing is real."
3. Verify. Per finding, one agent with `model: "haiku"`: "Try to refute this finding on `git diff <base>...HEAD`: <finding>. Trace its scenario through the code. Answer real or refuted, with the reason in two sentences." Drop refuted findings.
4. Gate. A lens whose agent returned nothing is a missing review, and a missing review looks like a clean one: report it and stop. A blocking finding that survived: list `file:line` and its scenario, and stop.
5. PR. Stop and report when `git status --porcelain` is not empty or the branch already has an upstream (`git rev-parse --abbrev-ref @{u}` succeeds). Then:
   1. `git merge-base <base> HEAD`, then `git reset --soft <that sha>`.
   2. One commit from `git diff --cached`, following `~/.claude/rules/git.md`.
   3. `git push -u origin HEAD`. Never force push.
   4. The PR text follows `~/.claude/rules/git.md`. Run `gh pr create --base <base> --title "..." --body-file - <<'EOF'` with the body in the heredoc. Quote 'EOF' so the shell leaves backticks alone.
6. Report the PR URL and the non-blocking findings. Nothing else.

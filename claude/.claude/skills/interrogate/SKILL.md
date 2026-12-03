---
name: interrogate
description: Runs adversarial reviewers against a change or design and keeps only the findings a run proves. Use after qa and before a PR, or when asked to stress test, challenge or find blind spots.
argument-hint: "[scope, default: the branch diff]"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Agent Bash(git diff *) Bash(git log *) Bash(git merge-base *) Bash(git status *)
model: opus
---

Scope: $ARGUMENTS (empty: the diff from `git merge-base main HEAD`, plus uncommitted changes).

Report findings, never apply fixes.

1. Intent. Restate in one or two sentences what the change must do, from my message, the commits and the PR description. Unclear: ask me before going on.
2. Fan out. In one message, start one adversary per model (`sonnet` and `opus`, add `fable` when I ask for a deep review), each a `general-purpose` agent with `isolation: "worktree"`. Each prompt restates the scope, the intent and the main tree's path, and says: "Apply the main tree's uncommitted changes first: `git -C <main tree> diff HEAD | git apply`. Break this change. Prove each finding with a run against the real code: a failing test, a repro script, or command output that shows the wrong behavior. For a design or plan, run a prototype or probe the current tree. Keep repros in your own worktree. Report each finding with a title, the exact command, the output it printed and the output the intent requires. Leave out anything you did not run: style, naming, structure and risks that need a future change to matter. No findings is a valid result."
3. Verify. Rerun each finding's command in the main tree. Rerun only test runs and read-only commands: a command that writes, deletes, pushes or reaches the network is not rerun and its finding is dropped as unverified. Keep a finding when the output shows the failure and the failure breaks the intent. Merge findings with the same root cause. Drop the rest.
4. Report:
   - Intent: the restatement.
   - Findings: per verified finding the command, its output, how it breaks the intent, and which adversaries found it. "No verified findings" when none survive.
   - Dropped: per adversary, how many findings and why.

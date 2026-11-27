---
name: issue
description: Creates a GitHub issue, or updates an existing one, and adds it to the repo owner's project.
argument-hint: "<issue description | issue number>"
disable-model-invocation: true
allowed-tools: Bash(gh repo view *) Bash(gh api repos/{owner}/{repo}/milestones *) Bash(gh api orgs/{owner}/issue-types *) Bash(gh project list *) Bash(gh issue view *) Bash(gh issue create *) Bash(gh issue edit *) Bash(find *)
model: sonnet
---

Input: $ARGUMENTS

- Repo and linked projects: !`gh repo view --json nameWithOwner,projectsV2 2>&1 || true`
- Open milestones: !`gh api repos/{owner}/{repo}/milestones --jq '.[].title' 2>&1 || true`
- Issue types: !`gh api orgs/{owner}/issue-types --jq '.[].name' 2>&1 || true`
- Issue templates: !`find . -maxdepth 3 -ipath '*issue_template*' -not -path '*/node_modules/*' 2>/dev/null || true`
- A number means update that issue, otherwise create a new one.
- Use the repo's issue template or YAML form, else template.md.
- Never invent content. Ask for anything this conversation doesn't answer.
- English. Title of 8 to 12 words, also in a draft. Body in bullets, no intro. Link logs or a Gist instead of pasting large output.
- Always assign `@me`.
- Project: the linked one. Several or none linked: ask, from `gh project list --owner <owner>`.
- Type: only if the repo has types, default `Feature`.
- Milestone: if any are open, ask which one or none.
- Show title, type, milestone, project, assignee and body as a list, also when fields are still open or the repo can't be reached. Wait for my OK before posting.
- Reply with the URL.

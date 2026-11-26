# Git

## Branch
- `<type>/<issue-nr>-<slug>` with the commit types, e.g. `fix/123-total-price`; without an issue omit the number.
- slug kebab-case, at most 5 words; the detail goes in the commit title.

## Commit
- English, Conventional Commits: `<type>(<scope>): <subject>`, subject imperative and at most 50 characters.

## PR
- English. The repo's PR template if there is one, else `~/.config/git/pr-template.md`. Fill every heading as its comment says and remove the comments.
- No intro, no closing summary, no ADR links.

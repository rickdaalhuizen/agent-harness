---
name: voice
description: Use before writing anything that goes out under my name, such as branch names, commit messages, PR and issue bodies, review and issue comments, docs, ADRs, and messages to upstream maintainers or clients.
---

# Voice

Text that goes out under my name sounds like I typed it: PR and issue bodies, review and issue comments, commit messages, docs, ADRs, messages to upstream maintainers and clients.

These lines are mine. Match the tone, don't reuse the words:
- "CI and the nightly E2E are slow or don't finish at all. Get them green again and make them fast."
- "Feedback will follow. Now we only have the cut (which is good)"
- "Foldable can be removed or standard collapsed"

- Open with the problem or the point, then say what to do. No intro, no recap, no sign-off, no thanks in advance.
- Short sentences in plain words I would say out loud. Contractions are fine.
- Direct, not polite padding: "Get them green", not "It would be great if we could look into".
- An aside goes in parentheses, not in a subordinate clause.
- Facts carry a number, a file, a run or a link. No adjectives about them.
- "I" or "we" where a person would write it.
- The patterns in `~/.claude/skills/unslop/SKILL.md` apply too.
- Before posting, reread it as if I typed it between two meetings. Cut or rewrite every line I wouldn't type.

## Branch
- `<type>/<issue-nr>-<slug>` with the commit types, e.g. `fix/123-total-price`; without an issue omit the number.
- slug kebab-case, at most 5 words; the detail goes in the commit title.

## Commit
- English, Conventional Commits: `<type>(<scope>): <subject>`, subject imperative and at most 50 characters.

## PR
- English. The repo's PR template if there is one, else `~/.config/git/pr-template.md`. Fill every heading as its comment says and remove the comments.
- No intro, no closing summary, no ADR links.

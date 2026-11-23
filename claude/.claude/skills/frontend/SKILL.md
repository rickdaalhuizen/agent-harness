---
name: frontend
description: Builds a frontend feature in an existing project from a description or wireframe, matching the project's existing pages.
argument-hint: "<feature description> [wireframe.png]"
disable-model-invocation: true
allowed-tools: Read Edit Write Grep Glob Bash(pnpm *) Bash(npm run *) Bash(yarn *) mcp__chrome-devtools__navigate_page mcp__chrome-devtools__resize_page mcp__chrome-devtools__take_screenshot mcp__chrome-devtools__list_console_messages mcp__chrome-devtools__evaluate_script
---

Feature: $ARGUMENTS

- Pick the most similar existing page as the reference. Reuse its structure, components and tokens. Add a new component only when none fits. The reference is the baseline: when it looks wrong, stop and ask, never edit it to fit the feature.
- A wireframe sets layout and order only, never sizes, colors or fonts.
- Missing data or endpoint: ask. Never build mock data.
- Needs a look the project doesn't have yet: stop and suggest `/impeccable`.
- Before coding, show the reference page and, per breakpoint, the sections in order and the primary action. Wait for my OK.
- Per breakpoint, screenshot the feature and the reference at the same width. Report each inconsistency as a value: "card gap 16px, reference 24px".
- Fix and repeat until clean with no new console errors. Max 3 rounds, then report what remains.
- Finish with the project's `lint` and `typecheck` scripts.
